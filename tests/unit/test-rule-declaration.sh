#!/bin/bash
# test-rule-declaration.sh — workflow/rangement-regles-metier-et-decisions.
#
# Une fiche de type feature répond sur ses règles métier (external_refs :
# knowledge_applies, knowledge_proposes ou knowledge_none) quand elle est créée
# et quand elle est close, jamais sur une simple retouche ; les liens des fiches
# du changement existent. Couvre les huit critères de la fiche :
#   1. fiche créée sans déclaration : refusée (contrôle, commit, fin de tour) ;
#   2. même fiche avec « aucune règle métier » : acceptée ;
#   3. fiche existante retouchée sans déclaration : acceptée ;
#   4. clôture sans déclaration : refusée ;
#   5. lien vers une référence absente ou mal formé : refusé ;
#   6. la reprise lit la dernière entrée du journal, plus le journal entier ;
#   7. aucune fiche existante bloquée (jeu de fiches héritées) ;
#   8. les tests cités par la fiche restent verts (suite complète).
# Constats de la revue du lot : lot indexé (la version de travail ne masque pas
# l'index), erreur du contrôle (jamais une autorisation silencieuse), lien vers
# le hub (la fiche citée doit exister).
# S'y ajoutent : proposition vers une référence à créer dans un dépôt déclaré,
# fiches hors gestion de version (baseline), fusion et interrupteur de dépôt.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-rule-declaration.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"
unset AI_CONTEXT_NEIGHBOR_REPOS AI_CONTEXT_KNOWLEDGE_LINKS_STRICT AI_CONTEXT_KNOWLEDGE_RULE_DECLARATION \
  AI_CONTEXT_FEATURES_VCS_TRACKED AIC_DOC_GATE

fail() {
  echo "✗ $*" >&2
  exit 1
}

# shellcheck source=../fixtures/business-knowledge-corpus.sh
. "$repo_root/tests/fixtures/business-knowledge-corpus.sh"

make_repo() {
  local dir="$1" pid="$2"
  mkdir -p "$dir/.ai/scripts" "$dir/.ai/schema"
  cp "$repo_root"/.ai/scripts/*.sh "$dir/.ai/scripts/"
  cp "$repo_root/.ai/schema/feature.schema.json" "$repo_root/.ai/schema/knowledge.schema.json" "$dir/.ai/schema/"
  printf 'docs_root: ".docs"\nproject_id: "%s"\n' "$pid" > "$dir/.ai/config.yml"
  (cd "$dir" && git init -q && git config user.email t@example.test && git config user.name t \
    && git config commit.gpgsign false)
}

# feat <dépôt> <scope> <id> <statut> <refs> [type] : fiche, et le dossier que touches: couvre.
feat() {
  local dir="$1" scope="$2" id="$3" fstatus="$4" refs="$5" ftype="${6:-feature}"
  _bk_feature "$dir" "$scope" "$id" "$fstatus" "Fiche $id" "[]" "$refs" "Corps de $id." "$ftype"
  mkdir -p "$dir/src/$scope/$id"
  : > "$dir/src/$scope/$id/x.ts"
}

decl() { (cd "$1" && shift && bash .ai/scripts/knowledge.sh check-links --declaration "$@" 2>&1); }
rc_of() { local rc=0; "$@" >/dev/null 2>&1 || rc=$?; echo "$rc"; }
commit_msg_rc() {
  local dir="$1" rc=0
  printf 'docs: essai\n' > "$tmp/msg"
  (cd "$dir" && bash .ai/scripts/check-commit-features.sh "$tmp/msg" >"$tmp/commit.out" 2>&1) || rc=$?
  echo "$rc"
}
stop_blocks() {
  (cd "$1" && printf '{}' | bash .ai/scripts/stop-doc-gate.sh 2>/dev/null) | grep -q '"decision":"block"'
}

# ─── Jeu de fiches héritées (critère 7) ─────────────────────────────────────
g="$tmp/g"
make_repo "$g" depot-g
feat "$g" crm ancienne active "external_refs: {}"
feat "$g" crm close done "external_refs: {}"
feat "$g" crm lien-casse active "external_refs:
  knowledge_applies: [feature://Bad/Majuscule]"
feat "$g" reference regle-a active "external_refs: {}" reference
(cd "$g" && git add -A && git commit -qm "etat herite")

[[ "$(rc_of decl "$g" --created --changed)" -eq 0 ]] || fail "critère 7 : un dépôt sans changement ne doit rien refuser"
[[ "$(rc_of bash -c "cd '$g' && bash .ai/scripts/check-features.sh --no-write")" -eq 0 ]] \
  || fail "critère 7 : check-features doit rester vert sur le jeu hérité"
[[ "$(rc_of bash -c "cd '$g' && bash .ai/scripts/knowledge.sh check-links --gate")" -eq 0 ]] \
  || fail "critère 7 : check-links --gate doit rester informatif sur le jeu hérité"
if stop_blocks "$g"; then fail "critère 7 : le contrôle de fin de tour bloque un dépôt sans changement"; fi

# ─── Critère 3 : retouche sans déclaration ─────────────────────────────────
printf '\nUne ligne de trace.\n' >> "$g/.docs/features/crm/ancienne.md"
out="$(decl "$g" --created --changed)" || fail "critère 3 : une retouche sans déclaration est refusée ($out)"
grep -q "RULE_DECLARATION: ok" <<<"$out" || fail "critère 3 : verdict ok attendu ($out)"
(cd "$g" && git add .docs/features/crm/ancienne.md)
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "critère 3 : le commit d'une retouche est refusé ($(cat "$tmp/commit.out"))"
if stop_blocks "$g"; then fail "critère 3 : la fin de tour bloque une retouche"; fi

# ─── Critère 5 : lien cassé sur une fiche retouchée (jamais sur le reste) ───
printf '\nTrace.\n' >> "$g/.docs/features/crm/lien-casse.md"
out="$(decl "$g" --changed || true)"
grep -q "lien mal formé" <<<"$out" || fail "critère 5 : lien mal formé non signalé ($out)"
[[ "$(rc_of decl "$g" --changed)" -eq 1 ]] || fail "critère 5 : un lien mal formé doit bloquer sur une fiche retouchée"
(cd "$g" && git checkout -q -- .docs/features/crm/lien-casse.md)
[[ "$(rc_of decl "$g" --changed)" -eq 0 ]] || fail "critère 7 : un lien mal formé hérité ne doit pas bloquer hors du changement"

# ─── Critère 1 : fiche créée sans déclaration ──────────────────────────────
feat "$g" crm neuve draft "external_refs:
  knowledge_none: \"\""
out="$(decl "$g" --created --changed || true)"
[[ "$(rc_of decl "$g" --created --changed)" -eq 1 ]] || fail "critère 1 : fiche créée sans réponse acceptée ($out)"
for word in knowledge_applies knowledge_proposes knowledge_none; do
  grep -q "$word" <<<"$out" || fail "critère 1 : le message ne nomme pas $word ($out)"
done
(cd "$g" && git add -A .docs/features/crm/neuve.md .docs/features/crm/ancienne.md)
[[ "$(commit_msg_rc "$g")" -eq 1 ]] || fail "critère 1 : le commit d'une fiche sans réponse est accepté"
grep -q "knowledge_none" "$tmp/commit.out" || fail "critère 1 : le commit ne nomme pas les trois réponses ($(cat "$tmp/commit.out"))"
stop_blocks "$g" || fail "critère 1 : la fin de tour ne bloque pas une fiche créée sans réponse"
# Fiche écrite sans gabarit : clé absente.
rm -f "$g/.docs/features/crm/neuve.md"
(cd "$g" && git rm -q --cached -f .docs/features/crm/neuve.md 2>/dev/null || true)
feat "$g" crm neuve draft "external_refs: {}"
[[ "$(rc_of decl "$g" --created --changed)" -eq 1 ]] || fail "critère 1 : fiche créée sans clé acceptée"

# ─── Critère 2 : « aucune règle métier », liens, contradiction ─────────────
feat "$g" crm neuve draft "external_refs:
  knowledge_none: \"fiche d'outil, aucune règle métier\""
(cd "$g" && git add -A .docs/features/crm/neuve.md)
out="$(decl "$g" --created --changed)" || fail "critère 2 : knowledge_none refusé ($out)"
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "critère 2 : commit avec knowledge_none refusé ($(cat "$tmp/commit.out"))"
if stop_blocks "$g"; then fail "critère 2 : fin de tour bloquée malgré knowledge_none"; fi
feat "$g" crm neuve draft "external_refs:
  knowledge_applies: [feature://reference/regle-a]"
[[ "$(rc_of decl "$g" --created --changed)" -eq 0 ]] || fail "critère 2 : knowledge_applies vers une référence existante refusé"
feat "$g" crm neuve draft "external_refs:
  knowledge_none: \"aucune règle\"
  knowledge_applies: [feature://reference/regle-a]"
out="$(decl "$g" --created --changed || true)"
grep -q "en même temps" <<<"$out" || fail "critère 2 : la combinaison knowledge_none et lien n'est pas refusée ($out)"
# Sans yq, la valeur reste lue : motif entre guillemets, avec « : » et « # ».
feat "$g" crm neuve draft "external_refs:
  knowledge_none: \"motif : détail # suite\""
[[ "$(rc_of decl "$g" --created --changed)" -eq 0 ]] || fail "critère 2 : motif avec « : » et « # » refusé"
# Réponse laissée vide sur une fiche déjà versionnée (copiée du gabarit) : refusée même hors création.
(cd "$g" && git add -A .docs/features/crm/neuve.md && git commit -qm "neuve")
feat "$g" crm neuve draft "external_refs:
  knowledge_none: \"\""
[[ "$(rc_of decl "$g" --changed)" -eq 1 ]] || fail "gabarit non répondu : une fiche modifiée dont la réponse est restée vide doit être refusée"
(cd "$g" && git checkout -q -- .docs/features/crm/neuve.md)

# ─── Critère 4 : clôture ───────────────────────────────────────────────────
[[ "$(rc_of decl "$g" crm/ancienne)" -eq 1 ]] || fail "critère 4 : clôture sans déclaration acceptée"
out="$(decl "$g" crm/ancienne || true)"
grep -q "knowledge_none" <<<"$out" || fail "critère 4 : le message de clôture ne nomme pas les trois réponses"
[[ "$(rc_of decl "$g" crm/close)" -eq 1 ]] || fail "critère 4 : une fiche déjà done sans déclaration doit être refusée à sa clôture explicite"
[[ "$(rc_of decl "$g" reference/regle-a)" -eq 0 ]] || fail "une fiche reference n'a pas à déclarer"
[[ "$(rc_of decl "$g" crm/inexistante)" -ne 0 ]] || fail "une fiche absente de l'index doit être refusée"
feat "$g" crm ancienne active "external_refs:
  knowledge_none: \"outil, aucune règle métier\""
[[ "$(rc_of decl "$g" crm/ancienne)" -eq 0 ]] || fail "critère 4 : clôture avec knowledge_none refusée"
# Interrupteur de dépôt et variable d'environnement.
feat "$g" crm ancienne active "external_refs: {}"
mkdir -p "$g/.ai/project"
printf 'knowledge:\n  rule_declaration: off\n' > "$g/.ai/project/config.yml"
[[ "$(rc_of decl "$g" crm/ancienne)" -eq 0 ]] || fail "knowledge.rule_declaration: off ne dispense pas le dépôt"
rm -f "$g/.ai/project/config.yml"
[[ "$(rc_of decl "$g" crm/ancienne)" -eq 1 ]] || fail "sans interrupteur, la déclaration est exigée par défaut"
[[ "$(rc_of bash -c "cd '$g' && AI_CONTEXT_KNOWLEDGE_RULE_DECLARATION=off bash .ai/scripts/knowledge.sh check-links --declaration crm/ancienne")" -eq 0 ]] \
  || fail "AI_CONTEXT_KNOWLEDGE_RULE_DECLARATION=off ne dispense pas le dépôt"

# ─── Critère 5 : référence absente ─────────────────────────────────────────
feat "$g" crm ancienne active "external_refs:
  knowledge_applies: [feature://reference/absente]"
out="$(decl "$g" crm/ancienne || true)"
grep -q "référence absente" <<<"$out" || fail "critère 5 : référence absente non signalée ($out)"
[[ "$(rc_of decl "$g" crm/ancienne)" -eq 1 ]] || fail "critère 5 : un lien vers une référence absente doit bloquer"
(cd "$g" && git checkout -q -- .docs/features/crm/ancienne.md)

# ─── Lot indexé : la version de travail ne doit pas masquer l'index ────────
(cd "$g" && git reset -q && git checkout -q -- . && git clean -qfd -- .docs src)
feat "$g" crm partielle draft "external_refs: {}"
(cd "$g" && git add -A .docs/features/crm/partielle.md)
feat "$g" crm partielle draft "external_refs:
  knowledge_none: \"corrigée après l'indexation\""
[[ "$(commit_msg_rc "$g")" -eq 1 ]] || fail "revue : une fiche indexée sans déclaration, corrigée seulement dans la version de travail, est acceptée"
grep -q "version de travail différente" "$tmp/commit.out" || fail "revue : message de fiche partiellement indexée attendu ($(cat "$tmp/commit.out"))"
(cd "$g" && git add -A .docs/features/crm/partielle.md)
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "revue : fiche entièrement indexée avec sa déclaration refusée ($(cat "$tmp/commit.out"))"
# Une modification non indexée d'une autre fiche ne fait pas refuser le commit.
printf '\nTrace.\n' >> "$g/.docs/features/crm/ancienne.md"
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "revue : une retouche non indexée d'une autre fiche fait refuser le commit"
(cd "$g" && git checkout -q -- .docs/features/crm/ancienne.md && git reset -q && rm -f .docs/features/crm/partielle.md)

# ─── Erreur du contrôle : jamais une autorisation silencieuse ──────────────
cp "$g/.ai/config.yml" "$tmp/config.yml.bak"
printf 'neighbor_repos:\n  - x\n' >> "$g/.ai/config.yml"
feat "$g" crm erreur draft "external_refs:
  knowledge_none: \"aucune règle\""
(cd "$g" && git add -A .docs/features/crm/erreur.md)
[[ "$(commit_msg_rc "$g")" -eq 1 ]] || fail "revue : une erreur du contrôle autorise le commit en silence"
grep -q "impossible" "$tmp/commit.out" || fail "revue : l'erreur du contrôle n'est pas signalée ($(cat "$tmp/commit.out"))"
stop_blocks "$g" || fail "revue : la fin de tour autorise en silence une erreur du contrôle"
cp "$tmp/config.yml.bak" "$g/.ai/config.yml"
(cd "$g" && git reset -q && rm -f .docs/features/crm/erreur.md)
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "revue : sans fiche dans le lot, le contrôle ne doit rien refuser"

# ─── Lien vers le hub : la fiche citée doit exister ────────────────────────
_bk_rule "$g" crm regle-hub published verified "preuve" "Règle du hub" "Résumé du hub."
feat "$g" crm hub-ok draft "external_refs:
  knowledge_applies: [knowledge://crm/regle-hub]"
[[ "$(rc_of decl "$g" --created --changed)" -eq 0 ]] || fail "revue : lien knowledge:// vers une règle du hub existante refusé ($(decl "$g" --created --changed))"
feat "$g" crm hub-ok draft "external_refs:
  knowledge_applies: [knowledge://crm/absente-du-hub]"
out="$(decl "$g" --created --changed || true)"
[[ "$(rc_of decl "$g" --created --changed)" -eq 1 ]] || fail "revue : lien knowledge:// vers une règle absente du hub accepté ($out)"
feat "$g" crm hub-ok draft "external_refs:
  knowledge_applies: [knowledge://mal-forme]"
[[ "$(rc_of decl "$g" --created --changed)" -eq 1 ]] || fail "revue : lien knowledge:// mal formé accepté"
rm -f "$g/.docs/features/crm/hub-ok.md"

# ─── Fusion et rebase : aucun contrôle des fiches rejouées ─────────────────
feat "$g" crm rejouee draft "external_refs: {}"
(cd "$g" && git add -A .docs/features/crm/rejouee.md)
[[ "$(commit_msg_rc "$g")" -eq 1 ]] || fail "contrôle préalable : la fiche rejouée devrait être refusée hors fusion"
: > "$g/.git/MERGE_HEAD"
[[ "$(commit_msg_rc "$g")" -eq 0 ]] || fail "un commit de fusion ne doit pas être contrôlé"
rm -f "$g/.git/MERGE_HEAD"

# ─── Proposition vers une référence à créer dans un dépôt déclaré ──────────
make_repo "$tmp/a" depot-a
make_repo "$tmp/b" depot-b
feat "$tmp/b" crm conditions active "external_refs: {}" reference
feat "$tmp/a" front ticket draft "external_refs:
  knowledge_proposes: [feature://depot-b/reference/nouvelle]"
export AI_CONTEXT_NEIGHBOR_REPOS="depot-b=$tmp/b"
# Dépôt non déclaré : fiche absente d'un dépôt lisible, refusée.
[[ "$(rc_of decl "$tmp/a" --created --changed)" -eq 1 ]] || fail "proposition vers un dépôt non déclaré : référence absente acceptée"
mkdir -p "$tmp/a/.ai/project"
printf 'knowledge:\n  reference_repos:\n    - billetterie|depot-b|docs/regles\n' > "$tmp/a/.ai/project/config.yml"
out="$(decl "$tmp/a" --created --changed)" || fail "proposition vers un dépôt déclaré refusée ($out)"
grep -q "référence à créer dans le dépôt depot-b" <<<"$out" || fail "proposition acceptée sans message « à créer » ($out)"
out="$(decl "$tmp/a" front/ticket || true)"
[[ "$(rc_of decl "$tmp/a" front/ticket)" -eq 1 ]] || fail "clôture : la proposition vers une référence toujours absente doit bloquer"
grep -q "reste absente" <<<"$out" || fail "clôture : message « reste absente » attendu ($out)"
feat "$tmp/a" front ticket draft "external_refs:
  knowledge_applies: [feature://depot-b/reference/nouvelle]"
[[ "$(rc_of decl "$tmp/a" --created --changed)" -eq 1 ]] || fail "knowledge_applies vers une référence absente doit bloquer"
# Référence créée : la clôture passe.
feat "$tmp/b" reference nouvelle active "external_refs: {}" reference
feat "$tmp/a" front ticket draft "external_refs:
  knowledge_proposes: [feature://depot-b/reference/nouvelle]"
[[ "$(rc_of decl "$tmp/a" front/ticket)" -eq 0 ]] || fail "clôture : la proposition vers une référence créée est refusée"
# Dépôt voisin illisible sur le poste : informatif.
export AI_CONTEXT_NEIGHBOR_REPOS="depot-b=$tmp/absent"
feat "$tmp/a" front ticket draft "external_refs:
  knowledge_proposes: [feature://depot-b/reference/autre]"
[[ "$(rc_of decl "$tmp/a" front/ticket)" -eq 0 ]] || fail "un dépôt voisin illisible ne doit pas bloquer"
unset AI_CONTEXT_NEIGHBOR_REPOS

# ─── Fiches hors gestion de version : baseline ─────────────────────────────
o="$tmp/o"
make_repo "$o" depot-o
feat "$o" crm ancienne active "external_refs: {}"
printf '.docs/\n.ai/\nsrc/\n' >> "$o/.git/info/exclude"
export AI_CONTEXT_FEATURES_VCS_TRACKED=false
[[ "$(rc_of decl "$o" --created --changed)" -eq 0 ]] || fail "hors VCS sans baseline : aucun contrôle attendu"
(cd "$o" && bash .ai/scripts/docs-baseline.sh --write >/dev/null)
printf '\nTrace.\n' >> "$o/.docs/features/crm/ancienne.md"
[[ "$(rc_of decl "$o" --created --changed)" -eq 0 ]] || fail "hors VCS : une retouche ne doit pas exiger de déclaration"
feat "$o" crm neuve draft "external_refs: {}"
[[ "$(rc_of decl "$o" --created --changed)" -eq 1 ]] || fail "hors VCS : une fiche absente de la baseline sans déclaration doit être refusée"
feat "$o" crm neuve draft "external_refs:
  knowledge_none: \"aucune règle\""
[[ "$(rc_of decl "$o" --created --changed)" -eq 0 ]] || fail "hors VCS : fiche déclarée refusée"
unset AI_CONTEXT_FEATURES_VCS_TRACKED

# ─── Critère 6 : reprise bornée au dernier journal ─────────────────────────
for f in .ai/workflows/feature-resume.md template/.ai/workflows/feature-resume.md.jinja \
         .ai/workflows/feature-done.md template/.ai/workflows/feature-done.md.jinja; do
  if grep -E "worklog.*\*\*en entier\*\*|worklog.*en entier" "$repo_root/$f" >/dev/null; then
    fail "critère 6 : $f demande encore le journal en entier"
  fi
  grep -q "dernière entrée" "$repo_root/$f" || fail "critère 6 : $f ne borne pas la lecture à la dernière entrée"
done

# ─── Index et recherche : knowledge_none ne produit aucune ligne de règle ──
s="$tmp/s"
make_repo "$s" depot-s
cp "$repo_root/.ai/scripts/features-search.sh" "$s/.ai/scripts/" 2>/dev/null || true
feat "$s" crm relance-none active "external_refs:
  knowledge_none: \"aucune règle métier\""
feat "$s" crm relance-libre active "external_refs: {}"
(cd "$s" && bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1)
jq -e '.features[] | select(.id == "relance-none") | .external_refs.knowledge_none == "aucune règle métier"' "$s/.ai/.feature-index.json" >/dev/null \
  || fail "l'index doit porter knowledge_none tel quel"
res="$(cd "$s" && bash .ai/scripts/features-search.sh --json relance 2>/dev/null)"
jq -e 'all(.[]; has("rules") | not)' <<<"$res" >/dev/null || fail "knowledge_none ne doit produire aucun champ rules ($res)"
txt="$(cd "$s" && bash .ai/scripts/features-search.sh relance 2>/dev/null)"
if grep -q "règle" <<<"$txt"; then fail "knowledge_none ne doit produire aucune ligne de règle"; fi

echo "✅ test-rule-declaration PASS"
