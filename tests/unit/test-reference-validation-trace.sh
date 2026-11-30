#!/bin/bash
# test-reference-validation-trace.sh — core/feature-reference-lifecycle-accuracy.
#
# Trace de validation d'une règle métier `planned`, lue par le lecteur de
# relecture (`_knowledge-review.sh`, knowledge_reference_review_json) :
# ligne « - AAAA-MM-JJ : règle validée, à implémenter, par <validateur> —
# `<id>/review/<date>-validation.md` » de « ## Historique / décisions »,
# fichier confiné dans <id>/review/, en-tête kind/validator/decision/
# reference_sha256. Cas : trace valide ; absente (sans ligne, sans fichier,
# trace d'une autre fiche, ligne dans un bloc de code) ; en-tête incomplet
# (sans décision, sans validateur, kind différent) ; empreinte différente
# (scellée fausse, règle modifiée après validation) ; validateur modèle
# (en-tête, ligne, les deux). Recherche : cycle de vie, exactitude et
# validation affichés en mots ; champ JSON `accuracy` absent d'un contrat
# technique.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
for bin in jq; do
  command -v "$bin" >/dev/null 2>&1 || { echo "⏭️  test-reference-validation-trace SKIP ($bin absent)"; exit 0; }
done
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-validation-trace.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"

fail() {
  echo "✗ $*" >&2
  exit 1
}

p="$tmp/p"
mkdir -p "$p/.ai/scripts" "$p/.ai/schema" "$p/.docs/features/reference" "$p/.docs/features/core"
for script in _lib.sh _vcs.sh _knowledge-review.sh build-feature-index.sh features-search.sh; do
  cp "$repo_root/.ai/scripts/$script" "$p/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$p/.ai/schema/"
printf 'docs_root: ".docs"\nproject_id: "validation-trace-test"\n' > "$p/.ai/config.yml"

fiche() {
  # fiche <chemin> <scope> <id> <type> <statut> <titre> ; corps sur stdin.
  {
    printf -- '---\nid: %s\nscope: %s\ntitle: "%s"\nstatus: %s\ntype: %s\n' "$3" "$2" "$6" "$5" "$4"
    printf 'keywords:\n  - %s\ndepends_on: []\ntouches: []\n---\n\n' "$6"
    cat
  } > "$p/.docs/features/$1"
}
xref() {
  # xref <id> <statut> <lignes d'historique> [bandeau 0|1] [section 0|1]
  {
    [[ "${4:-1}" == 1 ]] && printf '%s\n\n' "> Règle décrite d'après le code, non relue par le métier."
    printf '# %s\n\nRévision du code lue : r1\n\n' "$1"
    [[ "${5:-1}" == 1 ]] && printf '%s\n\n%s\n%s\n\n' "## Incohérences ouvertes" "| ID | Nature | Fiche | Constat | Question |" "|---|---|---|---|---|"
    printf '## Historique / décisions\n\n%s\n' "$3"
  } | fiche "reference/$1.md" reference "$1" reference "$2" "$1 vendeur"
}
# Scellement : chaque fichier @auto reçoit l'empreinte actuelle de sa fiche.
seal_reports() {
  local r id fp
  while IFS= read -r r; do
    id="$(basename "$(dirname "$(dirname "$r")")")"
    [[ -f "$p/.docs/features/reference/$id.md" ]] || continue
    fp="$(bash -c '. "$1"; knowledge_reference_fingerprint "$2"' _ "$p/.ai/scripts/_knowledge-review.sh" "$p/.docs/features/reference/$id.md")"
    sed -i.bak "s/^reference_sha256: @auto$/reference_sha256: $fp/" "$r" && rm -f "$r.bak"
  done < <(grep -rl '^reference_sha256: @auto$' "$p/.docs/features/reference" 2>/dev/null)
}

fiche core/contrat-technique.md core contrat-technique contract active "contrat technique lecture ecran" <<'FICHE'
# Contrat technique

## Historique / décisions

- 2026-11-01 : création.
FICHE

(cd "$p" && git init -q)
cd "$p"
rev() { seal_reports; bash -c '. .ai/scripts/_knowledge-review.sh; knowledge_reference_review_json "$1"' _ ".docs/features/reference/$1.md"; }

validation() {
  # validation <id> <validateur|""> <décision|""> [kind] [empreinte]
  mkdir -p ".docs/features/reference/$1/review"
  {
    printf -- '---\n'
    [[ -n "${4-validation}" ]] && printf 'kind: %s\n' "${4-validation}"
    [[ -n "$2" ]] && printf 'validator: %s\n' "$2"
    [[ -n "$3" ]] && printf 'decision: %s\n' "$3"
    printf 'reference_sha256: %s\n---\n\nValidation du texte de la règle.\n' "${5-@auto}"
  } > ".docs/features/reference/$1/review/2026-11-30-validation.md"
}
vline() { printf -- '- 2026-11-30 : règle validée, à implémenter, par %s — `%s/review/2026-11-30-validation.md`.' "$2" "$1"; }
val() { rev "$1" | jq -c '{validation_present, validated, validated_at, validated_by, validation_path, validation_problem, rule_state}'; }

validation val-ok metier-crm "ticket CRM-12"
xref val-ok planned "$(vline val-ok metier-crm)" 0 0
[[ "$(val val-ok)" == '{"validation_present":true,"validated":true,"validated_at":"2026-11-30","validated_by":"metier-crm","validation_path":"val-ok/review/2026-11-30-validation.md","validation_problem":null,"rule_state":true}' ]] \
  || fail "trace de validation valide : $(val val-ok)"

xref val-sans-ligne planned "- 2026-11-29 : création." 0 0
[[ "$(val val-sans-ligne)" == '{"validation_present":false,"validated":false,"validated_at":null,"validated_by":null,"validation_path":null,"validation_problem":"absente","rule_state":false}' ]] \
  || fail "sans ligne de validation : $(val val-sans-ligne)"

xref val-sans-fichier planned "$(vline val-sans-fichier metier-crm)" 0 0
[[ "$(rev val-sans-fichier | jq -r '[.validation_present, .validated, .validation_problem] | join(",")')" == "true,false,absente" ]] \
  || fail "fichier de validation absent : $(val val-sans-fichier)"

validation val-sans-decision metier-crm ""
xref val-sans-decision planned "$(vline val-sans-decision metier-crm)" 0 0
[[ "$(rev val-sans-decision | jq -r .validation_problem)" == entete_incomplet ]] \
  || fail "en-tête sans décision : $(val val-sans-decision)"
validation val-mauvais-kind metier-crm "ticket CRM-12" review
xref val-mauvais-kind planned "$(vline val-mauvais-kind metier-crm)" 0 0
[[ "$(rev val-mauvais-kind | jq -r .validation_problem)" == entete_incomplet ]] \
  || fail "en-tête kind: review accepté : $(val val-mauvais-kind)"
validation val-sans-validateur "" "ticket CRM-12"
xref val-sans-validateur planned "$(vline val-sans-validateur metier-crm)" 0 0
[[ "$(rev val-sans-validateur | jq -r .validation_problem)" == entete_incomplet ]] \
  || fail "en-tête sans validateur : $(val val-sans-validateur)"
# Valeurs YAML vides de sens : nulles, commentaire seul, collections, blocs,
# alias ou chaîne d'espaces ne renseignent ni le validateur ni la décision.
n=0
BS='\' # antislash littéral pour les échappements YAML
TAB=$'\t' # tabulation réelle : `a:<TAB>b` est un en-tête YAML invalide
for vide in 'null' 'Null' 'NULL' '~' '# à renseigner' '[]' '{}' '[metier-crm]' '|' '>' '*ancre' '"   "' "'  '" '""' '~ # à renseigner' \
  "\"${BS}u0020${BS}t\"" '"\t"' '!!null null' '!!str metier-crm' '&a metier-crm' "\"metier${BS}u002dcrm\"" "'l''équipe'" '"null"' '- metier-crm' \
  '"metier-crm" suite' '---' '.' 'a: b' "a:${TAB}b" 'metier\crm' '%x' '@x'; do
  n=$((n + 1))
  validation "val-vide-d$n" metier-crm "$vide"
  xref "val-vide-d$n" planned "$(vline "val-vide-d$n" metier-crm)" 0 0
  [[ "$(rev "val-vide-d$n" | jq -r '[.validated, .validation_problem] | join(",")')" == "false,entete_incomplet" ]] \
    || fail "décision vide de sens acceptée ($vide) : $(val "val-vide-d$n")"
  validation "val-vide-v$n" "$vide" "ticket CRM-12"
  xref "val-vide-v$n" planned "$(vline "val-vide-v$n" metier-crm)" 0 0
  [[ "$(rev "val-vide-v$n" | jq -r '[.validated, .validation_problem] | join(",")')" == "false,entete_incomplet" ]] \
    || fail "validateur vide de sens accepté ($vide) : $(val "val-vide-v$n")"
done
# Une chaîne entre guillemets ou suivie d'un commentaire reste renseignée.
validation val-guillemets '"metier-crm"' "'ticket CRM-12' # réunion du 30"
xref val-guillemets planned "$(vline val-guillemets metier-crm)" 0 0
[[ "$(rev val-guillemets | jq -r '[.validated, (.validation_problem // "-")] | join(",")')" == "true,-" ]] \
  || fail "valeurs entre guillemets refusées : $(val val-guillemets)"
# Entre guillemets, deux-points suivi d'une tabulation reste une chaîne valide.
validation val-guillemets-tab metier-crm "\"ticket:${TAB}CRM-12\""
xref val-guillemets-tab planned "$(vline val-guillemets-tab metier-crm)" 0 0
[[ "$(rev val-guillemets-tab | jq -r '[.validated, (.validation_problem // "-")] | join(",")')" == "true,-" ]] \
  || fail "décision citée avec tabulation refusée : $(val val-guillemets-tab)"
# Un modèle entre guillemets suivi d'un commentaire reste reconnu comme modèle.
n=0
for modele in '"claude" # fournisseur' "'claude-opus' # relecture" '"gpt-5" #x'; do
  n=$((n + 1))
  validation "val-modele-c$n" "$modele" "ticket CRM-12"
  xref "val-modele-c$n" planned "$(vline "val-modele-c$n" metier-crm)" 0 0
  [[ "$(rev "val-modele-c$n" | jq -r '[.validated, .validation_problem] | join(",")')" == "false,validateur_modele" ]] \
    || fail "validateur modèle commenté accepté ($modele) : $(val "val-modele-c$n")"
done
# Clé dupliquée : l'en-tête est ambigu, la trace est refusée.
validation val-cle-double metier-crm "ticket CRM-12"
perl -0pi -e 's/^decision: (.*)$/decision: $1\ndecision: null/m' .docs/features/reference/val-cle-double/review/2026-11-30-validation.md
xref val-cle-double planned "$(vline val-cle-double metier-crm)" 0 0
[[ "$(rev val-cle-double | jq -r '[.validated, .validation_problem] | join(",")')" == "false,entete_incomplet" ]] \
  || fail "clé decision dupliquée acceptée : $(val val-cle-double)"
# Doublons de kind et de l'empreinte : même refus, la première occurrence ne fait pas foi.
validation val-kind-double metier-crm "ticket CRM-12"
perl -0pi -e 's/^kind: (.*)$/kind: $1\nkind: review/m' .docs/features/reference/val-kind-double/review/2026-11-30-validation.md
xref val-kind-double planned "$(vline val-kind-double metier-crm)" 0 0
[[ "$(rev val-kind-double | jq -r '[.validated, .validation_problem] | join(",")')" == "false,entete_incomplet" ]] \
  || fail "clé kind dupliquée acceptée : $(val val-kind-double)"
validation val-sha-double metier-crm "ticket CRM-12"
perl -0pi -e 's/^reference_sha256: (.*)$/reference_sha256: $1\nreference_sha256: 0000000000000000000000000000000000000000000000000000000000000000/m' .docs/features/reference/val-sha-double/review/2026-11-30-validation.md
xref val-sha-double planned "$(vline val-sha-double metier-crm)" 0 0
[[ "$(rev val-sha-double | jq -r '[.validated, .validation_problem] | join(",")')" == "false,entete_incomplet" ]] \
  || fail "clé reference_sha256 dupliquée acceptée : $(val val-sha-double)"
# En-tête en liste blanche : une clé écrite autrement (guillemets, espace
# avant les deux-points, indentation, majuscule, clé complexe) ou un en-tête
# non fermé rend la trace incomplète, quel que soit le champ visé.
n=0
for ligne in '"decision": null' "'decision': null" 'decision : null' '"validator": claude' "'validator': claude" \
  'validator : claude' '  decision: null' 'Decision: null' '? decision' '{decision: null}' '- decision: null' 'decision'; do
  n=$((n + 1))
  validation "val-cle-autre$n" metier-crm "ticket CRM-12"
  LIGNE="$ligne" perl -0pi -e 's/^(reference_sha256: .*)$/$1\n$ENV{LIGNE}/m' ".docs/features/reference/val-cle-autre$n/review/2026-11-30-validation.md"
  xref "val-cle-autre$n" planned "$(vline "val-cle-autre$n" metier-crm)" 0 0
  [[ "$(rev "val-cle-autre$n" | jq -r '[.validated, .validation_problem] | join(",")')" == "false,entete_incomplet" ]] \
    || fail "clé écrite autrement acceptée ($ligne) : $(val "val-cle-autre$n")"
done
validation val-non-ferme metier-crm "ticket CRM-12"
perl -0pi -e 's/\n---\n\nValidation/\n\nValidation/' .docs/features/reference/val-non-ferme/review/2026-11-30-validation.md
xref val-non-ferme planned "$(vline val-non-ferme metier-crm)" 0 0
[[ "$(rev val-non-ferme | jq -r '.validated')" == false ]] \
  || fail "en-tête non fermé accepté : $(val val-non-ferme)"
# Lignes vides et commentaires de l'en-tête restent admis.
validation val-commentaire metier-crm "ticket CRM-12"
perl -0pi -e 's/^(kind: validation)$/# trace de validation\n\n$1/m' .docs/features/reference/val-commentaire/review/2026-11-30-validation.md
xref val-commentaire planned "$(vline val-commentaire metier-crm)" 0 0
[[ "$(rev val-commentaire | jq -r '.validated')" == true ]] \
  || fail "en-tête commenté refusé : $(val val-commentaire)"

validation val-empreinte metier-crm "ticket CRM-12" validation 0000
xref val-empreinte planned "$(vline val-empreinte metier-crm)" 0 0
[[ "$(rev val-empreinte | jq -r .validation_problem)" == empreinte_differente ]] \
  || fail "empreinte différente acceptée : $(val val-empreinte)"
# Règle modifiée après la validation : la trace est périmée.
validation val-modifiee metier-crm "ticket CRM-12"
xref val-modifiee planned "$(vline val-modifiee metier-crm)" 0 0
rev val-modifiee >/dev/null
perl -pi -e 's/^(Révision du code lue : r1)$/$1\n\nNouveau paragraphe de la règle./' .docs/features/reference/val-modifiee.md
[[ "$(rev val-modifiee | jq -r .validation_problem)" == empreinte_differente ]] \
  || fail "règle modifiée après validation acceptée : $(val val-modifiee)"

validation val-modele claude "ticket CRM-12"
xref val-modele planned "$(vline val-modele claude)" 0 0
[[ "$(rev val-modele | jq -r .validation_problem)" == validateur_modele ]] \
  || fail "validateur modèle (en-tête et ligne) accepté : $(val val-modele)"
validation val-modele-entete gpt-5 "ticket CRM-12"
xref val-modele-entete planned "$(vline val-modele-entete metier-crm)" 0 0
[[ "$(rev val-modele-entete | jq -r .validation_problem)" == validateur_modele ]] \
  || fail "validateur modèle dans l'en-tête accepté : $(val val-modele-entete)"
validation val-modele-ligne metier-crm "ticket CRM-12"
xref val-modele-ligne planned "$(vline val-modele-ligne Claude)" 0 0
[[ "$(rev val-modele-ligne | jq -r .validation_problem)" == validateur_modele ]] \
  || fail "validateur modèle dans la ligne accepté : $(val val-modele-ligne)"

# Ligne dans un bloc de code : invisible, donc absente.
validation val-bloc metier-crm "ticket CRM-12"
xref val-bloc planned "$(printf '```\n%s\n```' "$(vline val-bloc metier-crm)")" 0 0
[[ "$(rev val-bloc | jq -r '[.validation_present, .validation_problem] | join(",")')" == "false,absente" ]] \
  || fail "ligne de validation dans un bloc de code prise en compte : $(val val-bloc)"

# Hors du dossier gouverné : jamais une preuve.
xref val-hors-dossier planned '- 2026-11-30 : règle validée, à implémenter, par metier-crm — `val-ok/review/2026-11-30-validation.md`.' 0 0
[[ "$(rev val-hors-dossier | jq -r .validation_problem)" == absente ]] \
  || fail "trace d'une autre fiche acceptée : $(val val-hors-dossier)"

# Recherche : statut et exactitude en mots, validation affichée.
validation regle-prevue metier-crm "ticket CRM-12"
fiche reference/regle-prevue.md reference regle-prevue reference planned "regle prevue remise fidelite" <<'FICHE'
# Remise fidélité

Révision du code lue : r1

## Historique / décisions

- 2026-11-30 : règle validée, à implémenter, par metier-crm — `regle-prevue/review/2026-11-30-validation.md`.
FICHE
perl -pi -e 's/^status: planned$/status: planned\naccuracy: to_propagate/' .docs/features/reference/regle-prevue.md
seal_reports
out="$(bash .ai/scripts/features-search.sh --json -- remise fidelite)"
jq -e '.[] | select(.id == "regle-prevue") | .accuracy == "to_propagate" and .review.validated == true' <<<"$out" >/dev/null \
  || fail "recherche JSON : accuracy ou validation absents : $out"
text="$(bash .ai/scripts/features-search.sh -- remise fidelite)"
grep -qx "    cycle de vie : prévue, pas encore codée" <<<"$text" || fail "recherche texte : cycle de vie absent ($text)"
grep -qx "    exactitude : à répercuter" <<<"$text" || fail "recherche texte : exactitude absente ($text)"
grep -qx "    validation : règle validée le 2026-11-30 par metier-crm" <<<"$text" || fail "recherche texte : validation absente ($text)"
out="$(bash .ai/scripts/features-search.sh --json -- contrat technique lecture ecran)"
jq -e '.[] | select(.id == "contrat-technique") | has("accuracy") | not' <<<"$out" >/dev/null \
  || fail "recherche JSON : accuracy posé sur un contrat technique"

echo "✅ test-reference-validation-trace PASS"
