#!/bin/bash
# Non-régression : repli lexical borné après la recherche Feature Mesh.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-docs-search-test.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }

# Un PATH système peut déjà contenir yq/rg (notamment /usr/bin/yq sur Ubuntu).
# Masquer leur détection uniquement dans le sous-shell qui exerce le fallback.
run_without_optional_tools() (
  command() {
    if [[ "$#" -eq 2 && "$1" == "-v" && ( "$2" == "yq" || "$2" == "rg" ) ]]; then
      return 1
    fi
    builtin command "$@"
  }
  export -f command
  AI_CONTEXT_DOCS_ROOT=.knowledge bash .ai/scripts/docs-search.sh "$@"
)

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" \
  "$tmp/.knowledge/features/core" "$tmp/.knowledge/releases" \
  "$tmp/.audits" "$tmp/.project-notes"
cp "$repo_root/.ai/scripts/docs-search.sh" "$tmp/.ai/scripts/docs-search.sh"
cp "$repo_root/.ai/scripts/_lib.sh" "$tmp/.ai/scripts/_lib.sh"
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/feature.schema.json"

cat > "$tmp/.knowledge/features/core/body-only.md" <<'MD'
---
id: body-only
scope: core
title: Règles de téléchargement
keywords: []
status: done
type: feature
depends_on: []
touches: []
---

# Règles de téléchargement

La réponse GetTicketInfo porte la règle de téléchargement.
IsDownloadable vaut false sans code-barres.
MD

cat > "$tmp/.knowledge/features/core/metadata-only.md" <<'MD'
---
id: metadata-only
scope: core
title: Note sans règle dans le corps
keywords:
  - MetadataOnlyToken
status: done
type: feature
depends_on: []
touches: []
---

# Note sans règle dans le corps

Le passage recherché n'est pas documenté ici.
MD

cat > "$tmp/.knowledge/releases/169.md" <<'MD'
# Release 169

ReleaseOnlyToken confirme la règle livrée.
MD

cat > "$tmp/.audits/api.md" <<'MD'
# Audit API

AuditOnlyToken relève une contradiction à résoudre.
MD

cat > "$tmp/.project-notes/local.md" <<'MD'
# Notes projet

ProjectOnlyToken documente la variante locale.
MD

{
  i=1
  while [[ "$i" -le 240 ]]; do
    printf 'Ligne de remplissage %s\n' "$i"
    i=$((i + 1))
  done
  printf 'LateOnlyToken reste trouvable en fin de document.\n'
} > "$tmp/.knowledge/releases/long.md"

cat > "$tmp/.ai/config.yml" <<'YAML'
docs_root: ".knowledge"
context:
  retrieval:
    additional_roots:
      - .audits
YAML

run_search() {
  local output_file="$1"
  shift
  set +e
  (cd "$tmp" && AI_CONTEXT_DOCS_ROOT=.knowledge bash .ai/scripts/docs-search.sh --json "$@") > "$output_file"
  search_rc=$?
  set -e
}

# Une fiche done sans keywords ni touches est retrouvée par son corps.
run_search "$tmp/body.json" --stage features --term IsDownloadable --term GetTicketInfo
[[ "$search_rc" -eq 0 ]] || fail "corps de fiche : code $search_rc attendu à 0"
jq -e '
  .status == "matches"
  and (.searched_roots == [{"path":".knowledge/features","kind":"features","status":"searched"}])
  and ([.matches[].path] | unique == [".knowledge/features/core/body-only.md"])
  and any(.matches[]; .excerpt.text | contains("IsDownloadable"))
' "$tmp/body.json" >/dev/null || fail "corps de fiche done : résultat ou extrait incorrect"

run_search "$tmp/metadata-only.json" --stage features --term MetadataOnlyToken
[[ "$search_rc" -eq 1 ]] || fail "frontmatter seul : code $search_rc attendu à 1"
jq -e '.status == "empty" and .matches == []' "$tmp/metadata-only.json" >/dev/null \
  || fail "le repli corps remonte encore une métadonnée du frontmatter"

# Le second étage cherche le reste de docs_root et une racine cachée configurée,
# tout en excluant les fiches déjà parcourues au premier étage.
run_search "$tmp/release.json" --stage other-docs --term ReleaseOnlyToken
[[ "$search_rc" -eq 0 ]] || fail "release note cachée : code $search_rc attendu à 0"
jq -e '
  .config_source == ".ai/config.yml"
  and any(.searched_roots[]; .path == ".knowledge" and .status == "searched")
  and any(.searched_roots[]; .path == ".audits" and .status == "searched")
  and (.matches | length == 1 and .[0].path == ".knowledge/releases/169.md")
' "$tmp/release.json" >/dev/null || fail "release note : racines ou résultat incorrects"

run_search "$tmp/excluded.json" --stage other-docs --term IsDownloadable
[[ "$search_rc" -eq 1 ]] || fail "exclusion des fiches : code $search_rc attendu à 1"
jq -e '.status == "empty" and .matches == [] and .issues == []' "$tmp/excluded.json" >/dev/null \
  || fail "other-docs doit exclure le corps des fiches"

run_search "$tmp/audit.json" --stage other-docs --term AuditOnlyToken
[[ "$search_rc" -eq 0 ]] || fail "audit configuré : code $search_rc attendu à 0"
jq -e '.matches | length == 1 and .[0].path == ".audits/api.md"' "$tmp/audit.json" >/dev/null \
  || fail "racine documentaire complémentaire non parcourue"

# Une règle en fin de long document reste trouvable ; seuls les extraits sortent.
run_search "$tmp/late.json" --stage other-docs --term LateOnlyToken
[[ "$search_rc" -eq 0 ]] || fail "règle tardive : code $search_rc attendu à 0"
jq -e '
  .matches | length == 1
  and .[0].line > 200
  and (. [0].excerpt.text | length) < 1000
' "$tmp/late.json" >/dev/null || fail "règle tardive ou extrait borné incorrect"

# La config overlay remplace la clé générique ; [] désactive ses ajouts.
mkdir -p "$tmp/.ai/project"
cat > "$tmp/.ai/project/config.yml" <<'YAML'
context:
  retrieval:
    additional_roots:
      - .project-notes
YAML
run_search "$tmp/project.json" --stage other-docs --term ProjectOnlyToken
[[ "$search_rc" -eq 0 ]] || fail "override projet : code $search_rc attendu à 0"
jq -e '
  .config_source == ".ai/project/config.yml"
  and any(.searched_roots[]; .path == ".project-notes")
  and (all(.searched_roots[]; .path != ".audits"))
' "$tmp/project.json" >/dev/null || fail "override projet : la liste ne remplace pas la liste générique"

cat > "$tmp/.ai/project/config.yml" <<'YAML'
context:
  retrieval:
    additional_roots: []
YAML
run_search "$tmp/project-empty.json" --stage other-docs --term AuditOnlyToken
[[ "$search_rc" -eq 1 ]] || fail "override [] : code $search_rc attendu à 1"
jq -e '
  .config_source == ".ai/project/config.yml"
  and (all(.searched_roots[]; .kind != "additional"))
' "$tmp/project-empty.json" >/dev/null || fail "override [] : les racines génériques restent actives"

# Sans yq, le parseur borné conserve le même contrat block-style.
cat > "$tmp/.ai/project/config.yml" <<'YAML'
context:
  retrieval:
    additional_roots:
      - .project-notes
YAML
set +e
(cd "$tmp" && run_without_optional_tools \
  --json --stage other-docs --term ProjectOnlyToken) > "$tmp/fallback.json"
fallback_rc=$?
set -e
[[ "$fallback_rc" -eq 0 ]] || fail "fallback sans yq : code $fallback_rc attendu à 0"
jq -e '.engine == "grep" and .matches[0].path == ".project-notes/local.md"' "$tmp/fallback.json" >/dev/null \
  || fail "fallback sans yq/rg : résultat différent"

# La liste inline est valide avec yq, mais non supportée par le fallback borné.
# Dans ce dernier cas, ne jamais retomber silencieusement sur la générique.
cat > "$tmp/.ai/project/config.yml" <<'YAML'
context:
  retrieval:
    additional_roots: [.project-notes]
YAML
if command -v yq >/dev/null 2>&1; then
  run_search "$tmp/inline-yq.json" --stage other-docs --term ProjectOnlyToken
  [[ "$search_rc" -eq 0 ]] || fail "liste inline avec yq : code $search_rc attendu à 0"
  jq -e '.config_source == ".ai/project/config.yml" and .matches[0].path == ".project-notes/local.md"' \
    "$tmp/inline-yq.json" >/dev/null || fail "liste inline avec yq : résultat incorrect"
fi
set +e
(cd "$tmp" && run_without_optional_tools \
  --json --stage other-docs --term ProjectOnlyToken) > "$tmp/invalid.json"
invalid_rc=$?
set -e
[[ "$invalid_rc" -eq 3 ]] || fail "config invalide : code $invalid_rc attendu à 3"
jq -e '
  .status == "partial"
  and .config_source == ".ai/project/config.yml"
  and any(.issues[]; .kind == "config")
  and (all(.searched_roots[]; .path != ".audits"))
' "$tmp/invalid.json" >/dev/null || fail "config invalide : état partiel ou précédence incorrects"

# Racines absentes, non bornées et liens symboliques sont visibles comme partiels.
cat > "$tmp/.ai/project/config.yml" <<'YAML'
context:
  retrieval:
    additional_roots:
      - .missing-notes
      - .
      - .linked-notes
YAML
ln -s "$tmp/.audits" "$tmp/.linked-notes"
run_search "$tmp/roots.json" --stage other-docs --term ReleaseOnlyToken
[[ "$search_rc" -eq 3 ]] || fail "racines invalides : code $search_rc attendu à 3"
jq -e '
  .status == "partial"
  and any(.searched_roots[]; .path == ".missing-notes" and .status == "missing")
  and any(.searched_roots[]; .path == "." and .status == "rejected")
  and any(.searched_roots[]; .path == ".linked-notes" and .status == "rejected")
' "$tmp/roots.json" >/dev/null || fail "racines invalides : diagnostic incomplet"

# Une limite atteinte produit un résultat partiel explicite.
rm -f "$tmp/.ai/project/config.yml"
run_search "$tmp/truncated.json" --stage features --term IsDownloadable --term GetTicketInfo --max-matches 1
[[ "$search_rc" -eq 3 ]] || fail "troncature : code $search_rc attendu à 3"
jq -e '
  .status == "partial" and .truncated == true
  and .truncate_reasons == ["max_matches"]
  and (.matches | length == 1)
' "$tmp/truncated.json" >/dev/null || fail "troncature : contrat JSON incorrect"

run_search "$tmp/excerpt-truncated.json" --stage features --term IsDownloadable \
  --max-excerpt-chars 20 --context-lines 0
[[ "$search_rc" -eq 3 ]] || fail "extrait tronqué : code $search_rc attendu à 3"
jq -e '
  .schema_version == 1
  and .status == "partial"
  and .truncate_reasons == ["max_excerpt_chars"]
  and .matches[0].excerpt.truncated == true
  and (.matches[0].excerpt.text | length) == 20
' "$tmp/excerpt-truncated.json" >/dev/null || fail "extrait tronqué : limite non signalée"

# Les deux moteurs ont la même sélection de lignes.
if command -v rg >/dev/null 2>&1; then
  run_search "$tmp/rg.json" --stage other-docs --term ReleaseOnlyToken --engine rg
  [[ "$search_rc" -eq 0 ]] || fail "moteur rg : code $search_rc attendu à 0"
  run_search "$tmp/grep.json" --stage other-docs --term ReleaseOnlyToken --engine grep
  [[ "$search_rc" -eq 0 ]] || fail "moteur grep : code $search_rc attendu à 0"
  diff -u \
    <(jq -S '[.matches[] | {path,line,matched_terms}]' "$tmp/rg.json") \
    <(jq -S '[.matches[] | {path,line,matched_terms}]' "$tmp/grep.json") >/dev/null \
    || fail "parité rg/grep : sélection différente"
fi

# Une racine additionnelle identique à docs_root est signalée comme doublon et
# ne duplique pas les résultats.
cat > "$tmp/.ai/project/config.yml" <<'YAML'
context:
  retrieval:
    additional_roots:
      - .knowledge
YAML
run_search "$tmp/duplicate.json" --stage other-docs --term ReleaseOnlyToken
[[ "$search_rc" -eq 0 ]] || fail "racine dupliquée : code $search_rc attendu à 0"
jq -e '
  ([.matches[] | select(.path == ".knowledge/releases/169.md")] | length) == 1
  and any(.searched_roots[]; .kind == "additional" and .status == "duplicate")
' "$tmp/duplicate.json" >/dev/null || fail "racine dupliquée : résultat répété ou état absent"

# docs_root n'est jamais supposé être .docs.
mkdir -p "$tmp/docs/features/core"
printf 'ConfiguredDocsRootToken\n' > "$tmp/docs/features/core/configured.md"
set +e
(cd "$tmp" && AI_CONTEXT_DOCS_ROOT=docs \
  bash .ai/scripts/docs-search.sh --json --stage features --term ConfiguredDocsRootToken) > "$tmp/docs-root.json"
docs_root_rc=$?
set -e
[[ "$docs_root_rc" -eq 0 ]] || fail "docs_root configuré : code $docs_root_rc attendu à 0"
jq -e '.searched_roots[0].path == "docs/features" and .matches[0].path == "docs/features/core/configured.md"' \
  "$tmp/docs-root.json" >/dev/null || fail "docs_root configuré ignoré"

# Un docs_root écrit `./…/` désigne le même dossier : le corps des fiches reste
# exclu du second étage, le frontmatter reste sauté et les chemins rendus sont
# normalisés (ni `./`, ni `//`).
rm -f "$tmp/.ai/project/config.yml"
set +e
(cd "$tmp" && AI_CONTEXT_DOCS_ROOT=./.knowledge/ \
  bash .ai/scripts/docs-search.sh --json --stage other-docs --term IsDownloadable) > "$tmp/dot-other.json"
dot_other_rc=$?
(cd "$tmp" && AI_CONTEXT_DOCS_ROOT=./.knowledge/ \
  bash .ai/scripts/docs-search.sh --json --stage features --term MetadataOnlyToken) > "$tmp/dot-front.json"
dot_front_rc=$?
(cd "$tmp" && AI_CONTEXT_DOCS_ROOT=./.knowledge/ \
  bash .ai/scripts/docs-search.sh --json --stage features --term IsDownloadable) > "$tmp/dot-body.json"
dot_body_rc=$?
set -e
[[ "$dot_other_rc" -eq 1 ]] || fail "docs_root ./ : other-docs code $dot_other_rc attendu à 1"
jq -e '.status == "empty" and .matches == [] and .searched_roots[0].path == ".knowledge"' \
  "$tmp/dot-other.json" >/dev/null || fail "docs_root ./ : le corps des fiches fuit au second étage"
[[ "$dot_front_rc" -eq 1 ]] || fail "docs_root ./ : frontmatter code $dot_front_rc attendu à 1"
[[ "$dot_body_rc" -eq 0 ]] || fail "docs_root ./ : corps code $dot_body_rc attendu à 0"
jq -e '.matches[0].path == ".knowledge/features/core/body-only.md" and .searched_roots[0].path == ".knowledge/features"' \
  "$tmp/dot-body.json" >/dev/null || fail "docs_root ./ : chemins rendus non normalisés"

# Les bornes comptent des caractères : une locale C ne coupe pas un caractère
# accentué en deux et ne change pas le budget.
cat > "$tmp/.knowledge/releases/accents.md" <<'MD'
# Accents

Éléphant éméché : AccentOnlyToken déjà présent ici.
MD
set +e
(cd "$tmp" && LC_ALL=C LANG= AI_CONTEXT_DOCS_ROOT=.knowledge \
  bash .ai/scripts/docs-search.sh --json --stage other-docs --term AccentOnlyToken \
  --max-excerpt-chars 12 --context-lines 0) > "$tmp/accents-c.json"
accents_rc=$?
set -e
[[ "$accents_rc" -eq 3 ]] || fail "locale C : code $accents_rc attendu à 3"
jq -e '
  .matches[0].excerpt.truncated == true
  and .matches[0].excerpt.text == "Éléphant émé"
  and (.matches[0].excerpt.text | length) == 12
  and (.matches[0].excerpt.text | contains("�") | not)
' "$tmp/accents-c.json" >/dev/null || fail "locale C : extrait coupé en octets"

# Le budget global se compte aussi en caractères et arrête la collecte proprement.
run_search "$tmp/budget.json" --stage features --term IsDownloadable --term GetTicketInfo \
  --max-chars 30 --context-lines 0
[[ "$search_rc" -eq 3 ]] || fail "budget max_chars : code $search_rc attendu à 3"
jq -e '
  .status == "partial"
  and .truncate_reasons == ["max_chars"]
  and (.matches | length) == 1
  and .matches[0].excerpt.text == "La réponse GetTicketInfo porte"
  and .matches[0].excerpt.truncated == true
' "$tmp/budget.json" >/dev/null || fail "budget max_chars : contrat incorrect"

# L'aide reproduit tout l'en-tête : les deux stages et les codes retour.
help_out=$(cd "$tmp" && bash .ai/scripts/docs-search.sh --help) || fail "--help doit sortir en 0"
printf '%s\n' "$help_out" | grep -q 'other-docs' || fail "--help n'affiche pas le stage other-docs"
printf '%s\n' "$help_out" | grep -q 'Codes retour' || fail "--help n'affiche pas les codes retour"

echo "✅ test-docs-search PASS"
