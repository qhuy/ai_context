#!/bin/bash
# test-knowledge-neighbor-repos.sh — workflow/knowledge-business-rule-links.
#
# Liens vers une fiche d'un autre dépôt (feature://<dépôt>/<scope>/<id>) :
# sans liste de dépôts voisins, comportement inchangé (`external`) ; dépôt
# déclaré sous knowledge.neighbor_repos et présent, la fiche est vérifiée par
# check-links et impacts liste les livrables des deux dépôts ; dépôt déclaré
# mais absent, signalé sans bloquer ; mode strict du projet par --gate.
# Le dépôt voisin n'est jamais écrit.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-neighbors.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"

fail() {
  echo "✗ $*" >&2
  exit 1
}

# shellcheck source=../fixtures/business-knowledge-corpus.sh
. "$repo_root/tests/fixtures/business-knowledge-corpus.sh"

make_repo() {
  local dir="$1" pid="$2"
  mkdir -p "$dir/.ai/scripts" "$dir/.ai/schema"
  for script in _lib.sh _vcs.sh _knowledge.sh check-knowledge.sh build-knowledge-index.sh knowledge.sh build-feature-index.sh features-search.sh; do
    cp "$repo_root/.ai/scripts/$script" "$dir/.ai/scripts/$script"
  done
  cp "$repo_root/.ai/schema/feature.schema.json" "$repo_root/.ai/schema/knowledge.schema.json" "$dir/.ai/schema/"
  printf 'docs_root: ".docs"\nproject_id: "%s"\n' "$pid" > "$dir/.ai/config.yml"
  (cd "$dir" && git init -q)
}

make_repo "$tmp/a" depot-a
make_repo "$tmp/b" depot-b

# Dépôt B : la référence, et un livrable local qui l'applique.
_bk_feature "$tmp/b" crm conditions active "Conditions bénéficiaire" "[]" "external_refs: {}" "Référence." reference
_bk_feature "$tmp/b" crm brouillon draft "Règle en brouillon" "[]" "external_refs: {}" "Brouillon." reference
_bk_feature "$tmp/b" crm export active "Export bénéficiaires" "[]" \
  "external_refs:
  knowledge_applies: [feature://crm/conditions]" "Applique."
# Dépôt A : liens vers B (présent), C (déclaré, absent) et D (non déclaré).
_bk_feature "$tmp/a" front bandeau active "Bandeau bénéficiaire" "[]" \
  "external_refs:
  knowledge_applies:
    - feature://depot-b/crm/conditions
  knowledge_proposes: [feature://depot-b/crm/conditions]" "Applique et propose."
_bk_feature "$tmp/a" front fantome active "Lien vers une fiche absente" "[]" \
  "external_refs:
  knowledge_applies: [feature://depot-b/crm/absente]" "Absente."
_bk_feature "$tmp/a" front brouillon active "Applique un brouillon voisin" "[]" \
  "external_refs:
  knowledge_applies: [feature://depot-b/crm/brouillon]" "Brouillon."
_bk_feature "$tmp/a" front ailleurs active "Liens hors liste" "[]" \
  "external_refs:
  knowledge_applies: [feature://depot-c/x/y, feature://depot-d/x/y]" "Hors liste."

ka() { (cd "$tmp/a" && bash .ai/scripts/knowledge.sh "$@"); }
kb() { (cd "$tmp/b" && bash .ai/scripts/knowledge.sh "$@"); }

# --- Sans liste de dépôts voisins : comportement inchangé -------------------
links="$(ka check-links --json)"
[[ "$(jq '[.[] | select(.problem == "external")] | length' <<<"$links")" -eq 6 ]] \
  || fail "sans liste, chaque lien d'un autre dépôt doit rester external ($links)"
ka check-links --strict >/dev/null || fail "sans liste, external ne doit pas faire échouer --strict"
imp="$(ka impacts --json feature://depot-b/crm/conditions)"
jq -e '.known == null and .repo == "depot-b" and .repo_available == null and (.impacts | length) == 2' <<<"$imp" >/dev/null \
  || fail "sans liste, impacts ne doit voir que les liens du dépôt courant ($imp)"

# --- Liste déclarée : B présent, C absent, D non déclaré ---------------------
cat >> "$tmp/a/.ai/config.yml" <<'YAML'
knowledge:
  neighbor_repos:
    depot-b: ../b
    depot-c: ../absent
YAML
printf 'knowledge:\n  neighbor_repos:\n    "depot-a": "%s"\n' "$tmp/a" >> "$tmp/b/.ai/config.yml"
# Constructeur piégé dans le dépôt voisin : il ne doit jamais être exécuté
# depuis le dépôt A (seul le constructeur du dépôt courant lit les fiches).
mv "$tmp/b/.ai/scripts/build-feature-index.sh" "$tmp/b/.ai/scripts/real-build-feature-index.sh"
printf '#!/bin/bash\n: > "%s/marker"\nexec bash "$(dirname "$0")/real-build-feature-index.sh" "$@"\n' "$tmp" \
  > "$tmp/b/.ai/scripts/build-feature-index.sh"
before_b="$(cd "$tmp/b" && /usr/bin/find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | xargs shasum)"

links="$(ka check-links --json)"
problems="$(jq -c '[.[] | .uri + ":" + .problem] | sort' <<<"$links")"
expected='["feature://depot-b/crm/absente:unknown","feature://depot-b/crm/brouillon:applies_draft","feature://depot-c/x/y:neighbor_unavailable","feature://depot-d/x/y:external"]'
[[ "$problems" == "$expected" ]] || fail "check-links avec dépôts voisins : $problems (attendu $expected)"
jq -e '[.[] | select(.problem == "unknown")][0].repo == "depot-b"' <<<"$links" >/dev/null \
  || fail "check-links : le dépôt de la fiche absente doit être nommé"
ka check-links | grep -q "fiche absente du dépôt depot-b" || fail "check-links texte : dépôt de la fiche absente non nommé"
ka check-links | grep -q "dépôt voisin depot-c déclaré mais illisible" || fail "check-links texte : dépôt absent non signalé"
if ka check-links --strict >/dev/null; then fail "--strict doit échouer sur une fiche voisine absente"; fi

# Le dépôt absent seul ne bloque jamais --strict.
rm "$tmp/a/.docs/features/front/fantome.md" "$tmp/a/.docs/features/front/brouillon.md"
ka check-links --strict >/dev/null || fail "un dépôt voisin absent ne doit pas faire échouer --strict"

# impacts depuis A : livrables de A et de B (qui cite la fiche en local).
imp="$(ka impacts --json feature://depot-b/crm/conditions)"
jq -e '.known == true and .type == "reference" and .status == "active" and .repo_available == true' <<<"$imp" >/dev/null \
  || fail "impacts : fiche voisine non résolue ($imp)"
got="$(jq -c '[.impacts[] | ((.repo // "local") + ":" + .feature + ":" + .relation)]' <<<"$imp")"
[[ "$got" == '["local:front/bandeau:applies","local:front/bandeau:proposes","depot-b:crm/export:applies"]' ]] \
  || fail "impacts depuis A : $got"
ka impacts feature://depot-b/crm/conditions | grep -q "^- \[depot-b\] crm/export" || fail "impacts texte : livrable voisin non étiqueté"

[[ ! -e "$tmp/marker" ]] || fail "un script du dépôt voisin a été exécuté"
# Le dépôt voisin n'a pas été écrit.
after_b="$(cd "$tmp/b" && /usr/bin/find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | xargs shasum)"
[[ "$before_b" == "$after_b" ]] || fail "le dépôt voisin a été modifié"
# B redevient un dépôt courant ordinaire pour la suite.
mv "$tmp/b/.ai/scripts/real-build-feature-index.sh" "$tmp/b/.ai/scripts/build-feature-index.sh"

# impacts depuis B, sur sa propre fiche : A est déclaré comme voisin de B.
imp="$(kb impacts --json feature://crm/conditions)"
got="$(jq -c '[.impacts[] | ((.repo // "local") + ":" + .feature + ":" + .relation)]' <<<"$imp")"
[[ "$got" == '["local:crm/export:applies","depot-a:front/bandeau:applies","depot-a:front/bandeau:proposes"]' ]] \
  || fail "impacts depuis B : $got"

# Deux noms pour le même checkout : chaque livrable voisin n'apparaît qu'une fois.
printf '    alias-b: ../b\n' >> "$tmp/a/.ai/config.yml"
got="$(ka impacts --json feature://alias-b/crm/conditions | jq -c '[.impacts[] | ((.repo // "local") + ":" + .feature + ":" + .relation)]')"
[[ "$got" == '["local:front/bandeau:applies","local:front/bandeau:proposes","depot-b:crm/export:applies"]' ]] \
  || fail "impacts avec alias d'un même dépôt : $got"
grep -v "alias-b" "$tmp/a/.ai/config.yml" > "$tmp/config.yml" && mv "$tmp/config.yml" "$tmp/a/.ai/config.yml"

# Dépôt déclaré mais absent : impacts le dit, sans erreur.
imp="$(ka impacts --json feature://depot-c/x/y)"
jq -e '.known == null and .repo_available == false and (.impacts | length) == 1' <<<"$imp" >/dev/null \
  || fail "impacts sur un dépôt absent : $imp"

# Nom de dépôt invalide : ignoré avec un avertissement.
printf '    "Mauvais Nom": ../b\n' >> "$tmp/a/.ai/config.yml"
ka check-links --json 2>"$tmp/err" >/dev/null || true
grep -q "nom invalide" "$tmp/err" || fail "nom de dépôt voisin invalide non signalé"
grep -v "Mauvais Nom" "$tmp/a/.ai/config.yml" > "$tmp/config.yml" && mv "$tmp/config.yml" "$tmp/a/.ai/config.yml"


# --- Mode strict du projet : --gate ------------------------------------------
_bk_feature "$tmp/a" front fantome active "Lien vers une fiche absente" "[]" \
  "external_refs:
  knowledge_applies: [feature://depot-b/crm/absente]" "Absente."
ka check-links --gate >/dev/null || fail "--gate sans réglage doit rester informatif"
mkdir -p "$tmp/a/.ai/project"
printf 'knowledge:\n  links_strict: true\n' > "$tmp/a/.ai/project/config.yml"
if ka check-links --gate >/dev/null; then fail "--gate avec links_strict: true doit échouer"; fi
AI_CONTEXT_KNOWLEDGE_LINKS_STRICT=false ka check-links --gate >/dev/null \
  || fail "la variable AI_CONTEXT_KNOWLEDGE_LINKS_STRICT doit primer sur la configuration"

# --- Rappel par chemin --with-docs : une ligne par règle liée ---------------
cp "$repo_root/.ai/scripts/features-for-path.sh" "$tmp/a/.ai/scripts/"
(cd "$tmp/a" && bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1)
ffp="$(cd "$tmp/a" && bash .ai/scripts/features-for-path.sh --with-docs src/front/bandeau/x.ts 2>/dev/null)"
grep -qx "règle appliquée : feature://depot-b/crm/conditions" <<<"$ffp" || fail "--with-docs : ligne « règle appliquée » absente ($ffp)"
grep -qx "changement de règle proposé : feature://depot-b/crm/conditions" <<<"$ffp" || fail "--with-docs : ligne « changement de règle proposé » absente"
plain="$(cd "$tmp/a" && bash .ai/scripts/features-for-path.sh src/front/bandeau/x.ts 2>/dev/null)"
if grep -q "règle appliquée" <<<"$plain"; then fail "sans --with-docs, aucune ligne de règle n'est attendue"; fi
(cd "$tmp/b" && cp "$repo_root/.ai/scripts/features-for-path.sh" .ai/scripts/ && bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1)
nolink="$(cd "$tmp/b" && bash .ai/scripts/features-for-path.sh --with-docs src/crm/conditions/x.ts 2>/dev/null)"
if grep -q "règle appliquée\|changement de règle" <<<"$nolink"; then fail "fiche sans lien : aucune ligne de règle attendue"; fi

# --- check-features : forme invalide signalée, jamais bloquante --------------
cp "$repo_root/.ai/scripts/check-features.sh" "$tmp/b/.ai/scripts/"
for id in conditions brouillon export formes; do mkdir -p "$tmp/b/src/crm/$id" && : > "$tmp/b/src/crm/$id/x.ts"; done
_bk_feature "$tmp/b" crm formes active "Formes de liens invalides" "[]" \
  "external_refs:
  knowledge_applies: [feature://Crm/Majuscule, https://wiki/regle, knowledge://seul]
  knowledge_proposes:
    sous: objet" "Formes."
cf_rc=0
cf="$(cd "$tmp/b" && bash .ai/scripts/check-features.sh --no-write 2>&1)" || cf_rc=$?
[[ "$cf_rc" -eq 0 ]] || fail "check-features : une forme de lien invalide ne doit pas bloquer ($cf)"
grep -q "external_refs.knowledge_proposes : liste de liens attendue (object trouvé)" <<<"$cf" || fail "check-features : objet non signalé ($cf)"
grep -q "« https://wiki/regle » n'est pas un lien de règle" <<<"$cf" || fail "check-features : schéma étranger non signalé"
grep -q "lien « knowledge://seul » mal formé" <<<"$cf" || fail "check-features : lien du hub mal formé non signalé"
grep -q "lien feature mal formé « feature://Crm/Majuscule »" <<<"$cf" || fail "check-features : lien feature mal formé non signalé"
# Hub indisponible : l'avertissement de forme ne dépend ni du hub ni des voisins.
cf="$(cd "$tmp/b" && AI_CONTEXT_KNOWLEDGE_HUB="$tmp/hub-absent" bash .ai/scripts/check-features.sh --no-write 2>&1)" \
  || fail "check-features doit rester non bloquant sans hub"
grep -q "lien feature mal formé « feature://Crm/Majuscule »" <<<"$cf" || fail "check-features sans hub : lien mal formé non signalé"
rm "$tmp/b/.docs/features/crm/formes.md"
cf="$(cd "$tmp/b" && bash .ai/scripts/check-features.sh --no-write 2>&1)" || fail "check-features doit passer sans forme invalide"
if grep -q "mal formé\|liste de liens attendue" <<<"$cf"; then fail "check-features : avertissement inattendu sur des liens valides"; fi

echo "✅ test-knowledge-neighbor-repos PASS"
