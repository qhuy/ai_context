#!/bin/bash
# smoke-test.sh — Génère un projet de test et vérifie qu'il est cohérent.
#
# Usage : bash tests/smoke-test.sh
# Requiert : copier installé dans le PATH.

set -euo pipefail

# Ce test porte sur l'installation complète ; le noyau seul : tests/unit/test-noyau-et-modules.sh.
TOUS_MODULES='modules=["regles", "contrats", "procedures", "relectures", "inter-depots", "lots"]'

# Variables du cockpit AI Debate effacées : définies sur un poste (par exemple dans
# ~/.zshenv), elles priment sur la configuration du scaffold généré, et le cas
# « cockpit non configuré dans un scaffold neuf » échoue. Même convention que les
# tests unitaires test-debate-config.sh, test-aic-dev-probe.sh et test-aic-dev-debate-loop.sh.
unset AI_CONTEXT_DEBATE_COCKPIT AI_CONTEXT_DEBATE_CODEX_ARGS AI_CONTEXT_DEBATE_CLAUDE_ARGS

cd "$(dirname "$0")/.."
REPO="$PWD"
SRC="/tmp/ai-context-smoke-src-$$"
OUT="/tmp/ai-context-smoke-$$"

trap 'rm -rf "$SRC" "$OUT"' EXIT
# Une commande capturée qui échoue arrête le script sans rien afficher : nommer la ligne.
trap 'case $- in *e*) echo "  ✗ smoke-test arrêté ligne $LINENO : $BASH_COMMAND" >&2 ;; esac' ERR

echo "═══ smoke-test ═══"
echo "repo  = $REPO"
echo "src   = $SRC"
echo "out   = $OUT"

if ! command -v copier >/dev/null 2>&1; then
  echo "❌ copier introuvable. Installer : pip install --user copier" >&2
  exit 1
fi

rsync -a --delete \
  --exclude='.git' \
  --exclude='.ai/.feature-index.json' \
  --exclude='.ai/.feature-index.checked' \
  --exclude='.ai/.progress-history.jsonl' \
  --exclude='.ai/.session-edits.log' \
  --exclude='.ai/.session-edits.flushed' \
  "$REPO/" "$SRC/"

echo
# Les tests unitaires (tests/unit/*.sh) ne sont pas rejoués ici : la suite complète
# les joue, en parallèle, par `bash tests/run-unit-tests.sh` (quality.full_test_cmd,
# donc check-baseline-regression.sh ; CI ai-context-check et template-smoke-test ;
# aic-release.sh). Le smoke garde le rendu Copier de bout en bout.
echo "[0/28] tests unitaires : joués par la suite complète (tests/run-unit-tests.sh), pas ici"
echo

echo "[0t/28] self-check benchmark agent (plumbing, sans agent)"
bash tests/bench/run-bench.sh --self-check
echo

echo "[1/28] copier copy (profil par défaut)"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-project \
  "$SRC" "$OUT"

if [[ ! -f "$OUT/.ai/scripts/docs-search.sh" ]]; then
  echo "  ✗ docs-search.sh absent du projet rendu"
  exit 1
fi
set +e
(cd "$OUT" && bash .ai/scripts/docs-search.sh --json --stage other-docs --term smoke-terme-absent) \
  > "$OUT/docs-search-smoke.json"
docs_search_smoke_rc=$?
set -e
if [[ "$docs_search_smoke_rc" -ne 1 ]] \
   || ! jq -e '.status == "empty" and .truncated == false' "$OUT/docs-search-smoke.json" >/dev/null; then
  echo "  ✗ docs-search.sh rendu ne distingue pas une recherche complète vide"
  cat "$OUT/docs-search-smoke.json" 2>/dev/null || true
  exit 1
fi
rm -f "$OUT/docs-search-smoke.json"

echo
echo "[2/28] check-shims"
bash "$OUT/.ai/scripts/check-shims.sh"
if [[ ! -f "$OUT/.claude/output-styles/aic-restitution.md" ]]; then
  echo "  ✗ output style AIC Restitution absent du scaffold Claude par défaut"
  exit 1
fi
if [[ "$(jq -r '.outputStyle // empty' "$OUT/.claude/settings.json")" != "AIC Restitution" ]]; then
  echo "  ✗ .claude/settings.json n'active pas l'output style AIC Restitution"
  exit 1
fi
echo "  ✓ output style AIC Restitution présent, actif et aligné par check-shims"
if ! ( cd "$OUT" && bash .ai/scripts/check-skills-parity.sh ) >/dev/null 2>&1; then
  echo "  ✗ check-skills-parity échoue sur un scaffold sain (claude+codex par défaut)"
  exit 1
fi
echo "  ✓ check-skills-parity OK"
if [[ ! -f "$OUT/.ai/schema/feature.schema.json" ]]; then
  echo "  ✗ .ai/schema/feature.schema.json absent"
  exit 1
fi
echo "  ✓ schema feature présent"
if ! ( cd "$OUT" && bash .ai/scripts/doctor.sh ) >/dev/null 2>&1; then
  echo "  ✗ doctor.sh échoue sur un scaffold sain"
  exit 1
fi
echo "  ✓ doctor.sh OK"
if ! ( cd "$OUT" && bash .ai/scripts/pr-report.sh --help ) | grep "Usage:" >/dev/null; then
  echo "  ✗ pr-report.sh --help invalide"
  exit 1
fi
echo "  ✓ pr-report.sh --help OK"
if grep -q "mapfile" "$OUT/.ai/scripts/pr-report.sh"; then
  echo "  ✗ pr-report.sh utilise mapfile (incompatible Bash 3.2)"
  exit 1
fi
echo "  ✓ pr-report.sh compatible Bash 3.2 (sans mapfile)"
if [[ -e "$OUT/.ai/project" ]]; then
  echo "  ✗ .ai/project ne doit pas être généré par défaut"
  exit 1
fi
echo "  ✓ overlay projet absent par défaut"
if ! grep -F -q ".ai/project/index.md" "$OUT/.ai/index.md"; then
  echo "  ✗ .ai/index.md ne renvoie pas aux règles du projet"
  exit 1
fi
echo "  ✓ .ai/index.md renvoie aux règles du projet"
if [[ ! -f "$OUT/GLOSSARY.md" ]]; then
  echo "  ✗ GLOSSARY.md absent"
  exit 1
fi
if ! grep -q "GLOSSARY.md" "$OUT/.ai/index.md" "$OUT/README_AI_CONTEXT.md"; then
  echo "  ✗ GLOSSARY.md non lié depuis .ai/index.md ou README_AI_CONTEXT.md"
  exit 1
fi
echo "  ✓ GLOSSARY.md présent et lié"
if ! ( cd "$OUT" && bash .ai/scripts/review-delta.sh --help ) | grep "Review Delta" >/dev/null; then
  echo "  ✗ review-delta.sh --help invalide"
  exit 1
fi
echo "  ✓ review-delta.sh --help OK"
# pr-report.sh : format JSON valide + exclusions par défaut + --include-docs
(
  cd "$OUT"
  git init -q 2>/dev/null || true
  git config user.email "smoke@test"
  git config user.name "smoke"
  mkdir -p src
  echo "// initial" > src/sample.ts
  git add -A >/dev/null 2>&1
  git -c core.hooksPath=/dev/null commit -q -m "chore: init"  >/dev/null 2>&1 || true
  # Modifie un README (doc) + un fichier code
  echo "// changed" > src/sample.ts
  echo "doc change" >> README.md 2>/dev/null || echo "doc change" > README.md
  git add -A >/dev/null 2>&1
  git -c core.hooksPath=/dev/null commit -q -m "chore: changes" >/dev/null 2>&1 || true
)
report_json=$( cd "$OUT" && bash .ai/scripts/pr-report.sh --format=json --base=HEAD~1 --head=HEAD 2>&1 ) || true
if ! echo "$report_json" | jq -e '.base' >/dev/null 2>&1; then
  echo "  ✗ pr-report.sh --format=json ne produit pas de JSON valide"
  echo "$report_json"
  exit 1
fi
# README.md doit être exclu par défaut (docs_excluded > 0)
docs_count=$(echo "$report_json" | jq '.docs_excluded')
if [[ "$docs_count" -lt 1 ]]; then
  echo "  ✗ pr-report.sh n'exclut pas README.md par défaut"
  echo "$report_json"
  exit 1
fi
# --include-docs doit lever l'exclusion
report_inc=$( cd "$OUT" && bash .ai/scripts/pr-report.sh --format=json --include-docs --base=HEAD~1 --head=HEAD 2>&1 ) || true
inc_count=$(echo "$report_inc" | jq '.docs_excluded')
if [[ "$inc_count" -ne 0 ]]; then
  echo "  ✗ --include-docs n'inclut pas les docs (docs_excluded=$inc_count)"
  exit 1
fi
echo "  ✓ pr-report.sh format=json + exclusions par défaut + --include-docs OK"
# aic.sh init : diagnostic + activation hooks git idempotente (testé avant le rm -rf du .git ci-dessous)
init_out1=$( cd "$OUT" && bash .ai/scripts/aic.sh init 2>&1 )
if ! printf '%s' "$init_out1" | grep "core.hooksPath configuré sur .githooks" >/dev/null; then
  echo "  ✗ aic.sh init n'active pas core.hooksPath au premier passage"
  echo "$init_out1"
  exit 1
fi
init_out2=$( cd "$OUT" && bash .ai/scripts/aic.sh init 2>&1 )
if ! printf '%s' "$init_out2" | grep "core.hooksPath déjà configuré" >/dev/null; then
  echo "  ✗ aic.sh init n'est pas idempotent sur core.hooksPath"
  echo "$init_out2"
  exit 1
fi
if ! printf '%s' "$init_out2" | grep "Prochaine étape" >/dev/null; then
  echo "  ✗ aic.sh init n'affiche pas la prochaine étape"
  exit 1
fi
echo "  ✓ aic.sh init OK (diagnostic + hooks git idempotents + prochaine étape)"
rm -rf "$OUT/.git" "$OUT/README.md" "$OUT/src/sample.ts"
# Wrapper aic.sh : --help liste la surface canonique ; routage vers scripts.
aic_help=$( cd "$OUT" && bash .ai/scripts/aic.sh --help )
# Contrat v1.0 : l'aide classe chaque route en 4 niveaux (stable,
# stable-maintenance, deprecated, interne). Les 4 en-têtes doivent être présents.
for level in "── stable ──" "── stable-maintenance ──" "── deprecated ──" "── interne ──"; do
  if ! printf '%s' "$aic_help" | grep -F "$level" >/dev/null; then
    echo "  ✗ aic.sh --help ne classe pas la surface : section '$level' absente"
    exit 1
  fi
done
# Une route deprecated doit être annoncée comme telle, pas listée en stable.
if ! printf '%s' "$aic_help" | sed -n '/── deprecated ──/,/── interne ──/p' | grep -F "frame-bootstrap" >/dev/null; then
  echo "  ✗ aic.sh --help ne classe pas 'frame-bootstrap' en deprecated"
  exit 1
fi
# Les contrôles de livraison se servent de knowledge : route maintenue, pas obsolète.
if ! printf '%s' "$aic_help" | sed -n '/── stable-maintenance ──/,/── deprecated ──/p' | grep -E '^  knowledge ' >/dev/null; then
  echo "  ✗ aic.sh --help ne classe pas 'knowledge' en stable-maintenance"
  exit 1
fi
if ! printf '%s' "$aic_help" | sed -n '/── stable ──/,/── stable-maintenance ──/p' | grep -F 'init ' >/dev/null; then
  echo "  ✗ aic.sh --help ne classe pas 'init' en stable"
  exit 1
fi
for expected in 'frame "<objectif>"' "pilot" "status" 'diagnose ["symptôme"]' "document-feature [path]" "review" "ship" "product-status" "check-docs"; do
  if ! printf '%s' "$aic_help" | grep -F "$expected" >/dev/null; then
    echo "  ✗ aic.sh --help ne présente pas $expected"
    exit 1
  fi
done
for legacy in "first-run" 'mission "<objectif>"' "brief <path>" "document-delta" "ship-report"; do
  if printf '%s' "$aic_help" | grep -F "$legacy" >/dev/null; then
    echo "  ✗ aic.sh --help expose encore l'ancien nom $legacy"
    exit 1
  fi
  if grep -Fq "$legacy" "$OUT/README_AI_CONTEXT.md"; then
    echo "  ✗ README_AI_CONTEXT.md expose encore l'ancien nom $legacy"
    exit 1
  fi
done
if [[ -e "$OUT/.ai/scripts/ai-context.sh" ]]; then
  echo "  ✗ ancien script .ai/scripts/ai-context.sh encore rendu"
  exit 1
fi
if ! ( cd "$OUT" && bash .ai/scripts/aic.sh status ) | grep "Prochaine action minimale" >/dev/null; then
  echo "  ✗ aic.sh status ne produit pas un état actionnable"
  exit 1
fi
frame_out=$( cd "$OUT" && bash .ai/scripts/aic.sh frame "préparer une feature back" )
if ! printf '%s' "$frame_out" | grep "## AIC Frame" >/dev/null; then
  echo "  ✗ aic.sh frame ne produit pas de cadrage"
  exit 1
fi
if ! printf '%s' "$frame_out" | grep "Prochaine action minimale" >/dev/null; then
  echo "  ✗ aic.sh frame ne propose pas de prochaine action"
  exit 1
fi
diagnose_out=$( cd "$OUT" && bash .ai/scripts/aic.sh diagnose "ça bloque sur la reprise" )
if ! printf '%s' "$diagnose_out" | grep "## AIC Diagnose" >/dev/null; then
  echo "  ✗ aic.sh diagnose ne produit pas de diagnostic"
  exit 1
fi
frame_product_out=$( cd "$OUT" && bash .ai/scripts/aic.sh frame "prioriser la roadmap produit" )
if ! printf '%s' "$frame_product_out" | grep "Scope primaire probable :" >/dev/null; then
  echo "  ✗ aic.sh frame product ne produit pas de scope"
  exit 1
fi
if ! printf '%s' "$frame_product_out" | grep -A1 "Scope primaire probable :" | grep "product" >/dev/null; then
  echo "  ✗ aic.sh frame classe mal une demande produit"
  exit 1
fi
repair_out=$( cd "$OUT" && bash .ai/scripts/aic.sh repair )
if ! printf '%s' "$repair_out" | grep "## Repair Plan" >/dev/null; then
  echo "  ✗ aic.sh repair ne produit pas de plan"
  exit 1
fi
repair_copier_out=$( cd "$OUT" && bash .ai/scripts/aic.sh repair-copier-metadata )
if ! printf '%s' "$repair_copier_out" | grep "## Copier Metadata Repair" >/dev/null; then
  echo "  ✗ aic.sh repair-copier-metadata ne produit pas de plan"
  exit 1
fi
if ! printf '%s' "$repair_copier_out" | grep "_src_path:" >/dev/null; then
  echo "  ✗ aic.sh repair-copier-metadata ne propose pas _src_path"
  exit 1
fi
template_diff_out=$( cd "$OUT" && bash .ai/scripts/aic.sh template-diff --src-path "$REPO" --vcs-ref HEAD )
if ! printf '%s' "$template_diff_out" | grep "## Template Diff" >/dev/null; then
  echo "  ✗ aic.sh template-diff ne produit pas de rapport"
  exit 1
fi
if ! printf '%s' "$template_diff_out" | grep "repo courant modifié: non" >/dev/null; then
  echo "  ✗ aic.sh template-diff ne garantit pas la preview externe"
  exit 1
fi
document_feature_out=$( cd "$OUT" && bash .ai/scripts/aic.sh document-feature )
if ! printf '%s' "$document_feature_out" | grep "## AIC Document Feature" >/dev/null; then
  echo "  ✗ aic.sh document-feature ne produit pas de rapport"
  exit 1
fi
ship_out=$( cd "$OUT" && bash .ai/scripts/aic.sh ship )
if ! printf '%s' "$ship_out" | grep "## AIC Ship" >/dev/null; then
  echo "  ✗ aic.sh ship ne produit pas de rapport"
  exit 1
fi
if ! printf '%s' "$ship_out" | grep "^- revue du delta: REVIEW_EVIDENCE: " >/dev/null; then
  echo "  ✗ aic.sh ship n'affiche pas l'état de la preuve de revue"
  exit 1
fi
if ! printf '%s' "$ship_out" | grep "^> BARRIERE: " >/dev/null; then
  echo "  ✗ aic.sh ship n'affiche pas la barrière de livraison"
  exit 1
fi
if ! printf '%s' "$ship_out" | grep "^- non-régression: BASELINE: skipped reason=quality.full_test_cmd-absent" >/dev/null; then
  echo "  ✗ aic.sh ship n'affiche pas l'état de la non-régression (clé absente => skipped)"
  exit 1
fi
dev_out=$( cd "$OUT" && bash .ai/scripts/aic.sh dev )
if ! printf '%s' "$dev_out" | grep "## AIC Dev" >/dev/null; then
  echo "  ✗ aic.sh dev ne produit pas de rapport"
  exit 1
fi
if ! printf '%s' "$dev_out" | grep "^- cockpit AI Debate : non configuré" >/dev/null; then
  echo "  ✗ aic.sh dev ne déclare pas le cockpit non configuré dans un scaffold neuf"
  exit 1
fi
for s in delta-fingerprint review-level check-review-evidence check-baseline-regression check-delivery-barrier; do
  if [[ ! -x "$OUT/.ai/scripts/$s.sh" ]]; then
    echo "  ✗ $s.sh absent ou non exécutable dans le scaffold"
    exit 1
  fi
done
product_status_empty=$( cd "$OUT" && bash .ai/scripts/aic.sh product-status )
if ! printf '%s' "$product_status_empty" | grep "## Product Status" >/dev/null; then
  echo "  ✗ aic.sh product-status ne produit pas de rapport"
  exit 1
fi
if ! ( cd "$OUT" && bash .ai/scripts/aic.sh shims ) >/dev/null 2>&1; then
  echo "  ✗ aic.sh shims (alias check-shims) échoue"
  exit 1
fi
if ! ( cd "$OUT" && bash .ai/scripts/aic.sh review --help ) | grep "Review Delta" >/dev/null; then
  echo "  ✗ aic.sh review ne route pas vers review-delta"
  exit 1
fi
if [[ ! -f "$OUT/.ai/scripts/migrate-okf-indexes.sh" || ! -f "$OUT/.ai/scripts/check-feature-indexes.sh" ]]; then
  echo "  ✗ scripts OKF indexes absents du rendu Copier"
  exit 1
fi
okf_indexes_dry=$( cd "$OUT" && bash .ai/scripts/aic.sh migrate okf-indexes )
if ! printf '%s' "$okf_indexes_dry" | grep 'create.*\.docs/features/index.md' >/dev/null; then
  echo "  ✗ aic.sh migrate okf-indexes ne route pas vers le dry-run"
  exit 1
fi
if [[ -e "$OUT/.docs/features/index.md" ]]; then
  echo "  ✗ dry-run okf-indexes a écrit l'index racine"
  exit 1
fi
( cd "$OUT" && bash .ai/scripts/aic.sh migrate okf-indexes --apply >/dev/null )
if [[ ! -f "$OUT/.docs/features/index.md" ]]; then
  echo "  ✗ --apply okf-indexes n'a pas créé l'index racine"
  exit 1
fi
if ! ( cd "$OUT" && bash .ai/scripts/check-feature-indexes.sh --strict ) >/dev/null; then
  echo "  ✗ check-feature-indexes --strict échoue après génération"
  exit 1
fi
if ( cd "$OUT" && bash .ai/scripts/aic.sh inexistant ) >/dev/null 2>&1; then
  echo "  ✗ aic.sh accepte une commande inconnue"
  exit 1
fi
echo "  ✓ aic.sh wrapper OK"

echo
echo "[3/28] pre-turn-reminder (text + json)"
bash "$OUT/.ai/scripts/pre-turn-reminder.sh" --format=text | sed -n '1,3p'
bash "$OUT/.ai/scripts/pre-turn-reminder.sh" --format=json | jq -e '.hookSpecificOutput.additionalContext' > /dev/null \
  && echo "  ✓ json valide"

echo
echo "[4/28] check-features (attendu : aucune feature → warn mais PASS)"
bash "$OUT/.ai/scripts/check-features.sh"
if ! ( cd "$OUT" && bash .ai/scripts/check-feature-docs.sh --help ) | grep "check-feature-docs.sh" >/dev/null; then
  echo "  ✗ check-feature-docs.sh --help invalide"
  exit 1
fi
if ! ( cd "$OUT" && bash .ai/scripts/check-feature-docs.sh ) >/dev/null 2>&1; then
  echo "  ✗ check-feature-docs.sh échoue sur scaffold sans feature"
  exit 1
fi
cat > "$OUT/.docs/features/back/doc-incomplete.md" <<'FEAT'
---
id: doc-incomplete
scope: back
title: Doc incomplete
status: draft
type: feature
depends_on: []
touches: []
doc:
  level: standard
  requires:
    auth: true
---

# Doc incomplete

## Objectif

Tester le mode warning.
FEAT
doc_warn_out=$( cd "$OUT" && bash .ai/scripts/check-feature-docs.sh 2>&1 )
if ! grep -q "section 'Droits / accès' manquante" <<<"$doc_warn_out"; then
  echo "  ✗ check-feature-docs ne warn pas sur module auth manquant"
  echo "$doc_warn_out"
  exit 1
fi
if ( cd "$OUT" && bash .ai/scripts/check-feature-docs.sh --strict back/doc-incomplete ) >/dev/null 2>&1; then
  echo "  ✗ check-feature-docs --strict accepte une fiche incomplète"
  exit 1
fi
cat > "$OUT/.docs/features/back/doc-complete.md" <<'FEAT'
---
id: doc-complete
scope: back
title: Doc complete
status: draft
type: feature
depends_on: []
touches: []
doc:
  level: standard
  requires:
    auth: true
    data: true
    rollout: true
---

# Doc complete

## Résumé
Fiche complète de test.

## Objectif
Valider le check documentaire strict.

## Périmètre
Inclus : le check de documentation. Hors périmètre : runtime applicatif.

## Invariants
Le mode strict doit rester déterministe.

## Décisions
Le check documentaire reste séparé de check-features.

## Comportement attendu
Le script signale les sections manquantes et accepte une fiche complète.

## Contrats
Commande : bash .ai/scripts/check-feature-docs.sh --strict back/doc-complete.

## Validation
Smoke-test local avec cas incomplet puis complet.

## Droits / accès
Rôle requis : mainteneur du repo.

## Données
Aucune donnée applicative ; seulement fichiers markdown.

## Déploiement / rollback
Rollback par revert du commit template.

## Historique / décisions
Créé pour valider le nouveau modèle bible feature.
FEAT
rm "$OUT/.docs/features/back/doc-incomplete.md"
if ! ( cd "$OUT" && bash .ai/scripts/check-feature-docs.sh --strict back/doc-complete ) >/dev/null 2>&1; then
  echo "  ✗ check-feature-docs --strict refuse une fiche complète"
  ( cd "$OUT" && bash .ai/scripts/check-feature-docs.sh --strict back/doc-complete )
  exit 1
fi
if ! ( cd "$OUT" && bash .ai/scripts/aic.sh check-docs --strict back/doc-complete ) >/dev/null 2>&1; then
  echo "  ✗ aic.sh check-docs ne route pas vers check-feature-docs"
  exit 1
fi
rm "$OUT/.docs/features/back/doc-complete.md"
echo "  ✓ check-feature-docs warning + strict OK"

echo
echo "[5/28] check-commit-features : Conventional Commits refusent un message invalide"
if CLAUDE_COMMIT_MSG="message invalide sans type" bash "$OUT/.ai/scripts/check-commit-features.sh" 2>/dev/null; then
  echo "  ✗ un message invalide a été accepté"
  exit 1
fi
HOOK_OUT="/tmp/ai-context-smoke-hooks-$$"
rm -rf "$HOOK_OUT"
mkdir -p "$HOOK_OUT"
cp -R "$OUT"/. "$HOOK_OUT"/
(
  cd "$HOOK_OUT"
  git init -q >/dev/null 2>&1 || true
  git config user.email "smoke@test" >/dev/null
  git config user.name "smoke" >/dev/null
  git config core.hooksPath .githooks >/dev/null
  chmod +x .githooks/* 2>/dev/null || true
  git add -A >/dev/null
  git commit -q -m "chore: seed hook fixture" >/dev/null

  printf '\nsmoke invalid hook\n' >> README_AI_CONTEXT.md
  git add README_AI_CONTEXT.md >/dev/null
  if git commit -q -m "message invalide sans type" >/dev/null 2>&1; then
    echo "  ✗ le vrai hook commit-msg a accepté un message invalide"
    exit 1
  fi
  git reset -q --hard >/dev/null

  base_branch="$(git branch --show-current)"
  git checkout -q -b smoke-post-checkout
  printf '\nsmoke post-checkout fixture\n' >> README_AI_CONTEXT.md
  git add README_AI_CONTEXT.md >/dev/null
  git commit -q -m "chore: prepare post-checkout hook fixture" >/dev/null
  git checkout -q "$base_branch"

  bash .ai/scripts/build-feature-index.sh --write >/dev/null
  printf '{invalid json\n' > .ai/.feature-index.json
  git checkout -q smoke-post-checkout
  if ! jq -e . .ai/.feature-index.json >/dev/null 2>&1; then
    echo "  ✗ post-checkout n'a pas reconstruit un index JSON valide"
    exit 1
  fi
)
rm -rf "$HOOK_OUT"
echo "  ✓ message invalide rejeté + hooks git réels vérifiés"

echo
echo "[6/28] check-commit-features : 'fix: ...' passe sans toucher features/"
if ! CLAUDE_COMMIT_MSG="fix: bug quelconque" bash "$OUT/.ai/scripts/check-commit-features.sh"; then
  echo "  ✗ 'fix:' sans features/ a été rejeté"
  exit 1
fi
echo "  ✓ fix: accepté"

echo
echo "[7/28] features-for-path : silent si aucune feature, matche via touches:"
if ! bash "$OUT/.ai/scripts/features-for-path.sh" src/foo.ts >/dev/null 2>&1; then
  echo "  ✓ aucune feature → exit 1 (attendu)"
fi
mkdir -p "$OUT/.docs/features/back" "$OUT/.docs/features/core" "$OUT/.docs/features/product"
cat > "$OUT/.docs/features/product/activation-test.md" <<'FEAT'
---
id: activation-test
scope: product
title: Activation Test
status: active
type: feature
depends_on: []
touches: []
product:
  type: initiative
  bet: "Une slice d'activation testable améliore le pilotage."
  target_user: "Smoke users"
  success_metric: "Activation test OK"
  leading_indicator: "Signal smoke présent"
  decision_state: commit
  next_decision_date: 2026-05-17
  kill_criteria:
    - "Aucune feature dev liée"
  portfolio:
    appetite: small
    confidence: high
    expected_impact: medium
    urgency: medium
    strategic_fit: high
external_refs:
  speckit: ".specify/specs/activation-test/spec.md"
  bmad_story: "docs/stories/activation-test.md"
progress:
  phase: spec
  step: "initiative product smoke"
  blockers: []
---

# Activation Test
FEAT
cat > "$OUT/.docs/features/core/base.md" <<'FEAT'
---
id: base
scope: core
title: Base
status: active
type: feature
depends_on: []
touches: []
---

# Base

Contexte partagé attendu dans l'injection juste-à-temps.
FEAT
cat > "$OUT/.docs/features/back/sample.md" <<'FEAT'
---
id: sample
scope: back
title: Sample
status: active
type: feature
depends_on:
  - core/base
touches:
  - src/foo.ts
product:
  initiative: product/activation-test
  contribution: "Expose une feature dev liée au pilotage product."
  evidence: "Smoke product-review voit back/sample"
external_refs:
  speckit: ".specify/specs/activation-test/tasks.md"
  bmad_story: "docs/stories/activation-test.md"
---

# Sample

Contexte direct attendu dans l'injection juste-à-temps.
FEAT
mkdir -p "$OUT/src" && echo "// stub" > "$OUT/src/foo.ts"
( cd "$OUT" && bash .ai/scripts/features-for-path.sh src/foo.ts | grep 'back/sample' >/dev/null ) \
  && echo "  ✓ path→feature résolu"
hook_ctx=$(
  cd "$OUT"
  printf '%s' '{"tool_name":"Edit","tool_input":{"file_path":"src/foo.ts"}}' \
    | bash .ai/scripts/features-for-path.sh \
    | jq -r '.hookSpecificOutput.additionalContext'
)
if ! printf '%s' "$hook_ctx" | grep 'Contexte feature injecté juste-à-temps' >/dev/null; then
  echo "  ✗ hook features-for-path n'injecte pas les fiches"
  exit 1
fi
if ! printf '%s' "$hook_ctx" | grep 'Contexte direct attendu' >/dev/null; then
  echo "  ✗ hook features-for-path n'injecte pas la fiche directe"
  exit 1
fi
if ! printf '%s' "$hook_ctx" | grep 'Contexte partagé attendu' >/dev/null; then
  echo "  ✗ hook features-for-path n'injecte pas depends_on"
  exit 1
fi
echo "  ✓ hook injecte fiche directe + depends_on"
document_feature_ctx=$( cd "$OUT" && bash .ai/scripts/aic.sh document-feature src/foo.ts )
if ! printf '%s' "$document_feature_ctx" | grep 'Contexte direct attendu' >/dev/null; then
  echo "  ✗ aic.sh document-feature <path> n'expose pas le contexte feature"
  exit 1
fi
echo "  ✓ aic.sh document-feature <path> expose le contexte feature"
if ! ( cd "$OUT" && bash .ai/scripts/check-product-links.sh --strict ) >/dev/null 2>&1; then
  echo "  ✗ check-product-links --strict échoue sur un product mesh sain"
  ( cd "$OUT" && bash .ai/scripts/check-product-links.sh --strict )
  exit 1
fi
product_status=$( cd "$OUT" && bash .ai/scripts/aic.sh product-status )
if ! printf '%s' "$product_status" | grep "product/activation-test" >/dev/null; then
  echo "  ✗ product-status ne liste pas l'initiative product"
  exit 1
fi
product_portfolio=$( cd "$OUT" && bash .ai/scripts/aic.sh product-portfolio )
if ! printf '%s' "$product_portfolio" | grep "Product Traceability" >/dev/null; then
  echo "  ✗ product-portfolio ne produit pas de rapport"
  exit 1
fi
product_review=$( cd "$OUT" && bash .ai/scripts/aic.sh product-review product/activation-test )
if ! printf '%s' "$product_review" | grep "Décision recommandée" >/dev/null; then
  echo "  ✗ product-review ne produit pas de décision"
  exit 1
fi
echo "  ✓ Product Traceability Loop OK"

echo
echo "[8/28] build-feature-index : index JSON créé par features-for-path"
idx="$OUT/.ai/.feature-index.json"
if [[ ! -f "$idx" ]]; then
  echo "  ✗ $idx absent après features-for-path.sh"
  exit 1
fi
if ! jq -e '.features[] | select(.id == "sample" and .scope == "back")' "$idx" >/dev/null; then
  echo "  ✗ index ne contient pas sample/back"
  exit 1
fi
echo "  ✓ index contient sample/back"
if ! jq -e '.features[] | select(.id == "sample" and .product.initiative == "product/activation-test")' "$idx" >/dev/null; then
  echo "  ✗ index ne contient pas product.initiative pour sample/back"
  exit 1
fi
echo "  ✓ index expose product.initiative"
if ! jq -e '.features[] | select(.id == "sample" and .external_refs.speckit == ".specify/specs/activation-test/tasks.md")' "$idx" >/dev/null; then
  echo "  ✗ index ne contient pas external_refs pour sample/back"
  exit 1
fi
echo "  ✓ index expose external_refs"
# Présence seulement : le PIN de version vit dans test-build-feature-index-contract.sh
# (couplé au snapshot des clés), pour ne pas décourager un bump légitime ici.
if ! jq -e '.schema_version != null and (.schema_version | type == "string")' "$idx" >/dev/null; then
  echo "  ✗ index manque schema_version (string)"
  exit 1
fi
echo "  ✓ index expose schema_version"
if ! jq -e '.project_id == "smoke-project"' "$idx" >/dev/null; then
  echo "  ✗ index manque project_id (attendu: smoke-project)"
  exit 1
fi
echo "  ✓ index expose project_id"

echo
echo "[9/28] build-feature-index : fraîcheur body-only, une reconstruction puis aucune"
checked="$OUT/.ai/.feature-index.checked"
if [[ ! -f "$checked" ]]; then
  echo "  ✗ témoin de fraîcheur absent après le premier build : $checked"
  exit 1
fi
before_marker=$(mktemp)
before_checked_marker=$(mktemp)
touch -r "$idx" "$before_marker"
touch -r "$checked" "$before_checked_marker"
before_digest=$(jq -r '.mesh_digest // ""' "$idx")
sleep 1
# Depuis v1.27.0 (core/feature-index-cache), l'index porte l'empreinte du
# contenu des fiches (mesh_digest) : une édition du seul corps change cette
# empreinte. Le premier consommateur reconstruit donc l'index une fois et avance
# le témoin ; les suivants le réutilisent sans rien réécrire.
printf '\n<!-- édition body-only pour la fraîcheur -->\n' >> "$OUT/.docs/features/back/sample.md"
( cd "$OUT" && bash .ai/scripts/features-for-path.sh src/foo.ts >/dev/null ) || true
if [[ ! "$idx" -nt "$before_marker" ]]; then
  echo "  ✗ index non reconstruit alors que le contenu d'une fiche a changé"
  rm -f "$before_marker" "$before_checked_marker"
  exit 1
fi
after_digest=$(jq -r '.mesh_digest // ""' "$idx")
if [[ -z "$after_digest" || "$after_digest" == "$before_digest" ]]; then
  echo "  ✗ mesh_digest absent ou inchangé après une édition du corps (avant=$before_digest après=$after_digest)"
  rm -f "$before_marker" "$before_checked_marker"
  exit 1
fi
if [[ ! "$checked" -nt "$before_checked_marker" ]]; then
  echo "  ✗ le premier consommateur n'a pas avancé le témoin de fraîcheur"
  rm -f "$before_marker" "$before_checked_marker"
  exit 1
fi

# Les trois autres consommateurs partagent le contrôle de fraîcheur : l'index
# est désormais frais ; s'ils l'ignoraient, chacun relancerait le build, réécrirait
# l'index et avancerait à nouveau le témoin.
after_first_checked_marker=$(mktemp)
after_first_index_marker=$(mktemp)
touch -r "$checked" "$after_first_checked_marker"
touch -r "$idx" "$after_first_index_marker"
after_generated_at=$(jq -r '.generated_at' "$idx")
sleep 1
( cd "$OUT" && bash .ai/scripts/pre-turn-reminder.sh >/dev/null )
( cd "$OUT" && bash .ai/scripts/features-search.sh sample >/dev/null )
( cd "$OUT" && bash .ai/scripts/resume-features.sh >/dev/null )
if [[ "$checked" -nt "$after_first_checked_marker" || "$idx" -nt "$after_first_index_marker" ]]; then
  echo "  ✗ un consommateur a relancé le build malgré l'index frais"
  rm -f "$before_marker" "$before_checked_marker" "$after_first_checked_marker" "$after_first_index_marker"
  exit 1
fi
if [[ "$(jq -r '.generated_at' "$idx")" != "$after_generated_at" ]]; then
  echo "  ✗ generated_at modifié par un consommateur alors que l'index était frais"
  rm -f "$before_marker" "$before_checked_marker" "$after_first_checked_marker" "$after_first_index_marker"
  exit 1
fi
rm -f "$before_marker" "$before_checked_marker" "$after_first_checked_marker" "$after_first_index_marker"
echo "  ✓ une reconstruction au premier consommateur, aucune pour les trois suivants"

echo
echo "[9b/28] build-feature-index : concurrence (lock atomique)"
(
  cd "$OUT"
  for _ in 1 2 3 4 5; do
    bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1 &
  done
  wait
)
if ! jq -e . "$idx" >/dev/null 2>&1; then
  echo "  ✗ index corrompu après 5 builds parallèles"
  head -5 "$idx"
  exit 1
fi
# mktemp utilise ${index_file}.XXXXXX — un orphelin = mv non joué = lock cassé
orphans=$(find "$OUT/.ai" -maxdepth 1 -name '.feature-index.json.*' 2>/dev/null | sed -n 1p)
if [[ -n "$orphans" ]]; then
  echo "  ✗ fichier tmp .feature-index.json.* orphelin : $orphans"
  exit 1
fi
echo "  ✓ 5 builds parallèles : JSON valide, pas de tmp orphelin"

lock_timeout_dir="$OUT/.ai/test-index-lock"
lock_timeout_marker="$OUT/.ai/lock-timeout-ran"
mkdir "$lock_timeout_dir"
(
  cd "$OUT"
  set +e
  AI_CONTEXT_LOCK_DIR="$lock_timeout_dir" bash -c '. .ai/scripts/_lib.sh; with_index_lock touch .ai/lock-timeout-ran' >/dev/null 2>&1
  rc=$?
  set -e
  if [[ "$rc" -eq 0 ]]; then
    echo "  ✗ timeout lock retourne 0"
    exit 1
  fi
)
if [[ -e "$lock_timeout_marker" ]]; then
  echo "  ✗ commande exécutée malgré timeout lock"
  exit 1
fi
rmdir "$lock_timeout_dir"
echo "  ✓ timeout lock : échec explicite sans exécuter la commande protégée"

echo
echo "[10/28] pre-turn-reminder lean + JIT depends_on"
cat > "$OUT/.docs/features/back/base.md" <<'FEAT'
---
id: base
scope: back
title: Base feature
status: active
type: feature
depends_on: []
touches: []
---
FEAT
cat > "$OUT/.docs/features/back/child.md" <<'FEAT'
---
id: child
scope: back
title: Child feature
status: active
type: feature
depends_on:
  - back/base
touches:
  - src/foo.ts
---
FEAT
( cd "$OUT" && bash .ai/scripts/build-feature-index.sh --write )
if ! ( cd "$OUT" && bash .ai/scripts/pre-turn-reminder.sh ) | grep "back/base ← back/child" >/dev/null; then
  :
else
  echo "  ✗ reverse deps encore injectées dans le reminder"
  exit 1
fi
jit_out=$( cd "$OUT" && bash .ai/scripts/features-for-path.sh src/foo.ts --with-docs )
if ! grep -q -- "--- back/child" <<<"$jit_out"; then
  echo "  ✗ fiche directe absente du JIT"
  exit 1
fi
if ! grep -q -- "--- back/base" <<<"$jit_out"; then
  echo "  ✗ depends_on absent du JIT"
  exit 1
fi
echo "  ✓ reminder sans reverse deps + JIT injecte direct et depends_on"

echo
echo "[11/28] build-feature-index : status hors enum → warn (stderr, pas fail)"
cat > "$OUT/.docs/features/back/bogus.md" <<'FEAT'
---
id: bogus
scope: back
title: Bogus status
status: typo
type: feature
depends_on: []
touches:
  - src/foo.ts
---
FEAT
warn_out=$( cd "$OUT" && bash .ai/scripts/build-feature-index.sh 2>&1 >/dev/null )
if ! grep -q "status='typo'" <<<"$warn_out"; then
  echo "  ✗ warn enum absent"
  exit 1
fi
echo "  ✓ warn enum présent"
rm "$OUT/.docs/features/back/bogus.md"

cat > "$OUT/.docs/features/back/phase-typo.md" <<'FEAT'
---
id: phase-typo
scope: back
title: Bogus phase
status: active
type: feature
depends_on: []
touches:
  - src/foo.ts
progress:
  phase: typo
---
FEAT
phase_warn_out=$( cd "$OUT" && bash .ai/scripts/check-features.sh 2>&1 >/dev/null || true )
if ! grep -q "progress.phase='typo'" <<<"$phase_warn_out"; then
  echo "  ✗ warn progress.phase absent"
  exit 1
fi
echo "  ✓ warn progress.phase présent"
rm "$OUT/.docs/features/back/phase-typo.md"

# depends_on / touches sont obligatoires (peuvent valoir [] mais doivent être déclarées)
cat > "$OUT/.docs/features/back/missing-deps.md" <<'FEAT'
---
id: missing-deps
scope: back
title: Missing depends_on / touches
status: active
type: feature
---
FEAT
miss_out=$( cd "$OUT" && bash .ai/scripts/check-features.sh 2>&1 || true )
if ! grep -q "clé frontmatter 'depends_on' manquante" <<<"$miss_out"; then
  echo "  ✗ check-features n'exige pas depends_on"
  echo "$miss_out"
  exit 1
fi
if ! grep -q "clé frontmatter 'touches' manquante" <<<"$miss_out"; then
  echo "  ✗ check-features n'exige pas touches"
  echo "$miss_out"
  exit 1
fi
if ( cd "$OUT" && bash .ai/scripts/check-features.sh ) >/dev/null 2>&1; then
  echo "  ✗ check-features passe alors que depends_on/touches sont manquants"
  exit 1
fi
echo "  ✓ check-features exige depends_on et touches"
rm "$OUT/.docs/features/back/missing-deps.md"

# Mais [] doit rester accepté
cat > "$OUT/.docs/features/back/empty-arrays.md" <<'FEAT'
---
id: empty-arrays
scope: back
title: Empty depends_on/touches arrays
status: draft
type: feature
depends_on: []
touches: []
---
FEAT
if ! ( cd "$OUT" && bash .ai/scripts/check-features.sh ) >/dev/null 2>&1; then
  echo "  ✗ check-features refuse depends_on: [] / touches: []"
  exit 1
fi
echo "  ✓ depends_on: [] et touches: [] acceptés"
rm "$OUT/.docs/features/back/empty-arrays.md"

# Validation touches: rejette les chemins hors repo (absolu, .., ~)
for bad_touch in "/etc/passwd" "../../escape.ts" "~/secret.ts" "src/../../boom.ts"; do
  cat > "$OUT/.docs/features/back/bad-touch.md" <<FEAT
---
id: bad-touch
scope: back
title: Bad touch
status: draft
depends_on: []
touches:
  - $bad_touch
---
FEAT
  bad_out=$( cd "$OUT" && bash .ai/scripts/check-features.sh 2>&1 || true )
  if ! grep -q "hors repo" <<<"$bad_out"; then
    echo "  ✗ check-features accepte un touches hors repo : '$bad_touch'"
    echo "$bad_out"
    exit 1
  fi
done
rm "$OUT/.docs/features/back/bad-touch.md"
echo "  ✓ check-features rejette touches hors repo (absolu, .., ~)"

cat > "$OUT/.docs/features/back/legacy-migrate.md" <<'FEAT'
---
id: legacy-migrate
scope: back
title: Legacy migration target
status: in_progress
---
FEAT
mig_out=$( cd "$OUT" && bash .ai/scripts/migrate-features.sh 2>&1 )
if ! grep -q "legacy-migrate.md" <<<"$mig_out"; then
  echo "  ✗ migrate-features dry-run ne détecte pas le fichier legacy"
  exit 1
fi
if ! grep -q "normalize status: in_progress -> active" <<<"$mig_out"; then
  echo "  ✗ migrate-features dry-run ne propose pas la normalisation attendue"
  exit 1
fi
( cd "$OUT" && bash .ai/scripts/migrate-features.sh --apply >/dev/null )
if ! grep -q "^schema_version: 1$" "$OUT/.docs/features/back/legacy-migrate.md"; then
  echo "  ✗ migrate-features --apply n'ajoute pas schema_version"
  exit 1
fi
if ! grep -q "^status: active$" "$OUT/.docs/features/back/legacy-migrate.md"; then
  echo "  ✗ migrate-features --apply n'applique pas status normalisé"
  exit 1
fi
idem_out=$( cd "$OUT" && bash .ai/scripts/migrate-features.sh --apply 2>&1 )
if ! grep -q "Aucun changement nécessaire" <<<"$idem_out"; then
  echo "  ✗ migrate-features --apply n'est pas idempotent"
  echo "$idem_out"
  exit 1
fi
echo "  ✓ migrate-features dry-run/apply/idempotence OK"
rm "$OUT/.docs/features/back/legacy-migrate.md"

# enum source-of-truth : ajouter un status au schema → check-features ne warn plus
schema_bak="$OUT/.ai/schema/feature.schema.json.bak"
cp "$OUT/.ai/schema/feature.schema.json" "$schema_bak"
jq '.properties.status.enum += ["paused"]' "$schema_bak" > "$OUT/.ai/schema/feature.schema.json"
cat > "$OUT/.docs/features/back/paused-feat.md" <<'FEAT'
---
id: paused-feat
scope: back
title: Feature paused via schema-derived enum
status: paused
type: feature
depends_on: []
touches:
  - src/foo.ts
---
FEAT
schema_warn_out=$( cd "$OUT" && bash .ai/scripts/build-feature-index.sh 2>&1 >/dev/null )
if grep -q "status='paused'" <<<"$schema_warn_out"; then
  echo "  ✗ status 'paused' ajouté au schema mais toujours considéré hors enum"
  exit 1
fi
echo "  ✓ enum dérivé du schema (status 'paused' reconnu)"
mv "$schema_bak" "$OUT/.ai/schema/feature.schema.json"
rm "$OUT/.docs/features/back/paused-feat.md"

echo
echo "[12/28] check-feature-coverage : script exécute et liste orphelins"
mkdir -p "$OUT/src"
echo "// orphan" > "$OUT/src/orphan.ts"
cov_out=$( cd "$OUT" && bash .ai/scripts/check-feature-coverage.sh 2>&1 ) || true
if ! grep -q "orphelins" <<<"$cov_out"; then
  echo "  ✗ sortie coverage inattendue"
  echo "$cov_out"
  exit 1
fi
echo "  ✓ coverage script OK"
audit_out=$( cd "$OUT" && bash .ai/scripts/audit-features.sh discover back 2>&1 ) || true
if ! grep -q "audit-features discover <back>" <<<"$audit_out"; then
  echo "  ✗ audit-features discover ne produit pas d'en-tête attendu"
  exit 1
fi
if ! grep -q "dry-run: yes" <<<"$audit_out"; then
  echo "  ✗ audit-features devrait être en dry-run par défaut"
  exit 1
fi
if ! grep -q "src/orphan.ts" <<<"$audit_out"; then
  echo "  ✗ audit-features discover n'identifie pas orphan.ts"
  exit 1
fi
set +e
audit_bad_scope=$( cd "$OUT" && bash .ai/scripts/audit-features.sh discover unknown-scope 2>&1 )
audit_bad_rc=$?
set -e
if [[ "$audit_bad_rc" -eq 0 ]] || ! grep -q "scope inconnu" <<<"$audit_bad_scope"; then
  echo "  ✗ audit-features discover doit refuser un scope inconnu"
  echo "$audit_bad_scope"
  exit 1
fi
# --help doit lister 'MVP discover only'
help_out=$( cd "$OUT" && bash .ai/scripts/audit-features.sh --help 2>&1 ) || true
if ! grep -q "MVP discover only" <<<"$help_out"; then
  echo "  ✗ audit-features --help n'annonce pas son périmètre MVP"
  exit 1
fi
# Robustesse aux chemins avec espaces : un fichier dans un dossier 'src/with space/'
# doit être listé (le script groupe par dossier ; on utilise un dossier unique
# pour qu'il devienne visible dans la sortie).
mkdir -p "$OUT/src/with space"
echo "// space orphan" > "$OUT/src/with space/file.ts"
audit_space_out=$( cd "$OUT" && bash .ai/scripts/audit-features.sh discover back 2>&1 ) || true
if ! grep -q "src/with space/file.ts" <<<"$audit_space_out"; then
  echo "  ✗ audit-features ne gère pas les chemins avec espaces"
  echo "$audit_space_out"
  exit 1
fi
rm -rf "$OUT/src/with space"
echo "  ✓ audit-features discover (dry-run + scope invalide + --help + paths-with-spaces) OK"

echo
echo "[13/28] pre-turn-reminder : status 'done' filtré par défaut + visible via override"
cat > "$OUT/.docs/features/back/legacy.md" <<'FEAT'
---
id: legacy
scope: back
title: Legacy closed feature
status: done
type: feature
depends_on: []
touches:
  - src/foo.ts
---
FEAT
( cd "$OUT" && bash .ai/scripts/build-feature-index.sh --write )
default_out=$( cd "$OUT" && bash .ai/scripts/pre-turn-reminder.sh )
if grep -qE "legacy \(done\)" <<<"$default_out"; then
  echo "  ✗ feature done visible par défaut"
  exit 1
fi
if ! grep -q "masquée" <<<"$default_out"; then
  echo "  ✗ hint 'masquée' absent"
  exit 1
fi
override_out=$( cd "$OUT" && AI_CONTEXT_SHOW_ALL_STATUS=1 bash .ai/scripts/pre-turn-reminder.sh )
if ! grep -qE "legacy \(done\)" <<<"$override_out"; then
  echo "  ✗ feature done absente avec override"
  exit 1
fi
echo "  ✓ filtre par status OK + override OK"
rm "$OUT/.docs/features/back/legacy.md"

echo
echo "[14/28] measure-context-size : produit une sortie parseable"
meas_out=$( cd "$OUT" && bash .ai/scripts/measure-context-size.sh 2>&1 )
if ! grep -q "tokens~=" <<<"$meas_out"; then
  echo "  ✗ pas de tokens~= dans la sortie"
  echo "$meas_out"
  exit 1
fi
if ! grep -q "static" <<<"$meas_out"; then
  echo "  ✗ breakdown static absent"
  exit 1
fi
echo "  ✓ measure-context-size OK"

echo
echo "[15/28] progress: build-feature-index extrait progress.phase/step/blockers"
cat > "$OUT/.docs/features/back/inprog.md" <<'FEAT'
---
id: inprog
scope: back
title: In progress feature
status: active
type: feature
depends_on: []
touches:
  - src/foo.ts
progress:
  phase: implement
  step: "3/5 service layer"
  blockers: []
  resume_hint: "reprendre sur service/foo.ts tests unitaires"
  updated: 2026-04-23
---
FEAT
( cd "$OUT" && bash .ai/scripts/build-feature-index.sh --write )
if ! jq -e '.features[] | select(.id == "inprog") | .progress.phase == "implement"' "$idx" >/dev/null; then
  echo "  ✗ progress.phase pas extrait"
  exit 1
fi
if ! jq -e '.features[] | select(.id == "inprog") | .progress.step | contains("service layer")' "$idx" >/dev/null; then
  echo "  ✗ progress.step pas extrait"
  exit 1
fi
echo "  ✓ progress.* extrait dans l'index"

echo
echo "[16/28] resume-features : feature EN COURS listée, feature BLOQUÉE séparée"
cat > "$OUT/.docs/features/back/blocked.md" <<'FEAT'
---
id: blocked
scope: back
title: Blocked feature
status: active
type: feature
depends_on: []
touches:
  - src/foo.ts
progress:
  phase: spec
  step: "en attente spec API"
  blockers:
    - "API spec TBD côté partenaire"
  resume_hint: ""
  updated: 2026-04-23
---
FEAT
( cd "$OUT" && bash .ai/scripts/build-feature-index.sh --write )
resume_out=$( cd "$OUT" && bash .ai/scripts/resume-features.sh )
if ! grep -q "EN COURS" <<<"$resume_out"; then
  echo "  ✗ bucket EN COURS absent"
  echo "$resume_out"
  exit 1
fi
if ! grep -q "back/inprog" <<<"$resume_out"; then
  echo "  ✗ inprog absent d'EN COURS"
  exit 1
fi
if ! grep -q "BLOQUÉES" <<<"$resume_out"; then
  echo "  ✗ bucket BLOQUÉES absent"
  exit 1
fi
if ! grep -q "back/blocked" <<<"$resume_out"; then
  echo "  ✗ blocked absent de BLOQUÉES"
  exit 1
fi
json_out=$( cd "$OUT" && bash .ai/scripts/resume-features.sh --format=json )
if ! echo "$json_out" | jq -e '.en_cours | length >= 1' >/dev/null; then
  echo "  ✗ json en_cours vide"
  exit 1
fi
# Override config : forcer stale_after_days=0, inprog doit apparaître en STALE
cat > "$OUT/.ai/config.yml" <<'YAML'
progress:
  stale_after_days: 0
YAML
resume_cfg_out=$( cd "$OUT" && bash .ai/scripts/resume-features.sh )
if ! grep -q "STALE (>0j sans update)" <<<"$resume_cfg_out"; then
  echo "  ✗ libellé STALE n'utilise pas stale_after_days depuis .ai/config.yml"
  exit 1
fi
if ! grep -q "back/inprog" <<<"$resume_cfg_out"; then
  echo "  ✗ inprog absent du bucket STALE avec stale_after_days=0"
  exit 1
fi
git -C "$OUT" checkout -- .ai/config.yml >/dev/null 2>&1 || true
echo "  ✓ resume-features buckets corrects (text + json)"
rm "$OUT/.docs/features/back/inprog.md" "$OUT/.docs/features/back/blocked.md"

echo
echo "[17/28] auto-worklog : log + flush appendent au worklog (sans bumper updated)"
mkdir -p "$OUT/.docs/features/back" "$OUT/src"
echo "// foo" > "$OUT/src/foo.ts"
cat > "$OUT/.docs/features/back/autofeat.md" <<'FEAT'
---
id: autofeat
scope: back
title: Auto worklog test
status: active
type: feature
depends_on: []
touches:
  - src/foo.ts
progress:
  phase: implement
  step: "pre-auto"
  blockers: []
  resume_hint: ""
  updated: 2020-01-01
---
FEAT
( cd "$OUT" && bash .ai/scripts/build-feature-index.sh --write )
# Simule un PostToolUse Write
echo '{"tool_input":{"file_path":"src/foo.ts"}}' | ( cd "$OUT" && bash .ai/scripts/auto-worklog-log.sh )
if [[ ! -s "$OUT/.ai/.session-edits.log" ]]; then
  echo "  ✗ session-edits.log vide après PostToolUse"
  exit 1
fi
if ! grep -q '"feature":"back/autofeat"' "$OUT/.ai/.session-edits.log"; then
  echo "  ✗ feature autofeat pas loggée"
  exit 1
fi
# Flush via Stop
( cd "$OUT" && bash .ai/scripts/auto-worklog-flush.sh )
if [[ -s "$OUT/.ai/.session-edits.log" ]]; then
  echo "  ✗ log pas clearé après flush"
  exit 1
fi
if [[ ! -f "$OUT/.docs/features/back/autofeat.worklog.md" ]]; then
  echo "  ✗ worklog pas créé"
  exit 1
fi
if ! grep -q "Fichiers modifiés" "$OUT/.docs/features/back/autofeat.worklog.md"; then
  echo "  ✗ worklog sans entrée 'Fichiers modifiés'"
  cat "$OUT/.docs/features/back/autofeat.worklog.md"
  exit 1
fi
# Fix churn date : le flush ne bumpe PLUS progress.updated (reste 2020-01-01).
if ! grep -qE "^  updated: 2020-01-01" "$OUT/.docs/features/back/autofeat.md"; then
  echo "  ✗ le flush ne doit pas bumper progress.updated (churn date)"
  grep -E "^  updated:" "$OUT/.docs/features/back/autofeat.md"
  exit 1
fi
echo "  ✓ auto-worklog log+flush OK (worklog appendé, updated non bumpé)"
rm "$OUT/.docs/features/back/autofeat.md" "$OUT/.docs/features/back/autofeat.worklog.md"

echo
echo "[18/28] auto-progress : pre-commit bascule spec → implement + snapshot history"
# Crée une feature en phase=spec avec un fichier couvert par touches:
mkdir -p "$OUT/.docs/features/back" "$OUT/src"
echo "// bar" > "$OUT/src/bar.ts"
cat > "$OUT/.docs/features/back/specfeat.md" <<'FEAT'
---
id: specfeat
scope: back
title: Spec feature test
status: draft
type: feature
depends_on: []
touches:
  - src/bar.ts
progress:
  phase: spec
  step: "pre-progress"
  blockers: []
  resume_hint: ""
  updated: 2020-01-01
---
FEAT
(
  cd "$OUT"
  bash .ai/scripts/build-feature-index.sh --write >/dev/null
  git init -q >/dev/null 2>&1 || true
  git config user.email "smoke@test" >/dev/null
  git config user.name "smoke" >/dev/null
  git config core.hooksPath .githooks >/dev/null
  chmod +x .githooks/* 2>/dev/null || true
  git add -A >/dev/null
  # Le pre-commit doit détecter src/bar.ts couvert par specfeat (phase=spec)
  # et basculer en phase=implement. Non-bloquant même si commit-msg passe.
  git commit -q -m "feat(back): add bar.ts

Touche specfeat pour déclencher la bascule." >/dev/null 2>&1 || true
)
# Vérifier la bascule
if ! grep -qE "^  phase: implement[[:space:]]*$" "$OUT/.docs/features/back/specfeat.md"; then
  echo "  ✗ phase pas bumpée à implement"
  grep -E "^  phase:" "$OUT/.docs/features/back/specfeat.md"
  exit 1
fi
# Vérifier le snapshot
if [[ ! -s "$OUT/.ai/.progress-history.jsonl" ]]; then
  echo "  ✗ snapshot pas créé dans .progress-history.jsonl"
  exit 1
fi
if ! grep -q '"feature":"back/specfeat"' "$OUT/.ai/.progress-history.jsonl"; then
  echo "  ✗ snapshot ne référence pas back/specfeat"
  cat "$OUT/.ai/.progress-history.jsonl"
  exit 1
fi
if ! grep -q '"to":{"phase":"implement"' "$OUT/.ai/.progress-history.jsonl"; then
  echo "  ✗ snapshot ne transitionne pas vers implement"
  cat "$OUT/.ai/.progress-history.jsonl"
  exit 1
fi
# Snapshot doit aussi capturer l'état AVANT (sinon /aic undo ne peut pas restaurer)
if ! grep -q '"from":{"phase":"spec"' "$OUT/.ai/.progress-history.jsonl"; then
  echo "  ✗ snapshot n'enregistre pas le from.phase (undo cassé)"
  cat "$OUT/.ai/.progress-history.jsonl"
  exit 1
fi
echo "  ✓ snapshot complet (from + to) — /aic undo plumbing OK"
# Vérifier entrée worklog auto-progress
if [[ ! -f "$OUT/.docs/features/back/specfeat.worklog.md" ]] || \
   ! grep -q "auto-progress" "$OUT/.docs/features/back/specfeat.worklog.md"; then
  echo "  ✗ worklog sans ligne auto-progress"
  exit 1
fi
# Vérifier idempotence : second commit sans edit de spec → pas de nouveau snapshot
snap_count_before=$(wc -l < "$OUT/.ai/.progress-history.jsonl")
(
  cd "$OUT"
  echo "// bar 2" >> "$OUT/src/bar.ts"
  git add -A >/dev/null
  git commit -q -m "chore(back): tweak bar" >/dev/null 2>&1 || true
)
snap_count_after=$(wc -l < "$OUT/.ai/.progress-history.jsonl")
if [[ "$snap_count_before" != "$snap_count_after" ]]; then
  echo "  ✗ snapshot rejoué sur phase déjà en implement (non idempotent)"
  exit 1
fi
echo "  ✓ auto-progress spec→implement + snapshot + idempotence OK"

# Test E2E /aic undo via aic-undo.sh (réutilise l'état post-bascule ci-dessus)
(
  cd "$OUT"
  bash .ai/scripts/aic-undo.sh --apply >/dev/null
)
if ! grep -qE "^  phase: spec[[:space:]]*$" "$OUT/.docs/features/back/specfeat.md"; then
  echo "  ✗ aic-undo n'a pas restauré phase=spec"
  grep -E "^  phase:" "$OUT/.docs/features/back/specfeat.md"
  exit 1
fi
if ! grep -q "/aic undo" "$OUT/.docs/features/back/specfeat.worklog.md"; then
  echo "  ✗ worklog sans ligne '/aic undo' après undo"
  exit 1
fi
if [[ -s "$OUT/.ai/.progress-history.jsonl" ]]; then
  echo "  ✗ history pas vidé après undo de l'unique snapshot"
  cat "$OUT/.ai/.progress-history.jsonl"
  exit 1
fi
# Idempotence : second --apply sur history vide doit être no-op
if ! ( cd "$OUT" && bash .ai/scripts/aic-undo.sh --apply 2>&1 ) | grep "Rien à annuler" >/dev/null; then
  echo "  ✗ aic-undo --apply sur history vide ne dit pas 'Rien à annuler'"
  exit 1
fi
echo "  ✓ aic-undo : restaure spec + append worklog + vide history + idempotent"

rm -rf "$OUT/.git" "$OUT/.docs/features/back/specfeat.md" "$OUT/.docs/features/back/specfeat.worklog.md" "$OUT/.ai/.progress-history.jsonl" "$OUT/.ai/.session-edits.flushed" 2>/dev/null || true

echo
echo "[19/28] skills publics + workflows internes présents"
for s in aic aic-onboard aic-frame aic-pilot aic-dev-plan aic-dev aic-status aic-diagnose aic-document-feature aic-review aic-ship; do
  if [[ ! -f "$OUT/.claude/skills/$s/SKILL.md" ]]; then
    echo "  ✗ $s/SKILL.md absent"
    exit 1
  fi
  if [[ ! -f "$OUT/.claude/skills/$s/workflow.md" ]]; then
    echo "  ✗ $s/workflow.md absent"
    exit 1
  fi
  if ! grep -q "^name: $s$" "$OUT/.claude/skills/$s/SKILL.md"; then
    echo "  ✗ $s frontmatter 'name' incorrect"
    exit 1
  fi
  if [[ ! -f "$OUT/.agents/skills/$s/SKILL.md" ]]; then
    echo "  ✗ .agents/skills/$s/SKILL.md absent"
    exit 1
  fi
  if [[ ! -f "$OUT/.agents/skills/$s/workflow.md" ]]; then
    echo "  ✗ .agents/skills/$s/workflow.md absent"
    exit 1
  fi
  if ! grep -q "^name: $s$" "$OUT/.agents/skills/$s/SKILL.md"; then
    echo "  ✗ .agents/skills/$s frontmatter 'name' incorrect"
    exit 1
  fi
done
for s in feature-new feature-resume feature-update feature-handoff feature-audit document-feature dev-plan dev quality-gate feature-done project-guardrails project-overlay-sync; do
  if [[ ! -f "$OUT/.ai/workflows/$s.md" ]]; then
    echo "  ✗ .ai/workflows/$s.md absent"
    exit 1
  fi
done
for s in aic-feature-new aic-feature-resume aic-feature-update aic-feature-handoff aic-feature-done aic-quality-gate; do
  if find "$OUT/.claude/skills" "$OUT/.agents/skills" -maxdepth 1 -type d -name "$s" | grep . >/dev/null; then
    echo "  ✗ wrapper interne $s encore exposé comme skill (Claude ou Codex) — doit rediriger vers aic.sh / .ai/workflows/"
    exit 1
  fi
done
for s in aic-quality-gate aic-project-guardrails; do
  if [[ -d "$OUT/.claude/skills/$s" ]]; then
    echo "  ✗ $s encore exposé comme skill Claude"
    exit 1
  fi
done
echo "  ✓ skills Claude publics + skills Codex intentionnels (wrappers internes retirés) + 12 workflows internes présents"

if [[ ! -f "$OUT/.docs/frames/0000-template.md" ]]; then
  echo "  ✗ template de cadrage durable absent"
  exit 1
fi
if [[ ! -f "$OUT/.docs/pilots/0000-template.md" ]]; then
  echo "  ✗ template de pilotage durable absent"
  exit 1
fi
if ! grep -q "AIC Frame Bootstrap" "$OUT/.ai/scripts/aic.sh"; then
  echo "  ✗ aic.sh frame ne déclare pas le bootstrap"
  exit 1
fi
echo "  ✓ templates frames/pilots + bootstrap CLI présents"
# Lean context policy
if [[ ! -f "$OUT/.ai/context-ignore.md" ]]; then
  echo "  ✗ .ai/context-ignore.md absent"
  exit 1
fi
pack_a_words=$(awk '
  /^## À lire seulement/ {exit}
  {print}
' "$OUT/.ai/index.md" | wc -w | tr -d ' ')
if [[ "$pack_a_words" -gt 520 ]]; then
  echo "  ✗ Pack A trop volumineux ($pack_a_words mots)"
  exit 1
fi
if awk '
  /^## À lire seulement/ {exit}
  {print}
' "$OUT/.ai/index.md" | grep -E '\.ai/quality/QUALITY_GATE\.md|\.ai/agent/|guardrails\.md|ls .*features|docs/reference|\.claude/skills' >/dev/null; then
  echo "  ✗ Pack A charge encore des fichiers on-demand"
  exit 1
fi
if ! grep -q "features-for-path.sh <chemin> --with-docs" "$OUT/.ai/index.md"; then
  echo "  ✗ .ai/index.md ne pointe pas vers features-for-path --with-docs"
  exit 1
fi
for a_la_demande in '`.ai/guardrails.md`' '`.ai/agent/*.md`' '`.ai/context-ignore.md`'; do
  if ! sed -n '/^## À lire seulement/,$p' "$OUT/.ai/index.md" | grep -F -- "$a_la_demande" >/dev/null; then
    echo "  ✗ $a_la_demande n'est pas dans la liste à lire à la demande"
    exit 1
  fi
done
echo "  ✓ Pack A lean + exclusions Codex générées"

echo
echo "[20/28] check-feature-coverage --strict : exit 1 si orphelins"
# /src/orphan.ts (créé étape 12) est toujours orphelin
if ( cd "$OUT" && bash .ai/scripts/check-feature-coverage.sh --strict ) >/dev/null 2>&1; then
  echo "  ✗ --strict a passé malgré des orphelins"
  exit 1
fi
echo "  ✓ --strict échoue avec orphelins"
rm -f "$OUT/src/orphan.ts"

# Override simple via .ai/config.yml : ne scanner que app/**/*.ts
cat > "$OUT/.ai/config.yml" <<'YAML'
coverage:
  roots:
    - app
  extensions:
    - ts
  exclude_dirs:
    - node_modules
YAML
if ! ( cd "$OUT" && bash .ai/scripts/check-feature-coverage.sh --strict ) >/dev/null 2>&1; then
  echo "  ✗ override .ai/config.yml non pris en charge par check-feature-coverage"
  exit 1
fi
echo "  ✓ override .ai/config.yml pris en charge"
git -C "$OUT" checkout -- .ai/config.yml >/dev/null 2>&1 || true

echo
echo "[21/28] check-features : cycle dans depends_on rejeté"
cat > "$OUT/.docs/features/back/cycle_a.md" <<'FEAT'
---
id: cycle_a
scope: back
title: Cycle A
status: active
type: feature
depends_on:
  - back/cycle_b
touches:
  - src/foo.ts
---
FEAT
cat > "$OUT/.docs/features/back/cycle_b.md" <<'FEAT'
---
id: cycle_b
scope: back
title: Cycle B
status: active
type: feature
depends_on:
  - back/cycle_a
touches:
  - src/foo.ts
---
FEAT
if ( cd "$OUT" && bash .ai/scripts/check-features.sh ) >/dev/null 2>&1; then
  echo "  ✗ cycle depends_on accepté"
  exit 1
fi
echo "  ✓ cycle rejeté"
rm "$OUT/.docs/features/back/cycle_a.md" "$OUT/.docs/features/back/cycle_b.md"

echo
echo "[22/28] check-features : warn si active dépend d'une feature deprecated"
cat > "$OUT/.docs/features/back/old_api.md" <<'FEAT'
---
id: old_api
scope: back
title: Old API
status: deprecated
type: feature
depends_on: []
touches:
  - src/foo.ts
---
FEAT
cat > "$OUT/.docs/features/back/new_api.md" <<'FEAT'
---
id: new_api
scope: back
title: New API
status: active
type: feature
depends_on:
  - back/old_api
touches:
  - src/foo.ts
---
FEAT
dep_out=$( cd "$OUT" && bash .ai/scripts/check-features.sh 2>&1 ) || true
if ! grep -q "depends_on 'back/old_api' est 'deprecated'" <<<"$dep_out"; then
  echo "  ✗ warn deprecated absent"
  echo "$dep_out"
  exit 1
fi
echo "  ✓ deprecated warn OK"
rm "$OUT/.docs/features/back/old_api.md" "$OUT/.docs/features/back/new_api.md"

echo
echo "[23/28] reminder i18n : commit_language=en génère un reminder EN"
OUT_EN="/tmp/ai-context-smoke-en-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-en \
  --data commit_language=en \
  "$SRC" "$OUT_EN" >/dev/null
if ! grep -q "Read \`.ai/index.md\` BEFORE" "$OUT_EN/.ai/reminder.md"; then
  echo "  ✗ reminder pas en anglais"
  cat "$OUT_EN/.ai/reminder.md"
  rm -rf "$OUT_EN"
  exit 1
fi
if grep -q "Lire \`.ai/index.md\`" "$OUT_EN/.ai/reminder.md"; then
  echo "  ✗ reminder contient encore du français"
  rm -rf "$OUT_EN"
  exit 1
fi
rm -rf "$OUT_EN"
echo "  ✓ reminder EN OK"

echo
echo "[24/28] pre-turn-reminder --focus : scope + 1-hop, exclut le reste"
mkdir -p "$OUT/.docs/features/back" "$OUT/.docs/features/front" "$OUT/.docs/features/architecture"
cat > "$OUT/.docs/features/back/api.md" <<'FEAT'
---
id: api
scope: back
title: API layer
status: active
type: feature
depends_on: []
touches:
  - src/foo.ts
---
FEAT
cat > "$OUT/.docs/features/front/ui.md" <<'FEAT'
---
id: ui
scope: front
title: UI consuming API
status: active
type: feature
depends_on:
  - back/api
touches:
  - src/foo.ts
---
FEAT
cat > "$OUT/.docs/features/architecture/unrelated.md" <<'FEAT'
---
id: unrelated
scope: architecture
title: Unrelated concern
status: active
type: feature
depends_on: []
touches:
  - src/foo.ts
---
FEAT
( cd "$OUT" && bash .ai/scripts/build-feature-index.sh --write )
focus_out=$( cd "$OUT" && bash .ai/scripts/pre-turn-reminder.sh --focus=back )
if ! grep -q "focus=back" <<<"$focus_out"; then
  echo "  ✗ header focus absent"
  echo "$focus_out"
  exit 1
fi
if ! grep -qE "api \(active\)" <<<"$focus_out"; then
  echo "  ✗ feature focus absente"
  exit 1
fi
if ! grep -qE "ui \(active\)" <<<"$focus_out"; then
  echo "  ✗ voisin 1-hop front/ui absent"
  exit 1
fi
if grep -qE "unrelated \(active\)" <<<"$focus_out"; then
  echo "  ✗ architecture/unrelated présent malgré focus=back"
  exit 1
fi
# Env var équivalente
env_out=$( cd "$OUT" && AI_CONTEXT_FOCUS=back bash .ai/scripts/pre-turn-reminder.sh )
if ! grep -q "focus=back" <<<"$env_out"; then
  echo "  ✗ AI_CONTEXT_FOCUS ignoré"
  exit 1
fi
# Focus invalide → warn + fallback
bad_out=$( cd "$OUT" && bash .ai/scripts/pre-turn-reminder.sh --focus=nonexistent 2>&1 >/dev/null )
if ! grep -q "focus ignoré" <<<"$bad_out"; then
  echo "  ✗ warn sur focus invalide absent"
  exit 1
fi
echo "  ✓ focus filter OK (scope + 1-hop + env + fallback)"
rm "$OUT/.docs/features/back/api.md" "$OUT/.docs/features/front/ui.md" "$OUT/.docs/features/architecture/unrelated.md"

echo
echo "[25/28] check-features : 'touches:' morte fait échouer"
cat > "$OUT/.docs/features/back/dead.md" <<'FEAT'
---
id: dead
scope: back
title: Dead touches
status: active
type: feature
depends_on: []
touches:
  - this/path/does/not/exist
---
FEAT
if ( cd "$OUT" && bash .ai/scripts/check-features.sh ) >/dev/null 2>&1; then
  echo "  ✗ touches morte acceptée"
  exit 1
fi
echo "  ✓ touches morte rejetée"
rm "$OUT/.docs/features/back/dead.md"

echo
echo "[26/28] _lib.sh : matching touches centralisé"
if ! (
  cd "$OUT"
  . .ai/scripts/_lib.sh
  path_matches_touch "src/foo.ts" "src/foo.ts"
  path_matches_touch "src/auth/service.ts" "src/auth"
  path_matches_touch "src/auth/service.ts" "src/auth/**"
  path_matches_touch "src/auth/service.ts" "src/**/*.ts"
  ! path_matches_touch "src/auth/service.ts" "src/other"
  ! path_matches_touch "src/auth/service.ts" "src/auth-other"
); then
  echo "  ✗ matching touches incohérent"
  exit 1
fi
echo "  ✓ matching exact/dossier/glob/** OK"

echo
echo "[27/28] docs_root=docs : scripts runtime suivent le dossier configuré"
OUT_DOCS="/tmp/ai-context-smoke-docs-root-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-docs-root \
  --data docs_root=docs \
  "$SRC" "$OUT_DOCS" >/dev/null
mkdir -p "$OUT_DOCS/docs/features/back" "$OUT_DOCS/src"
cat > "$OUT_DOCS/docs/features/back/sample.md" <<'FEAT'
---
id: sample
scope: back
title: Docs root sample
status: active
type: feature
depends_on: []
touches:
  - src/foo.ts
---
FEAT
echo "// docs-root" > "$OUT_DOCS/src/foo.ts"
( cd "$OUT_DOCS" && bash .ai/scripts/check-features.sh >/dev/null )
( cd "$OUT_DOCS" && bash .ai/scripts/aic.sh migrate okf-indexes --apply >/dev/null )
if [[ ! -f "$OUT_DOCS/docs/features/index.md" || ! -f "$OUT_DOCS/docs/features/back/index.md" ]]; then
  echo "  ✗ okf-indexes ne suit pas docs_root=docs"
  rm -rf "$OUT_DOCS"
  exit 1
fi
if [[ -e "$OUT_DOCS/.docs/features/index.md" ]]; then
  echo "  ✗ okf-indexes a ignoré docs_root=docs et écrit sous .docs"
  rm -rf "$OUT_DOCS"
  exit 1
fi
if ! ( cd "$OUT_DOCS" && bash .ai/scripts/features-for-path.sh src/foo.ts ) | grep "back/sample" >/dev/null; then
  echo "  ✗ features-for-path ne lit pas docs/features"
  rm -rf "$OUT_DOCS"
  exit 1
fi
if ! grep -q "docs/features/back/sample.md" "$OUT_DOCS/.ai/.feature-index.json"; then
  echo "  ✗ index ne référence pas docs/features"
  rm -rf "$OUT_DOCS"
  exit 1
fi
rm -rf "$OUT_DOCS"
echo "  ✓ docs_root=docs OK"

echo
echo "[28/28] tech_profile + adoption_mode : rendus conditionnels"
OUT_DOTNET="/tmp/ai-context-smoke-dotnet-$$"
OUT_REACT="/tmp/ai-context-smoke-react-$$"
OUT_FULLSTACK="/tmp/ai-context-smoke-fullstack-$$"
OUT_LITE="/tmp/ai-context-smoke-lite-$$"
OUT_STRICT="/tmp/ai-context-smoke-strict-$$"

copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-dotnet \
  --data tech_profile=dotnet-clean-cqrs \
  "$SRC" "$OUT_DOTNET" >/dev/null
if [[ ! -f "$OUT_DOTNET/.ai/rules/tech-dotnet.md" ]]; then
  echo "  ✗ tech-dotnet.md absent pour dotnet-clean-cqrs"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK"
  exit 1
fi
if [[ -f "$OUT_DOTNET/.ai/rules/tech-react.md" ]] || [[ -f "$OUT_DOTNET/.ai/rules/stack-fullstack-dotnet-react.md" ]]; then
  echo "  ✗ règles React/fullstack générées pour dotnet-clean-cqrs"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK"
  exit 1
fi
if [[ -f "$OUT_DOTNET/docs/design-system-registry.md" ]] || [[ -f "$OUT_DOTNET/docs/atomic-design-map.md" ]]; then
  echo "  ✗ squelettes DS générés pour dotnet-clean-cqrs (front uniquement)"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK"
  exit 1
fi
if ! grep -q "tech-dotnet.md" "$OUT_DOTNET/.ai/index.md"; then
  echo "  ✗ index ne référence pas tech-dotnet.md"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK"
  exit 1
fi

copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-react \
  --data tech_profile=react-next \
  "$SRC" "$OUT_REACT" >/dev/null
if [[ ! -f "$OUT_REACT/.ai/rules/tech-react.md" ]]; then
  echo "  ✗ tech-react.md absent pour react-next"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK"
  exit 1
fi
if [[ -f "$OUT_REACT/.ai/rules/tech-dotnet.md" ]] || [[ -f "$OUT_REACT/.ai/rules/stack-fullstack-dotnet-react.md" ]]; then
  echo "  ✗ règles .NET/fullstack générées pour react-next"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK"
  exit 1
fi
for f in design-system-registry.md atomic-design-map.md; do
  if [[ ! -f "$OUT_REACT/docs/$f" ]]; then
    echo "  ✗ squelette docs/$f absent pour react-next"
    rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK"
    exit 1
  fi
done
if ! grep -q "tech-react.md" "$OUT_REACT/.ai/index.md"; then
  echo "  ✗ index ne référence pas tech-react.md"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK"
  exit 1
fi

copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-fullstack \
  --data scope_profile=fullstack \
  --data tech_profile=fullstack-dotnet-react \
  "$SRC" "$OUT_FULLSTACK" >/dev/null
for f in design-system-registry.md atomic-design-map.md; do
  if [[ ! -f "$OUT_FULLSTACK/docs/$f" ]]; then
    echo "  ✗ squelette docs/$f absent pour fullstack-dotnet-react"
    rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK"
    exit 1
  fi
done
for f in tech-dotnet.md tech-react.md stack-fullstack-dotnet-react.md; do
  if [[ ! -f "$OUT_FULLSTACK/.ai/rules/$f" ]]; then
    echo "  ✗ $f absent pour fullstack-dotnet-react"
    rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK"
    exit 1
  fi
  if ! grep -q "$f" "$OUT_FULLSTACK/.ai/index.md"; then
    echo "  ✗ index ne référence pas $f"
    rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK"
    exit 1
  fi
done

# Une techno par scope (core/tech-stack-presets) : back_tech × front_tech.
# Les trois rendus ci-dessus gardent l'ancien tech_profile pour prouver la
# compatibilité ; la matrice complète et l'update sont dans
# tests/unit/test-tech-stack-presets.sh.
OUT_GOEXPO="/tmp/ai-context-smoke-goexpo-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-goexpo \
  --data scope_profile=fullstack \
  --data back_tech=go \
  --data front_tech=expo \
  "$SRC" "$OUT_GOEXPO" >/dev/null
for f in tech-go.md tech-expo.md stack-auth.md; do
  if [[ ! -f "$OUT_GOEXPO/.ai/rules/$f" ]]; then
    echo "  ✗ $f absent pour back_tech=go + front_tech=expo"
    rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_GOEXPO"
    exit 1
  fi
  if ! grep -q "$f" "$OUT_GOEXPO/.ai/index.md"; then
    echo "  ✗ index ne référence pas $f"
    rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_GOEXPO"
    exit 1
  fi
done
for f in tech-dotnet.md tech-react.md stack-fullstack-dotnet-react.md; do
  if [[ -f "$OUT_GOEXPO/.ai/rules/$f" ]]; then
    echo "  ✗ $f généré pour back_tech=go + front_tech=expo"
    rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_GOEXPO"
    exit 1
  fi
done
if ! ( cd "$OUT_GOEXPO" && bash .ai/scripts/check-shims.sh >/dev/null 2>&1 \
    && bash .ai/scripts/check-ai-references.sh >/dev/null 2>&1 ); then
  echo "  ✗ check-shims ou check-ai-references échoue pour go×expo"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_GOEXPO"
  exit 1
fi
if [[ ! -f "$OUT_FULLSTACK/.ai/rules/stack-auth.md" ]]; then
  echo "  ✗ stack-auth.md absent pour l'ancien tech_profile=fullstack-dotnet-react"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_GOEXPO"
  exit 1
fi
rm -rf "$OUT_GOEXPO"

# Python (core/tech-python-preset) : back_tech=python seul côté back.
OUT_PYBACK="/tmp/ai-context-smoke-pyback-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-pyback \
  --data scope_profile=backend \
  --data back_tech=python \
  "$SRC" "$OUT_PYBACK" >/dev/null
for f in tech-python.md stack-auth.md; do
  if [[ ! -f "$OUT_PYBACK/.ai/rules/$f" ]]; then
    echo "  ✗ $f absent pour back_tech=python"
    rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_PYBACK"
    exit 1
  fi
  if ! grep -q "$f" "$OUT_PYBACK/.ai/index.md"; then
    echo "  ✗ index ne référence pas $f"
    rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_PYBACK"
    exit 1
  fi
done
for f in tech-go.md tech-dotnet.md tech-react.md tech-expo.md stack-fullstack-dotnet-react.md; do
  if [[ -f "$OUT_PYBACK/.ai/rules/$f" ]]; then
    echo "  ✗ $f généré pour back_tech=python"
    rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_PYBACK"
    exit 1
  fi
done
if ! ( cd "$OUT_PYBACK" && bash .ai/scripts/check-shims.sh >/dev/null 2>&1 \
    && bash .ai/scripts/check-ai-references.sh >/dev/null 2>&1 ); then
  echo "  ✗ check-shims ou check-ai-references échoue pour back_tech=python"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_PYBACK"
  exit 1
fi
rm -rf "$OUT_PYBACK"

# Flutter (core/tech-flutter-preset) : front_tech=flutter avec un back Go.
OUT_GOFLUTTER="/tmp/ai-context-smoke-goflutter-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-goflutter \
  --data scope_profile=fullstack \
  --data back_tech=go \
  --data front_tech=flutter \
  "$SRC" "$OUT_GOFLUTTER" >/dev/null
for f in tech-go.md tech-flutter.md stack-auth.md; do
  if [[ ! -f "$OUT_GOFLUTTER/.ai/rules/$f" ]]; then
    echo "  ✗ $f absent pour back_tech=go + front_tech=flutter"
    rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_GOFLUTTER"
    exit 1
  fi
  if ! grep -q "$f" "$OUT_GOFLUTTER/.ai/index.md"; then
    echo "  ✗ index ne référence pas $f"
    rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_GOFLUTTER"
    exit 1
  fi
done
for f in tech-dotnet.md tech-python.md tech-react.md tech-expo.md stack-fullstack-dotnet-react.md; do
  if [[ -f "$OUT_GOFLUTTER/.ai/rules/$f" ]]; then
    echo "  ✗ $f généré pour back_tech=go + front_tech=flutter"
    rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_GOFLUTTER"
    exit 1
  fi
done
if ! ( cd "$OUT_GOFLUTTER" && bash .ai/scripts/check-shims.sh >/dev/null 2>&1 \
    && bash .ai/scripts/check-ai-references.sh >/dev/null 2>&1 ); then
  echo "  ✗ check-shims ou check-ai-references échoue pour go×flutter"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_GOFLUTTER"
  exit 1
fi
rm -rf "$OUT_GOFLUTTER"

copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-lite \
  --data adoption_mode=lite \
  "$SRC" "$OUT_LITE" >/dev/null
if [[ -d "$OUT_LITE/.githooks" ]]; then
  echo "  ✗ mode lite ne doit pas générer .githooks"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_LITE" "$OUT_STRICT"
  exit 1
fi
if [[ -d "$OUT_LITE/.github/workflows" ]]; then
  echo "  ✗ mode lite ne doit pas générer les workflows CI"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_LITE" "$OUT_STRICT"
  exit 1
fi

copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-strict \
  --data adoption_mode=strict \
  --data enable_ci_guard=false \
  "$SRC" "$OUT_STRICT" >/dev/null
if [[ ! -d "$OUT_STRICT/.github/workflows" ]]; then
  echo "  ✗ mode strict doit conserver les workflows CI même avec enable_ci_guard=false"
  rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_LITE" "$OUT_STRICT"
  exit 1
fi

rm -rf "$OUT_DOTNET" "$OUT_REACT" "$OUT_FULLSTACK" "$OUT_LITE" "$OUT_STRICT"
echo "  ✓ profils dotnet/react/fullstack (tech_profile hérité), go×expo, python et go×flutter (back_tech/front_tech) + modes adoption lite/strict OK"

echo
echo "[28b/28] combinaisons scope_profile × tech_profile (couverture matrice)"
# Couvre 4 combinaisons additionnelles (au-delà des 4 déjà couvertes via fullstack×*) :
#   minimal × generic        : product + aucun back/front/architecture/security
#   backend × dotnet         : back+architecture+security (pas front), tech-dotnet
#   minimal × react-next     : product + pas de scope dev métier, tech-react présent
#   custom × generic         : minimal scopes, pas de tech profile
combos=(
  "minimal:generic"
  "backend:dotnet-clean-cqrs"
  "minimal:react-next"
  "custom:generic"
)
for combo in "${combos[@]}"; do
  scope="${combo%%:*}"
  tech="${combo##*:}"
  combo_out="/tmp/ai-context-smoke-${scope}-${tech}-$$"
  copier copy --defaults --trust --data "$TOUS_MODULES" \
    --data project_name="smoke-${scope}-${tech}" \
    --data scope_profile="$scope" \
    --data tech_profile="$tech" \
    "$SRC" "$combo_out" >/dev/null

  # Tous les profils ont core+quality+workflow+product
  for required in core.md quality.md workflow.md product.md; do
    if [[ ! -f "$combo_out/.ai/rules/$required" ]]; then
      echo "  ✗ $combo : $required absent (toujours requis)"
      rm -rf "$combo_out"
      exit 1
    fi
  done

  # check-shims doit passer sur chaque combo (sanity)
  if ! ( cd "$combo_out" && bash .ai/scripts/check-shims.sh >/dev/null 2>&1 ); then
    echo "  ✗ $combo : check-shims fail"
    ( cd "$combo_out" && bash .ai/scripts/check-shims.sh )
    rm -rf "$combo_out"
    exit 1
  fi

  # minimal et custom : pas de scopes dev métier (back/front/architecture/security/handoff)
  if [[ "$scope" == "minimal" || "$scope" == "custom" ]]; then
    for forbidden in back.md front.md architecture.md security.md handoff.md; do
      if [[ -f "$combo_out/.ai/rules/$forbidden" ]]; then
        echo "  ✗ $combo : $forbidden ne devrait pas être généré"
        rm -rf "$combo_out"
        exit 1
      fi
    done
  fi

  # backend : back+architecture+security+handoff oui, front non
  if [[ "$scope" == "backend" ]]; then
    for required in back.md architecture.md security.md handoff.md; do
      if [[ ! -f "$combo_out/.ai/rules/$required" ]]; then
        echo "  ✗ $combo : $required absent"
        rm -rf "$combo_out"
        exit 1
      fi
    done
    if [[ -f "$combo_out/.ai/rules/front.md" ]]; then
      echo "  ✗ $combo : front.md ne devrait pas être généré (backend uniquement)"
      rm -rf "$combo_out"
      exit 1
    fi
  fi

  # tech-dotnet uniquement si tech_profile inclut dotnet
  if [[ "$tech" == "dotnet-clean-cqrs" || "$tech" == "fullstack-dotnet-react" ]]; then
    if [[ ! -f "$combo_out/.ai/rules/tech-dotnet.md" ]]; then
      echo "  ✗ $combo : tech-dotnet.md absent"
      rm -rf "$combo_out"
      exit 1
    fi
  else
    if [[ -f "$combo_out/.ai/rules/tech-dotnet.md" ]]; then
      echo "  ✗ $combo : tech-dotnet.md ne devrait pas être généré"
      rm -rf "$combo_out"
      exit 1
    fi
  fi

  # tech-react uniquement si tech_profile inclut react
  if [[ "$tech" == "react-next" || "$tech" == "fullstack-dotnet-react" ]]; then
    if [[ ! -f "$combo_out/.ai/rules/tech-react.md" ]]; then
      echo "  ✗ $combo : tech-react.md absent"
      rm -rf "$combo_out"
      exit 1
    fi
  else
    if [[ -f "$combo_out/.ai/rules/tech-react.md" ]]; then
      echo "  ✗ $combo : tech-react.md ne devrait pas être généré"
      rm -rf "$combo_out"
      exit 1
    fi
  fi

  rm -rf "$combo_out"
done
echo "  ✓ 4 combinaisons (minimal×generic, backend×dotnet, minimal×react, custom×generic) OK"
echo "  ℹ couverture matrice : 8/16 combinaisons exercées (incluant les 4 via fullstack×*)"

# Cursor MDC scopés : back.mdc et front.mdc rendus si cursor + scope présent
combo_cursor="/tmp/ai-context-smoke-cursor-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-cursor \
  --data scope_profile=fullstack \
  --data agents='["claude","cursor"]' \
  "$SRC" "$combo_cursor" >/dev/null
for mdc in back.mdc front.mdc; do
  if [[ ! -f "$combo_cursor/.cursor/rules/$mdc" ]]; then
    echo "  ✗ .cursor/rules/$mdc absent (cursor + fullstack)"
    rm -rf "$combo_cursor"
    exit 1
  fi
done
# protocol-reminder.mdc retiré : Cursor lit AGENTS.md nativement (registre confirmed)
if [[ -f "$combo_cursor/.cursor/rules/protocol-reminder.mdc" ]]; then
  echo "  ✗ protocol-reminder.mdc encore généré (shim retiré — AGENTS.md natif)"
  rm -rf "$combo_cursor"
  exit 1
fi
# back.mdc et front.mdc doivent avoir un frontmatter globs:
for mdc in back.mdc front.mdc; do
  if ! grep -q "^globs:" "$combo_cursor/.cursor/rules/$mdc"; then
    echo "  ✗ .cursor/rules/$mdc sans frontmatter globs:"
    rm -rf "$combo_cursor"
    exit 1
  fi
done
rm -rf "$combo_cursor"

# Sans cursor dans agents : pas de .cursor/ du tout
combo_nocursor="/tmp/ai-context-smoke-nocursor-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-nocursor \
  --data agents='["claude"]' \
  "$SRC" "$combo_nocursor" >/dev/null
if [[ -d "$combo_nocursor/.cursor" ]]; then
  echo "  ✗ .cursor/ généré alors que cursor pas dans agents"
  rm -rf "$combo_nocursor"
  exit 1
fi
rm -rf "$combo_nocursor"

# cursor + minimal (sans back/front) : aucun .mdc applicable => pas de .cursor du tout
combo_minimal="/tmp/ai-context-smoke-cursor-minimal-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-cursor-minimal \
  --data scope_profile=minimal \
  --data agents='["claude","cursor"]' \
  "$SRC" "$combo_minimal" >/dev/null
if [[ -d "$combo_minimal/.cursor" ]]; then
  echo "  ✗ .cursor/ généré en minimal alors qu'aucun .mdc scopé ne s'applique (AGENTS.md natif suffit)"
  rm -rf "$combo_minimal"
  exit 1
fi
rm -rf "$combo_minimal"
echo "  ✓ Cursor : back/front.mdc scopés par globs uniquement ; .cursor absent sans scope applicable"

echo
echo "[28c/28] copier update : propagation v0.11.0 → HEAD préserve fichiers custom"
UPD_OUT="/tmp/ai-context-smoke-update-$$"

# Scaffold initial sur v0.11.0 (avant les corrections P0+P1+P2 + R1)
if ! git -C "$REPO" show-ref --tags --verify --quiet refs/tags/v0.11.0; then
  echo "  ✗ tag v0.11.0 absent : impossible de tester copier update"
  echo "    En CI, actions/checkout doit utiliser fetch-depth: 0."
  exit 1
fi
if ! copier copy --defaults --trust --vcs-ref=v0.11.0 \
    --data project_name=smoke-update \
    --data scope_profile=fullstack \
    --data agents='["claude","cursor","copilot"]' \
    "$REPO" "$UPD_OUT" >/dev/null 2>&1; then
  echo "  ✗ copier copy v0.11.0 a échoué"
  rm -rf "$UPD_OUT"
  exit 1
fi

  # Sanity v0.11.0 : aic-undo.sh n'existe pas encore (introduit dans R2)
  pre_undo_exists=0
  [[ -f "$UPD_OUT/.ai/scripts/aic-undo.sh" ]] && pre_undo_exists=1
  pre_cursor_protocol=0
  [[ -f "$UPD_OUT/.cursor/rules/protocol-reminder.mdc" ]] && pre_cursor_protocol=1
  pre_copilot_shim=0
  [[ -f "$UPD_OUT/.github/copilot-instructions.md" ]] && pre_copilot_shim=1

  # Fichier user hors périmètre template — doit survivre au update.
  # Il est versionné car Copier refuse d'updater un sous-projet dirty.
  echo "# Custom user file (test copier update)" > "$UPD_OUT/MY_CUSTOM.md"
  mkdir -p "$UPD_OUT/.docs/features/back"
  cat > "$UPD_OUT/.docs/features/back/legacy-owned.md" <<'FEAT'
---
id: legacy-owned
scope: back
title: Legacy project-owned
status: active
type: feature
depends_on: []
touches: []
---

# Legacy project-owned
FEAT
  legacy_feature_before="$(cksum "$UPD_OUT/.docs/features/back/legacy-owned.md")"
  mkdir -p "$UPD_OUT/.ai/project"
  cat > "$UPD_OUT/.ai/project/config.yml" <<'YAML'
context:
  retrieval:
    additional_roots:
      - .internal/audits
YAML
  project_config_before="$(cksum "$UPD_OUT/.ai/project/config.yml")"

  # copier update ne fonctionne que dans un sous-projet git-tracké. Certaines
  # versions de Copier ne matérialisent pas l'answers file sur ce scénario local ;
  # on le rend explicite pour tester l'upgrade, pas le mécanisme de réponses.
  if [[ ! -f "$UPD_OUT/.copier-answers.yml" ]]; then
    template_path="$REPO"
    case "${OSTYPE:-}" in msys*|cygwin*) template_path="$(cygpath -m "$REPO")" ;; esac
    cat > "$UPD_OUT/.copier-answers.yml" <<EOF
# Changes here will be overwritten by Copier
_commit: v0.11.0
_src_path: $template_path
project_name: smoke-update
EOF
  fi
  if [[ ! -d "$UPD_OUT/.git" ]]; then
    git -C "$UPD_OUT" init >/dev/null
  fi
  # Le scénario doit rester autonome sur les runners CI sans identité Git globale.
  # Configuration strictement locale au dépôt jetable, sans modifier l'environnement.
  git -C "$UPD_OUT" config user.email "smoke-test@ai-context.invalid"
  git -C "$UPD_OUT" config user.name "ai_context smoke-test"
  git -C "$UPD_OUT" add . >/dev/null
  git -C "$UPD_OUT" commit -m "test: scaffold v0.11.0" >/dev/null

  # Update vers HEAD (scénario Git réel, volontairement basé sur le repo tagué)
  update_log="/tmp/ai-context-copier-update-$$.log"
  if ! ( cd "$UPD_OUT" && copier update --defaults --trust --vcs-ref=HEAD --conflict=rej -A >"$update_log" 2>&1 ); then
    # Copier 9.x sur Python 3.14 peut crasher dans son _cleanup (rmtree du clone
    # temporaire .git/objects : OSError "Directory not empty") APRÈS avoir appliqué
    # l'update. Ce n'est pas un échec d'update — on tolère cette signature précise
    # uniquement ; tout autre échec reste bloquant (cf. décision 2026-05-03 : pas
    # de masquage par `|| true`). Les assertions d'outcome ci-dessous (fichier
    # custom préservé, check-shims, propagation aic-undo.sh) restent le verdict.
    if grep -q "Updating to template version" "$update_log" \
       && grep -qE "_cleanup|Directory not empty|copier\._vcs\.clone" "$update_log"; then
      echo "  ⚠ copier update : crash de cleanup post-update toléré (copier+py3.14 ; outcome vérifié ci-dessous)"
    else
      echo "  ✗ copier update v0.11.0 → HEAD a échoué"
      sed -n '1,160p' "$update_log"
      rm -rf "$UPD_OUT"
      exit 1
    fi
  fi
  # Migration native _migrations (copier.yml) : doit se jouer en franchissant la
  # borne v0.14.0 (from=v0.11.0 < 0.14.0 <= to=HEAD). Volontairement non bloquante
  # (`|| true` dans copier.yml) : ce scénario produit de vrais .rej (préflight
  # bloqué), donc on vérifie seulement qu'elle a été invoquée, pas son verdict.
  native_migration_fired=0
  grep -q "migrations post-Copier" "$update_log" && native_migration_fired=1
  rm -f "$update_log"

  conflict_markers="/tmp/ai-context-copier-inline-conflicts-$$.log"
  find "$UPD_OUT" -path "$UPD_OUT/.git" -prune -o -type f ! -name "*.rej" -print |
    while IFS= read -r conflict_file; do
      grep -n '^<<<<<<< ' "$conflict_file" 2>/dev/null | sed "s#^#$conflict_file:#" || true
    done > "$conflict_markers"
  if [[ -s "$conflict_markers" ]]; then
    echo "  ✗ copier update a laissé des marqueurs de conflit inline"
    sed -n '1,80p' "$conflict_markers"
    rm -f "$conflict_markers"
    rm -rf "$UPD_OUT"
    exit 1
  fi
  rm -f "$conflict_markers"

  if [[ ! -f "$UPD_OUT/MY_CUSTOM.md" ]]; then
    echo "  ✗ MY_CUSTOM.md (fichier user) disparu après copier update"
    rm -rf "$UPD_OUT"
    exit 1
  fi
  if [[ "$(cat "$UPD_OUT/MY_CUSTOM.md")" != "# Custom user file (test copier update)" ]]; then
    echo "  ✗ MY_CUSTOM.md modifié alors qu'il est hors template"
    cat "$UPD_OUT/MY_CUSTOM.md"
    rm -rf "$UPD_OUT"
    exit 1
  fi
  if [[ "$legacy_feature_before" != "$(cksum "$UPD_OUT/.docs/features/back/legacy-owned.md")" ]]; then
    echo "  ✗ copier update a modifié une fiche project-owned"
    rm -rf "$UPD_OUT"
    exit 1
  fi
  if [[ "$project_config_before" != "$(cksum "$UPD_OUT/.ai/project/config.yml")" ]]; then
    echo "  ✗ copier update a modifié .ai/project/config.yml"
    rm -rf "$UPD_OUT"
    exit 1
  fi
  if [[ -e "$UPD_OUT/.docs/features/index.md" ]]; then
    echo "  ✗ copier update a généré implicitement les index project-owned"
    rm -rf "$UPD_OUT"
    exit 1
  fi
  if [[ ! -f "$UPD_OUT/.ai/scripts/migrate-okf-indexes.sh" ]]; then
    echo "  ✗ copier update n'a pas livré la migration okf-indexes"
    rm -rf "$UPD_OUT"
    exit 1
  fi
  update_check_out="$(cd "$UPD_OUT" && bash .ai/scripts/check-features.sh --no-write 2>&1)" || {
    echo "  ✗ check-features casse la CI pendant la fenêtre warn-only"
    printf '%s\n' "$update_check_out"
    rm -rf "$UPD_OUT"
    exit 1
  }
  if ! printf '%s' "$update_check_out" | grep 'warn-only vN' >/dev/null; then
    echo "  ✗ check-features ne signale pas la migration okf-indexes en warn-only"
    rm -rf "$UPD_OUT"
    exit 1
  fi
  ( cd "$UPD_OUT" && bash .ai/scripts/aic.sh migrate okf-indexes --apply >/dev/null )
  if [[ ! -f "$UPD_OUT/.docs/features/index.md" || ! -f "$UPD_OUT/.docs/features/back/index.md" ]]; then
    echo "  ✗ migration explicite okf-indexes incomplète après copier update"
    rm -rf "$UPD_OUT"
    exit 1
  fi
  upgrade_indexes_before="$(cksum "$UPD_OUT/.docs/features/index.md" "$UPD_OUT/.docs/features/back/index.md")"
  upgrade_second_out="$(cd "$UPD_OUT" && bash .ai/scripts/aic.sh migrate okf-indexes --apply)"
  if [[ "$upgrade_indexes_before" != "$(cksum "$UPD_OUT/.docs/features/index.md" "$UPD_OUT/.docs/features/back/index.md")" ]] \
     || ! printf '%s' "$upgrade_second_out" | grep '0 changement(s) appliqué(s)' >/dev/null; then
    echo "  ✗ second passage okf-indexes non idempotent après copier update"
    rm -rf "$UPD_OUT"
    exit 1
  fi

  # Le rollback documenté par git revert retire uniquement les index générés,
  # sans toucher la fiche legacy project-owned ni le runtime livré par Copier.
  git -C "$UPD_OUT" add .docs/features/index.md .docs/features/back/index.md
  git -C "$UPD_OUT" commit -qm "chore: index OKF générés"
  git -C "$UPD_OUT" revert --no-edit HEAD >/dev/null
  if [[ -e "$UPD_OUT/.docs/features/index.md" || -e "$UPD_OUT/.docs/features/back/index.md" ]]; then
    echo "  ✗ git revert ne retire pas proprement les index générés"
    rm -rf "$UPD_OUT"
    exit 1
  fi
  if [[ "$legacy_feature_before" != "$(cksum "$UPD_OUT/.docs/features/back/legacy-owned.md")" ]]; then
    echo "  ✗ rollback des index a modifié la fiche project-owned"
    rm -rf "$UPD_OUT"
    exit 1
  fi
  ( cd "$UPD_OUT" && bash .ai/scripts/aic.sh migrate okf-indexes --apply >/dev/null )

  # Sanity : check-shims passe encore après update
  if ! ( cd "$UPD_OUT" && bash .ai/scripts/check-shims.sh >/dev/null 2>&1 ); then
    echo "  ✗ check-shims fail après copier update"
    ( cd "$UPD_OUT" && bash .ai/scripts/check-shims.sh )
    rm -rf "$UPD_OUT"
    exit 1
  fi

  # Si HEAD contient aic-undo.sh, vérifier qu'il a été propagé (test conditionné
  # à la disponibilité du script dans le commit testé — utile sur HEAD post-R2)
  if [[ "$pre_undo_exists" -eq 0 ]] && [[ -f "$REPO/.ai/scripts/aic-undo.sh" ]]; then
    if [[ ! -f "$UPD_OUT/.ai/scripts/aic-undo.sh" ]]; then
      echo "  ✗ aic-undo.sh présent dans le repo mais pas propagé via copier update"
      rm -rf "$UPD_OUT"
      exit 1
    fi
  fi

  # Copier update ne supprime pas les fichiers retirés du template. Le chemin de
  # migration des shims élagués est donc documenté et testé : ils peuvent rester
  # comme résidus utilisateur, mais ne sont plus régénérés sur un scaffold neuf.
  if [[ "$pre_cursor_protocol" -eq 1 && ! -f "$UPD_OUT/.cursor/rules/protocol-reminder.mdc" ]]; then
    echo "  ✗ protocol-reminder.mdc supprimé implicitement pendant copier update (comportement non documenté)"
    rm -rf "$UPD_OUT"
    exit 1
  fi
  if [[ "$pre_copilot_shim" -eq 1 && ! -f "$UPD_OUT/.github/copilot-instructions.md" ]]; then
    echo "  ✗ copilot-instructions.md supprimé implicitement pendant copier update (comportement non documenté)"
    rm -rf "$UPD_OUT"
    exit 1
  fi

  if [[ "$native_migration_fired" -ne 1 ]]; then
    echo "  ✗ migration native _migrations (v0.14.0) non jouée pendant copier update v0.11.0 → HEAD"
    rm -rf "$UPD_OUT"
    exit 1
  fi

  rm -rf "$UPD_OUT"
  echo "  ✓ copier update v0.11.0 → HEAD : fichiers project-owned préservés + migration okf-indexes opt-in + migration native v0.14.0 jouée"

echo
echo "[28d/28] hooks Codex natifs : .codex/hooks.json généré par défaut, opt-out via enable_codex_hooks=false"
# Défaut (codex sélectionné, enable_codex_hooks=true par défaut depuis 2026-08-07) :
# hooks générés, valides et conformes au contrat sur le scaffold par défaut
if [[ ! -f "$OUT/.codex/hooks.json" ]]; then
  echo "  ✗ .codex/hooks.json absent du scaffold par défaut (codex sélectionné ⇒ hooks générés)"
  exit 1
fi
if ! jq empty "$OUT/.codex/hooks.json" >/dev/null 2>&1; then
  echo "  ✗ .codex/hooks.json n'est pas un JSON valide"
  exit 1
fi
for ev in UserPromptSubmit Stop; do
  if ! jq -e --arg ev "$ev" '.hooks[$ev] | type == "array" and length > 0' \
      "$OUT/.codex/hooks.json" >/dev/null 2>&1; then
    echo "  ✗ .codex/hooks.json : événement $ev absent ou vide"
    exit 1
  fi
done
# Chaque hook command doit porter un timeout explicite (contrat codex-hooks-parity)
if jq -e '[.. | objects | select(.type? == "command") | select((.timeout? // 0) <= 0)] | length > 0' \
    "$OUT/.codex/hooks.json" >/dev/null 2>&1; then
  echo "  ✗ .codex/hooks.json : hook command sans timeout explicite"
  exit 1
fi
# Validation officielle du contrat sur le scaffold par défaut
if ! ( cd "$OUT" && bash .ai/scripts/check-agent-config.sh ) >/dev/null 2>&1; then
  echo "  ✗ check-agent-config fail sur le scaffold par défaut avec hooks Codex"
  ( cd "$OUT" && bash .ai/scripts/check-agent-config.sh ) || true
  exit 1
fi

# Opt-out explicite (enable_codex_hooks=false) : pas de .codex/
combo_codexhooks="/tmp/ai-context-smoke-codexhooks-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-codexhooks \
  --data enable_codex_hooks=false \
  "$SRC" "$combo_codexhooks" >/dev/null
if [[ -d "$combo_codexhooks/.codex" ]]; then
  echo "  ✗ .codex/ généré malgré enable_codex_hooks=false (opt-out cassé)"
  rm -rf "$combo_codexhooks"
  exit 1
fi
rm -rf "$combo_codexhooks"

# enable_codex_hooks=true SANS codex dans agents : pas de .codex/
combo_nocodex="/tmp/ai-context-smoke-nocodexhooks-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-nocodexhooks \
  --data agents='["claude"]' \
  --data enable_codex_hooks=true \
  "$SRC" "$combo_nocodex" >/dev/null
if [[ -d "$combo_nocodex/.codex" ]]; then
  echo "  ✗ .codex/ généré alors que codex n'est pas dans agents"
  rm -rf "$combo_nocodex"
  exit 1
fi
rm -rf "$combo_nocodex"
echo "  ✓ hooks Codex : défaut + opt-out respectés, hooks.json conforme (événements, timeouts, check-agent-config)"

echo
echo "[28e/28] shim Copilot opt-out : AGENTS.md natif par défaut, compat via enable_copilot_shim"
combo_copilot="/tmp/ai-context-smoke-copilot-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-copilot \
  --data agents='["claude","copilot"]' \
  "$SRC" "$combo_copilot" >/dev/null
if [[ -f "$combo_copilot/.github/copilot-instructions.md" ]]; then
  echo "  ✗ copilot-instructions.md généré par défaut alors que enable_copilot_shim=false"
  rm -rf "$combo_copilot"
  exit 1
fi
# Le scaffold doit porter ses réponses : c'est ce qui rend copilot détectable
# par check-shims (sinon fallback par présence de fichiers = chemin registre mort).
if [[ ! -f "$combo_copilot/.copier-answers.yml" ]]; then
  echo "  ✗ .copier-answers.yml absent du scaffold (le chemin registre de check-shims ne peut pas s'exercer)"
  rm -rf "$combo_copilot"
  exit 1
fi
shims_out="$(cd "$combo_copilot" && bash .ai/scripts/check-shims.sh 2>&1)" || {
  echo "  ✗ check-shims fail sur scaffold copilot sans shim dédié (natif confirmé au registre)"
  echo "$shims_out"
  rm -rf "$combo_copilot"
  exit 1
}
if ! grep -q "copilot : shim dédié absent" <<<"$shims_out"; then
  echo "  ✗ check-shims n'a pas exercé le chemin registre (message de skip copilot absent)"
  echo "$shims_out"
  rm -rf "$combo_copilot"
  exit 1
fi
rm -rf "$combo_copilot"

combo_copilot_shim="/tmp/ai-context-smoke-copilotshim-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-copilotshim \
  --data agents='["claude","copilot"]' \
  --data enable_copilot_shim=true \
  "$SRC" "$combo_copilot_shim" >/dev/null
if [[ ! -f "$combo_copilot_shim/.github/copilot-instructions.md" ]]; then
  echo "  ✗ copilot-instructions.md absent malgré enable_copilot_shim=true"
  rm -rf "$combo_copilot_shim"
  exit 1
fi
if ! ( cd "$combo_copilot_shim" && bash .ai/scripts/check-shims.sh ) >/dev/null 2>&1; then
  echo "  ✗ check-shims fail avec le shim compat Copilot présent"
  ( cd "$combo_copilot_shim" && bash .ai/scripts/check-shims.sh ) || true
  rm -rf "$combo_copilot_shim"
  exit 1
fi
rm -rf "$combo_copilot_shim"
echo "  ✓ shim Copilot : absent par défaut (AGENTS.md natif), généré et validé avec enable_copilot_shim=true"

echo
echo "[28f/28] check-shims templatisé : les scopes du profil sont bien vérifiés (anti dé-templatisation)"
# Régression : le miroir jinja de check-shims doit garder la boucle scopes —
# un rendu backend dont on supprime une règle de scope doit FAIL.
combo_scopes="/tmp/ai-context-smoke-scopes-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-scopes \
  --data scope_profile=backend \
  "$SRC" "$combo_scopes" >/dev/null
if ! grep -q "smoke-scopes" "$combo_scopes/.ai/scripts/check-shims.sh"; then
  echo "  ✗ check-shims rendu sans le project_name du consommateur (miroir dé-templatisé ?)"
  rm -rf "$combo_scopes"
  exit 1
fi
rm "$combo_scopes/.ai/rules/back.md"
if ( cd "$combo_scopes" && bash .ai/scripts/check-shims.sh ) >/dev/null 2>&1; then
  echo "  ✗ check-shims PASS alors que .ai/rules/back.md est supprimé (CANONICAL ne suit pas les scopes du profil)"
  rm -rf "$combo_scopes"
  exit 1
fi
rm -rf "$combo_scopes"
echo "  ✓ check-shims suit les scopes du profil rendu (backend sans back.md → FAIL)"

echo
echo "[28g/28] matrice agents : cursor seul ; gemini déprécié (accepté, ne génère rien)"
# cursor seul, sans claude/codex — AGENTS.md natif + .mdc scopés, aucun autre shim.
combo_cursor_only="/tmp/ai-context-smoke-cursoronly-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-cursor-only \
  --data scope_profile=fullstack \
  --data agents='["cursor"]' \
  "$SRC" "$combo_cursor_only" >/dev/null
for absent in CLAUDE.md GEMINI.md .claude .agents .github/copilot-instructions.md; do
  if [[ -e "$combo_cursor_only/$absent" ]]; then
    echo "  ✗ $absent généré alors que agents=[cursor] seul"
    rm -rf "$combo_cursor_only"
    exit 1
  fi
done
for present in AGENTS.md .cursor/rules/back.mdc .cursor/rules/front.mdc; do
  if [[ ! -e "$combo_cursor_only/$present" ]]; then
    echo "  ✗ $present absent alors que agents=[cursor] seul + scope fullstack"
    rm -rf "$combo_cursor_only"
    exit 1
  fi
done
if ! ( cd "$combo_cursor_only" && bash .ai/scripts/check-shims.sh ) >/dev/null 2>&1; then
  echo "  ✗ check-shims fail sur scaffold cursor seul"
  ( cd "$combo_cursor_only" && bash .ai/scripts/check-shims.sh ) || true
  rm -rf "$combo_cursor_only"
  exit 1
fi
rm -rf "$combo_cursor_only"

# `gemini` est DÉPRÉCIÉ en v1.0, pas retiré des choix : la valeur reste ACCEPTÉE
# (sinon Copier jette la réponse entière et applique le défaut — perte silencieuse
# des autres agents chez un consommateur existant, vérifié empiriquement), mais
# elle ne doit plus générer AUCUN artefact.
combo_gemini_dep="/tmp/ai-context-smoke-geminidep-$$"
if ! copier copy --defaults --trust --data "$TOUS_MODULES" \
    --data project_name=smoke-gemini-deprecated \
    --data agents='["cursor","gemini"]' \
    --data scope_profile=fullstack \
    "$SRC" "$combo_gemini_dep" >/dev/null 2>&1; then
  echo "  ✗ agents=[cursor,gemini] refusé : la valeur dépréciée doit rester valide"
  echo "    (sinon copier update réinitialise la réponse agents au défaut)"
  rm -rf "$combo_gemini_dep"
  exit 1
fi
if [[ -e "$combo_gemini_dep/GEMINI.md" ]]; then
  echo "  ✗ GEMINI.md rendu alors que gemini est déprécié (aucun artefact attendu)"
  rm -rf "$combo_gemini_dep"
  exit 1
fi
# L'agent valide sélectionné à côté doit, lui, être servi normalement.
if [[ ! -d "$combo_gemini_dep/.cursor" ]]; then
  echo "  ✗ .cursor absent alors que cursor est sélectionné avec gemini"
  rm -rf "$combo_gemini_dep"
  exit 1
fi
if ! ( cd "$combo_gemini_dep" && bash .ai/scripts/check-shims.sh ) >/dev/null 2>&1; then
  echo "  ✗ check-shims échoue sur un scaffold contenant la valeur dépréciée gemini"
  ( cd "$combo_gemini_dep" && bash .ai/scripts/check-shims.sh ) || true
  rm -rf "$combo_gemini_dep"
  exit 1
fi
rm -rf "$combo_gemini_dep"
if [[ -e "$SRC/template/GEMINI.md.jinja" ]]; then
  echo "  ✗ template/GEMINI.md.jinja encore présent (doit être supprimé en v1.0)"
  exit 1
fi
echo "  ✓ cursor seul OK ; gemini déprécié accepté mais ne génère rien"

echo
echo "[bonus] big-mesh : budget tokens + focus graph-aware"
# Génère 30 features back + 30 features front + dépendances pour stresser
# l'inventaire compact. Sans focus, les titres sont masqués et la liste bornée ;
# avec focus explicite, les titres redeviennent disponibles pour travailler.
OUT_BIG="/tmp/ai-context-smoke-big-$$"
copier copy --defaults --trust --data "$TOUS_MODULES" \
  --data project_name=smoke-big \
  --data scope_profile=fullstack \
  "$SRC" "$OUT_BIG" >/dev/null
mkdir -p "$OUT_BIG/.docs/features/back" "$OUT_BIG/.docs/features/front"
for i in $(seq 1 30); do
  front_depends_on=" []"
  if [[ "$i" -le 10 ]]; then
    front_depends_on="
  - back/big-back-$i"
  fi
  cat > "$OUT_BIG/.docs/features/back/big-back-$i.md" <<FEAT
---
id: big-back-$i
scope: back
title: Big back $i
status: active
depends_on: []
touches:
  - src/back-$i/**
---
FEAT
  cat > "$OUT_BIG/.docs/features/front/big-front-$i.md" <<FEAT
---
id: big-front-$i
scope: front
title: Big front $i
status: active
depends_on:$front_depends_on
touches:
  - app/front-$i/**
---
FEAT
done
( cd "$OUT_BIG" && bash .ai/scripts/build-feature-index.sh --write >/dev/null )

big_full_out=$( cd "$OUT_BIG" && bash .ai/scripts/pre-turn-reminder.sh 2>/dev/null )
big_focused_out=$( cd "$OUT_BIG" && AI_CONTEXT_FOCUS=back bash .ai/scripts/pre-turn-reminder.sh 2>/dev/null )
big_full=$(printf '%s' "$big_full_out" | wc -c | tr -d ' ')
big_focused=$(printf '%s' "$big_focused_out" | wc -c | tr -d ' ')

if [[ "$big_full" -gt 5000 ]]; then
  echo "  ✗ pre-turn-reminder compact=$big_full chars > 5000"
  rm -rf "$OUT_BIG"
  exit 1
fi
if grep -q "Big back" <<<"$big_full_out"; then
  echo "  ✗ les titres détaillés restent injectés sans focus"
  rm -rf "$OUT_BIG"
  exit 1
fi
echo "  ✓ pre-turn-reminder compact = $big_full chars (≤5000, sans titres)"

if ! grep -q "Big back" <<<"$big_focused_out"; then
  echo "  ✗ AI_CONTEXT_FOCUS=back n'affiche pas les titres détaillés"
  rm -rf "$OUT_BIG"
  exit 1
fi
echo "  ✓ AI_CONTEXT_FOCUS rend les titres disponibles (compact=$big_full, focus=$big_focused)"

# Vérifie que max_tokens_warn déclenche bien le warning stderr
warn_out=$( cd "$OUT_BIG" \
  && yq -i '.context.max_tokens_warn = 100' .ai/config.yml \
  && bash .ai/scripts/pre-turn-reminder.sh >/dev/null 2>&1; \
  cd "$OUT_BIG" && bash .ai/scripts/pre-turn-reminder.sh 2>&1 >/dev/null )
if ! grep -q "max_tokens_warn" <<<"$warn_out"; then
  echo "  ✗ max_tokens_warn ne déclenche pas le warning"
  echo "$warn_out"
  rm -rf "$OUT_BIG"
  exit 1
fi
echo "  ✓ context.max_tokens_warn déclenche le warning attendu"

rm -rf "$OUT_BIG"

echo
echo "✅ smoke-test PASS"
