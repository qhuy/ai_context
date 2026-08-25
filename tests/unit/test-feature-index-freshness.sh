#!/bin/bash
# test-feature-index-freshness.sh — cohérence du cache de recherche intentionnelle.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-index-freshness.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/core"
for script in _lib.sh build-feature-index.sh features-search.sh; do
  cp "$repo_root/.ai/scripts/$script" "$tmp/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "freshness-test"\n' > "$tmp/.ai/config.yml"

cat > "$tmp/.docs/features/core/alpha.md" <<'MD'
---
id: alpha
scope: core
title: Alpha initiale
keywords:
  - intention alpha unique
status: active
type: feature
depends_on: []
touches: []
---
MD

cat > "$tmp/.docs/features/core/beta.md" <<'MD'
---
id: beta
scope: core
title: Beta stable
keywords:
  - intention beta unique
status: active
type: feature
depends_on: []
touches: []
---
MD

(
  cd "$tmp"
  bash .ai/scripts/build-feature-index.sh --write >/dev/null
  [[ -f .ai/.feature-index.checked ]] \
    || fail "le build écrit ne publie pas de témoin de snapshot"

  # Suppression : aucune fiche restante n'est nécessairement plus récente.
  rm .docs/features/core/alpha.md
  set +e
  removed_out="$(bash .ai/scripts/features-search.sh --json "intention alpha unique" 2>"$tmp/remove.err")"
  removed_rc=$?
  set -e
  printf '%s' "$removed_out" | jq -e '[.[] | select(.id == "alpha")] | length == 0' >/dev/null \
    || fail "une fiche supprimée reste cherchable : $removed_out"
  [[ "$removed_rc" -eq 0 || "$removed_rc" -eq 1 ]] \
    || fail "la recherche après suppression retourne un code inattendu : $removed_rc"
  jq -e '[.features[] | select(.path == ".docs/features/core/alpha.md")] | length == 0' \
    .ai/.feature-index.json >/dev/null \
    || fail "le chemin supprimé reste dans l'index"

  # Renommage : le contenu et son mtime peuvent rester inchangés.
  mv .docs/features/core/beta.md .docs/features/core/beta-renamed.md
  renamed="$(bash .ai/scripts/features-search.sh --json "intention beta unique")" \
    || fail "la fiche renommée n'est plus cherchable"
  printf '%s' "$renamed" | jq -e \
    '.[0].path == ".docs/features/core/beta-renamed.md"' >/dev/null \
    || fail "la recherche réutilise le chemin antérieur au renommage"

  # Ajout antidaté : la comparaison du jeu de chemins doit suffire.
  cat > .docs/features/core/gamma.md <<'MD'
---
id: gamma
scope: core
title: Gamma ajoutée
keywords:
  - intention gamma unique
status: active
type: feature
depends_on: []
touches: []
---
MD
  touch -t 200001010000 .docs/features/core/gamma.md
  added="$(bash .ai/scripts/features-search.sh --json "intention gamma unique")" \
    || fail "une fiche ajoutée avec un ancien mtime n'est pas détectée"
  printf '%s' "$added" | jq -e '.[0].id == "gamma"' >/dev/null \
    || fail "la fiche ajoutée n'est pas classée"

  # Une modification après lecture doit invalider la première tentative de build.
  cat > .docs/features/core/concurrent.md <<'MD'
---
id: concurrent
scope: core
title: Modification concurrente
keywords:
  - valeur avant scan
status: active
type: feature
depends_on: []
touches: []
---
MD
  (
    sleep 0.2
    perl -0pi -e 's/valeur avant scan/valeur après scan/' .docs/features/core/concurrent.md
  ) &
  editor_pid=$!
  AI_CONTEXT_INDEX_BUILD_TEST_DELAY=1 \
    bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>"$tmp/concurrent.err"
  wait "$editor_pid"
  jq -e '.features[] | select(.id == "concurrent") | .keywords == ["valeur après scan"]' \
    .ai/.feature-index.json >/dev/null \
    || fail "le build a publié un mélange d'états pendant une modification concurrente"
  grep -q 'mesh modifié pendant la construction' "$tmp/concurrent.err" \
    || fail "la nouvelle tentative concurrente n'est pas observable"

  # Un rebuild obligatoire qui échoue ne doit jamais retomber sur l'ancien index.
  cp .ai/scripts/build-feature-index.sh "$tmp/build-feature-index.ok"
  printf '#!/bin/bash\nexit 42\n' > .ai/scripts/build-feature-index.sh
  cat > .docs/features/core/delta.md <<'MD'
---
id: delta
scope: core
title: Delta force rebuild
keywords: []
status: active
type: feature
depends_on: []
touches: []
---
MD
  set +e
  stale_out="$(bash .ai/scripts/features-search.sh --json "intention beta unique" 2>"$tmp/rebuild.err")"
  stale_rc=$?
  set -e
  [[ "$stale_rc" -ne 0 ]] || fail "la recherche a réutilisé l'ancien index après échec du rebuild : $stale_out"
  grep -q 'reconstruction.*échoué' "$tmp/rebuild.err" \
    || fail "l'échec du rebuild n'est pas expliqué"
)

echo "✅ test-feature-index-freshness PASS"
