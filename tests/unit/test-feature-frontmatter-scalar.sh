#!/bin/bash
# test-feature-frontmatter-scalar.sh — core/aic-shell-frontmatter-scalar.
#
# Le helper lit une scalaire du frontmatter dans la fiche (source de vérité),
# borné au premier bloc ---, avec une normalisation sensible aux guillemets :
# une valeur mal formée ressort telle quelle (hors énumération ⇒ scellée pour
# les gardes), jamais « réparée » en une valeur valide.

set -euo pipefail
repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-ffs.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
. "$repo_root/.ai/scripts/_lib.sh"
fail() { echo "✗ $*" >&2; exit 1; }
n=0
check() { # check <description> <valeur-status> <clé> <attendu>
  local desc="$1" line="$2" key="$3" want="$4" got
  printf -- '---\nid: x\nscope: core\ntitle: T\n%s\nprogress:\n  phase: %s\n  step: "s"\ntype: feature\n---\n# T\n\nstatus: active\n  phase: implement\n' "$line" "${PHASE:-spec}" > "$tmp/f.md"
  got="$(feature_frontmatter_scalar "$tmp/f.md" "$key" || true)"   # rc non nul = clé absente/illisible/dupliquée : sortie vide attendue
  [[ "$got" == "$want" ]] || fail "$desc : attendu [$want], obtenu [$got]"
  n=$((n + 1))
}
check "valeur nue"                          'status: done'               status         'done'
check "guillemets doubles englobants"       'status: "done"'             status         'done'
check "guillemets simples englobants"       "status: 'done'"             status         'done'
check "commentaire inline hors guillemets"  'status: done # à revoir'    status         'done'
check "guillemets puis commentaire"         'status: "done" # note'      status         'done'
check "commentaire DANS les guillemets"     'status: "active # TODO"'    status         'active # TODO'
check "guillemet interne (mal formé)"       'status: act"ive'            status         'act"ive'
check "apostrophe interne préservée"        "status: \"l'une\""          status         "l'une"
check "clé imbriquée progress.phase"        'status: active'             progress.phase 'spec'
PHASE='"spec # TODO"' check "phase quotée avec commentaire interne" 'status: active' progress.phase 'spec # TODO'
check "clé absente → vide"                  'status: active'             nope           ''
check "clé présente seulement dans le corps → vide (bornage frontmatter)" 'status: active' body ''
check "clé de premier niveau après le bloc progress" 'status: active'   type           'feature'
check "guillemets suivis de bruit → brut (revue n°5)"       'status: "active" junk'  status  '"active" junk'
check "apostrophes suivies de bruit → brut"                 "status: 'active' junk"  status  "'active' junk"
check "apostrophe doublée YAML dépliée"                     "status: 'active''x'"    status  "active'x"
check "guillemet fermant doublé → brut"                     'status: "active""'      status  '"active""'
check "scalaire simple avec apostrophe doublée"             "status: 'it''s'"        status  "it's"
[[ -z "$(feature_frontmatter_scalar "$tmp/absent.md" status || true)" ]] || fail "fichier absent doit rendre vide"
n=$((n + 1))
# Clé présente mais vide vs clé absente (revue n°6) : l'état passe par le code retour (revue n°10).
st() { feature_frontmatter_key_state "$1" "$2" && echo 0 || echo $?; }
printf -- '---\nid: x\nstatus: ""\n---\n' > "$tmp/e1.md"
[[ -z "$(feature_frontmatter_scalar "$tmp/e1.md" status || true)" && "$(st "$tmp/e1.md" status)" == 0 ]] || fail 'status: "" : valeur vide, état 0 (présente)'
printf -- '---\nid: x\nstatus:\n---\n' > "$tmp/e2.md"
[[ -z "$(feature_frontmatter_scalar "$tmp/e2.md" status || true)" && "$(st "$tmp/e2.md" status)" == 0 ]] || fail 'status: nu : valeur vide, état 0'
[[ "$(st "$tmp/e2.md" nope)" == 1 ]] || fail 'clé absente : état 1'
[[ "$(st "$tmp/absent.md" status)" == 2 ]] || fail 'fichier absent : état 2 (illisible)'
printf -- '# pas de frontmatter\nstatus: active\n' > "$tmp/e4.md"
[[ "$(st "$tmp/e4.md" status)" == 2 && -z "$(feature_frontmatter_scalar "$tmp/e4.md" status || true)" ]] || fail 'fichier sans frontmatter : état 2, aucune valeur'
n=$((n + 5))
printf -- '---\nid: x\nstatus: done\n---\n' > "$tmp/e5.md"; chmod 000 "$tmp/e5.md"
# Superutilisateur ou Windows : le fichier reste lisible, le cas n'existe pas.
if [[ ! -r "$tmp/e5.md" ]]; then
  [[ "$(st "$tmp/e5.md" status)" == 2 ]] || { chmod 600 "$tmp/e5.md"; fail 'fichier illisible (chmod 000) : état 2'; }
  chmod 600 "$tmp/e5.md"; n=$((n + 1))
fi
printf -- '---\nid: x\nprogress:\n  phase:\n---\n# corps\n  phase: spec\n' > "$tmp/e3.md"
[[ "$(st "$tmp/e3.md" progress.phase)" == 0 ]] || fail 'progress.phase vide : état 0'
[[ "$(st "$tmp/e3.md" progress.step)" == 1 ]] || fail 'progress.step absent : état 1 (corps ignoré)'
n=$((n + 2))
# Clés dupliquées (revues n°8-9) : état 3 et aucune valeur — jamais de sentinelle dans la valeur.
dup() { [[ "$(st "$1" "$2")" == 3 && -z "$(feature_frontmatter_scalar "$1" "$2" || true)" ]]; }
printf -- '---\nid: x\nstatus: active\ntitle: T\nstatus: done\n---\n' > "$tmp/d1.md"
dup "$tmp/d1.md" status || fail "status dupliqué : état 3, valeur vide"
printf -- '---\nid: x\nprogress:\n  phase: spec\n  phase: review\n---\n' > "$tmp/d2.md"
dup "$tmp/d2.md" progress.phase || fail "progress.phase dupliquée : état 3"
printf -- '---\nid: x\nprogress:\n  phase: spec\ntitle: T\nprogress:\n  phase: review\n---\n' > "$tmp/d3.md"
dup "$tmp/d3.md" progress.phase || fail "deux blocs progress : état 3"
[[ "$(feature_frontmatter_scalar "$tmp/d3.md" title)" == "T" ]] || fail "une clé unique reste lisible malgré un autre doublon"
printf -- '---\nid: x\nprogress:\n  phase: spec\ntitle: T\nprogress:\n  step: "s"\n---\n' > "$tmp/d4.md"
dup "$tmp/d4.md" progress.phase || fail "deux blocs progress (phase dans le premier seulement) : état 3"
printf -- '---\nid: x\nprogress:\n  step: "s"\ntitle: T\nprogress:\n  phase: spec\n---\n' > "$tmp/d5.md"
dup "$tmp/d5.md" progress.phase || fail "deux blocs progress (phase dans le second seulement) : état 3"
# Graphies non canoniques et frontmatter non refermé (revue n°11) : indéterminables (état 2), sans valeur.
printf -- '---\nid: x\nstatus: active\nstatus : done\n---\n' > "$tmp/g1.md"
[[ "$(st "$tmp/g1.md" status)" == 2 ]] || fail "'status : done' (espace avant les deux-points) : état 2"
printf -- '---\nid: x\n"status": done\n---\n' > "$tmp/g2.md"
[[ "$(st "$tmp/g2.md" status)" == 2 ]] || fail "clé quotée '\"status\": done' : état 2"
printf -- '---\nid: x\nstatus:active\n---\n' > "$tmp/g3.md"
[[ "$(st "$tmp/g3.md" status)" == 2 && -z "$(feature_frontmatter_scalar "$tmp/g3.md" status || true)" ]] || fail "'status:active' (sans espace) : état 2, aucune valeur"
printf -- '---\nid: x\nprogress :\n  phase: spec\n---\n' > "$tmp/g4.md"
[[ "$(st "$tmp/g4.md" progress.phase)" == 2 ]] || fail "'progress :' : état 2 pour progress.phase"
printf -- '---\nid: x\nprogress:\n    phase: spec\n---\n' > "$tmp/g5.md"
[[ "$(st "$tmp/g5.md" progress.phase)" == 2 ]] || fail "enfant indenté de quatre espaces : état 2"
printf -- '---\nid: x\nstatus: active\n' > "$tmp/g6.md"
[[ "$(st "$tmp/g6.md" status)" == 2 ]] || fail "frontmatter jamais refermé : état 2"
printf -- '---\nid: x\nstatus: active\nstatus_note: done\n---\n' > "$tmp/g7.md"
[[ "$(st "$tmp/g7.md" status)" == 0 && "$(feature_frontmatter_scalar "$tmp/g7.md" status)" == active ]] || fail "une clé préfixée (status_note) ne compte pas pour status"
n=$((n + 7))
# Homonymes imbriqués et blocs scalaires (revue n°12) : ignorés, la clé racine ou l'enfant direct seul compte.
printf -- '---\nid: x\nstatus: active\nexternal_refs:\n  ci:\n    status: verified\n---\n' > "$tmp/h1.md"
[[ "$(st "$tmp/h1.md" status)" == 0 && "$(feature_frontmatter_scalar "$tmp/h1.md" status)" == active ]] || fail "status imbriqué (external_refs.ci.status) ne doit pas compter : état 0, active"
printf -- '---\nid: x\nprogress:\n  history:\n    phase: review\n  phase: spec\n---\n' > "$tmp/h2.md"
[[ "$(st "$tmp/h2.md" progress.phase)" == 0 && "$(feature_frontmatter_scalar "$tmp/h2.md" progress.phase)" == spec ]] || fail "phase imbriquée (progress.history.phase) ignorée : état 0, spec"
printf -- '---\nid: x\ndescription: |\n  status: nope\n  phase: nope\nstatus: active\n---\n' > "$tmp/h3.md"
[[ "$(st "$tmp/h3.md" status)" == 0 && "$(feature_frontmatter_scalar "$tmp/h3.md" status)" == active ]] || fail "contenu d'un bloc scalaire ignoré : état 0, active"
printf -- '---\nid: x\nprogress:\n\tphase: spec\n---\n' > "$tmp/h4.md"
[[ "$(st "$tmp/h4.md" progress.phase)" == 2 ]] || fail "tabulation dans le bloc progress : état 2"
printf -- '---\nid: x\nprogress:\n  step: "s"\n  history:\n    phase: x\n---\n' > "$tmp/h5.md"
[[ "$(st "$tmp/h5.md" progress.phase)" == 1 ]] || fail "phase seulement imbriquée : état 1 (absente au niveau direct)"
n=$((n + 5))
# Le frontmatter doit commencer en ligne 1 (revue n°13) : un `---` plus loin n'en est pas un.
printf -- '# titre\n---\nid: x\nstatus: active\n---\n' > "$tmp/l1.md"
[[ "$(st "$tmp/l1.md" status)" == 2 && -z "$(feature_frontmatter_scalar "$tmp/l1.md" status || true)" ]] || fail "frontmatter ne commençant pas en ligne 1 : état 2, aucune valeur"
n=$((n + 1))
# Une valeur utilisateur `"!ambiguous"` unique est une simple valeur hors enum (revue n°10) : état 0.
printf -- '---\nid: x\nprogress:\n  phase: "!ambiguous"\n---\n' > "$tmp/u1.md"
[[ "$(st "$tmp/u1.md" progress.phase)" == 0 && "$(feature_frontmatter_scalar "$tmp/u1.md" progress.phase)" == '!ambiguous' ]] || fail "valeur !ambiguous unique : état 0, valeur brute"
n=$((n + 7))
echo "✅ test-feature-frontmatter-scalar PASS ($n cas)"
