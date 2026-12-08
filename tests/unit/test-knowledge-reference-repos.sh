#!/bin/bash
# test-knowledge-reference-repos.sh — workflow/knowledge-reference-repo-routing.
#
# 1. `knowledge repos` : sans déclaration, aucune entrée et code 0 ; une
#    déclaration valide (avec et sans dossier) est rendue ; une ligne mal
#    formée, une application en double, une liste en ligne ou une déclaration
#    dans la configuration partagée sont refusées.
# 2. `knowledge copies` : sans knowledge_parts, rien ne change (la fiche liée à
#    une autre part reste candidate) ; quand les parts se déclarent, une fiche
#    liée à une autre part de la même règle sort de l'inventaire, motif
#    « part », dans le dépôt de code comme dans un dépôt de cadrage.
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-repos.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"
unset AI_CONTEXT_NEIGHBOR_REPOS AI_CONTEXT_KNOWLEDGE_LINKS_STRICT AI_CONTEXT_KNOWLEDGE_COPIES_STRICT

fail() { echo "✗ $*" >&2; exit 1; }
ok() { echo "  ✓ $*"; }

. "$repo_root/tests/fixtures/business-knowledge-corpus.sh"

make_repo() {
  local dir="$1" pid="$2"
  mkdir -p "$dir/.ai/scripts" "$dir/.ai/schema"
  for script in _lib.sh _vcs.sh _knowledge.sh _knowledge-review.sh check-knowledge.sh build-knowledge-index.sh knowledge.sh build-feature-index.sh features-search.sh; do
    [[ -f "$repo_root/.ai/scripts/$script" ]] && cp "$repo_root/.ai/scripts/$script" "$dir/.ai/scripts/$script"
  done
  cp "$repo_root/.ai/schema/feature.schema.json" "$repo_root/.ai/schema/knowledge.schema.json" "$dir/.ai/schema/"
  printf 'docs_root: ".docs"\nproject_id: "%s"\n' "$pid" > "$dir/.ai/config.yml"
  (cd "$dir" && git init -q)
}

k() { local d="$1"; shift; (cd "$d" && bash .ai/scripts/knowledge.sh "$@"); }

echo "═══ knowledge repos ═══"
make_repo "$tmp/cadrage" cadrage
out="$(k "$tmp/cadrage" repos --json)" || fail "repos sans déclaration : code non nul"
[[ "$out" == "[]" ]] || fail "repos sans déclaration : [] attendu ($out)"
k "$tmp/cadrage" repos | grep -q "aucune déclaration" || fail "repos sans déclaration : message attendu"
mkdir -p "$tmp/cadrage/.ai/project"
printf 'coverage:\n  roots: []\n' > "$tmp/cadrage/.ai/project/config.yml"
[[ "$(k "$tmp/cadrage" repos --json)" == "[]" ]] || fail "repos : couche projet sans la clé, [] attendu"
ok "sans déclaration : aucune entrée, code 0"

cat > "$tmp/cadrage/.ai/project/config.yml" <<'EOF'
knowledge:
  reference_repos:
    # une ligne par application
    - billetterie|appli-a|.docs/features/reference   # dossier connu
    - paiement|appli-b
EOF
out="$(k "$tmp/cadrage" repos --json)"
jq -e 'length == 2
  and .[0] == {application: "billetterie", repo: "appli-a", folder: ".docs/features/reference"}
  and .[1] == {application: "paiement", repo: "appli-b", folder: null}' <<<"$out" >/dev/null \
  || fail "repos : déclaration mal rendue ($out)"
k "$tmp/cadrage" repos | grep -q "paiement → dépôt appli-b, dossier à fixer à la première référence" \
  || fail "repos texte : dépôt seul non annoncé"
ok "déclaration rendue, dossier facultatif"

expect_refused() {
  local label="$1" pattern="$2" got
  if got="$(k "$tmp/cadrage" repos 2>&1)"; then fail "repos : $label accepté"; fi
  grep -q -- "$pattern" <<<"$got" || fail "repos : $label, message attendu « $pattern » ($got)"
}
for bad in 'billetterie' 'Billetterie|appli-a' 'billetterie|' 'billetterie|appli-a|../ailleurs' 'billetterie|appli-a|/abs' 'a|b|c|d'; do
  printf 'knowledge:\n  reference_repos:\n    - %s\n' "$bad" > "$tmp/cadrage/.ai/project/config.yml"
  expect_refused "ligne « $bad »" "ligne « $bad »"
done
printf 'knowledge:\n  reference_repos:\n    - a|b\n    - a|c\n' > "$tmp/cadrage/.ai/project/config.yml"
expect_refused "application en double" "déclarée deux fois"
printf 'knowledge:\n  reference_repos: [a|b]\n' > "$tmp/cadrage/.ai/project/config.yml"
expect_refused "liste en ligne" "style bloc"
rm "$tmp/cadrage/.ai/project/config.yml"
printf 'knowledge:\n  reference_repos:\n    - a|b\n' >> "$tmp/cadrage/.ai/config.yml"
expect_refused "déclaration partagée" "configuration partagée"
printf 'docs_root: ".docs"\nproject_id: "cadrage"\n' > "$tmp/cadrage/.ai/config.yml"
ok "lignes mal formées, doublon, liste en ligne et configuration partagée refusés"

echo "═══ knowledge copies : parts d'une règle ═══"
make_repo "$tmp/a" appli-a
make_repo "$tmp/b" appli-b
sig='copy_terms:
  - NB_MOD_BENEF
copy_values:
  - 2 changements'
_bk_feature "$tmp/a" crm regle-a active "Bénéficiaire, part billetterie" "[]" "$sig
external_refs: {}" "Règle : NB_MOD_BENEF limite les changements." reference
_bk_feature "$tmp/b" crm regle-b active "Bénéficiaire, part paiement" "[]" "$sig
external_refs: {}" "Règle : NB_MOD_BENEF bloque le remboursement." reference
_bk_feature "$tmp/b" crm service-b active "Service de paiement" "[]" "external_refs:
  knowledge_applies: [feature://crm/regle-b]" "Applique NB_MOD_BENEF au remboursement."
_bk_feature "$tmp/b" crm sans-lien active "Écran sans lien" "[]" "external_refs: {}" "Recopie NB_MOD_BENEF."
_bk_feature "$tmp/cadrage" cadre evolution active "Évolution bénéficiaire" "[]" "external_refs:
  knowledge_proposes:
    - feature://appli-a/crm/regle-a
    - feature://appli-b/crm/regle-b" "Cadre NB_MOD_BENEF."
_bk_feature "$tmp/cadrage" cadre paiement active "Lot paiement" "[]" "external_refs:
  knowledge_applies: [feature://appli-b/crm/regle-b]" "Lot NB_MOD_BENEF côté paiement."
printf 'appli-a=%s\n' "$tmp/a" > "$tmp/b/.ai/neighbors.local"
printf 'appli-a=%s\nappli-b=%s\n' "$tmp/a" "$tmp/b" > "$tmp/cadrage/.ai/neighbors.local"
for d in a b cadrage; do (cd "$tmp/$d" && bash .ai/scripts/build-feature-index.sh --write >/dev/null); done

reasons() { jq -c '[(.candidates[] | {p: .path, r: "candidate"}), (.excluded[] | {p: .path, r: .reason})] | sort_by(.p) | map(.p + "=" + .r)'; }

before_b="$(k "$tmp/b" copies --json feature://appli-a/crm/regle-a)" || fail "copies (dépôt de code) sans parts : code non nul"
before_c="$(k "$tmp/cadrage" copies --json feature://appli-a/crm/regle-a)" || fail "copies (cadrage) sans parts : code non nul"
[[ "$(reasons <<<"$before_b")" == '[".docs/features/crm/regle-b.md=candidate",".docs/features/crm/sans-lien.md=candidate",".docs/features/crm/service-b.md=candidate"]' ]] \
  || fail "sans parts, dépôt de code : inventaire inattendu $(reasons <<<"$before_b")"
[[ "$(reasons <<<"$before_c")" == '[".docs/features/cadre/evolution.md=linked",".docs/features/cadre/paiement.md=candidate"]' ]] \
  || fail "sans parts, cadrage : inventaire inattendu $(reasons <<<"$before_c")"
jq -e '.reference | keys == ["id","path","repo","scope","status","title","type","uri"]' <<<"$before_b" >/dev/null \
  || fail "copies : forme de la référence changée ($(jq -c '.reference | keys' <<<"$before_b"))"
ok "sans knowledge_parts : les fiches liées à l'autre part restent candidates"

# Une seule part déclare l'autre : le dépôt de code ne connaît pas appli-b par
# son nom ; la fiche locale regle-b ne déclare rien : rien ne change là.
sed -i.bak 's|^external_refs: {}$|external_refs:\n  knowledge_parts: [feature://appli-b/crm/regle-b]|' "$tmp/a/.docs/features/crm/regle-a.md"
rm "$tmp/a/.docs/features/crm/regle-a.md.bak"
grep -q 'knowledge_parts' "$tmp/a/.docs/features/crm/regle-a.md" || fail "préparation : knowledge_parts non posé"
(cd "$tmp/a" && bash .ai/scripts/build-feature-index.sh --write >/dev/null)
got_c="$(k "$tmp/cadrage" copies --json feature://appli-a/crm/regle-a | reasons)"
[[ "$got_c" == '[".docs/features/cadre/evolution.md=linked",".docs/features/cadre/paiement.md=part"]' ]] \
  || fail "cadrage, part déclarée par la référence : $got_c"
k "$tmp/cadrage" copies feature://appli-a/crm/regle-a | grep -q "liée à une autre part de la règle" \
  || fail "copies texte : motif part non affiché"
ok "dépôt de cadrage : la fiche liée à l'autre part sort de l'inventaire (motif part)"

sed -i.bak 's|^external_refs: {}$|external_refs:\n  knowledge_parts: [feature://appli-a/crm/regle-a]|' "$tmp/b/.docs/features/crm/regle-b.md"
rm "$tmp/b/.docs/features/crm/regle-b.md.bak"
(cd "$tmp/b" && bash .ai/scripts/build-feature-index.sh --write >/dev/null)
got_b="$(k "$tmp/b" copies --json feature://appli-a/crm/regle-a | reasons)"
[[ "$got_b" == '[".docs/features/crm/regle-b.md=part",".docs/features/crm/sans-lien.md=candidate",".docs/features/crm/service-b.md=part"]' ]] \
  || fail "dépôt de code, parts déclarées des deux côtés : $got_b"
ok "dépôt de code : l'autre part et la fiche qui l'applique sortent de l'inventaire ; une fiche sans lien reste candidate"

if k "$tmp/b" copies --check .docs/features/crm/service-b.md:7 feature://appli-a/crm/regle-a >/dev/null 2>"$tmp/err"; then
  fail "--check sur une fiche part doit être refusé"
fi
grep -q "part : liée à une autre part de la règle" "$tmp/err" || fail "--check : motif part attendu ($(cat "$tmp/err"))"
ok "--check refuse une fiche liée à une autre part"

echo "✅ test-knowledge-reference-repos PASS"
