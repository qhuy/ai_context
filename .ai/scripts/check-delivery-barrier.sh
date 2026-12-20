#!/bin/bash
# check-delivery-barrier.sh — Barrière de livraison : dit ce qui manque à un commit et le note.
#
# Elle tourne à chaque commit sans que personne y pense : check-commit-features.sh l'appelle en
# mode message de commit, le hook post-commit l'appelle après. Par défaut elle SIGNALE et ne
# refuse rien : son journal sert à décider quelle règle pourra refuser sans se tromper.
#
# Usage :
#   bash .ai/scripts/check-delivery-barrier.sh check --staged [--hook]
#   bash .ai/scripts/check-delivery-barrier.sh post-commit
#   bash .ai/scripts/check-delivery-barrier.sh report [--seuil=<n>] [--detail]
#
# check --staged : trois contrôles sur le contenu indexé, une ligne de verdict chacun.
#   relecture  check-review-evidence.sh --staged : une preuve existe-t-elle pour ce contenu exact ?
#   blocages   fiches liées au contenu avec un blocage ouvert (progress.blockers) présent AVANT
#              (HEAD) et APRÈS (index) le commit : un commit qui inscrit, lève ou reformule un
#              blocage ne se signale pas lui-même. Nature du lien :
#                porte    la fiche dont le dossier porte la preuve de relecture
#                touches  un fichier du commit est couvert par `touches:`
#                partage  un fichier du commit est couvert par `touches_shared:`
#                indexee  la fiche ou son journal est dans le commit
#   suite      non mesurée à cette étape.
#   Sans objet : premier commit d'un dépôt ; journaux et preuves seuls (empreinte vide).
#   --hook : écrit le journal et le reçu du commit, et se tait quand rien ne manque.
#   --base=<ref> --head=<ref> : plage de commits, réservée à l'étape « envoi » ; pas livrée, code 2.
# post-commit : note et affiche un commit qui n'a pas passé la barrière (--no-verify, cherry-pick,
#   revert, rebase). Toujours code 0.
# report : compte, d'après le journal, les commits vus et ceux que chaque règle candidate aurait
#   refusés ; --seuil (50 par défaut) dit si l'essai a vu assez de commits ; --detail les nomme.
#
# Réglage `delivery.barrier` (.ai/project/config.yml, puis .ai/config.yml) :
#   signale  (défaut) affiche et note ; le commit est toujours accepté
#   refuse   refuse sans preuve valide, ou si une fiche liée par porte, touches ou indexee est
#            bloquée ; un lien `partage` seul est signalé. Un contrôle impossible refuse aussi.
#   eteinte  aucun contrôle, aucune trace
#
# Journal : <dossier Git commun>/aic-barriere.journal, une ligne par commit, champs `clé=valeur`
# séparés par des tabulations. Ce dossier est partagé par toutes les copies de travail d'un dépôt et
# Git ne le versionne jamais. Aucun chemin, nom de fichier, message ni texte de fiche n'y entre.
#
# Sortie : `BARRIERE: <issue> relecture=<…> blocages=<n> suite=non-mesuree`, puis une ligne par contrôle.
# Codes : 0 accepté ; 10 refus (réglage « refuse ») ; 2 erreur d'usage. Tout autre code est une
# panne : l'appelant la signale, et ne refuse que sous le réglage « refuse ».
# Hors Git (TFVC, aucun VCS) : pas de hook, donc rien ; `BARRIERE: skipped`, code 0.

set -uo pipefail
set +e

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

usage() { echo "check-delivery-barrier.sh : $1" >&2; exit 2; }

command_name="${1:-}"
[[ $# -gt 0 ]] && shift
hook=0
detail=0
staged=0
range=0
threshold=50
for arg in "$@"; do
  case "$command_name:$arg" in
    check:--staged) staged=1 ;;
    check:--hook) hook=1 ;;
    check:--base=*|check:--head=*) range=1 ;;
    report:--detail) detail=1 ;;
    report:--seuil=*)
      threshold="${arg#*=}"
      case "$threshold" in ''|*[!0-9]*|0*) usage "--seuil doit être un entier positif." ;; esac
      ;;
    *) usage "argument inconnu '$arg'." ;;
  esac
done
case "$command_name" in
  check|post-commit|report) ;;
  -h|--help) awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"; exit 0 ;;
  *) usage "commande attendue : check, post-commit ou report." ;;
esac
if [[ "$command_name" == check ]]; then
  [[ "$range" -eq 0 ]] || usage "le contrôle d'une plage (--base, --head) n'est pas encore livré."
  [[ "$staged" -eq 1 ]] || usage "check attend --staged."
fi

cd "$(vcs_root)" || exit 1
if [[ "$(vcs_provider)" != git ]] || ! git rev-parse --git-dir >/dev/null 2>&1; then
  [[ "$command_name" == post-commit ]] || echo "BARRIERE: skipped reason=provider-non-git"
  exit 0
fi

journal_file="$(git rev-parse --git-common-dir)/aic-barriere.journal"
receipt_file="$(git rev-parse --git-path aic-barriere.recu)"

barrier_mode=""
barrier_unknown=""
read_mode() {
  local value
  value="$(project_config_scalar delivery barrier)"
  case "$value" in
    ''|signale) barrier_mode=signale ;;
    refuse) barrier_mode=refuse ;;
    eteinte|éteinte) barrier_mode=eteinte ;;
    *) barrier_mode=signale; barrier_unknown="$value" ;;
  esac
}

warn_unknown_mode() {
  [[ -z "$barrier_unknown" ]] || echo "BARRIERE: réglage inconnu '$barrier_unknown' (delivery.barrier) ; lu comme « signale »." >&2
}

# Une seule écriture par ligne : deux copies de travail qui commitent ensemble ne se mélangent pas.
journal_add() {
  local line field
  line="v1"$'\t'"$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  for field in "$@"; do line="$line"$'\t'"$field"; done
  if ! printf '%s\n' "$line" 2>/dev/null >> "$journal_file"; then
    echo "BARRIERE: journal non écrit ; ce commit manquera au relevé." >&2
  fi
}

# ─── Après le commit ──────────────────────────────────────────────────────────────────
# Le reçu porte l'arbre et le parent que la barrière a vus ; il ne sert qu'une fois.
run_post_commit() {
  local tree parent seen_tree="" seen_head="" gesture subject
  read_mode
  [[ "$barrier_mode" != eteinte ]] || { rm -f "$receipt_file"; return 0; }
  tree="$(git rev-parse -q --verify 'HEAD^{tree}')" || return 0
  parent="$(git rev-parse -q --verify 'HEAD^1' || echo aucun)"
  if [[ -f "$receipt_file" ]]; then
    read -r seen_tree seen_head < "$receipt_file"
    rm -f "$receipt_file"
  fi
  if [[ "$seen_tree" == "$tree" ]]; then
    [[ "$seen_head" != "$parent" ]] || return 0
    # Amend : la barrière a vu l'ancien commit comme parent ; les deux ont le même parent.
    if [[ "$seen_head" != aucun && "$(git rev-parse -q --verify "$seen_head^1" || echo aucun)" == "$parent" ]]; then
      return 0
    fi
  fi
  warn_unknown_mode
  subject="$(git log -g -1 --format=%gs HEAD 2>/dev/null)"
  case "$subject" in
    cherry-pick*) gesture=cherry-pick ;;
    revert*) gesture=revert ;;
    rebase*|pull*) gesture=rebase ;;
    commit*) gesture=no-verify ;;
    *) gesture=autre ;;
  esac
  journal_add etape=commit etat=echappe "geste=$gesture" "arbre=$tree" "parent=$parent" \
    "commit=$(git rev-parse HEAD)" "reglage=$barrier_mode"
  echo "BARRIERE: commit non contrôlé ($(git rev-parse --short HEAD), geste : $gesture) ; ni relecture ni blocage vérifiés, noté au journal." >&2
  return 0
}

# ─── Relevé ───────────────────────────────────────────────────────────────────────────
# Le journal ne connaît pas l'identifiant d'un commit contrôlé (le hook tourne avant sa création) :
# on le retrouve par son arbre et son parent. Une ligne sans commit est un commit abandonné après
# le contrôle, ou un historique supprimé depuis : comptée à part, hors du seuil.
run_report() {
  if [[ ! -s "$journal_file" ]]; then
    echo "BARRIERE_JOURNAL: commits=0 objectif=$threshold atteint=non introuvables=0 refuses=0 echappes=0"
    return 0
  fi
  { git log --all --reflog --format='C%x09%H%x09%T%x09%P' 2>/dev/null; cat "$journal_file"; } \
    | LC_ALL=C awk -F '\t' -v goal="$threshold" -v detail="$detail" '
      function field(name,   i) {
        for (i = 3; i <= NF; i++) if (index($i, name "=") == 1) return substr($i, length(name) + 2)
        return ""
      }
      # Nature de lien présente dans « scope/id:touches+indexee,scope/id:partage ».
      function linked(list, nature,   i, j, n, m, items, parts, kinds) {
        n = split(list, items, ",")
        for (i = 1; i <= n; i++) {
          split(items[i], parts, ":")
          m = split(parts[2], kinds, "+")
          for (j = 1; j <= m; j++) if (kinds[j] == nature) return 1
        }
        return 0
      }
      $1 == "C" {
        split($4, p, " "); first = (p[1] == "" ? "aucun" : p[1])
        parent_of[$2] = first; commit_of[$3 SUBSEP first] = $2
        next
      }
      $1 != "v1" || field("etape") != "commit" { next }
      field("etat") == "echappe" {
        escaped++; gestures[field("geste")]++
        uncontrolled[escaped] = sprintf("%s  non contrôlé, geste=%s", substr(field("commit"), 1, 10), field("geste"))
        next
      }
      field("issue") == "refuse" { refused++; next }
      {
        key = field("arbre") SUBSEP field("parent")
        if (!(key in row)) order[++total] = key
        row[key] = $0
      }
      END {
        for (k = 1; k <= total; k++) {
          $0 = row[order[k]]
          tree = field("arbre"); parent = field("parent")
          commit = commit_of[tree SUBSEP parent]
          if (commit == "" && parent in parent_of) commit = commit_of[tree SUBSEP parent_of[parent]]
          if (commit == "") { lost++; continue }
          seen++
          if (field("geste") == "fusion") merges++
          review = field("relecture"); list = field("blocages")
          exempt = (review == "delta-vide" || review == "premier-commit")
          if (exempt) exempted++
          hit[1] = (!exempt && review != "ok")
          hit[2] = linked(list, "touches")
          hit[3] = (hit[2] || linked(list, "partage"))
          hit[4] = linked(list, "porte")
          hit[5] = linked(list, "indexee")
          hit[6] = (hit[1] || hit[2])
          hit[7] = (list == "indisponible")
          names = ""
          for (r = 1; r <= 7; r++) if (hit[r]) { count[r]++; names = names (names == "" ? "" : ",") r }
          if (names != "") lines[++nlines] = sprintf("%s  règles %s  relecture=%s  blocages=%s  geste=%s", substr(commit, 1, 10), names, review, list, field("geste"))
        }
        printf "BARRIERE_JOURNAL: commits=%d objectif=%d atteint=%s introuvables=%d refuses=%d echappes=%d\n", seen, goal, (seen >= goal ? "oui" : "non"), lost, refused, escaped
        printf "Commits contrôlés : %d, dont %d fusions et %d sans objet (premier commit, journaux seuls).\n", seen, merges, exempted
        print "Ce que chaque règle candidate aurait refusé :"
        label[1] = "relecture absente ou non valide pour ce contenu exact"
        label[2] = "blocage d\047une fiche touchée (touches)"
        label[3] = "blocage d\047une fiche touchée, chemins partagés compris"
        label[4] = "blocage de la seule fiche qui porte la relecture"
        label[5] = "blocage d\047une fiche indexée (fiche ou journal)"
        label[6] = "relecture absente, ou blocage d\047une fiche touchée (touches)"
        for (r = 1; r <= 6; r++) printf "- %s : %d (règle %d)\n", label[r], count[r], r
        if (count[7]) printf "Blocages illisibles : %d (repère 7).\n", count[7]
        if (escaped) {
          printf "Commits non contrôlés :"
          for (g in gestures) printf " %s %d ;", g, gestures[g]
          print ""
        }
        if (detail) { print "Commits concernés :"; for (k = 1; k <= nlines; k++) print "- " lines[k]; for (k = 1; k <= escaped; k++) print "- " uncontrolled[k] }
      }'
}

# ─── Avant le commit ──────────────────────────────────────────────────────────────────
tmp_dir=""
cleanup() { [[ -z "$tmp_dir" ]] || rm -rf "$tmp_dir"; }
trap cleanup EXIT

# blocked_index <HEAD|index|disque> <dossier> : index JSON des fiches qui portent peut-être un
# blocage dans cette version. Le filtre ne fait que limiter le nombre de fiches lues : c'est
# build-feature-index.sh, sur une copie jetable, qui lit leur contenu. Code 1 : lecture impossible.
blocked_index() {
  local version="$1" root="$2" path out wanted=0 found listed="" rc=0
  # Tout `blockers:` sauf une liste vide écrite sur sa ligne.
  local pattern='blockers["'"'"']?[[:space:]]*:[[:space:]]*([^[:space:][]|\[[[:space:]]*[^][:space:]]|\[?[[:space:]]*$)'
  local grep_cmd=(git grep --no-color -lE "$pattern")
  case "$version" in
    index) grep_cmd=(git grep --cached --no-color -lE "$pattern") ;;
    HEAD) grep_cmd+=(HEAD) ;;
    disque) grep_cmd=(grep -rlE "$pattern") ;;
  esac
  if [[ "$version" == disque ]]; then grep_cmd+=(-- "$AI_CONTEXT_FEATURES_DIR"); else grep_cmd+=(-- ":(glob)$AI_CONTEXT_FEATURES_DIR/*/*.md"); fi
  # Codes de grep : 0 trouvé, 1 rien ; tout autre code est une panne, jamais « aucun blocage ».
  if [[ "$version" != disque || -d "$AI_CONTEXT_FEATURES_DIR" ]]; then
    listed="$("${grep_cmd[@]}" 2>/dev/null)" || rc=$?
    [[ "$rc" -le 1 ]] || return 1
  fi
  mkdir -p "$root/.ai" "$root/$AI_CONTEXT_FEATURES_DIR" || return 1
  while IFS= read -r path; do
    [[ -n "$path" ]] || continue
    [[ "$version" == HEAD ]] && path="${path#HEAD:}"
    is_canonical_feature_doc "$path" "$AI_CONTEXT_FEATURES_DIR" || continue
    out="$root/$path"
    mkdir -p "${out%/*}" || return 1
    case "$version" in
      HEAD) git show "HEAD:$path" > "$out" 2>/dev/null || return 1 ;;
      index) git show ":$path" > "$out" 2>/dev/null || return 1 ;;
      disque) cp "$path" "$out" || return 1 ;;
    esac
    wanted=$((wanted + 1))
  done <<< "$listed"
  if [[ "$wanted" -eq 0 ]]; then echo '{"features":[]}' > "$root/index.json"; return 0; fi
  ln -s "$script_dir" "$root/.ai/scripts" || return 1
  bash "$root/.ai/scripts/build-feature-index.sh" > "$root/index.json" 2>/dev/null || return 1
  # Une fiche illisible est ignorée par la construction : ne pas la prendre pour une fiche sans blocage.
  found="$(jq -r '.features | length' "$root/index.json" 2>/dev/null)"
  [[ "$found" == "$wanted" ]]
}

# list_blockers <porteuse|""> : une ligne `scope/id<TAB>nature+nature<TAB>texte` par fiche liée au
# contenu indexé et bloquée avant comme après. Code 1 : mesure impossible.
list_blockers() {
  local carrier="$1" version_after=index version_before=HEAD ref doc texts natures paths rel touch globs
  command -v jq >/dev/null 2>&1 || return 1
  if ! features_vcs_tracked; then version_after=disque; version_before=disque; fi
  blocked_index "$version_after" "$tmp_dir/apres" || return 1
  # Aucun blocage après le commit : l'état d'avant ne change rien, inutile de le lire.
  if jq -e '[.features[] | (.progress.blockers // [])[]] | length == 0' "$tmp_dir/apres/index.json" >/dev/null 2>&1; then return 0; fi
  blocked_index "$version_before" "$tmp_dir/avant" || return 1
  paths="$(git -c core.quotepath=off diff --cached --name-only --no-renames 2>/dev/null)" || return 1
  jq -r --slurpfile before "$tmp_dir/avant/index.json" '
    ([$before[0].features[] | {key: (.scope + "/" + .id), value: [(.progress.blockers // [])[] | tostring]}] | from_entries) as $old
    | .features[] | (.scope + "/" + .id) as $ref
    | [(.progress.blockers // [])[] | tostring | select(. as $b | ($old[$ref] // []) | index($b))]
    | select(length > 0) as $still | [$ref, (join(" ; ") | gsub("[\t\n\r]"; " ") | .[0:120])] | @tsv
  ' "$tmp_dir/apres/index.json" > "$tmp_dir/bloquees" || return 1
  while IFS=$'\t' read -r ref texts; do
    [[ -n "$ref" ]] || continue
    natures=""
    [[ "$ref" != "$carrier" ]] || natures=porte
    for rel in touches touches_shared; do
      globs="$(jq -r --arg ref "$ref" --arg rel "$rel" '.features[] | select(.scope + "/" + .id == $ref) | (.[$rel] // [])[]' "$tmp_dir/apres/index.json")" || return 1
      while IFS= read -r touch; do
        [[ -n "$touch" ]] || continue
        if any_path_matches "$touch" "$paths"; then
          if [[ "$rel" == touches ]]; then natures="$natures+touches"; else natures="$natures+partage"; fi
          break
        fi
      done <<< "$globs"
    done
    doc="$AI_CONTEXT_FEATURES_DIR/$ref"
    case $'\n'"$paths"$'\n' in *$'\n'"$doc.md"$'\n'*|*$'\n'"$doc.worklog.md"$'\n'*) natures="$natures+indexee" ;; esac
    [[ -z "$natures" ]] || printf '%s\t%s\t%s\n' "$ref" "${natures#+}" "$texts"
  done < "$tmp_dir/bloquees"
  return 0
}

any_path_matches() {
  local touch="$1" path
  while IFS= read -r path; do
    _FEATURES_MATCHING_POLICY=silent path_matches_touch "$path" "$touch" && return 0
  done <<< "$2"
  return 1
}

run_check() {
  local head tree gesture=commit review review_line="" carrier=none level="" evidence=""
  local blockers="" blockers_rc=0 blockers_key=aucun blockers_n=0 blocking=0 ref natures texts
  local incomplete=0 refusing=0 issue=passe op
  read_mode
  if [[ "$barrier_mode" == eteinte ]]; then
    [[ "$hook" -eq 1 ]] || echo "BARRIERE: eteinte"
    return 0
  fi
  tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/aic-barriere.XXXXXX")" || return 1
  head="$(git rev-parse -q --verify 'HEAD^{commit}' || echo aucun)"

  for op in MERGE_HEAD:fusion CHERRY_PICK_HEAD:cherry-pick REVERT_HEAD:revert; do
    [[ ! -e "$(git rev-parse --git-path "${op%%:*}")" ]] || gesture="${op#*:}"
  done
  [[ ! -d "$(git rev-parse --git-path rebase-merge)" && ! -d "$(git rev-parse --git-path rebase-apply)" ]] || gesture=rebase

  # Relecture : le verdict appartient à check-review-evidence.sh.
  if [[ "$head" == aucun ]]; then
    review=premier-commit
  else
    review_line="$(bash "$script_dir/check-review-evidence.sh" --staged --warn 2>/dev/null </dev/null | sed -n 's/^REVIEW_EVIDENCE: //p')"
    case "$review_line" in
      'ok reason=delta-vide') review=delta-vide ;;
      *) review="$(sed -E 's/[^a-z-].*$//' <<<"$review_line")" ;;
    esac
    [[ -n "$review" ]] || review=indisponible
    # `file=` : la preuve porte l'empreinte exacte de ce contenu, quel que soit son verdict.
    case "$review_line" in
      *file=*) evidence="$(sed -E 's/^.*file=//; s/ (reviewer|reason)=.*$//' <<<"$review_line")" ;;
    esac
    case "$evidence" in
      "$AI_CONTEXT_FEATURES_DIR"/*/*/review/*.md)
        carrier="${evidence#"$AI_CONTEXT_FEATURES_DIR"/}"
        carrier="${carrier%/review/*}"
        level="$(sed -n '2,/^---$/s/^level:[[:space:]]*//p' "$evidence" 2>/dev/null | tr -cd 'a-z')"
        level="${level:-trivial}"
        ;;
    esac
  fi

  case "$review" in
    premier-commit|delta-vide) blockers_key=sans-objet ;;
    *)
      blockers="$(list_blockers "$carrier")" || blockers_rc=1
      if [[ "$blockers_rc" -ne 0 ]]; then
        blockers_key=indisponible; incomplete=1; refusing=1
      elif [[ -n "$blockers" ]]; then
        blockers_key=""
        while IFS=$'\t' read -r ref natures texts; do
          blockers_key="$blockers_key,$ref:$natures"
          blockers_n=$((blockers_n + 1))
          [[ "$natures" == partage ]] || blocking=1
        done <<< "$blockers"
        blockers_key="${blockers_key#,}"
        incomplete=1
        [[ "$blocking" -eq 0 ]] || refusing=1
      fi
      [[ "$review" == ok ]] || { incomplete=1; refusing=1; }
      ;;
  esac
  [[ "$incomplete" -eq 0 ]] || issue=signale
  [[ "$refusing" -eq 0 || "$barrier_mode" != refuse ]] || issue=refuse

  if [[ "$hook" -eq 1 ]]; then
    # L'arbre est calculé sur une copie de l'index : `git commit -a` tient le verrou de l'original.
    cp -p "${GIT_INDEX_FILE:-$(git rev-parse --git-path index)}" "$tmp_dir/index" 2>/dev/null
    tree="$(GIT_INDEX_FILE="$tmp_dir/index" git write-tree 2>/dev/null)"
    [[ -n "$tree" ]] || return 1
    [[ "$carrier" == none ]] && carrier=aucune
    journal_add etape=commit etat=controle "geste=$gesture" "arbre=$tree" "parent=$head" \
      "reglage=$barrier_mode" "issue=$issue" "relecture=$review" "niveau=${level:-aucun}" \
      "porteuse=$(tr -cd 'A-Za-z0-9._/-' <<<"$carrier")" "blocages=$blockers_key" suite=non-mesuree
    [[ "$issue" == refuse ]] || printf '%s %s\n' "$tree" "$head" > "$receipt_file"
    warn_unknown_mode
    [[ "$issue" != passe ]] || return 0
  fi

  echo "BARRIERE: $issue relecture=$review blocages=$([[ "$blockers_rc" -eq 0 ]] && echo "$blockers_n" || echo indisponible) suite=non-mesuree"
  case "$review" in
    ok) echo "- relecture : valide pour ce contenu exact (niveau $level, fiche $carrier)" ;;
    premier-commit) echo "- relecture : sans objet, premier commit du dépôt" ;;
    delta-vide) echo "- relecture : sans objet, rien à relire (journaux, preuves ou contenu inchangé)" ;;
    missing|stale) echo "- ⚠️  relecture : aucune preuve pour ce contenu exact" ;;
    insufficient) echo "- ⚠️  relecture : preuve d'un niveau insuffisant (${level:-inconnu})" ;;
    *) echo "- ⚠️  relecture : preuve non valide ou contrôle impossible ($review)" ;;
  esac
  if [[ "$blockers_rc" -ne 0 ]]; then
    echo "- ⚠️  blocages : lecture des fiches impossible"
  elif [[ "$blockers_key" == sans-objet ]]; then
    echo "- blocages : sans objet"
  elif [[ "$blockers_n" -eq 0 ]]; then
    echo "- blocages : aucun sur les fiches liées à ce contenu"
  else
    while IFS=$'\t' read -r ref natures texts; do
      natures="$(sed -E 's/\+/, /g; s/porte/porte la relecture/; s/touches/fichier couvert/; s/partage/chemin partagé/; s/indexee/fiche ou journal indexé/' <<<"$natures")"
      echo "- ⚠️  blocage ouvert : $ref ($natures) — $texts"
    done <<< "$blockers"
  fi
  echo "- suite de tests : non mesurée à cette étape"
  if [[ "$issue" == refuse ]]; then
    echo "  Commit refusé (delivery.barrier: refuse) : déposer une relecture de ce contenu, ou lever le blocage, puis relancer."
    return 10
  fi
  [[ "$issue" != signale ]] || echo "  Signalé seulement : le commit est accepté."
  return 0
}

case "$command_name" in
  check) run_check; exit $? ;;
  post-commit) run_post_commit; exit 0 ;;
  report) run_report; exit $? ;;
esac
