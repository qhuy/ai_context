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
  check-lot <fichier-de-lot>...
  check-plan <nom-court> <plan.md> [--base=<branche>]
  plan <nom-court> <plan.md> [--base=<branche>]
  round <fichier-de-lot> --verdict=<go|go avec réserves|blocked> --open=<n>
  round <fichier-de-lot> --blocked=<raison>
  base <fichier-de-lot>
  complement <fichier-de-lot> --scope=<périmètre>
  relaunch <fichier-de-lot> [--host=<poste>]

Plan (Markdown, deux tableaux) :
  ## Lots
  | Lot | Périmètre | Fiche | Dépend de | Titre |
  | 01  | core      | core/demo | —     | Socle |
  ## Couverture
  | Élément | Lots |
  | core/demo#attendu-1 | 01 |

Codes : 0 succès ; 2 usage invalide ; 3 option éteinte ; 4 refus, rien de créé ;
5 blocage pendant la création. `round` rend 0 avec sa décision sur la ligne ROUND:
deliver, continue, blocked ou not-converged ; 5 si une écriture puis sa restauration
échouent (sauvegarde conservée et nommée). `base`, `complement` et `relaunch` n'écrivent
rien : décision sur la ligne BASE:, COMPLEMENT: ou RELAUNCH: (code 0).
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
    if command -v yq >/dev/null 2>&1 && yq --version 2>&1 | grep -Eq '(^| )v?4\.'; then YQ_V4=1; fi
  fi
  [[ "$YQ_V4" == 1 ]]
}
LOT_SCALAR_KEYS=" id scope title status feature outcome pr rounds requested_by host worktree "
LOT_LIST_KEYS=" depends_on touches "
LOT_BLOCK_KEYS=" progress "
# YQ_CTX : texte vide qui dépend du nœud courant. yq produit un texte littéral même quand le filtre
# précédent n'a rien gardé (`select(false) | "N"` affiche N) : chaque ligne émise lui ajoute ce
# terme, pour n'être produite que si le nœud existe.
YQ_CTX='(tag | sub(".*"; ""))'
# Types YAML acceptés pour une valeur scalaire, un élément de liste et une sous-clé de progress.
YQ_SCALAR_TAG='(tag == "!!str" or tag == "!!int" or tag == "!!float" or tag == "!!bool")'
check_lot_file() {
  local file="$1" name hdr st err k t line kind v sub key q out sep=$'\037' bad=0 records="" refused_keys=" "
  local empty=" " elem_bad=" " seen=" " dupes=" " types=$'\n'
  local -a keys=() subs=() envs=()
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
  if ! printf '%s\n' "$hdr" | grep -Eqv '^[[:space:]]*(#.*)?$'; then lot_refuse "frontmatter vide"; return 1; fi
  # 2. Syntaxe : yq est le seul juge.
  if ! err="$(printf '%s\n' "$hdr" | yq -e -o=json '.' 2>&1 >/dev/null)"; then
    err="$(printf '%s\n' "$err" | grep -v '^[[:space:]]*$' | head -1)"
    err="${err#Error: }"; err="${err#bad file ?-?: }"
    lot_refuse "frontmatter YAML invalide (refusé par yq : ${err:-en-tête vide})"
    return 1
  fi
  # 3. Un seul document ; caractères refusés par badchar, commentaires compris.
  while IFS= read -r line; do
    [[ -n "$line" ]] && lot_refuse "$line"
  done < <(printf '%s\n' "$hdr" | LC_ALL=C awk "$AWK_BADCHAR"'
    /^(---|\.\.\.)([ \t]|$)/ { print "marque de document YAML (« --- » ou « ... ») dans l\047en-tête, ligne " NR + 1; doc = 1 }
    (m = badchar($0)) != "" { print m " (ligne " NR + 1 ", commentaires compris)" }
    END { exit doc }')
  [[ "$bad" -eq 0 ]] || return 1
  # 4. Structure lue par yq. Lignes : N (en-tête qui n'est pas une table), Q (clé non textuelle),
  # K clé, T clé type, E clé (élément ou sous-clé invalide), Z clé (vide), P sous-clé de progress.
  q="(select(tag != \"!!map\") | \"N\" + $YQ_CTX), (select(tag == \"!!map\") | keys | .[] | select(tag != \"!!str\" or (test(\"^[a-z_]+\$\") | not)) | \"Q\" + $YQ_CTX), (select(tag == \"!!map\") | keys | .[] | select(tag == \"!!str\" and test(\"^[a-z_]+\$\")) | \"K\" + strenv(AIC_SEP) + .)"
  for k in $LOT_SCALAR_KEYS $LOT_LIST_KEYS $LOT_BLOCK_KEYS; do
    q="$q, (select(tag == \"!!map\" and has(\"$k\")) | \"T\" + strenv(AIC_SEP) + \"$k\" + strenv(AIC_SEP) + (.$k | tag))"
    q="$q, (select(tag == \"!!map\") | .$k | select((tag == \"!!str\" and . == \"\") or ((tag == \"!!seq\" or tag == \"!!map\") and length == 0)) | \"Z\" + strenv(AIC_SEP) + \"$k\" + $YQ_CTX)"
  done
  for k in $LOT_LIST_KEYS $LOT_BLOCK_KEYS; do
    q="$q, (select(tag == \"!!map\") | .$k | select(tag == \"!!seq\" or tag == \"!!map\") | .[] | select(($YQ_SCALAR_TAG | not) or (tag == \"!!str\" and . == \"\")) | \"E\" + strenv(AIC_SEP) + \"$k\" + $YQ_CTX)"
  done
  q="$q, (select(tag == \"!!map\") | .progress | select(tag == \"!!map\") | keys | .[] | select(tag == \"!!str\" and test(\"^[a-z_][a-z0-9_]*\$\")) | \"P\" + strenv(AIC_SEP) + .)"
  q="$q, (select(tag == \"!!map\") | .progress | select(tag == \"!!map\") | keys | .[] | select(tag != \"!!str\" or (test(\"^[a-z_][a-z0-9_]*\$\") | not)) | \"E\" + strenv(AIC_SEP) + \"progress\" + $YQ_CTX)"
  if ! out="$(printf '%s\n' "$hdr" | AIC_SEP="$sep" yq "$q" 2>&1)"; then
    lot_refuse "structure de l'en-tête illisible par yq ($(printf '%s\n' "$out" | head -1))"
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
        AIC_V_*) k="${key#AIC_V_}"; q="$q${q:+, }(select((.$k == strenv($key)) | not) | \"X\" + strenv(AIC_SEP) + \"$k\" + $YQ_CTX)" ;;
        AIC_P_*) k="progress.${key#AIC_P_}"; q="$q${q:+, }(select((.$k == strenv($key)) | not) | \"X\" + strenv(AIC_SEP) + \"$k\" + $YQ_CTX)" ;;
      esac
    done
    while IFS="$sep" read -r kind k; do
      [[ "$kind" == X ]] || continue
      if [[ "$k" == progress.* ]]; then lot_key_refuse progress ": sous-clé « ${k#progress.} » : valeur lue différemment par yq et par le lecteur commun (échappement, ancre, étiquette ou bloc YAML : écrire une valeur simple)"
      else lot_key_refuse "$k" ": valeur lue différemment par yq et par le lecteur commun (échappement, ancre, étiquette ou bloc YAML : écrire une valeur simple)"; fi
    done < <(printf '%s\n' "$hdr" | env AIC_SEP="$sep" "${envs[@]}" yq "$q" 2>/dev/null)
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

cmd_check_lot() {
  [[ $# -gt 0 ]] || die_usage "check-lot attend au moins un fichier"
  local f rc=0
  for f in "$@"; do
    if [[ ! -f "$f" ]]; then printf 'LOT: REFUS %s — fichier introuvable\n' "$f"; rc=4; continue; fi
    if check_lot_file "$f"; then printf 'LOT: ok %s\n' "$f"; else rc=4; fi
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
        printf "%s\t%s\t%s\t%s\t%s\n", num, trim(c[2]), trim(c[3]), nums(c[4]), (n >= 5 ? trim(c[5]) : "") > (dir "/lots.tsv")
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
    { n++; num[n] = $1; scope[n] = $2; feat[n] = $3; deps[n] = $4; title[n] = $5; idx[$1] = n }
    END {
      if (n > 99) print "plan de " n " lots : au plus 99 (numéro de lot sur deux chiffres)"
      for (i = 1; i <= n; i++) {
        want = sprintf("%02d", i)
        if (num[i] != want) print "lot « " num[i] " » en ligne " i " : numéro attendu " want " (rang de création)"
        if (scope[i] !~ scopere) print "lot " num[i] " : périmètre « " scope[i] " » mal formé"
        if (feat[i] !~ featre) print "lot " num[i] " : fiche « " feat[i] " » hors de la forme <scope>/<id>"
        if (title[i] == "" || title[i] ~ /["\\]/) print "lot " num[i] " : titre vide, ou contenant un guillemet double ou un antislash"
        if ((m = badchar(title[i])) != "") print "lot " num[i] " : titre refusé (" m ")"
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
  local target="$1" work="$2" id="$3" slug="$4" base_ref="$5" num scope feature deps title d
  mkdir -p "$target" || return 1
  # Séparateur non blanc : avec une tabulation, read fusionnerait un champ vide (aucune dépendance).
  while IFS=$'\037' read -r num scope feature deps title; do
    {
      printf -- '---\nid: %s-%s\nscope: %s\ntitle: "%s"\nstatus: planned\n' "$slug" "$num" "$scope" "$title"
      if [[ -n "$deps" ]]; then
        printf 'depends_on:\n'
        for d in ${deps//,/ }; do printf '  - %s-%s\n' "$slug" "$d"; done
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
  id="$(printf '%s\n' "$launch_out" | sed -n 's/^- chantier : //p' | head -1)"
  tracking="$(printf '%s\n' "$launch_out" | sed -n 's/^- branche de suivi : //p' | head -1)"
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
  git -C "$repo_root" worktree add --quiet --no-track -b "$tracking" "$wt" "$base_ref" >/dev/null 2>&1 \
    || blocked "branche de suivi $tracking impossible à créer depuis $base_ref" "rien de créé"
  write_batch "$wt/$rel_dir" "$work" "$id" "$slug" "$base_ref" \
    || blocked "écriture du dossier $rel_dir en échec" "branche locale $tracking sans commit"
  # Tous les fichiers écrits sauf le tableau de couverture, quel que soit leur nom : aucun
  # fichier généré n'échappe au contrôle.
  lot_files=()
  for f in "$wt/$rel_dir"/*.md; do [[ "$f" == */coverage.md ]] || lot_files+=("$f"); done
  if ! cmd_check_lot "${lot_files[@]}" > "$work/check-lot.out"; then
    blocked "fichiers de lot non conformes ($(grep 'REFUS' "$work/check-lot.out" | head -1))" "branche locale $tracking sans commit"
  fi
  git -C "$wt" add -- "$rel_dir" >/dev/null 2>&1 || blocked "git add en échec" "branche locale $tracking sans commit"
  git -C "$wt" commit -q -m "docs(batch): planifier le chantier $id" >/dev/null 2>"$work/commit.err" \
    || blocked "commit refusé ($(tail -1 "$work/commit.err"))" "branche locale $tracking sans commit"
  diff_out="$(git -C "$wt" diff --name-only "$base_ref" HEAD 2>/dev/null)"
  if printf '%s\n' "$diff_out" | grep -v "^$rel_dir/" | grep -q .; then
    blocked "la branche de suivi contient autre chose que $rel_dir ($(printf '%s\n' "$diff_out" | grep -v "^$rel_dir/" | head -3 | tr '\n' ' '))" \
      "branche locale $tracking commitée, non poussée"
  fi
  git -C "$wt" push -q origin "refs/heads/$tracking:refs/heads/$tracking" >/dev/null 2>"$work/push.err" \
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

  cat <<EOF

Chantier planifié : $id
- branche de suivi : $tracking (poussée, sans suivi de $base_name)
- PR de suivi en brouillon : ${pr_url:-adresse non rendue par la commande}
- fichiers : $rel_dir/ ($lots_count lot(s) à l'état planned, coverage.md)
BATCH: planned id=$id branch=$tracking lots=$lots_count pr=${pr_url:-inconnue}
EOF
  return 0
}

# ── boucle de correction (lot 5 ; décisions 22, 25, 26 et 27 du cadrage) ─────────────
# Option allumée seulement, la boucle remplace « une revue, au plus une ronde de correction »
# (application-review.md) et la ronde unique de dev-annexe.md. Une ronde = correction, suite
# complète rejouée, nouvelle revue ; aucun plafond. Après chaque revue (la revue initiale porte
# le numéro 0), le coordinateur appelle `round` : la commande inscrit la revue dans la section
# « ## Rondes » du fichier de lot, met `rounds` au numéro de la revue, et rend la sortie :
#   deliver        revue favorable (go, go avec réserves) : livraison ordinaire, PR ordinaire ;
#   continue       revue bloquante avec progrès : ronde suivante ;
#   not-converged  le nombre de défauts ouverts ne baisse pas ROUND_STALL rondes de suite :
#                  lot non abouti, preuve « non abouti », PR en brouillon marquée « non abouti » ;
#   blocked        situation de blocage (--blocked) : ni commit, ni push, ni PR.
# La commande n'écrit que le fichier de lot ; elle ne commite, ne pousse et n'ouvre rien.
ROUND_STALL=2
ROUND_RE='^- revue [0-9]+ : [0-9]+ défaut[(]s[)] ouvert[(]s[)], verdict '
cmd_round() {
  local file="" open="" verdict="" blocked="" arg st rounds rounds_new counts k i stall decision rec backup newf set_verdict=0 win
  local -a c=()
  for arg in "$@"; do
    case "$arg" in
      --open=*) open="${arg#--open=}" ;;
      --verdict=*) verdict="${arg#--verdict=}"; set_verdict=1 ;;
      --blocked=*) blocked="${arg#--blocked=}" ;;
      -*) die_usage "option « $arg » inconnue pour round" ;;
      *) [[ -z "$file" ]] || die_usage "round attend un seul fichier de lot"; file="$arg" ;;
    esac
  done
  [[ -n "$file" ]] || die_usage "round attend un fichier de lot"
  if [[ -n "$blocked" ]]; then
    [[ "$set_verdict" -eq 0 && -z "$open" ]] || die_usage "--blocked exclut --verdict et --open"
    [[ "$blocked" != *$'\n'* ]] || die_usage "--blocked : raison sur une seule ligne"
  else
    case "$verdict" in go|"go avec réserves"|blocked) ;; *) die_usage "--verdict=go, « go avec réserves » ou blocked attendu (ou --blocked=<raison>)" ;; esac
    # Décimal canonique : bash lirait `010` en base huit dans les comparaisons.
    [[ "$open" =~ ^(0|[1-9][0-9]*)$ ]] || die_usage "--open=<nombre de défauts ouverts> attendu, en décimal sans zéro en tête"
    [[ "$verdict" != blocked || "$open" -gt 0 ]] || die_usage "--verdict=blocked avec --open=0 : une revue bloquante a au moins un défaut ouvert"
  fi
  if ! dev_unattended_on; then
    printf "aic.sh dev round : option de chantier autonome %s ; la règle ordinaire s'applique (une revue, au plus une ronde de correction).\n" "$(_dev_unattended_label)" >&2
    return 3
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
  # Historique : une ligne par revue dans « ## Rondes », numérotées 0, 1, 2… sans trou.
  counts="$(awk -v re="$ROUND_RE" '
    /^## Rondes[ \t]*$/ { s = 1; next }
    /^## / { s = 0 }
    s && /^- blocage / { print "B B"; next }
    s && $0 ~ re { n = $0; sub(/^- revue /, "", n); num = n; sub(/ .*/, "", num); sub(/^[0-9]+ : /, "", n); sub(/ .*/, "", n); print num " " n }' "$file")"
  k=0 win=0
  while read -r i st; do
    [[ -n "$i" ]] || continue
    # Un blocage interrompt la boucle : après une relance, la stagnation ne compte que les revues
    # qui le suivent (lot 6).
    if [[ "$i" == B ]]; then win="$k"; continue; fi
    [[ "$i" == "$k" ]] || { printf 'ROUND: REFUS — %s : historique des rondes incohérent (revue %s attendue, %s lue)\n' "$file" "$k" "$i"; return 4; }
    [[ "$st" =~ ^(0|[1-9][0-9]*)$ ]] || { printf 'ROUND: REFUS — %s : revue %s, nombre de défauts « %s » hors du décimal canonique\n' "$file" "$i" "$st"; return 4; }
    c+=("$st"); k=$((k + 1))
  done <<< "$counts"
  if [[ "$k" -eq 0 && "$rounds" != 0 ]] || [[ "$k" -gt 0 && "$rounds" != "$((k - 1))" ]]; then
    printf 'ROUND: REFUS — %s : rounds vaut %s, incohérent avec les %s revue(s) inscrite(s)\n' "$file" "$rounds" "$k"; return 4
  fi
  if [[ -n "$blocked" ]]; then
    decision=blocked; rec="- blocage après la revue $((k - 1)) : $blocked"; [[ "$k" -gt 0 ]] || rec="- blocage avant la revue initiale : $blocked"
    rounds_new=""
  else
    c+=("$open"); rec="- revue $k : $open défaut(s) ouvert(s), verdict $verdict"; rounds_new="$k"
    if [[ "$verdict" != blocked ]]; then decision=deliver
    else
      # Non abouti : pas de baisse sur chacune des ROUND_STALL dernières rondes.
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
    deliver) printf 'ROUND: deliver rounds=%s\nRevue favorable : livraison ordinaire du lot (preuve go, PR ordinaire).\n' "$rounds_new" ;;
    continue) printf 'ROUND: continue rounds=%s next=%s\nRonde %s : corriger, rejouer la suite complète, nouvelle revue, puis aic.sh dev round.\n' "$rounds_new" "$((k + 1))" "$((k + 1))" ;;
    not-converged) printf 'ROUND: not-converged rounds=%s\nAucune baisse des défauts ouverts %s rondes de suite : lot non abouti. Déposer une preuve au verdict « non abouti », puis ouvrir seulement une PR en brouillon marquée « non abouti » (AIC_PR_DRAFT=1) ; aucune PR ordinaire.\n' "$rounds_new" "$ROUND_STALL" ;;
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
  [[ -f "$file" ]] || { printf '%s : fichier introuvable\n' "$file"; return 4; }
  dir="$(cd "$(dirname "$file")" && pwd)"
  BATCH_TSV=""
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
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
  done < <(batch_lots "$dir")
  id="$(basename "$file" .md)"
  [[ "$BATCH_TSV" == "$id$sep"* || "$BATCH_TSV" == *$'\n'"$id$sep"* ]] || { printf '%s : pas un fichier de lot du dossier (<nom-court>-NN.md)\n' "$file"; return 4; }
  cov="$dir/coverage.md"
  BATCH_BASE="$(sed -n 's/^Base : `\([^`]*\)`.*/\1/p' "$cov" 2>/dev/null | head -1)"
  [[ "$BATCH_BASE" =~ ^[A-Za-z0-9._/-]+$ ]] || { printf '%s : ligne « Base : `<branche>` » absente ou illisible ; branche d%sintégration inconnue\n' "$cov" "'"; return 4; }
  return 0
}

# batch_field <id> <n°> — champ n° (1 id … 9 dépendances) du lot <id> dans BATCH_TSV.
batch_field() { printf '%s' "$BATCH_TSV" | awk -F$'\037' -v id="$1" -v n="$2" '$1 == id { print $n; exit }'; }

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
  if ! printf '%s\n' "$scopes" | grep -qxF -- "$scope"; then
    printf 'COMPLEMENT: blocked reason=périmètre-non-annoncé scope=%s\nBesoin indispensable dans le périmètre « %s », que la fiche %s n%sannonce pas : blocage, lot arrêté, rien n%sest poussé.\n' "$scope" "$scope" "$feat" "'" "'"
    return 0
  fi
  # Un seul lot complémentaire par besoin, une seule relance du lot qui l'a demandé.
  x="$(printf '%s' "$BATCH_TSV" | awk -F$'\037' -v me="$me" '$6 == me { print $1 " " $5 }')"
  if [[ -n "$x" ]]; then
    if printf '%s\n' "$x" | grep -Eq ' (planned|running|waiting)$'; then
      printf 'COMPLEMENT: REFUS — %s : lot complémentaire déjà en cours (%s) ; le lot devrait être waiting\n' "$me" "$(printf '%s\n' "$x" | grep -E ' (planned|running|waiting)$' | head -1)"; return 4
    fi
    printf 'COMPLEMENT: blocked reason=second-besoin complement=%s\nLe lot a déjà eu son lot complémentaire et sa relance : un second besoin est un blocage, lot arrêté, rien n%sest poussé.\n' "$(printf '%s\n' "$x" | head -1 | cut -d' ' -f1)" "'"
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
  -h|--help|help) usage ;;
  *) die_usage "sous-commande « $sub » inconnue" ;;
esac
