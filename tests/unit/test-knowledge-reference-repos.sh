#!/bin/bash
# test-knowledge-reference-repos.sh — workflow/knowledge-reference-repo-routing.
#
# 1. `knowledge repos` : sans déclaration, aucune entrée et code 0 ; une
#    déclaration valide (avec et sans dossier) est rendue ; une liste vide
#    écrite `[]` vaut absence de déclaration ; une ligne mal formée, une
#    application en double, une liste en ligne non vide ou une déclaration
#    dans la configuration partagée sont refusées.
# 2. `knowledge check-links --copies` : même sortie sans clé, avec une liste
#    vide et avec une déclaration (la déclaration ne change pas les liens).
# 3. `knowledge copies` : sans knowledge_parts, rien ne change (la fiche liée à
#    une autre part reste candidate) ; quand les parts se déclarent, une fiche
#    liée à une autre part de la même règle sort de l'inventaire, motif
#    « part », dans le dépôt de code comme dans un dépôt de cadrage ; le champ
#    posé sur une fiche qui n'est ni référence ni contrat n'exclut rien.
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
k "$tmp/cadrage" repos | grep "aucune déclaration" >/dev/null || fail "repos sans déclaration : message attendu"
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
k "$tmp/cadrage" repos | grep "paiement → dépôt appli-b, dossier à fixer à la première référence" >/dev/null \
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
for empty in '[]' '[ ]' '[]   # aucune application'; do
  printf 'knowledge:\n  reference_repos: %s\n' "$empty" > "$tmp/cadrage/.ai/project/config.yml"
  out="$(k "$tmp/cadrage" repos --json)" || fail "repos : liste vide « $empty » refusée"
  [[ "$out" == "[]" ]] || fail "repos : liste vide « $empty », [] attendu ($out)"
done
ok "liste vide écrite [] : aucune entrée, code 0"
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

# check-links ne lit pas la déclaration : même sortie sans clé, avec une liste
# vide et avec une déclaration.
links() { local rc=0 out; out="$(k "$tmp/cadrage" check-links --json --copies 2>/dev/null)" || rc=$?; printf '%s\nrc=%s\n' "$out" "$rc"; }
links_none="$(links)"
printf 'knowledge:\n  reference_repos: []\n' > "$tmp/cadrage/.ai/project/config.yml"
links_empty="$(links)"
printf 'knowledge:\n  reference_repos:\n    - billetterie|appli-a\n    - paiement|appli-b\n' > "$tmp/cadrage/.ai/project/config.yml"
links_decl="$(links)"
rm "$tmp/cadrage/.ai/project/config.yml"
[[ "$links_none" == *'"unlinked_copy"'* ]] || fail "check-links --copies : sortie inattendue ($links_none)"
[[ "$links_empty" == "$links_none" ]] || fail "check-links : la liste vide change la sortie"
[[ "$links_decl" == "$links_none" ]] || fail "check-links : la déclaration change la sortie"
ok "check-links --copies : même sortie sans clé, avec liste vide et avec déclaration"

# Une seule part déclare l'autre : le dépôt de code ne connaît pas appli-b par
# son nom ; la fiche locale regle-b ne déclare rien : rien ne change là.
sed -i.bak 's|^external_refs: {}$|external_refs:\n  knowledge_parts: [feature://appli-b/crm/regle-b]|' "$tmp/a/.docs/features/crm/regle-a.md"
rm "$tmp/a/.docs/features/crm/regle-a.md.bak"
grep -q 'knowledge_parts' "$tmp/a/.docs/features/crm/regle-a.md" || fail "préparation : knowledge_parts non posé"
(cd "$tmp/a" && bash .ai/scripts/build-feature-index.sh --write >/dev/null)
got_c="$(k "$tmp/cadrage" copies --json feature://appli-a/crm/regle-a | reasons)"
[[ "$got_c" == '[".docs/features/cadre/evolution.md=linked",".docs/features/cadre/paiement.md=part"]' ]] \
  || fail "cadrage, part déclarée par la référence : $got_c"
k "$tmp/cadrage" copies feature://appli-a/crm/regle-a | grep "liée à une autre part de la règle" >/dev/null \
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

# Le champ posé sur une fiche ordinaire (ni référence ni contrat) n'exclut ni
# cette fiche ni celles qui la lient.
_bk_feature "$tmp/b" crm faux-part active "Note qui se dit part" "[]" "external_refs:
  knowledge_parts: [feature://appli-a/crm/regle-a]" "Recopie NB_MOD_BENEF dans une note."
_bk_feature "$tmp/b" crm lie-faux active "Écran lié à la note" "[]" "external_refs:
  knowledge_applies: [feature://crm/faux-part]" "Recopie NB_MOD_BENEF à l'écran."
(cd "$tmp/b" && bash .ai/scripts/build-feature-index.sh --write >/dev/null)
got_f="$(k "$tmp/b" copies --json feature://appli-a/crm/regle-a | reasons)"
[[ "$got_f" == '[".docs/features/crm/faux-part.md=candidate",".docs/features/crm/lie-faux.md=candidate",".docs/features/crm/regle-b.md=part",".docs/features/crm/sans-lien.md=candidate",".docs/features/crm/service-b.md=part"]' ]] \
  || fail "knowledge_parts sur une fiche ordinaire : $got_f"
ok "knowledge_parts sur une fiche ordinaire : elle et la fiche qui la lie restent candidates"

# check-features : forme de knowledge_parts signalée, jamais bloquante.
cp "$repo_root/.ai/scripts/check-features.sh" "$tmp/b/.ai/scripts/"
_bk_feature "$tmp/b" crm part-formes active "Part aux liens invalides" "[]" "external_refs:
  knowledge_parts: [feature://Crm/Majuscule, knowledge://hub/regle, feature://appli-a/crm/regle-a]" \
  "Part de règle." reference
_bk_feature "$tmp/b" crm vide-part active "Fiche ordinaire, liste de parts vide" "[]" "external_refs:
  knowledge_parts: []" "Sans part."
for id in regle-b service-b sans-lien faux-part lie-faux part-formes vide-part; do mkdir -p "$tmp/b/src/crm/$id" && : > "$tmp/b/src/crm/$id/x.ts"; done
(cd "$tmp/b" && bash .ai/scripts/build-feature-index.sh --write >/dev/null)
cf_rc=0
cf="$(cd "$tmp/b" && bash .ai/scripts/check-features.sh --no-write 2>&1)" || cf_rc=$?
[[ "$cf_rc" -eq 0 ]] || fail "check-features : une forme de knowledge_parts ne doit pas bloquer ($cf)"
grep -q "external_refs.knowledge_parts : lien feature mal formé « feature://Crm/Majuscule »" <<<"$cf" \
  || fail "check-features : part mal formée non signalée ($cf)"
grep -q "external_refs.knowledge_parts : « knowledge://hub/regle » n'est pas une part" <<<"$cf" \
  || fail "check-features : part hors feature:// non signalée ($cf)"
grep -q "faux-part.md : external_refs.knowledge_parts ignoré : seule une fiche de type reference ou contract" <<<"$cf" \
  || fail "check-features : knowledge_parts sur une fiche ordinaire non signalé ($cf)"
if grep -q "regle-b.md : external_refs.knowledge_parts\|appli-a/crm/regle-a\|vide-part.md : external_refs.knowledge_parts" <<<"$cf"; then
  fail "check-features : part valide signalée à tort ($cf)"
fi
ok "check-features : part mal formée, part hors feature:// et champ sur une fiche ordinaire signalés, sans bloquer"

echo "✅ test-knowledge-reference-repos PASS"
