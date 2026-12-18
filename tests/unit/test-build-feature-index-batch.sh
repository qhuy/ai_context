#!/bin/bash
# test-build-feature-index-batch.sh — la lecture groupée rend le même index que le
# traitement par fiche.
#
# Compare, sur le même dossier, AI_CONTEXT_INDEX_BATCH=0 (traitement par fiche) et
# le défaut (lecture groupée) : tableau features identique hors generated_at, et
# avertissements identiques à l'octet près.
#
# Couvre :
#   1. un mesh piégé lu en lecture groupée : sans frontmatter, frontmatter vide ou
#      réduit à un commentaire, filets dans le corps, `---` avant le frontmatter,
#      id numérique, en majuscules ou accentué, id et scope absents, keywords
#      invalide, status hors enum, titre avec deux-points, guillemets, séparateur
#      0x1e ou bloc littéral en dernière clé, touches non liste, nombres dans product ;
#   2. un frontmatter YAML illisible : la fiche seule part au traitement par
#      fiche, la lecture groupée garde les autres (plus de repli global), même
#      sortie ;
#   3. une ligne `--- x` dans un frontmatter : même isolement, même sortie ;
#   4. fiche ajoutée, supprimée puis renommée : même sortie après chaque étape ;
#   5. yq appelé par paquets d'une seule fiche (AI_CONTEXT_INDEX_YQ_ARGS_BYTES),
#      avec une fiche illisible : même sortie.
# Sans yq, les deux modes prennent le même chemin awk : le test le signale et sort.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-index-batch.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
r="$tmp/repo"

fail() {
  echo "✗ $*" >&2
  exit 1
}

if ! command -v yq >/dev/null 2>&1 || ! yq --version 2>&1 | grep -E 'v?4\.' >/dev/null; then
  echo "SKIP test-build-feature-index-batch : yq v4 absent, lecture groupée non utilisée"
  exit 0
fi

mkdir -p "$r/.ai/scripts" "$r/.ai/schema" "$r/.docs/features/core" "$r/.docs/features/quality"
cp "$repo_root/.ai/scripts/build-feature-index.sh" "$r/.ai/scripts/build-feature-index.sh"
cp "$repo_root/.ai/scripts/_lib.sh" "$r/.ai/scripts/_lib.sh"
cp "$repo_root/.ai/schema/feature.schema.json" "$r/.ai/schema/feature.schema.json"
cat > "$r/.ai/config.yml" <<'YAML'
docs_root: ".docs"
project_id: "index-batch-test"
YAML

# compare <libellé> <chemin attendu : groupee|repli> [VAR=valeur…] — les
# affectations ne s'appliquent qu'à la lecture groupée.
compare() {
  local label="$1" expected="$2"
  shift 2
  (
    cd "$r"
    AI_CONTEXT_INDEX_BATCH=0 bash .ai/scripts/build-feature-index.sh > ../a.json 2> ../a.err \
      || fail "$label : traitement par fiche en échec"
    env "$@" bash .ai/scripts/build-feature-index.sh > ../b.json 2> ../b.err \
      || fail "$label : lecture groupée en échec"
    # Sortie capturée avant le filtre : `grep -q` fermerait le tuyau (pipefail).
    dbg="$(env "$@" AI_CONTEXT_DEBUG=1 bash .ai/scripts/build-feature-index.sh 2>&1 >/dev/null)"
    if printf '%s\n' "$dbg" | grep '^\[debug.*lecture groupée :' >/dev/null; then path=groupee; else path=repli; fi
    [[ "$path" == "$expected" ]] || fail "$label : chemin '$path' au lieu de '$expected'"
    jq -S 'del(.generated_at)' ../a.json > ../a.n
    jq -S 'del(.generated_at)' ../b.json > ../b.n
    cmp -s ../a.n ../b.n || { diff ../a.n ../b.n | sed -n '1,20p' >&2; fail "$label : features différent"; }
    cmp -s ../a.err ../b.err || { diff ../a.err ../b.err | sed -n '1,20p' >&2; fail "$label : avertissements différents"; }
  )
}

f="$r/.docs/features"
cat > "$f/core/normale.md" <<'MD'
---
id: normale
scope: core
title: "Titre : avec \"guillemets\""
status: active
depends_on: [quality/autre]
touches:
  - src/**
touches_shared: [docs/**]
keywords: [index, cache]
capabilities: [lecture]
product:
  bet: "pari"
  portfolio: {horizon: now}
  n: 1.0
  m: 1e3
external_refs: {tfs: 123}
progress:
  phase: implement
  step: "étape"
  blockers:
    - bloqueur
  resume_hint: reprendre ici
  updated: 2026-11-22
---

# Normale

---

Un filet dans le corps.
MD
printf '# Sans frontmatter\n\nTexte.\n' > "$f/core/sans-frontmatter.md"
printf -- '---\n---\n# Vide\n' > "$f/core/vide.md"
printf -- '---\n# seulement un commentaire\n---\n' > "$f/core/commentaire.md"
printf 'Texte avant\n---\nid: avant-filet\nstatus: active\n---\n' > "$f/core/avant-filet.md"
printf -- '---\nid: 123\nstatus: active\n---\n' > "$f/core/numerique.md"
printf -- '---\nid: Majuscules\nstatus: active\n---\n' > "$f/core/majuscules.md"
printf -- '---\nid: café\nstatus: active\n---\n' > "$f/core/accent.md"
printf -- '---\ntitle: sans id ni scope\nstatus: draft\n---\n' > "$f/quality/sans-id.md"
printf -- '---\nid: mots-invalides\nkeywords: ["", 3, ok]\nstatus: active\n---\n' > "$f/quality/mots-invalides.md"
printf -- '---\nid: hors-enum\nstatus: wip\n---\n' > "$f/quality/hors-enum.md"
printf -- '---\nid: separateur\ntitle: "a\\x1eb"\nstatus: active\n---\n' > "$f/quality/separateur.md"
printf -- '---\nid: bloc\nstatus: active\ntitle: |\n  ligne 1\n  ligne 2\n\n---\n' > "$f/quality/bloc.md"
printf -- '---\nid: bloc-garde\nstatus: active\ntitle: |+\n  garde\n\n\n---\n' > "$f/quality/bloc-garde.md"
printf -- '---\nid: touches-texte\nstatus: active\ntouches: src/a\nkeywords: texte\n---\n' > "$f/quality/touches-texte.md"
printf -- '---\nid: liste\n---\n' > "$f/quality/a b.md"
compare "mesh piégé" groupee

printf -- '---\nid: [\nstatus: active\n---\n' > "$f/quality/illisible.md"
compare "YAML illisible" groupee
compare "YAML illisible, paquets d'une fiche" groupee AI_CONTEXT_INDEX_YQ_ARGS_BYTES=1
rm "$f/quality/illisible.md"

printf -- '---\nid: multi\n--- x\nstatus: active\n---\n' > "$f/quality/multi.md"
compare "ligne --- x" groupee
rm "$f/quality/multi.md"

compare "retour au mesh piégé" groupee
printf -- '---\nid: ajoutee\nscope: core\nstatus: active\n---\n' > "$f/core/ajoutee.md"
compare "fiche ajoutée" groupee
rm "$f/core/normale.md"
compare "fiche supprimée" groupee
mv "$f/core/ajoutee.md" "$f/core/renommee.md"
compare "fiche renommée" groupee
jq -e '[.features[].path] | index(".docs/features/core/renommee.md") != null' "$tmp/b.json" >/dev/null \
  || fail "fiche renommée absente de l'index"

echo "✓ test-build-feature-index-batch : lecture groupée identique au traitement par fiche"
