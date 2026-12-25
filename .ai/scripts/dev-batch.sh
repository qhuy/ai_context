#!/bin/bash
# dev-batch.sh — planification d'un chantier autonome (workflow/aic-dev-chantier-autonome,
# lot 4 ; décisions 9, 10, 12, 17, 18, 20 et 23 du cadrage). Appelé par `aic.sh dev <sous-commande>`.
#
# Sous-commandes :
#   scopes <fichier-fiche>             périmètres annoncés : `scope` puis `secondary_scopes`
#   elements <scope/id>... [--base=b]  éléments à couvrir, lus sur la branche d'intégration
#   check-lot <fichier>...             fichier de lot conforme au tableau des clés
#   check-plan <nom-court> <plan.md> [--base=b]
#                                      plan valide, sans rien créer
#   plan <nom-court> <plan.md> [--base=b]
#                                      lancement (`aic.sh dev launch`), validation du plan, puis
#                                      création du dossier du chantier sur sa branche de suivi,
#                                      push de cette branche et PR de suivi en brouillon
#   round <fichier-de-lot> ...         boucle de correction sans plafond (lot 5)
#   base | complement | relaunch       aides en lecture seule du lot 6 (trancher ou mettre de
#                                      côté) : branche de départ, lot complémentaire, relance
#   report <dossier> [--pr-body]       compte rendu de chantier, en lecture seule (lot 7)
#   finish <dossier>                   fin du chantier : compte rendu déposé sur la branche de
#                                      suivi, PR de suivi mise à jour et sortie du brouillon
#
# Codes : 0 succès ; 2 usage invalide ; 3 option éteinte ; 4 refus (condition, plan ou fichier
# de lot), rien n'est créé ; 5 blocage pendant la création, l'état laissé est décrit.
# Jamais de --force, de --no-verify, de fusion ni de push sur la branche d'intégration.

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

SLUG_RE='^[a-z0-9]+(-[a-z0-9]+)*$'
SCOPE_RE='^[a-z0-9][a-z0-9_-]*$'
FEATURE_RE='^[a-z0-9][a-z0-9_-]*/[a-z0-9][a-z0-9_-]*$'

usage() {
  cat <<'EOF'
Usage : bash .ai/scripts/aic.sh dev <sous-commande> ...
  scopes <fichier-fiche>
  elements <scope/id>... [--base=<branche>]
  check-lot <fichier-de-lot>... | check-lot <fichier-de-lot> --proof=<preuve>
  check-plan <nom-court> <plan.md> [--base=<branche>]
  plan <nom-court> <plan.md> [--base=<branche>]
  round <fichier-de-lot> --verdict=<go|go avec réserves|blocked> --review=<type>,<empreinte>,<bloquants>,<majeurs>,<mineurs> [--review=…]
  round <fichier-de-lot> --blocked=<raison>
  base <fichier-de-lot>
  complement <fichier-de-lot> --scope=<périmètre>
  relaunch <fichier-de-lot> [--host=<poste>]
  report <dossier-du-chantier> [--pr-body]
  finish <dossier-du-chantier>

Plan (Markdown, deux tableaux) :
  ## Lots
  | Lot | Périmètre | Fiche | Dépend de | Titre | Revues |
  | 01  | core      | core/demo | —     | Socle | [adverse, completude] |
  (colonne Revues facultative : revues exigées à chaque ronde, clé required_reviews ;
   vide ou — : [adverse])
  ## Couverture
  | Élément | Lots |
  | core/demo#attendu-1 | 01 |

Codes : 0 succès ; 2 usage invalide ; 3 option éteinte ; 4 refus, rien de créé ;
5 blocage pendant la création. `round` rend 0 avec sa décision sur la ligne ROUND:
deliver, continue, blocked ou not-converged ; 5 si une écriture puis sa restauration
échouent (sauvegarde conservée et nommée). `base`, `complement` et `relaunch` n'écrivent
rien : décision sur la ligne BASE:, COMPLEMENT: ou RELAUNCH: (code 0). `report` n'écrit
rien ; `finish` rend 0 avec la ligne FINISH:, 4 si le compte rendu ne peut être assemblé
(rien n'est écrit), 5 si le commit, le push ou la mise à jour de la PR échouent.
EOF
}

# Chemins à nettoyer en sortie : globaux, car le piège EXIT s'exécute après le retour
# des fonctions, quand leurs variables locales n'existent plus.
CLEAN_WORK="" CLEAN_WT=""
cleanup() {
  if [[ -n "$CLEAN_WT" && -d "$CLEAN_WT" ]]; then
    if ! git -C "$repo_root" worktree remove "$CLEAN_WT" >/dev/null 2>&1; then
      # Jamais de suppression récursive d'un dossier de travail que git refuse de retirer.
      printf 'Dossier de travail conservé (retrait refusé par git) : %s\n' "$CLEAN_WT" >&2
      return 0
    fi
  fi
  if [[ -n "$CLEAN_WORK" ]]; then rm -rf "$CLEAN_WORK"; fi
  if [[ -n "$CLEAN_WT" ]]; then git -C "$repo_root" worktree prune >/dev/null 2>&1 || true; fi
}
trap cleanup EXIT

die_usage() { printf 'aic.sh dev : %s\n\n' "$1" >&2; usage >&2; exit 2; }

# fm_list <fichier> <clé> — éléments d'une liste de premier niveau du frontmatter, un par
# ligne : style bloc (`- a`) ou flux (`[a, b]`), commentaire final retiré ; une ligne de
# commentaire dans une liste en bloc est sautée, la liste continue jusqu'à sa vraie fin.
# Présence, doublon et frontmatter illisible passent par feature_frontmatter_key_state
# (code 1 absente, 2 illisible, 3 dupliquée) ; aucune lecture propre de l'état de la clé.
fm_list() {
  local st=0
  feature_frontmatter_key_state "$1" "$2" || st=$?
  [[ "$st" -eq 0 ]] || return "$st"
  awk -v key="$2" '
    function clean(v) { sub(/[ \t]+#.*$/, "", v); sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v)
      if (v ~ /^".*"$/ || v ~ /^\047.*\047$/) v = substr(v, 2, length(v) - 2); return v }
    NR == 1 && $0 != "---" { exit }
    NR > 1 && $0 == "---" { exit }
    inlist && /^[ \t]+-[ \t]*/ { v = $0; sub(/^[ \t]+-[ \t]*/, "", v); print clean(v); next }
    inlist && /^[ \t]*$/ { next }
    inlist && /^[ \t]*#/ { next }
    inlist { exit }
    NR > 1 && index($0, key ":") == 1 {
      found = 1
      v = clean(substr($0, length(key) + 2))
      if (v == "") { inlist = 1; next }
      if (v ~ /^\[.*\]$/) {
        v = substr(v, 2, length(v) - 2); n = split(v, parts, ",")
        for (i = 1; i <= n; i++) { p = clean(parts[i]); if (p != "") print p }
      } else print v
      exit
    }
  ' "$1"
}

# ── scopes ────────────────────────────────────────────────────────────────
# Périmètres annoncés par une fiche (décision 10) : `scope` (dossier de la fiche, inchangé)
# puis la liste `secondary_scopes`. Refus : clé vide, périmètre mal formé, répété, ou égal
# au périmètre principal.
cmd_scopes() {
  [[ $# -eq 1 && -f "$1" ]] || die_usage "scopes attend un fichier de fiche lisible"
  local file="$1" primary list rc=0 st=0 s seen="" bad=""
  primary="$(feature_frontmatter_scalar "$file" scope)" || st=$?
  if [[ "$st" -ne 0 || ! "$primary" =~ $SCOPE_RE ]]; then
    printf 'périmètre principal « %s » illisible\n' "$primary" >&2; return 4
  fi
  list="$(fm_list "$file" secondary_scopes)" || rc=$?
  if [[ "$rc" -eq 2 || "$rc" -eq 3 ]]; then
    printf 'secondary_scopes illisible ou répétée (code %s du lecteur commun)\n' "$rc" >&2; return 4
  fi
  if [[ "$rc" -eq 0 && -z "$list" ]]; then
    printf 'secondary_scopes présente mais vide : une clé sans objet est absente\n' >&2; return 4
  fi
  printf '%s\n' "$primary"
  seen=" $primary "
  while IFS= read -r s; do
    [[ -z "$s" ]] && continue
    if [[ ! "$s" =~ $SCOPE_RE ]]; then bad="$bad « $s » mal formé ;"
    elif [[ "$seen" == *" $s "* ]]; then bad="$bad « $s » répété ou égal au périmètre principal ;"
    else seen="$seen$s "; printf '%s\n' "$s"; fi
  done <<< "$list"
  if [[ -n "$bad" ]]; then
    printf 'secondary_scopes :%s\n' "${bad% ;}" >&2; return 4
  fi
  return 0
}

# ── éléments d'une fiche ──────────────────────────────────────────────────
# Puces de premier niveau des sections « Comportement attendu » et « Validation » ; une
# section sans puce compte chacun de ses paragraphes. Sortie : <scope/id>#<section>-N<TAB>texte.
# Puce de premier niveau (CommonMark) : marqueur `-`, `*`, `+`, `N.` ou `N)` précédé de zéro à
# trois espaces et suivi d'un espace ou d'une tabulation. Une puce qui commence au niveau du
# texte de la puce courante, ou plus loin, lui est imbriquée et ne compte pas. Colonnes comptées
# comme en CommonMark : une tabulation avance jusqu'au multiple de quatre suivant ; plus de quatre
# colonnes blanches après le marqueur, le texte commence une colonne après lui.
elements_of() {
  awk -v feat="$2" '
    BEGIN { ccol = -1 }
    function cols(s,   i, c) {
      c = 0
      for (i = 1; i <= length(s); i++) { if (substr(s, i, 1) == "\t") c += 4 - c % 4; else c++ }
      return c
    }
    function flush_par() { if (par != "") { np[sec]++; ptxt[sec, np[sec]] = par; par = "" } }
    function emit(s,   i) {
      if (nb[s] > 0) for (i = 1; i <= nb[s]; i++) print feat "#" s "-" i "\t" btxt[s, i]
      else for (i = 1; i <= np[s]; i++) print feat "#" s "-" i "\t" ptxt[s, i]
    }
    NR == 1 && $0 == "---" { infm = 1; next }
    infm { if ($0 == "---") infm = 0; next }
    /^```/ { fence = !fence; next }
    fence { next }
    /^## / {
      flush_par(); sec = ""; ccol = -1
      h = $0; sub(/^## +/, "", h); sub(/[ \t]+$/, "", h)
      if (h == "Comportement attendu") sec = "attendu"
      else if (h == "Validation") sec = "validation"
      next
    }
    sec == "" { next }
    /^#/ { flush_par(); ccol = -1; next }
    /^ ? ? ?([-*+]|[0-9]+[.)])[ \t]/ {
      match($0, /^ */); if (ccol >= 0 && RLENGTH >= ccol) next
      flush_par(); match($0, /^ *([-*+]|[0-9]+[.)])[ \t]+/); n = RLENGTH
      t = substr($0, n + 1)
      match($0, /^ *([-*+]|[0-9]+[.)])/); m = cols(substr($0, 1, RLENGTH)); ccol = cols(substr($0, 1, n))
      if (ccol - m > 4) ccol = m + 1
      nb[sec]++; btxt[sec, nb[sec]] = substr(t, 1, 160); next
    }
    /^[ \t]*$/ { flush_par(); next }
    /^[ \t]/ { next }
    { ccol = -1; if (par == "") par = substr($0, 1, 160) }
    END { flush_par(); emit("attendu"); emit("validation") }' "$1"
}

resolve_base() {
  local base="$1"
  if [[ -z "$base" ]]; then
    base="$(git -C "$repo_root" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)"
    base="${base#origin/}"
    base="${base:-main}"
  fi
  printf '%s\n' "$base"
}

# fetch_feature <base_ref> <scope/id> <destination> — copie de la fiche sur la base.
fetch_feature() {
  git -C "$repo_root" show "$1:$AI_CONTEXT_FEATURES_DIR/$2.md" > "$3" 2>/dev/null
}

cmd_elements() {
  local base="" arg base_ref feature tmpf rc=0 n=0
  local -a features=()
  for arg in "$@"; do
    case "$arg" in
      --base=*) base="${arg#--base=}" ;;
      -*) die_usage "option inconnue « $arg »" ;;
      *) [[ "$arg" =~ $FEATURE_RE ]] || die_usage "fiche « $arg » invalide"; features+=("$arg"); n=$((n + 1)) ;;
    esac
  done
  [[ "$n" -gt 0 ]] || die_usage "elements attend au moins une fiche"
  base_ref="origin/$(resolve_base "$base")"
  tmpf="$(mktemp "${TMPDIR:-/tmp}/aic-dev-batch-elements.XXXXXX")" || { echo "dossier temporaire impossible à créer" >&2; return 4; }
  CLEAN_WORK="$tmpf"
  for feature in "${features[@]}"; do
    if fetch_feature "$base_ref" "$feature" "$tmpf"; then
      elements_of "$tmpf" "$feature"
    else
      printf 'fiche %s absente de %s\n' "$feature" "$base_ref" >&2; rc=4
    fi
  done
  rm -f "$tmpf"
  return "$rc"
}

# ── fichier de lot ────────────────────────────────────────────────────────
# Tableau des clés de la fiche (contrat « Fichier de lot », décision 18). yq v4 est obligatoire
# quand l'option est allumée (décision 6 de la fiche, 2026-11-24) : `dev launch` le vérifie avant
# toute création, et ce contrôle refuse sans lui. Cinq temps :
#   1. octets d'origine : pas d'octet nul ; en-tête en ligne 1, refermé ;
#   2. syntaxe : l'en-tête doit être accepté par `yq -e -o=json '.'`, comme les fiches
#      (check-features.sh) ; aucune grammaire faite main ;
#   3. un seul document (ni « --- » ni « ... » dans l'en-tête) et aucun caractère que badchar
#      refuse, commentaires compris (yq accepte U+FEFF, et U+2028 entre guillemets) ;
#   4. structure lue par yq : table de clés, type attendu de chaque clé (scalaire, liste plate,
#      bloc de sous-clés scalaires), clé vide refusée ;
#   5. valeurs lues par feature_frontmatter_scalar (_lib.sh, contrat core/aic-shell-frontmatter-
#      scalar), jamais par une lecture propre ; chacune doit être celle que yq lit : un
#      échappement, une ancre, une étiquette ou un bloc YAML qui ferait diverger les deux lecteurs
#      est refusé. Puis les règles propres aux lots (liste fermée, clés requises, cohérence des
#      états, forme des valeurs).
# AWK_BADCHAR — fonction awk badchar(s) : motif si s contient un caractère que YAML interdit
# (contrôle C0 hors tabulation, DEL, contrôle C1, U+FFFE, U+FFFF), un séparateur Unicode
# (U+2028, U+2029), U+FEFF ou un texte non UTF-8 ; vide sinon. À lancer sous LC_ALL=C (lecture
# par octets). Partagée par la validation des titres du plan, avant toute génération, et par le
# contrôle des fichiers de lot.
AWK_BADCHAR='
  function badchar(s,   t) {
    if (s ~ "[\001-\010\013-\037\177]") return "caractère de contrôle interdit en YAML"
    if (s ~ "\302[\200-\237]") return "caractère de contrôle C1 interdit en YAML"
    if (s ~ "\357\277[\276\277]") return "caractère U+FFFE ou U+FFFF interdit en YAML"
    if (s ~ "\342\200[\250\251]") return "séparateur Unicode de ligne ou de paragraphe (U+2028, U+2029) interdit"
    if (s ~ "\357\273\277") return "caractère U+FEFF interdit"
    # Une seule passe, de gauche à droite : chaque séquence UTF-8 valide est remplacée par un
    # caractère ASCII, sans jamais rapprocher des octets qui n\047étaient pas voisins ; un octet
    # haut restant signale un texte non UTF-8.
    t = s
    gsub("[\302-\337][\200-\277]|\340[\240-\277][\200-\277]|[\341-\354\356\357][\200-\277][\200-\277]|\355[\200-\237][\200-\277]|\360[\220-\277][\200-\277][\200-\277]|[\361-\363][\200-\277][\200-\277][\200-\277]|\364[\200-\217][\200-\277][\200-\277]", "u", t)
    if (t ~ "[\200-\377]") return "texte non UTF-8"
    return ""
  }'
# has_nul <fichier> — vrai si le fichier contient un octet nul. Contrôle fait sur les octets
# d'origine, avant awk et les variables bash, qui ne transportent pas cet octet.
has_nul() {
  local a b
  a="$(wc -c < "$1")" || return 1
  b="$(LC_ALL=C tr -d '\000' < "$1" | wc -c)" || return 1
  [[ "$((a))" -ne "$((b))" ]]
}
# yq_v4 — vrai si le yq du PATH est yq v4 (mikefarah). Le yq écrit en Python a une autre syntaxe.
# Même test que `aic.sh dev launch` (condition « yq v4 ») ; version lue une fois par appel.
YQ_V4=""
yq_v4() {
  if [[ -z "$YQ_V4" ]]; then
    YQ_V4=0
    if command -v yq >/dev/null 2>&1 && yq --version 2>&1 | grep -E '(^| )v?4\.' >/dev/null; then YQ_V4=1; fi
  fi
  [[ "$YQ_V4" == 1 ]]
}
LOT_SCALAR_KEYS=" id scope title status feature outcome pr rounds requested_by host worktree tracking_pr "
LOT_LIST_KEYS=" depends_on touches required_reviews "
LOT_BLOCK_KEYS=" progress "
# YQ_CTX : texte vide qui dépend du nœud courant. yq produit un texte littéral même quand le filtre
# précédent n'a rien gardé (`select(false) | "N"` affiche N) : chaque ligne émise part d'un texte
# tiré du nœud (ce terme, un nom de clé ou un type) et reçoit son préfixe par `sub("^"; …)`, qui
# ne produit rien sans nœud. Jamais `"N" + …` : de yq 4.45.2 à 4.45.4, `+` rend l'opérande présent
# quand l'autre manque, et un fichier de lot sain est refusé (« pas une table de clés »).
YQ_CTX='(tag | sub(".*"; ""))'
# Types YAML acceptés pour une valeur scalaire, un élément de liste et une sous-clé de progress.
YQ_SCALAR_TAG='(tag == "!!str" or tag == "!!int" or tag == "!!float" or tag == "!!bool")'
# required_reviews_problems <fichier> <en-tête> — un motif de refus par ligne pour la clé
# required_reviews (lot 9) : liste lue de la même façon par yq et par le lecteur commun (fm_list),
# types de la forme [a-z0-9-]+, sans doublon, contenant « adverse ». Liste vide : refusée en amont
# (« clé sans objet »).
REVIEW_TYPE_RE='^[a-z0-9-]+$'
required_reviews_problems() {
  local a b t seen=" " dup=" " has_adv=0
  a="$(printf '%s\n' "$2" | yq '.required_reviews[]' 2>/dev/null)" || { echo ": liste illisible par yq"; return 0; }
  b="$(fm_list "$1" required_reviews 2>/dev/null)" || { echo ": liste illisible par le lecteur commun"; return 0; }
  if [[ "$a" != "$b" ]]; then
    echo ": valeur lue différemment par yq et par le lecteur commun (écrire une liste simple, en bloc ou [a, b])"; return 0
  fi
  while IFS= read -r t; do
    if [[ ! "$t" =~ $REVIEW_TYPE_RE ]]; then echo ": type « $t » hors de la forme [a-z0-9-]+"; continue; fi
    if [[ "$seen" == *" $t "* ]]; then
      [[ "$dup" == *" $t "* ]] || echo ": type « $t » répété"
      dup="$dup$t "; continue
    fi
    seen="$seen$t "
    [[ "$t" != adverse ]] || has_adv=1
  done <<< "$a"
  [[ "$has_adv" -eq 1 ]] || echo ": la revue « adverse » est exigée à chaque ronde (liste sans adverse)"
  return 0
}
# lot_required_reviews <fichier> — revues exigées à chaque ronde, une par ligne, dans l'ordre de la
# clé required_reviews ; clé absente : adverse seule. À appeler sur un fichier déjà contrôlé.
lot_required_reviews() {
  local st=0
  feature_frontmatter_key_state "$1" required_reviews || st=$?
  if [[ "$st" -eq 1 ]]; then echo adverse; return 0; fi
  fm_list "$1" required_reviews
}
check_lot_file() {
  local file="$1" name hdr st err k t line kind v sub key q out sep=$'\037' bad=0 records="" refused_keys=" "
  local empty=" " elem_bad=" " seen=" " dupes=" " types=$'\n'
  local -a keys=() subs=() envs=() msgs=()
  name="$(basename "$file" .md)"
  lot_refuse() { printf 'LOT: REFUS %s — %s\n' "$file" "$1"; bad=1; }
  # Une clé refusée n'est jamais signalée ensuite comme « requise absente ».
  lot_key_refuse() { lot_refuse "clé « $1 » $2"; refused_keys="$refused_keys$1 "; }
  if ! yq_v4; then
    lot_refuse "yq v4 requis pour contrôler un fichier de lot (option de chantier autonome : condition « yq v4 » de aic.sh dev launch) ; installer yq v4 (https://github.com/mikefarah/yq)"
    return 1
  fi
  # 1. Octets d'origine, puis en-tête (1 : absent, 2 : non refermé).
  if has_nul "$file"; then lot_refuse "octet nul dans le fichier (interdit en YAML)"; return 1; fi
  st=0
  hdr="$(LC_ALL=C awk '
    NR == 1 { if ($0 != "---") { e = 1; exit } next }
    $0 == "---" { closed = 1; exit }
    { print }
    END { if (e) exit e; if (NR == 0) exit 1; if (!closed) exit 2 }' "$file")" || st=$?
  case "$st" in
    0) ;;
    1) lot_refuse "frontmatter absent"; return 1 ;;
    *) lot_refuse "frontmatter non refermé"; return 1 ;;
  esac
  if ! grep -Eqv '^[[:space:]]*(#.*)?$' <<<"$hdr"; then lot_refuse "frontmatter vide"; return 1; fi
  # 2. Syntaxe : yq est le seul juge.
  if ! err="$(printf '%s\n' "$hdr" | yq -e -o=json '.' 2>&1 >/dev/null)"; then
    err="$(printf '%s\n' "$err" | grep -v '^[[:space:]]*$' | sed -n 1p)"
    err="${err#Error: }"; err="${err#bad file ?-?: }"
    lot_refuse "frontmatter YAML invalide (refusé par yq : ${err:-en-tête vide})"
    return 1
  fi
  # 3. Un seul document ; caractères refusés par badchar, commentaires compris.
  # Lire d'abord, écrire ensuite : avec Bash 3.2, une boucle qui écrit dans un tube pendant que
  # son propre processus enfant se termine perd son écriture (« Interrupted system call »).
  while IFS= read -r line; do
    [[ -n "$line" ]] && msgs+=("$line")
  done < <(printf '%s\n' "$hdr" | LC_ALL=C awk "$AWK_BADCHAR"'
    /^(---|\.\.\.)([ \t]|$)/ { print "marque de document YAML (« --- » ou « ... ») dans l\047en-tête, ligne " NR + 1; doc = 1 }
    (m = badchar($0)) != "" { print m " (ligne " NR + 1 ", commentaires compris)" }
    END { exit doc }')
  for line in ${msgs[@]+"${msgs[@]}"}; do lot_refuse "$line"; done
  [[ "$bad" -eq 0 ]] || return 1
  # 4. Structure lue par yq. Lignes : N (en-tête qui n'est pas une table), Q (clé non textuelle),
  # K clé, T clé type, E clé (élément ou sous-clé invalide), Z clé (vide), P sous-clé de progress.
  q="(select(tag != \"!!map\") | $YQ_CTX | sub(\"^\"; \"N\")), (select(tag == \"!!map\") | keys | .[] | select(tag != \"!!str\" or (test(\"^[a-z_]+\$\") | not)) | $YQ_CTX | sub(\"^\"; \"Q\")), (select(tag == \"!!map\") | keys | .[] | select(tag == \"!!str\" and test(\"^[a-z_]+\$\")) | sub(\"^\"; \"K\" + strenv(AIC_SEP)))"
  for k in $LOT_SCALAR_KEYS $LOT_LIST_KEYS $LOT_BLOCK_KEYS; do
    q="$q, (select(tag == \"!!map\" and has(\"$k\")) | .$k | tag | sub(\"^\"; \"T\" + strenv(AIC_SEP) + \"$k\" + strenv(AIC_SEP)))"
    q="$q, (select(tag == \"!!map\") | .$k | select((tag == \"!!str\" and . == \"\") or ((tag == \"!!seq\" or tag == \"!!map\") and length == 0)) | $YQ_CTX | sub(\"^\"; \"Z\" + strenv(AIC_SEP) + \"$k\"))"
  done
  for k in $LOT_LIST_KEYS $LOT_BLOCK_KEYS; do
    q="$q, (select(tag == \"!!map\") | .$k | select(tag == \"!!seq\" or tag == \"!!map\") | .[] | select(($YQ_SCALAR_TAG | not) or (tag == \"!!str\" and . == \"\")) | $YQ_CTX | sub(\"^\"; \"E\" + strenv(AIC_SEP) + \"$k\"))"
  done
  q="$q, (select(tag == \"!!map\") | .progress | select(tag == \"!!map\") | keys | .[] | select(tag == \"!!str\" and test(\"^[a-z_][a-z0-9_]*\$\")) | sub(\"^\"; \"P\" + strenv(AIC_SEP)))"
  q="$q, (select(tag == \"!!map\") | .progress | select(tag == \"!!map\") | keys | .[] | select(tag != \"!!str\" or (test(\"^[a-z_][a-z0-9_]*\$\") | not)) | $YQ_CTX | sub(\"^\"; \"E\" + strenv(AIC_SEP) + \"progress\"))"
  if ! out="$(printf '%s\n' "$hdr" | AIC_SEP="$sep" yq "$q" 2>&1)"; then
    lot_refuse "structure de l'en-tête illisible par yq ($(head -1 <<<"$out"))"
    return 1
  fi
  while IFS="$sep" read -r kind k t; do
    case "$kind" in
      N) lot_refuse "l'en-tête n'est pas une table de clés"; return 1 ;;
      Q) lot_refuse "nom de clé hors de la forme [a-z_] (non textuel, majuscule, espace, retour à la ligne ou caractère de contrôle)" ;;
      K) [[ -z "$t" ]] || { lot_refuse "nom de clé illisible"; continue; }; keys+=("$k") ;;
      T) types="$types$k=$t"$'\n' ;;
      Z) empty="$empty$k " ;;
      E) elem_bad="$elem_bad$k " ;;
      P) [[ -z "$t" ]] || { lot_refuse "nom de sous-clé illisible"; continue; }; subs+=("$k") ;;
      *) lot_refuse "structure de l'en-tête illisible (ligne inattendue de yq)" ;;
    esac
  done <<< "$out"
  # Doublons repérés sur les noms décodés par yq : un nom échappé (`"\u0064epends_on"`) échappe au
  # lecteur commun, qui ne décode pas, et yq garde la dernière valeur sans rien dire.
  dupes=" "
  for k in ${keys[@]+"${keys[@]}"}; do
    [[ "$seen" == *" $k "* && "$dupes" != *" $k "* ]] && dupes="$dupes$k "
    seen="$seen$k "
  done
  seen=" "
  for k in ${keys[@]+"${keys[@]}"}; do
    # yq liste deux fois une clé répétée : une seule ligne de refus par clé.
    [[ "$seen" == *" $k "* ]] && continue
    seen="$seen$k "
    if [[ "$dupes" == *" $k "* ]]; then lot_key_refuse "$k" "répétée"; continue; fi
    if [[ "$LOT_SCALAR_KEYS$LOT_LIST_KEYS$LOT_BLOCK_KEYS" != *" $k "* ]]; then
      lot_refuse "clé « $k » hors de la liste fermée"; continue
    fi
    # Clé répétée : yq garde la dernière occurrence sans rien dire ; le lecteur commun la refuse.
    st=0; feature_frontmatter_key_state "$file" "$k" || st=$?
    case "$st" in
      0) ;;
      3) lot_key_refuse "$k" "répétée"; continue ;;
      *) lot_key_refuse "$k" "illisible (graphie non canonique ou frontmatter invalide, code $st du lecteur commun)"; continue ;;
    esac
    if [[ "$types" == *$'\n'"$k="* ]]; then t="${types#*$'\n'"$k="}"; t="${t%%$'\n'*}"; else t="?"; fi
    if [[ "$t" == "!!null" || "$empty" == *" $k "* ]]; then lot_key_refuse "$k" "vide : une clé sans objet est absente"; continue; fi
    if [[ "$t" == "" ]]; then lot_key_refuse "$k" ": alias YAML interdit"; continue; fi
    case " $LOT_SCALAR_KEYS " in
      *" $k "*)
        case "$t" in
          '!!str'|'!!int'|'!!float'|'!!bool') ;;
          '!!seq') lot_key_refuse "$k" ": liste à la place d'un scalaire"; continue ;;
          '!!map') lot_key_refuse "$k" ": bloc à la place d'un scalaire"; continue ;;
          *) lot_key_refuse "$k" ": étiquette YAML « $t » non prise en charge"; continue ;;
        esac
        st=0; v="$(feature_frontmatter_scalar "$file" "$k")" || st=$?
        if [[ "$st" -ne 0 ]]; then lot_key_refuse "$k" "illisible (code $st du lecteur commun)"; continue; fi
        if [[ "$v" == *"$sep"* || "$v" == *$'\t'* ]]; then lot_key_refuse "$k" ": caractère de contrôle dans la valeur"; continue; fi
        envs+=("AIC_V_$k=$v"); records="$records$k$sep$v"$'\n'
        ;;
      *)
        if [[ " $LOT_LIST_KEYS " == *" $k "* && "$t" != '!!seq' ]]; then lot_key_refuse "$k" ": liste attendue"; continue; fi
        if [[ " $LOT_BLOCK_KEYS " == *" $k "* && "$t" != '!!map' ]]; then lot_key_refuse "$k" ": bloc de sous-clés attendu"; continue; fi
        if [[ "$elem_bad" == *" $k "* ]]; then
          if [[ "$k" == progress ]]; then lot_key_refuse "$k" ": sous-clé vide, imbriquée ou d'un type non scalaire"
          else lot_key_refuse "$k" ": élément de liste vide, imbriqué ou d'un type non scalaire"; fi
          continue
        fi
        records="$records$k${sep}présente"$'\n'
        if [[ "$k" == required_reviews ]]; then
          # Lire d'abord, écrire ensuite (voir l'étape 3).
          msgs=()
          while IFS= read -r line; do [[ -n "$line" ]] && msgs+=("$line"); done < <(required_reviews_problems "$file" "$hdr")
          for line in ${msgs[@]+"${msgs[@]}"}; do lot_key_refuse "$k" "$line"; done
        fi
        ;;
    esac
  done
  # Sous-clés de progress : lues par le lecteur commun (`progress.<sous-clé>`), comme les clés.
  if [[ " $refused_keys " != *" progress "* ]]; then
    seen=" "; dupes=" "
    for sub in ${subs[@]+"${subs[@]}"}; do
      [[ "$seen" == *" $sub "* && "$dupes" != *" $sub "* ]] && dupes="$dupes$sub "
      seen="$seen$sub "
    done
    seen=" "
    for sub in ${subs[@]+"${subs[@]}"}; do
      [[ "$seen" == *" $sub "* ]] && continue
      seen="$seen$sub "
      if [[ "$dupes" == *" $sub "* ]]; then lot_key_refuse progress ": sous-clé « $sub » répétée"; continue; fi
      if [[ ! "$sub" =~ ^[a-z_][a-z0-9_]*$ ]]; then lot_key_refuse progress ": sous-clé « $sub » mal formée"; continue; fi
      st=0; v="$(feature_frontmatter_scalar "$file" "progress.$sub")" || st=$?
      if [[ "$st" -ne 0 ]]; then lot_key_refuse progress ": sous-clé « $sub » illisible ou répétée (code $st du lecteur commun ; indentation de deux espaces attendue)"; continue; fi
      envs+=("AIC_P_$sub=$v")
    done
  fi
  # 5. Chaque valeur lue par le lecteur commun doit être celle que yq lit.
  if [[ -n "${envs[*]+set}" ]]; then
    q=""
    for v in "${envs[@]}"; do
      key="${v%%=*}"
      case "$key" in
        AIC_V_*) k="${key#AIC_V_}"; q="$q${q:+, }(select((.$k == strenv($key)) | not) | $YQ_CTX | sub(\"^\"; \"X\" + strenv(AIC_SEP) + \"$k\"))" ;;
        AIC_P_*) k="progress.${key#AIC_P_}"; q="$q${q:+, }(select((.$k == strenv($key)) | not) | $YQ_CTX | sub(\"^\"; \"X\" + strenv(AIC_SEP) + \"$k\"))" ;;
      esac
    done
    # Lire d'abord, écrire ensuite (voir l'étape 3).
    msgs=()
    while IFS="$sep" read -r kind k; do
      [[ "$kind" == X ]] && msgs+=("$k")
    done < <(printf '%s\n' "$hdr" | env AIC_SEP="$sep" "${envs[@]}" yq "$q" 2>/dev/null)
    for k in ${msgs[@]+"${msgs[@]}"}; do
      if [[ "$k" == progress.* ]]; then lot_key_refuse progress ": sous-clé « ${k#progress.} » : valeur lue différemment par yq et par le lecteur commun (échappement, ancre, étiquette ou bloc YAML : écrire une valeur simple)"
      else lot_key_refuse "$k" ": valeur lue différemment par yq et par le lecteur commun (échappement, ancre, étiquette ou bloc YAML : écrire une valeur simple)"; fi
    done
  fi
  # Règles propres aux lots, sur les valeurs lues.
  if ! printf '%s' "$records" | LOT_FILE="$file" LOT_NAME="$name" LOT_REFUSED="$refused_keys" awk -F"$sep" -v slugre="$SLUG_RE" -v scopere="$SCOPE_RE" -v featre="$FEATURE_RE" '
    function refuse(msg) { print "LOT: REFUS " ENVIRON["LOT_FILE"] " — " msg; bad = 1 }
    index(ENVIRON["LOT_REFUSED"], " " $1 " ") == 0 { val[$1] = $2 }
    END {
      name = ENVIRON["LOT_NAME"]
      split("id scope title status feature rounds", req, " ")
      for (i in req) if (!(req[i] in val) && index(ENVIRON["LOT_REFUSED"], " " req[i] " ") == 0) refuse("clé « " req[i] " » requise absente")
      if (("id" in val) && val["id"] != name) refuse("id « " val["id"] " » différent du nom du fichier « " name " »")
      if (("id" in val) && !(val["id"] ~ /-[0-9][0-9]$/ && substr(val["id"], 1, length(val["id"]) - 3) ~ slugre)) refuse("id « " val["id"] " » hors de la forme <nom-court>-NN")
      if (("scope" in val) && val["scope"] !~ scopere) refuse("scope « " val["scope"] " » mal formé")
      if (("feature" in val) && val["feature"] !~ featre) refuse("feature « " val["feature"] " » hors de la forme <scope>/<id>")
      if (("rounds" in val) && val["rounds"] !~ /^[0-9]+$/) refuse("rounds « " val["rounds"] " » : entier positif ou nul attendu")
      if (("tracking_pr" in val) && val["tracking_pr"] !~ /^[a-z][a-z0-9+.-]*:\/\/[^ \t]+$/) refuse("tracking_pr « " val["tracking_pr"] " » : adresse de la PR de suivi attendue (https://…)")
      if (!("status" in val)) exit 1
      st = val["status"]
      if (st == "planned" || st == "running") { want_out = "absent"; want_pr = 0; want_hw = 0 }
      else if (st == "waiting") { want_out = "absent"; want_pr = 0; want_hw = 1 }
      else if (st == "delivered") { want_out = "to-review|decisions-to-validate"; want_pr = 1; want_hw = 0 }
      else if (st == "not-converged") { want_out = "not-delivered"; want_pr = 1; want_hw = 0 }
      else if (st == "blocked") { want_out = "not-delivered"; want_pr = 0; want_hw = 1 }
      else if (st == "not-started") { want_out = "not-delivered"; want_pr = 0; want_hw = 0 }
      else { refuse("status « " st " » inconnu"); exit 1 }
      if (want_out == "absent") { if ("outcome" in val) refuse("outcome interdite à l\047état " st) }
      else if (!("outcome" in val)) refuse("outcome requise à l\047état " st)
      else if (index("|" want_out "|", "|" val["outcome"] "|") == 0) refuse("outcome « " val["outcome"] " » incohérente avec l\047état " st " (attendu : " want_out ")")
      if (want_pr && !("pr" in val)) refuse("pr requise à l\047état " st)
      if (!want_pr && ("pr" in val)) refuse("pr interdite à l\047état " st)
      if (want_hw) { if (!("host" in val)) refuse("host requise à l\047état " st); if (!("worktree" in val)) refuse("worktree requise à l\047état " st) }
      else { if ("host" in val) refuse("host interdite à l\047état " st); if ("worktree" in val) refuse("worktree interdite à l\047état " st) }
      exit bad
    }'; then bad=1; fi
  return "$bad"
}

# check_delivery_proof <fichier-de-lot> <preuve> — lot 9 : la dernière ronde inscrite autorise la
# livraison (verdict adverse autre que blocked, aucun bloquant ni majeur) et son empreinte est à la
# fois le `delta:` de la preuve déposée et l'empreinte du delta indexé courant
# (delta-fingerprint.sh --staged, dans le dossier courant). Lecture seule.
check_delivery_proof() {
  local file="$1" proof="$2" last="" b M f pfp cur st=0
  last="$(awk '/^## Rondes[ \t]*$/ { s = 1; next } /^## / { s = 0 } s && /^- (revue|blocage) / { l = $0 } END { print l }' "$file")"
  if [[ ! "$last" =~ $ROUND_NEW_RE ]]; then
    printf "LOT: REFUS %s — livraison : la dernière ronde inscrite n'est pas une ronde par gravité (aic.sh dev round --review=…)\n" "$file"; return 4
  fi
  b="${BASH_REMATCH[2]}"; M="${BASH_REMATCH[3]}"; f="${BASH_REMATCH[6]}"
  if [[ "${BASH_REMATCH[5]}" == blocked || "$((b + M))" -ne 0 ]]; then
    printf "LOT: REFUS %s — livraison : la dernière ronde (verdict %s, %s bloquant(s), %s majeur(s)) n'autorise pas la livraison\n" "$file" "${BASH_REMATCH[5]}" "$b" "$M"; return 4
  fi
  [[ -f "$proof" ]] || { printf 'LOT: REFUS %s — livraison : preuve « %s » introuvable\n' "$file" "$proof"; return 4; }
  pfp="$(feature_frontmatter_scalar "$proof" delta 2>/dev/null)" || st=$?
  [[ "$st" -eq 0 && -n "$pfp" ]] || { printf "LOT: REFUS %s — livraison : en-tête delta: illisible dans la preuve %s\n" "$file" "$proof"; return 4; }
  cur="$(bash "$script_dir/delta-fingerprint.sh" --staged 2>/dev/null)" || cur=""
  [[ "$cur" =~ $FP_RE ]] || { printf "LOT: REFUS %s — livraison : empreinte du delta indexé courant incalculable (delta-fingerprint.sh --staged)\n" "$file"; return 4; }
  if [[ "$pfp" != "$f" || "$cur" != "$f" ]]; then
    printf 'LOT: REFUS %s — livraison : empreintes différentes (ronde %s, preuve %s, delta indexé %s) : la preuve et le delta livré doivent être ceux de la ronde qui autorise la livraison\n' "$file" "$f" "$pfp" "$cur"; return 4
  fi
  printf 'LOT: livraison ok %s delta=%s\n' "$file" "$f"
}
cmd_check_lot() {
  local f rc=0 arg proof="" nf=0
  local -a files=()
  for arg in "$@"; do
    case "$arg" in
      --proof=*) proof="${arg#--proof=}"; [[ -n "$proof" ]] || die_usage "--proof=<preuve> : chemin attendu" ;;
      -*) die_usage "option « $arg » inconnue pour check-lot" ;;
      *) files+=("$arg"); nf=$((nf + 1)) ;;
    esac
  done
  [[ "$nf" -gt 0 ]] || die_usage "check-lot attend au moins un fichier"
  [[ -z "$proof" || "$nf" -eq 1 ]] || die_usage "check-lot --proof attend un seul fichier de lot"
  for f in "${files[@]}"; do
    if [[ ! -f "$f" ]]; then printf 'LOT: REFUS %s — fichier introuvable\n' "$f"; rc=4; continue; fi
    if check_lot_file "$f"; then printf 'LOT: ok %s\n' "$f"; else rc=4; continue; fi
    if [[ -n "$proof" ]]; then check_delivery_proof "$f" "$proof" || rc=4; fi
  done
  return "$rc"
}

# ── plan ──────────────────────────────────────────────────────────────────
# parse_plan <plan.md> <dossier> — écrit lots.tsv (n, scope, fiche, dépendances, titre) et
# cov.tsv (élément, lots), cellules nettoyées, numéros sur deux chiffres.
parse_plan() {
  rm -f "$2/plan-nul" "$2/plan-tabs"
  if has_nul "$1"; then : > "$2/plan-nul"; fi
  # Lecture par octets : un texte non UTF-8 doit atteindre badchar, pas interrompre awk.
  LC_ALL=C awk -v dir="$2" '
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
    function nums(s,   n, i, p, out) {
      s = trim(s); if (s == "" || s == "—" || s == "-" || s == "–") return ""
      gsub(/[ \t]+/, ",", s); n = split(s, p, ","); out = ""
      for (i = 1; i <= n; i++) { if (p[i] == "") continue
        if (p[i] ~ /^[0-9]+$/) p[i] = sprintf("%02d", p[i] + 0)
        out = out (out == "" ? "" : ",") p[i] }
      return out
    }
    /^## / { h = $0; sub(/^## +/, "", h); h = trim(h); sec = (h == "Lots") ? "lots" : (h == "Couverture") ? "cov" : ""; header = 1; next }
    sec == "" || $0 !~ /^\|/ { next }
    $0 ~ /^\|[ \t:|-]+\|?[ \t]*$/ { next }
    {
      line = $0; sub(/^\|/, "", line); sub(/\|[ \t]*$/, "", line)
      n = split(line, c, "|")
      if (header) { header = 0; next }
      # Tabulation dans une cellule : refusée (les tableaux intermédiaires sont séparés par des
      # tabulations ; une cellule ne doit jamais en déplacer une autre).
      for (i = 1; i <= n; i++) if (trim(c[i]) ~ /\t/) { print NR > (dir "/plan-tabs"); break }
      if (sec == "lots") {
        num = trim(c[1]); if (num ~ /^[0-9]+$/) num = sprintf("%02d", num + 0)
        rv = (n >= 6 ? trim(c[6]) : ""); if (rv == "—" || rv == "-" || rv == "–") rv = ""
        printf "%s\t%s\t%s\t%s\t%s\t%s\n", num, trim(c[2]), trim(c[3]), nums(c[4]), (n >= 5 ? trim(c[5]) : ""), rv > (dir "/lots.tsv")
      } else {
        printf "%s\t%s\n", trim(c[1]), nums(c[2]) > (dir "/cov.tsv")
      }
    }' "$1"
  touch "$2/lots.tsv" "$2/cov.tsv"
}

# validate_plan <dossier> <base_ref> — écrit un motif de refus par ligne dans <dossier>/refus.
validate_plan() {
  local dir="$1" base_ref="$2" feature n=0 scopes_err
  : > "$dir/refus"
  if [[ -f "$dir/plan-nul" ]]; then
    echo "plan : octet nul dans le fichier (interdit : les titres deviennent des valeurs YAML)" >> "$dir/refus"
  fi
  if [[ -s "$dir/plan-tabs" ]]; then
    echo "plan : tabulation dans une cellule, ligne(s) $(paste -sd, - < "$dir/plan-tabs")" >> "$dir/refus"
  fi
  if [[ ! -s "$dir/lots.tsv" ]]; then
    echo "aucun lot : le tableau « ## Lots » est absent ou vide" >> "$dir/refus"; return 0
  fi
  # Forme des lignes, dépendances, cycles et losanges.
  LC_ALL=C awk -F'\t' -v scopere="$SCOPE_RE" -v featre="$FEATURE_RE" "$AWK_BADCHAR"'
    { n++; num[n] = $1; scope[n] = $2; feat[n] = $3; deps[n] = $4; title[n] = $5; revs[n] = $6; idx[$1] = n }
    END {
      if (n > 99) print "plan de " n " lots : au plus 99 (numéro de lot sur deux chiffres)"
      for (i = 1; i <= n; i++) {
        want = sprintf("%02d", i)
        if (num[i] != want) print "lot « " num[i] " » en ligne " i " : numéro attendu " want " (rang de création)"
        if (scope[i] !~ scopere) print "lot " num[i] " : périmètre « " scope[i] " » mal formé"
        if (feat[i] !~ featre) print "lot " num[i] " : fiche « " feat[i] " » hors de la forme <scope>/<id>"
        if (title[i] == "" || title[i] ~ /["\\]/) print "lot " num[i] " : titre vide, ou contenant un guillemet double ou un antislash"
        if ((m = badchar(title[i])) != "") print "lot " num[i] " : titre refusé (" m ")"
        # Colonne Revues (lot 9) : clé required_reviews du fichier de lot, liste [a, b].
        if (revs[i] != "") {
          r = revs[i]
          if (r !~ /^\[.*\]$/) { print "lot " num[i] " : revues exigées (required_reviews) « " r " » : forme [adverse, …] attendue"; r = "" }
          else {
            r = substr(r, 2, length(r) - 2); gsub(/^[ \t]+|[ \t]+$/, "", r)
            if (r == "") print "lot " num[i] " : revues exigées (required_reviews) vide : laisser la cellule vide ou — pour [adverse]"
            else {
              nr = split(r, rt, ","); adv = 0; delete rseen
              for (j = 1; j <= nr; j++) {
                t = rt[j]; gsub(/^[ \t]+|[ \t]+$/, "", t)
                if (t !~ /^[a-z0-9-]+$/) { print "lot " num[i] " : revues exigées (required_reviews) : type « " t " » hors de la forme [a-z0-9-]+"; continue }
                if (t in rseen) { print "lot " num[i] " : revues exigées (required_reviews) : type « " t " » répété"; continue }
                rseen[t] = 1; if (t == "adverse") adv = 1
              }
              if (!adv) print "lot " num[i] " : revues exigées (required_reviews) : la revue « adverse » est exigée à chaque ronde (liste sans adverse)"
            }
          }
        }
        m = split(deps[i], d, ",")
        for (j = 1; j <= m; j++) {
          if (!(d[j] in idx)) { print "lot " num[i] " : dépendance « " d[j] " » inconnue"; continue }
          if (d[j] == num[i]) { print "lot " num[i] " : dépend de lui-même"; continue }
          anc[i, idx[d[j]]] = 1; direct[i, ++nd[i]] = idx[d[j]]
        }
      }
      for (k = 1; k <= n; k++) for (i = 1; i <= n; i++) if (anc[i, k]) for (j = 1; j <= n; j++) if (anc[k, j]) anc[i, j] = 1
      for (i = 1; i <= n; i++) if (anc[i, i]) print "lot " num[i] " : cycle de dépendances"
      for (i = 1; i <= n; i++) for (a = 1; a <= nd[i]; a++) for (b = a + 1; b <= nd[i]; b++) {
        x = direct[i, a]; y = direct[i, b]
        if (x != y && !anc[x, y] && !anc[y, x])
          print "losange : le lot " num[i] " dépend des lots " num[x] " et " num[y] ", deux branches divergentes"
      }
    }' "$dir/lots.tsv" >> "$dir/refus"

  # Fiches : copie sur la base, périmètres annoncés, éléments à couvrir.
  : > "$dir/elements.tsv"; : > "$dir/announced.tsv"
  while IFS= read -r feature; do
    [[ "$feature" =~ $FEATURE_RE ]] || continue
    n=$((n + 1))
    if ! fetch_feature "$base_ref" "$feature" "$dir/fiche-$n.md"; then
      echo "fiche $feature absente de $base_ref" >> "$dir/refus"; continue
    fi
    if scopes_err="$(cmd_scopes "$dir/fiche-$n.md" 2>&1 >"$dir/scopes-$n")"; then
      awk -v f="$feature" '{ print f "\t" $0 }' "$dir/scopes-$n" >> "$dir/announced.tsv"
    else
      echo "fiche $feature : annonce des périmètres invalide ($scopes_err)" >> "$dir/refus"
    fi
    elements_of "$dir/fiche-$n.md" "$feature" | awk -v f="$feature" '{ print f "\t" $0 }' >> "$dir/elements.tsv"
  done < <(cut -f3 "$dir/lots.tsv" | awk '!seen[$0]++')

  # Périmètres : chaque lot dans un périmètre annoncé par sa fiche ; chaque périmètre annoncé
  # a au moins un lot de cette fiche.
  awk -F'\t' '
    FILENAME == ARGV[1] { ann[$1 "\t" $2] = 1; annf[$1] = 1; lst[++na] = $1 "\t" $2; next }
    { has[$3 "\t" $2] = 1
      if (($3 in annf) && !(($3 "\t" $2) in ann)) print "lot " $1 " : périmètre « " $2 " » non annoncé par la fiche " $3 " (scope ou secondary_scopes)" }
    END { for (i = 1; i <= na; i++) if (!(lst[i] in has)) { split(lst[i], p, "\t"); print "fiche " p[1] " : périmètre annoncé « " p[2] " » sans lot" } }
  ' "$dir/announced.tsv" "$dir/lots.tsv" >> "$dir/refus"

  # Couverture : chaque élément couvert par au moins un lot de sa fiche ; aucun élément inconnu.
  awk -F'\t' '
    FILENAME == ARGV[1] { elf[$2] = $1; el[++ne] = $2; next }
    FILENAME == ARGV[2] { lf[$1] = $3; next }
    {
      e = $1
      if (e == "") next
      if (e in seen) { print "couverture : élément « " e " » listé deux fois"; next }
      seen[e] = 1
      if (!(e in elf)) { print "couverture : élément « " e " » inconnu (voir aic.sh dev elements)"; next }
      if ($2 == "") { print "couverture : élément « " e " » sans lot"; next }
      m = split($2, d, ",")
      for (j = 1; j <= m; j++) {
        if (!(d[j] in lf)) print "couverture : élément « " e " » couvert par un lot inconnu « " d[j] " »"
        else if (lf[d[j]] != elf[e]) print "couverture : élément « " e " » couvert par le lot " d[j] " d\047une autre fiche (" lf[d[j]] ")"
        else ok[e] = 1
      }
    }
    END { for (i = 1; i <= ne; i++) if (!(el[i] in seen)) print "élément de fiche sans lot : " el[i] }
  ' "$dir/elements.tsv" "$dir/lots.tsv" "$dir/cov.tsv" >> "$dir/refus"
  return 0
}

report_refusals() {
  local dir="$1" count
  count="$(grep -c . "$dir/refus" || true)"
  sed 's/^/- PLAN : REFUS — /' "$dir/refus"
  printf "\nPlan refusé : %s motif(s), nommés ci-dessus. Le chantier ne démarre pas ; rien n'a été créé.\n" "$count"
  printf "Contrat : section « Lot 4 » et contrat « Fichier de lot » de la fiche workflow/aic-dev-chantier-autonome.\n"
}

parse_slug_plan_args() {
  # Remplit slug, plan_file, base (variables de l'appelant).
  local arg
  for arg in "$@"; do
    case "$arg" in
      --base=*) base="${arg#--base=}" ;;
      -*) die_usage "option inconnue « $arg »" ;;
      *) if [[ -z "$slug" ]]; then slug="$arg"; elif [[ -z "$plan_file" ]]; then plan_file="$arg"; else die_usage "argument en trop « $arg »"; fi ;;
    esac
  done
  [[ -n "$slug" && -n "$plan_file" ]] || die_usage "un nom court et un fichier de plan sont attendus"
  [[ "$slug" =~ $SLUG_RE ]] || die_usage "nom court « $slug » invalide (minuscules, chiffres et tirets)"
  [[ -f "$plan_file" ]] || die_usage "fichier de plan « $plan_file » introuvable"
}

cmd_check_plan() {
  local slug="" plan_file="" base="" work base_ref
  parse_slug_plan_args "$@"
  base_ref="origin/$(resolve_base "$base")"
  work="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-batch.XXXXXX")" || { echo "PLAN: REFUS — dossier temporaire impossible à créer"; return 4; }
  CLEAN_WORK="$work"
  parse_plan "$plan_file" "$work"
  validate_plan "$work" "$base_ref"
  if [[ -s "$work/refus" ]]; then report_refusals "$work"; return 4; fi
  printf 'PLAN: ok lots=%s elements=%s base=%s\n' "$(grep -c . "$work/lots.tsv")" "$(grep -c . "$work/elements.tsv" || true)" "$base_ref"
  return 0
}

# write_batch <dossier-cible> <work> <id> <slug> <base_ref> — fichiers du chantier.
write_batch() {
  local target="$1" work="$2" id="$3" slug="$4" base_ref="$5" num scope feature deps title revs d t
  mkdir -p "$target" || return 1
  # Séparateur non blanc : avec une tabulation, read fusionnerait un champ vide (aucune dépendance).
  while IFS=$'\037' read -r num scope feature deps title revs; do
    {
      printf -- '---\nid: %s-%s\nscope: %s\ntitle: "%s"\nstatus: planned\n' "$slug" "$num" "$scope" "$title"
      if [[ -n "$deps" ]]; then
        printf 'depends_on:\n'
        for d in ${deps//,/ }; do printf '  - %s-%s\n' "$slug" "$d"; done
      fi
      if [[ -n "$revs" ]]; then
        printf 'required_reviews:\n'
        revs="${revs#[}"; revs="${revs%]}"
        while IFS= read -r t; do
          t="${t#"${t%%[![:space:]]*}"}"; t="${t%"${t##*[![:space:]]}"}"
          [[ -z "$t" ]] || printf '  - %s\n' "$t"
        done < <(printf '%s\n' "$revs" | tr ',' '\n')
      fi
      printf 'feature: %s\nrounds: 0\n---\n\n# %s\n\n' "$feature" "$title"
      printf 'Lot %s du chantier `%s`, fiche `%s`, périmètre `%s`, branche de lot `aic/%s-%s-%s`.\n\n' \
        "$num" "$id" "$feature" "$scope" "$scope" "$slug" "$num"
      printf '## Couverture\n\n'
      awk -F'\t' -v n="$num" 'FILENAME == ARGV[1] { txt[$2] = $3; next }
        { m = split($2, d, ","); for (j = 1; j <= m; j++) if (d[j] == n) print "- `" $1 "` : " txt[$1] }' \
        "$work/elements.tsv" "$work/cov.tsv"
    } > "$target/$slug-$num.md" || return 1
  done < <(tr '\t' '\037' < "$work/lots.tsv")
  {
    printf '# Couverture du chantier `%s`\n\n' "$id"
    printf 'Base : `%s`. Chaque élément des sections « Comportement attendu » et « Validation » des fiches est couvert par au moins un lot.\n\n' "$base_ref"
    printf '| Élément | Lots | Texte |\n|---|---|---|\n'
    awk -F'\t' 'FILENAME == ARGV[1] { txt[$2] = $3; next } { t = txt[$1]; gsub(/\|/, "/", t); print "| `" $1 "` | " $2 " | " t " |" }' \
      "$work/elements.tsv" "$work/cov.tsv"
  } > "$target/coverage.md" || return 1
}

cmd_plan() {
  local slug="" plan_file="" base="" work base_ref base_name launch_out launch_rc=0 id tracking
  local wt rel_dir pr_cmd pr_out pr_rc=0 pr_url diff_out f lots_count
  local -a lot_files=()
  local -a features=()
  local nb_features=0
  parse_slug_plan_args "$@"
  base_name="$(resolve_base "$base")"
  base_ref="origin/$base_name"
  work="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-batch.XXXXXX")" || { echo "Plan refusé : dossier temporaire impossible à créer ; rien n'a été créé."; return 4; }
  wt="$work/wt"
  # Nettoyage (cleanup) : le dossier de travail temporaire est retiré par git, jamais avec
  # --force, puis le dossier temporaire est supprimé ; la branche de suivi, elle, reste.
  CLEAN_WORK="$work" CLEAN_WT="$wt"
  parse_plan "$plan_file" "$work"
  while IFS= read -r f; do [[ -n "$f" ]] && { features+=("$f"); nb_features=$((nb_features + 1)); }; done < <(cut -f3 "$work/lots.tsv" | awk '!seen[$0]++')
  if [[ "$nb_features" -eq 0 ]]; then
    echo "- PLAN : REFUS — aucun lot : le tableau « ## Lots » est absent ou vide"
    printf "\nPlan refusé : le chantier ne démarre pas ; rien n'a été créé.\n"
    return 4
  fi

  # 1. Lancement : annonce du mode et conditions d'activation (lot 3).
  launch_out="$(bash "$script_dir/aic.sh" dev launch "$slug" "${features[@]}" --base="$base_name" 2>&1)" || launch_rc=$?
  printf '%s\n' "$launch_out"
  [[ "$launch_rc" -eq 0 ]] || return "$launch_rc"
  id="$(printf '%s\n' "$launch_out" | sed -n 's/^- chantier : //p' | sed -n 1p)"
  tracking="$(printf '%s\n' "$launch_out" | sed -n 's/^- branche de suivi : //p' | sed -n 1p)"
  if [[ -z "$id" || "$tracking" != "aic/batch-$id" ]]; then
    printf "\nPlan refusé : sortie du lancement illisible (identifiant « %s »). Rien n'a été créé.\n" "$id"
    return 4
  fi

  # 2. Validation complète du plan, avant toute création.
  echo
  echo "Plan du chantier (contrat « Fichier de lot ») :"
  validate_plan "$work" "$base_ref"
  if [[ -s "$work/refus" ]]; then report_refusals "$work"; return 4; fi
  lots_count="$(grep -c . "$work/lots.tsv")"
  printf -- '- PLAN : OK (%s lot(s), %s élément(s) couverts)\n' "$lots_count" "$(grep -c . "$work/elements.tsv" || true)"

  # 3. Création : vrai commit sur la branche de suivi, dans un dossier de travail temporaire.
  rel_dir="$AI_CONTEXT_DOCS_ROOT/batches/$id"
  blocked() {
    # Blocage : rien n'est nettoyé ; dossier de travail, fichiers préparés et diagnostics restent.
    CLEAN_WORK="" CLEAN_WT=""
    printf "\nBlocage : %s.\nÉtat laissé : %s.\n" "$1" "$2"
    printf "Conservés pour la reprise : dossier de travail %s (fichiers préparés) et diagnostics dans %s.\n" "$wt" "$work"
    printf "Rien n'est fusionné ; aucune suppression n'est faite.\n"
    exit 5
  }
  # Hooks du dépôt, par un chemin absolu : un core.hooksPath relatif (dossier local, éventuellement
  # ignoré) serait sinon cherché dans le dossier de travail temporaire et ne s'exécuterait pas. Toute
  # commande git du dossier temporaire passe par gpl, qui l'impose (commit, contrôles, push).
  local plan_hooks
  plan_hooks="$(cd "$repo_root" && git rev-parse --git-path hooks 2>/dev/null)" \
    || { echo "Plan refusé : dossier des hooks illisible (git rev-parse --git-path hooks) ; rien n'a été créé."; return 4; }
  [[ "$plan_hooks" == /* ]] || plan_hooks="$repo_root/$plan_hooks"
  gpl() { git -C "$wt" -c core.hooksPath="$plan_hooks" "$@"; }
  git -C "$repo_root" -c core.hooksPath="$plan_hooks" worktree add --quiet --no-track -b "$tracking" "$wt" "$base_ref" >/dev/null 2>&1 \
    || blocked "branche de suivi $tracking impossible à créer depuis $base_ref" "rien de créé"
  write_batch "$wt/$rel_dir" "$work" "$id" "$slug" "$base_ref" \
    || blocked "écriture du dossier $rel_dir en échec" "branche locale $tracking sans commit"
  # Tous les fichiers écrits sauf le tableau de couverture, quel que soit leur nom : aucun
  # fichier généré n'échappe au contrôle.
  lot_files=()
  for f in "$wt/$rel_dir"/*.md; do [[ "$f" == */coverage.md ]] || lot_files+=("$f"); done
  if ! cmd_check_lot "${lot_files[@]}" > "$work/check-lot.out"; then
    blocked "fichiers de lot non conformes ($(grep 'REFUS' "$work/check-lot.out" | sed -n 1p))" "branche locale $tracking sans commit"
  fi
  gpl add -- "$rel_dir" >/dev/null 2>&1 || blocked "git add en échec" "branche locale $tracking sans commit"
  gpl commit -q -m "docs(batch): planifier le chantier $id" >/dev/null 2>"$work/commit.err" \
    || blocked "commit refusé ($(tail -1 "$work/commit.err"))" "branche locale $tracking sans commit"
  # Périmètre : préfixe de chemin exact (aucun motif), renommages non détectés, échec de git refusé.
  diff_out="$(gpl diff --no-renames --name-only "$base_ref" HEAD 2>/dev/null)" \
    || blocked "contrôle du périmètre impossible (git diff en échec)" "branche locale $tracking commitée, non poussée"
  while IFS= read -r f; do
    [[ -z "$f" || "$f" == "$rel_dir/"* ]] && continue
    blocked "la branche de suivi contient autre chose que $rel_dir ($f)" "branche locale $tracking commitée, non poussée"
  done <<< "$diff_out"
  gpl push -q origin "refs/heads/$tracking:refs/heads/$tracking" >/dev/null 2>"$work/push.err" \
    || blocked "push de $tracking refusé ($(tail -1 "$work/push.err"))" "branche locale $tracking commitée, non poussée"

  # 4. PR de suivi en brouillon (décision 27 : la commande déclare savoir le faire).
  pr_cmd="$(project_config_scalar delivery pr_create_cmd "" "$repo_root")"
  {
    printf 'PR de suivi du chantier `%s`, en brouillon. Elle ne contient que le dossier `%s`, jamais de code ; elle ne se fusionne pas avant la fin du chantier.\n\n' "$id" "$rel_dir"
    printf '| Lot | Périmètre | Fiche | Dépend de | Titre |\n|---|---|---|---|---|\n'
    awk -F'\t' -v s="$slug" '{ printf "| %s-%s | %s | %s | %s | %s |\n", s, $1, $2, $3, ($4 == "" ? "—" : $4), $5 }' "$work/lots.tsv"
  } > "$work/pr-body.md"
  pr_out="$(cd "$wt" && AIC_PR_DRAFT=1 AIC_PR_BRANCH="$tracking" AIC_PR_BASE="$base_name" \
    AIC_PR_TITLE="Chantier $id — suivi" AIC_PR_BODY_FILE="$work/pr-body.md" bash -c "$pr_cmd" 2>"$work/pr.err")" || pr_rc=$?
  [[ "$pr_rc" -eq 0 ]] || blocked "ouverture de la PR de suivi en échec (code $pr_rc : $(tail -1 "$work/pr.err"))" "branche $tracking poussée, PR non ouverte"
  pr_url="$(printf '%s\n' "$pr_out" | grep -v '^[[:space:]]*$' | tail -1)"

  # 5. Adresse de la PR de suivi inscrite dans chaque fichier de lot (clé tracking_pr), pour que le
  # compte rendu la donne à l'opérateur : second commit sur la branche de suivi, poussé sans forcer.
  # Une adresse absente ou d'une autre forme n'est pas inscrite ; le compte rendu nomme alors la branche.
  local pr_note="non rendue par la commande, non inscrite"
  if [[ "$pr_url" =~ ^[a-z][a-z0-9+.-]*://[^[:space:]]+$ ]]; then
    for f in "${lot_files[@]}"; do
      awk -v u="$pr_url" 'NR > 1 && !done && $0 == "---" { print "tracking_pr: " u; done = 1 } { print }' "$f" > "$f.tmp" && mv "$f.tmp" "$f" \
        || blocked "inscription de l'adresse de la PR de suivi en échec ($f)" "PR de suivi ouverte ($pr_url), branche $tracking poussée sans son adresse"
    done
    cmd_check_lot "${lot_files[@]}" > "$work/check-lot.out" \
      || blocked "fichiers de lot non conformes après l'inscription de l'adresse ($(grep 'REFUS' "$work/check-lot.out" | sed -n 1p))" "PR de suivi ouverte ($pr_url), branche $tracking poussée sans son adresse"
    local planned_head tpr_files want_files
    planned_head="$(gpl rev-parse -q --verify HEAD 2>/dev/null)" || blocked "tête de la branche de suivi illisible" "PR de suivi ouverte ($pr_url), branche $tracking poussée sans son adresse"
    want_files="$(for f in "${lot_files[@]}"; do printf '%s\n' "$rel_dir/${f##*/}"; done | LC_ALL=C sort)"
    gpl add -- "${lot_files[@]}" >/dev/null 2>&1 || blocked "git add en échec" "PR de suivi ouverte ($pr_url), branche $tracking poussée sans son adresse"
    gpl commit -q -m "docs(batch): inscrire l'adresse de la PR de suivi du chantier $id" >/dev/null 2>"$work/commit.err" \
      || blocked "commit de l'adresse de la PR de suivi refusé ($(tail -1 "$work/commit.err"))" "PR de suivi ouverte ($pr_url), branche $tracking poussée sans son adresse"
    # Contrôle après les hooks : parent = commit de planification poussé, seuls les fichiers de lot changent.
    tpr_files="$(gpl diff-tree --no-renames --no-commit-id --name-only -r "$planned_head" HEAD 2>/dev/null | LC_ALL=C sort)" \
      || blocked "contrôle du commit de l'adresse impossible (git diff-tree en échec)" "PR de suivi ouverte ($pr_url), adresse commitée sur la branche locale $tracking, non poussée"
    [[ "$(gpl rev-parse -q --verify "HEAD^" 2>/dev/null)" == "$planned_head" && "$tpr_files" == "$want_files" ]] \
      || blocked "le commit de l'adresse ne part pas du commit de planification ou touche autre chose que les fichiers de lot ($(printf '%s' "$tpr_files" | paste -sd' ' -))" "PR de suivi ouverte ($pr_url), adresse commitée sur la branche locale $tracking, non poussée"
    gpl push -q origin "refs/heads/$tracking:refs/heads/$tracking" >/dev/null 2>"$work/push.err" \
      || blocked "push de l'adresse de la PR de suivi refusé ($(tail -1 "$work/push.err"))" "PR de suivi ouverte ($pr_url), adresse commitée sur la branche locale $tracking, non poussée"
    pr_note="inscrite dans chaque fichier de lot (tracking_pr)"
  elif [[ -n "$pr_url" ]]; then
    pr_note="« $pr_url » n'est pas une adresse, non inscrite"
  fi

  cat <<EOF

Chantier planifié : $id
- branche de suivi : $tracking (poussée, sans suivi de $base_name)
- PR de suivi en brouillon : ${pr_url:-adresse non rendue par la commande} (adresse $pr_note)
- fichiers : $rel_dir/ ($lots_count lot(s) à l'état planned, coverage.md)
BATCH: planned id=$id branch=$tracking lots=$lots_count pr=${pr_url:-inconnue}
EOF
  return 0
}

# ── boucle de correction (lot 5 ; décisions 22, 25, 26 et 27 du cadrage) ─────────────
# Option allumée seulement, la boucle remplace « une revue, au plus une ronde de correction »
# (application-review.md) et la ronde unique de dev-annexe.md. Une ronde = correction, suite
# complète rejouée, nouvelles revues ; aucun plafond. Après chaque ronde (la ronde initiale porte
# le numéro 0), le coordinateur appelle `round` avec une option --review par revue exigée
# (clé required_reviews du fichier de lot, [adverse] par défaut) : type, empreinte du delta relu,
# nombres de constats bloquants, majeurs et mineurs que donne le relecteur, jamais reclassés.
# La commande inscrit une ligne dans la section « ## Rondes » du fichier de lot (sommes de la
# ronde, verdict adverse, empreinte entière, détail par type), met `rounds` au numéro de la ronde
# et rend la sortie (lot 9, livraison par gravité) :
#   deliver        verdict adverse autre que blocked et aucun bloquant ni majeur dans toutes les
#                  revues : livraison ordinaire, PR ordinaire ; les mineurs ouverts sont listés
#                  dans « ## À vérifier avant fusion » (exigée et non vide dans ce cas) ;
#   continue       sinon, avec une baisse des bloquants et majeurs : ronde suivante ;
#   not-converged  la somme des bloquants et majeurs ne baisse pas ROUND_STALL rondes de suite :
#                  lot non abouti, preuve « non abouti », PR en brouillon marquée « non abouti » ;
#   blocked        situation de blocage (--blocked) : ni commit, ni push, ni PR.
# Refus sans rien écrire, code 2 : forme invalide, revue adverse absente ou répétée, type répété,
# types différents de required_reviews, empreintes différentes dans la ronde, empreinte égale à
# celle de la ronde précédente (aucune revue relancée sur un delta inchangé), ancien --open=,
# livraison avec des mineurs ouverts sans « ## À vérifier avant fusion » remplie.
# Une ligne de l'ancien format (« <M> défaut(s) ouvert(s) ») compte <M> bloquants et majeurs et
# zéro mineur (lecture prudente). La commande n'écrit que le fichier de lot ; elle ne commite, ne
# pousse et n'ouvre rien. Option éteinte : code 3, quels que soient les arguments.
ROUND_STALL=2
NUM_RE='^(0|[1-9][0-9]*)$'
FP_RE='^sha256:[0-9a-f]{64}$'
ROUND_OLD_RE='^- revue ([0-9]+) : ([0-9]+) défaut[(]s[)] ouvert[(]s[)], verdict (.+)$'
ROUND_NEW_RE='^- revue ([0-9]+) : ([0-9]+) bloquant[(]s[)], ([0-9]+) majeur[(]s[)], ([0-9]+) mineur[(]s[)], verdict (go|go avec réserves|blocked), delta ([^ ,]+), détail (.+)$'
ROUND_REVIEW_RE='^([^,]+),([^,]+),([^,]+),([^,]+),([^,]+)$'
ROUND_NEW_FORM='--verdict=<verdict de la revue adverse> --review=<type>,<empreinte>,<bloquants>,<majeurs>,<mineurs>, une option --review par revue de la ronde'
# round_refuse <fichier> <motif> — refus du contrat de ronde : code 2, rien n'est écrit.
round_refuse() { printf "ROUND: REFUS — %s : %s ; rien n'est écrit\n" "$1" "$2"; return 2; }
# round_detail_ok <détail> <B> <M> <m> — vrai si le détail « type=b/M/m ; … » est bien formé
# (types distincts, adverse présent, nombres canoniques) et si ses sommes valent B, M et m.
round_detail_ok() {
  local d="$1" part t v b M m sb=0 sM=0 sm=0 seen=" " adv=0
  while IFS= read -r part; do
    [[ "$part" =~ ^([a-z0-9-]+)=([0-9]+)/([0-9]+)/([0-9]+)$ ]] || return 1
    t="${BASH_REMATCH[1]}"; b="${BASH_REMATCH[2]}"; M="${BASH_REMATCH[3]}"; m="${BASH_REMATCH[4]}"
    for v in "$b" "$M" "$m"; do [[ "$v" =~ $NUM_RE ]] || return 1; done
    [[ "$seen" != *" $t "* ]] || return 1
    seen="$seen$t "; [[ "$t" != adverse ]] || adv=1
    sb=$((sb + b)); sM=$((sM + M)); sm=$((sm + m))
  done < <(printf '%s\n' "$d" | awk '{ n = split($0, p, / ; /); for (i = 1; i <= n; i++) print p[i] }')
  [[ "$adv" -eq 1 && "$sb" == "$2" && "$sM" == "$3" && "$sm" == "$4" ]]
}
cmd_round() {
  local file="" verdict="" blocked="" arg st rounds rounds_new k i stall decision rec backup newf set_verdict=0 win
  local open_seen=0 nrev=0 nadv=0 r t f b M m fp="" sumB=0 sumM=0 summ=0 detail="" lastfp="" lastnum="" line
  local seen=" " req=" " req_list="" have=" "
  local -a c=() reviews=() hist=()
  # Option éteinte : la règle ordinaire s'applique, avant toute lecture des arguments.
  if ! dev_unattended_on; then
    printf "aic.sh dev round : option de chantier autonome %s ; la règle ordinaire s'applique (une revue, au plus une ronde de correction).\n" "$(_dev_unattended_label)" >&2
    return 3
  fi
  for arg in "$@"; do
    case "$arg" in
      --open=*) open_seen=1 ;;
      --verdict=*) verdict="${arg#--verdict=}"; set_verdict=1 ;;
      --review=*) reviews+=("${arg#--review=}"); nrev=$((nrev + 1)) ;;
      --blocked=*) blocked="${arg#--blocked=}" ;;
      -*) die_usage "option « $arg » inconnue pour round" ;;
      *) [[ -z "$file" ]] || die_usage "round attend un seul fichier de lot"; file="$arg" ;;
    esac
  done
  [[ "$open_seen" -eq 0 ]] || die_usage "--open=<n> n'est plus accepté (lot 9, livraison par gravité) : $ROUND_NEW_FORM ; ou --blocked=<raison>"
  [[ -n "$file" ]] || die_usage "round attend un fichier de lot"
  if [[ -n "$blocked" ]]; then
    [[ "$set_verdict" -eq 0 && "$nrev" -eq 0 ]] || die_usage "--blocked exclut --verdict et --review"
    [[ "$blocked" != *$'\n'* ]] || die_usage "--blocked : raison sur une seule ligne"
  else
    case "$verdict" in go|"go avec réserves"|blocked) ;; *) die_usage "--verdict=go, « go avec réserves » ou blocked attendu (ou --blocked=<raison>)" ;; esac
    [[ "$nrev" -gt 0 ]] || die_usage "au moins --review=adverse,<empreinte>,<bloquants>,<majeurs>,<mineurs> attendu : $ROUND_NEW_FORM"
    for r in "${reviews[@]}"; do
      [[ "$r" =~ $ROUND_REVIEW_RE ]] || die_usage "--review=« $r » : forme <type>,<empreinte>,<bloquants>,<majeurs>,<mineurs> attendue"
      t="${BASH_REMATCH[1]}"; f="${BASH_REMATCH[2]}"; b="${BASH_REMATCH[3]}"; M="${BASH_REMATCH[4]}"; m="${BASH_REMATCH[5]}"
      [[ "$t" =~ $REVIEW_TYPE_RE ]] || die_usage "--review : type « $t » hors de la forme [a-z0-9-]+"
      [[ "$f" =~ $FP_RE ]] || die_usage "--review=$t : empreinte « $f » : sortie de delta-fingerprint.sh attendue (sha256: et 64 caractères hexadécimaux)"
      # Décimal canonique : bash lirait `010` en base huit dans les comparaisons.
      for i in "$b" "$M" "$m"; do
        [[ "$i" =~ $NUM_RE ]] || die_usage "--review=$t : nombre « $i » hors du décimal canonique (sans zéro en tête)"
      done
      [[ "$seen" != *" $t "* ]] || die_usage "--review : revue « $t » répétée dans la ronde (une option par revue)"
      seen="$seen$t "; [[ "$t" != adverse ]] || nadv=$((nadv + 1))
      if [[ -z "$fp" ]]; then fp="$f"
      elif [[ "$f" != "$fp" ]]; then die_usage "--review : empreintes différentes dans la ronde ($fp, $f) : toutes les revues d'une ronde portent sur le même delta"
      fi
    done
    [[ "$nadv" -eq 1 ]] || die_usage "--review=adverse,… attendu exactement une fois (verdict porté par --verdict)"
  fi
  [[ -f "$file" ]] || { printf 'ROUND: REFUS — %s : fichier introuvable\n' "$file"; return 4; }
  if ! check_lot_file "$file" > "${TMPDIR:-/tmp}/aic-round.$$" 2>&1; then
    cat "${TMPDIR:-/tmp}/aic-round.$$"; rm -f "${TMPDIR:-/tmp}/aic-round.$$"
    printf 'ROUND: REFUS — %s : fichier de lot non conforme, rien n%sest écrit\n' "$file" "'"; return 4
  fi
  rm -f "${TMPDIR:-/tmp}/aic-round.$$"
  st="$(feature_frontmatter_scalar "$file" status)"
  [[ "$st" == running ]] || { printf 'ROUND: REFUS — %s : état « %s », une ronde ne concerne qu%sun lot running\n' "$file" "$st" "'"; return 4; }
  rounds="$(feature_frontmatter_scalar "$file" rounds)"
  # Historique : une ligne par ronde dans « ## Rondes », numérotées 0, 1, 2… sans trou ; seules
  # les sommes des bloquants et majeurs servent au calcul de non-convergence.
  k=0 win=0
  # Lire d'abord, écrire ensuite : avec Bash 3.2, une boucle qui écrit dans un tube pendant que
  # son propre processus enfant se termine perd son écriture (« Interrupted system call »).
  while IFS= read -r line; do hist+=("$line"); done < <(awk '/^## Rondes[ \t]*$/ { s = 1; next } /^## / { s = 0 } s && /^- (revue|blocage) / { print }' "$file")
  for line in ${hist[@]+"${hist[@]}"}; do
    [[ -n "$line" ]] || continue
    # Un blocage interrompt la boucle : après une relance, la stagnation ne compte que les revues
    # qui le suivent (lot 6).
    if [[ "$line" == "- blocage "* ]]; then win="$k"; continue; fi
    if [[ "$line" =~ $ROUND_NEW_RE ]]; then
      i="${BASH_REMATCH[1]}"; b="${BASH_REMATCH[2]}"; M="${BASH_REMATCH[3]}"; m="${BASH_REMATCH[4]}"; f="${BASH_REMATCH[6]}"; r="${BASH_REMATCH[7]}"
      for t in "$b" "$M" "$m"; do
        [[ "$t" =~ $NUM_RE ]] || { printf 'ROUND: REFUS — %s : revue %s, nombre « %s » hors du décimal canonique\n' "$file" "$i" "$t"; return 4; }
      done
      if [[ ! "$f" =~ $FP_RE ]] || ! round_detail_ok "$r" "$b" "$M" "$m"; then
        printf 'ROUND: REFUS — %s : historique des rondes incohérent (revue %s : empreinte ou détail par type illisible, ou détail différent des sommes)\n' "$file" "$i"; return 4
      fi
      st=$((b + M)); lastfp="$f"; lastnum="$i"
    elif [[ "$line" =~ $ROUND_OLD_RE ]]; then
      # Ancien format : le total compte comme bloquants et majeurs (lecture prudente).
      i="${BASH_REMATCH[1]}"; st="${BASH_REMATCH[2]}"
      [[ "$st" =~ $NUM_RE ]] || { printf 'ROUND: REFUS — %s : revue %s, nombre de défauts « %s » hors du décimal canonique\n' "$file" "$i" "$st"; return 4; }
      lastfp=""; lastnum="$i"
    else
      printf 'ROUND: REFUS — %s : historique des rondes incohérent (ligne illisible : %s)\n' "$file" "$line"; return 4
    fi
    [[ "$i" == "$k" ]] || { printf 'ROUND: REFUS — %s : historique des rondes incohérent (revue %s attendue, %s lue)\n' "$file" "$k" "$i"; return 4; }
    c+=("$st"); k=$((k + 1))
  done
  if [[ "$k" -eq 0 && "$rounds" != 0 ]] || [[ "$k" -gt 0 && "$rounds" != "$((k - 1))" ]]; then
    printf 'ROUND: REFUS — %s : rounds vaut %s, incohérent avec les %s revue(s) inscrite(s)\n' "$file" "$rounds" "$k"; return 4
  fi
  if [[ -n "$blocked" ]]; then
    decision=blocked; rec="- blocage après la revue $((k - 1)) : $blocked"; [[ "$k" -gt 0 ]] || rec="- blocage avant la revue initiale : $blocked"
    rounds_new=""
  else
    # Revues exigées : exactement les types de required_reviews ; détail dans leur ordre.
    req_list="$(lot_required_reviews "$file")" || { printf 'ROUND: REFUS — %s : required_reviews illisible\n' "$file"; return 4; }
    while IFS= read -r t; do [[ -n "$t" ]] && req="$req$t "; done <<< "$req_list"
    for r in "${reviews[@]}"; do
      t="${r%%,*}"
      [[ "$req" == *" $t "* ]] || { round_refuse "$file" "revue « $t » non exigée par required_reviews (exigées :$req) : la ronde porte exactement les revues exigées"; return; }
    done
    while IFS= read -r t; do
      [[ -n "$t" ]] || continue
      [[ "$seen" == *" $t "* ]] || { round_refuse "$file" "revue « $t » exigée par required_reviews absente de la ronde (exigées :$req)"; return; }
      for r in "${reviews[@]}"; do
        [[ "${r%%,*}" == "$t" ]] || continue
        IFS=, read -r t f b M m <<< "$r"
        sumB=$((sumB + b)); sumM=$((sumM + M)); summ=$((summ + m))
        detail="$detail${detail:+ ; }$t=$b/$M/$m"
      done
    done <<< "$req_list"
    if [[ -n "$lastfp" && "$fp" == "$lastfp" ]]; then
      round_refuse "$file" "empreinte $fp identique à celle de la revue $lastnum : aucune revue relancée sur un delta inchangé"; return
    fi
    c+=("$((sumB + sumM))")
    rec="- revue $k : $sumB bloquant(s), $sumM majeur(s), $summ mineur(s), verdict $verdict, delta $fp, détail $detail"; rounds_new="$k"
    if [[ "$verdict" != blocked && "$((sumB + sumM))" -eq 0 ]]; then
      decision=deliver
      # Mineurs ouverts : listés dans « ## À vérifier avant fusion », qui doit exister et ne pas être vide.
      if [[ "$summ" -gt 0 ]] && ! awk '/^## À vérifier avant fusion[ \t]*$/ { s = 1; next } /^## / { s = 0 } s && /[^ \t]/ { ok = 1 } END { exit !ok }' "$file"; then
        round_refuse "$file" "$summ mineur(s) ouvert(s) : les lister dans la section « ## À vérifier avant fusion » du fichier de lot (absente ou vide) avant la livraison"; return
      fi
    else
      # Non abouti : pas de baisse des bloquants et majeurs sur chacune des ROUND_STALL dernières rondes.
      stall=0
      for ((i = k; i >= 1 && i > k - ROUND_STALL && i - 1 >= win; i--)); do
        [[ "${c[i]}" -ge "${c[i - 1]}" ]] && stall=$((stall + 1))
      done
      if [[ "$stall" -ge "$ROUND_STALL" ]]; then decision="not-converged"; else decision="continue"; fi
    fi
  fi
  # Écriture sûre : sauvegarde vérifiée, nouveau contenu préparé à part, installation puis contrôle ;
  # tout échec remet le fichier en l'état, et une restauration qui échoue garde la sauvegarde.
  backup="$(mktemp "${TMPDIR:-/tmp}/aic-round-lot.XXXXXX")" || { printf 'ROUND: REFUS — sauvegarde impossible, rien n%sest écrit\n' "'"; return 4; }
  newf="$(mktemp "${TMPDIR:-/tmp}/aic-round-new.XXXXXX")" || { rm -f "$backup"; printf 'ROUND: REFUS — fichier de travail impossible, rien n%sest écrit\n' "'"; return 4; }
  if ! cp "$file" "$backup" || ! cmp -s "$file" "$backup"; then
    rm -f "$backup" "$newf"; printf 'ROUND: REFUS — %s : sauvegarde impossible, rien n%sest écrit\n' "$file" "'"; return 4
  fi
  round_restore() {
    if cmp -s "$backup" "$file" || { cp "$backup" "$file" && cmp -s "$backup" "$file"; }; then
      rm -f "$backup" "$newf"
      printf 'ROUND: REFUS — %s : %s ; fichier remis en l%sétat\n' "$file" "$1" "'"; return 4
    fi
    rm -f "$newf"
    printf 'ROUND: BLOCAGE — %s : %s, puis restauration en échec ; sauvegarde conservée : %s\n' "$file" "$1" "$backup"; return 5
  }
  if ! ROUND_LINE="$rec" awk -v r="$rounds_new" '
    NR == 1 && $0 == "---" { fm = 1; print; next }
    fm && $0 == "---" { fm = 0; print; next }
    fm && /^rounds:/ { if (r != "") print "rounds: " r; else print; next }
    /^## Rondes[ \t]*$/ { insec = 1; print; next }
    insec && /^## / { print ENVIRON["ROUND_LINE"]; print ""; done = 1; insec = 0 }
    { print }
    END { if (insec) { print ENVIRON["ROUND_LINE"]; done = 1 } if (!done) { print ""; print "## Rondes"; print ""; print ENVIRON["ROUND_LINE"] } }' "$backup" > "$newf"; then
    round_restore "nouveau contenu impossible à préparer"; return
  fi
  if ! cp "$newf" "$file" || ! cmp -s "$newf" "$file"; then round_restore "écriture du fichier de lot en échec"; return; fi
  if ! check_lot_file "$file" >/dev/null 2>&1; then round_restore "le fichier écrit ne serait plus conforme"; return; fi
  rm -f "$backup" "$newf"
  case "$decision" in
    deliver)
      printf 'ROUND: deliver rounds=%s\nAucun constat bloquant ni majeur dans les revues exigées : livraison ordinaire du lot (preuve de cette ronde, delta %s, PR ordinaire).\n' "$rounds_new" "$fp"
      [[ "$summ" -eq 0 ]] || printf 'Mineurs ouverts : %s, listés dans « ## À vérifier avant fusion » ; les reprendre dans la description de la PR.\n' "$summ" ;;
    continue) printf 'ROUND: continue rounds=%s next=%s\nRonde %s : corriger, rejouer la suite complète, nouvelles revues sur le nouveau delta, puis aic.sh dev round.\n' "$rounds_new" "$((k + 1))" "$((k + 1))" ;;
    not-converged) printf 'ROUND: not-converged rounds=%s\nAucune baisse des constats bloquants et majeurs %s rondes de suite : lot non abouti. Déposer une preuve au verdict « non abouti », puis ouvrir seulement une PR en brouillon marquée « non abouti » (AIC_PR_DRAFT=1) ; aucune PR ordinaire.\n' "$rounds_new" "$ROUND_STALL" ;;
    blocked) printf 'ROUND: blocked rounds=%s\nBlocage : lot arrêté sans commit, sans push et sans PR (%s).\n' "$rounds" "$blocked" ;;
  esac
  return 0
}

# ── trancher ou mettre de côté (lot 6 ; décisions 4, 8, 10, 11, 15, 16, 19, 20 et 24) ─────────
# Trois aides en lecture seule pour le coordinateur du chantier ; aucune n'écrit, ne commite, ne
# pousse ni n'ouvre quoi que ce soit : le coordinateur inscrit lui-même les changements d'état
# (procédure .ai/workflows/dev-chantier.md), puis `check-lot` les contrôle.
#   base <lot>                    branche de départ du lot ;
#   complement <lot> --scope=<p>  besoin indispensable dans un autre périmètre : lot complémentaire,
#                                 ou blocage ;
#   relaunch <lot> [--host=<p>]   relance d'un lot bloqué ou en attente : reprise du dossier de
#                                 travail, départ de zéro, attente ou blocage.
# Les décisions rendent 0 avec une ligne BASE:, COMPLEMENT: ou RELAUNCH: ; un dossier de chantier
# illisible ou un fichier de lot non conforme rend 4 ; option éteinte, 3.

# batch_lots <dossier> — fichiers de lot du dossier (<nom-court>-NN.md), un par ligne, triés.
batch_lots() { find "$1" -maxdepth 1 -type f -name '*-[0-9][0-9].md' 2>/dev/null | LC_ALL=C sort; }

# batch_load <fichier-de-lot> — contrôle tout le dossier du chantier et remplit BATCH_TSV :
# id, numéro, périmètre, fiche, état, requested_by, host, worktree, dépendances (séparées par
# des virgules) ; séparateur \037. Rend 4 et affiche les refus si un fichier n'est pas conforme.
BATCH_TSV="" BATCH_BASE=""
batch_load() {
  local file="$1" dir f out id deps sep=$'\037' cov
  local -a lots=()
  [[ -f "$file" ]] || { printf '%s : fichier introuvable\n' "$file"; return 4; }
  dir="$(cd "$(dirname "$file")" && pwd)"
  BATCH_TSV=""
  # Lire d'abord, écrire ensuite : avec Bash 3.2, une boucle qui écrit dans un tube pendant que
  # son propre processus enfant se termine perd son écriture (« Interrupted system call »).
  while IFS= read -r f; do [[ -n "$f" ]] && lots+=("$f"); done < <(batch_lots "$dir")
  for f in ${lots[@]+"${lots[@]}"}; do
    if ! out="$(check_lot_file "$f" 2>&1)"; then
      printf '%s\n%s : fichier de lot non conforme dans le dossier du chantier\n' "$out" "$f"; return 4
    fi
    id="$(feature_frontmatter_scalar "$f" id)"
    # Dépendances lues par yq, le lecteur qui a validé le fichier : une liste non indentée ou en
    # flux est lue comme check_lot_file l'a acceptée ; un échec de lecture refuse.
    if ! deps="$(LC_ALL=C awk 'NR == 1 { next } $0 == "---" { exit } { print }' "$f" | yq -r '.depends_on // [] | .[]' 2>/dev/null)"; then
      printf '%s : dépendances illisibles par yq\n' "$f"; return 4
    fi
    deps="$(printf '%s\n' "$deps" | grep -v '^$' | paste -sd, -)"
    BATCH_TSV="$BATCH_TSV$id$sep${id##*-}$sep$(feature_frontmatter_scalar "$f" scope)$sep$(feature_frontmatter_scalar "$f" feature)$sep$(feature_frontmatter_scalar "$f" status)$sep$(feature_frontmatter_scalar "$f" requested_by 2>/dev/null)$sep$(feature_frontmatter_scalar "$f" host 2>/dev/null)$sep$(feature_frontmatter_scalar "$f" worktree 2>/dev/null)$sep$deps"$'\n'
  done
  id="$(basename "$file" .md)"
  [[ "$BATCH_TSV" == "$id$sep"* || "$BATCH_TSV" == *$'\n'"$id$sep"* ]] || { printf '%s : pas un fichier de lot du dossier (<nom-court>-NN.md)\n' "$file"; return 4; }
  cov="$dir/coverage.md"
  BATCH_BASE="$(sed -n 's/^Base : `\([^`]*\)`.*/\1/p' "$cov" 2>/dev/null | sed -n 1p)"
  [[ "$BATCH_BASE" =~ ^[A-Za-z0-9._/-]+$ ]] || { printf '%s : ligne « Base : `<branche>` » absente ou illisible ; branche d%sintégration inconnue\n' "$cov" "'"; return 4; }
  return 0
}

# batch_field <id> <n°> — champ n° (1 id … 9 dépendances) du lot <id> dans BATCH_TSV.
batch_field() { awk -F$'\037' -v id="$1" -v n="$2" '$1 == id { print $n; exit }' <<<"$BATCH_TSV"; }

# base_candidates <id> — lots livrés dont le lot doit partir : ses ancêtres (depends_on,
# transitif) et les autres lots livrés de sa fiche ; un lot non abouti (PR en brouillon) n'en est
# jamais un, seul l'état delivered compte. Sortie : « candidate <id> <ref> » par lot, ou
# « not-started <id> <état> » si une dépendance directe n'est pas livrée.
base_candidates() {
  printf '%s' "$BATCH_TSV" | awk -F$'\037' -v me="$1" '
    { id[NR] = $1; num[$1] = $2; scope[$1] = $3; feat[$1] = $4; st[$1] = $5; deps[$1] = $9 }
    END {
      n = split(deps[me], d, ",")
      for (i = 1; i <= n; i++) if (d[i] != "" && st[d[i]] != "delivered") { print "not-started " d[i] " " (d[i] in st ? st[d[i]] : "inconnu"); exit }
      # Ancêtres transitifs.
      todo = deps[me]; anc[""] = 0
      while (todo != "") {
        m = split(todo, q, ","); todo = ""
        for (i = 1; i <= m; i++) if (q[i] != "" && !(q[i] in anc)) { anc[q[i]] = 1; todo = todo "," deps[q[i]] }
      }
      for (k = 1; k <= NR; k++) {
        x = id[k]
        if (x == me || st[x] != "delivered") continue
        if (!(x in anc) && feat[x] != feat[me]) continue
        print "candidate " x " origin/aic/" scope[x] "-" x
      }
    }'
}

# base_of <id> — branche de départ : parmi les candidats, celle qui contient toutes les autres
# (ascendance git, jamais l'ordre de création) ; aucun candidat : la branche d'intégration.
# Sortie : « <ref> <origine> », « not-started <id> <état> », « missing <id> <ref> » (branche
# introuvable) ou « diverged <id>,<id>… » (aucune branche ne contient toutes les autres).
base_of() {
  local out kind x ref c o ok best="" bestref="" ids="" n=0
  local -a cid=() cref=()
  out="$(base_candidates "$1")"
  while read -r kind x ref; do
    case "$kind" in
      not-started) printf 'not-started %s %s\n' "$x" "$ref"; return 0 ;;
      candidate)
        git -C "$repo_root" rev-parse --verify -q "$ref^{commit}" >/dev/null || { printf 'missing %s %s\n' "$x" "$ref"; return 0; }
        cid+=("$x"); cref+=("$ref"); ids="$ids${ids:+,}$x"; n=$((n + 1)) ;;
    esac
  done <<< "$out"
  if [[ "$n" -eq 0 ]]; then printf '%s integration\n' "$BATCH_BASE"; return 0; fi
  for ((c = 0; c < n; c++)); do
    ok=1
    for ((o = 0; o < n; o++)); do
      [[ "$o" -eq "$c" ]] && continue
      git -C "$repo_root" merge-base --is-ancestor "${cref[o]}" "${cref[c]}" 2>/dev/null || { ok=0; break; }
    done
    # Branches au même commit : le plus grand numéro, pour une sortie stable.
    if [[ "$ok" -eq 1 ]] && { [[ -z "$best" ]] || [[ "$((10#${cid[c]##*-}))" -gt "$((10#${best##*-}))" ]]; }; then
      best="${cid[c]}"; bestref="${cref[c]}"
    fi
  done
  if [[ -z "$best" ]]; then printf 'diverged %s\n' "$ids"; return 0; fi
  printf '%s %s\n' "$bestref" "$best"
}

lot6_common() {
  if ! dev_unattended_on; then
    printf "aic.sh dev %s : option de chantier autonome %s ; sans objet hors d'un chantier autonome.\n" "$1" "$(_dev_unattended_label)" >&2
    return 3
  fi
  return 0
}

cmd_base() {
  [[ $# -eq 1 ]] || die_usage "base attend un fichier de lot"
  local me b b1 b2 b3
  lot6_common base || return 3
  batch_load "$1" || { printf 'BASE: REFUS — %s\n' "dossier du chantier non conforme, aucune décision"; return 4; }
  me="$(basename "$1" .md)"
  b="$(base_of "$me")"
  read -r b1 b2 b3 <<< "$b"
  if [[ "$b1" == not-started ]]; then
    printf 'BASE: not-started dependency=%s status=%s\nDépendance non livrée : le lot ne part pas (état not-started, issue not-delivered).\n' "$b2" "$b3"
  elif [[ "$b1" == diverged ]]; then
    printf 'BASE: not-started reason=branches-divergentes lots=%s\nAucune branche des lots livrés à reprendre ne contient toutes les autres : le lot ne part pas (état not-started, issue not-delivered).\n' "$b2"
  elif [[ "$b1" == missing ]]; then
    printf 'BASE: REFUS — branche %s du lot livré %s introuvable (git fetch ?), aucune décision\n' "$b3" "$b2"; return 4
  else
    printf 'BASE: %s from=%s\n' "$b1" "$b2"
  fi
  return 0
}

cmd_complement() {
  local file="" scope="" arg me st myscope feat deps n next fiche_tmp scopes rc=0 x
  for arg in "$@"; do
    case "$arg" in
      --scope=*) scope="${arg#--scope=}" ;;
      -*) die_usage "option « $arg » inconnue pour complement" ;;
      *) [[ -z "$file" ]] || die_usage "complement attend un seul fichier de lot"; file="$arg" ;;
    esac
  done
  [[ -n "$file" ]] || die_usage "complement attend un fichier de lot"
  [[ "$scope" =~ $SCOPE_RE ]] || die_usage "--scope=<périmètre du besoin> attendu"
  lot6_common complement || return 3
  batch_load "$file" || { printf 'COMPLEMENT: REFUS — dossier du chantier non conforme, aucune décision\n'; return 4; }
  me="$(basename "$file" .md)"
  st="$(batch_field "$me" 5)"; myscope="$(batch_field "$me" 3)"; feat="$(batch_field "$me" 4)"; deps="$(batch_field "$me" 9)"
  [[ "$st" == running ]] || { printf 'COMPLEMENT: REFUS — %s : état « %s », seul un lot running demande un lot complémentaire\n' "$me" "$st"; return 4; }
  [[ "$scope" != "$myscope" ]] || die_usage "--scope=$scope est le périmètre du lot : ce n'est pas un besoin dans un autre périmètre"
  # Périmètres annoncés par la fiche, lus sur la branche d'intégration du chantier.
  fiche_tmp="$(mktemp "${TMPDIR:-/tmp}/aic-complement.XXXXXX")" || { printf 'COMPLEMENT: REFUS — fichier temporaire impossible\n'; return 4; }
  if ! fetch_feature "$BATCH_BASE" "$feat" "$fiche_tmp"; then
    rm -f "$fiche_tmp"; printf 'COMPLEMENT: REFUS — fiche %s introuvable sur %s\n' "$feat" "$BATCH_BASE"; return 4
  fi
  scopes="$( (cmd_scopes "$fiche_tmp") 2>/dev/null)" || rc=$?
  rm -f "$fiche_tmp"
  [[ "$rc" -eq 0 ]] || { printf 'COMPLEMENT: REFUS — périmètres de la fiche %s illisibles\n' "$feat"; return 4; }
  if ! grep -qxF -- "$scope" <<<"$scopes"; then
    printf 'COMPLEMENT: blocked reason=périmètre-non-annoncé scope=%s\nBesoin indispensable dans le périmètre « %s », que la fiche %s n%sannonce pas : blocage, lot arrêté, rien n%sest poussé.\n' "$scope" "$scope" "$feat" "'" "'"
    return 0
  fi
  # Un seul lot complémentaire par besoin, une seule relance du lot qui l'a demandé.
  x="$(printf '%s' "$BATCH_TSV" | awk -F$'\037' -v me="$me" '$6 == me { print $1 " " $5 }')"
  if [[ -n "$x" ]]; then
    if grep -Eq ' (planned|running|waiting)$' <<<"$x"; then
      printf 'COMPLEMENT: REFUS — %s : lot complémentaire déjà en cours (%s) ; le lot devrait être waiting\n' "$me" "$(printf '%s\n' "$x" | grep -E ' (planned|running|waiting)$' | sed -n 1p)"; return 4
    fi
    printf 'COMPLEMENT: blocked reason=second-besoin complement=%s\nLe lot a déjà eu son lot complémentaire et sa relance : un second besoin est un blocage, lot arrêté, rien n%sest poussé.\n' "$(printf '%s\n' "$x" | sed -n 1p | cut -d' ' -f1)" "'"
    return 0
  fi
  n="$(printf '%s' "$BATCH_TSV" | awk -F$'\037' '{ if ($2 + 0 > m) m = $2 + 0 } END { print m + 0 }')"
  if [[ "$n" -ge 99 ]]; then
    printf 'COMPLEMENT: blocked reason=99-lots\nLe chantier compte déjà 99 lots (numéro sur deux chiffres) : blocage.\n'; return 0
  fi
  next="${me%-*}-$(printf '%02d' $((10#$n + 1)))"
  printf 'COMPLEMENT: add id=%s scope=%s requested_by=%s depends_on=%s\n' "$next" "$scope" "$me" "${deps:-—}"
  printf 'Créer %s (état planned, fiche %s, requested_by: %s) ; ajouter %s aux depends_on de %s, qui passe waiting avec host et worktree ; aucun code poussé.\n' "$next.md" "$feat" "$me" "$next" "$me"
  return 0
}

cmd_relaunch() {
  local file="" host="" arg me st wt h comp cst b b1 b2 b3
  for arg in "$@"; do
    case "$arg" in
      --host=*) host="${arg#--host=}" ;;
      -*) die_usage "option « $arg » inconnue pour relaunch" ;;
      *) [[ -z "$file" ]] || die_usage "relaunch attend un seul fichier de lot"; file="$arg" ;;
    esac
  done
  [[ -n "$file" ]] || die_usage "relaunch attend un fichier de lot"
  host="${host:-$(hostname 2>/dev/null || uname -n)}"
  lot6_common relaunch || return 3
  batch_load "$file" || { printf 'RELAUNCH: REFUS — dossier du chantier non conforme, aucune décision\n'; return 4; }
  me="$(basename "$file" .md)"
  st="$(batch_field "$me" 5)"; h="$(batch_field "$me" 7)"; wt="$(batch_field "$me" 8)"
  case "$st" in
    blocked) ;;
    waiting)
      comp="$(printf '%s' "$BATCH_TSV" | awk -F$'\037' -v me="$me" '$6 == me { print $1 " " $5 }' | tail -1)"
      [[ -n "$comp" ]] || { printf 'RELAUNCH: REFUS — %s : état waiting sans lot complémentaire (aucun requested_by: %s)\n' "$me" "$me"; return 4; }
      cst="${comp#* }"; comp="${comp%% *}"
      case "$cst" in
        planned|running|waiting)
          printf 'RELAUNCH: wait complement=%s status=%s\nLe lot complémentaire n%sest pas terminé : le lot reste waiting.\n' "$comp" "$cst" "'"; return 0 ;;
        delivered) ;;
        *)
          printf 'RELAUNCH: blocked complement=%s status=%s\nLot complémentaire non livré : le lot en attente devient blocked (issue not-delivered) et garde host et worktree.\n' "$comp" "$cst"; return 0 ;;
      esac ;;
    *) printf 'RELAUNCH: REFUS — %s : état « %s », seul un lot blocked ou waiting se relance\n' "$me" "$st"; return 4 ;;
  esac
  b="$(base_of "$me")"
  read -r b1 b2 b3 <<< "$b"
  if [[ "$b1" == not-started ]]; then
    printf 'RELAUNCH: not-started dependency=%s status=%s\nDépendance non livrée : le lot ne repart pas.\n' "$b2" "$b3"; return 0
  elif [[ "$b1" == diverged ]]; then
    printf 'RELAUNCH: not-started reason=branches-divergentes lots=%s\nAucune branche des lots livrés à reprendre ne contient toutes les autres : le lot ne repart pas.\n' "$b2"; return 0
  elif [[ "$b1" == missing ]]; then
    printf 'RELAUNCH: REFUS — branche %s du lot livré %s introuvable (git fetch ?), aucune décision\n' "$b3" "$b2"; return 4
  fi
  if [[ "$h" == "$host" && -n "$wt" && -d "$wt" ]]; then
    printf 'RELAUNCH: resume worktree=%s base=%s\nReprise du dossier de travail ; le lot repasse running, sans host ni worktree.\n' "$wt" "$b1"
  else
    printf 'RELAUNCH: fresh base=%s reason=%s\nDépart de zéro à partir du fichier de lot, depuis %s ; le lot repasse running, sans host ni worktree.\n' "$b1" "$([[ "$h" != "$host" ]] && echo autre-poste || echo dossier-absent)" "$b1"
  fi
  return 0
}

# ── compte rendu de chantier (lot 7 ; décision 5 du cadrage) ───────────────────────────
# Assemblé à partir des fichiers de lot, seulement quand tous les lots sont dans un état final
# (delivered, not-converged, blocked, not-started). Modèle et six règles du contrat « Compte rendu
# de chantier » : actions de l'opérateur d'abord et numérotées ; trois états de lot ; décisions en
# six lignes ; vérifié et non vérifié pour chaque lot ; langage du contrat de restitution (aucune
# valeur brute du fichier de lot, les rondes restent dans le fichier de lot) ; lot ajouté en cours
# de chantier signalé avec le lot demandeur et son besoin.
#   report <dossier>   lecture seule : compte rendu sur la sortie, ou description de la PR de
#                      suivi avec --pr-body ;
#   finish <dossier>   dépose report.md sur la branche de suivi (vrai commit, hooks compris), la
#                      pousse par une référence explicite, puis met à jour la description de la PR
#                      de suivi et la sort du brouillon par delivery.pr_update_cmd.
# Le corps d'un fichier de lot est lu par ses sections « ## » (procédure dev-chantier.md, « Corps
# d'un fichier de lot ») ; une section manquante ou une décision incomplète refuse (code 4).
REPORT_PR_BODY_MAX=4000
REPORT_LABELS="La question|Le choix retenu|Pourquoi|L'option écartée|Si vous refusez|Où le voir"
# AWK_REPORT — entrée : une ligne par lot, champs séparés par \037 (id, numéro, titre, état, issue,
# pr, rondes, requested_by, host, worktree, dépendances, fichier, scope, fiche). Variables : labels,
# out_report, out_actions, out_prs, slug, rel, tracking, when, has_update, q (apostrophe), tpr (adresse
# de la PR de suivi), base (branche d'intégration), host (poste), docs (racine documentaire), agents
# (« commande=nom|… »), bid (identifiant du chantier) ; dossier du dépôt dans AIC_REPORT_REPO. Écrit le
# compte rendu, les actions (leur titre, une par ligne, sans numéro) et les adresses des PR (une par
# ligne) ; en cas de refus, n'écrit rien, affiche un motif par ligne et sort en 4. Programme lu par
# read depuis un document intégré : ni guillemet simple à échapper, ni substitution de commande.
IFS= read -r -d '' AWK_REPORT <<'AWK_EOF' || true
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function err(i, msg) { E = E "- lot " ID[i] " : " msg "\n" }
function addsec(i, name, item,   prev) {
  # Une case de liste de contrôle (« [ ] ») est retirée : elle est sans objet dans le compte rendu.
  # Puces jointes en une phrase : point final de la précédente retiré, initiale de la suivante en
  # minuscule (« a. » et « B. » donnent « a ; b. », jamais « a. ; B. »).
  item = trim(item); sub(/^\[[ xX]\][ \t]+/, "", item); if (item == "" || name == "") return
  if (!((i, name) in S)) { S[i, name] = item; return }
  prev = S[i, name]; sub(/[.;]$/, "", prev); S[i, name] = prev " ; " lcfirst(item)
}
function has(i, name) { return ((i, name) in S) }
function endsec(i) {
  if (sec == "Décisions" && expect >= 2 && expect <= 6) err(i, "décision " ND[i] " incomplète : il manque « " LAB[expect] " »")
  if (sec != "Décisions") addsec(i, sec, cur)
  cur = ""; expect = 0; lastk = 0
}
function parse(i,   line, state, t, p, lab, val, k, kk, m) {
  state = 0; sec = ""; cur = ""; expect = 0; lastk = 0; ND[i] = 0
  while ((getline line < FILE[i]) > 0) {
    sub(/\r$/, "", line)
    if (state < 2) { if (line == "---") state++; continue }
    if (line ~ /^#+[ \t]/) {
      if (line ~ /^###/) { if (sec != "Décisions") { addsec(i, sec, cur); cur = "" }; lastk = 0; continue }
      endsec(i)
      sec = (line ~ /^##[ \t]/) ? trim(substr(line, 3)) : ""
      continue
    }
    if (trim(line) == "") { if (sec != "Décisions") { addsec(i, sec, cur); cur = "" }; lastk = 0; continue }
    m = (line ~ /^[ \t]*[-*+][ \t]/)
    t = trim(line); if (m) t = trim(substr(t, 2))
    if (sec == "Décisions") {
      if (!m) {
        if (lastk) DV[i, ND[i], lastk] = DV[i, ND[i], lastk] " " t
        else err(i, "section Décisions : ligne « " t " » hors d" q "une décision")
        continue
      }
      p = index(t, ":"); lab = trim(substr(t, 1, p - 1)); val = trim(substr(t, p + 1))
      k = 0; if (p > 0) for (kk = 1; kk <= 6; kk++) if (LAB[kk] == lab) k = kk
      if (k == 0) { err(i, "section Décisions : ligne « " t " » hors des six intitulés"); lastk = 0; continue }
      if (k == 1) {
        if (expect >= 2 && expect <= 6) err(i, "décision " ND[i] " incomplète : il manque « " LAB[expect] " »")
        ND[i]++; expect = 1
      }
      if (k != expect) { err(i, "décision " ND[i] " : « " LAB[expect > 6 ? 1 : (expect < 1 ? 1 : expect)] " » attendu à la place de « " lab " »"); lastk = 0; expect = 0; continue }
      DV[i, ND[i], k] = val; lastk = k; expect = k + 1
      continue
    }
    if (m) { addsec(i, sec, cur); cur = t } else cur = (cur == "") ? t : cur " " t
  }
  close(FILE[i])
  endsec(i)
}
function lot(i) { return "lot " NUM[i] }
function lots_list(s,   a, n, j, r) {
  n = split(s, a, " "); r = ""
  for (j = 1; j <= n; j++) r = r (j == 1 ? "" : (j == n ? " et " : ", ")) a[j]
  return r
}
function pl(n, one, many) { return n " " (n > 1 ? many : one) }
# Minuscule initiale après « : », comme dans le modèle ; un sigle (deux majuscules ou un chiffre en
# tête) reste tel quel.
function lcfirst(s) { return (s ~ /^[A-Z][^A-Z0-9]/) ? tolower(substr(s, 1, 1)) substr(s, 2) : s }
function dot(s) { return (s ~ /[.!?]$/) ? s : s "." }
function state_label(i) {
  if (ST[i] == "delivered") return (ND[i] > 0) ? "Livré avec des décisions à valider" : "Livré, à relire"
  return "Non livré, à reprendre"
}
# Gestes de l'opérateur (règle 7 du contrat « Compte rendu de chantier ») : chaque action donne le
# lien ou la commande exacte, ce qu'il faut y faire et ce qui se passe ensuite.
function nodot(s) { s = trim(s); sub(/[.;:]+$/, "", s); return s }
function code(s) { return "```\n" s "\n```\n" }
function branch(i) { return "aic/" SC[i] "-" ID[i] }
function gest(g) { return (g == 1 ? "Premier" : (g == 2 ? "Deuxième" : (g == 3 ? "Troisième" : "Quatrième"))) " geste : " }
function agent_open(   j, r) {
  r = "tapez `" AGC[1] "` pour " AGL[1]
  for (j = 2; j <= NAG; j++) r = r (j == NAG ? ", ou " : ", ") "`" AGC[j] "` pour " AGL[j]
  return r
}
function agent_alt(   j, r) {
  r = ""
  for (j = 2; j <= NAG; j++) r = r "\nAvec " AGL[j] " : `AI_CONTEXT_DEV_UNATTENDED=1 " AGC[j] "`.\n"
  return r
}
BEGIN {
  FS = "\037"; split(labels, LAB, "|")
  NAG = split(agents, AA, "|")
  for (j = 1; j <= NAG; j++) { p = index(AA[j], "="); AGC[j] = substr(AA[j], 1, p - 1); AGL[j] = substr(AA[j], p + 1) }
  # Arguments des commandes à copier, protégés par le shell (`printf %q`, comme le dossier du dépôt) :
  # une racine documentaire avec espace reste un seul argument.
  repo = ENVIRON["AIC_REPORT_REPO"]; docsq = ENVIRON["AIC_REPORT_DOCSQ"]; baseq = ENVIRON["AIC_REPORT_BASEQ"]
  relq = ENVIRON["AIC_REPORT_RELQ"]
}
{
  n++; ID[n] = $1; NUM[n] = $2 + 0; TI[n] = $3; ST[n] = $4; OC[n] = $5; PR[n] = $6; RD[n] = $7
  RQ[n] = $8; HO[n] = $9; WT[n] = $10; DEP[n] = $11; FILE[n] = $12; SC[n] = $13; FE[n] = $14; IDX[$1] = n
}
END {
  for (i = 1; i <= n; i++) {
    if (ST[i] != "delivered" && ST[i] != "not-converged" && ST[i] != "blocked" && ST[i] != "not-started") {
      err(i, "chantier non terminé (état " ST[i] ")"); continue
    }
    parse(i)
    for (d = 1; d <= ND[i]; d++) for (k = 1; k <= 6; k++) if (trim(DV[i, d, k]) == "") err(i, "décision " d " : « " LAB[k] " » vide")
    if (ST[i] == "delivered") {
      if (!has(i, "Fait")) err(i, "section « ## Fait » absente")
      if (ND[i] > 0 && OC[i] != "decisions-to-validate") err(i, "décisions inscrites : issue decisions-to-validate attendue")
      if (ND[i] == 0 && OC[i] != "to-review") err(i, "aucune décision inscrite : issue to-review attendue")
    } else {
      if (!has(i, "Raison")) err(i, "section « ## Raison » absente")
      if (!has(i, "Conservé")) err(i, "section « ## Conservé » absente")
      if (!has(i, "Pour relancer")) err(i, "section « ## Pour relancer » absente")
    }
    if (ST[i] == "delivered" || ST[i] == "not-converged") {
      if (!has(i, "Vérifié")) err(i, "section « ## Vérifié » absente")
      if (!has(i, "Non vérifié")) err(i, "section « ## Non vérifié » absente")
    }
    if (RQ[i] != "" && !has(i, "Besoin")) err(i, "lot complémentaire : section « ## Besoin » absente")
  }
  if (E != "") { printf "%s", E; exit 4 }

  # Empilement réel hors depends_on (lots d'une même fiche, branche de départ prise sur un autre lot
  # livré) : couples « lot=lot de départ » mesurés par report_build sur les branches distantes,
  # ajoutés avant le calcul de l'ordre de fusion et des descendants.
  ns = split(stack, SK, ",")
  for (k = 1; k <= ns; k++) { p = index(SK[k], "="); a = substr(SK[k], 1, p - 1); c = substr(SK[k], p + 1); if ((a in IDX) && (c in IDX)) DEP[IDX[a]] = DEP[IDX[a]] (DEP[IDX[a]] == "" ? "" : ",") c }
  # Ordre de relecture : ordre des dépendances (empilement des branches), à égalité le numéro.
  placed = 0
  while (placed < n) {
    best = 0
    for (i = 1; i <= n; i++) {
      if (i in DONE) continue
      ok = 1; m = split(DEP[i], dd, ",")
      for (j = 1; j <= m; j++) if (dd[j] != "" && (dd[j] in IDX) && !(IDX[dd[j]] in DONE)) ok = 0
      if (ok && (best == 0 || NUM[i] < NUM[best])) best = i
    }
    if (best == 0) for (i = 1; i <= n; i++) if (!(i in DONE) && (best == 0 || NUM[i] < NUM[best])) best = i
    DONE[best] = 1; ORD[++placed] = best
  }
  # Lots qui reposent sur un lot : descendants par depends_on et par empilement, transitifs.
  for (i = 1; i <= n; i++) {
    todo = DEP[i]
    while (todo != "") {
      m = split(todo, qq, ","); todo = ""
      for (j = 1; j <= m; j++) if (qq[j] != "" && (qq[j] in IDX) && !((IDX[qq[j]], i) in ANC)) { ANC[IDX[qq[j]], i] = 1; todo = todo "," DEP[IDX[qq[j]]] }
    }
  }

  # Décomptes et numéros des décisions, avant les actions qui les citent.
  nlv = 0; ndv = 0; nnl = 0; nadd = 0; ndec = 0; dn = 0
  for (i = 1; i <= n; i++) { if (ST[i] == "delivered") { nlv++; if (ND[i] > 0) ndv++ } else nnl++; if (RQ[i] != "") nadd++; ndec += ND[i] }
  for (o = 1; o <= n; o++) { i = ORD[o]; for (d = 1; d <= ND[i]; d++) DN[i, d] = ++dn }
  # Numéro de l'étape de relecture, cité par les actions qui la précèdent.
  step = 0
  for (o = 1; o <= n; o++) { i = ORD[o]; if (ND[i] > 0) step++; if (ST[i] == "delivered" && has(i, "À vérifier avant fusion")) step++ }
  review_step = step + 1
  review_ref = (nlv > 0) ? "Relisez la nouvelle PR comme à l'action " review_step "." : "Relisez la nouvelle PR, approuvez-la, puis fusionnez-la dans `" base "`."
  tpr_txt = (tpr != "") ? tpr : "la PR de la branche `" tracking "` chez l'hébergeur (adresse non inscrite dans les fichiers de lot)"
  nact = 0; needterm = 0

  # Décisions à valider : accepter, ou refuser en trois gestes.
  for (o = 1; o <= n; o++) {
    i = ORD[o]; if (ND[i] == 0) continue
    dl = ""; for (d = 1; d <= ND[i]; d++) dl = dl (dl == "" ? "" : " ") DN[i, d]
    ACT[++nact] = (ND[i] == 1 ? "Valider la décision " dl " du " lot(i) ", prise sans vous" : "Valider les décisions " lots_list(dl) " du " lot(i) ", prises sans vous") (PR[i] != "" ? " — PR " PR[i] : " — lot non livré, sans PR")
    dep = ""; ndp = 0
    for (oo = 1; oo <= n; oo++) {
      j = ORD[oo]; if (!((i, j) in ANC)) continue
      dep = dep (dep == "" ? "" : " ") NUM[j]
      if (ST[j] == "delivered" || ST[j] == "not-converged") DP[++ndp] = j
    }
    b = (ND[i] == 1 ? "La décision est détaillée" : "Les décisions sont détaillées") " plus bas, section « Décisions prises sans vous »."
    m = split(dep, dd, " ")
    if (m == 1) b = b " Le lot " dep " repose dessus."
    else if (m > 1) b = b " Les lots " lots_list(dep) " reposent dessus."
    b = b "\n\n**Pour accepter** : rien à écrire ici." (ST[i] == "delivered" ? " Vous approuverez la PR du " lot(i) " en la relisant, à l'action " review_step "." : "") "\n"
    if (PR[i] == "") {
      # Lot non livré, sans PR : rien à commenter ni à pousser ; le refus se dit à la relance du lot.
      for (d = 1; d <= ND[i]; d++) {
        b = b "\n**Pour refuser la décision " DN[i, d] "** : ce lot n'a pas de PR, rien n'est publié. À sa relance (action « Débloquer » ou « Relancer » plus bas), écrivez à l'agent cette phrase à la place de la phrase de relance :\n\n"
        b = b code("Relance le lot " ID[i] " du chantier " bid ", en refusant la décision " DN[i, d] " : retiens l'option écartée (" nodot(lcfirst(DV[i, d, 4])) ") au lieu du choix retenu (" nodot(lcfirst(DV[i, d, 2])) ").")
      }
      BODY[nact] = b "\n**Ensuite** : si vous acceptez, rien ne change ; si vous refusez, l'agent rejoue le lot avec l'option écartée."
      needterm = 1; continue
    }
    for (d = 1; d <= ND[i]; d++) {
      b = b "\n**Pour refuser la décision " DN[i, d] "**, trois gestes, dans l'ordre.\n\n"
      b = b gest(1) "sur la PR " PR[i] ", postez ce commentaire, en remplaçant `<votre motif>` par votre raison :\n\n" code("Décision " DN[i, d] " refusée : <votre motif>")
      b = b "\n" gest(2) "ne fusionnez pas cette PR"
      if (ndp == 1) b = b ", ni la PR du " lot(DP[1]) " (" PR[DP[1]] "), qui en dépend"
      else if (ndp > 1) {
        pls = ""; for (k = 1; k <= ndp; k++) pls = pls (k == 1 ? "" : (k == ndp ? " et " : ", ")) "du " lot(DP[k]) " (" PR[DP[k]] ")"
        b = b ", ni les PR " pls ", qui en dépendent"
      }
      b = b ", avant la correction.\n\n"
      b = b gest(3) "dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : " agent_open() ". Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.\n\n"
      ph = "Sur la branche " branch(i) ", applique le refus de la décision " DN[i, d] " : remplace le choix retenu (" nodot(lcfirst(DV[i, d, 2])) ") par l'option écartée (" nodot(lcfirst(DV[i, d, 4])) "). Ce que demande le refus : " nodot(lcfirst(trim(DV[i, d, 5]))) ". Pousse la branche."
      if (ndp == 1) ph = ph " Reporte ensuite la correction sur la branche " branch(DP[1]) ", qui en dépend : fusionne-y " branch(i) " sans forcer, adapte-la si besoin et pousse-la."
      else if (ndp > 1) {
        bl = ""; for (k = 1; k <= ndp; k++) bl = bl (k == 1 ? "" : (k == ndp ? " puis " : ", ")) branch(DP[k])
        ph = ph " Reporte ensuite la correction sur les branches " bl ", qui en dépendent, dans cet ordre : fusionne " branch(i) " dans chacune sans forcer, adapte-les si besoin et pousse-les."
      }
      b = b code(ph)
    }
    b = b "\n**Ensuite** : si vous acceptez, passez à l'action suivante. Si vous refusez, l'agent pousse la correction et les PR concernées se mettent à jour d'elles-mêmes" (ST[i] == "delivered" ? " ; relisez-les à l'action " review_step "." : ".")
    BODY[nact] = b; needterm = 1
  }
  # Réserves à vérifier avant la fusion d'une PR.
  for (o = 1; o <= n; o++) {
    i = ORD[o]; if (ST[i] != "delivered" || !has(i, "À vérifier avant fusion")) continue
    ACT[++nact] = "Vérifier avant de fusionner la PR du " lot(i) " — PR " PR[i]
    BODY[nact] = "Ouvrez la PR " PR[i] " et vérifiez : " dot(lcfirst(S[i, "À vérifier avant fusion"])) "\n\n**Ensuite** : si tout tient, passez à l'action suivante. Sinon, ne fusionnez pas cette PR : écrivez-y en commentaire ce que vous avez constaté."
  }
  # Relecture et fusion des PR, dans l'ordre des dépendances.
  if (nlv > 0) {
    rl = ""; c = 0
    for (o = 1; o <= n; o++) { i = ORD[o]; if (ST[i] != "delivered") continue; c++; rl = rl (c == 1 ? "" : ", puis ") lot(i) " (" PR[i] ")" }
    ACT[++nact] = (nlv == 1) ? "Relire puis fusionner la PR du " rl : "Relire puis fusionner " nlv " PR, dans cet ordre : " rl
    b = ""
    for (o = 1; o <= n; o++) {
      i = ORD[o]; if (ST[i] != "delivered") continue
      anc = ""; for (oo = 1; oo <= n; oo++) { j = ORD[oo]; if (((j, i) in ANC) && ST[j] == "delivered") anc = anc (anc == "" ? "" : " ") NUM[j] }
      b = b "- **Lot " NUM[i] " — " TI[i] "** : "
      if (anc != "") {
        m = split(anc, dd, " ")
        b = b "seulement après la fusion " (m == 1 ? "du lot " anc ". Cette PR part de sa branche et montre aussi son code" : "des lots " lots_list(anc) ". Cette PR part de leurs branches et montre aussi leur code") " tant qu'il n'est pas fusionné ; après cette fusion, elle se met à jour d'elle-même, sans geste de votre part. Ouvrez "
      } else b = b "ouvrez "
      b = b PR[i] ", relisez les fichiers modifiés, approuvez la PR, puis fusionnez-la dans `" base "` avec le bouton de fusion de l'hébergeur, en mode « merge », qui garde les commits (ni « squash » ni « rebase » : les PR qui partent de cette branche ne se mettraient plus à jour d'elles-mêmes).\n"
    }
    BODY[nact] = b "\n**Ensuite** : le code de ces lots est dans `" base "`. Aucun agent ne fusionne à votre place."
  }
  # Ce que l'opérateur fait après une fusion, dont une migration écrite et non exécutée.
  for (o = 1; o <= n; o++) {
    i = ORD[o]; if (ST[i] != "delivered" || !has(i, "Après la fusion")) continue
    ACT[++nact] = "Après la fusion de la PR du " lot(i) " — PR " PR[i]
    BODY[nact] = "Faites-le seulement une fois la PR du " lot(i) " fusionnée : " dot(lcfirst(S[i, "Après la fusion"])) "\n\n**Ensuite** : passez à l'action suivante."
  }
  # Lots non livrés : reprise du lot non abouti, relance du lot bloqué ou non parti.
  for (o = 1; o <= n; o++) {
    i = ORD[o]; if (ST[i] == "delivered") continue
    needterm = 1
    if (ST[i] == "not-converged") {
      ACT[++nact] = "Reprendre le " lot(i) ", resté non abouti — PR en brouillon " PR[i]
      b = "Raison : " dot(lcfirst(S[i, "Raison"])) "\n\n"
      b = b gest(1) "dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent : " agent_open() ". Puis écrivez-lui :\n\n"
      b = b code("Sur la branche " branch(i) ", reprends le lot " ID[i] ", resté non abouti : " nodot(lcfirst(S[i, "Pour relancer"])) ". Pousse la branche.")
      b = b "\n" gest(2) "relisez la PR " PR[i] ". Si elle vous convient, sortez-la du brouillon, approuvez-la, puis fusionnez-la dans `" base "`. Sinon, fermez-la : le lot est abandonné.\n"
      b = b "\n" gest(3) "si vous gardez la PR, écrivez à la même session, pour que les lots qui en dépendent puissent repartir :\n\n"
      b = b code("Sur la branche de suivi " tracking ", inscris le lot " ID[i] " comme livré : j'en garde la PR. Suis la procédure .ai/workflows/dev-chantier.md, section « Relance demandée par l'opérateur ».")
      BODY[nact] = b "\n**Ensuite** : le lot compte comme livré ; un lot qui en dépend se relance alors par son action, plus bas."
      continue
    }
    wait = ""; m = split(DEP[i], dd, ",")
    for (k = 1; k <= m; k++) if (dd[k] != "" && (dd[k] in IDX) && ST[IDX[dd[k]]] != "delivered") wait = wait (wait == "" ? "" : " ") NUM[IDX[dd[k]]]
    if (ST[i] == "blocked") ACT[++nact] = "Débloquer le " lot(i) " : " nodot(lcfirst(S[i, "Raison"]))
    else ACT[++nact] = "Relancer le " lot(i) ", qui n'a pas démarré : " nodot(lcfirst(S[i, "Raison"]))
    b = ""; g = 0
    if (wait != "") { m = split(wait, ww, " "); b = "Faites-le seulement quand " (m == 1 ? "le lot " wait " est livré" : "les lots " lots_list(wait) " sont livrés") ", par les actions ci-dessus.\n\n" }
    if (has(i, "Fiche à compléter")) {
      fp = docs "/features/" FE[i] ".md"; fsc = FE[i]; sub(/\/.*/, "", fsc)
      b = b gest(++g) "complétez la fiche `" fp "` sur la branche `" base "` : " dot(lcfirst(S[i, "Fiche à compléter"])) " Dans le terminal ouvert à la racine du dépôt :\n\n"
      b = b code("git switch " baseq "\ngit fetch origin\ngit merge --ff-only origin/" baseq) "\nOuvrez le fichier avec l'éditeur de votre choix et ajoutez le texte à la fin de la section nommée, en nouveau paragraphe ; un texte cité entre guillemets « » se recopie sans les guillemets. Puis :\n\n"
      b = b code("git add " docsq "/features/" FE[i] ".md\ngit commit -m \"docs(" fsc "): compléter la fiche " FE[i] " pour le lot " ID[i] "\"\ngit push origin " baseq)
      b = b "\nSi `" base "` refuse un envoi direct, envoyez ce commit sur une branche à part, puis ouvrez chez l'hébergeur une PR de cette branche vers `" base "`, titrée comme le commit, et fusionnez-la avant le geste suivant :\n\n" code("git push origin HEAD:docs/fiche-" ID[i])
      b = b "\nRemettez ensuite votre `" base "` locale au niveau du dépôt : `git fetch origin` puis `git reset --keep origin/" base "`.\n\n"
    } else if (ST[i] == "blocked") b = b gest(++g) "levez la cause du blocage. Le fichier de lot indique : " dot(lcfirst(S[i, "Pour relancer"])) "\n\n"
    b = b gest(++g) "dans le terminal ouvert à la racine du dépôt" (HO[i] != "" ? ", de préférence sur le poste " HO[i] ", où le travail du lot est conservé" : "") ", ouvrez une session d'agent avec l'option du chantier autonome allumée. Lancez-la bien à la racine du dépôt, pas dans le dossier de travail du lot : l'agent retrouve seul le travail conservé, grâce au fichier de lot. La commande `hostname` affiche le nom du poste sur lequel vous êtes.\n\n"
    b = b code("AI_CONTEXT_DEV_UNATTENDED=1 " AGC[1]) agent_alt() "\n"
    b = b gest(++g) "écrivez-lui :\n\n" code("Relance le lot " ID[i] " du chantier " bid ".")
    b = b "\n**Ensuite** : l'agent " (HO[i] != "" ? "reprend le travail conservé sur le poste " HO[i] " (depuis un autre poste, il repart de zéro), " : "démarre le lot, ")
    BODY[nact] = b "ouvre sa PR s'il aboutit, puis met à jour ce compte rendu et la PR de suivi ; s'il n'aboutit pas, le compte rendu mis à jour en donne la raison et la suite. Vous n'avez rien à surveiller pendant ce temps : relisez la PR de suivi quand l'agent vous dit avoir fini. " review_ref
  }
  if (has_update != 1) {
    ACT[++nact] = "Mettre à jour la PR de suivi — " (tpr != "" ? "PR " tpr : "branche " tracking)
    b = "Le projet ne déclare pas de commande qui le fasse (clé `delivery.pr_update_cmd` de sa configuration). Dans le terminal ouvert à la racine du dépôt :\n\n"
    b = b code("git fetch origin\ngit worktree add --detach ../suivi-" bid " origin/" tracking "\nAI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev report " relq " --pr-body\ngit worktree remove ../suivi-" bid)
    BODY[nact] = b "\nCopiez tout ce qu'affiche la troisième commande dans la description de " tpr_txt ", enregistrez, puis sortez-la du brouillon avec le bouton de l'hébergeur prévu pour cela. La dernière commande retire la copie temporaire de la branche de suivi.\n\n**Ensuite** : la PR de suivi annonce les actions de ce compte rendu."
    needterm = 1
  }
  ACT[++nact] = "Fusionner la PR de suivi, en dernier — " (tpr != "" ? "PR " tpr : "branche " tracking)
  BODY[nact] = "Faites-le quand chaque PR de lot est fusionnée ou fermée, et que chaque lot non livré est relancé ou abandonné. Abandonner un lot, c'est fermer sa PR s'il en a une ; sinon, il n'y a rien à faire. Ouvrez " tpr_txt " : elle ne contient que le dossier `" rel "`, jamais de code. Approuvez-la, puis fusionnez-la dans `" base "`.\n\n**Ensuite** : l'historique du chantier entre dans `" base "`, et le chantier est clos."

  # Compte rendu.
  r = "# Chantier « " slug " » — terminé le " when "\n\n"
  r = r "**PR de suivi** : " tpr_txt ". Elle se fusionne en dernier (action " nact ").\n\n"
  c = ""
  if (nlv - ndv > 0) c = c (c == "" ? "" : " · ") pl(nlv - ndv, "livré, à relire", "livrés, à relire")
  if (ndv > 0) c = c (c == "" ? "" : " · ") pl(ndv, "livré avec des décisions à valider", "livrés avec des décisions à valider")
  if (nnl > 0) c = c (c == "" ? "" : " · ") pl(nnl, "non livré, à reprendre", "non livrés, à reprendre")
  r = r pl(n, "lot prévu", "lots prévus") " : " c
  if (nadd > 0) r = r " (dont " pl(nadd, "lot ajouté", "lots ajoutés") " en cours de chantier)"
  r = r ".\n\nCe compte rendu est assemblé à partir des fichiers de lot du dossier `" rel "`, sur la branche de suivi `" tracking "`. Le détail de chaque lot, dont ses rondes de correction, est dans son fichier. Les mots propres au chantier sont expliqués à la fin, section « Mots utilisés ».\n\n"
  r = r "## Ce que vous avez à faire, dans cet ordre\n"
  if (needterm) r = r "\nLes commandes se tapent dans un terminal ouvert à la racine du dépôt. Sur le poste " host ", c'est ce dossier :\n\n" code("cd " repo) "\nSur un autre poste, ouvrez le terminal à la racine de votre propre copie du dépôt.\n"
  for (s = 1; s <= nact; s++) r = r "\n### " s ". " ACT[s] "\n\n" BODY[s] "\n"
  if (ndec > 0) {
    r = r "\n## Décisions prises sans vous\n"
    for (o = 1; o <= n; o++) {
      i = ORD[o]
      for (d = 1; d <= ND[i]; d++) {
        r = r "\n### Décision " DN[i, d] " — " lot(i) "\n\n"
        for (k = 1; k <= 6; k++) r = r "- " LAB[k] " : " trim(DV[i, d, k]) "\n"
      }
    }
  }
  r = r "\n## Lot par lot\n"
  for (o = 1; o <= n; o++) {
    i = ORD[o]
    r = r "\n### Lot " NUM[i] " — " TI[i] " — " state_label(i) (ST[i] == "delivered" ? " — PR " PR[i] : "") "\n\n"
    if (RQ[i] != "") r = r "- Ajouté en cours de chantier : demandé par le " ((RQ[i] in IDX) ? lot(IDX[RQ[i]]) : "lot " RQ[i]) ", pour ce besoin : " dot(lcfirst(S[i, "Besoin"])) "\n"
    if (has(i, "Fait")) r = r "- Ce qui est fait : " dot(lcfirst(S[i, "Fait"])) "\n"
    r = r "- Vérifié : " (has(i, "Vérifié") ? dot(lcfirst(S[i, "Vérifié"])) : "rien, le lot n'est pas livré.") "\n"
    r = r "- Non vérifié : " (has(i, "Non vérifié") ? dot(lcfirst(S[i, "Non vérifié"])) : "tout le lot, qui n'est pas livré.") "\n"
    if (ND[i] > 0) {
      dl = ""; for (d = 1; d <= ND[i]; d++) dl = dl (dl == "" ? "" : " ") DN[i, d]
      r = r "- Décisions à valider : " (ND[i] == 1 ? "décision " dl : "décisions " lots_list(dl)) ".\n"
    }
    if (RD[i] + 0 > 0) r = r "- Rondes de correction : " RD[i] ".\n"
    if (has(i, "Signalements")) r = r "- Besoin signalé hors du lot, non traité : " dot(lcfirst(S[i, "Signalements"])) "\n"
    if (ST[i] == "not-converged") r = r "- PR en brouillon, marquée « non abouti » : " PR[i] "\n"
    if (ST[i] != "delivered") {
      r = r "- La raison : " dot(lcfirst(S[i, "Raison"])) "\n"
      r = r "- Ce qui est conservé : " dot(lcfirst(S[i, "Conservé"]))
      if (HO[i] != "") r = r " Code sur le poste " HO[i] ", dossier de travail " WT[i] "."
      r = r "\n- Pour relancer : " dot(lcfirst(S[i, "Pour relancer"])) "\n"
    }
    r = r "- Fichier de lot : `" ID[i] ".md`.\n"
  }
  # Mots propres au chantier, expliqués en mots courants (contrat de restitution).
  r = r "\n## Mots utilisés\n\n"
  r = r "- **Chantier** : l'ensemble des lots tirés d'une même fiche, développés à la suite par des agents, sans validation humaine entre eux.\n"
  r = r "- **Lot** : une part du chantier, développée sur sa propre branche et livrée par sa propre PR.\n"
  r = r "- **PR** (demande de fusion) : la proposition de fusionner une branche dans `" base "`, que vous relisez, approuvez puis fusionnez chez l'hébergeur du dépôt.\n"
  r = r "- **Fiche** : le document qui décrit la fonctionnalité attendue, sous `" docs "/features/` ; les agents ne font que ce qu'elle prévoit.\n"
  r = r "- **Branche de suivi**, **PR de suivi** : la branche `" tracking "` ne contient que les fichiers de lot et ce compte rendu, jamais de code ; sa PR se fusionne en dernier pour garder l'historique du chantier.\n"
  r = r "- **Fichier de lot** : le fichier du dossier `" rel "` qui garde l'état d'un lot, ce qui a été fait et pourquoi.\n"
  r = r "- **Décision prise sans vous** : un choix que l'agent a fait seul pendant le chantier, que vous acceptez ou refusez.\n"
  r = r "- **Revue**, **ronde de correction** : une revue est la relecture du code par un agent relecteur, la première porte le numéro 0 ; une ronde est une correction suivie d'une nouvelle revue.\n"
  r = r "- **Non abouti** : un lot dont les défauts relevés ne baissaient plus ; sa PR reste en brouillon.\n"
  r = r "- **Session d'agent** : un agent de développement ouvert dans le terminal, à qui l'on écrit en français. Pour l'ouvrir, " agent_open() ".\n"
  r = r "- **Option du chantier autonome** : `AI_CONTEXT_DEV_UNATTENDED=1`, écrit devant la commande qui ouvre la session ; elle laisse l'agent travailler sans vous demander d'accord.\n"
  r = r "- **Poste**, **dossier de travail** : l'ordinateur et le dossier où un lot a été développé.\n"
  printf "%s", r > out_report
  for (s = 1; s <= nact; s++) print ACT[s] > out_actions
  for (o = 1; o <= n; o++) {
    i = ORD[o]
    if (ST[i] == "delivered") print "- Lot " NUM[i] " — " TI[i] " (" tolower(substr(state_label(i), 1, 1)) substr(state_label(i), 2) ") : " PR[i] > out_prs
    else if (ST[i] == "not-converged") print "- Lot " NUM[i] " — " TI[i] " (non livré, PR en brouillon « non abouti ») : " PR[i] > out_prs
  }
}
AWK_EOF

# report_build <dossier> <sortie> — assemble le compte rendu dans <sortie>/report.md, les actions
# dans <sortie>/actions et les adresses des PR dans <sortie>/prs, puis la description de la PR de
# suivi dans <sortie>/pr-body.md (au plus REPORT_PR_BODY_MAX octets). Rend 4 et affiche les motifs
# si le dossier ou un fichier de lot ne convient pas ; rien n'est écrit hors de <sortie>.
REPORT_ID="" REPORT_REL=""
report_build() {
  local dir="$1" out="$2" first f id sep=$'\037' when has_update=0 slug x title outcome pr rounds
  local tpr="" t top host agents=""
  local -a fields=()
  [[ -d "$dir" ]] || { printf -- '- dossier du chantier introuvable : %s\n' "$dir"; return 4; }
  dir="$(cd "$dir" && pwd)"
  REPORT_ID="$(basename "$dir")"
  [[ "$REPORT_ID" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9]+(-[a-z0-9]+)*$ ]] \
    || { printf -- '- %s : pas un dossier de chantier (<AAAA-MM-JJ>-<nom-court>)\n' "$dir"; return 4; }
  slug="${REPORT_ID:11}"
  REPORT_REL="$AI_CONTEXT_DOCS_ROOT/batches/$REPORT_ID"
  first="$(batch_lots "$dir" | sed -n 1p)"
  [[ -n "$first" ]] || { printf -- '- %s : aucun fichier de lot\n' "$dir"; return 4; }
  batch_load "$first" || return 4
  : > "$out/meta"
  while IFS="$sep" read -r -a fields; do
    id="${fields[0]}"; [[ -n "$id" ]] || continue
    f="$dir/$id.md"
    [[ "$id" == "$slug-"[0-9][0-9] ]] || { printf -- '- %s : lot d%sun autre chantier (nom court attendu : %s)\n' "$id" "'" "$slug"; return 4; }
    title="$(feature_frontmatter_scalar "$f" title)"; outcome="$(feature_frontmatter_scalar "$f" outcome 2>/dev/null)"
    pr="$(feature_frontmatter_scalar "$f" pr 2>/dev/null)"; rounds="$(feature_frontmatter_scalar "$f" rounds)"
    # Adresse de la PR de suivi : inscrite par `dev plan` dans chaque fichier de lot ; la première lue.
    t="$(feature_frontmatter_scalar "$f" tracking_pr 2>/dev/null)"; [[ -n "$tpr" ]] || tpr="$t"
    printf '%s\n' "$id$sep${fields[1]}$sep$title$sep${fields[4]}$sep$outcome$sep$pr$sep$rounds$sep${fields[5]:-}$sep${fields[6]:-}$sep${fields[7]:-}$sep${fields[8]:-}$sep$f$sep${fields[2]}$sep${fields[3]}" >> "$out/meta"
  done < <(printf '%s' "$BATCH_TSV")
  # Date de fin : dernier commit qui touche un fichier de lot (stable d'un appel à l'autre) ;
  # hors de git, l'heure courante.
  when="$(git -C "$dir" log -1 --date=format:'%d/%m/%Y à %H h %M' --format=%cd -- . ':(exclude)report.md' 2>/dev/null || true)"
  [[ -n "$when" ]] || when="$(date '+%d/%m/%Y à %H h %M')"
  [[ -n "$(project_config_scalar delivery pr_update_cmd "" "$repo_root")" ]] && has_update=1
  # Gestes de l'opérateur : dossier principal du dépôt (premier de `git worktree list`, jamais la copie de
  # la branche de suivi, où `git switch <intégration>` échouerait) et poste où le compte rendu est
  # assemblé ; agents installés (compétence aic-dev de Claude Code ou de Codex), sinon les deux cités.
  top="$(git -C "$dir" worktree list --porcelain 2>/dev/null | sed -n '1s/^worktree //p')" || top=""
  [[ -n "$top" ]] || top="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" || top=""
  [[ -n "$top" ]] || top="$dir"
  host="$(hostname 2>/dev/null || uname -n)"
  [[ -f "$top/.claude/skills/aic-dev/SKILL.md" ]] && agents="claude=Claude Code"
  [[ -f "$top/.agents/skills/aic-dev/SKILL.md" ]] && agents="${agents:+$agents|}codex=Codex"
  [[ -n "$agents" ]] || agents="claude=Claude Code|codex=Codex"
  : > "$out/actions"; : > "$out/prs"
  # Empilement réel : un lot d'une même fiche dont la branche distante contient celle d'un autre lot en
  # dépend, même sans depends_on (sa branche de départ était ce lot, `dev base`). Sans branche distante,
  # seul depends_on compte.
  # Coût : la branche distante de chaque lot est vérifiée une seule fois (périmètre et fiche lus sur
  # la ligne du lot, champs 13 et 14), puis l'ascendance n'est mesurée qu'entre deux lots dont les
  # deux branches existent. Un chantier sans branche empilée ne lance donc qu'un `git` par lot, au
  # lieu de quatre processus par couple de lots d'une même fiche.
  local stack="" a sa fa ra i j
  local -a st_id=() st_feat=() st_ref=()
  while IFS="$sep" read -r a _ _ _ _ _ _ _ _ _ _ _ sa fa; do
    ra="refs/remotes/origin/aic/$sa-$a"
    git -C "$dir" rev-parse -q --verify "$ra^{commit}" >/dev/null 2>&1 || continue
    st_id+=("$a"); st_feat+=("$fa"); st_ref+=("$ra")
  done < "$out/meta"
  for ((i = 0; i < ${#st_id[@]}; i++)); do
    for ((j = 0; j < ${#st_id[@]}; j++)); do
      [[ "${st_id[i]}" != "${st_id[j]}" && "${st_feat[i]}" == "${st_feat[j]}" ]] || continue
      # Ascendance stricte : deux branches au même commit ne s'empilent pas l'une sur l'autre.
      git -C "$dir" merge-base --is-ancestor "${st_ref[j]}" "${st_ref[i]}" 2>/dev/null && ! git -C "$dir" merge-base --is-ancestor "${st_ref[i]}" "${st_ref[j]}" 2>/dev/null \
        && stack="${stack:+$stack,}${st_id[i]}=${st_id[j]}"
    done
  done
  AIC_REPORT_REPO="$(printf '%q' "$top")" AIC_REPORT_DOCSQ="$(printf '%q' "$AI_CONTEXT_DOCS_ROOT")" \
  AIC_REPORT_BASEQ="$(printf '%q' "${BATCH_BASE#origin/}")" AIC_REPORT_RELQ="$(printf '%q' "../suivi-$REPORT_ID/$REPORT_REL")" awk -v labels="$REPORT_LABELS" -v out_report="$out/report.md" -v out_actions="$out/actions" -v out_prs="$out/prs" \
    -v q="'" -v slug="$slug" -v rel="$REPORT_REL" -v tracking="aic/batch-$REPORT_ID" -v when="$when" -v has_update="$has_update" \
    -v tpr="$tpr" -v base="${BATCH_BASE#origin/}" -v host="$host" -v docs="$AI_CONTEXT_DOCS_ROOT" -v agents="$agents" \
    -v bid="$REPORT_ID" -v stack="$stack" "$AWK_REPORT" "$out/meta" || return 4
  report_pr_body "$out" > "$out/pr-body.md"
  x="$(wc -c < "$out/pr-body.md" | tr -d '[:space:]')"
  [[ "$x" -le "$REPORT_PR_BODY_MAX" ]] || { printf -- '- description de la PR de suivi trop longue (%s octets)\n' "$x"; return 4; }
  return 0
}

# report_pr_body <sortie> — description de la PR de suivi : « ce que vous avez à faire » et les
# adresses des PR de code, sous REPORT_PR_BODY_MAX octets (la limite d'Azure DevOps, 4 000
# caractères, la plus courte des hébergeurs connus ; un caractère compte au moins un octet). Au-delà,
# les adresses puis les dernières actions sont remplacées par un renvoi vers le compte rendu, sans
# jamais couper une ligne.
report_pr_body() {
  local out="$1" head acts="" prs note line n=0 total kept=0 more
  head="Compte rendu complet : fichier \`$REPORT_REL/report.md\` de cette branche. Il détaille chaque décision et chaque lot, et donne pour chaque action le geste exact : lien, commande ou phrase à copier."
  total="$(grep -c . "$out/actions" || true)"
  while IFS= read -r line; do n=$((n + 1)); acts="$acts$n. $line"$'\n'; done < "$out/actions"
  prs="$(cat "$out/prs")"
  [[ -n "$prs" ]] && prs=$'\n**Adresses des PR de code**\n\n'"$prs"$'\n'
  compose() { printf '%s\n\n**Ce que vous avez à faire, dans cet ordre**\n\n%s%s' "$head" "$1" "$2"; }
  # Taille mesurée sur la sortie exacte (wc -c : octets, quelle que soit la locale).
  fits() { [[ "$(compose "$1" "$2" | wc -c | tr -d '[:space:]')" -le "$REPORT_PR_BODY_MAX" ]]; }
  if fits "$acts" "$prs"; then compose "$acts" "$prs"; return 0; fi
  prs=$'\nAdresses des PR de code : voir le compte rendu, section « Lot par lot ».\n'
  if fits "$acts" "$prs"; then compose "$acts" "$prs"; return 0; fi
  acts=""; n=0
  while IFS= read -r line; do
    n=$((n + 1)); more=$((total - n))
    note="… et $more autre(s) action(s), dans le compte rendu."
    fits "$acts$n. $line"$'\n'"$note"$'\n' "$prs" || break
    acts="$acts$n. $line"$'\n'; kept=$n
  done < "$out/actions"
  if [[ "$kept" -eq 0 ]]; then note="Les actions sont trop longues pour cette description : lire le compte rendu."
  else note="… et $((total - kept)) autre(s) action(s), dans le compte rendu."; fi
  compose "$acts$note"$'\n' "$prs"
}

cmd_report() {
  local dir="" body=0 arg out rc=0
  for arg in "$@"; do
    case "$arg" in
      --pr-body) body=1 ;;
      -*) die_usage "report : option inconnue « $arg »" ;;
      *) [[ -z "$dir" ]] || die_usage "report attend un seul dossier de chantier"; dir="$arg" ;;
    esac
  done
  [[ -n "$dir" ]] || die_usage "report attend un dossier de chantier"
  lot6_common report || return 3
  out="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-report.XXXXXX")" || { echo "REPORT: REFUS — dossier temporaire impossible à créer"; return 4; }
  CLEAN_WORK="$out"
  report_build "$dir" "$out" > "$out/refus" || rc=$?
  if [[ "$rc" -ne 0 ]]; then cat "$out/refus"; echo "REPORT: REFUS — compte rendu impossible à assembler ; rien n'est écrit"; return 4; fi
  if [[ "$body" -eq 1 ]]; then cat "$out/pr-body.md"; else cat "$out/report.md"; fi
  return 0
}

cmd_finish() {
  [[ $# -eq 1 ]] || die_usage "finish attend un dossier de chantier"
  local dir="$1" out rc=0 top tracking rel pr_cmd pr_rc=0 pr_state remote local_ref unpushed scope_msg
  local mode_path blob committed=0 wt=""
  lot6_common finish || return 3
  out="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-report.XXXXXX")" || { echo "FINISH: REFUS — dossier temporaire impossible à créer ; rien n'est écrit"; return 4; }
  CLEAN_WORK="$out"
  report_build "$dir" "$out" > "$out/refus" || rc=$?
  if [[ "$rc" -ne 0 ]]; then cat "$out/refus"; echo "FINISH: REFUS — compte rendu impossible à assembler ; rien n'est écrit"; return 4; fi
  # Chemin physique : git rend la racine sans lien symbolique (/private/var sous macOS).
  dir="$(cd "$dir" && pwd -P)"; tracking="aic/batch-$REPORT_ID"
  # Le compte rendu décrit l'état poussé : la copie de travail du coordinateur est sur la branche de
  # suivi, propre, sans commit non poussé, et ses fichiers de lot sont ceux de la branche distante.
  top="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" || { echo "FINISH: REFUS — $dir n'est pas dans un dépôt git ; rien n'est écrit"; return 4; }
  rel="${dir#"$top"/}"
  [[ "$rel" == "$REPORT_REL" ]] || { echo "FINISH: REFUS — dossier attendu à $REPORT_REL dans sa copie de travail (trouvé : $rel) ; rien n'est écrit"; return 4; }
  [[ "$(git -C "$top" symbolic-ref -q --short HEAD 2>/dev/null)" == "$tracking" ]] \
    || { echo "FINISH: REFUS — la copie de travail $top n'est pas sur la branche de suivi $tracking ; rien n'est écrit"; return 4; }
  [[ -z "$(git -C "$top" status --porcelain --untracked-files=all 2>/dev/null)" ]] \
    || { echo "FINISH: REFUS — la copie de travail de la branche de suivi a des changements non commités ; rien n'est écrit"; return 4; }
  local_ref="$(git -C "$top" rev-parse --verify -q "refs/remotes/origin/$tracking^{commit}")" \
    || { echo "FINISH: REFUS — branche de suivi origin/$tracking inconnue (git fetch ?) ; rien n'est écrit"; return 4; }
  unpushed="$(git -C "$top" rev-list "refs/remotes/origin/$tracking..HEAD" 2>/dev/null)" \
    || { echo "FINISH: REFUS — contrôle impossible : git rev-list en échec sur les commits non poussés ; rien n'est écrit"; return 4; }
  [[ -z "$unpushed" ]] \
    || { echo "FINISH: REFUS — commit non poussé $(printf '%s' "$unpushed" | sed -n 1p | cut -c1-12) sur la branche de suivi : seul l'état poussé est publié, pousser ou retirer ce commit d'abord ; rien n'est écrit ni poussé"; return 4; }
  git -C "$top" diff --quiet "refs/remotes/origin/$tracking" HEAD -- "$rel" ":(exclude)$rel/report.md" \
    || { echo "FINISH: REFUS — fichiers de lot différents de la branche poussée origin/$tracking : pousser l'état du chantier d'abord ; rien n'est écrit"; return 4; }
  # Tête distante lue sur le serveur : elle doit être celle que le compte rendu décrit.
  remote="$(git -C "$top" ls-remote origin "refs/heads/$tracking" 2>/dev/null | awk 'NR == 1 { print $1 }')"
  [[ -n "$remote" ]] || { echo "FINISH: REFUS — tête distante de $tracking illisible (git ls-remote) ; rien n'est écrit"; return 4; }
  [[ "$remote" == "$local_ref" ]] \
    || { echo "FINISH: REFUS — la branche de suivi distante a avancé depuis le dernier fetch : récupérer son état (git fetch), puis relancer ; rien n'est écrit"; return 4; }

  # Contenu de la PR de suivi : depuis sa branche d'intégration, la branche distante ne touche que le
  # dossier du chantier. La référence de comparaison vient de coverage.md, un fichier du dossier : elle
  # doit être une branche d'intégration distante (jamais une branche du chantier), égale à celle que
  # la planification a écrite (premier commit qui ajoute coverage.md). Chaque commande git est
  # contrôlée ; l'appartenance au dossier est un préfixe exact ; renommages non détectés (le chemin
  # d'origine compte). Ce contrôle porte sur ce que la PR contient déjà ; ce que finish envoie, lui,
  # ne peut être que le compte rendu (commit construit ci-dessous).
  finish_scope() {
    local files f plan_commit plan_base
    [[ "$BATCH_BASE" == origin/* && "$BATCH_BASE" != origin/aic/* ]] \
      || { printf 'branche d%sintégration %s refusée comme référence (origin/<branche> hors aic/ attendu)' "'" "$BATCH_BASE"; return 1; }
    plan_commit="$(git -C "$top" log --format=%H --diff-filter=A "$remote" -- "$rel/coverage.md" 2>/dev/null)" \
      || { printf 'contrôle du périmètre impossible : git log en échec sur %s/coverage.md' "$rel"; return 1; }
    plan_commit="$(printf '%s\n' "$plan_commit" | sed '/^$/d' | tail -1)"
    [[ -n "$plan_commit" ]] || { printf 'contrôle du périmètre impossible : aucun commit de planification pour %s/coverage.md' "$rel"; return 1; }
    plan_base="$(git -C "$top" show "$plan_commit:$rel/coverage.md" 2>/dev/null | sed -n 's/^Base : `\([^`]*\)`.*/\1/p' | sed -n 1p)"
    [[ "$plan_base" == "$BATCH_BASE" ]] \
      || { printf 'ligne « Base » de coverage.md modifiée depuis la planification (%s, écrite : %s)' "$BATCH_BASE" "${plan_base:-illisible}"; return 1; }
    git -C "$top" rev-parse --verify -q "$BATCH_BASE^{commit}" >/dev/null || { printf 'branche d%sintégration %s inconnue (git fetch ?)' "'" "$BATCH_BASE"; return 1; }
    files="$(git -C "$top" diff --no-renames --name-only "$BATCH_BASE...$remote" 2>/dev/null)" \
      || { printf 'contrôle du périmètre impossible : git diff en échec entre %s et la branche de suivi (aucun ancêtre commun ?)' "$BATCH_BASE"; return 1; }
    while IFS= read -r f; do
      [[ -z "$f" || "$f" == "$rel/"* ]] && continue
      printf 'branche de suivi qui touche %s, hors du dossier %s' "$f" "$rel"; return 1
    done <<< "$files"
    return 0
  }
  scope_msg="$(finish_scope)" || { echo "FINISH: REFUS — $scope_msg ; rien n'est écrit ni poussé"; return 4; }
  # Un report.md existant doit être un fichier ordinaire (ni lien symbolique, ni sous-module).
  mode_path="$(git -C "$top" ls-tree "$remote" -- "$rel/report.md" 2>/dev/null)" \
    || { echo "FINISH: REFUS — contrôle impossible : git ls-tree en échec sur $rel/report.md ; rien n'est écrit"; return 4; }
  [[ -z "$mode_path" || "$mode_path" == "100644 blob "* ]] \
    || { echo "FINISH: REFUS — $rel/report.md de la branche de suivi n'est pas un fichier ordinaire (mode ${mode_path%% *}) ; rien n'est écrit ni poussé"; return 4; }

  blocked_finish() {
    # Blocage : rien n'est nettoyé ; dossier temporaire, dossier de travail et commit préparé restent.
    local kept="$out" wt_head
    CLEAN_WORK="" CLEAN_WT=""
    if [[ -n "${wt:-}" && -d "${wt:-}" ]]; then
      wt_head="$(git -C "$wt" rev-parse -q --verify HEAD 2>/dev/null || true)"
      kept="$out, dont le dossier de travail $wt (HEAD ${wt_head:-illisible})"
    fi
    printf "\nBlocage : %s.\nÉtat laissé : %s.\nConservés pour la reprise : %s. Relancer « aic.sh dev finish » une fois la cause levée.\nRien n'est fusionné ; aucune suppression n'est faite.\n" "$1" "$2" "$kept"
    exit 5
  }
  # Commit construit par finish lui-même, jamais un historique local : dossier de travail temporaire
  # détaché sur la tête distante de la branche de suivi, où seul report.md est écrit puis commité par
  # un vrai commit (hooks pre-commit et commit-msg compris). Contrôlé (parent = tête distante, seul
  # report.md change), puis poussé sans forcer. La copie de travail du coordinateur n'est jamais écrite.
  blob="$(git -C "$top" hash-object -- "$out/report.md" 2>/dev/null)" || blocked_finish "git hash-object en échec sur le compte rendu" "rien d'écrit sur la branche de suivi"
  if [[ "$mode_path" != "100644 blob $blob"* ]]; then
    local comp="" part head_parent changed hooks_dir
    local -a parts=()
    # Chaque dossier du chemin est un vrai dossier dans l'arbre distant : l'écriture ne suit aucun lien.
    # Découpage sur « / » seulement : un nom avec espace ou caractère générique reste entier.
    IFS=/ read -r -a parts <<< "$rel"
    for part in "${parts[@]}"; do
      comp="${comp:+$comp/}$part"
      [[ "$(git -C "$top" ls-tree "$remote" -- "$comp" 2>/dev/null | cut -d' ' -f1)" == "040000" ]] \
        || { echo "FINISH: REFUS — $comp n'est pas un dossier ordinaire sur la branche de suivi ; rien n'est écrit ni poussé"; return 4; }
    done
    # Hooks : ceux qui sont actifs dans la copie de travail du coordinateur, par un chemin absolu ;
    # un core.hooksPath relatif (dossier local, éventuellement ignoré) serait sinon cherché dans le
    # dossier temporaire, où il n'existe pas, et le contrôle disparaîtrait.
    hooks_dir="$(cd "$top" && git rev-parse --git-path hooks 2>/dev/null)" \
      || { echo "FINISH: REFUS — dossier des hooks illisible (git rev-parse --git-path hooks) ; rien n'est écrit ni poussé"; return 4; }
    [[ "$hooks_dir" == /* ]] || hooks_dir="$top/$hooks_dir"
    wt="$out/wt"
    # Toute commande git du dossier temporaire passe par gwt : le dossier des hooks du coordinateur
    # vaut pour chacune (commit, contrôles, push), aucune ne peut le perdre.
    gwt() { git -C "$wt" -c core.hooksPath="$hooks_dir" "$@"; }
    CLEAN_WT="$wt"
    git -C "$top" -c core.hooksPath="$hooks_dir" worktree add --quiet --detach "$wt" "$remote" >/dev/null 2>"$out/wt.err" \
      || blocked_finish "dossier de travail temporaire impossible à créer ($(tail -1 "$out/wt.err"))" "rien d'écrit sur la branche de suivi"
    [[ ! -L "$wt/$rel/report.md" ]] && { [[ ! -e "$wt/$rel/report.md" ]] || [[ -f "$wt/$rel/report.md" ]]; } \
      || blocked_finish "$rel/report.md n'est pas un fichier ordinaire dans le dossier temporaire" "rien d'écrit sur la branche de suivi"
    cp "$out/report.md" "$wt/$rel/report.md" || blocked_finish "écriture du compte rendu en échec" "rien d'écrit sur la branche de suivi"
    gwt add -- "$rel/report.md" >/dev/null 2>&1 || blocked_finish "git add du compte rendu en échec" "rien d'écrit sur la branche de suivi"
    gwt commit -q -m "docs(batch): compte rendu du chantier $REPORT_ID" >/dev/null 2>"$out/commit.err" \
      || blocked_finish "commit du compte rendu refusé ($(tail -1 "$out/commit.err"))" "rien d'envoyé ; branche de suivi distante inchangée"
    head_parent="$(gwt rev-parse -q --verify "HEAD^" 2>/dev/null)"
    changed="$(gwt diff-tree --no-renames --no-commit-id --name-only -r "$remote" HEAD 2>/dev/null)" \
      || blocked_finish "contrôle du commit impossible (git diff-tree en échec)" "rien d'envoyé"
    [[ "$head_parent" == "$remote" && "$changed" == "$rel/report.md" ]] \
      || blocked_finish "le commit construit ne part pas de la tête distante ou touche autre chose que $rel/report.md" "rien d'envoyé"
    gwt push -q origin "HEAD:refs/heads/$tracking" >/dev/null 2>"$out/push.err" \
      || blocked_finish "push de $tracking refusé ($(tail -1 "$out/push.err"))" "compte rendu non envoyé ; branche de suivi distante inchangée"
    committed=1
  fi

  pr_cmd="$(project_config_scalar delivery pr_update_cmd "" "$repo_root")"
  if [[ -z "$pr_cmd" ]]; then
    pr_state="not-updated"
  else
    (cd "$top" && AIC_PR_READY=1 AIC_PR_BRANCH="$tracking" AIC_PR_BASE="${BATCH_BASE#origin/}" AIC_PR_TITLE="Chantier $REPORT_ID — suivi" \
      AIC_PR_BODY_FILE="$out/pr-body.md" bash -c "$pr_cmd") >"$out/pr.out" 2>"$out/pr.err" || pr_rc=$?
    [[ "$pr_rc" -eq 0 ]] || blocked_finish "mise à jour de la PR de suivi en échec (code $pr_rc : $(tail -1 "$out/pr.err"))" \
      "compte rendu poussé sur $tracking, PR de suivi toujours en brouillon ; description prête dans $out/pr-body.md"
    pr_state="ready"
  fi
  cat <<EOF

Chantier terminé : $REPORT_ID
- compte rendu : $rel/report.md ($([[ "$committed" -eq 1 ]] && echo "commit construit sur la tête distante et poussé ; la branche locale se met à jour par git fetch origin puis git merge --ff-only origin/$tracking" || echo "inchangé, déjà sur la branche poussée"))
- PR de suivi : $([[ "$pr_state" == ready ]] && echo "description mise à jour, sortie du brouillon" || echo "inchangée, delivery.pr_update_cmd absente : l'action est inscrite dans le compte rendu")
FINISH: done id=$REPORT_ID report=$rel/report.md pr=$pr_state
EOF
  return 0
}

sub="${1:-}"
[[ $# -gt 0 ]] && shift
case "$sub" in
  scopes)     cmd_scopes "$@" ;;
  elements)   cmd_elements "$@" ;;
  check-lot)  cmd_check_lot "$@" ;;
  check-plan) cmd_check_plan "$@" ;;
  plan)       cmd_plan "$@" ;;
  round)      cmd_round "$@" ;;
  base)       cmd_base "$@" ;;
  complement) cmd_complement "$@" ;;
  relaunch)   cmd_relaunch "$@" ;;
  report)     cmd_report "$@" ;;
  finish)     cmd_finish "$@" ;;
  -h|--help|help) usage ;;
  *) die_usage "sous-commande « $sub » inconnue" ;;
esac
