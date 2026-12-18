#!/bin/bash
# test-knowledge-neighbor-repos.sh — workflow/knowledge-business-rule-links.
#
# Liens vers une fiche d'un autre dépôt (feature://<dépôt>/<scope>/<id>) :
# chaque poste indique le chemin des dépôts voisins dans .ai/neighbors.local
# (non versionné) ou AI_CONTEXT_NEIGHBOR_REPOS, prioritaire. Dépôt indiqué et
# présent, la fiche est vérifiée par check-links et impacts liste les livrables
# des deux dépôts ; dépôt sans chemin (external) ou illisible
# (neighbor_unavailable) : informatif, mais toujours bloquant en mode strict.
# Ligne non reconnue ou clé neighbor_repos restée dans la configuration
# versionnée : erreur. Le dépôt voisin n'est jamais exécuté ni écrit.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-neighbors.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"
unset AI_CONTEXT_NEIGHBOR_REPOS AI_CONTEXT_KNOWLEDGE_LINKS_STRICT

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

# --- Sans chemin de dépôt voisin --------------------------------------------
links="$(ka check-links --json)"
[[ "$(jq '[.[] | select(.problem == "external")] | length' <<<"$links")" -eq 6 ]] \
  || fail "sans liste, chaque lien d'un autre dépôt doit rester external ($links)"
ka check-links >/dev/null || fail "sans liste, hors mode strict : code 0 attendu"
ka check-links --gate >/dev/null || fail "sans liste, --gate sans réglage doit rester informatif"
if ka check-links --strict >/dev/null; then fail "sans liste, external doit faire échouer --strict"; fi
if AI_CONTEXT_KNOWLEDGE_LINKS_STRICT=true ka check-links --gate >/dev/null; then
  fail "sans liste, external doit faire échouer --gate en mode strict"
fi
imp="$(ka impacts --json feature://depot-b/crm/conditions)"
jq -e '.known == null and .repo == "depot-b" and .repo_available == null and (.impacts | length) == 2' <<<"$imp" >/dev/null \
  || fail "sans liste, impacts ne doit voir que les liens du dépôt courant ($imp)"

# --- Chemins indiqués : B présent, C absent, D sans chemin -------------------
printf '# poste de test\n\ndepot-b=../b\r\ndepot-c=../absent\n' > "$tmp/a/.ai/neighbors.local"
printf 'depot-a=%s' "$tmp/a" > "$tmp/b/.ai/neighbors.local"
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
ka check-links | grep "fiche absente du dépôt depot-b" >/dev/null || fail "check-links texte : dépôt de la fiche absente non nommé"
ka check-links | grep "dépôt voisin depot-c illisible sur ce poste : indiquer le chemin de depot-c dans .ai/neighbors.local ou AI_CONTEXT_NEIGHBOR_REPOS" >/dev/null \
  || fail "check-links texte : dépôt absent non signalé"
ka check-links | grep "indiquer le chemin de depot-d dans .ai/neighbors.local ou AI_CONTEXT_NEIGHBOR_REPOS" >/dev/null \
  || fail "check-links texte : dépôt sans chemin, geste attendu absent"
if ka check-links --strict >/dev/null; then fail "--strict doit échouer sur une fiche voisine absente"; fi

# Un dépôt illisible ou hors liste suffit à faire échouer le mode strict ;
# hors mode strict, tout reste informatif.
rm "$tmp/a/.docs/features/front/fantome.md" "$tmp/a/.docs/features/front/brouillon.md"
cp "$tmp/a/.docs/features/front/ailleurs.md" "$tmp/ailleurs.md"
for cas in "depot-c:neighbor_unavailable" "depot-d:external"; do
  sed "s|knowledge_applies: .*|knowledge_applies: [feature://${cas%:*}/x/y]|" "$tmp/ailleurs.md" \
    > "$tmp/a/.docs/features/front/ailleurs.md"
  got="$(ka check-links --json | jq -c '[.[] | .problem]')"
  [[ "$got" == "[\"${cas#*:}\"]" ]] || fail "problème attendu ${cas#*:} seul : $got"
  if ka check-links --strict >/dev/null; then fail "${cas#*:} doit faire échouer --strict"; fi
  if AI_CONTEXT_KNOWLEDGE_LINKS_STRICT=true ka check-links --gate >/dev/null; then
    fail "${cas#*:} doit faire échouer --gate strict"
  fi
  ka check-links >/dev/null || fail "${cas#*:} hors mode strict doit rester informatif"
  ka check-links --gate >/dev/null || fail "${cas#*:} avec --gate sans réglage doit rester informatif"
done
cp "$tmp/ailleurs.md" "$tmp/a/.docs/features/front/ailleurs.md"

# impacts depuis A : livrables de A et de B (qui cite la fiche en local).
imp="$(ka impacts --json feature://depot-b/crm/conditions)"
jq -e '.known == true and .type == "reference" and .status == "active" and .repo_available == true' <<<"$imp" >/dev/null \
  || fail "impacts : fiche voisine non résolue ($imp)"
got="$(jq -c '[.impacts[] | ((.repo // "local") + ":" + .feature + ":" + .relation)]' <<<"$imp")"
[[ "$got" == '["local:front/bandeau:applies","local:front/bandeau:proposes","depot-b:crm/export:applies"]' ]] \
  || fail "impacts depuis A : $got"
ka impacts feature://depot-b/crm/conditions | grep "^- \[depot-b\] crm/export" >/dev/null || fail "impacts texte : livrable voisin non étiqueté"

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
cp "$tmp/a/.ai/neighbors.local" "$tmp/neighbors.local"
printf 'alias-b=../b\n' >> "$tmp/a/.ai/neighbors.local"
got="$(ka impacts --json feature://alias-b/crm/conditions | jq -c '[.impacts[] | ((.repo // "local") + ":" + .feature + ":" + .relation)]')"
[[ "$got" == '["local:front/bandeau:applies","local:front/bandeau:proposes","depot-b:crm/export:applies"]' ]] \
  || fail "impacts avec alias d'un même dépôt : $got"
cp "$tmp/neighbors.local" "$tmp/a/.ai/neighbors.local"

# Dépôt déclaré mais absent : impacts le dit, sans erreur.
imp="$(ka impacts --json feature://depot-c/x/y)"
jq -e '.known == null and .repo_available == false and (.impacts | length) == 1' <<<"$imp" >/dev/null \
  || fail "impacts sur un dépôt absent : $imp"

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

# Liens tous valides vers B : --gate strict passe avec le chemin, échoue sans.
mv "$tmp/a/.docs/features/front/fantome.md" "$tmp/a/.docs/features/front/ailleurs.md" "$tmp/"
ka check-links --gate >/dev/null || fail "voisin présent et liens valides : --gate doit réussir"
rm "$tmp/a/.ai/neighbors.local"
got="$(ka check-links --json | jq -c '[.[] | .problem] | unique')"
[[ "$got" == '["external"]' ]] || fail "sans fichier local : $got"
if ka check-links --gate >/dev/null; then fail "chemin absent : --gate strict doit échouer"; fi

# --- Variable d'environnement : prioritaire sur le fichier -------------------
AI_CONTEXT_NEIGHBOR_REPOS="depot-b=../b;" ka check-links --gate >/dev/null \
  || fail "la variable seule doit suffire à vérifier les liens"
cp "$tmp/neighbors.local" "$tmp/a/.ai/neighbors.local"
if AI_CONTEXT_NEIGHBOR_REPOS="depot-b=../absent" ka check-links --gate >/dev/null; then
  fail "la variable doit primer sur le fichier local"
fi
if AI_CONTEXT_NEIGHBOR_REPOS="" ka check-links --gate >/dev/null; then
  fail "variable définie mais vide : aucun voisin, le fichier n'est pas relu"
fi
# La variable ne vaut que pour le dépôt courant : le voisin garde son fichier.
got="$(AI_CONTEXT_NEIGHBOR_REPOS="depot-b=$tmp/b" ka impacts --json feature://depot-b/crm/conditions | jq -c '.impacts | length')"
[[ "$got" == "3" ]] || fail "impacts avec la variable : $got livrables"
printf 'illisible\n' > "$tmp/a/.ai/neighbors.local"
AI_CONTEXT_NEIGHBOR_REPOS="depot-b=../b" ka check-links --gate >/dev/null \
  || fail "variable définie : le fichier local ne doit pas être lu"

# --- Liste blanche : toute autre ligne ou paire est une erreur ---------------
refused() {
  local label="$1" mode="$2"
  if ka check-links --json 2>"$tmp/err" >/dev/null; then fail "$label : check-links doit échouer"; fi
  grep -q "$mode" "$tmp/err" || fail "$label : message « $mode » absent ($(cat "$tmp/err"))"
  grep -q "neighbor_repos_unreadable" "$tmp/err" || fail "$label : erreur JSON absente"
  if ka check-links --gate >/dev/null 2>&1; then fail "$label : --gate doit échouer"; fi
  if ka impacts feature://depot-b/crm/conditions >/dev/null 2>&1; then fail "$label : impacts doit échouer"; fi
}
while IFS= read -r line; do
  line="${line//\{SP\}/ }"
  printf 'depot-b=../b\n%s\n' "$line" > "$tmp/a/.ai/neighbors.local"
  refused "ligne « $line »" "neighbors.local"
  export AI_CONTEXT_NEIGHBOR_REPOS="depot-b=../b;$line"
  refused "paire « $line »" "AI_CONTEXT_NEIGHBOR_REPOS"
  unset AI_CONTEXT_NEIGHBOR_REPOS
done <<'LINES'
depot-c ../absent
depot-c: ../absent
depot-c=
=../absent
depot-c=../a=b
depot-c="../absent"
depot-c='../absent'
depot-c = ../absent
depot-c= ../absent
depot-c=../absent{SP}
 depot-c=../absent
Mauvais Nom=../absent
Depot-C=../absent
depot-b=../absent
LINES
rm "$tmp/a/.ai/neighbors.local"
mkdir "$tmp/a/.ai/neighbors.local"
refused "dossier à la place du fichier" "fichier illisible"
rmdir "$tmp/a/.ai/neighbors.local"
cp "$tmp/neighbors.local" "$tmp/a/.ai/neighbors.local"

# --- Clé restée dans la configuration versionnée : refusée --------------------
cp "$tmp/a/.ai/config.yml" "$tmp/config.yml"
for file in .ai/config.yml .ai/project/config.yml; do
  cp "$tmp/a/$file" "$tmp/saved.yml"
  while IFS= read -r config; do
    printf '%s\n' "${config//@@/$'\n'}" >> "$tmp/a/$file"
    if ka check-links 2>"$tmp/err" >/dev/null; then fail "$file « $config » : check-links doit échouer"; fi
    grep -q "$file : la clé neighbor_repos n'est plus lue ; déplacer chaque voisin dans .ai/neighbors.local" "$tmp/err" \
      || fail "$file « $config » : message de déplacement absent ($(cat "$tmp/err"))"
    if ka impacts feature://depot-b/crm/conditions >/dev/null 2>&1; then fail "$file « $config » : impacts doit échouer"; fi
    if ka impacts knowledge://crm/regle >/dev/null 2>&1; then fail "$file « $config » : impacts d'une règle du hub doit échouer"; fi
    cp "$tmp/saved.yml" "$tmp/a/$file"
  done <<'KEYS'
knowledge:@@  neighbor_repos:@@    depot-b: ../b
knowledge:@@  neighbor_repos: {}
knowledge:@@  "neighbor_repos":@@    depot-b: ../b
knowledge: {neighbor_repos: {depot-b: ../b}}
KEYS
done
printf '# neighbor_repos: déplacé dans .ai/neighbors.local\n' >> "$tmp/a/.ai/config.yml"
ka check-links >/dev/null || fail "un commentaire qui nomme la clé ne doit pas bloquer"
cp "$tmp/config.yml" "$tmp/a/.ai/config.yml"

# Liste illisible chez le voisin : signalée, ses voisins ignorés, sans échec.
printf 'illisible\n' > "$tmp/b/.ai/neighbors.local"
imp="$(ka impacts --json feature://depot-b/crm/conditions 2>"$tmp/err")" || fail "voisin à liste illisible : impacts doit réussir"
grep -q "neighbors.local : entrée 1 refusée" "$tmp/err" || fail "voisin à liste illisible non signalé"
rm "$tmp/b/.ai/neighbors.local"
ka impacts --json feature://depot-b/crm/conditions 2>"$tmp/err" >/dev/null || fail "voisin sans fichier : impacts doit réussir"
[[ ! -s "$tmp/err" ]] || fail "voisin sans fichier : aucun message attendu ($(cat "$tmp/err"))"
mv "$tmp/fantome.md" "$tmp/ailleurs.md" "$tmp/a/.docs/features/front/"
grep -qx "neighbors.local" "$repo_root/.ai/.gitignore" && grep -qx "neighbors.local" "$repo_root/template/.ai/.gitignore" \
  || fail ".ai/neighbors.local doit être ignoré par Git (dépôt et modèle)"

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
# Les lignes de règles comptent dans le budget : au-delà, un marqueur.
many="$(for i in $(seq 1 60); do printf 'feature://depot-b/crm/regle-%02d, ' "$i"; done)"
_bk_feature "$tmp/a" front nombreux active "Beaucoup de liens" "[]" \
  "external_refs:
  knowledge_applies: [${many%, }]" "Beaucoup."
(cd "$tmp/a" && bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1)
small="$(cd "$tmp/a" && AI_CONTEXT_FEATURE_DOC_MAX_CHARS=1200 bash .ai/scripts/features-for-path.sh --with-docs src/front/nombreux/x.ts 2>/dev/null)"
grep -q "règle(s) liée(s) non affichée(s) par budget" <<<"$small" || fail "--with-docs : marqueur de règles non affichées absent"
# Sortie bornée complète : introduction, fiches, rappels et note comprises.
ctx_len="$(awk '/^Contexte feature injecté/{p=1} p; /^Note : contexte tronqué/{p=0}' <<<"$small" | wc -c | tr -d ' ')"
[[ "$((ctx_len + 1))" -le 1200 ]] || fail "--with-docs : contexte injecté de $((ctx_len + 1)) octets pour une limite de 1200"

# --- check-features : forme invalide signalée, jamais bloquante --------------
cp "$repo_root/.ai/scripts/check-features.sh" "$tmp/b/.ai/scripts/"
for id in conditions brouillon export formes; do mkdir -p "$tmp/b/src/crm/$id" && : > "$tmp/b/src/crm/$id/x.ts"; done
_bk_feature "$tmp/b" crm formes active "Formes de liens invalides" "[]" \
  "external_refs:
  knowledge_applies: [feature://Crm/Majuscule, https://wiki/regle, knowledge://seul]
  knowledge_proposes:
    sous: objet
  knowledge_not_copy: [feature://Crm/Exception]" "Formes."
cf_rc=0
cf="$(cd "$tmp/b" && bash .ai/scripts/check-features.sh --no-write 2>&1)" || cf_rc=$?
[[ "$cf_rc" -eq 0 ]] || fail "check-features : une forme de lien invalide ne doit pas bloquer ($cf)"
grep -q "external_refs.knowledge_proposes : liste de liens attendue (object trouvé)" <<<"$cf" || fail "check-features : objet non signalé ($cf)"
grep -q "« https://wiki/regle » n'est pas un lien de règle" <<<"$cf" || fail "check-features : schéma étranger non signalé"
grep -q "lien « knowledge://seul » mal formé" <<<"$cf" || fail "check-features : lien du hub mal formé non signalé"
grep -q "lien feature mal formé « feature://Crm/Majuscule »" <<<"$cf" || fail "check-features : lien feature mal formé non signalé"
grep -q "external_refs.knowledge_not_copy : lien feature mal formé « feature://Crm/Exception »" <<<"$cf" \
  || fail "check-features : exception pas une copie mal formée non signalée"
# Hub indisponible : l'avertissement de forme ne dépend ni du hub ni des voisins.
cf="$(cd "$tmp/b" && AI_CONTEXT_KNOWLEDGE_HUB="$tmp/hub-absent" bash .ai/scripts/check-features.sh --no-write 2>&1)" \
  || fail "check-features doit rester non bloquant sans hub"
grep -q "lien feature mal formé « feature://Crm/Majuscule »" <<<"$cf" || fail "check-features sans hub : lien mal formé non signalé"
rm "$tmp/b/.docs/features/crm/formes.md"
cf="$(cd "$tmp/b" && bash .ai/scripts/check-features.sh --no-write 2>&1)" || fail "check-features doit passer sans forme invalide"
if grep -q "mal formé\|liste de liens attendue" <<<"$cf"; then fail "check-features : avertissement inattendu sur des liens valides"; fi

echo "✅ test-knowledge-neighbor-repos PASS"
