#!/bin/bash
# check-commit-features.sh — Valide qu'un commit respecte Conventional Commits
# et que les commits `feat:` touchent au moins un fichier features/.
#
# Trois modes d'appel :
#   - Git commit-msg hook    : $1 = chemin vers le fichier de commit message.
#   - Claude PreToolUse hook : JSON Claude sur stdin (tool_name=Bash, .tool_input.command).
#   - Explicite              : var env CLAUDE_COMMIT_MSG.
#
# Exit 0 = OK, 1 = BLOCK (hook Git, appel explicite), 2 = BLOCK (hook Claude) :
# Claude Code ne bloque une commande que sur le code 2 ; tout autre code non nul
# la laisse passer. En hook Claude, le script ne juge que ce qu'il peut lire sans
# ambiguïté avant l'exécution ; le hook Git commit-msg reste le contrôle complet.
# Code 2 seulement pour un refus décidé (`refuse`) : une panne du script (fichier
# temporaire impossible, outil en échec) est annoncée et laisse passer la commande.

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

# jq n'est requis qu'en mode stdin JSON ; vérif différée plus bas.

repo_root="$(vcs_root)"
cd "$repo_root"

FEATURES_DIR="$AI_CONTEXT_FEATURES_DIR"
FEATURE_TEMPLATE="$AI_CONTEXT_DOCS_ROOT/FEATURE_TEMPLATE.md"

# ─── Extraction du message ───
msg=""
commit_message_path=""
# Hook Claude : claude_input=1 dès que l'entrée vient de Claude, agent_hook=1 dès qu'un message a
# été lu dans la commande.
claude_input=0
agent_hook=0
index_tmp=""
# 1 dès qu'un contrôle refuse le commit ; reste à 0 si le script tombe en panne.
refused=0

refuse() { refused=1; exit 1; }

finish() {
  local rc=$?
  [[ -z "$index_tmp" ]] || rm -f "$index_tmp"
  if [[ "$claude_input" -eq 1 && "$rc" -ne 0 ]]; then
    [[ "$refused" -eq 0 ]] || exit 2
    echo "⚠️  Contrôle du commit interrompu par une panne (code $rc), pas par un refus : la commande n'est pas bloquée." >&2
    echo "   Le hook Git commit-msg refait ce contrôle s'il est actif." >&2
    exit 1
  fi
  exit "$rc"
}
trap finish EXIT

# after_executed_commit <commande> — écrit ce qui suit le premier `git commit` qui serait exécuté,
# puis un point final (marque de fin) ; rien s'il n'y en a pas. Lit les mots comme le shell :
# guillemets, échappements, commentaires, `$(…)`, `${…}`, fin de ligne échappée ; un `git commit`
# cité ou placé en argument est passé, et la lecture continue. Seul un `git commit` en début de ligne
# ou après `;`, `&` ou `|` est retenu. Un seul passage, ligne par ligne, pour rester loin du délai du
# hook. Accents graves, contenu des heredocs et expressions `[[ … ]]` ne sont pas suivis.
after_executed_commit() {
  printf '%s.' "$1" | LC_ALL=C awk '
    # Contextes : c commande, a tableau, q entre guillemets, b et B `${…}` (B : dans des guillemets),
    # s et d entre apostrophes (d : `$` devant, où la barre oblique inverse échappe).
    function push(kind) {
      starts[depth] = start; assigns[depth] = assign; redirs[depth] = redir
      ctx[++depth] = kind; paren[depth] = 0; start = (kind == "c"); assign = redir = open = name = 0; word = ""
    }
    function pop() {
      depth--; start = starts[depth]; assign = assigns[depth]; redir = redirs[depth]
      open = 1; name = 0; word = "?"
    }
    function mark() { open = 1; name = 0; word = "?" }
    # Après une affectation, une redirection ou un mot de cette liste, une commande peut encore venir.
    function end_word() {
      if (open && redir) redir = 0
      else if (open) start = (start && (assign || word ~ /^(if|then|elif|else|while|until|do|time|!|[{]|env|sudo|command|nohup|exec)$/))
      open = assign = name = 0; word = ""
    }
    BEGIN { quote = sprintf("%c", 39); depth = 1; ctx[1] = "c"; start = 1; sep = 1 }
    found { printf "\n%s", $0; next }
    {
      n = length($0); joined = 0
      for (i = 1; i <= n; i++) {
        c = substr($0, i, 1); k = ctx[depth]
        if (k == "s" || k == "d") {
          if (c == quote) pop()
          else if (k == "d" && c == "\\") i++
          continue
        }
        if (c == "\\") {
          if (i == n) joined = 1
          else { i++; if (k == "c" || k == "a") { mark(); sep = 0 } }
          continue
        }
        if (c == "$") {
          following = substr($0, i + 1, 1); sep = 0; mark()
          if (following == "(") { i++; push("c") }
          else if (following == "{") { i++; push(k == "q" || k == "B" ? "B" : "b") }
          else if (following == "$") i++
          else if (following == quote && k != "q" && k != "B") { i++; push("d") }
          continue
        }
        if (k == "q") { if (c == "\"") pop(); continue }
        if (c == "\"") { sep = 0; push("q"); continue }
        if (c == quote && k != "B") { sep = 0; push("s"); continue }
        if (k == "b" || k == "B") { if (c == "}") pop(); continue }
        if (c == " " || c == "\t") { end_word(); continue }
        if (c == "#" && !open) break
        if (c == "<" || c == ">" || (c == "&" && substr($0, i + 1, 1) == ">")) {
          if (word ~ /^[0-9]+$/) { open = 0; word = "" }
          end_word(); redir = 1; sep = 0
          while (i < n && index("<>&|", substr($0, i + 1, 1))) i++
          continue
        }
        if (c == "(") {
          sep = 0
          if (i > 1 && substr($0, i - 1, 1) == "=" && assign) push("a")
          else { push("c"); paren[depth] = 1 }
          continue
        }
        if (c == ")") {
          sep = 0; subshell = 1
          if (depth > 1) { subshell = (paren[depth] && starts[depth - 1] && !redirs[depth - 1]); pop() }
          if (subshell) { start = 1; open = assign = redir = 0; word = "" }
          continue
        }
        if (index(";&|", c)) { end_word(); start = (k == "c"); redir = 0; sep = 1; continue }
        if (c == "g" && sep && start && !open && !redir && substr($0, i, 3) == "git") {
          tail = substr($0, i + 3)
          if (match(tail, /^[ \t]+commit[ \t]/)) { found = 1; printf "%s", substr(tail, RLENGTH + 1); next }
        }
        sep = 0
        if (!open) name = (c ~ /[A-Za-z_]/)
        else if (name && c == "=") { assign = 1; name = 0 }
        else if (name && c !~ /[A-Za-z0-9_+]/) name = 0
        open = 1
        if (length(word) < 8) word = word c
      }
      if (joined) sep = 1
      else if (ctx[depth] == "c" || ctx[depth] == "a") { end_word(); start = (ctx[depth] == "c"); redir = 0; sep = 1 }
    }'
}

read_commit_message_file() {
  local message_file="$1"
  [[ -n "$message_file" && -f "$message_file" ]] || return 1
  msg=$(head -n1 "$message_file")
}

if [[ -n "${1:-}" && -f "$1" ]]; then
  read_commit_message_file "$1"
  commit_message_path="$1"
elif [[ -n "${CLAUDE_COMMIT_MSG:-}" ]]; then
  msg=$(head -n1 <<<"$CLAUDE_COMMIT_MSG")
elif [[ ! -t 0 ]]; then
  # JSON Claude sur stdin
  claude_input=1
  require_cmd jq
  payload=$(cat)
  tool_name=$(echo "$payload" | jq -r '.tool_name // ""')
  [[ "$tool_name" != "Bash" ]] && exit 0

  cmd=$(echo "$payload" | jq -r '.tool_input.command // ""')
  # Seulement un `git commit` qui serait exécuté, jugé avec ce qui le précède. Un `cd` ou un
  # heredoc placé avant peut viser un autre dépôt ou un texte cité, comme `git -C` : ce cas
  # passe, le hook Git du dépôt visé le contrôle.
  invocation_re='(^|[;&|]|'$'\n'')[[:space:]]*git[[:space:]]+commit([[:space:]]|$)'
  [[ "$cmd" =~ $invocation_re ]] || exit 0
  rest="$(after_executed_commit "$cmd")"
  [[ -n "$rest" ]] || exit 0
  rest="${rest%.}"
  before="${cmd:0:$(( ${#cmd} - ${#rest} ))}"; before="${before%git*}"
  before_re='(^|[;&|(]|[[:space:]])(cd|pushd)[[:space:]]|<<'
  [[ ! "$before" =~ $before_re ]] || exit 0

  # Arguments du seul `git commit` : lecture mot à mot, arrêtée au premier
  # séparateur hors guillemets, pour ne jamais juger la commande qui suit.
  words=()
  word=""; in_word=0; unclosed=0
  blank_re='^([[:blank:]]|\\'$'\n'')+'
  plain_re='^[^[:space:]"'"'"'\;&|<()]+'
  double_re='^"(([^"\]|\\.|\\'$'\n'')*)"'
  single_re="^'([^']*)'"
  escape_re='^\\(.)'
  while [[ -n "$rest" ]]; do
    if [[ "$rest" =~ $blank_re ]]; then
      [[ "$in_word" -eq 0 ]] || words+=("$word")
      word=""; in_word=0
    elif [[ "$rest" =~ $plain_re ]]; then
      word+="${BASH_REMATCH[0]}"; in_word=1
    elif [[ "$rest" =~ $double_re || "$rest" =~ $single_re || "$rest" =~ $escape_re ]]; then
      word+="${BASH_REMATCH[1]}"; in_word=1
    else
      case "$rest" in \"*|\'*) unclosed=1 ;; esac
      break
    fi
    rest="${rest:${#BASH_REMATCH[0]}}"
  done
  [[ "$in_word" -eq 0 ]] || words+=("$word")

  # Message et état de l'index. index_unclear=1 : le commit n'enregistre pas
  # exactement l'index lu maintenant (-a, --amend, chemins, texte non lu).
  index_unclear="$unclosed"
  message_file=""; want=""
  heredoc_re='^<<-?[[:blank:]]*['"'"'"\]?[A-Za-z_]+['"'"'"]?[^'$'\n'']*'$'\n''(.*)$'
  for word in ${words[@]+"${words[@]}"}; do
    if [[ -n "$want" ]]; then
      case "$want" in
        message) [[ -n "$msg" ]] || msg="$word" ;;
        file) message_file="$word" ;;
      esac
      want=""
      continue
    fi
    case "$word" in
      --message) want='message' ;;
      --message=*) [[ -n "$msg" ]] || msg="${word#--message=}" ;;
      --file) want='file' ;;
      --file=*) message_file="${word#--file=}" ;;
      --author|--date|--template|--cleanup|--trailer|--fixup|--squash|--reuse-message|--reedit-message) want='other' ;;
      --all|--amend|--only|--include|--patch|--interactive|--pathspec*|--) index_unclear=1 ;;
      --*) ;;
      -?*)
        # Options courtes, éventuellement groupées ou collées : -am, -m"…", -Ffichier.
        cluster="${word#-}"
        while [[ -n "$cluster" ]]; do
          option="${cluster:0:1}"; cluster="${cluster:1}"
          case "$option" in
            a|o|i|p) index_unclear=1 ;;
            m) if [[ -z "$cluster" ]]; then want='message'; elif [[ -z "$msg" ]]; then msg="$cluster"; fi; cluster="" ;;
            F) if [[ -z "$cluster" ]]; then want='file'; else message_file="$cluster"; fi; cluster="" ;;
            C|c|t) [[ -n "$cluster" ]] || want='other'; cluster="" ;;
            u|S) cluster="" ;;
          esac
        done ;;
      *'>'*) ;;
      *) index_unclear=1 ;;
    esac
  done
  if [[ -z "$msg" && "$message_file" == - && "$rest" =~ $heredoc_re ]]; then
    msg="${BASH_REMATCH[1]}"
  elif [[ -z "$msg" && -n "$message_file" ]]; then
    # Une commande placée avant peut encore réécrire le fichier du message.
    [[ -z "${before//[[:space:]]/}" ]] || exit 0
    read_commit_message_file "$message_file" || true
  elif [[ "$msg" =~ ^\$\(cat[[:blank:]]+ ]]; then
    heredoc="${msg:${#BASH_REMATCH[0]}}"
    [[ ! "$heredoc" =~ $heredoc_re ]] || msg="${BASH_REMATCH[1]}"
  fi
  msg="${msg%%$'\n'*}"

  # Si on n'a rien pu extraire : laisser passer, le git commit-msg hook rattrapera.
  [[ -z "$msg" ]] && exit 0
  # Message calculé par le shell (variable, substitution) : illisible ici.
  case "$msg" in '$'*|'`'*) exit 0 ;; esac
  agent_hook=1
else
  # Pas de source → laisser passer.
  exit 0
fi

# ─── Validation Conventional Commits ───
valid_types='^(feat|fix|refactor|chore|test|docs|style|perf|ci|build|revert)(\([a-z0-9_/-]+\))?!?:'

format_rc=0
grep -qE "$valid_types" <<<"$msg" || format_rc=$?
if [[ "$format_rc" -gt 1 ]]; then
  echo "❌ Format du message impossible à contrôler (grep, code $format_rc)." >&2
  exit 1
elif [[ "$format_rc" -eq 1 ]]; then
  echo "❌ Message de commit invalide." >&2
  echo "   Format attendu : <type>[(scope)]: <description>" >&2
  echo "   Types autorisés : feat, fix, refactor, chore, test, docs, style, perf, ci, build, revert" >&2
  echo "   Reçu : $msg" >&2
  refuse
fi

# ─── Hook Claude : l'index est-il déjà celui du commit ? ───
# Les contrôles suivants lisent l'index. Quand la même commande le modifie encore
# (`git add … && git commit`, `-a`, `--amend`, chemins passés au commit), le lire
# maintenant refuserait un commit correct : ils sont laissés au hook Git.
if [[ "$agent_hook" -eq 1 ]]; then
  if [[ "$index_unclear" -eq 1 || "$before" =~ (^|[^[:alnum:]_])git([^[:alnum:]_]|$) ]] \
    || git diff --cached --quiet 2>/dev/null; then
    exit 0
  fi
fi

# ─── Lignes contractuelles du vrai message commit-msg ───
# Le hook agent extrait seulement une approximation de la commande `git commit` :
# il ne peut pas prouver que le message final omet une ligne. Le contrôle reste
# donc borné au mode hook Git, qui fournit le fichier complet du message.
# Lecture du réglage en échec : message tout de suite, refus à la fin du script,
# pour que les contrôles suivants gardent leur comportement et leurs messages.
required_trailers_unreadable=0
if [[ -n "$commit_message_path" ]]; then
  required_trailers_rc=0
  required_trailers="$(project_config_list delivery required_commit_trailers "$repo_root")" || required_trailers_rc=$?
  if [[ "$required_trailers_rc" -ne 0 ]]; then
    echo "❌ Réglage delivery.required_commit_trailers illisible ; commit refusé." >&2
    echo "   Réparer : rendre lisible le fichier de configuration nommé ci-dessus, puis relancer le commit." >&2
    required_trailers_unreadable=1
    required_trailers=""
  fi
  missing_trailers=""
  while IFS= read -r required_prefix; do
    [[ -n "$required_prefix" ]] || continue
    if ! awk -v prefix="$required_prefix" '
      index($0, prefix) == 1 { found=1; exit }
      END { exit found ? 0 : 1 }
    ' "$commit_message_path"; then
      missing_trailers="${missing_trailers}${required_prefix}"$'\n'
    fi
  done <<< "$required_trailers"

  if [[ -n "$missing_trailers" ]]; then
    echo "❌ Message de commit incomplet : ligne contractuelle requise absente." >&2
    while IFS= read -r missing_prefix; do
      [[ -n "$missing_prefix" ]] && echo "   Préfixe attendu : $missing_prefix" >&2
    done <<< "$missing_trailers"
    echo "   Ajoute chaque ligne demandée au message complet puis relance le commit." >&2
    refuse
  fi
fi

# ─── Clé secrète de forme connue dans une ligne ajoutée (workflow/mcp-policy) ───
# Mode hook Git seulement, lignes ajoutées de l'index, liste étroite : AWS, GitHub,
# GitLab, Anthropic, OpenAI (projet), Stripe (production), Slack. Une valeur qui porte
# un marqueur d'exemple passe. Non visées : les clés Google AIza, publiques dans les
# applications mobiles. Un en-tête de clé privée est signalé, pas refusé : une clé de
# test ou une documentation en contient. Fusion, cherry-pick et rebase : une clé déjà
# enregistrée dans le commit rejoué est signalée, une clé ajoutée à la résolution est
# refusée. La valeur n'est jamais réaffichée.
if [[ -n "$commit_message_path" ]] && vcs_has_staging_area; then
  secret_re='(^|[^A-Za-z0-9_])(AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9]{22}_[A-Za-z0-9]{59}|glpat-[A-Za-z0-9_-]{20,}|sk-ant-[a-z0-9]+-[A-Za-z0-9_-]{80,}|sk-proj-[A-Za-z0-9_-]{40,}|sk_live_[A-Za-z0-9]{24,}|xox[bp]-[0-9]{10,}-[0-9]{10,}-[A-Za-z0-9-]{20,})($|[^A-Za-z0-9_])'
  example_re='xxxx|example|fake'
  private_re='-----BEGIN [A-Z ]*PRIVATE KEY-----'
  # added_secret_lines [commit] [-- chemin] : lignes ajoutées suspectes ; code non nul si git échoue.
  added_secret_lines() {
    git diff --cached -M -U0 --no-color --no-ext-diff --no-textconv "$@" 2>/dev/null \
      | { LC_ALL=C grep -aE '^\+' | LC_ALL=C grep -aE -e "$secret_re" -e "$private_re" || true; }
  }
  # Un mot par ligne : un exemple ne masque pas la vraie clé qui le suit.
  secret_values() {
    LC_ALL=C tr -c 'A-Za-z0-9_\n-' '\n' <<<"$1" | LC_ALL=C grep -aoE "$secret_re" \
      | LC_ALL=C grep -aviE "$example_re" || true
  }
  if ! secret_lines="$(added_secret_lines)"; then
    echo "⚠️  Recherche de clés secrètes impossible : lignes ajoutées illisibles." >&2
  else
    secrets="$(secret_values "$secret_lines")"
    secrets_seen="$secrets"
    for replayed in MERGE_HEAD CHERRY_PICK_HEAD REBASE_HEAD; do
      [[ -n "$secrets" ]] && git rev-parse -q --verify "$replayed^{commit}" >/dev/null 2>&1 || continue
      secrets="$(LC_ALL=C grep -Fx -e "$(secret_values "$(added_secret_lines "$replayed")")" <<<"$secrets" || true)"
    done
    if [[ -n "$secrets" ]]; then
      echo "❌ Clé secrète de forme connue dans une ligne ajoutée :" >&2
      while IFS= read -r -d '' secret_path; do
        if LC_ALL=C grep -aF -e "$secrets" >/dev/null <<<"$(added_secret_lines -- ":(top,literal)$secret_path")"; then
          printf '   %s\n' "$secret_path" >&2
        fi
      done < <(git diff --cached --name-only --no-renames --diff-filter=d -z 2>/dev/null)
      echo "   Retirer la clé (variable d'environnement, coffre) et la révoquer si elle a déjà été partagée." >&2
      echo "   Pour un exemple, écrire un marqueur dans la valeur : EXAMPLE, FAKE ou xxxx." >&2
      refuse
    fi
    if [[ -n "$secrets_seen" ]]; then
      echo "⚠️  Le commit rejoué contient déjà une clé secrète de forme connue : la révoquer et la retirer." >&2
    fi
    if LC_ALL=C grep -aE -e "$private_re" >/dev/null <<<"$secret_lines"; then
      echo "⚠️  En-tête de clé privée dans une ligne ajoutée : vérifier que ce n'est pas une vraie clé." >&2
    fi
  fi
fi

# ─── Déclaration des règles métier (workflow/rangement-regles-metier-et-decisions) ───
# Mode hook Git seulement. Ce que le commit enregistre est jugé dans l'index git
# (knowledge.sh --staged lit les fiches ajoutées et l'existence des références
# locales dans l'index, pas sur le disque). Une simple retouche ne déclenche
# jamais l'obligation de déclarer. Fusion, cherry-pick, revert et rebase
# rejouent des fiches déjà acceptées : aucun contrôle. Le verdict est le code de
# retour de knowledge.sh, jamais un texte de sa sortie : 0 conforme, 10 non
# conforme, autre code = contrôle impossible ; dans les deux derniers cas le
# commit s'arrête. Dispense de dépôt : knowledge.rule_declaration: off.
if [[ -n "$commit_message_path" ]] && vcs_has_staging_area && [[ -f "$script_dir/knowledge.sh" ]]; then
  decl_skip=0
  for decl_op in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD; do
    [[ -e "$(git rev-parse --git-path "$decl_op" 2>/dev/null)" ]] && decl_skip=1
  done
  [[ -d "$(git rev-parse --git-path rebase-merge 2>/dev/null)" || -d "$(git rev-parse --git-path rebase-apply 2>/dev/null)" ]] && decl_skip=1
  decl_candidate=0
  if [[ "$decl_skip" -eq 0 ]]; then
    if ! features_vcs_tracked; then
      decl_candidate=1
    else
      # Une lecture de l'index qui échoue compte comme « une fiche peut figurer ».
      decl_staged="$(git -c core.quotepath=off diff --cached --name-only --relative 2>/dev/null)" || decl_candidate=1
      case "$decl_staged" in *"$FEATURES_DIR/"*) decl_candidate=1 ;; esac
      # Une configuration dont la version de travail diffère de l'index peut
      # changer la source des fiches (features.vcs_tracked) : le contrôle tourne.
      decl_cfg="$(git -c core.quotepath=off status --porcelain -- .ai/config.yml .ai/project/config.yml 2>/dev/null)" || decl_candidate=1
      [[ -z "$decl_cfg" ]] || decl_candidate=1
    fi
  fi
  if [[ "$decl_candidate" -eq 1 ]]; then
    decl_rc=0
    decl_out="$(bash "$script_dir/knowledge.sh" check-links --declaration --staged --created --changed 2>&1)" || decl_rc=$?
    if [[ "$decl_rc" -ne 0 ]]; then
      if [[ "$decl_rc" -eq 10 ]]; then
        echo "❌ Règles métier non déclarées ou lien de règle cassé dans une fiche du lot." >&2
      else
        echo "❌ Contrôle de la déclaration des règles métier impossible (code $decl_rc) : le commit s'arrête." >&2
      fi
      printf '%s\n' "$decl_out" >&2
      echo "   Répondre dans external_refs (knowledge_applies, knowledge_proposes ou knowledge_none: \"motif\"), corriger le lien, ou dispenser le dépôt (knowledge.rule_declaration: off), puis relancer le commit." >&2
      refuse
    fi
  fi
fi

# ─── feat: → fiche feature obligatoire ET pertinente ───
type=$(echo "$msg" | sed -E 's/^([a-z]+).*/\1/')
if [[ "$type" == "feat" ]]; then
  staged=$(vcs_staged_paths)
  staged_feature_docs=""
  staged_non_feature=""
  while IFS= read -r staged_path; do
    [[ -n "$staged_path" ]] || continue
    if is_canonical_feature_doc "$staged_path" "$FEATURES_DIR" \
       || is_feature_worklog "$staged_path" "$FEATURES_DIR"; then
      staged_feature_docs="${staged_feature_docs}${staged_path}"$'\n'
    elif is_reserved_feature_doc "$staged_path" "$FEATURES_DIR"; then
      # Les index/logs du mesh ne prouvent pas la documentation d'une feature,
      # mais ne sont pas non plus du code à couvrir par touches:.
      continue
    else
      staged_non_feature="${staged_non_feature}${staged_path}"$'\n'
    fi
  done <<< "$staged"
  # Mode « fiches hors VCS » (core/features-out-of-vcs) : les fiches ne sont
  # jamais dans le delta git, donc « fiche stagée » n'est pas un critère
  # utilisable. On exige à la place qu'une fiche présente sur disque COUVRE
  # (touches:) un des fichiers non-doc stagés.
  features_tracked=1
  features_vcs_tracked || features_tracked=0

  if [[ "$features_tracked" -eq 1 && -z "$staged_feature_docs" ]]; then
    echo "❌ Commit 'feat:' sans fichier feature dans le delta $(vcs_staged_label) ($FEATURES_DIR/)" >&2
    echo "   Toute nouvelle feature DOIT avoir son fichier dans $FEATURES_DIR/<scope>/<id>.md" >&2
    echo "   Utiliser $FEATURE_TEMPLATE comme squelette." >&2
    echo "   Si ce n'est pas une feature, utiliser un autre type : fix/refactor/chore/..." >&2
    refuse
  fi

  if [[ -n "$staged_non_feature" ]]; then
    index_tmp="$(mktemp "${TMPDIR:-/tmp}/aic-commit-features.XXXXXX")"
    cached_index="$(vcs_root)/.ai/.feature-index.json"
    if feature_index_is_fresh "$(vcs_root)/$FEATURES_DIR" "$cached_index" \
        "$(vcs_root)/.ai/.feature-index.checked" "$(vcs_root)" readonly \
      && cp "$cached_index" "$index_tmp" 2>/dev/null; then
      :  # cache frais réutilisé : pas de reconstruction complète dans un hook à 5 s
    elif ! bash "$script_dir/build-feature-index.sh" > "$index_tmp" 2>/dev/null; then
      echo "❌ Commit 'feat:' : impossible de générer l'index temporaire pour vérifier la fiche liée." >&2
      echo "   Pour lire l'erreur : bash .ai/scripts/build-feature-index.sh" >&2
      exit 1
    fi

    relevant_doc=0
    while IFS= read -r rel; do
      [[ -z "$rel" ]] && continue
      while IFS=$'\t' read -r scope id feature_path; do
        [[ -z "$scope" || -z "$id" || -z "$feature_path" ]] && continue
        worklog_path="$(dirname "$feature_path")/$id.worklog.md"
        if [[ "$features_tracked" -eq 0 ]]; then
          # Hors VCS : la seule preuve disponible est la présence sur disque
          # d'une fiche dont touches: couvre ce fichier.
          if [[ -f "$feature_path" ]]; then
            relevant_doc=1
            break 2
          fi
          continue
        fi
        if grep -Fxq "$feature_path" <<<"$staged_feature_docs" \
          || grep -Fxq "$worklog_path" <<<"$staged_feature_docs"; then
          relevant_doc=1
          break 2
        fi
      done < <(features_matching_path "$index_tmp" "$rel")
    done <<< "$staged_non_feature"

    if [[ "$relevant_doc" -ne 1 ]]; then
      if [[ "$features_tracked" -eq 0 ]]; then
        echo "❌ Commit 'feat:' : aucune fiche ne couvre les fichiers stagés ($FEATURES_DIR/, mode « fiches hors VCS »)." >&2
        echo "   Crée ou complète la fiche dont touches: couvre le fichier modifié." >&2
        echo "   Si le changement est purement documentaire, utiliser docs: plutôt que feat:." >&2
      else
        echo "❌ Commit 'feat:' avec fiche feature $(vcs_staged_label), mais aucune ne couvre les fichiers non-doc du commit." >&2
        echo "   Mets à jour la fiche dont touches: couvre le fichier modifié, ou corrige touches:." >&2
        echo "   Si le changement est purement documentaire, utiliser docs: plutôt que feat:." >&2
      fi
      refuse
    fi
  fi
fi

# Code 1 : fiche à compléter. Autre code : contrôle en panne. Sortie sur stderr, seule lue par
# Claude Code quand un hook refuse.
freshness_rc=0
bash "$script_dir/check-feature-freshness.sh" --staged --strict >&2 || freshness_rc=$?
case "$freshness_rc" in
  0) ;;
  1) refuse ;;
  *) echo "❌ Contrôle des fiches en panne (code $freshness_rc)." >&2; exit 1 ;;
esac

# ─── Barrière de livraison (quality/review-evidence-gate) ───
# Dernière étape du mode hook Git : elle signale ce qui manque et tient son journal. Seul le code 10
# refuse, et il n'existe que sous le réglage « refuse ». Une barrière absente ou en panne ne refuse
# un commit que sous ce même réglage, ou si ce réglage ne se lit pas : dans le doute, refus.
if [[ -n "$commit_message_path" ]] && [[ "$(vcs_provider)" == git ]]; then
  barrier_rc=0
  bash "$script_dir/check-delivery-barrier.sh" check --staged --hook >&2 </dev/null || barrier_rc=$?
  [[ "$barrier_rc" -ne 10 ]] || refuse
  if [[ "$barrier_rc" -ne 0 ]]; then
    barrier_mode_rc=0
    barrier_mode="$(project_config_scalar delivery barrier "" "$repo_root")" || barrier_mode_rc=$?
    if [[ "$barrier_mode_rc" -ne 0 ]]; then
      echo "BARRIERE: indisponible (code $barrier_rc) et réglage delivery.barrier illisible ; commit refusé." >&2
      echo "   Réparer : rendre lisible le fichier de configuration nommé ci-dessus, puis relancer le commit." >&2
      echo "   Passer quand même : git commit --no-verify, qui saute aussi les autres contrôles du commit." >&2
      refuse
    fi
    if [[ "$barrier_mode" == refuse ]]; then
      echo "BARRIERE: indisponible (code $barrier_rc) ; commit refusé (delivery.barrier: refuse)." >&2
      refuse
    fi
    echo "BARRIERE: indisponible (code $barrier_rc) ; le commit reste accepté, sans ligne au journal." >&2
  fi
fi

[[ "$required_trailers_unreadable" -eq 0 ]] || refuse
exit 0
