#!/bin/bash
# test-knowledge-rule-copies.sh — workflow/knowledge-rule-copy-campaign, lot 1.
#
# Couvre `knowledge copies <référence>` sur le corpus figé de
# tests/fixtures/knowledge-copies-corpus.sh : candidates, signatures trouvées et
# manquantes, exclusions (fiche liée, close, la référence), référence d'un
# dépôt voisin et du hub, erreurs du lecteur de signatures en liste blanche,
# lecture seule.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-copies.XXXXXX")"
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
for script in _lib.sh _vcs.sh _knowledge.sh check-knowledge.sh build-knowledge-index.sh knowledge.sh build-feature-index.sh; do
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
snapshot() { find "$tmp/a" "$tmp/voisin" -path "$tmp/a/.git" -prune -o -type f -print0 | LC_ALL=C sort -z | xargs -0 shasum | shasum; }
before="$(snapshot)"

# --- Référence locale -------------------------------------------------------
out="$(k copies feature://crm/conditions-beneficiaire --json)" || fail "copies local : code non nul"
echo "$out" | jq -e '
  .reference.uri == "feature://crm/conditions-beneficiaire"
  and .reference.path == ".docs/features/crm/conditions-beneficiaire.md"
  and .signatures.terms == ["bénéficiaire modifiable", "NB_MOD_BENEF"]
  and .signatures.values == ["48 h", "2 changements"]
' >/dev/null || fail "référence ou signatures mal rendues"
cands="$(echo "$out" | jq -c '[.candidates[] | .scope + "/" + .id] | sort')"
[[ "$cands" == '["billetterie/revente","crm/export-entrepot","crm/seuils-proches","crm/terme-coupe","crm/vente-guichet","front/espace-client"]' ]] \
  || fail "candidates attendues absentes ou en trop : $cands"
echo "$out" | jq -e '
  def c($k): .candidates[] | select((.scope + "/" + .id) == $k);
  (c("crm/vente-guichet") | .terms_missing == [] and .values_missing == []
     and .terms_found == ["bénéficiaire modifiable", "NB_MOD_BENEF"])
  and (c("front/espace-client") | .status == "done" and .terms_missing == [] and .values_missing == [])
  and (c("billetterie/revente") | .terms_missing == [] and .values_missing == ["48 h"]
     and .values_found == ["2 changements"])
  and (c("crm/seuils-proches") | .terms_missing == [] and .values_found == []
     and .values_missing == ["48 h", "2 changements"])
  and (c("crm/export-entrepot") | .terms_found == ["NB_MOD_BENEF"]
     and .terms_missing == ["bénéficiaire modifiable"] and .values_missing == ["48 h", "2 changements"])
' >/dev/null || fail "signatures trouvées ou manquantes inattendues"
echo "$out" | jq -e '
  [.candidates[] | select(.id == "vente-guichet") | .passages[]]
  | length == 1 and .[0].line > 0 and (.[0].text | contains("48 h"))
    and .[0].terms == ["bénéficiaire modifiable", "NB_MOD_BENEF"]
    and .[0].values == ["48 h", "2 changements"]
' >/dev/null || fail "passage de la copie fidèle mal rendu"
# Passages : un terme coupé par un retour à la ligne est trouvé ; une ligne de
# tableau forme son propre passage (correction 4 du passage 1 de relecture).
echo "$out" | jq -e '
  [.candidates[] | select(.id == "terme-coupe")] | length == 1
  and (.[0] | .terms_missing == [] and .values_missing == []
    and (.passages | length == 2)
    and (.passages[0] | .end_line == .line + 1 and .terms == ["bénéficiaire modifiable"]
         and .values == ["48 h"] and (.text | startswith("Le bénéficiaire modifiable jusqu")))
    and (.passages[1] | .end_line == .line and .terms == ["NB_MOD_BENEF"]
         and .values == ["2 changements"] and .text == "| NB_MOD_BENEF | 2 changements |"))
' >/dev/null || fail "passages : terme coupé ou ligne de tableau mal rendus : $(echo "$out" | jq -c '.candidates[] | select(.id == "terme-coupe") | .passages')"
excl="$(echo "$out" | jq -c '[.excluded[] | (.scope + "/" + .id + ":" + .reason)] | sort')"
[[ "$excl" == '["crm/ancien-guichet:closed","crm/archive-guichet:closed","crm/conditions-beneficiaire:reference","crm/export-declare:not_copy","crm/proposition-delai:linked","front/changer-beneficiaire:linked"]' ]] \
  || fail "exclusions inattendues : $excl"
echo "$out" | jq -e '[.candidates[], .excluded[] | .id] | index("mots-cles-seuls") == null and index("sans-rapport") == null' >/dev/null \
  || fail "un terme du seul frontmatter rend une fiche candidate"

text="$(k copies feature://crm/conditions-beneficiaire 2>&1)" || fail "sortie texte : code non nul"
[[ "$text" == *"knowledge copies : feature://crm/conditions-beneficiaire"* ]] || fail "sortie texte : en-tête absent ($text)"
[[ "$text" == *".docs/features/billetterie/revente.md"* && "$text" == *"valeurs manquantes : 48 h"* ]] \
  || fail "sortie texte : candidate divergente mal rendue"
# Plage de lignes d'un passage de plusieurs lignes, ligne seule sinon (réserve 2
# du passage 2 de relecture).
range="$(echo "$out" | jq -r '.candidates[] | select(.id == "terme-coupe") | .passages
  | "    l.\(.[0].line)-\(.[0].end_line) : Le bénéficiaire modifiable", "    l.\(.[1].line) : | NB_MOD_BENEF | 2 changements |"')"
while IFS= read -r want; do
  [[ "$text" == *"$want"* ]] || fail "sortie texte : « $want » attendu ($(grep -F 'NB_MOD_BENEF |' <<<"$text"))"
done <<<"$range"
[[ "$(grep -cE '^    l\.[0-9]+-[0-9]+ : ' <<<"$text")" -ge 1 ]] || fail "sortie texte : aucune plage l.N-M"

# --- Référence d'un dépôt voisin -------------------------------------------
out="$(k copies feature://voisin/crm/regle-voisine --json)" || fail "copies voisin : code non nul"
echo "$out" | jq -e '
  .reference.repo == "voisin" and .signatures.values == ["500 euros"]
  and ([.candidates[] | .scope + "/" + .id] == ["crm/remboursement-guichet"])
  and (.candidates[0].terms_missing == [] and .candidates[0].values_missing == [])
  and ([.excluded[] | .scope + "/" + .id + ":" + .reason] == ["crm/remboursement-web:linked"])
' >/dev/null || fail "référence voisine : inventaire inattendu"

# --- Règle du hub -------------------------------------------------------------
out="$(k copies --hub hub knowledge://crm/relance-eligibilite --json)" || fail "copies hub : code non nul"
echo "$out" | jq -e '
  .reference.uri == "knowledge://crm/relance-eligibilite"
  and ([.candidates[] | .scope + "/" + .id] | sort) == ["billetterie/relance-billets", "crm/relance-panier"]
  and ([.candidates[] | select(.id == "relance-billets") | .values_missing] == [["billets nominatifs sont exclus"]])
  and ([.excluded[] | .scope + "/" + .id + ":" + .reason] | sort) == ["crm/relance-ancienne:linked", "front/bandeau-relance:linked"]
' >/dev/null || fail "règle du hub : inventaire inattendu"

# --- Erreurs ------------------------------------------------------------------
expect_error() {
  # expect_error <message attendu> <arguments...>
  local want="$1" err rc=0
  shift
  err="$(k copies "$@" 2>&1 >/dev/null)" || rc=$?
  [[ "$rc" -eq 1 ]] || fail "copies $* : code $rc au lieu de 1"
  [[ "$err" == *"$want"* ]] || fail "copies $* : message attendu « $want », reçu « $err »"
}
expect_error "fiche introuvable" feature://crm/absente
expect_error "ni reference ni contract" feature://crm/vente-guichet
expect_error "référence retirée" feature://crm/reference-retiree
expect_error "aucune signature copy_terms" feature://crm/sans-signature
expect_error "liste en ligne refusée" feature://crm/forme-en-ligne
expect_error "caractère hors liste blanche" feature://crm/caractere-interdit
expect_error "de 3 à 80 caractères" feature://crm/trop-court
expect_error "clé copy_terms en double" feature://crm/cle-double
expect_error "dépôt voisin inconnu non indiqué" feature://inconnu/crm/regle-voisine
expect_error "connaissance introuvable" --hub hub knowledge://crm/absente
expect_error "lien mal formé" feature://Crm/x
printf 'voisin=../voisin\nabsent=../absent\n' > "$tmp/a/.ai/neighbors.local"
expect_error "dépôt voisin absent illisible" feature://absent/crm/regle-voisine
printf 'voisin=../voisin\n' > "$tmp/a/.ai/neighbors.local"

# Règle du hub : seule une règle métier qui fait autorité sert de référence
# (correction 1 du passage 1 de relecture).
expect_error "copie locale de knowledge://crm/relance-eligibilite" --hub hub knowledge://crm/relance-copie
expect_error "type glossary, pas business_rule" --hub hub knowledge://crm/glossaire-relance

# Liste blanche : lettres latines accentuées admises, tout autre caractère non
# ASCII refusé (correction 2).
out="$(k copies feature://crm/accents-admis --json)" || fail "accents admis : code non nul"
echo "$out" | jq -e '.signatures.terms == ["Œuvre éligible", "Ÿ à ÿ"] and .signatures.values == ["jusqu'"'"'à 48 h"]' >/dev/null \
  || fail "accents admis : signatures mal lues : $(echo "$out" | jq -c .signatures)"
for refused in emoji euro apostrophe-typo; do
  expect_error "caractère hors liste blanche" "feature://crm/$refused"
done

# Les deux schémas portent le même motif que le lecteur : mêmes valeurs
# admises et refusées (motif JSON Schema traduit pour jq : \uHHHH en \x{HHHH}).
for schema in feature knowledge; do
  for key in copy_terms copy_values; do
    for case in "ok:Œuvre éligible" "ok:jusqu'à 48 h" "ok:Ÿ à ÿ" "ok:NB_MOD_BENEF" \
                "ko:🔥 délai" "ko:500 €" "ko:jusqu’à 48 h" "ko:x × y" "ko:-48 h" "ko:délai: 48 h"; do
      want="${case%%:*}" value="${case#*:}"
      got="$(jq -r --arg k "$key" --arg v "$value" '
        (.properties[$k].items.pattern | gsub("\\\\u(?<h>[0-9A-Fa-f]{4})"; "\\x{\(.h)}")) as $p
        | if ($v | test($p)) then "ok" else "ko" end' "$repo_root/.ai/schema/$schema.schema.json")"
      [[ "$got" == "$want" ]] || fail "schéma $schema, $key : « $value » attendu $want, obtenu $got"
    done
  done
done

# Conditions des schémas (réserve 1 du passage 2, lot 2) : signatures réservées
# à une fiche reference/contract et à une business_rule du hub qui n'est pas une
# copie locale ; copy_values exige copy_terms. Aucun validateur JSON Schema dans
# l'outillage : évaluation jq des seuls mots-clés employés (dependentRequired,
# allOf[].if.required, then.properties.<clé>.enum|const, then.not.required),
# tout autre mot-clé dans ces conditions fait échouer le test.
SCHEMA_COND_JQ='
  def has_all($keys): . as $i | all($keys[]; . as $k | $i | has($k));
  def verdict($s):
    . as $i
    | ([($s.dependentRequired // {}) | to_entries[]
        | select(.key as $k | $i | has($k)) | .value as $r | $i | has_all($r)] | all)
      and ([($s.allOf // [])[] | select(.if.required as $r | $i | has_all($r)) | .then
            | ([(.properties // {}) | to_entries[] | .key as $k | .value
                | if has("enum") then (.enum | index($i[$k])) != null
                  elif has("const") then $i[$k] == .const else false end] | all)
              and (if has("not") then (.not.required as $r | $i | has_all($r) | not) else true end)] | all);
  def unknown($s):
    [($s.allOf // [])[] | (keys - ["$comment", "if", "then"])[], (.if | keys - ["required"])[],
     (.then | keys - ["properties", "not"])[], ((.then.not // {}) | keys - ["required"])[],
     ((.then.properties // {})[] | keys - ["enum", "const"])[]];
'
for schema in feature knowledge; do
  for file in "$repo_root/.ai/schema/$schema.schema.json" "$repo_root/template/.ai/schema/$schema.schema.json"; do
    extra="$(jq -c "$SCHEMA_COND_JQ"'unknown(.)' "$file")"
    [[ "$extra" == "[]" ]] || fail "schéma $file : mot-clé non évalué par le test dans les conditions : $extra"
  done
done
schema_case() {
  local schema="$1" want="$2" inst="$3" got
  got="$(jq -r --argjson i "$inst" "$SCHEMA_COND_JQ"'. as $s | $i | if verdict($s) then "ok" else "ko" end' \
    "$repo_root/.ai/schema/$schema.schema.json")"
  [[ "$got" == "$want" ]] || fail "schéma $schema, conditions : $inst attendu $want, obtenu $got"
}
T='"copy_terms":["NB_MOD_BENEF"]' V='"copy_values":["48 h"]'
schema_case feature ok "{\"type\":\"reference\",$T}"
schema_case feature ok "{\"type\":\"contract\",$T,$V}"
schema_case feature ok '{"type":"feature"}'
schema_case feature ko "{\"type\":\"feature\",$T}"
schema_case feature ko "{\"type\":\"workflow\",$T,$V}"
schema_case feature ko "{\"type\":\"reference\",$V}"
schema_case knowledge ok "{\"type\":\"business_rule\",$T}"
schema_case knowledge ok "{\"type\":\"business_rule\",$T,$V}"
schema_case knowledge ok '{"type":"glossary","canonical_ref":"knowledge://a/b"}'
schema_case knowledge ko "{\"type\":\"glossary\",$T}"
schema_case knowledge ko "{\"type\":\"business_rule\",\"canonical_ref\":\"knowledge://a/b\",$T}"
schema_case knowledge ko "{\"type\":\"business_rule\",$V}"

# Aide : --json est annoncé pour copies (correction 3).
help="$(k --help)"
[[ "$help" == *"--json"*"check-links/copies/import"* ]] || fail "aide : --json n'annonce pas copies"

# --- Lecture seule ------------------------------------------------------------
[[ "$(snapshot)" == "$before" ]] || fail "knowledge copies a écrit dans le projet ou le voisin"

echo "✓ knowledge copies : candidates, exclusions, voisin, hub, erreurs, lecture seule"
