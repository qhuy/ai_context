#!/bin/bash
# test-knowledge-rule-lifecycle.sh — workflow/knowledge-rule-planned-then-verified.
#
# Cycle d'une référence de règle métier contrôlé par `knowledge check-links
# --reviews` (et `--changed`) et rendu par `knowledge impacts` :
# - scénario règle nouvelle : draft/to_validate proposée par un livrable,
#   validation (planned/to_propagate, trace valide), knowledge_applies accepté,
#   livrable en review ⇒ applies_unverified bloquant, vérification et
#   relecture signée ⇒ active, gate verte, livrable done, décision aligned ;
# - scénario reprise : active/to_validate non relue, copie divergente
#   (conflict), décision signée (to_propagate), campagne (aligned) ;
# - cas limites : trace absente, validateur « claude », texte modifié après
#   validation, `aligned` avec incohérence dans et hors du changement (dont un
#   fichier indexé plus une référence modifiée hors index, et une lecture du
#   changement en échec qui laisse tout bloquant), deux livrables sur
#   la même règle, planned puis archived, reviews_strict: false, bandeau et
#   exactitude discordants, aligned avec une proposition ouverte, exactitude
#   absente informative ;
# - `planned` traité comme ouvert par auto-worklog-flush, auto-progress et
#   resume-features.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
for bin in jq git; do
  command -v "$bin" >/dev/null 2>&1 || { echo "⏭️  test-knowledge-rule-lifecycle SKIP ($bin absent)"; exit 0; }
done
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-rule-lifecycle.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tmp"
export TMPDIR="$tmp/tmp"
unset AI_CONTEXT_NEIGHBOR_REPOS AI_CONTEXT_KNOWLEDGE_HUB AI_CONTEXT_KNOWLEDGE_REVIEWS_STRICT AI_CONTEXT_KNOWLEDGE_LINKS_STRICT

fail() {
  echo "✗ $*" >&2
  exit 1
}

p="$tmp/p"
mkdir -p "$p/.ai/scripts" "$p/.ai/schema" "$p/.docs/features/reference" "$p/.docs/features/back" "$p/hub/knowledge" "$p/src"
for script in _lib.sh _vcs.sh _knowledge.sh _knowledge-review.sh check-knowledge.sh build-knowledge-index.sh knowledge.sh build-feature-index.sh \
    auto-worklog-flush.sh auto-progress.sh resume-features.sh; do
  cp "$repo_root/.ai/scripts/$script" "$p/.ai/scripts/$script"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$repo_root/.ai/schema/knowledge.schema.json" "$p/.ai/schema/"
printf 'docs_root: ".docs"\nproject_id: "rule-lifecycle-test"\n' > "$p/.ai/config.yml"
cd "$p"
git init -q
git config user.email test@example.invalid
git config user.name test

R=.docs/features/reference

# ref <id> <statut> <exactitude|-> ; corps sur stdin.
ref() {
  {
    printf -- '---\nid: %s\nscope: reference\ntitle: "%s relance"\nstatus: %s\ntype: reference\n' "$1" "$1" "$2"
    [[ "$3" == "-" ]] || printf 'accuracy: %s\n' "$3"
    printf 'keywords:\n  - %s relance\ndepends_on: []\ntouches: []\n---\n\n' "$1"
    cat
  } > "$R/$1.md"
}
# liv <id> <statut> <phase> <relation applies|proposes> <cible>...
liv() {
  local id="$1" st="$2" ph="$3" rel="$4"
  shift 4
  {
    printf -- '---\nid: %s\nscope: back\ntitle: "%s ecran"\nstatus: %s\ntype: feature\n' "$id" "$id" "$st"
    printf 'keywords:\n  - %s ecran\ndepends_on: []\ntouches: []\n' "$id"
    printf 'external_refs:\n  knowledge_%s:\n' "$rel"
    local t
    for t in "$@"; do printf '    - feature://reference/%s\n' "$t"; done
    printf 'progress:\n  phase: %s\n  step: ""\n  blockers: []\n  resume_hint: ""\n  updated: "2026-11-30"\n---\n\n# %s\n' "$ph" "$id"
  } > ".docs/features/back/$id.md"
}
# Corps d'une référence : règle, révision, incohérences (lignes en $2),
# historique ($3), bandeau si $4 = 1.
body() {
  [[ "${4:-0}" == 1 ]] && printf '%s\n\n' "> Règle décrite d'après le code, non relue par le métier."
  printf '# Règle %s\n\n## Règle\n\nUn panier abandonné est relancé après %s heures.\n\nRévision du code lue : r1\n\n' "$1" "${RULE_HOURS:-24}"
  printf '## Incohérences ouvertes\n\n| ID | Nature | Fiche | Constat | Question |\n|---|---|---|---|---|\n%s\n\n' "$2"
  printf '## Historique / décisions\n\n%s\n' "$3"
}
seal() {
  # seal <id> : remplace @auto par l'empreinte actuelle dans les rapports de la fiche.
  local fp f
  fp="$(bash -c '. "$1"; knowledge_reference_fingerprint "$2"' _ .ai/scripts/_knowledge-review.sh "$R/$1.md")"
  for f in "$R/$1/review/"*.md; do
    [[ -f "$f" ]] || continue
    sed -i.bak "s/^reference_sha256: @auto\$/reference_sha256: $fp/" "$f" && rm -f "$f.bak"
  done
}
validation_file() {
  # validation_file <id> <validateur>
  mkdir -p "$R/$1/review"
  printf -- '---\nkind: validation\nvalidator: %s\ndecision: ticket CRM-12\nreference_sha256: @auto\n---\n\nTexte validé.\n' "$2" \
    > "$R/$1/review/2026-11-30-validation.md"
}
verif_file() {
  # verif_file <id> <nom> : rapport de vérification contre le code (codex).
  mkdir -p "$R/$1/review"
  printf -- '---\nreviewer: codex\nverdict: go\nrevision: r1\nproduction: identique\nreference_sha256: @auto\n---\n\n## Éléments vérifiés\n\n- délai : `src/relance.sql:12`\n' \
    > "$R/$1/review/$2"
}
vline() { printf -- '- 2026-11-30 : règle validée, à implémenter, par %s — `%s/review/2026-11-30-validation.md`.' "$2" "$1"; }
signed_lines() {
  printf -- '- 2026-12-01 : règle extraite du code par claude.\n- 2026-12-02 : règle relue par metier-crm, rapport `%s/review/2026-12-02-verif.md`.' "$1"
}
cross_lines() {
  printf -- '- 2026-12-01 : règle extraite du code par claude.\n- 2026-12-01 : relecture croisée par codex — `%s/review/2026-12-01-croisee.md`, verdict go.' "$1"
}

probs() {
  # Problèmes de relecture et de cycle, triés : « fiche:problème[:i] » (i = informatif).
  bash .ai/scripts/knowledge.sh check-links --hub hub --json --reviews "$@" \
    | jq -r '[.[] | select(.relation == "review" or .problem == "applies_unverified")
        | .feature + ":" + .problem + (if .informative == true then ":i" else "" end)] | sort | join(" ")'
}
gate_rc() {
  local rc=0
  bash .ai/scripts/knowledge.sh check-links --hub hub --gate --reviews "$@" >/dev/null 2>&1 || rc=$?
  echo "$rc"
}

# --- Scénario règle nouvelle ------------------------------------------------
# 1. Cadrage : brouillon à valider, proposé par le livrable.
body relance-panier "" "- 2026-11-29 : création au cadrage." | ref relance-panier draft to_validate
liv ecran-relance active implement proposes relance-panier
[[ -z "$(probs)" ]] || fail "brouillon proposé : aucun problème attendu, obtenu : $(probs)"

# 2. Validation par le propriétaire : planned/to_propagate, trace valide ;
#    le livrable applique la règle prévue (accepté, pas applies_draft).
validation_file relance-panier metier-crm
body relance-panier "" "$(vline relance-panier metier-crm)" | ref relance-panier planned to_propagate
seal relance-panier
liv ecran-relance active implement applies relance-panier
links="$(bash .ai/scripts/knowledge.sh check-links --hub hub --json --reviews)"
[[ "$(jq 'length' <<<"$links")" == 0 ]] || fail "règle planned validée appliquée en implement : aucun problème attendu : $links"
[[ "$(gate_rc)" == 0 ]] || fail "gate verte attendue tant que le livrable est en implement"

# Impacts : statut, exactitude, livrable non bloqué en implement.
imp="$(bash .ai/scripts/knowledge.sh impacts --json feature://reference/relance-panier)"
jq -e '.status == "planned" and .accuracy == "to_propagate"
  and (.impacts | length == 1) and .impacts[0].phase == "implement" and .impacts[0].blocked == false' >/dev/null <<<"$imp" \
  || fail "impacts : statut, exactitude et livrable non bloqué attendus : $imp"

# 3. Livrable en review : clôture bloquée.
liv ecran-relance active review applies relance-panier
[[ "$(probs)" == "back/ecran-relance:applies_unverified" ]] || fail "livrable en review sur règle planned : $(probs)"
[[ "$(gate_rc)" == 1 ]] || fail "gate bloquée attendue (applies_unverified)"
# Bloquant même avec --changed, livrable non modifié (il est dans le changement de clôture par principe).
[[ "$(gate_rc --changed)" == 1 ]] || fail "applies_unverified doit bloquer même avec --changed"
bash .ai/scripts/knowledge.sh check-links --hub hub --reviews 2>/dev/null | grep 'règle encore prévue' >/dev/null \
  || fail "libellé en mots de applies_unverified attendu"
imp="$(bash .ai/scripts/knowledge.sh impacts --json feature://reference/relance-panier)"
jq -e '.impacts[0].blocked == true' >/dev/null <<<"$imp" || fail "impacts : livrable en review bloqué attendu : $imp"
bash .ai/scripts/knowledge.sh impacts feature://reference/relance-panier | grep 'exactitude : to_propagate' >/dev/null \
  || fail "impacts texte : exactitude attendue"
bash .ai/scripts/knowledge.sh impacts feature://reference/relance-panier | grep 'clôture bloquée' >/dev/null \
  || fail "impacts texte : clôture bloquée attendue"
# Statut done du livrable : même blocage.
liv ecran-relance done done applies relance-panier
[[ "$(probs)" == "back/ecran-relance:applies_unverified" ]] || fail "livrable done sur règle planned : $(probs)"

# 4. Vérification contre le code et relecture signée : active, gate verte.
liv ecran-relance active review applies relance-panier
verif_file relance-panier 2026-12-02-verif.md
body relance-panier "" "$(vline relance-panier metier-crm)
$(signed_lines relance-panier)" | ref relance-panier active to_propagate
seal relance-panier
[[ -z "$(probs)" ]] || fail "règle vérifiée et signée : aucun problème attendu, obtenu : $(probs)"
[[ "$(gate_rc)" == 0 ]] || fail "gate verte attendue après vérification"

# 5. Livrable done, puis décision humaine aligned.
liv ecran-relance done done applies relance-panier
body relance-panier "" "$(vline relance-panier metier-crm)
$(signed_lines relance-panier)" | ref relance-panier active aligned
[[ -z "$(probs)" ]] || fail "aligned signée sans incohérence : aucun problème attendu : $(probs)"

# --- Cas limites ------------------------------------------------------------
# Trace absente : validation_invalid (motif absente), pas de manque « non relue ».
body sans-trace "" "- 2026-11-29 : création." | ref sans-trace planned to_propagate
out="$(bash .ai/scripts/knowledge.sh check-links --hub hub --json --reviews | jq -c '[.[] | select(.feature == "reference/sans-trace")]')"
jq -e 'length == 1 and .[0].problem == "validation_invalid" and (.[0].detail | test("absente|introuvable"))' >/dev/null <<<"$out" \
  || fail "planned sans trace : validation_invalid seul attendu : $out"
rm -f "$R/sans-trace.md"

# Validateur modèle.
validation_file par-claude claude
body par-claude "" "$(vline par-claude claude)" | ref par-claude planned to_propagate
seal par-claude
out="$(bash .ai/scripts/knowledge.sh check-links --hub hub --json --reviews | jq -c '[.[] | select(.feature == "reference/par-claude")]')"
jq -e 'length == 1 and .[0].problem == "validation_invalid" and (.[0].detail | test("modèle"))' >/dev/null <<<"$out" \
  || fail "validateur claude : validation_invalid (modèle) attendu : $out"
rm -rf "$R/par-claude.md" "$R/par-claude"

# Texte modifié après validation.
validation_file texte-change metier-crm
body texte-change "" "$(vline texte-change metier-crm)" | ref texte-change planned to_propagate
seal texte-change
RULE_HOURS=48 body texte-change "" "$(vline texte-change metier-crm)" | ref texte-change planned to_propagate
out="$(bash .ai/scripts/knowledge.sh check-links --hub hub --json --reviews | jq -c '[.[] | select(.feature == "reference/texte-change")]')"
jq -e 'length == 1 and .[0].problem == "validation_invalid" and (.[0].detail | test("changé"))' >/dev/null <<<"$out" \
  || fail "texte modifié après validation : validation_invalid (empreinte) attendu : $out"
rm -rf "$R/texte-change.md" "$R/texte-change"

# Deux livrables sur la même règle prévue : seuls ceux en review/done bloquent.
validation_file partagee metier-crm
body partagee "" "$(vline partagee metier-crm)" | ref partagee planned to_propagate
seal partagee
liv ecran-a active review applies partagee
liv ecran-b active implement applies partagee
[[ "$(probs)" == "back/ecran-a:applies_unverified" ]] || fail "deux livrables, un en review : $(probs)"
liv ecran-b active review applies partagee
[[ "$(probs)" == "back/ecran-a:applies_unverified back/ecran-b:applies_unverified" ]] || fail "deux livrables en review : $(probs)"

# planned puis archived : plus de blocage de cycle (retired relève du contrôle des liens).
body partagee "" "$(vline partagee metier-crm)" | ref partagee archived to_propagate
[[ -z "$(probs)" ]] || fail "règle archivée : aucun problème de cycle attendu : $(probs)"
links="$(bash .ai/scripts/knowledge.sh check-links --hub hub --json --reviews)"
jq -e '[.[] | select(.feature == "back/ecran-a")] | length == 1 and .[0].problem == "retired"' >/dev/null <<<"$links" \
  || fail "règle archivée : retired attendu pour le livrable : $links"
rm -rf "$R/partagee.md" "$R/partagee" .docs/features/back/ecran-a.md .docs/features/back/ecran-b.md

# reviews_strict: false : problème listé, gate informative.
validation_file souple metier-crm
body souple "" "$(vline souple metier-crm)" | ref souple planned to_propagate
seal souple
liv ecran-souple active review applies souple
[[ "$(gate_rc)" == 1 ]] || fail "reviews_strict par défaut : gate bloquée attendue"
printf 'knowledge:\n  reviews_strict: false\n' >> .ai/config.yml
[[ "$(gate_rc)" == 0 ]] || fail "reviews_strict: false : gate informative attendue"
[[ "$(probs)" == "back/ecran-souple:applies_unverified" ]] || fail "reviews_strict: false : problème toujours listé : $(probs)"
printf 'docs_root: ".docs"\nproject_id: "rule-lifecycle-test"\n' > .ai/config.yml
rm -rf "$R/souple.md" "$R/souple" .docs/features/back/ecran-souple.md

# Exactitude discordante.
verif_file desaccord 2026-12-02-verif.md
# aligned avec une incohérence ouverte.
body desaccord "| I1 | copie | | la fiche dit 12 h | lequel ? |" "$(signed_lines desaccord)" | ref desaccord active aligned
seal desaccord
[[ "$(probs)" == "reference/desaccord:accuracy_mismatch" ]] || fail "aligned avec incohérence ouverte : $(probs)"
# to_propagate avec une incohérence ouverte.
body desaccord "| I1 | copie | | la fiche dit 12 h | lequel ? |" "$(signed_lines desaccord)" | ref desaccord active to_propagate
[[ "$(probs)" == "reference/desaccord:accuracy_mismatch" ]] || fail "to_propagate avec incohérence ouverte : $(probs)"
# conflict avec incohérence : cohérent.
body desaccord "| I1 | copie | | la fiche dit 12 h | lequel ? |" "$(signed_lines desaccord)" | ref desaccord active conflict
[[ -z "$(probs)" ]] || fail "conflict avec incohérence : aucun problème attendu : $(probs)"
# Bandeau « non relue » avec aligned (relecture croisée valide).
verif_file croisee 2026-12-01-croisee.md
body croisee "" "$(cross_lines croisee)" 1 | ref croisee active aligned
seal croisee
[[ "$(probs)" == "reference/croisee:accuracy_mismatch" ]] || fail "bandeau avec aligned : $(probs)"
body croisee "" "$(cross_lines croisee)" 1 | ref croisee active conflict
[[ -z "$(probs)" ]] || fail "bandeau avec conflict : aucun problème attendu : $(probs)"
body croisee "" "$(cross_lines croisee)" 1 | ref croisee active to_validate
[[ -z "$(probs)" ]] || fail "bandeau avec to_validate : aucun problème attendu : $(probs)"
# Bandeau absent avec to_validate sur active (signée).
body desaccord "" "$(signed_lines desaccord)" | ref desaccord active to_validate
[[ "$(probs)" == "reference/desaccord:accuracy_mismatch" ]] || fail "to_validate signée sans bandeau : $(probs)"
# aligned avec une proposition ouverte.
body desaccord "" "$(signed_lines desaccord)" | ref desaccord active aligned
liv propose-change active spec proposes desaccord
[[ "$(probs)" == "reference/desaccord:accuracy_mismatch" ]] || fail "aligned avec proposition ouverte : $(probs)"
bash .ai/scripts/knowledge.sh check-links --hub hub --json --reviews \
  | jq -e '[.[] | select(.problem == "accuracy_mismatch")] | .[0].detail | test("propos")' >/dev/null \
  || fail "motif de la proposition ouverte attendu"
liv propose-change done done proposes desaccord
[[ -z "$(probs)" ]] || fail "proposition close : aucun problème attendu : $(probs)"
rm -f .docs/features/back/propose-change.md
# aligned sans relecture signée ni décision consignée.
body sans-decision "" "- 2026-11-29 : création." | ref sans-decision draft aligned
out="$(bash .ai/scripts/knowledge.sh check-links --hub hub --json --reviews | jq -c '[.[] | select(.feature == "reference/sans-decision")]')"
jq -e 'length == 1 and .[0].problem == "accuracy_mismatch" and (.[0].detail | test("décision"))' >/dev/null <<<"$out" \
  || fail "aligned sans relecture signée ni décision : $out"
rm -f "$R/sans-decision.md"
# Exactitude absente : informative, aucun problème.
verif_file sans-exactitude 2026-12-02-verif.md
body sans-exactitude "" "$(signed_lines sans-exactitude)" | ref sans-exactitude active -
seal sans-exactitude
[[ -z "$(probs)" ]] || fail "exactitude absente : aucun problème attendu : $(probs)"
rm -rf "$R/sans-exactitude.md" "$R/sans-exactitude"

# --- Portée --changed ---------------------------------------------------------
git add -A && git commit -qm base
body desaccord "| I1 | copie | | la fiche dit 12 h | lequel ? |" "$(signed_lines desaccord)" | ref desaccord active aligned
git add -A && git commit -qm "aligned avec incohérence"
# Hors du changement : signalé, non bloquant.
[[ "$(probs --changed)" == "reference/desaccord:accuracy_mismatch:i" ]] || fail "--changed hors changement : informatif attendu : $(probs --changed)"
[[ "$(gate_rc --changed)" == 0 ]] || fail "--changed hors changement : gate verte attendue"
[[ "$(gate_rc)" == 1 ]] || fail "sans --changed : gate bloquée attendue"
bash .ai/scripts/knowledge.sh check-links --hub hub --gate --reviews --changed 2>/dev/null | grep 'hors du changement' >/dev/null \
  || fail "libellé informatif hors du changement attendu"
# Lecture du changement en échec après le démarrage (git diff refusé) : jamais
# « rien n'est touché » ; erreur annoncée et tout reste bloquant.
mkdir -p "$tmp/fakebin"
printf '#!/bin/bash\nfor a in "$@"; do [[ "$a" == diff ]] && exit 128; done\nexec %q "$@"\n' "$(command -v git)" > "$tmp/fakebin/git"
chmod +x "$tmp/fakebin/git"
rc=0
err="$(PATH="$tmp/fakebin:$PATH" bash .ai/scripts/knowledge.sh check-links --hub hub --gate --reviews --changed 2>&1 >/dev/null)" || rc=$?
[[ "$rc" == 1 ]] || fail "--changed, lecture git en échec : gate bloquée attendue (rc=$rc)"
grep -q 'illisible' <<<"$err" || fail "--changed, lecture git en échec : erreur annoncée attendue : $err"
# Un fichier indexé ailleurs plus la référence modifiée hors index : bloquant (réserve N1).
printf 'x\n' > src/autre.txt && git add src/autre.txt
printf '\n' >> "$R/desaccord.md"
[[ "$(probs --changed)" == "reference/desaccord:accuracy_mismatch" ]] || fail "--changed, référence modifiée hors index : bloquant attendu : $(probs --changed)"
[[ "$(gate_rc --changed)" == 1 ]] || fail "--changed, référence modifiée hors index : gate bloquée attendue"
git checkout -q -- "$R/desaccord.md"
# Rapport modifié dans <id>/review/ : la référence est dans le changement.
printf '\n' >> "$R/desaccord/review/2026-12-02-verif.md"
[[ "$(gate_rc --changed)" == 1 ]] || fail "--changed, rapport de la référence modifié : gate bloquée attendue"
git checkout -q -- "$R/desaccord/review/2026-12-02-verif.md"
git reset -q
rm -f src/autre.txt
# validation_invalid hors du changement : informatif.
validation_file vieille metier-crm
body vieille "" "$(vline vieille claude)" | ref vieille planned to_propagate
seal vieille
git add -A && git commit -qm vieille
[[ "$(probs --changed)" == "reference/desaccord:accuracy_mismatch:i reference/vieille:validation_invalid:i" ]] \
  || fail "--changed : validation_invalid hors changement informatif : $(probs --changed)"
rm -rf "$R/vieille.md" "$R/vieille" "$R/desaccord.md" "$R/desaccord"
git add -A && git commit -qm nettoyage

# --- Scénario reprise ---------------------------------------------------------
verif_file reprise 2026-12-01-croisee.md
body reprise "" "$(cross_lines reprise)" 1 | ref reprise active to_validate
seal reprise
[[ -z "$(probs)" ]] || fail "reprise non relue to_validate : aucun problème attendu : $(probs)"
# Copie divergente : incohérence ouverte, exactitude conflict.
body reprise "| I1 | copie | | la fiche dit 12 h | lequel ? |" "$(cross_lines reprise)" 1 | ref reprise active conflict
[[ -z "$(probs)" ]] || fail "reprise en conflit : aucun problème attendu : $(probs)"
# Décision du propriétaire : signée, incohérence levée, to_propagate.
verif_file reprise 2026-12-02-verif.md
body reprise "" "$(cross_lines reprise)
$(signed_lines reprise | tail -1)" | ref reprise active to_propagate
seal reprise
[[ -z "$(probs)" ]] || fail "reprise décidée to_propagate : aucun problème attendu : $(probs)"
# Campagne terminée : aligned.
body reprise "" "$(cross_lines reprise)
$(signed_lines reprise | tail -1)" | ref reprise active aligned
[[ -z "$(probs)" ]] || fail "reprise aligned : aucun problème attendu : $(probs)"

# --- planned ouvert pour le worklog, la progression et la reprise ------------
cat > .docs/features/reference/prevue.md <<'MD'
---
id: prevue
scope: reference
title: "prevue relance"
status: planned
type: reference
accuracy: to_propagate
keywords:
  - prevue relance
depends_on: []
touches:
  - src/**
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: "2026-11-30"
---

# Prévue
MD
printf 'x\n' > src/regle.sql
bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1
printf '{"feature":"reference/prevue","file":"src/regle.sql","ts":"2026-11-30T00:00:00Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh
grep -q 'src/regle.sql' "$R/prevue.worklog.md" 2>/dev/null || fail "auto-worklog-flush : une fiche planned doit être journalisée"
printf '{"feature":"reference/prevue","file":"src/regle.sql","ts":"2026-11-30T00:00:00Z"}\n' > .ai/.session-edits.flushed
bash .ai/scripts/auto-progress.sh >/dev/null 2>&1 || true
grep -q '^  phase: implement' "$R/prevue.md" || fail "auto-progress : une fiche planned doit passer de spec à implement"
bash .ai/scripts/resume-features.sh --format=json | jq -e '[.en_cours[] | select(.id == "prevue")] | length == 1' >/dev/null \
  || fail "resume-features : une fiche planned doit être en cours"

echo "✅ test-knowledge-rule-lifecycle PASS"
