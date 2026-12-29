#!/bin/bash
# features-for-path.sh — Trouve les features qui référencent un path donné.
#
# Lit `.ai/.feature-index.json` (compilé par build-feature-index.sh) et retourne
# les features dont au moins une entrée `touches:` matche le path.
#
# Modes :
#   - CLI : bash features-for-path.sh <path>
#           Sortie texte, exit 0 si trouvé, exit 1 sinon.
#           Option : --with-docs injecte les fiches liées (utile hors Claude).
#   - Claude PreToolUse hook : JSON sur stdin {tool_name, tool_input.file_path},
#           écrit un JSON avec hookSpecificOutput.additionalContext.
#
# Globs supportés : * ? [abc] et ** (si bash ≥4 ; sinon ** = *).
#
# Debug : AI_CONTEXT_DEBUG=1 bash features-for-path.sh <path>
#
# Bornes d'injection :
#   AI_CONTEXT_INJECT_FEATURE_DOCS=0       désactive les extraits docs en hook.
#   AI_CONTEXT_FEATURE_DOC_MAX_CHARS=10000 budget total des extraits.
#     En mode hook, ramené à la place restante sous hook_output_cap (sortie entière).
#   AI_CONTEXT_FEATURE_DOC_PER_DOC_CHARS=3000 budget par fiche.
#   AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0 désactive la dédup par session
#                                          (corps de fiche réinjecté à chaque appel).

set -euo pipefail

# Dossiers calculés sans sous-processus (sous Git Bash, chaque processus peut
# coûter plusieurs secondes et ce hook en a 3) ; les listes du schéma, inutiles
# ici, ne sont lues qu'à la demande.
case "$0" in
  */*) script_dir="${0%/*}" ;;
  *) script_dir=. ;;
esac
[[ -n "$script_dir" ]] || script_dir=/
# shellcheck source=_lib.sh
AI_CONTEXT_LAZY_SCHEMA_ENUMS=1 . "$script_dir/_lib.sh"
_aic_script_dirs_to script_dir repo_root "$0"

require_cmd jq
enable_globstar

features_dir="$repo_root/$AI_CONTEXT_FEATURES_DIR"
index_file="$repo_root/.ai/.feature-index.json"
# Index réel, même après snapshot_index (qui fait pointer index_file sur une copie).
index_file_live="$index_file"
checked_file="$repo_root/.ai/.feature-index.checked"
index_snapshot=""

cleanup_index_snapshot() {
  [[ -n "${index_snapshot:-}" && -f "$index_snapshot" ]] && rm -f "$index_snapshot" 2>/dev/null || true
}

trap cleanup_index_snapshot EXIT

# Hook PreToolUse (délai 3 s) : jamais de reconstruction synchrone d'un index
# périmé. Elle part en arrière-plan et on répond avec l'ancien index plutôt que
# d'être tué avant publication, tour après tour. Index absent : même mécanique,
# puis état explicite « en cours de construction » (jamais une réponse vide muette). En ligne de commande (humain, revue,
# script) il n'y a pas de délai à tenir : reconstruction synchrone, fermée en
# cas d'échec, pour ne jamais répondre sur un maillage périmé.
ensure_index() {
  if [[ "$mode" == "hook" ]]; then
    # Contrôle sans sous-processus d'abord ; « je ne sais pas » (Bash ancien,
    # fiche plus récente, liste changée) : contrôle complet, comme avant.
    if _aic_feature_index_quick_fresh "$features_dir" "$index_file" "$checked_file" "$repo_root"; then
      return 0
    fi
    if ! feature_index_refresh_bounded "$features_dir" "$index_file" "$checked_file" "$repo_root" "$script_dir"; then
      log_debug "index périmé, reconstruction en cours ; ancien index utilisé"
    fi
    return 0
  fi
  if feature_index_is_fresh "$features_dir" "$index_file" "$checked_file" "$repo_root"; then
    return 0
  fi
  log_debug "index absent ou snapshot obsolète, rebuild"
  bash "$script_dir/build-feature-index.sh" --write
  feature_index_is_fresh "$features_dir" "$index_file" "$checked_file" "$repo_root"
}

snapshot_index() {
  [[ -f "$index_file" ]] || return 0
  index_snapshot="$(mktemp "${TMPDIR:-/tmp}/ai-context-feature-index-snapshot.XXXXXX" 2>/dev/null || true)"
  [[ -n "$index_snapshot" ]] || return 0
  if cp "$index_file" "$index_snapshot" 2>/dev/null; then
    index_file="$index_snapshot"
  else
    rm -f "$index_snapshot" 2>/dev/null || true
    index_snapshot=""
  fi
}

feature_keys=""
feature_context=""
feature_context_truncated=0
feature_doc_max_chars="${AI_CONTEXT_FEATURE_DOC_MAX_CHARS:-10000}"
feature_doc_per_doc_chars="${AI_CONTEXT_FEATURE_DOC_PER_DOC_CHARS:-3000}"
# Valeur non numérique : retour au défaut, une seule fois, pour les deux modes.
[[ "$feature_doc_max_chars" =~ ^[0-9]+$ ]] || feature_doc_max_chars=10000
[[ "$feature_doc_per_doc_chars" =~ ^[0-9]+$ ]] || feature_doc_per_doc_chars=3000
# Plafond de la sortie entière en mode hook. Claude Code remplace toute sortie de
# hook de plus de 10 000 caractères par un aperçu de 2 Ko : le corps des fiches
# est alors perdu, alors que la mémoire de session les tient pour injectées
# (mesuré le 2026-12-09 : 9 999 caractères passent, 10 001 sont remplacés).
# Compté en octets : une sortie sous ce plafond l'est a fortiori en caractères.
hook_output_cap=9500
context_relevance_log_file="$repo_root/.ai/.context-relevance.jsonl"
relevance_rank_last="${AI_CONTEXT_RELEVANCE_RANK_LAST:-50}"
relevance_rank_min_injected="${AI_CONTEXT_RELEVANCE_RANK_MIN_INJECTED:-3}"

load_relevance_rank_penalties() {
  [[ "${AI_CONTEXT_RELEVANCE_DISABLED:-0}" == "1" ]] && return 0
  [[ "${AI_CONTEXT_RELEVANCE_RANKING:-1}" == "0" ]] && return 0
  [[ -f "$context_relevance_log_file" ]] || return 0
  command -v jq >/dev/null 2>&1 || return 0

  [[ "$relevance_rank_last" =~ ^[0-9]+$ ]] || relevance_rank_last=50
  [[ "$relevance_rank_min_injected" =~ ^[0-9]+$ ]] || relevance_rank_min_injected=3
  [[ "$relevance_rank_last" -gt 0 && "$relevance_rank_min_injected" -gt 0 ]] || return 0

  jq -rs --argjson last "$relevance_rank_last" --argjson min "$relevance_rank_min_injected" '
    [.[] | select(type == "object" and .event == "summary")]
    | (if length > $last then .[(length - $last):] else . end)
    | reduce .[] as $s ({};
        reduce (($s.injected_features // [])[]) as $f (.;
          .[$f].injected = ((.[$f].injected // 0) + 1)
        )
        | reduce (($s.intersection // [])[]) as $f (.;
          .[$f].intersection = ((.[$f].intersection // 0) + 1)
        )
      )
    | to_entries[]
    | (.value.injected // 0) as $injected
    | (.value.intersection // 0) as $intersection
    | select($injected >= $min and $intersection == 0)
    | [.key, 1, $injected, $intersection]
    | @tsv
  ' "$context_relevance_log_file" 2>/dev/null || true
}

_ffp_nl=$'\n'
_ffp_fs=$'\036'

seen_feature_key() {
  [[ "$_ffp_nl$feature_keys" == *"$_ffp_nl$1$_ffp_nl"* ]]
}

# Table des fiches, lue par un seul jq (auparavant un jq par fiche et par
# question) : une ligne « clé 0x1e path 0x1e dépendances séparées par 0x1f ».
# Mêmes valeurs que les requêtes d'origine pour des textes sans retour à la
# ligne ni séparateur 0x1e/0x1f (contrat de l'index). Seules y entrent les fiches
# retenues (`feature_table_seeds`) et leurs dépendances, de proche en proche :
# chercher en bash dans la table de 700 fiches prenait une demi-seconde par clé.
feature_table_seeds=""
feature_table=""
feature_table_loaded=0
load_feature_table() {
  [[ "$feature_table_loaded" == "1" ]] && return 0
  feature_table_loaded=1
  feature_table=$(jq -r --arg seeds "$feature_table_seeds" '
    def deps: try [(.depends_on // [])[] | tostring] catch [];
    . as $index
    | [.features[] | {key: (.scope + "/" + .id), deps: deps}] as $all
    | (reduce $all[] as $f ({}; .[$f.key] += $f.deps)) as $graph
    | {seen: {}, todo: ($seeds | split("\n"))}
    | until(.todo == [];
        .seen as $seen
        | [.todo[] | select($seen[.] | not)] as $new
        | {seen: (reduce $new[] as $k ($seen; .[$k] = true)), todo: [$new[] | $graph[.] // [] | .[]]})
    | .seen as $wanted
    | $index.features[]
    | select($wanted[.scope + "/" + .id])
    | [(.scope + "/" + .id), ((.path // "") | tostring),
       (deps | join("\u001f"))]
    | join("\u001e")
  ' "$index_file" 2>/dev/null) || feature_table=""
}

# feature_lookup <clé> — _ffp_path : premier path non vide de la clé, comme
# `.path // empty | head -1` ; _ffp_deps : ses dépendances, une par ligne.
feature_lookup() {
  local key="$1" rest row
  _ffp_path="" _ffp_deps=""
  load_feature_table
  rest="$_ffp_nl$feature_table"
  while [[ "$rest" == *"$_ffp_nl$key$_ffp_fs"* ]]; do
    rest="${rest#*"$_ffp_nl$key$_ffp_fs"}"
    row="${rest%%"$_ffp_nl"*}"
    [[ -n "$_ffp_path" ]] || _ffp_path="${row%%"$_ffp_fs"*}"
    row="${row#*"$_ffp_fs"}"
    [[ -z "$row" ]] || _ffp_deps+="${row//$'\037'/$_ffp_nl}$_ffp_nl"
  done
}

add_feature_key() {
  local key="$1" deps dep
  [[ -z "$key" ]] && return 0
  if seen_feature_key "$key"; then
    return 0
  fi
  feature_keys+="$key"$'\n'

  feature_lookup "$key"
  deps="$_ffp_deps"
  while IFS= read -r dep; do
    [[ -z "$dep" || "$dep" == "null" ]] && continue
    add_feature_key "$dep"
  done <<< "$deps"
}

# ─── Dédup d'injection par session ───
# En hook, chaque édition d'un path couvert réinjecte le corps entier des mêmes
# fiches. On mémorise par (session, fiche) le dernier extrait injecté : le corps
# part une seule fois par session ; tant que le fichier commence par cet extrait
# et que l'extrait demandé en est un préfixe, seul un rappel court est émis.
# Hook uniquement (session_id requis) : le mode CLI garde le corps complet.
dedup_session_dir=""

init_doc_dedup_state() {
  dedup_session_dir=""
  [[ "${AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP:-1}" == "0" ]] && return 0
  [[ -n "${hook_session_id:-}" ]] || return 0

  local base dir
  base="$repo_root/.ai/.session-injected-docs"
  dir="$base/$(sanitize_state_token "$hook_session_id")"
  if [[ ! -d "$dir" ]]; then
    mkdir -p "$dir" 2>/dev/null || return 0
    # Premier appel de la session : purge best-effort des sessions mortes.
    find "$base" -mindepth 1 -maxdepth 1 -type d -mtime +2 -exec rm -rf {} + 2>/dev/null || true
  fi
  [[ -w "$dir" ]] || return 0
  dedup_session_dir="$dir"
}

# Mémoire par (session, fiche) : le dernier extrait réellement injecté.
# Verrou (_aic_lock_take) : lecture, décision et écriture ne
# s'entrelacent pas entre deux appels simultanés. Sans verrou obtenu, la mémoire
# n'est pas modifiée : au pire une réinjection, jamais un contenu masqué.
feature_seen_lock() {
  local lock="$1" lock_mtime now began=$SECONDS
  while ! _aic_lock_take "$lock"; do
    # Verrou orphelin (processus interrompu) : repris au-delà de 10 secondes,
    # bien plus que la durée d'un appel normal.
    lock_mtime=$(stat -c %Y "$lock" 2>/dev/null || stat -f %m "$lock" 2>/dev/null || echo "")
    now=$(date +%s)
    # On ne recommence aussitôt que si la reprise réussit : un verrou ancien
    # impossible à retirer (dossier non vide) épuise le délai.
    if [[ -n "$lock_mtime" && $((now - lock_mtime)) -gt 10 ]] && _aic_lock_drop "$lock"; then
      continue
    fi
    # Borné en temps, entre 1 et 2 secondes, et non en essais : 25 essais duraient
    # 0,7 seconde sur une machine rapide, et plus que les 3 secondes accordées au
    # rappel sur une machine lente.
    [[ $((SECONDS - began)) -ge 2 ]] && return 1
    sleep 0.02
  done
  return 0
}

# _ft_fences_even <texte> — nombre pair de ``` (aucun bloc de code ouvert). Ligne par
# ligne : sous Bash 3.2, `${texte//.../}` sur 100 Ko prenait plus de 7 secondes.
_ft_fences_even() {
  local _ffe_line _ffe_rest _ffe_odd=0
  [[ "$1" == *\`\`\`* ]] || return 0
  while IFS= read -r _ffe_line; do
    [[ "$_ffe_line" == *\`\`\`* ]] || continue
    _ffe_rest="${_ffe_line//\`\`\`/}"
    _ffe_odd=$(((_ffe_odd + (${#_ffe_line} - ${#_ffe_rest}) / 3) % 2))
  done <<< "$1"
  [[ "$_ffe_odd" -eq 0 ]]
}

# feature_text_to <var> <fichier> — texte utile de la fiche, sans sous-processus :
# état et reprise en une ligne, puis Résumé, Invariants et Décisions, puis le reste
# du corps dans son ordre. Le frontmatter (liste des chemins, mots-clés) n'aide pas
# à modifier un fichier : il occupait plus de la moitié de chaque extrait. Fiche
# sans frontmatter ou sans ces sections : texte dans l'ordre du fichier.
feature_text_to() {
  local LC_ALL=C _ft_raw _ft_front="" _ft_body _ft_meta="" _ft_line _ft_name _ft_rest _ft_section _ft_first=""
  _aic_read_file_to _ft_raw "$2" 200000 || return 1
  # Même lenteur de Bash 3.2 sur un fichier aux fins de ligne Windows : `tr` à la place.
  if [[ "$_ft_raw" == *$'\r'* ]]; then
    if _aic_bash_at_least 4 1; then
      _ft_raw="${_ft_raw//$'\r'/}"
    else
      _ft_raw="$(printf '%s' "$_ft_raw" | tr -d '\r'; printf x)"
      _ft_raw="${_ft_raw%x}"
    fi
  fi
  _ft_body="$_ft_raw"
  if [[ "$_ft_raw" == $'---\n'* && "$_ft_raw" == *$'\n---\n'* ]]; then
    _ft_front="${_ft_raw%%$'\n---\n'*}"
    _ft_body="${_ft_raw:$((${#_ft_front} + 5))}"
    while IFS= read -r _ft_line; do
      case "$_ft_line" in
        "status: "*) _ft_meta="statut : ${_ft_line#status: }" ;;
        "  resume_hint: "*)
          _ft_line="${_ft_line#  resume_hint: }"
          [[ -z "$_ft_line" || "$_ft_line" == '""' ]] || _ft_meta+=" ; reprise : $_ft_line" ;;
      esac
    done <<< "$_ft_front"
    [[ -z "$_ft_meta" ]] || _ft_meta+=$'\n'
  fi
  for _ft_name in Résumé Invariants Décisions; do
    [[ "$_ft_body" == *$'\n## '"$_ft_name"$'\n'* ]] || continue
    _ft_rest="${_ft_body%%$'\n## '"$_ft_name"$'\n'*}"
    _ft_section="${_ft_body:$((${#_ft_rest} + 1))}"
    if [[ "$_ft_section" == *$'\n## '* ]]; then
      _ft_section="${_ft_section%%$'\n## '*}"
    fi
    # Titre ou coupure dans un bloc de code (``` ouvert) : ordre du fichier gardé.
    _ft_fences_even "$_ft_rest" || continue
    _ft_fences_even "$_ft_section" || continue
    _ft_body="$_ft_rest${_ft_body:$((${#_ft_rest} + 1 + ${#_ft_section}))}"
    _ft_first+="${_ft_section%$'\n'}"$'\n\n'
  done
  printf -v "$1" '%s' "$_ft_meta$_ft_first$_ft_body"
}

# Vrai si la mémoire `$1` couvre l'extrait `$3` du texte utile `$2` : ce texte
# commence toujours exactement par l'extrait mémorisé (une modification ou une
# troncature dans cette partie invalide la mémoire) et l'extrait demandé en est
# un préfixe.
feature_seen_matches() {
  local LC_ALL=C seen
  _aic_read_file_to seen "$1" || return 1
  [[ -n "$seen" ]] || return 1
  [[ "${2:0:${#seen}}" == "$seen" && "${seen:0:${#3}}" == "$3" ]]
}

# feature_cut_to <var> <texte> <octets> — début du texte, compté en octets.
feature_cut_to() {
  local LC_ALL=C
  printf -v "$1" '%s' "${2:0:$3}"
}

load_feature_context() {
  feature_context=""
  feature_context_truncated=0

  [[ "${AI_CONTEXT_INJECT_FEATURE_DOCS:-1}" == "0" ]] && return 0
  [[ -f "$index_file" ]] || return 0
  [[ "$feature_doc_max_chars" -gt 0 && "$feature_doc_per_doc_chars" -gt 0 ]] || return 0

  init_doc_dedup_state

  # L'introduction et la note de troncature font partie de la sortie bornée :
  # leur taille est retirée du budget avant toute fiche.
  local context_intro context_note context_max
  context_intro=$'\nContexte feature injecté juste-à-temps (features directes + depends_on ; borné) :\n'
  context_note=$'\nNote : contexte tronqué par budget. Si la décision dépend du détail, lis la fiche complète avant d'\''écrire.\n'
  _aic_byte_len_to context_max "$context_intro$context_note"
  context_max=$((feature_doc_max_chars - context_max))

  local key path abs_path header excerpt remaining doc_budget excerpt_len current_len
  local excerpt_raw doc_text seen_file seen_tmp seen_locked
  local rules_all rules_kept rules_dropped rules_room rules_len rule_line line_len rule_marker header_len reminder
  while IFS= read -r key; do
    [[ -n "$key" ]] || continue
    _aic_byte_len_to current_len "$feature_context"
    remaining=$((context_max - current_len))
    if [[ "$remaining" -le 200 ]]; then
      feature_context_truncated=1
      break
    fi

    feature_lookup "$key"
    path="$_ffp_path"
    [[ -n "$path" ]] || continue
    if ! is_path_within_repo "$path"; then
      continue
    fi
    abs_path="$repo_root/$path"
    [[ -f "$abs_path" ]] || continue

    header=$'\n''--- '"$key"' ('"$path"$') ---\n'
    # --with-docs (CLI) seulement : une ligne par règle métier liée à la fiche,
    # jamais dans le rappel injecté par le hook. Ces lignes comptent dans le
    # budget : celles qui ne tiennent pas (300 octets gardés pour l'extrait)
    # sont remplacées par un marqueur qui dit combien manquent.
    rules_len=0
    if [[ "$with_docs" == "1" ]]; then
      rules_all="$(jq -r --arg key "$key" '
        def uris: if type == "array" then map(tostring)
          elif type == "string" then (ltrimstr("[") | rtrimstr("]") | split(",") | map(gsub("^[\\s\"'"'"']+|[\\s\"'"'"']+$"; "")))
          else [] end | map(select(length > 0));
        .features[] | select((.scope + "/" + .id) == $key)
        | (.external_refs // {}) as $r | select(($r | type) == "object")
        | (($r.knowledge_applies // null) | uris[] | "règle appliquée : " + .),
          (($r.knowledge_proposes // null) | uris[] | "changement de règle proposé : " + .)
      ' "$index_file" 2>/dev/null)"
      rules_kept=""
      rules_dropped=0
      rules_room=$((remaining - $(printf '%s' "$header" | wc -c | tr -d ' ') - 300))
      while IFS= read -r rule_line; do
        [[ -n "$rule_line" ]] || continue
        line_len=$(printf '%s\n' "$rule_line" | wc -c | tr -d ' ')
        if [[ $((rules_len + line_len)) -le "$rules_room" ]]; then
          rules_kept+="$rule_line"$'\n'
          rules_len=$((rules_len + line_len))
        else
          rules_dropped=$((rules_dropped + 1))
        fi
      done <<< "$rules_all"
      if [[ "$rules_dropped" -gt 0 ]]; then
        rule_marker="[... $rules_dropped règle(s) liée(s) non affichée(s) par budget : lis la fiche ...]"$'\n'
        rules_kept+="$rule_marker"
        rules_len=$((rules_len + $(printf '%s' "$rule_marker" | wc -c | tr -d ' ')))
        feature_context_truncated=1
      fi
      header+="$rules_kept"
      [[ "$header" == *$'\n' ]] || header+=$'\n'
    fi
    # L'en-tête (lignes de règles comprises) et le marqueur de troncature
    # (30 octets réservés) comptent dans le budget, comme l'extrait.
    _aic_byte_len_to header_len "$header"
    doc_budget="$feature_doc_per_doc_chars"
    if [[ "$doc_budget" -gt $((remaining - header_len - 30)) ]]; then
      doc_budget=$((remaining - header_len - 30))
    fi
    if [[ "$doc_budget" -le 0 ]]; then
      feature_context_truncated=1
      break
    fi
    # Extrait brut (retours à la ligne finaux conservés) pour la mémoire ; la
    # version affichée les retire comme auparavant.
    doc_text=""
    feature_text_to doc_text "$abs_path" || doc_text=""
    feature_cut_to excerpt_raw "$doc_text" "$doc_budget"
    excerpt="${excerpt_raw%"${excerpt_raw##*[!$'\n']}"}"
    _aic_byte_len_to excerpt_len "$excerpt"
    [[ -n "$excerpt" ]] || continue

    # Déjà vu si (1) le texte utile commence toujours exactement par l'extrait
    # mémorisé — une fiche modifiée ou raccourcie dans cette partie est
    # réinjectée, quelle que soit sa date — et (2) l'extrait courant est un
    # préfixe de cet extrait mémorisé (budget égal ou plus petit).
    seen_file=""
    seen_locked=0
    if [[ -n "$dedup_session_dir" ]]; then
      _aic_sanitize_state_token_to seen_file "$key"
      seen_file="$dedup_session_dir/$seen_file.seen"
      # Décision prise sous verrou : de deux appels simultanés, un seul injecte
      # le corps, l'autre émet le rappel. Sans verrou, injection complète sans
      # toucher à la mémoire (au pire un doublon, jamais un contenu masqué).
      if feature_seen_lock "$seen_file.lock"; then
        seen_locked=1
        if [[ -f "$seen_file" ]] && feature_seen_matches "$seen_file" "$doc_text" "$excerpt_raw"; then
          _aic_lock_drop "$seen_file.lock" || true
          reminder=$'\n''--- '"$key"' ('"$path"') — fiche déjà injectée plus haut dans cette session ; relis-la si la décision en dépend ---'$'\n'
          _aic_byte_len_to line_len "$reminder"
          if [[ "$line_len" -gt "$remaining" ]]; then
            feature_context_truncated=1
            break
          fi
          feature_context+="$reminder"
          continue
        fi
      fi
    fi

    feature_context+="$header$excerpt"$'\n'
    if [[ "$seen_locked" -eq 1 ]]; then
      # Nom propre au processus, sans lancer `mktemp` : le verrou est tenu moins longtemps.
      seen_tmp="$dedup_session_dir/.seen.$$"
      if { printf '%s' "$excerpt_raw" > "$seen_tmp"; } 2>/dev/null; then
        mv -f "$seen_tmp" "$seen_file" 2>/dev/null || rm -f "$seen_tmp"
      else
        rm -f "$seen_tmp"
      fi
      _aic_lock_drop "$seen_file.lock" || true
    fi
    if [[ "$excerpt_len" -ge "$doc_budget" ]]; then
      feature_context+=$'[... extrait tronqué ...]\n'
      feature_context_truncated=1
    fi
  done <<< "$feature_keys"

  if [[ -n "$feature_context" ]]; then
    feature_context="$context_intro$feature_context"
    if [[ "$feature_context_truncated" == "1" ]]; then
      feature_context+="$context_note"
    fi
  fi
}

# ─── Détection du mode ───
target_path=""
mode="cli"
with_docs=0
strict_flag=0
hook_session_id=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --with-docs|--docs)
      with_docs=1
      shift
      ;;
    --no-docs)
      AI_CONTEXT_INJECT_FEATURE_DOCS=0
      shift
      ;;
    --strict)
      strict_flag=1
      shift
      ;;
    -*)
      echo "Usage : $0 [--with-docs] [--no-docs] [--strict] <path>" >&2
      exit 2
      ;;
    *)
      target_path="$1"
      shift
      ;;
  esac
done

# Mappe --strict ou env var vers _FEATURES_MATCHING_POLICY (Niveau 2 wrapper :
# best-effort par défaut, strict opt-in).
if [[ "$strict_flag" == "1" || "${AI_CONTEXT_FEATURES_STRICT:-0}" == "1" ]]; then
  export _FEATURES_MATCHING_POLICY=strict
fi

if [[ -n "$target_path" ]]; then
  mode="cli"
elif [[ ! -t 0 ]]; then
  mode="hook"
  payload=$(cat)
  # Un seul jq pour les trois champs. Payload que jq refuse : les commandes
  # d'origine, qui échouent comme avant (set -e).
  if _aic_hook_payload_read "$payload"; then
    tool_name="$_AIC_HP_TOOL_NAME"
    target_path="$_AIC_HP_TARGET"
    hook_session_id="$_AIC_HP_SESSION_ID"
  else
    tool_name=$(echo "$payload" | jq -r '.tool_name // ""')
    target_path=$(echo "$payload" | jq -r '.tool_input.file_path // .tool_input.path // ""')
    # Identité de session : clé de la dédup d'injection (absente en CLI ⇒ dédup off).
    hook_session_id=$(echo "$payload" | jq -r '.session_id // ""')
  fi
  case "$tool_name" in
    Write|Edit|MultiEdit) ;;
    *) exit 0 ;;
  esac
fi

if [[ -z "$target_path" ]]; then
  [[ "$mode" == "cli" ]] && { echo "Usage : $0 <path>" >&2; exit 2; }
  exit 0
fi

# Chemin relatif au dépôt, y compris pour un chemin Windows (C:\…, C:/…) que
# Claude Code transmet sous Git Bash ; tout autre chemin, comme avant.
_aic_repo_rel_path_to rel_path "$repo_root" "$target_path"
log_debug "mode=$mode rel_path=$rel_path"

_aic_epoch_to start_ts
ensure_index
if [[ "$mode" == "hook" ]] && ! feature_index_is_usable "$index_file"; then
  # Aucun index et reconstruction détachée en cours : état explicite plutôt qu'une
  # réponse vide qui laisserait croire qu'aucune fiche ne couvre ce fichier.
  jq -nc '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:"⚠️ Index des fiches en cours de construction (premier lancement) : fiches associées indisponibles pour cette édition. Relis la fiche concernée avec `bash .ai/scripts/features-for-path.sh <chemin>` (reconstruction synchrone) avant d écrire."}}'
  exit 0
fi
snapshot_index

# ─── Lookup dans l'index avec ranking par spécificité ───
matches=""
omitted_count=0
top_k="${AI_CONTEXT_FEATURES_TOP_K:-3}"
[[ "$top_k" =~ ^[0-9]+$ ]] || top_k=3

if [[ -f "$index_file" ]]; then
  # Récupère matches enrichis (scope, id, feature_path, touch_matched), score chaque
  # touch, garde le meilleur par feature, trie globalement, top-K.
  ranked_lines=""
  declare_feature_key_seen=""
  best_per_feature=""
  relevance_penalties=""
  ranked_rc=0

  # Capture la sortie ET le code retour de features_matching_path_ranked
  # (rc=2 si pattern unsupported en mode strict, propagé par le matcher).
  # Capture aussi stderr pour extraire les unsupported patterns (best-effort).
  stderr_tmp=$(mktemp 2>/dev/null || echo "")
  if [[ -n "$stderr_tmp" ]]; then
    ranked_output=$(features_matching_path_ranked "$index_file" "$rel_path" 2>"$stderr_tmp"); ranked_rc=$?
    # Re-print stderr pour préserver l'output utilisateur/agent.
    cat "$stderr_tmp" >&2 2>/dev/null || true
  else
    ranked_output=$(features_matching_path_ranked "$index_file" "$rel_path"); ranked_rc=$?
  fi

  relevance_penalties=$(load_relevance_rank_penalties)

  while IFS=$'\t' read -r scope id fpath touch; do
    [[ -z "$scope" ]] && continue
    score_line=$(_score_touch_pattern "$touch")
    IFS=$'\t' read -r tier plen wcs <<< "$score_line"
    # ligne intermédiaire : tier\tplen\twcs\tscope\tid\tfpath\ttouch
    best_per_feature+="$tier"$'\t'"$plen"$'\t'"$wcs"$'\t'"$scope"$'\t'"$id"$'\t'"$fpath"$'\t'"$touch"$'\n'
  done <<< "$ranked_output"

  if [[ -n "$best_per_feature" ]]; then
    # Garde le meilleur score par feature (scope/id) : tri sur score puis dédup par scope/id.
    # Tri : tier desc, plen desc, wcs asc, pénalité tracker asc, scope/id asc.
    # La pénalité ne remplace pas la spécificité : elle départage les features
    # équivalentes quand le tracker les observe injectées sans intersection.
    ranked_lines=$(
      {
        printf '%s\n' "$relevance_penalties"
        printf '__AIC_MATCHES__\n'
        printf '%s' "$best_per_feature"
      } | awk -F'\t' '
        BEGIN { OFS=FS; mode="penalties" }
        $0 == "__AIC_MATCHES__" { mode="matches"; next }
        mode == "penalties" && NF >= 2 { penalty[$1] = $2; next }
        mode == "matches" && NF >= 7 {
          key = $4 "/" $5
          p = ((key in penalty) ? penalty[key] : 0)
          print $1, $2, $3, p, $4, $5, $6, $7
        }
      ' | sort -t$'\t' -k1,1nr -k2,2nr -k3,3n -k4,4n -k5,5 -k6,6 \
        | awk -F'\t' '!seen[$5 "/" $6]++'
    )

    # Compte total avant top-K
    total_count=$(printf '%s' "$ranked_lines" | grep -c '^' || true)
    [[ -z "$total_count" ]] && total_count=0

    # Top-K
    kept_lines=$(printf '%s' "$ranked_lines" | awk -v n="$top_k" 'NR<=n')
    if [[ "$total_count" -gt "$top_k" ]]; then
      omitted_count=$((total_count - top_k))
    fi

    # Construit la sortie matches + add_feature_key sur chaque feature gardée
    while IFS=$'\t' read -r tier plen wcs relevance_penalty scope id fpath touch; do
      [[ -z "$scope" ]] || feature_table_seeds+="$scope/$id"$'\n'
    done <<< "$kept_lines"
    while IFS=$'\t' read -r tier plen wcs relevance_penalty scope id fpath touch; do
      [[ -z "$scope" ]] && continue
      matches+="  • ${scope}/${id} (${fpath})"$'\n'
      add_feature_key "${scope}/${id}"
    done <<< "$kept_lines"

    if [[ "$omitted_count" -gt 0 ]]; then
      matches+="  • _(${omitted_count} feature(s) supplémentaire(s) omise(s) par ranking top-${top_k})_"$'\n'
    fi
  fi
fi

_aic_epoch_to end_ts
log_debug "durée lookup touches : $((end_ts - start_ts))s"

# ─── Helper : log event "inject" pour le tracker (best-effort) ───
# N'est appelé que dans le bloc hook (Finding 1 Codex : éviter faux injects en CLI).
# Doit être invoqué APRÈS load_feature_context pour que truncated soit à jour
# (Finding 3 Codex).
log_inject_event() {
  {
    local direct_json injected_json dep_json index_mtime truncated_str unsupported_json log_tool
    direct_json='[]'
    if [[ -n "${kept_lines:-}" ]]; then
      direct_json=$(printf '%s' "$kept_lines" | awk -F'\t' '$5 != "" && $6 != "" {print $5 "/" $6}' \
        | jq -Rsc 'split("\n") | map(select(length > 0))' 2>/dev/null) || direct_json='[]'
    fi
    injected_json='[]'
    if [[ -n "${feature_keys:-}" ]]; then
      injected_json=$(printf '%s' "$feature_keys" | jq -Rsc 'split("\n") | map(select(length > 0))' 2>/dev/null) || injected_json='[]'
    fi
    dep_json=$(jq -nc --argjson all "$injected_json" --argjson direct "$direct_json" \
      '$all | map(select(. as $x | $direct | index($x) | not))' 2>/dev/null) || dep_json='[]'

    # Finding 2 Codex : capture des unsupported_patterns depuis stderr du matcher.
    unsupported_json='[]'
    if [[ -n "${stderr_tmp:-}" && -f "$stderr_tmp" ]]; then
      local unsupported_lines
      unsupported_lines=$(grep -oE 'pattern non supporté : .+' "$stderr_tmp" 2>/dev/null \
        | sed 's/^pattern non supporté : //' | sort -u || true)
      if [[ -n "$unsupported_lines" ]]; then
        unsupported_json=$(printf '%s' "$unsupported_lines" | jq -Rsc 'split("\n") | map(select(length > 0))' 2>/dev/null) || unsupported_json='[]'
      fi
    fi

    # Date de l'index réel : index_file désigne ici sa copie temporaire. Lue après la
    # réponse : un index reconstruit entre-temps donne une date plus récente.
    index_mtime=$(stat -c %Y "$index_file_live" 2>/dev/null || stat -f %m "$index_file_live" 2>/dev/null || echo "")
    # Finding 3 Codex : truncated reflète l'état réel APRÈS load_feature_context.
    truncated_str="false"
    [[ "${feature_context_truncated:-0}" == "1" ]] && truncated_str="true"
    log_tool="${tool_name:-}"

    bash "$script_dir/context-relevance-log.sh" inject \
      "$log_tool" \
      "$rel_path" \
      "$direct_json" \
      "$dep_json" \
      "$injected_json" \
      "$unsupported_json" \
      "$truncated_str" \
      "${feature_doc_max_chars:-0}" \
      "$index_mtime" \
      "${_FEATURES_MATCHING_POLICY:-warn}" \
      "${omitted_count:-0}" \
      "${top_k:-3}" \
      >/dev/null 2>&1 || true
  } 2>/dev/null || true
}

# Cleanup stderr_tmp si pas déjà fait (best-effort).
cleanup_stderr_tmp() {
  [[ -n "${stderr_tmp:-}" && -f "$stderr_tmp" ]] && rm -f "$stderr_tmp" 2>/dev/null || true
}

# Le journal lance presque autant de programmes que la réponse : il s'écrit après
# elle, sans que le hook l'attende. Les trois flux sont redirigés, sinon l'appelant
# attendrait la fin du journal. Hook interrompu avant la fin : au pire une ligne perdue.
# Journal coupé : rien ne part en arrière-plan. Sous Windows, un programme encore actif
# dans un dossier empêche de l'effacer.
log_inject_event_after_reply() {
  if [[ "${AI_CONTEXT_RELEVANCE_DISABLED:-0}" == "1" ]]; then cleanup_stderr_tmp; return 0; fi
  ( log_inject_event; cleanup_stderr_tmp ) </dev/null >/dev/null 2>&1 &
}

# ─── Output ───
if [[ "$mode" == "hook" ]]; then
  if [[ -z "$matches" ]]; then
    # Logge inject vide pour signaler touched_not_injected (Q2 Codex acté).
    log_inject_event_after_reply
    exit 0
  fi
  ctx=$'⚠️  Features concernées par ce fichier — relis-les AVANT d\'écrire, trace au worklog APRÈS (fiche `done` : Historique) :\n'"$matches"
  # Le budget des fiches ne couvre ni cet en-tête ni la liste des fiches : il est
  # ramené à la place restante sous hook_output_cap, pour que la sortie entière
  # arrive au modèle. Le mode CLI garde le budget configuré.
  _aic_byte_len_to hook_room "$ctx"
  hook_room=$((hook_output_cap - hook_room))
  [[ "$hook_room" -gt 0 ]] || hook_room=0
  [[ "$feature_doc_max_chars" -le "$hook_room" ]] || feature_doc_max_chars="$hook_room"
  load_feature_context
  if [[ -n "$feature_context" ]]; then
    ctx+="$feature_context"
  fi
  jq -n --arg c "$ctx" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      additionalContext: $c
    }
  }'
  # Finding 3 Codex : log inject APRÈS load_feature_context (truncated à jour).
  log_inject_event_after_reply
else
  if [[ -z "$matches" ]]; then
    cleanup_stderr_tmp
    # Mode strict : pattern unsupported propagé via ranked_rc → exit ≠ 0.
    if [[ "${_FEATURES_MATCHING_POLICY:-warn}" == "strict" && "${ranked_rc:-0}" -eq 2 ]]; then
      echo "Pattern unsupported détecté en mode strict pour '$rel_path'." >&2
      exit 2
    fi
    echo "Aucune feature ne référence '$rel_path' via touches:."
    exit 1
  fi
  echo "Features concernées par '$rel_path' :"
  printf '%s' "$matches"
  if [[ "$with_docs" == "1" ]]; then
    load_feature_context
    printf '%s' "$feature_context"
  fi
  cleanup_stderr_tmp
  # En mode strict, exit ≠ 0 même si des matches existent, pour signaler
  # le pattern cassé au caller (CI/doctor).
  if [[ "${_FEATURES_MATCHING_POLICY:-warn}" == "strict" && "${ranked_rc:-0}" -eq 2 ]]; then
    echo "Pattern unsupported détecté en mode strict (au moins un touches: cassé)." >&2
    exit 2
  fi
fi
