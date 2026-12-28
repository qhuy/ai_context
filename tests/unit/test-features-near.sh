#!/bin/bash
# test-features-near.sh — core/feature-intent-retrieval, workflow/pre-turn-reminder.
#
# Fiches proches d'une phrase : classement par rareté, accents et pluriels, lecture
# du « Résumé », option --near, ajout à la recherche texte sans toucher au JSON ni
# au code de sortie, et citation unique par session dans le rappel de tour.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-near.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "✗ $*" >&2; exit 1; }

mkdir -p "$tmp/.ai/scripts" "$tmp/.ai/schema" "$tmp/.docs/features/back"
for s in _lib.sh _features-near.sh features-search.sh build-feature-index.sh pre-turn-reminder.sh; do
  cp "$repo_root/.ai/scripts/$s" "$tmp/.ai/scripts/$s"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$tmp/.ai/schema/"
printf 'docs_root: ".docs"\nproject_id: "near-test"\n' > "$tmp/.ai/config.yml"
printf 'RAPPEL\n' > "$tmp/.ai/reminder.md"

fiche() { # <id> <statut> <titre> <résumé>
  printf -- '---\nid: %s\nscope: back\ntitle: %s\nstatus: %s\ntype: feature\ndepends_on: []\ntouches: []\n---\n\n# %s\n\n## Résumé\n\n%s\n\n## Objectif\n\nMOT_HORS_RESUME girafe\n' \
    "$1" "$3" "$2" "$3" "$4" > "$tmp/.docs/features/back/$1.md"
}
fiche factures "done" "Génération des factures clients" "Chaque projet reçoit ses factures par courriel."
fiche remises active "Remises commerciales" "Le projet calcule les remises d'un client fidèle."
fiche exports "done" "Exports comptables" "Le projet écrit un fichier pour le logiciel comptable."
fiche retrait deprecated "Ancienne génération de factures" "Le projet n'utilise plus ces factures clients."
for i in 1 2 3 4 5 6 7 8; do fiche "bruit-$i" "done" "Sujet numéro $i" "Le projet a une partie $i."; done

cd "$tmp"
bash .ai/scripts/build-feature-index.sh --write >/dev/null
near() { bash .ai/scripts/features-search.sh --near --json "$@"; }

[[ "$(near -- "la facture du client n'est plus générée dans le projet" | jq -r '.[0].id')" == factures ]] \
  || fail "phrase entière : fiche des factures attendue en tête"
[[ "$(near -- "LOGICIEL COMPTABLE" | jq -r '.[0].id')" == exports ]] || fail "mot du seul « Résumé » non trouvé"
[[ "$(near -- "GENERATION" | jq -r '.[0].id')" == factures || "$(near -- "GENERATION" | jq -r '.[0].id')" == retrait ]] \
  || fail "accents : « GENERATION » doit trouver « Génération »"
out="$(near -- "girafe")" && fail "un mot hors du « Résumé » ne doit rien trouver"
[[ "$out" == "[]" ]] || fail "aucune fiche proche : [] attendu ($out)"
rc=0; out="$(near -- "le la les pour avec")" || rc=$?
[[ "$rc" == 1 && "$out" == "[]" ]] || fail "mots vides seuls : [] et code 1 attendus ($rc : $out)"
# Grand index : la source ne doit pas écrire dans un tube fermé (code 141).
jq '.features |= [range(0; 60) as $i | .[]]' .ai/.feature-index.json > grand.json
rc=0; bash -c 'set -euo pipefail; . .ai/scripts/_features-near.sh; features_near grand.json "$PWD" "le la pour" 5' || rc=$?
[[ "$rc" == 0 ]] || fail "mots vides sur un grand index : code $rc"
[[ "$(near --limit 2 -- "projet" | jq length)" == 2 ]] || fail "--limit non respecté"
near --status active -- "factures clients" | jq -e 'all(.status == "active")' >/dev/null || fail "--status non respecté"
near -- 'factures "clients" $(touch pwned) \n `touch pwned`' >/dev/null || fail "caractères spéciaux : recherche en échec"
[[ ! -e pwned ]] || fail "le texte cherché a été exécuté"
rc=0; bash .ai/scripts/features-search.sh --near --rules x >/dev/null 2>&1 || rc=$?
[[ "$rc" == 2 ]] || fail "--near avec --rules : code 2 attendu"
echo "  ✓ --near : rareté, accents, pluriels, résumé, filtres"

# La recherche ordinaire garde son contrat ; seule la sortie texte s'enrichit.
q="la facture du client fidèle disparue hier matin sans raison apparente"
rc=0; out="$(bash .ai/scripts/features-search.sh --json -- "$q")" || rc=$?
[[ "$rc" == 1 && "$out" == "[]" ]] || fail "JSON strict modifié ($rc : $out)"
rc=0; out="$(bash .ai/scripts/features-search.sh -- "$q")" || rc=$?
[[ "$rc" == 1 && "$out" == *"Fiches proches"*"back/factures"* ]] || fail "fiches proches attendues en texte ($rc : $out)"
out="$(bash .ai/scripts/features-search.sh -- "Exports comptables")"
[[ "$(grep -c 'back/exports ' <<< "$out")" == 1 ]] || fail "une fiche déjà trouvée ne doit pas être répétée"
mv .ai/scripts/_features-near.sh .ai/near.off
bash .ai/scripts/features-search.sh -- "Exports comptables" >/dev/null || fail "sans la lib, la recherche ordinaire doit marcher"
# MSYS2_ARG_CONV_EXCL : sinon Git Bash réécrit « /aic … » en chemin Windows avant jq.
turn() { MSYS2_ARG_CONV_EXCL='*' jq -nc --arg s "$1" --arg p "$2" '{session_id: $s, prompt: $p}' | bash .ai/scripts/pre-turn-reminder.sh; }
[[ "$(turn n0 "la génération des factures clients")" == *RAPPEL* ]] || fail "sans la lib, le rappel doit marcher"
{ cat .ai/near.off; echo '<<<<<<< conflit'; } > .ai/scripts/_features-near.sh
bash .ai/scripts/features-search.sh -- "Exports comptables" >/dev/null 2>&1 || fail "lib abîmée : la recherche ordinaire doit marcher"
rc=0; bash .ai/scripts/features-search.sh --near -- "Exports comptables" >/dev/null 2>&1 || rc=$?
[[ "$rc" == 1 ]] || fail "lib abîmée : --near doit signaler la lib en erreur (code $rc)"
[[ "$(turn n5 "la génération des factures clients" 2>/dev/null)" == *RAPPEL* ]] || fail "lib abîmée : le rappel doit marcher"
mv .ai/near.off .ai/scripts/_features-near.sh
echo "  ✓ recherche ordinaire : JSON et code inchangés, fiches proches en texte"

# Rappel de tour.
demande="corrige la génération des factures clients"
out="$(turn n1 "$demande")"
[[ "$out" == *"Fiches proches de la demande"*"back/factures — "* ]] || fail "rappel : fiche proche attendue ($out)"
[[ "$out" != *"back/retrait — "* ]] || fail "rappel : une fiche dépréciée ne doit pas être proposée"
[[ "$(turn n1 "$demande")" != *"back/factures — "* ]] || fail "rappel : une fiche ne doit être citée qu'une fois par session"
[[ "$(turn n2 "$demande")" == *"back/factures — "* ]] || fail "rappel : une autre session repart de zéro"
# Même sujet, tour suivant : les fiches pas encore citées prennent la place des autres.
for i in 1 2 3 4 5; do fiche "quota-$i" active "Quota mensuel plafonné partenaire $i" "Compte les appels."; done
bash .ai/scripts/build-feature-index.sh --write >/dev/null
[[ "$(turn n6 "quota mensuel plafonné partenaire" | grep -c 'back/quota-')" == 3 && "$(turn n6 "quota mensuel plafonné partenaire" | grep -c 'back/quota-')" == 2 ]] \
  || fail "rappel : trois fiches au plus, puis les suivantes"
for muet in "merci" "ok, continue" "/aic génération des factures clients" "<note>génération des factures clients</note>"; do
  [[ "$(turn n3 "$muet")" != *"Fiches proches de la demande"* ]] || fail "rappel : silence attendu pour « $muet »"
done
bash .ai/scripts/pre-turn-reminder.sh --format=json <<< "$(jq -nc --arg p "$demande" '{prompt: $p}')" \
  | jq -e '.hookSpecificOutput.additionalContext | contains("back/factures — ")' >/dev/null || fail "rappel JSON : fiche proche attendue"
if command -v yq >/dev/null 2>&1; then
  printf 'context:\n  prompt_candidates: 0\n' >> .ai/config.yml
  [[ "$(turn n4 "$demande")" != *"Fiches proches de la demande"* ]] || fail "prompt_candidates: 0 doit couper l'ajout"
fi
echo "  ✓ rappel de tour : fiches proches, une fois par session, silence sinon"

echo "✅ test-features-near PASS"
