#!/bin/bash
# Non-regression: dogfood drift must detect runtime files present only in the source repo.

set -euo pipefail

cd "$(dirname "$0")/../.."

if ! command -v copier >/dev/null 2>&1; then
  echo "⚠ copier introuvable, test ignoré"
  exit 0
fi

tmp="$(mktemp -d /tmp/aic-dogfood-drift-test-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT

# Exclusions communes des copies du dépôt source (état volatil, dont les points
# de contrôle temporaires de l'index qu'un autre test peut créer puis effacer
# pendant la copie : rsync échouait alors avec le code 23).
# shellcheck source=../../.ai/scripts/dogfood-runtime-lib.sh
source .ai/scripts/dogfood-runtime-lib.sh
rsync -a "${DOGFOOD_SOURCE_COPY_RSYNC_EXCLUDES[@]}" ./ "$tmp/repo/"
cd "$tmp/repo"

# Seuls des fichiers du dépôt changent ci-dessous, jamais le modèle : un seul jeu de
# rendus Copier sert à toutes les comparaisons.
export AIC_DOGFOOD_RENDERS="$tmp/rendus"

mkdir -p .ai/scripts
printf '# stale runtime\n' > .ai/scripts/stale-runtime.sh

out="$(bash .ai/scripts/check-dogfood-drift.sh 2>&1 || true)"

if ! grep -q "extra-runtime: .ai/scripts/stale-runtime.sh" <<<"$out"; then
  echo "✗ check-dogfood-drift should detect destination-only runtime files"
  echo "$out"
  exit 1
fi

rm .ai/scripts/stale-runtime.sh

cp .docs/frames/0000-template.md "$tmp/frame-template.bak"
printf '\n# local drift\n' >> .docs/frames/0000-template.md
out="$(bash .ai/scripts/check-dogfood-drift.sh 2>&1 || true)"

if ! grep -q "drift: .docs/frames/0000-template.md" <<<"$out"; then
  echo "✗ check-dogfood-drift should detect frame template drift"
  echo "$out"
  exit 1
fi

cp "$tmp/frame-template.bak" .docs/frames/0000-template.md

cp .docs/pilots/0000-template.md "$tmp/pilot-template.bak"
printf '\n# local drift\n' >> .docs/pilots/0000-template.md
out="$(bash .ai/scripts/check-dogfood-drift.sh 2>&1 || true)"

if ! grep -q "drift: .docs/pilots/0000-template.md" <<<"$out"; then
  echo "✗ check-dogfood-drift should detect pilot template drift"
  echo "$out"
  exit 1
fi

cp "$tmp/pilot-template.bak" .docs/pilots/0000-template.md

cp .claude/output-styles/aic-restitution.md "$tmp/output-style.bak"
printf '\n# local drift\n' >> .claude/output-styles/aic-restitution.md
out="$(bash .ai/scripts/check-dogfood-drift.sh 2>&1 || true)"

if ! grep -q "drift: .claude/output-styles/aic-restitution.md" <<<"$out"; then
  echo "✗ check-dogfood-drift should detect Claude output style drift"
  echo "$out"
  exit 1
fi

cp "$tmp/output-style.bak" .claude/output-styles/aic-restitution.md

mkdir -p .docs/frames
mkdir -p .docs/pilots
printf '# Local frame\n' > .docs/frames/2026-05-14-local-frame.md
printf '# Local pilot\n' > .docs/pilots/2026-05-14-local-pilot.md
# Mémoire locale de check-baseline-regression.sh --reuse (ignorée par git) : jamais une dérive.
printf 'cle\t2026-10-04T00:00:00Z\t0\tBASELINE: ok reason=suite-verte\n' > .ai/.baseline-results
# Point de contrôle temporaire de l'index laissé par un processus interrompu.
printf '[]\n' > .ai/.feature-index.checked.AbC123

if ! bash .ai/scripts/check-dogfood-drift.sh >/dev/null; then
  echo "✗ check-dogfood-drift should ignore local dated frames/pilots after removing the extra runtime file"
  exit 1
fi

out="$(bash .ai/scripts/check-dogfood-drift.sh 2>&1)"
if ! grep -q "profile-render: fullstack-cursor" <<<"$out"; then
  echo "✗ check-dogfood-drift should render the conditional fullstack-cursor profile"
  echo "$out"
  exit 1
fi
if ! grep -q "profile-render: codex-hooks" <<<"$out"; then
  echo "✗ check-dogfood-drift should render the conditional codex-hooks profile"
  echo "$out"
  exit 1
fi

echo "✅ test-dogfood-drift-extra PASS"
