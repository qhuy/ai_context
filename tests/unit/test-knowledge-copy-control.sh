#!/bin/bash
# test-knowledge-copy-control.sh — workflow/knowledge-rule-copy-campaign, lot 3.
#
# Couvre, sur le corpus figé de tests/fixtures/knowledge-copies-corpus.sh :
# - l'exception « pas une copie » (external_refs.knowledge_not_copy) : motif
#   d'exclusion `not_copy` dans `copies`, refus de `--check` ;
# - le contrôle des copies restantes `check-links --copies` : un problème
#   `unlinked_copy` par candidate des références signées (dépôt courant,
#   voisin indiqué, hub), `copies_unavailable` pour une référence dont
#   l'inventaire échoue, sortie inchangée sans l'option ;
# - les codes de sortie (`--gate --copies` informatif sauf
#   knowledge.copies_strict: true, `--strict --copies` bloquant) ;
# - l'inventaire insensible à AIC_COPY_ALL dans l'environnement ;
# - un voisin indiqué mais illisible : aucune ligne de copie, sorties et codes
#   identiques sans signature ;
# - deux noms vers le même voisin et un nom vers le dépôt courant : aucun
#   doublon ;
# - la parité entre `check-links --copies` et `copies <référence>`, et les
#   index construits une seule fois ;
# - l'état après campagne : seules les divergences en attente restent.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-knowledge-control.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"
unset AI_CONTEXT_NEIGHBOR_REPOS AI_CONTEXT_KNOWLEDGE_HUB AI_CONTEXT_KNOWLEDGE_LINKS_STRICT \
  AI_CONTEXT_KNOWLEDGE_COPIES_STRICT AIC_COPY_ALL

fail() {
  echo "✗ $*" >&2
  exit 1
}

# shellcheck source=../fixtures/business-knowledge-corpus.sh
. "$repo_root/tests/fixtures/business-knowledge-corpus.sh"
# shellcheck source=../fixtures/knowledge-copies-corpus.sh
. "$repo_root/tests/fixtures/knowledge-copies-corpus.sh"

mkdir -p "$tmp/a/.ai/scripts" "$tmp/a/.ai/schema" "$tmp/voisin/.ai"
for script in _lib.sh _vcs.sh _knowledge.sh _knowledge-review.sh check-knowledge.sh build-knowledge-index.sh knowledge.sh build-feature-index.sh; do
  cp "$repo_root/.ai/scripts/$script" "$tmp/a/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$repo_root/.ai/schema/knowledge.schema.json" "$tmp/a/.ai/schema/"
config='docs_root: ".docs"\nproject_id: "copies-test"\n'
printf "$config" > "$tmp/a/.ai/config.yml"
printf 'docs_root: ".docs"\nproject_id: "voisin"\n' > "$tmp/voisin/.ai/config.yml"
build_copies_corpus "$tmp/a" "$tmp/voisin"
printf 'voisin=../voisin\n' > "$tmp/a/.ai/neighbors.local"
(cd "$tmp/a" && git init -q)

cd "$tmp/a"
k() { bash .ai/scripts/knowledge.sh "$@"; }
REF=feature://crm/conditions-beneficiaire
VREF=feature://voisin/crm/regle-voisine
HREF=knowledge://crm/relance-eligibilite
F=.docs/features

# --- Exception « pas une copie » ---------------------------------------------
inv="$(k copies "$REF" --json)"
jq -e '
  ([.candidates[].id] | index("export-declare") | not)
  and ([.excluded[] | select(.id == "export-declare") | .reason] == ["not_copy"])
' <<<"$inv" >/dev/null || fail "copies : export-declare doit être exclue not_copy : $(jq -c '[.excluded[] | .id + ":" + .reason]' <<<"$inv")"
text="$(k copies "$REF")"
[[ "$text" == *"export-declare.md : déclarée pas une copie"* ]] || fail "copies : libellé not_copy absent du texte"
dline="$(grep -n "^Exporte aussi" "$F/crm/export-declare.md" | cut -d: -f1)"
rc=0; out="$(k copies "$REF" --check "$F/crm/export-declare.md:$dline" 2>&1)" || rc=$?
[[ "$rc" -eq 1 && "$out" == *"déclarée pas une copie"* ]] || fail "--check sur une fiche déclarée pas une copie : code $rc attendu 1 ($out)"

# Réserve 1 du lot 2 : l'inventaire ignore AIC_COPY_ALL de l'environnement.
[[ "$(AIC_COPY_ALL=1 k copies "$REF" --json)" == "$inv" ]] || fail "copies : AIC_COPY_ALL=1 change l'inventaire"
[[ "$(COPIES_CACHE="$tmp/absent" k copies "$REF" --json)" == "$inv" ]] || fail "copies : COPIES_CACHE de l'environnement lu"

# --- check-links --copies ----------------------------------------------------
base="$(k check-links --hub hub --json)"
jq -e 'all(.[]; .problem != "unlinked_copy" and .problem != "copies_unavailable")' <<<"$base" >/dev/null \
  || fail "check-links sans --copies : problème de copie inattendu"
all="$(k check-links --hub hub --copies --json)"
# Sans --copies, sortie inchangée : les problèmes de liens sont les mêmes.
[[ "$(jq -c '[.[] | select(.problem != "unlinked_copy" and .problem != "copies_unavailable")]' <<<"$all")" == "$(jq -c '.' <<<"$base")" ]] \
  || fail "check-links --copies : problèmes de liens modifiés"
copies_of() { jq -c --arg u "$2" '[.[] | select(.problem == "unlinked_copy" and .uri == $u) | .feature] | sort' <<<"$1"; }
[[ "$(copies_of "$all" "$REF")" == '["billetterie/revente","crm/export-entrepot","crm/seuils-proches","crm/terme-coupe","crm/vente-guichet","front/espace-client"]' ]] \
  || fail "check-links --copies : copies de $REF inattendues : $(copies_of "$all" "$REF")"
[[ "$(copies_of "$all" "$VREF")" == '["crm/remboursement-guichet"]' ]] \
  || fail "check-links --copies : copies de $VREF inattendues : $(copies_of "$all" "$VREF")"
[[ "$(copies_of "$all" "$HREF")" == '["billetterie/relance-billets","crm/relance-panier"]' ]] \
  || fail "check-links --copies : copies de $HREF inattendues : $(copies_of "$all" "$HREF")"
jq -e '
  (map(select(.problem == "unlinked_copy" or .problem == "copies_unavailable") | .uri)
   | (index("knowledge://crm/relance-copie") | not) and (index("knowledge://crm/glossaire-relance") | not))
  and any(.[]; .problem == "copies_unavailable" and .uri == "feature://crm/emoji")
  and all(.[] | select(.problem == "unlinked_copy"); (.passages | length) > 0 and .passages[0].line > 0)
' <<<"$all" >/dev/null || fail "check-links --copies : références refusées ou passages inattendus"
text="$(k check-links --hub hub --copies)"
[[ "$text" == *"crm/vente-guichet -> $REF : copie probable sans lien"* ]] || fail "check-links --copies : libellé de copie absent du texte"

# --- Codes de sortie ---------------------------------------------------------
gate_rc="$(k check-links --hub hub --gate >/dev/null 2>&1; echo $?)"
rc="$(k check-links --hub hub --gate --copies >/dev/null 2>&1; echo $?)"
[[ "$rc" == "$gate_rc" ]] || fail "--gate --copies : code $rc, attendu $gate_rc (copies informatives par défaut)"
printf "${config}knowledge:\n  copies_strict: true\n" > .ai/config.yml
rc="$(k check-links --hub hub --gate --copies >/dev/null 2>&1; echo $?)"
[[ "$rc" == 1 ]] || fail "--gate --copies avec copies_strict : code $rc, attendu 1"
printf "$config" > .ai/config.yml
rc="$(k check-links --hub hub --strict --copies >/dev/null 2>&1; echo $?)"
[[ "$rc" == 1 ]] || fail "--strict --copies : code $rc, attendu 1"

# --- Parité avec copies <référence> ------------------------------------------
n=0
while IFS= read -r uri; do
  expected="$(k copies "$uri" --hub hub --json | jq -c '[.candidates[] | {feature: (.scope + "/" + .id), passages: [.passages[] | {line, end_line}]}] | sort_by(.feature)')"
  got="$(jq -c --arg u "$uri" '[.[] | select(.problem == "unlinked_copy" and .uri == $u) | {feature, passages}] | sort_by(.feature)' <<<"$all")"
  [[ "$got" == "$expected" ]] || fail "parité : $uri : $got attendu $expected"
  n=$((n + 1))
done < <(jq -r '[.[] | select(.problem == "unlinked_copy") | .uri] | unique[]' <<<"$all")
[[ "$n" -ge 4 ]] || fail "parité : $n références comparées, au moins 4 attendues"
n=0
while IFS=$'\t' read -r uri detail; do
  rc=0; err="$(k copies "$uri" --hub hub --json 2>&1 >/dev/null)" || rc=$?
  [[ "$rc" -eq 1 && "${err%%$'\n'*}" == "knowledge: $detail" ]] || fail "parité : $uri : « $detail » attendu, copies rend $rc « $err »"
  n=$((n + 1))
done < <(jq -r '.[] | select(.problem == "copies_unavailable") | [.uri, .detail] | @tsv' <<<"$all")
[[ "$n" -ge 1 ]] || fail "parité : aucun copies_unavailable comparé"

# Les index sont construits une fois, quel que soit le nombre de références :
# fiches (dépôt courant, voisin cité par un lien, voisin lu pour ses copies) et
# hub (contrôle des liens, puis recherche des copies).
for script in build-feature-index.sh build-knowledge-index.sh; do
  cp ".ai/scripts/$script" "$tmp/tmp/$script.orig"
  awk -v cible="$tmp/tmp/$script.calls" 'NR == 2 { print "echo appel >> \"" cible "\"" } { print }' "$tmp/tmp/$script.orig" > ".ai/scripts/$script"
done
[[ "$(k check-links --hub hub --copies --json)" == "$all" ]] || fail "constructions comptées : sortie différente"
calls() { wc -l < "$tmp/tmp/$1.calls" | tr -d ' '; }
[[ "$(calls build-feature-index.sh)" == 3 && "$(calls build-knowledge-index.sh)" == 2 ]] \
  || fail "index reconstruits : fiches $(calls build-feature-index.sh) (3 attendus), hub $(calls build-knowledge-index.sh) (2 attendus)"
for script in build-feature-index.sh build-knowledge-index.sh; do cp "$tmp/tmp/$script.orig" ".ai/scripts/$script"; done

# --- Voisins en double -------------------------------------------------------
printf 'voisin=../voisin\nvoisin-bis=../voisin\nmoi=.\n' > .ai/neighbors.local
dup="$(k check-links --hub hub --copies --json)"
[[ "$dup" == "$all" ]] || fail "voisins en double : sortie différente : $(jq -c '[.[] | select(.problem == "unlinked_copy") | .uri + " " + .feature] | group_by(.) | map(select(length > 1) | .[0])' <<<"$dup") ; uri : $(jq -c '[.[].uri] | unique' <<<"$dup")"

# --- Voisin indiqué mais illisible -------------------------------------------
printf 'voisin=../voisin\nabsent=../nulle-part\n' > .ai/neighbors.local
[[ "$(k check-links --hub hub --copies --json)" == "$all" ]] || fail "voisin absent : sortie de check-links --copies modifiée"
printf 'voisin=../voisin\n' > .ai/neighbors.local

# Projet sans aucune signature : --copies ne change ni la sortie ni le code.
mkdir -p "$tmp/b/.ai" "$tmp/b/hub"
cp -R "$tmp/a/.ai/scripts" "$tmp/a/.ai/schema" "$tmp/b/.ai/"
printf "$config" > "$tmp/b/.ai/config.yml"
_bk_feature "$tmp/b" crm regle active "Règle" "" 'external_refs: {}' "Règle." reference
_bk_feature "$tmp/b" crm livrable active "Livrable" "" 'external_refs: {}' "Livre."
printf 'absent=../nulle-part\n' > "$tmp/b/.ai/neighbors.local"
(cd "$tmp/b" && git init -q)
cd "$tmp/b"
run() { local rc=0 out; out="$(k check-links --hub hub "$@" 2>&1)" || rc=$?; printf '%s\n[code %s]' "$out" "$rc"; }
same_without_copies() {
  local label="$1" strict flags
  for strict in false true; do
    printf "${config}knowledge:\n  copies_strict: $strict\n" > .ai/config.yml
    for flags in "" --json --gate "--gate --json" --strict "--strict --json"; do
      # shellcheck disable=SC2086  # liste d'options volontairement découpée.
      [[ "$(run $flags --copies)" == "$(run $flags)" ]] \
        || fail "$label, copies_strict $strict, « $flags » : --copies change la sortie : $(run $flags --copies)"
    done
  done
}
same_without_copies "sans signature, voisin absent"
[[ "$(run --gate --copies)" == *"aucun problème"*"[code 0]" ]] || fail "sans signature, voisin absent : gate attendue sans problème"
_bk_feature "$tmp/b" crm citant active "Citant" "" \
  $'external_refs:\n  knowledge_applies: [feature://absent/crm/regle]' "Cite."
same_without_copies "sans signature, voisin absent cité"
[[ "$(k check-links --hub hub --copies --json | jq -c '[.[].problem]')" == '["neighbor_unavailable"]' ]] \
  || fail "voisin absent cité : neighbor_unavailable seul attendu"
cd "$tmp/a"

# --- Après campagne ------------------------------------------------------------
# Fidèles reprises (lien knowledge_applies), faux positif déclaré : il ne reste
# que les divergences en attente.
set_refs() {
  local file="$1" key="$2" uri="$3"
  awk -v k="$key" -v u="$uri" '$0 == "external_refs: {}" && !done { print "external_refs:"; print "  " k ": [" u "]"; done = 1; next } { print }' \
    "$file" > "$tmp/tmp/fiche.md" && cat "$tmp/tmp/fiche.md" > "$file"
}
for f in crm/vente-guichet front/espace-client crm/terme-coupe; do set_refs "$F/$f.md" knowledge_applies "$REF"; done
set_refs "$F/crm/export-entrepot.md" knowledge_not_copy "$REF"
after="$(k check-links --hub hub --copies --json)"
[[ "$(copies_of "$after" "$REF")" == '["billetterie/revente","crm/seuils-proches"]' ]] \
  || fail "après campagne : copies restantes inattendues : $(copies_of "$after" "$REF")"

echo "✓ knowledge copies : exception pas une copie ; check-links --copies ; codes ; après campagne"
