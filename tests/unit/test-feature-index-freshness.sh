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

  # Un worklog n'est pas canonique, mais sa création avance le mtime du dossier
  # de scope. Le manifeste est comparé une fois puis le témoin est checkpointé :
  # les recherches chaudes suivantes ne rescannent plus tous les chemins.
  cat > .docs/features/core/alpha.worklog.md <<'MD'
# Worklog alpha
MD
  find .docs/features -mindepth 0 -maxdepth 1 -type d \
    -newer .ai/.feature-index.checked -print -quit | grep . >/dev/null \
    || fail "le worklog de test n'a pas avancé le mtime du scope"
  AI_CONTEXT_DEBUG=1 bash .ai/scripts/features-search.sh --json \
    "intention alpha unique" >/dev/null 2>"$tmp/worklog-first.err" \
    || fail "la première recherche après worklog échoue"
  grep -q 'comparaison du manifeste de chemins' "$tmp/worklog-first.err" \
    || fail "la première recherche n'a pas comparé les chemins canoniques"
  AI_CONTEXT_DEBUG=1 bash .ai/scripts/features-search.sh --json \
    "intention alpha unique" >/dev/null 2>"$tmp/worklog-second.err" \
    || fail "la seconde recherche après worklog échoue"
  ! grep -q 'comparaison du manifeste de chemins' "$tmp/worklog-second.err" \
    || fail "le worklog provoque encore un rescan des chemins à chaque recherche"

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
  cp .ai/.feature-index.json "$tmp/index-avant-gamma.json"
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

  # Index remplacé derrière un témoin à jour (constat bobv2 du 2026-12-01 : copie
  # plus ancienne recopiée par-dessus) : l'empreinte du contenu ne correspond plus,
  # la recherche reconstruit au lieu de servir l'index périmé.
  cp "$tmp/index-avant-gamma.json" .ai/.feature-index.json
  restored="$(bash .ai/scripts/features-search.sh --json "intention gamma unique")" \
    || fail "recherche en échec après remplacement de l'index"
  printf '%s' "$restored" | jq -e '.[0].id == "gamma"' >/dev/null \
    || fail "un index remplacé par une copie plus ancienne est servi sans reconstruction"
  # Index d'avant l'empreinte (version antérieure) : une reconstruction unique.
  jq 'del(.mesh_digest)' .ai/.feature-index.json > "$tmp/sans-empreinte.json"
  cp "$tmp/sans-empreinte.json" .ai/.feature-index.json
  bash .ai/scripts/features-search.sh --json "intention gamma unique" >/dev/null \
    || fail "recherche en échec sur un index sans empreinte"
  jq -e 'has("mesh_digest")' .ai/.feature-index.json >/dev/null \
    || fail "un index sans empreinte n'est pas reconstruit"

  # Mêmes chemins, informations changées (revue 2026-12-01-finalisation, constat 1) :
  # ancien index recopié après modification du seul en-tête d'une fiche, date de
  # la fiche conservée ancienne. Seule l'empreinte du contenu peut le voir.
  cp .ai/.feature-index.json "$tmp/index-avant-retouche.json"
  perl -0pi -e 's/intention gamma unique/intention gamma retouchee/' .docs/features/core/gamma.md
  touch -t 200001010000 .docs/features/core/gamma.md
  bash .ai/scripts/build-feature-index.sh --write >/dev/null
  cp "$tmp/index-avant-retouche.json" .ai/.feature-index.json
  bash .ai/scripts/features-search.sh --json "intention gamma retouchee" >/dev/null \
    || fail "recherche en échec après remplacement de l'index (mêmes chemins)"
  jq -e '.features[] | select(.id == "gamma") | .keywords == ["intention gamma retouchee"]' \
    .ai/.feature-index.json >/dev/null \
    || fail "un ancien index aux mêmes chemins est servi sans reconstruction"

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
  # La pause du build, reconnue à sa durée, écrit elle-même : la modification tombe
  # toujours entre la lecture et la vérification, même sur une machine lente.
  mkdir -p "$tmp/pause"
  printf '#!/bin/bash\n[[ "$1" != 0.017 ]] || perl -0pi -e "s/valeur avant scan/valeur après scan/" .docs/features/core/concurrent.md\nexec "%s" "$@"\n' \
    "$(type -P sleep)" > "$tmp/pause/sleep"
  chmod +x "$tmp/pause/sleep"
  PATH="$tmp/pause:$PATH" AI_CONTEXT_INDEX_BUILD_TEST_DELAY=0.017 \
    bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>"$tmp/concurrent.err"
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

# La suppression du répertoire features complet produit légitimement un index
# vide. L'absence stable du root doit être distinguée d'une suppression qui se
# produirait pendant la comparaison du manifeste.
absent="$tmp/absent-root"
mkdir -p "$absent/.ai/scripts" "$absent/.ai/schema" "$absent/.docs/features/core"
for script in _lib.sh build-feature-index.sh features-search.sh; do
  cp "$repo_root/.ai/scripts/$script" "$absent/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$absent/.ai/schema/feature.schema.json"
printf 'docs_root: ".docs"\nproject_id: "absent-root-test"\n' > "$absent/.ai/config.yml"
cp "$repo_root/.docs/features/core/feature-intent-retrieval.md" \
  "$absent/.docs/features/core/intent.md"
(
  cd "$absent"
  bash .ai/scripts/build-feature-index.sh --write >/dev/null
  mv .docs/features "$tmp/features-saved"
  set +e
  empty_out="$(bash .ai/scripts/features-search.sh --json "terme absent" 2>"$tmp/absent.err")"
  empty_rc=$?
  set -e
  [[ "$empty_rc" -eq 1 ]] || fail "un mesh absent retourne un code inattendu : $empty_rc"
  printf '%s' "$empty_out" | jq -e 'length == 0' >/dev/null \
    || fail "un mesh absent ne retourne pas un tableau vide : $empty_out"
  jq -e '.features | length == 0' .ai/.feature-index.json >/dev/null \
    || fail "le rebuild après suppression du root n'a pas publié un index vide"
  ! grep -q 'snapshot de fraîcheur incohérent' "$tmp/absent.err" \
    || fail "l'absence stable du root est confondue avec une mutation concurrente"
)

# Vérification sans aucune écriture possible (revue 2026-12-01-finalisation-5) :
# l'empreinte ne doit pas dépendre d'un fichier temporaire. Bac à sable macOS
# (`sandbox-exec`) ; ailleurs, cas sauté (Bash récent n'écrit pas pour `<<<`).
if command -v sandbox-exec >/dev/null 2>&1; then
  printf '%s\n' '(version 1)' '(allow default)' '(deny file-write*)' \
    '(allow file-write* (literal "/dev/null") (regex #"^/dev/fd/"))' > "$tmp/sans-ecriture.sb"
  nowrite="$tmp/sans-ecriture"
  mkdir -p "$nowrite/.ai/scripts" "$nowrite/.ai/schema" "$nowrite/.docs/features/core"
  for script in _lib.sh build-feature-index.sh features-search.sh; do
    cp "$repo_root/.ai/scripts/$script" "$nowrite/.ai/scripts/$script"
  done
  cp "$repo_root/.ai/schema/feature.schema.json" "$nowrite/.ai/schema/feature.schema.json"
  printf 'docs_root: ".docs"\nproject_id: "freshness-nowrite"\n' > "$nowrite/.ai/config.yml"
  printf '%s\n' '---' 'id: gamma' 'scope: core' 'title: Gamma sans écriture' 'keywords:' \
    '  - intention gamma retouchee' 'status: active' 'type: feature' 'depends_on: []' 'touches: []' '---' \
    > "$nowrite/.docs/features/core/gamma.md"
  (
    cd "$nowrite"
    bash .ai/scripts/build-feature-index.sh --write >/dev/null
    normal="$(bash -c '. .ai/scripts/_lib.sh >/dev/null 2>&1; feature_mesh_digest_from_witness .ai/.feature-index.checked "$PWD"')"
    sandboxed="$(sandbox-exec -f "$tmp/sans-ecriture.sb" bash -c '. .ai/scripts/_lib.sh >/dev/null 2>&1; feature_mesh_digest_from_witness .ai/.feature-index.checked "$PWD"' 2>/dev/null)" \
      || fail "sans écriture : empreinte en échec"
    [[ -n "$normal" && "$sandboxed" == "$normal" ]] \
      || fail "sans écriture : empreinte différente ($sandboxed au lieu de $normal)"
    found="$(sandbox-exec -f "$tmp/sans-ecriture.sb" bash .ai/scripts/features-search.sh --json "intention gamma retouchee" 2>"$tmp/sans-ecriture.err")" \
      || fail "sans écriture : la recherche échoue sur un index frais ($(head -2 "$tmp/sans-ecriture.err"))"
    printf '%s' "$found" | jq -e '.[0].id == "gamma"' >/dev/null \
      || fail "sans écriture : la fiche n'est pas trouvée"
  )
else
  echo "  (sans écriture : sandbox-exec absent, cas sauté)"
fi

echo "✅ test-feature-index-freshness PASS"
