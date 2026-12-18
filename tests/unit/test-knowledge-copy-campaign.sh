#!/bin/bash
# test-knowledge-copy-campaign.sh — workflow/knowledge-rule-copy-campaign, lot 2.
#
# Couvre, sur le corpus figé de tests/fixtures/knowledge-copies-corpus.sh :
# - le contrôle mécanique de fidélité `knowledge copies <référence> --check
#   <fiche>:<début>-<fin>` (codes 0 fidèle, 2 divergente, 3 référence non
#   vérifiée contre le code, 1 erreur) et l'état de vérification de la
#   référence pour ses trois types : locale, dépôt voisin, hub (une règle
#   héritée du hub est toujours refusée, code 3) ;
# - l'essai complet d'une campagne : l'agent (simulé ici) remplace une copie
#   fidèle par le renvoi fixe et le lien knowledge_applies ; une copie que le
#   code contredit n'est remplacée qu'après trois barrières : référence
#   vérifiée contre le code (rapport scellé, sans problème à check-links
#   --reviews), ligne de code citée qui porte la valeur de la référence, texte
#   avant consigné ; sur une référence non vérifiée, la fiche reste intacte.
#   Les faux positifs restent intacts, le dépôt voisin n'est jamais écrit,
#   l'inventaire suivant rend les fiches reprises exclues `linked` ;
# - le gabarit de pilotage de reprise (colonnes de la trace avant/après) et
#   son miroir.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-campaign.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"
unset AI_CONTEXT_NEIGHBOR_REPOS AI_CONTEXT_KNOWLEDGE_HUB

fail() {
  echo "✗ $*" >&2
  exit 1
}

# shellcheck source=../fixtures/business-knowledge-corpus.sh
. "$repo_root/tests/fixtures/business-knowledge-corpus.sh"
# shellcheck source=../fixtures/knowledge-copies-corpus.sh
. "$repo_root/tests/fixtures/knowledge-copies-corpus.sh"

mkdir -p "$tmp/a/.ai/scripts" "$tmp/a/.ai/schema" "$tmp/voisin/.ai"
for script in _lib.sh _vcs.sh _knowledge.sh _knowledge-review.sh check-knowledge.sh build-knowledge-index.sh knowledge.sh build-feature-index.sh; do
  cp "$repo_root/.ai/scripts/$script" "$tmp/a/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$repo_root/.ai/schema/knowledge.schema.json" "$tmp/a/.ai/schema/"
printf 'docs_root: ".docs"\nproject_id: "copies-test"\n' > "$tmp/a/.ai/config.yml"
printf 'docs_root: ".docs"\nproject_id: "voisin"\n' > "$tmp/voisin/.ai/config.yml"
build_copies_corpus "$tmp/a" "$tmp/voisin"
printf 'voisin=../voisin\n' > "$tmp/a/.ai/neighbors.local"
(cd "$tmp/a" && git init -q)

cd "$tmp/a"
k() { bash .ai/scripts/knowledge.sh "$@"; }
snapshot() { find "$1" -path "$1/.git" -prune -o -type f -print0 | LC_ALL=C sort -z | xargs -0 shasum | shasum; }
REF=feature://crm/conditions-beneficiaire
VREF=feature://voisin/crm/regle-voisine
HREF=knowledge://crm/relance-eligibilite
F=.docs/features

# Plages des passages, lues dans l'inventaire (jamais des numéros écrits en dur).
inv="$(k copies "$REF" --json)"
vinv="$(k copies "$VREF" --json)"
hinv="$(k copies --hub hub "$HREF" --json)"
span() {
  # span <inventaire> <id> [rang du premier passage] [rang du dernier passage]
  jq -r --arg id "$2" --argjson a "${3:-0}" --argjson b "${4:-${3:-0}}" \
    '.candidates[] | select(.id == $id) | .passages | "\(.[$a].line)-\(.[$b].end_line)"' <<<"$1"
}

# --- Contrôle de fidélité : codes et verdicts -------------------------------
# Les références locales et voisines ne sont pas encore vérifiées contre le
# code : le verdict est rendu, mais le code vaut 3 (aucune reprise) ; une règle
# héritée du hub, même publiée et vérifiée, rend aussi 3 : jamais une référence
# de campagne, sa migration sans procédure arrête tout (décision du 2026-12-01).
check_case() {
  # check_case <code attendu> <verdict attendu> <valeurs manquantes (JSON)> <arguments de copies...>
  local want="$1" verdict="$2" missing="$3" out rc=0
  shift 3
  out="$(k copies "$@" --json)" || rc=$?
  [[ "$rc" -eq "$want" ]] || fail "copies $* : code $rc au lieu de $want ($out)"
  jq -e --arg v "$verdict" --argjson m "$missing" '.verdict == $v and .values_missing == $m' <<<"$out" >/dev/null \
    || fail "copies $* : verdict ou valeurs manquantes inattendus : $(jq -c '{verdict, values_missing}' <<<"$out")"
}
check_case 3 fidèle '[]' "$REF" --check "$F/crm/vente-guichet.md:$(span "$inv" vente-guichet)"
check_case 3 fidèle '[]' "$REF" --check "$F/front/espace-client.md:$(span "$inv" espace-client)"
check_case 3 fidèle '[]' "$REF" --check "$F/crm/terme-coupe.md:$(span "$inv" terme-coupe 0 1)"
check_case 3 divergente '["2 changements"]' "$REF" --check "$F/crm/terme-coupe.md:$(span "$inv" terme-coupe 0)"
check_case 3 divergente '["48 h"]' "$REF" --check "$F/billetterie/revente.md:$(span "$inv" revente)"
check_case 3 divergente '["48 h","2 changements"]' "$REF" --check "$F/crm/export-entrepot.md:$(span "$inv" export-entrepot)"
# Valeurs délimitées : « 148 h » et « 12 changements » ne valent pas « 48 h » et
# « 2 changements » (constat bloquant du passage 1 de relecture du lot 2).
check_case 3 divergente '["48 h","2 changements"]' "$REF" --check "$F/crm/seuils-proches.md:$(span "$inv" seuils-proches)"
check_case 3 fidèle '[]' "$VREF" --check "$F/crm/remboursement-guichet.md:$(span "$vinv" remboursement-guichet)"
check_case 3 fidèle '[]' --hub hub "$HREF" --check "$F/crm/relance-panier.md:$(span "$hinv" relance-panier)"
check_case 3 divergente '["billets nominatifs sont exclus"]' --hub hub "$HREF" \
  --check "$F/billetterie/relance-billets.md:$(span "$hinv" relance-billets)"
# Règle du hub : jamais une référence de campagne, et ses défauts (fraîcheur,
# statut, preuve) restent signalés à côté de hub_rule_to_migrate.
hfile=hub/knowledge/crm/relance-eligibilite.md
cp "$hfile" "$tmp/tmp/hub-ref.md"
hub_case() {
  # hub_case <problème attendu> : la règle du hub modifiée rend le code 3.
  local rc=0 out
  out="$(k copies --hub hub "$HREF" --check "$F/crm/relance-panier.md:$(span "$hinv" relance-panier)" --json)" || rc=$?
  [[ "$rc" -eq 3 ]] && jq -e --arg p "$1" '.next == "s'"'"'arrêter et demander" and (.reference_verification | .type == "hub" and .verified == false and ([.problems[].problem] | index($p) != null))' <<<"$out" >/dev/null \
    || fail "règle du hub sans preuve ($1) : code $rc : $(jq -c '{next, reference_verification}' <<<"$out" 2>/dev/null || printf '%s' "$out")"
}
sed 's/^  status: verified$/  status: stale/' "$tmp/tmp/hub-ref.md" > "$hfile"
hub_case freshness_unverified
# Règle du hub en brouillon, fraîcheur vérifiée : non applicable (revue
# 2026-11-30-reserves-aide).
sed 's/^status: published$/status: draft/' "$tmp/tmp/hub-ref.md" > "$hfile"
cmp -s "$hfile" "$tmp/tmp/hub-ref.md" && fail "règle du hub : passage en brouillon non appliqué"
hub_case reference_not_applicable
grep -v '^  evidence: ' "$tmp/tmp/hub-ref.md" > "$hfile"
hub_case evidence_missing
cp "$tmp/tmp/hub-ref.md" "$hfile"
hub_case hub_rule_to_migrate
out="$(k copies --hub hub "$HREF" --check "$F/crm/relance-panier.md:$(span "$hinv" relance-panier)" --json)" || true
jq -e '.reference_verification.problems | map(.problem) == ["hub_rule_to_migrate"]' <<<"$out" >/dev/null \
  || fail "règle du hub publiée et vérifiée : seul hub_rule_to_migrate attendu : $(jq -c '.reference_verification' <<<"$out")"
# Sortie texte : arrêt et question à l'utilisateur (migration sans procédure),
# jamais une nouvelle vérification.
txt="$(k copies --hub hub "$HREF" --check "$F/crm/relance-panier.md:$(span "$hinv" relance-panier)")" && fail "règle du hub : code 0 en sortie texte"
[[ "$txt" == *"sa migration en fiche reference n'a pas de procédure : s'arrêter et demander à l'utilisateur"* && "$txt" != *"vérifier d'abord la référence"* && "$txt" != *"freshness.status verified avec"* ]] \
  || fail "règle du hub : la suite en texte ne demande pas la migration : $txt"

# Bornes des valeurs (constat bloquant du passage 2 de relecture du lot 2) :
# borne droite toujours contrôlée, nombre prolongé par « . » ou « , » suivi
# d'un chiffre, ponctuation non ASCII comme borne, lettre accentuée comme lettre.
PREF=feature://crm/protocole-echange
pinv="$(k copies "$PREF" --json)"
check_case 3 fidèle '[]' "$PREF" --check "$F/crm/echange-fidele.md:$(span "$pinv" echange-fidele)"
check_case 3 divergente '["version 2.","48 h"]' "$PREF" --check "$F/crm/echange-divergent.md:$(span "$pinv" echange-divergent)"
check_case 3 divergente '["version 2.","48 h"]' "$PREF" --check "$F/crm/echange-accent.md:$(span "$pinv" echange-accent)"
# Bornes inversées (constat bloquant du passage 3) : une lettre sur trois ou
# quatre octets n'est pas une borne ; les bornes non ASCII forment une liste fermée.
check_case 3 divergente '["version 2.","48 h"]' "$PREF" --check "$F/crm/echange-large.md:$(span "$pinv" echange-large)"
check_case 3 fidèle '[]' "$PREF" --check "$F/crm/echange-bornes.md:$(span "$pinv" echange-bornes)"

# Référence publiée non relue par le métier, avec une relecture croisée valide
# (décision utilisateur du 2026-11-30) : elle vaut vérification, codes 0 et 2.
# Relecture croisée bloquée, ou bandeau absent : code 3.
pfile="$F/crm/protocole-echange.md"
cp "$pfile" "$tmp/tmp/protocole.md"
croiser() {
  # croiser <verdict> [sans-bandeau] : bandeau, incohérences, relecture croisée scellée.
  cp "$tmp/tmp/protocole.md" "$pfile"
  if [[ "${2:-}" != sans-bandeau ]]; then
    awk '{ print } /^---$/ && ++n == 2 { print ""; print "> Règle décrite d'"'"'après le code, non relue par le métier." }' "$tmp/tmp/protocole.md" > "$pfile"
  fi
  printf '\nRévision du code lue : r1\n\n## Incohérences ouvertes\n\n| ID | Nature | Fiche | Constat | Question |\n|---|---|---|---|---|\n' >> "$pfile"
  local fp
  fp="$(k fingerprint "$pfile" | sed -n 's/^reference_sha256: //p')"
  mkdir -p "$F/crm/protocole-echange/review"
  printf -- '---\nreviewer: codex\nverdict: %s\nrevision: r1\nproduction: identique\nreference_sha256: %s\n---\n\n## Éléments vérifiés\n\n- protocole : `src/regle.sql:1`\n' "$1" "$fp" > "$F/crm/protocole-echange/review/croisee.md"
  printf '\n## Historique / décisions\n\n- 2026-11-28 : règle extraite du code par claude (sonnet).\n- 2026-11-29 : relecture croisée par codex — `protocole-echange/review/croisee.md`, verdict %s.\n' "$1" >> "$pfile"
}
croiser go
pinv2="$(k copies "$PREF" --json)"
rc=0; out="$(k copies "$PREF" --check "$F/crm/echange-fidele.md:$(span "$pinv2" echange-fidele)" --json)" || rc=$?
[[ "$rc" -eq 0 ]] && jq -e '.reference_verification == {type: "local", verified: true, problems: []} and .next == "confirmer puis remplacer"' <<<"$out" >/dev/null \
  || fail "relecture croisée valide : code $rc au lieu de 0 : $(jq -c '.reference_verification' <<<"$out")"
check_case 2 divergente '["version 2.","48 h"]' "$PREF" --check "$F/crm/echange-divergent.md:$(span "$pinv2" echange-divergent)"
for variante in "blocked:cross_review_invalid" "go sans-bandeau:banner_missing"; do
  croiser ${variante%%:*}
  rc=0; out="$(k copies "$PREF" --check "$F/crm/echange-fidele.md:$(span "$pinv2" echange-fidele)" --json)" || rc=$?
  [[ "$rc" -eq 3 ]] && jq -e --arg p "${variante#*:}" '.reference_verification.verified == false and ([.reference_verification.problems[].problem] | index($p) != null)' <<<"$out" >/dev/null \
    || fail "relecture croisée ${variante%%:*} : code $rc au lieu de 3 : $(jq -c '.reference_verification' <<<"$out")"
done
cp "$tmp/tmp/protocole.md" "$pfile"; rm -rf "$F/crm/protocole-echange"

# Une plage d'une seule ligne s'écrit aussi « <fiche>:<ligne> ».
one="$(jq -r '.candidates[] | select(.id == "revente") | .passages[0].line' <<<"$inv")"
check_case 3 divergente '["48 h"]' "$REF" --check "$F/billetterie/revente.md:$one"

# Sortie JSON : fiche, plage, passages contrôlés et termes trouvés.
rc=0
out="$(k copies "$REF" --check "$F/crm/terme-coupe.md:$(span "$inv" terme-coupe 0 1)" --json)" || rc=$?
[[ "$rc" -eq 3 ]] || fail "--check --json, référence non vérifiée : code $rc au lieu de 3"
jq -e '
  .reference.uri == "feature://crm/conditions-beneficiaire"
  and .fiche.path == ".docs/features/crm/terme-coupe.md" and .fiche.scope == "crm" and .fiche.id == "terme-coupe"
  and .end_line > .line and .values_found == ["48 h", "2 changements"]
  and .terms_found == ["bénéficiaire modifiable", "NB_MOD_BENEF"]
  and (.passages | length == 4) and (.passages[0].values == ["48 h"])
  and (.passages[3] | .values == ["2 changements"] and .text == "| NB_MOD_BENEF | 2 changements |")
  and .next == "vérifier la référence"
  and .reference_verification.type == "local" and .reference_verification.verified == false
  and ([.reference_verification.problems[].problem] | index("review_missing") != null)
' <<<"$out" >/dev/null || fail "--check --json : forme inattendue : $out"
# Texte exact de la plage (before) : lignes brutes, à recopier au registre.
range="$(span "$inv" terme-coupe 0 1)"
[[ "$(jq -r '.before' <<<"$out")" == "$(sed -n "${range%-*},${range#*-}p" "$F/crm/terme-coupe.md")" ]] \
  || fail "--check --json : before différent des lignes de la plage"
# Référence non vérifiée : aucune sortie, JSON ou texte, n'autorise la reprise.
for range in "$F/billetterie/revente.md:$one" "$F/crm/terme-coupe.md:$(span "$inv" terme-coupe 0 1)"; do
  rc=0
  out="$(k copies "$REF" --check "$range" --json)" || rc=$?
  [[ "$rc" -eq 3 ]] && jq -e '.next == "vérifier la référence" and .reference_verification.verified == false' <<<"$out" >/dev/null \
    || fail "--check --json, référence non vérifiée : code $rc, suite $(jq -c '{verdict, next}' <<<"$out")"
  rc=0
  text="$(k copies "$REF" --check "$range")" || rc=$?
  [[ "$rc" -eq 3 && "$text" == *"Référence vérifiée contre le code : non (unreviewed_reference"* \
     && "$text" == *"Suite : aucune reprise (code 3) : vérifier d'abord la référence"* ]] \
    || fail "--check texte, référence non vérifiée : code $rc : $text"
  [[ "$text" != *"remplacer la plage"* && "$text" != *"remplacer par le renvoi"* ]] \
    || fail "--check texte, référence non vérifiée : consigne de remplacement rendue : $text"
done

# --- Contrôle de fidélité : erreurs (code 1) ---------------------------------
expect_error() {
  # expect_error <message attendu> <arguments...>
  local want="$1" err rc=0
  shift
  err="$(k copies "$@" 2>&1 >/dev/null)" || rc=$?
  [[ "$rc" -eq 1 ]] || fail "copies $* : code $rc au lieu de 1"
  [[ "$err" == *"$want"* ]] || fail "copies $* : message attendu « $want », reçu « $err »"
}
p0="$(jq -r '.candidates[] | select(.id == "terme-coupe") | .passages[0] | "\(.line) \(.end_line)"' <<<"$inv")"
l0="${p0% *}" e0="${p0#* }"
expect_error "pas un début de passage" "$REF" --check "$F/crm/terme-coupe.md:$e0-$e0"
expect_error "pas une fin de passage" "$REF" --check "$F/crm/terme-coupe.md:$l0-$l0"
expect_error "pas un début de passage" "$REF" --check "$F/crm/vente-guichet.md:2-2"
expect_error "fin avant le début" "$REF" --check "$F/crm/terme-coupe.md:$e0-$l0"
expect_error "--check attend <fiche>:<début>-<fin>" "$REF" --check "$F/crm/terme-coupe.md"
expect_error "--check attend <fiche>:<début>-<fin>" "$REF" --check "$F/crm/terme-coupe.md:a-b"
expect_error "fiche inconnue" "$REF" --check "$F/crm/absente.md:1-1"
expect_error "fiche exclue (linked" "$REF" --check "$F/front/changer-beneficiaire.md:1-1"
expect_error "fiche exclue (closed" "$REF" --check "$F/crm/ancien-guichet.md:1-1"
expect_error "aucune valeur copy_values" feature://crm/termes-seuls --check "$F/crm/vente-guichet.md:$(span "$inv" vente-guichet)"

# --- Essai complet d'une campagne --------------------------------------------
# L'agent est simulé : pour chaque copie jugée fidèle, contrôle (code 0
# exigé), puis exactement deux écritures — la plage remplacée par le renvoi
# fixe, la référence ajoutée à external_refs.knowledge_applies.
# Toute reprise exige une référence vérifiée contre le code (revue du
# 2026-11-30) : rapport de vérification scellé par l'empreinte de la règle,
# signature qui le cite, et, pour une référence locale, aucun problème de
# relecture à check-links --reviews.
ref_path() {
  # ref_path <feature://…> : fichier de la référence, locale ou voisine.
  local u="${1#feature://}"
  case "$u" in voisin/*) printf '%s\n' "$tmp/voisin/.docs/features/${u#voisin/}.md" ;; *) printf '%s\n' "$F/$u.md" ;; esac
}
rapport_signe() {
  # rapport_signe <feature://…> : chemin du rapport cité par la dernière signature.
  local file proof
  file="$(ref_path "$1")"
  proof="$(sed -n 's/^- [0-9-]* : règle relue par .* — rapport `\([^`]*\)`.*/\1/p' "$file" | tail -1)"
  [[ -n "$proof" ]] && printf '%s\n' "$(dirname "$file")/$proof"
}
reference_verifiee() {
  # reference_verifiee <feature://…> : code 0 si la référence est vérifiée.
  local ref="$1" file dir proof fp n out
  file="$(ref_path "$ref")"; dir="$(dirname "$file")"
  proof="$(sed -n 's/^- [0-9-]* : règle relue par .* — rapport `\([^`]*\)`.*/\1/p' "$file" | tail -1)"
  [[ -n "$proof" && -f "$dir/$proof" ]] || return 1
  fp="$(k fingerprint "$file" | sed -n 's/^reference_sha256: //p')"
  grep -qx "reference_sha256: $fp" "$dir/$proof" || return 1
  # Référence voisine : check-links ne lit que le dépôt courant ; la barrière
  # est le code 0 ou 2 de `copies --check`, exigé par chaque reprise, qui
  # applique les mêmes règles dans le dépôt voisin.
  case "$ref" in feature://voisin/*) return 0 ;; esac
  # Une panne du contrôle ou du filtre n'est jamais une vérification réussie.
  out="$(k check-links --reviews --json)" || return 1
  n="$(jq --arg f "${ref#feature://}" '[.[] | select(.relation == "review" and .feature == $f)] | length' <<<"$out")" || return 1
  [[ "$n" =~ ^[0-9]+$ ]] && [[ "$n" -eq 0 ]]
}
verifier() {
  # verifier <feature://…> <ligne de code citée> : rapport scellé et signature.
  local ref="$1" code="$2" file dir id fp
  file="$(ref_path "$ref")"; dir="$(dirname "$file")"; id="$(basename "$file" .md)"
  printf '\nRévision du code lue : r1\n' >> "$file"
  fp="$(k fingerprint "$file" | sed -n 's/^reference_sha256: //p')"
  mkdir -p "$dir/$id/review"
  printf -- '---\nreviewer: codex\nverdict: go\nrevision: r1\nproduction: identique\nreference_sha256: %s\n---\n\n## Éléments vérifiés\n\n- règle : `%s`\n' "$fp" "$code" > "$dir/$id/review/r.md"
  printf '\n## Historique / décisions\n\n- 2026-11-28 : règle extraite du code par claude (sonnet).\n- 2026-11-29 : règle relue par metier-crm — rapport `%s/review/r.md`.\n' "$id" >> "$file"
}
mkdir -p src
printf 'DELAI_BENEFICIAIRE_MODIFIABLE = "48 h"\nNB_MOD_BENEF = 2\n' > src/regle.sql
printf 'PLAFOND = 1\n' > src/plafond.sql
# La référence voisine est vérifiée avant l'instantané : la campagne, elle,
# n'écrit jamais dans le dépôt voisin.
reference_verifiee "$VREF" && fail "référence voisine non vérifiée acceptée"
verifier "$VREF" src/plafond.sql:1
reference_verifiee "$VREF" || fail "référence voisine vérifiée refusée"
check_case 0 fidèle '[]' "$VREF" --check "$F/crm/remboursement-guichet.md:$(span "$vinv" remboursement-guichet)"
# Rapport du dépôt voisin périmé (règle modifiée après le rapport) : code 3.
vfile="$(ref_path "$VREF")"
cp "$vfile" "$tmp/tmp/voisin-ref.md"
awk '/^## Historique \/ décisions$/ && !done { print "Règle : plafond porté à 600 euros."; print ""; done = 1 } { print }' "$tmp/tmp/voisin-ref.md" > "$vfile"
cmp -s "$vfile" "$tmp/tmp/voisin-ref.md" && fail "référence voisine : modification de la règle non appliquée"
rc=0
out="$(k copies "$VREF" --check "$F/crm/remboursement-guichet.md:$(span "$vinv" remboursement-guichet)" --json)" || rc=$?
[[ "$rc" -eq 3 ]] && jq -e '.reference_verification | .type == "neighbor" and .verified == false and ([.problems[].problem] | index("review_invalid") != null)' <<<"$out" >/dev/null \
  || fail "référence voisine au rapport périmé : code $rc : $(jq -c '.reference_verification' <<<"$out")"
cp "$tmp/tmp/voisin-ref.md" "$vfile"
check_case 0 fidèle '[]' "$VREF" --check "$F/crm/remboursement-guichet.md:$(span "$vinv" remboursement-guichet)"
voisin_before="$(snapshot "$tmp/voisin")"
reprise() {
  # reprise <référence> <titre> <fiche> <plage> [--hub hub]
  local ref="$1" title="$2" file="$3" range="$4" a b
  shift 4
  reference_verifiee "$ref" || fail "reprise $file : référence non vérifiée contre le code"
  k copies "$@" "$ref" --check "$file:$range" >/dev/null || fail "reprise $file : contrôle non fidèle"
  a="${range%-*}" b="${range#*-}"
  cp "$file" "$tmp/tmp/avant.md"
  awk -v a="$a" -v b="$b" -v s="Applique la règle $title, voir le lien." -v u="$ref" '
    $0 == "external_refs: {}" && !done { print "external_refs:"; print "  knowledge_applies: [" u "]"; done = 1; next }
    FNR == a { print s } FNR >= a && FNR <= b { next } { print }' "$tmp/tmp/avant.md" > "$file"
  # Hors plage et lien, la fiche est inchangée.
  diff <(awk -v a="$a" -v b="$b" '$0 == "external_refs: {}" || (FNR >= a && FNR <= b) { next } { print }' "$tmp/tmp/avant.md") \
       <(awk -v s="Applique la règle $title, voir le lien." '/^external_refs:$/ || /^  knowledge_applies: \[/ || $0 == s { next } { print }' "$file") >/dev/null \
    || fail "reprise $file : écriture hors de la plage et du lien"
}
# Cas négatif : référence locale non vérifiée, aucune reprise fidèle.
guichet_avant="$(shasum "$F/crm/vente-guichet.md")"
( reprise "$REF" "Conditions du bénéficiaire" "$F/crm/vente-guichet.md" "$(span "$inv" vente-guichet)" ) 2>/dev/null \
  && fail "reprise fidèle acceptée sur une référence non vérifiée"
rc=0; k copies "$REF" --check "$F/crm/vente-guichet.md:$(span "$inv" vente-guichet)" >/dev/null || rc=$?
[[ "$rc" -eq 3 ]] || fail "référence locale non vérifiée : copies --check rend $rc au lieu de 3"
[[ "$(shasum "$F/crm/vente-guichet.md")" == "$guichet_avant" ]] || fail "référence non vérifiée : la copie fidèle a été écrite"

# Copie que le code contredit (le code fait foi, décisions du 2026-11-29 et du
# 2026-11-30). Barrières avant toute écriture : référence vérifiée ; valeur de
# la référence lue à la ligne de code citée, et cette source présente dans le
# rapport scellé ; trace écrite dans le corpus (registre du fichier de pilotage
# et ligne de « Copies remplacées » de la référence) depuis `before`.
pilot=.docs/pilots/2026-11-30-reprise-beneficiaire.md
reprise_contredite() {
  # reprise_contredite <référence> <titre> <fiche> <plage> <écart R…> <valeur> <fichier:ligne[-ligne]>
  local ref="$1" title="$2" file="$3" range="$4" gap="$5" value="$6" code="$7" a b out rc=0 s src lines rfile rdir
  reference_verifiee "$ref" || fail "reprise contredite $file : référence non vérifiée contre le code"
  src="${code%:*}" lines="${code##*:}"
  [[ -f "$src" && "$lines" =~ ^[0-9]+(-[0-9]+)?$ ]] || fail "reprise contredite $file : source de code mal formée ($code)"
  sed -n "${lines%-*},${lines#*-}p" "$src" | grep -F -- "$value" >/dev/null \
    || fail "reprise contredite $file : la ligne de code citée ne porte pas la valeur de la référence"
  rfile="$(ref_path "$ref")"; rdir="$(rapport_signe "$ref")"
  [[ -f "$rdir" ]] && grep -qF -- "\`$code\`" "$rdir" || fail "reprise contredite $file : source absente du rapport signé"
  out="$(k copies "$ref" --check "$file:$range" --json)" || rc=$?
  [[ "$rc" -eq 2 ]] || fail "reprise contredite $file : code $rc au lieu de 2"
  a="${range%-*}" b="${range#*-}"
  jq -r '.before' <<<"$out" > "$tmp/tmp/registre-$gap.txt"
  diff "$tmp/tmp/registre-$gap.txt" <(sed -n "${a},${b}p" "$file") >/dev/null \
    || fail "reprise contredite $file : texte avant consigné différent de la fiche"
  s="Applique la règle $title, voir le lien. L'ancien texte de cette fiche contredisait le code ($code) : écart $gap de la référence."
  # Trace dans le corpus, avant la mutation.
  mkdir -p "$(dirname "$pilot")"
  [[ -f "$pilot" ]] || printf '## Copies contredites par le code\n\n| ID | Fiche | Plage | Référence | Texte avant | Code qui fait foi (`fichier:ligne`) | Écart dans la référence | Renvoi après | Contrôle |\n|---|---|---|---|---|---|---|---|---|\n' > "$pilot"
  printf '| C-%s | %s | l.%s | %s | bloc C-%s | `%s` | %s | %s | code 2 |\n\nTexte avant C-%s\n~~~~\n' "$gap" "$file" "$range" "$ref" "$gap" "$code" "$gap" "$s" "$gap" >> "$pilot"
  cat "$tmp/tmp/registre-$gap.txt" >> "$pilot"; printf '~~~~\n' >> "$pilot"
  diff <(awk -v id="Texte avant C-$gap" '$0 == id { on = 1; next } on && $0 == "~~~~" { if (++n == 2) exit; next } on && n == 1' "$pilot") "$tmp/tmp/registre-$gap.txt" >/dev/null \
    || fail "reprise contredite $file : bloc du texte avant différent du texte exact"
  grep -qx '## Copies remplacées' "$rfile" || printf '\n## Copies remplacées\n\n| ID | Fiche | Constat | Question |\n|---|---|---|---|\n' >> "$rfile"
  printf '| %s | `feature://%s` l.%s | la fiche contredisait le code (`%s`) ; ancien texte au fichier de pilotage | l'\''ancienne valeur était-elle voulue ? |\n' "$gap" "$(f="${file#"$F"/}"; printf %s "${f%.md}")" "$range" "$code" >> "$rfile"
  grep -qF "| C-$gap | $file |" "$pilot" || fail "reprise contredite $file : registre absent du fichier de pilotage"
  grep -qF "| $gap | \`feature://" "$rfile" || fail "reprise contredite $file : trace absente de « Copies remplacées »"
  cp "$file" "$tmp/tmp/avant.md"
  awk -v a="$a" -v b="$b" -v s="$s" -v u="$ref" '
    $0 == "external_refs: {}" && !done { print "external_refs:"; print "  knowledge_applies: [" u "]"; done = 1; next }
    FNR == a { print s } FNR >= a && FNR <= b { next } { print }' "$tmp/tmp/avant.md" > "$file"
  grep -qF "$s" "$file" || fail "reprise contredite $file : renvoi absent"
}
# Cas négatif : référence non vérifiée ; la fiche contredite reste intacte.
revente_avant="$(shasum "$F/billetterie/revente.md")"
( reprise_contredite "$REF" "Conditions du bénéficiaire" "$F/billetterie/revente.md" "$(span "$inv" revente)" R1 "48 h" src/regle.sql:1 ) 2>/dev/null \
  && fail "reprise d'une copie contredite acceptée sur une référence non vérifiée"
[[ "$(shasum "$F/billetterie/revente.md")" == "$revente_avant" ]] || fail "référence non vérifiée : la fiche contredite a été écrite"
verifier "$REF" src/regle.sql:1
# Second élément vérifié : la ligne 2 est dans le rapport mais ne porte pas le
# délai ; seule la lecture de la ligne citée l'écarte.
printf -- '- nombre de modifications : `src/regle.sql:2`\n' >> "$F/crm/conditions-beneficiaire/review/r.md"
reference_verifiee "$REF" || fail "référence vérifiée refusée : $(k check-links --reviews --json | jq -c '[.[] | select(.relation == "review" and .feature == "crm/conditions-beneficiaire") | .problem + " " + (.detail // "")]' | cut -c1-400)"
# Une panne de check-links, une sortie illisible ou vide n'est jamais une
# vérification réussie (revue du 2026-11-30).
# Panne après une sortie lisible : un tableau vide, puis un code d'échec.
( k() { [[ "$1" == check-links ]] && { echo '[]'; return 7; }; bash .ai/scripts/knowledge.sh "$@"; }; reference_verifiee "$REF" ) \
  && fail "référence acceptée alors que check-links échoue"
# Sortie illisible après un tableau vide : jq écrit 0 puis échoue.
( k() { [[ "$1" == check-links ]] && { printf '[]\n{\n'; return 0; }; bash .ai/scripts/knowledge.sh "$@"; }; reference_verifiee "$REF" ) \
  && fail "référence acceptée alors que la sortie de check-links est illisible"
( k() { [[ "$1" == check-links ]] && return 0; bash .ai/scripts/knowledge.sh "$@"; }; reference_verifiee "$REF" ) \
  && fail "référence acceptée alors que check-links ne rend rien"
# Référence vérifiée : la commande rend la suite de chaque verdict.
rc=0
out="$(k copies "$REF" --check "$F/billetterie/revente.md:$one" --json)" || rc=$?
[[ "$rc" -eq 2 ]] && jq -e '.next == "comparer au code" and .reference_verification == {type: "local", verified: true, problems: []}' <<<"$out" >/dev/null \
  || fail "--check --json divergente vérifiée : code $rc, $(jq -c '{verdict, next, reference_verification}' <<<"$out")"
rc=0
text="$(k copies "$REF" --check "$F/billetterie/revente.md:$one")" || rc=$?
[[ "$rc" -eq 2 && "$text" == *"Verdict : divergente"* && "$text" == *"valeurs manquantes : 48 h"* && "$text" == *"l.$one : Règle : le bénéficiaire modifiable jusqu'à 24 h"* \
   && "$text" == *"Référence vérifiée contre le code : oui"* && "$text" == *"Suite : comparer la copie au code"* \
   && "$text" == *"poser le lien sans retoucher le texte"* ]] \
  || fail "--check texte divergente vérifiée : code $rc : $text"
# Une copie fidèle n'autorise jamais le remplacement sur le seul contrôle mécanique.
rc=0
text="$(k copies "$REF" --check "$F/crm/terme-coupe.md:$(span "$inv" terme-coupe 0 1)")" || rc=$?
[[ "$rc" -eq 0 && "$text" == *"Suite : après confirmation de l'agent"* ]] \
  || fail "--check texte fidèle : la suite doit exiger la confirmation de l'agent : $text"
# Référence vérifiée mais en brouillon ou prévue : non applicable, code 3
# (revue 2026-11-30-reserves-aide). Le statut est hors empreinte : le rapport
# reste valide, seule l'applicabilité bloque.
rfile_ref="$(ref_path "$REF")"
cp "$rfile_ref" "$tmp/tmp/ref-statut.md"
for st in draft planned; do
  sed "s/^status: done\$/status: $st/" "$tmp/tmp/ref-statut.md" > "$rfile_ref"
  cmp -s "$rfile_ref" "$tmp/tmp/ref-statut.md" && fail "référence : passage au statut $st non appliqué"
  rc=0; out="$(k copies "$REF" --check "$F/crm/terme-coupe.md:$(span "$inv" terme-coupe 0 1)" --json)" || rc=$?
  [[ "$rc" -eq 3 ]] && jq -e '.next == "vérifier la référence" and .reference_verification.verified == false and ([.reference_verification.problems[].problem] | index("reference_not_applicable") != null)' <<<"$out" >/dev/null \
    || fail "référence $st vérifiée : code $rc au lieu de 3 : $(jq -c '.reference_verification' <<<"$out" 2>/dev/null || printf '%s' "$out")"
done
cp "$tmp/tmp/ref-statut.md" "$rfile_ref"
reprise "$REF" "Conditions du bénéficiaire" "$F/crm/vente-guichet.md" "$(span "$inv" vente-guichet)"
reprise "$REF" "Conditions du bénéficiaire" "$F/front/espace-client.md" "$(span "$inv" espace-client)"
reprise "$REF" "Conditions du bénéficiaire" "$F/crm/terme-coupe.md" "$(span "$inv" terme-coupe 0 1)"
reprise "$VREF" "Plafond de remboursement" "$F/crm/remboursement-guichet.md" "$(span "$vinv" remboursement-guichet)"
# Cas négatifs : ligne citée sans la valeur ; valeur présente mais source
# absente du rapport scellé ; fichier cité sans la valeur.
printf 'AUTRE = 1\n' > src/autre.sql
printf 'DELAI = "48 h"\n' > src/hors-rapport.sql
# Un ancien rapport du dossier cite la source hors rapport : seul compte le
# rapport cité par la signature.
printf -- '---\nreviewer: codex\nverdict: go\n---\n\n- délai : `src/hors-rapport.sql:1`\n' > "$F/crm/conditions-beneficiaire/review/ancien.md"
for bad in src/regle.sql:2 src/hors-rapport.sql:1 src/autre.sql:1; do
  ( reprise_contredite "$REF" "Conditions du bénéficiaire" "$F/billetterie/revente.md" "$(span "$inv" revente)" R1 "48 h" "$bad" ) 2>/dev/null \
    && fail "reprise d'une copie contredite acceptée avec la source $bad"
  [[ "$(shasum "$F/billetterie/revente.md")" == "$revente_avant" ]] || fail "source $bad : la fiche contredite a été écrite"
done
[[ ! -f "$pilot" ]] || fail "cas négatifs : une trace a été écrite sans reprise"
fp_avant="$(k fingerprint "$(ref_path "$REF")")"
reprise_contredite "$REF" "Conditions du bénéficiaire" "$F/billetterie/revente.md" "$(span "$inv" revente)" R1 "48 h" src/regle.sql:1
# Cas que le code ne permet pas de trancher (deux chemins contradictoires) :
# la fiche reste intacte ; l'écart est inscrit dans « Incohérences ouvertes »
# de la référence (nature copie) et au registre, texte avant en bloc.
cas_ouvert() {
  # cas_ouvert <référence> <fiche> <plage> <écart I…> <code 1> <code 2>
  local ref="$1" file="$2" range="$3" gap="$4" c1="$5" c2="$6" avant rfile v1 v2
  reference_verifiee "$ref" || fail "cas ouvert $file : référence non vérifiée"
  v1="$(sed -n "${c1##*:}p" "${c1%:*}")"; v2="$(sed -n "${c2##*:}p" "${c2%:*}")"
  [[ -n "$v1" && -n "$v2" && "$v1" != "$v2" ]] || fail "cas ouvert $file : les deux chemins ne se contredisent pas"
  avant="$(shasum "$file")"
  sed -n "${range%-*},${range#*-}p" "$file" > "$tmp/tmp/avant-$gap.txt"
  grep -qx '## Cas que le code ne permet pas de trancher' "$pilot" \
    || printf '\n## Cas que le code ne permet pas de trancher\n\n| ID | Fiche | Référence | Formulation de la fiche | Formulation de la référence | Pourquoi le code ne tranche pas | Écart dans la référence | Statut |\n|---|---|---|---|---|---|---|---|\n' >> "$pilot"
  printf '| N-%s | %s | %s | bloc N-%s |  | chemins contradictoires (`%s`, `%s`) | %s | consigné |\n\nTexte avant N-%s\n~~~~\n' "$gap" "$file" "$ref" "$gap" "$c1" "$c2" "$gap" "$gap" >> "$pilot"
  cat "$tmp/tmp/avant-$gap.txt" >> "$pilot"; printf '~~~~\n' >> "$pilot"
  rfile="$(ref_path "$ref")"
  grep -qx '## Incohérences ouvertes' "$rfile" || printf '\n## Incohérences ouvertes\n\n| ID | Nature | Fiche | Constat | Question |\n|---|---|---|---|---|\n' >> "$rfile"
  printf '| %s | copie | `feature://%s` l.%s | deux chemins de code contradictoires (`%s`, `%s`) | lequel fait foi ? |\n' "$gap" "$(f="${file#"$F"/}"; printf %s "${f%.md}")" "$range" "$c1" "$c2" >> "$rfile"
  [[ "$(shasum "$file")" == "$avant" ]] || fail "cas ouvert $file : la fiche a été écrite"
  diff <(awk -v id="Texte avant N-$gap" '$0 == id { on = 1; next } on && $0 == "~~~~" { if (++n == 2) exit; next } on && n == 1' "$pilot") "$tmp/tmp/avant-$gap.txt" >/dev/null \
    || fail "cas ouvert $file : bloc du texte avant différent du texte exact"
}
printf 'DELAI = "24 h"\n' > src/export.sql
cp "$F/crm/seuils-proches.md" "$tmp/tmp/seuils-avant.md"
cas_ouvert "$REF" "$F/crm/seuils-proches.md" "$(span "$inv" seuils-proches)" I1 src/regle.sql:1 src/export.sql:1
cmp -s "$F/crm/seuils-proches.md" "$tmp/tmp/seuils-avant.md" || fail "cas ouvert : fiche modifiée"
grep -qF '| I1 | copie | `feature://crm/seuils-proches`' "$(ref_path "$REF")" || fail "cas ouvert : incohérence absente de la référence"
grep -qF '| N-I1 | ' "$pilot" || fail "cas ouvert : registre absent"
# La trace n'est pas une incohérence et n'entre pas dans l'empreinte : la
# référence reste vérifiée, sans incohérence ouverte.
[[ "$(k fingerprint "$(ref_path "$REF")")" == "$fp_avant" ]] || fail "« Copies remplacées » change l'empreinte de la règle"
reference_verifiee "$REF" || fail "après la trace : référence plus vérifiée"

after="$(k copies "$REF" --json)"
jq -e '
  ([.candidates[] | .scope + "/" + .id] == ["crm/export-entrepot", "crm/seuils-proches"])
  and ([.excluded[] | select(.reason == "linked") | .scope + "/" + .id] | sort)
      == ["crm/proposition-delai", "front/changer-beneficiaire"]
' <<<"$after" >/dev/null || fail "après campagne : inventaire inattendu : $(jq -c '[.candidates[].id], [.excluded[] | .id + ":" + .reason]' <<<"$after")"
# Les fiches reprises n'ont plus de terme dans le corps : elles quittent
# l'inventaire ; une fiche qui garde un terme hors plage resterait exclue
# `linked`, jamais candidate.
grep -q "^  knowledge_applies: \[feature://crm/conditions-beneficiaire\]$" "$F/front/espace-client.md" \
  || fail "après campagne : lien absent de la fiche done reprise"
grep -q "^status: done$" "$F/front/espace-client.md" || fail "après campagne : statut de la fiche done modifié"
vafter="$(k copies "$VREF" --json)"
jq -e '.candidates == []' <<<"$vafter" >/dev/null || fail "après campagne : copie voisine encore candidate"
[[ "$(snapshot "$tmp/voisin")" == "$voisin_before" ]] || fail "campagne : le dépôt voisin a été écrit"

# --- Aide générale (revue 2026-11-30-relecture-croisee) ----------------------
# L'aide de knowledge.sh annonce le code 3 et les trois sections exclues de
# l'empreinte.
aide="$(k --help | tr -s ' \n' '  ')"
[[ "$aide" == *"2 divergent, 3 reference not verified against the code"* ]] \
  || fail "aide générale : code 3 de copies --check absent"
[[ "$aide" == *"« ## Historique / décisions », « ## Incohérences ouvertes » and « ## Copies remplacées »"* ]] \
  || fail "aide générale : trois sections exclues de l'empreinte absentes"

# --- Gabarit de pilotage de reprise -------------------------------------------
gabarit="$repo_root/.docs/pilots/0000-template-reprise.md"
miroir="$repo_root/template/{{docs_root}}/pilots/0000-template-reprise.md.jinja"
for file in "$gabarit" "$miroir"; do
  grep -qF '| ID | Fiche | Plage | Référence | Classement | Contrôle | Suite |' "$file" \
    || fail "gabarit $file : tableau de classement des candidates absent"
  grep -qF '| Date | Fiche | Plage | Référence | Texte avant | Renvoi après | Contrôle |' "$file" \
    || fail "gabarit $file : trace avant/après des copies reprises absente"
  grep -qF '| ID | Fiche | Plage | Référence | Texte avant | Code qui fait foi (`fichier:ligne`) | Écart dans la référence | Renvoi après | Contrôle |' "$file" \
    || fail "gabarit $file : registre des copies contredites par le code absent"
  grep -qF 'ne va jamais dans une cellule de tableau' "$file" && grep -qx 'Texte avant D1' "$file" \
    || fail "gabarit $file : texte avant hors d'un bloc délimité"
  grep -qF '## Cas que le code ne permet pas de trancher' "$file" \
    || fail "gabarit $file : section des cas ouverts absente"
done

echo "✓ knowledge copies --check : verdicts, erreurs ; essai de campagne ; gabarit de pilotage"
