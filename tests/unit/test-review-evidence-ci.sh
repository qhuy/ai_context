#!/bin/bash
# test-review-evidence-ci.sh — Avertissement de preuve de revue sur toutes les PR Git.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-review-evidence-ci.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() {
  echo "  ✗ $*" >&2
  exit 1
}

echo "═══ test-review-evidence-ci ═══"

# Contrat durable : les déclencheurs structurels restent séparés de la revue.
# Ne pas comparer à HEAD : cela refuserait une édition locale légitime et
# deviendrait tautologique en CI après commit.
for existing in \
  .github/workflows/ai-context-check.yml \
  template/.github/workflows/ai-context-check.yml.jinja; do
  grep -q '^  push:$' "$repo_root/$existing" \
    || fail "$existing : déclencheur push absent"
  grep -q '^  pull_request:$' "$repo_root/$existing" \
    || fail "$existing : déclencheur pull_request absent"
  [[ "$(grep -c '^    paths:$' "$repo_root/$existing")" -eq 2 ]] \
    || fail "$existing : filtres des déclencheurs structurels absents"
  ! grep -q 'check-review-evidence' "$repo_root/$existing" \
    || fail "$existing : la vérification de revue doit rester dans son propre workflow"
  [[ "$(grep -c "^      - '.github/workflows/review-evidence.yml'$" "$repo_root/$existing")" -eq 2 ]] \
    || fail "$existing : une modification du workflow de revue doit déclencher la CI structurelle"
done
grep -q "^      - '.github/workflows/review-evidence.yml'$" "$repo_root/.github/workflows/template-smoke-test.yml" \
  || fail "template-smoke-test.yml : une modification du workflow de revue doit lancer les tests"
echo "  ✓ workflow structurel distinct : push, pull_request et filtres conservés, workflow de revue surveillé"

copier_bin="$(command -v copier || true)"
if [[ -z "$copier_bin" ]]; then
  echo "  ⚠ copier introuvable — rendus Copier et comportement ignorés"
  echo "✅ test-review-evidence-ci (statique)"
  exit 0
fi

# Copier rend depuis HEAD quand la source est un dépôt Git. Une copie sans .git
# force donc le rendu du working tree que ce test doit vérifier.
src="$tmp/src"
rsync -a --exclude='.git' "$repo_root/" "$src/"

render() {
  local name="$1"
  local mode="$2"
  local provider="$3"
  local ci_guard="$4"
  local out="$tmp/out-$name"

  if ! "$copier_bin" copy --defaults --trust \
    --data 'modules=["contrats","procedures","relectures"]' \
    --data project_name="review-evidence-$name" \
    --data project_description='fixture test review evidence CI' \
    --data adoption_mode="$mode" \
    --data vcs_provider="$provider" \
    --data enable_ci_guard="$ci_guard" \
    "$src" "$out" >"$tmp/$name.log" 2>&1; then
    sed -n '1,60p' "$tmp/$name.log" >&2
    fail "rendu Copier échoué ($name)"
  fi
}

render enabled standard git true
render disabled standard git false
render strict strict git false
render lite lite git true
render tfvc standard tfvc true

workflow_enabled="$tmp/out-enabled/.github/workflows/review-evidence.yml"
workflow_strict="$tmp/out-strict/.github/workflows/review-evidence.yml"
[[ -f "$workflow_enabled" ]] || fail "workflow absent avec CI Git activée"
[[ -f "$workflow_strict" ]] || fail "workflow absent en mode strict avec enable_ci_guard=false"
cmp -s "$repo_root/.github/workflows/review-evidence.yml" "$workflow_enabled" \
  || fail "le workflow dogfood diffère du rendu Copier Git standard"
[[ -f "$tmp/out-enabled/.github/workflows/ai-context-check.yml" ]] \
  || fail "workflow structurel absent du rendu Git activé"

[[ ! -e "$tmp/out-disabled/.github/workflows/review-evidence.yml" ]] \
  || fail "workflow rendu avec CI standard désactivée"
[[ ! -d "$tmp/out-disabled/.github/workflows" ]] \
  || fail "condition historique enable_ci_guard modifiée"
[[ ! -e "$tmp/out-lite/.github/workflows/review-evidence.yml" ]] \
  || fail "workflow rendu en mode lite"
[[ ! -d "$tmp/out-lite/.github/workflows" ]] \
  || fail "condition historique du mode lite modifiée"
[[ ! -e "$tmp/out-tfvc/.github/workflows/review-evidence.yml" ]] \
  || fail "workflow Git rendu pour TFVC"
[[ -f "$tmp/out-tfvc/.github/workflows/ai-context-check.yml" ]] \
  || fail "l'exclusion TFVC a modifié le workflow structurel existant"
echo "  ✓ matrice Copier : Git activé/désactivé, strict, lite et TFVC"

for workflow in "$workflow_enabled" "$workflow_strict"; do
  grep -q '^  pull_request:$' "$workflow" \
    || fail "$workflow : déclencheur pull_request absent"
  ! grep -qE '^[[:space:]]*(paths|paths-ignore):' "$workflow" \
    || fail "$workflow : filtre de chemins interdit"
  ! grep -q 'pull_request_target' "$workflow" \
    || fail "$workflow : pull_request_target interdit"
  grep -q '^  contents: read$' "$workflow" \
    || fail "$workflow : permission contents: read absente"
  grep -q '^    continue-on-error: true$' "$workflow" \
    || fail "$workflow : une erreur de checkout ou d'outil peut bloquer le workflow"
  ! grep -qE '^[[:space:]]+[A-Za-z_-]+: write$' "$workflow" \
    || fail "$workflow : permission en écriture interdite"
  grep -Fq 'ref: ${{ github.event.pull_request.head.sha }}' "$workflow" \
    || fail "$workflow : checkout de la tête exacte absent"
  grep -q 'fetch-depth: 0' "$workflow" \
    || fail "$workflow : historique complet non récupéré"
  grep -Fq 'BASE_SHA: ${{ github.event.pull_request.base.sha }}' "$workflow" \
    || fail "$workflow : SHA de base non transmis par env"
  grep -Fq 'HEAD_SHA: ${{ github.event.pull_request.head.sha }}' "$workflow" \
    || fail "$workflow : SHA de tête non transmis par env"
  grep -Fq 'check-review-evidence.sh --base="$BASE_SHA" --head="$HEAD_SHA" --warn' "$workflow" \
    || fail "$workflow : appel intervalle --warn absent"
  grep -q 'exit 0' "$workflow" \
    || fail "$workflow : l'avertissement peut encore bloquer le job"
  if sed -n '/run: |/,$p' "$workflow" | grep -F '${{' >/dev/null; then
    fail "$workflow : donnée GitHub interpolée directement dans le shell"
  fi
  if grep -qE '\{%|%\}' "$workflow"; then
    fail "$workflow : Jinja résiduel"
  fi
done
echo "  ✓ contrat workflow : toutes les PR, tête exacte, permissions minimales, avertissement non bloquant"

# Exécution réelle du script rendu sur un intervalle Git sans preuve. --warn doit
# conserver le diagnostic machine tout en retournant 0, y compris si l'empreinte
# ne peut pas être calculée.
fixture="$tmp/out-enabled"
(
  cd "$fixture"
  git init -q
  git config user.name 'Test Review Evidence CI'
  git config user.email 'review-evidence-ci@example.invalid'
  git add -A
  git commit -qm 'base fixture'
  printf '\nchangement sans preuve\n' >> README_AI_CONTEXT.md
  git add README_AI_CONTEXT.md
  git commit -qm 'changement fixture'

  base_sha="$(git rev-parse HEAD^)"
  head_sha="$(git rev-parse HEAD)"

  set +e
  missing_out="$(bash .ai/scripts/check-review-evidence.sh --base="$base_sha" --head="$head_sha" --warn 2>&1)"
  missing_rc=$?
  error_out="$(bash .ai/scripts/check-review-evidence.sh --base=0000000000000000000000000000000000000000 --head="$head_sha" --warn 2>&1)"
  error_rc=$?
  set -e

  [[ "$missing_rc" -eq 0 ]] || fail "--warn retourne $missing_rc sans preuve"
  grep -q '^REVIEW_EVIDENCE: missing reason=aucune-preuve$' <<<"$missing_out" \
    || fail "diagnostic missing inattendu : $missing_out"
  [[ "$error_rc" -eq 0 ]] || fail "--warn retourne $error_rc sur erreur d'empreinte"
  grep -q '^REVIEW_EVIDENCE: error reason=empreinte-indisponible$' <<<"$error_out" \
    || fail "diagnostic error inattendu : $error_out"

  # Deux preuves de commits isolés ne couvrent pas le diff cumulé d’une PR.
  range_base_sha="$head_sha"
  proof_dir=.docs/features/quality/ci-review/review
  mkdir -p "$proof_dir"
  for commit_label in premier second; do
    printf '\nchangement %s relu séparément\n' "$commit_label" >> README_AI_CONTEXT.md
    git add README_AI_CONTEXT.md
    commit_fp="$(bash .ai/scripts/delta-fingerprint.sh --staged)"
    printf -- '---\ndelta: %s\nbase:\nhead:\nreviewer: claude\nverdict: go\nsource: adverse-review\nlevel: risky\nmode: staged\ncrossed: yes\n---\nPreuve synthétique de fixture, aucune IA appelée.\nVERDICT: go\n' "$commit_fp" \
      > "$proof_dir/commit-$commit_label.md"
    git add "$proof_dir/commit-$commit_label.md"
    git commit -qm "changement $commit_label avec preuve de fixture"
  done
  range_head_sha="$(git rev-parse HEAD)"
  commits_out="$(bash .ai/scripts/check-review-evidence.sh --base="$range_base_sha" --head="$range_head_sha" --warn 2>&1)"
  grep -q '^REVIEW_EVIDENCE: stale ' <<<"$commits_out" \
    || fail "les preuves de commits isolés ont couvert à tort la PR : $commits_out"

  # Le commit qui ajoute seulement la preuve d’intervalle ne change pas le diff.
  range_fp="$(bash .ai/scripts/delta-fingerprint.sh --base="$range_base_sha" --head="$range_head_sha")"
  printf -- '---\ndelta: %s\nbase: %s\nhead: %s\nreviewer: claude\nverdict: go\nsource: adverse-review\nlevel: risky\nmode: range\ncrossed: yes\n---\nPreuve synthétique de fixture, aucune IA appelée.\nVERDICT: go\n' "$range_fp" "$range_base_sha" "$range_head_sha" \
    > "$proof_dir/intervalle.md"
  git add "$proof_dir/intervalle.md"
  git commit -qm 'preuve de fixture pour le diff complet'
  proof_head_sha="$(git rev-parse HEAD)"
  [[ "$(bash .ai/scripts/delta-fingerprint.sh --base="$range_base_sha" --head="$proof_head_sha")" == "$range_fp" ]] \
    || fail "le commit de la preuve a modifié l’empreinte"
  interval_out="$(bash .ai/scripts/check-review-evidence.sh --base="$range_base_sha" --head="$proof_head_sha" --warn 2>&1)"
  grep -q '^REVIEW_EVIDENCE: ok ' <<<"$interval_out" \
    || fail "la preuve d’intervalle commitée n’est pas reconnue : $interval_out"
)
echo "  ✓ --warn intervalle : preuve absente et erreur explicite restent non bloquantes"
echo "  ✓ PR de plusieurs commits : preuves isolées périmées, preuve d’intervalle commitée valide"

echo "✅ test-review-evidence-ci PASS"
