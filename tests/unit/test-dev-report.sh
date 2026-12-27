#!/bin/bash
# test-dev-report.sh — compte rendu de chantier (workflow/aic-dev-chantier-autonome, lot 7 ;
# décision 5 du cadrage) : `aic.sh dev report` et `aic.sh dev finish` (dev-batch.sh).
#   - chantier d'essai de sept lots, un par situation (livré, livré avec une décision, lot qui
#     repose sur cette décision, lot complémentaire, lot bloqué, lot non abouti, lot non parti) :
#     le compte rendu respecte les six règles du contrat « Compte rendu de chantier », la migration
#     et les réserves « à vérifier avant fusion » figurent dans les actions de l'opérateur ;
#   - règle 7 (décision de Huy du 2026-11-24) : chaque action donne son lien ou sa commande et ce qui
#     se passe ensuite ; refus d'une décision et relance d'un lot en gestes à copier ; adresse de la PR
#     de suivi (clé tracking_pr) en tête ; mots internes expliqués dans « Mots utilisés ». Rejoué sur
#     l'ancien script (sans tracking_pr), ces contrôles échouent ;
#   - description de la PR de suivi sous la limite de 4 000 octets, y compris pour un grand
#     chantier aux raisons longues ;
#   - refus : décision incomplète, section manquante, issue incohérente, lot complémentaire sans
#     besoin, chantier non terminé, option éteinte ;
#   - fin du chantier : compte rendu commité seul et poussé sur la branche de suivi, PR mise à jour
#     et sortie du brouillon (fausse commande), relance sans nouveau commit ; refus sur une copie de
#     travail sale, non poussée ou sur une autre branche ; échec de la mise à jour : blocage ; sans
#     commande de mise à jour, l'action est inscrite dans le compte rendu.
# Dépôt d'essai temporaire, dépôt distant nu, hooks git du modèle actifs, fausse commande de PR.

set -euo pipefail
unset AI_CONTEXT_DEV_UNATTENDED AI_CONTEXT_CONFIG_FILE AI_CONTEXT_FULL_TEST_CMD AI_CONTEXT_DOCS_ROOT

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
source_root="${AI_CONTEXT_TEST_SOURCE_ROOT:-$repo_root}"
# yq v4 est obligatoire option allumée : `dev check-lot`, donc le compte rendu, refusent sans lui.
if ! { command -v yq >/dev/null 2>&1 && yq --version 2>&1 | grep -E '(^| )v?4\.' >/dev/null; }; then
  echo "⏭️  test-dev-report SKIP (yq v4 absent : obligatoire pour le chantier autonome)"; exit 0
fi
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-dev-report-test.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

failures="$tmp/failures"
: > "$failures"
fail_mark() { echo x >> "$failures"; }
check() {
  if [[ "$3" == "$2" ]]; then echo "  ✓ $1"; else
    echo "  ✗ $1"; echo "      attendu : $2"; echo "      obtenu  : $3"; fail_mark; fi
}
contains() {
  if [[ "$3" == *"$2"* ]]; then echo "  ✓ $1"; else
    echo "  ✗ $1"; echo "      attendu (extrait) : $2"; printf '%s\n' "$3" | sed 's/^/      | /' | sed -n '1,40p'; fail_mark; fi
}
absent() {
  if [[ "$3" != *"$2"* ]]; then echo "  ✓ $1"; else echo "  ✗ $1 (présent : $2)"; fail_mark; fi
}

# ── Dépôt d'essai ───────────────────────────────────────────────────────────
proj="$tmp/proj"; origin="$tmp/origin.git"; cmdtmp="$tmp/cmdtmp"
export FAKE_PR_LOG="$tmp/pr.log" FAKE_PR_SCRIPT="$tmp/fake-pr-update.sh"
mkdir -p "$proj/.ai/project" "$proj/.docs/features" "$cmdtmp"
: > "$FAKE_PR_LOG"
cp -R "$source_root/.ai/scripts" "$proj/.ai/scripts"
cp "$source_root/.ai/.gitignore" "$proj/.ai/.gitignore"
printf 'docs_root: ".docs"\n' > "$proj/.ai/config.yml"
config_with_update() {
  cat > "$proj/.ai/project/config.yml" <<EOF
delivery:
  pr_create_cmd: 'true'
  pr_draft: true
  pr_update_cmd: 'bash "\$FAKE_PR_SCRIPT"'
EOF
}
config_with_update
cat > "$FAKE_PR_SCRIPT" <<'FAKE'
#!/bin/bash
printf 'ready=%s branch=%s base=%s bytes=%s\n' "${AIC_PR_READY:-}" "$AIC_PR_BRANCH" "$AIC_PR_BASE" \
  "$(wc -c < "$AIC_PR_BODY_FILE" | tr -d '[:space:]')" >> "$FAKE_PR_LOG"
cp "$AIC_PR_BODY_FILE" "$FAKE_PR_LOG.body"
[[ "${FAKE_PR_RC:-0}" -eq 0 ]] || { echo "refus simulé de l'hébergeur" >&2; exit "$FAKE_PR_RC"; }
FAKE
git init -q -b main "$proj"
cp -R "$source_root/.githooks" "$proj/.githooks"
git -C "$proj" config core.hooksPath .githooks
git -C "$proj" config user.email essai@example.invalid
git -C "$proj" config user.name essai
git -C "$proj" add -A
git -C "$proj" commit -q -m "chore: base d'essai" >/dev/null 2>&1
git init -q --bare "$origin"
git -C "$proj" remote add origin "$origin"
git -C "$proj" push -q origin main
git -C "$proj" fetch -q origin

dev() { ( cd "$proj" && TMPDIR="$cmdtmp" bash .ai/scripts/aic.sh dev "$@" 2>&1 ); }
dev_on() { ( cd "$proj" && AI_CONTEXT_DEV_UNATTENDED=1 TMPDIR="$cmdtmp" bash .ai/scripts/aic.sh dev "$@" 2>&1 ); }

# lot <dossier> <n°> <scope> <état> <issue|-> <pr|-> <dépendances, séparées par des espaces> <en-tête en plus> <corps>
lot() {
  local d="$1" n="$2" sc="$3" st="$4" oc="$5" pr="$6" deps="$7" extra="$8" body="$9" x slug
  slug="$(basename "$d")"; slug="${slug:11}"
  {
    printf -- '---\nid: %s-%s\nscope: %s\ntitle: "Lot d'"'"'essai %s"\nstatus: %s\n' "$slug" "$n" "$sc" "$n" "$st"
    if [[ -n "$deps" ]]; then printf 'depends_on:\n'; for x in $deps; do printf '  - %s-%s\n' "$slug" "$x"; done; fi
    [[ "$oc" == "-" ]] || printf 'outcome: %s\n' "$oc"
    [[ "$pr" == "-" ]] || printf 'pr: %s\n' "$pr"
    [[ "${NO_TPR:-0}" == 1 ]] || printf 'tracking_pr: https://example.invalid/pr/100\n'
    printf '%bfeature: core/export\nrounds: %s\n---\n\n# Lot %s\n\n%b' "$extra" "${ROUNDS:-0}" "$n" "$body"
  } > "$d/$slug-$n.md"
}
DONE_BODY='## Fait\n\nExport écrit et branché.\n\n## Vérifié\n\n- 312 tests passés\n- relecture par un second agent\n\n## Non vérifié\n\nL'"'"'affichage à l'"'"'écran (aucun test d'"'"'interface).\n'
DECISION='## Décisions\n\n- La question : l'"'"'export inclut-il les abonnés suspendus ?\n- Le choix retenu : non, seulement les abonnés actifs.\n- Pourquoi : la fiche parle\n  d'"'"'« abonnés en cours ».\n- L'"'"'option écartée : les inclure, avec une colonne « statut ».\n- Si vous refusez : un fichier à reprendre, et le lot 3 à recaler.\n- Où le voir : PR 1421, fichier ExportAbonnes.cs.\n'
NOT_DELIVERED='## Raison\n\nLa base de test était injoignable.\n\n## Conservé\n\nLe code écrit, non poussé.\n\n## Pour relancer\n\nRétablir l'"'"'accès, puis relancer le lot.\n'

# Chantier d'essai : sept lots, un par situation.
mk_chantier() {
  local d="$1" slug
  slug="$(basename "$d")"; slug="${slug:11}"
  mkdir -p "$d"
  printf '# Couverture\n\nBase : `origin/main`. Texte.\n' > "$d/coverage.md"
  lot "$d" 01 core delivered to-review https://example.invalid/pr/1 "" "" \
    "$DONE_BODY\n## À vérifier avant fusion\n\n- [ ] Fiche co-propriétaire core/facturation non tracée, à confirmer : relire le calcul des remises.\n"
  ROUNDS=3 lot "$d" 02 core delivered decisions-to-validate https://example.invalid/pr/2 "01" "" \
    "$DONE_BODY\n$DECISION\n## Après la fusion\n\nLancer \`bash scripts/migrer.sh 0042\` sur la base partagée : migration écrite et testée, jamais exécutée.\n\n## Rondes\n\n- revue 0 : 4 défaut(s) ouvert(s), verdict blocked\n"
  lot "$d" 03 front delivered to-review https://example.invalid/pr/3 "02" "" \
    "$DONE_BODY\n## Signalements\n\nLe module de facturation aurait besoin d'un index ; non fait, autre périmètre.\n"
  lot "$d" 04 front blocked not-delivered - "01 05" 'host: poste-essai\nworktree: /chemin/du/lot-04\n' \
    "$NOT_DELIVERED\n## Fiche à compléter\n\nSection « Périmètre » : prévoir une base de test locale.\n"
  lot "$d" 05 core delivered to-review https://example.invalid/pr/5 "" "requested_by: $slug-04\n" \
    "$DONE_BODY\n## Besoin\n\nUn point d'entrée commun pour l'export, que le lot 4 ne pouvait pas écrire.\n"
  lot "$d" 06 core not-converged not-delivered https://example.invalid/pr/6 "" "" \
    "## Vérifié\n\n- Les tests unitaires.\n- La relecture du code.\n\n## Non vérifié\n\nLes cas limites signalés par la revue.\n\n## Raison\n\nLes défauts ouverts n'ont pas baissé pendant deux rondes.\n\n## Conservé\n\nLa branche poussée et sa PR en brouillon.\n\n## Pour relancer\n\nCorriger les deux défauts restants, puis relancer le lot.\n"
  lot "$d" 07 front not-started not-delivered - "06" "" \
    "## Raison\n\nLe lot 6, dont il dépend, n'est pas livré.\n\n## Conservé\n\nRien : le lot n'a pas commencé.\n\n## Pour relancer\n\nLivrer le lot 6, puis relancer ce lot.\n"
}

# Branche de suivi : dossier du chantier commité et poussé, copie de travail du coordinateur.
mk_tracking() {
  local id="$1" wt="$2" fill="$3"
  git -C "$proj" worktree add -q -b "aic/batch-$id" "$wt" origin/main >/dev/null 2>&1
  "$fill" "$wt/.docs/batches/$id"
  git -C "$wt" add -A >/dev/null
  git -C "$wt" commit -q -m "docs(batch): planifier le chantier $id" >/dev/null 2>&1 || { echo "  ✗ montage : commit du chantier $id refusé"; exit 1; }
  git -C "$wt" push -q origin "refs/heads/aic/batch-$id:refs/heads/aic/batch-$id"
  git -C "$proj" fetch -q origin
}

# Commit de montage d'un cas d'erreur (code étranger sur la branche de suivi) : les hooks du modèle le
# refuseraient ; le montage passe donc sans eux, la commande testée garde les siens.
fixture_commit() { git -C "$1" -c core.hooksPath=/dev/null commit -qm "$2" >/dev/null 2>&1 || { echo "  ✗ montage : commit « $2 » refusé"; exit 1; }; }

id="2026-11-20-export-abonnes"; coord="$tmp/coord"; dir="$coord/.docs/batches/$id"
mk_tracking "$id" "$coord" mk_chantier
rel=".docs/batches/$id"

echo "[1/7] compte rendu : six règles du contrat"
rc=0; out="$(dev_on report "$dir")" || rc=$?
check "code 0" "0" "$rc"
printf '%s\n' "$out" > "$tmp/report.md"
# Règle 1 : les actions de l'opérateur viennent en premier, numérotées dans l'ordre.
check "règle 1 : première section = les actions de l'opérateur" "## Ce que vous avez à faire, dans cet ordre" \
  "$(grep -m1 '^## ' "$tmp/report.md")"
actions="$(awk '/^## Ce que vous avez/{f=1;next} /^## /{f=0} f && /^### [0-9]+\. /' "$tmp/report.md" | sed 's/^### //')"
check "règle 1 : actions numérotées de 1 à 8 sans trou" "1 2 3 4 5 6 7 8" \
  "$(printf '%s\n' "$actions" | sed 's/\..*//' | paste -sd' ' -)"
expected="1. Valider la décision 1 du lot 2, prise sans vous — PR https://example.invalid/pr/2
2. Vérifier avant de fusionner la PR du lot 1 — PR https://example.invalid/pr/1
3. Relire puis fusionner 4 PR, dans cet ordre : lot 1 (https://example.invalid/pr/1), puis lot 2 (https://example.invalid/pr/2), puis lot 3 (https://example.invalid/pr/3), puis lot 5 (https://example.invalid/pr/5)
4. Après la fusion de la PR du lot 2 — PR https://example.invalid/pr/2
5. Débloquer le lot 4 : la base de test était injoignable
6. Reprendre le lot 6, resté non abouti — PR en brouillon https://example.invalid/pr/6
7. Relancer le lot 7, qui n'a pas démarré : le lot 6, dont il dépend, n'est pas livré
8. Fusionner la PR de suivi, en dernier — PR https://example.invalid/pr/100"
# Sans commande de mise à jour, une action « Mettre à jour la PR de suivi » s'ajoute (section 6).
check "règle 1 : ordre des actions (décisions, réserves, relecture, migration, déblocages, fusion)" "$expected" "$actions"
contains "en-tête : décompte des trois états et lot ajouté" \
  "7 lots prévus : 3 livrés, à relire · 1 livré avec des décisions à valider · 3 non livrés, à reprendre (dont 1 lot ajouté en cours de chantier)." "$out"
# Règle 2 : trois états seulement.
heads="$(grep '^### Lot ' "$tmp/report.md")"
check "règle 2 : sept lots" "7" "$(printf '%s\n' "$heads" | grep -c .)"
check "règle 2 : chaque lot porte un des trois états" "0" \
  "$(printf '%s\n' "$heads" | grep -cvE ' — (Livré, à relire|Livré avec des décisions à valider|Non livré, à reprendre)( — PR [^ ]+)?$' || true)"
contains "règle 2 : lot avec décision" "### Lot 2 — Lot d'essai 02 — Livré avec des décisions à valider — PR https://example.invalid/pr/2" "$out"
contains "règle 2 : lot non abouti, non livré" "### Lot 6 — Lot d'essai 06 — Non livré, à reprendre" "$out"
# Règle 3 : chaque décision en six lignes.
dec="$(awk '/^### Décision /{f=1;next} /^#/{f=0} f && /^- /' "$tmp/report.md")"
check "règle 3 : une décision en six lignes, dans l'ordre" "- La question : l'export inclut-il les abonnés suspendus ?
- Le choix retenu : non, seulement les abonnés actifs.
- Pourquoi : la fiche parle d'« abonnés en cours ».
- L'option écartée : les inclure, avec une colonne « statut ».
- Si vous refusez : un fichier à reprendre, et le lot 3 à recaler.
- Où le voir : PR 1421, fichier ExportAbonnes.cs." "$dec"
contains "règle 3 : la décision nomme son lot" "### Décision 1 — lot 2" "$out"
# Règle 4 : vérifié et non vérifié pour chaque lot.
check "règle 4 : « Vérifié » dans chacun des sept lots" "7" "$(grep -c '^- Vérifié : ' "$tmp/report.md")"
check "règle 4 : « Non vérifié » dans chacun des sept lots" "7" "$(grep -c '^- Non vérifié : ' "$tmp/report.md")"
contains "règle 4 : vérifications du lot reprises" "- Vérifié : 312 tests passés ; relecture par un second agent." "$out"
# Puces terminées par un point et commençant par une majuscule (recette du lot 8) : une seule phrase.
contains "règle 4 : puces jointes en une phrase" "- Vérifié : les tests unitaires ; la relecture du code." "$out"
absent "règle 4 : jamais « . ; » entre deux puces" ". ; " "$out"
contains "minuscule initiale après « : »" "- Non vérifié : l'affichage à l'écran (aucun test d'interface)." "$out"
contains "minuscule initiale sur une lettre accentuée suivante" "- Pour relancer : rétablir l'accès, puis relancer le lot." "$out"
# Règle 5 : langage du contrat de restitution, aucune valeur brute du fichier de lot.
for raw in delivered to-review decisions-to-validate not-converged not-delivered not-started blocked \
  'outcome' 'requested_by' 'status:' 'revue 0 :' 'défaut(s)'; do
  absent "règle 5 : pas de « $raw » dans le texte" "$raw" "$out"
done
contains "règle 5 : les rondes restent dans le fichier de lot" "- Rondes de correction : 3." "$out"
contains "règle 5 : renvoi vers le fichier de lot" '- Fichier de lot : `export-abonnes-02.md`.' "$out"
# Règle 6 : lot ajouté en cours de chantier.
contains "règle 6 : lot demandeur et besoin" \
  "- Ajouté en cours de chantier : demandé par le lot 4, pour ce besoin : un point d'entrée commun pour l'export, que le lot 4 ne pouvait pas écrire." "$out"
# Règle 7 : un geste précis par action (lien ou commande exacte, quoi y faire, ce qui se passe ensuite).
blocks="$(awk '/^## Ce que vous avez/{f=1;next} /^## /{f=0} f' "$tmp/report.md" | awk '
  /^### [0-9]+\. /{ if (h != "") print h "\t" g "\t" e; h = $2; g = ($0 ~ /https?:\/\//); e = 0; next }
  /https?:\/\// || /^```/ || /`[^`]+`/ { g = 1 } /^\*\*Ensuite\*\* : / { e = 1 }
  END { if (h != "") print h "\t" g "\t" e }')"
check "règle 7 : chaque action porte un lien ou une commande" "0" "$(printf '%s\n' "$blocks" | awk -F'\t' '$2 != 1' | grep -c . || true)"
check "règle 7 : chaque action dit ce qui se passe ensuite" "0" "$(printf '%s\n' "$blocks" | awk -F'\t' '$3 != 1' | grep -c . || true)"
contains "règle 7 : PR de suivi en tête, à fusionner en dernier" "**PR de suivi** : https://example.invalid/pr/100. Elle se fusionne en dernier (action 8)." "$out"
top_q="$(printf '%q' "$(git -C "$coord" worktree list --porcelain | sed -n '1s/^worktree //p')")"
contains "règle 7 : dossier du dépôt donné en clair" "$(printf '```\ncd %s\n```' "$top_q")" "$out"
contains "règle 7 : accepter une décision" "**Pour accepter** : rien à écrire ici. Vous approuverez la PR du lot 2 en la relisant, à l'action 3." "$out"
contains "règle 7 : refus, commentaire exact" "$(printf '```\nDécision 1 refusée : <votre motif>\n```')" "$out"
contains "règle 7 : refus, PR à ne pas fusionner" "ne fusionnez pas cette PR, ni la PR du lot 3 (https://example.invalid/pr/3), qui en dépend, avant la correction." "$out"
contains "règle 7 : refus, phrase de l'agent" "Sur la branche aic/core-export-abonnes-02, applique le refus de la décision 1 : remplace le choix retenu (non, seulement les abonnés actifs) par l'option écartée (les inclure, avec une colonne « statut »). Ce que demande le refus : un fichier à reprendre, et le lot 3 à recaler. Pousse la branche. Reporte ensuite la correction sur la branche aic/front-export-abonnes-03, qui en dépend : fusionne-y aic/core-export-abonnes-02 sans forcer, adapte-la si besoin et pousse-la." "$out"
contains "règle 7 : relecture dans l'ordre de fusion" "- **Lot 2 — Lot d'essai 02** : seulement après la fusion du lot 1." "$out"
contains "règle 7 : relance, fiche et section à compléter sur main" "complétez la fiche \`.docs/features/core/export.md\` sur la branche \`main\` : section « Périmètre » : prévoir une base de test locale." "$out"
contains "règle 7 : relance, commit de la fiche" 'git commit -m "docs(core): compléter la fiche core/export pour le lot export-abonnes-04"' "$out"
contains "règle 7 : relance, session avec l'option allumée" "$(printf '```\nAI_CONTEXT_DEV_UNATTENDED=1 claude\n```\n\nAvec Codex : `AI_CONTEXT_DEV_UNATTENDED=1 codex`.')" "$out"
contains "règle 7 : relance, phrase exacte" "$(printf '```\nRelance le lot export-abonnes-04 du chantier %s.\n```' "$id")" "$out"
absent "règle 7 : lot bloqué avec fiche à compléter : pas de cause générique" "levez la cause" "$(sed -n '/^### 5\./,/^### 6\./p' "$tmp/report.md")"
contains "règle 7 : lot non abouti, phrase de reprise" "Sur la branche aic/core-export-abonnes-06, reprends le lot export-abonnes-06, resté non abouti : corriger les deux défauts restants, puis relancer le lot. Pousse la branche." "$out"
contains "règle 7 : lot non abouti gardé, inscrit livré" "Sur la branche de suivi aic/batch-$id, inscris le lot export-abonnes-06 comme livré : j'en garde la PR. Suis la procédure .ai/workflows/dev-chantier.md, section « Relance demandée par l'opérateur »." "$out"
contains "règle 7 : migration, commande exacte" "Faites-le seulement une fois la PR du lot 2 fusionnée : lancer \`bash scripts/migrer.sh 0042\`" "$out"
# Vocabulaire : chaque mot interne employé est expliqué dans « Mots utilisés ».
lexique="$(awk '/^## Mots utilisés/{f=1} f' "$tmp/report.md")"
for spec in "lot|Lot" "ronde|ronde de correction" "revue|Revue" "branche de suivi|Branche de suivi" "fiche|Fiche" \
            "dossier de travail|dossier de travail" "chantier|Chantier" "PR|PR" "session d'agent|Session d'agent" \
            "non abouti|Non abouti" "poste|Poste"; do
  mot="${spec%%|*}"; entree="${spec#*|}"
  if grep -qi -- "$mot" "$tmp/report.md"; then
    contains "règle 7 : « $mot » expliqué dans « Mots utilisés »" "**$entree**" "$lexique"
  fi
done
# Lot bloqué : poste et dossier de travail (décision 16) ; lot non abouti : PR en brouillon.
contains "lot bloqué : poste et dossier nommés" \
  "- Ce qui est conservé : le code écrit, non poussé. Code sur le poste poste-essai, dossier de travail /chemin/du/lot-04." "$out"
contains "lot non abouti : PR en brouillon marquée" "- PR en brouillon, marquée « non abouti » : https://example.invalid/pr/6" "$out"
contains "signalement hors du lot repris" "- Besoin signalé hors du lot, non traité : le module de facturation aurait besoin d'un index ; non fait, autre périmètre." "$out"
contains "lot non livré : raison" "- La raison : la base de test était injoignable." "$out"
check "lecture seule : copie de travail du coordinateur intacte" "" "$(git -C "$coord" status --porcelain)"

echo "[2/7] description de la PR de suivi"
rc=0; body="$(dev_on report "$dir" --pr-body)" || rc=$?
check "code 0" "0" "$rc"
printf '%s\n' "$body" > "$tmp/body.md"
check "sous la limite de 4 000 octets" "1" "$([[ "$(wc -c < "$tmp/body.md")" -le 4000 ]] && echo 1 || echo 0)"
contains "reprend les actions, avec leurs liens" "**Ce que vous avez à faire, dans cet ordre**

1. Valider la décision 1 du lot 2, prise sans vous — PR https://example.invalid/pr/2" "$body"
contains "renvoie aux gestes exacts" "donne pour chaque action le geste exact : lien, commande ou phrase à copier." "$body"
contains "adresses des PR de code" "- Lot 2 — Lot d'essai 02 (livré avec des décisions à valider) : https://example.invalid/pr/2" "$body"
contains "PR en brouillon du lot non abouti" "- Lot 6 — Lot d'essai 06 (non livré, PR en brouillon « non abouti ») : https://example.invalid/pr/6" "$body"
contains "renvoi vers le compte rendu complet" "Compte rendu complet : fichier \`$rel/report.md\` de cette branche." "$body"

# Grand chantier : quarante lots bloqués aux raisons longues.
big="$tmp/big/.docs/batches/2026-11-21-grand"; mkdir -p "$big"
printf '# Couverture\n\nBase : `origin/main`. Texte.\n' > "$big/coverage.md"
long="$(printf 'Raison détaillée et longue %.0s' $(seq 1 12))"
for n in $(seq -w 1 40); do
  lot "$big" "$n" core blocked not-delivered - "" 'host: poste\nworktree: /w\n' \
    "## Raison\n\n$long\n\n## Conservé\n\nRien.\n\n## Pour relancer\n\nRelancer.\n"
done
rc=0; body="$(dev_on report "$big" --pr-body)" || rc=$?
check "grand chantier : code 0" "0" "$rc"
printf '%s\n' "$body" > "$tmp/big-body.md"
check "grand chantier : sous la limite de 4 000 octets" "1" "$([[ "$(wc -c < "$tmp/big-body.md")" -le 4000 ]] && echo 1 || echo 0)"
contains "grand chantier : renvoi pour les actions coupées" "autre(s) action(s), dans le compte rendu." "$body"
dev_on report "$big" > "$tmp/big-report.md"; sed -n 's/^### [0-9]*\. //p' "$tmp/big-report.md" > "$tmp/big-titles"
check "grand chantier : aucune action coupée (chaque ligne est un titre entier)" "0" \
  "$(grep '^[0-9]*\. ' "$tmp/big-body.md" | sed 's/^[0-9]*\. //' | grep -vcxFf "$tmp/big-titles" || true)"
contains "grand chantier : lot bloqué sans fiche à compléter, cause nommée" "Premier geste : levez la cause du blocage. Le fichier de lot indique : relancer." "$(cat "$tmp/big-report.md")"
nopr="$tmp/nopr/.docs/batches/2026-11-21-sanspr"; mkdir -p "$nopr"
printf '# Couverture\n\nBase : `origin/main`. Texte.\n' > "$nopr/coverage.md"
lot "$nopr" 01 core blocked not-delivered - "" 'host: poste\nworktree: /w\n' "$NOT_DELIVERED\n$DECISION"
rc=0; out_nopr="$(dev_on report "$nopr")" || rc=$?
check "décision d'un lot sans PR : code 0" "0" "$rc"
contains "décision d'un lot sans PR : titre sans lien vide" "### 1. Valider la décision 1 du lot 1, prise sans vous — lot non livré, sans PR" "$out_nopr"
absent "décision d'un lot sans PR : aucune PR vide citée" "sur la PR ," "$out_nopr"
absent "décision d'un lot sans PR : aucune publication demandée" "Pousse la branche" "$out_nopr"
contains "décision d'un lot sans PR : refus dit à la relance" "Relance le lot sanspr-01 du chantier 2026-11-21-sanspr, en refusant la décision 1 : retiens l'option écartée (les inclure, avec une colonne « statut ») au lieu du choix retenu (non, seulement les abonnés actifs)." "$out_nopr"
check "grand chantier : le compte rendu garde les 40 lots" "40" "$(grep -c '^### Lot ' "$tmp/big-report.md")"

echo "[3/7] refus : rien n'est écrit"
bad="$tmp/bad/.docs/batches/2026-11-22-refus"
refuse() {
  # $1 : libellé ; $2 : motif attendu ; $3 : fonction qui altère le chantier
  rm -rf "$bad"; mkdir -p "$bad"; printf '# Couverture\n\nBase : `origin/main`. Texte.\n' > "$bad/coverage.md"
  lot "$bad" 01 core delivered to-review https://example.invalid/pr/1 "" "" "$DONE_BODY"
  "$3"
  local r=0 o; o="$(dev_on report "$bad")" || r=$?
  check "$1 : code 4" "4" "$r"
  contains "$1 : motif" "$2" "$o"
  contains "$1 : refus nommé" "REPORT: REFUS — compte rendu impossible à assembler" "$o"
}
five() { lot "$bad" 01 core delivered decisions-to-validate https://example.invalid/pr/1 "" "" "$DONE_BODY\n$(printf '%b' "$DECISION" | grep -v '^- Où le voir')\n"; }
refuse "décision de cinq lignes" "décision 1 incomplète : il manque « Où le voir »" five
order() { lot "$bad" 01 core delivered decisions-to-validate https://example.invalid/pr/1 "" "" "$DONE_BODY\n## Décisions\n\n- Le choix retenu : non.\n"; }
refuse "décision qui ne commence pas par la question" "« La question » attendu à la place de « Le choix retenu »" order
noverif() { lot "$bad" 01 core delivered to-review https://example.invalid/pr/1 "" "" '## Fait\n\nFait.\n\n## Vérifié\n\nTests.\n'; }
refuse "lot livré sans « Non vérifié »" "section « ## Non vérifié » absente" noverif
mismatch() { lot "$bad" 01 core delivered to-review https://example.invalid/pr/1 "" "" "$DONE_BODY\n$DECISION"; }
refuse "décision inscrite, issue to-review" "issue decisions-to-validate attendue" mismatch
noneed() { lot "$bad" 02 core delivered to-review https://example.invalid/pr/2 "" 'requested_by: refus-01\n' "$DONE_BODY"; }
refuse "lot complémentaire sans besoin" "section « ## Besoin » absente" noneed
running() { lot "$bad" 02 core running - - "" "" ""; }
refuse "chantier non terminé" "chantier non terminé (état running)" running
noreason() { lot "$bad" 02 core not-started not-delivered - "" "" '## Conservé\n\nRien.\n\n## Pour relancer\n\nRelancer.\n'; }
refuse "lot non livré sans raison" "section « ## Raison » absente" noreason
rc=0; out="$(dev report "$dir")" || rc=$?
check "option éteinte : code 3" "3" "$rc"
contains "option éteinte : état nommé" "option de chantier autonome éteinte" "$out"
rc=0; out="$(dev_on report "$tmp/nulle-part")" || rc=$?
check "dossier introuvable : code 4" "4" "$rc"
check "aucun dossier temporaire restant" "" "$(ls -A "$cmdtmp")"

echo "[4/7] fin du chantier : compte rendu poussé, PR sortie du brouillon"
before="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id")"
rc=0; out="$(dev_on finish "$dir")" || rc=$?
check "code 0" "0" "$rc"
contains "résumé machine" "FINISH: done id=$id report=$rel/report.md pr=ready" "$out"
after="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id")"
check "un commit de plus sur la branche de suivi poussée" "1" "$(git -C "$origin" rev-list --count "$before..$after")"
check "message du commit" "docs(batch): compte rendu du chantier $id" "$(git -C "$origin" log -1 --format=%s "refs/heads/aic/batch-$id")"
check "le commit ne touche que le compte rendu" "$rel/report.md" "$(git -C "$origin" diff --name-only "$before" "$after")"
check "compte rendu poussé = compte rendu assemblé" "$(cat "$tmp/report.md")" "$(git -C "$origin" show "refs/heads/aic/batch-$id:$rel/report.md")"
check "PR mise à jour une fois, sortie du brouillon" "1" "$(grep -c "^ready=1 branch=aic/batch-$id base=main bytes=" "$FAKE_PR_LOG" || true)"
check "description transmise sous la limite" "1" "$(awk -F'bytes=' '{ print ($2 <= 4000) }' "$FAKE_PR_LOG")"
contains "description transmise : actions" "**Ce que vous avez à faire, dans cet ordre**" "$(cat "$FAKE_PR_LOG.body")"
check "copie de travail du coordinateur propre" "" "$(git -C "$coord" status --porcelain)"
check "aucun dossier temporaire restant" "" "$(ls -A "$cmdtmp")"
rc=0; out="$(dev_on finish "$dir")" || rc=$?
check "relance : code 0" "0" "$rc"
contains "relance : compte rendu inchangé" "inchangé, déjà sur la branche poussée" "$out"
check "relance : aucun nouveau commit" "$after" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id")"

echo "[5/7] fin du chantier : refus et blocages"
: > "$FAKE_PR_LOG"
id2="2026-11-23-sale"; coord2="$tmp/coord2"; dir2="$coord2/.docs/batches/$id2"
mk_tracking "$id2" "$coord2" mk_chantier
state2="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id2")"
printf '\nNote non commitée.\n' >> "$dir2/sale-01.md"
rc=0; out="$(dev_on finish "$dir2")" || rc=$?
check "copie de travail sale : code 4" "4" "$rc"
contains "copie de travail sale : motif" "changements non commités" "$out"
git -C "$coord2" checkout -q -- .
sed -i.bak 's/Export écrit et branché./Export réécrit./' "$dir2/sale-01.md"; rm -f "$dir2/sale-01.md.bak"
git -C "$coord2" commit -qam "docs(batch): état non poussé" >/dev/null 2>&1
rc=0; out="$(dev_on finish "$dir2")" || rc=$?
check "état non poussé : code 4" "4" "$rc"
contains "état non poussé : motif" "pousser ou retirer ce commit d'abord" "$out"
git -C "$coord2" reset -q --hard "refs/remotes/origin/aic/batch-$id2"
# Périmètre de publication : un commit local hors du dossier, fichiers de lot identiques au distant.
printf 'code\n' > "$coord2/code.txt"; git -C "$coord2" add code.txt; fixture_commit "$coord2" "feat: code étranger"
rc=0; out="$(dev_on finish "$dir2")" || rc=$?
check "commit local hors du dossier : code 4" "4" "$rc"
contains "commit local hors du dossier : motif" "seul l'état poussé est publié, pousser ou retirer ce commit d'abord ; rien n'est écrit ni poussé" "$out"
git -C "$coord2" reset -q --hard "refs/remotes/origin/aic/batch-$id2"
# Reprise après un commit du compte rendu qui a embarqué un autre fichier.
printf 'x\n' > "$dir2/report.md"; printf 'code\n' > "$coord2/autre.txt"
git -C "$coord2" add -A; fixture_commit "$coord2" "docs(batch): compte rendu"
rc=0; out="$(dev_on finish "$dir2")" || rc=$?
check "compte rendu commité avec un autre fichier : code 4" "4" "$rc"
contains "compte rendu commité avec un autre fichier : motif" "commit non poussé" "$out"
git -C "$coord2" reset -q --hard "refs/remotes/origin/aic/batch-$id2"
check "périmètre : branche de suivi distante inchangée" "$state2" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id2")"
git -C "$coord2" checkout -q -b autre
rc=0; out="$(dev_on finish "$dir2")" || rc=$?
check "autre branche : code 4" "4" "$rc"
contains "autre branche : motif" "n'est pas sur la branche de suivi aic/batch-$id2" "$out"
git -C "$coord2" checkout -q "aic/batch-$id2"
check "refus : branche de suivi inchangée" "$state2" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id2")"
check "refus : aucune PR touchée" "" "$(cat "$FAKE_PR_LOG")"
rc=0; out="$(FAKE_PR_RC=1 dev_on finish "$dir2")" || rc=$?
check "mise à jour de la PR en échec : code 5" "5" "$rc"
contains "blocage nommé" "Blocage : mise à jour de la PR de suivi en échec (code 1" "$out"
contains "état laissé décrit" "compte rendu poussé sur aic/batch-$id2, PR de suivi toujours en brouillon" "$out"
check "compte rendu poussé malgré l'échec" "0" "$(git -C "$origin" cat-file -e "refs/heads/aic/batch-$id2:.docs/batches/$id2/report.md" 2>/dev/null; echo $?)"
rm -rf "${cmdtmp:?}"/*
rc=0; out="$(dev_on finish "$dir2")" || rc=$?
check "reprise après l'échec : code 0" "0" "$rc"
contains "reprise : PR sortie du brouillon" "FINISH: done id=$id2 report=.docs/batches/$id2/report.md pr=ready" "$out"
mk_running() { mk_chantier "$1"; lot "$1" 07 front running - - "06" "" ""; }
id3="2026-11-23-encours"; coord3="$tmp/coord3"
mk_tracking "$id3" "$coord3" mk_running
state3="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id3")"
rc=0; out="$(dev_on finish "$coord3/.docs/batches/$id3")" || rc=$?
check "lot encore en cours : code 4" "4" "$rc"
contains "lot encore en cours : motif" "chantier non terminé (état running)" "$out"
check "lot encore en cours : rien de poussé" "$state3" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id3")"
check "lot encore en cours : rien d'écrit" "" "$(git -C "$coord3" status --porcelain)"

# Branche de suivi déjà poussée avec du code : refus, même si les commits à pousser sont propres.
id5="2026-11-23-code"; coord5="$tmp/coord5"
mk_tracking "$id5" "$coord5" mk_chantier
printf 'code\n' > "$coord5/src.txt"; git -C "$coord5" add src.txt; fixture_commit "$coord5" "feat: code poussé sur le suivi"
git -C "$coord5" push -q origin "aic/batch-$id5"; git -C "$proj" fetch -q origin
state5="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id5")"
rc=0; out="$(dev_on finish "$coord5/.docs/batches/$id5")" || rc=$?
check "branche de suivi qui contient du code : code 4" "4" "$rc"
contains "branche de suivi qui contient du code : motif" "branche de suivi qui touche src.txt, hors du dossier .docs/batches/$id5" "$out"
check "branche de suivi qui contient du code : rien de poussé" "$state5" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id5")"
# Préfixe exact : `xdocs/…` n'appartient pas au dossier `.docs/…` (un motif ferait du point un joker).
id6="2026-11-23-joker"; coord6="$tmp/coord6"
mk_tracking "$id6" "$coord6" mk_chantier
mkdir -p "$coord6/xdocs/batches/$id6"; printf 'code\n' > "$coord6/xdocs/batches/$id6/code.sh"
git -C "$coord6" add xdocs; fixture_commit "$coord6" "feat: code dans xdocs"
git -C "$coord6" push -q origin "aic/batch-$id6"; git -C "$proj" fetch -q origin
state6="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id6")"
rc=0; out="$(dev_on finish "$coord6/.docs/batches/$id6")" || rc=$?
check "chemin xdocs/… : code 4" "4" "$rc"
contains "chemin xdocs/… : motif" "branche de suivi qui touche xdocs/batches/$id6/code.sh, hors du dossier .docs/batches/$id6" "$out"
check "chemin xdocs/… : rien de poussé" "$state6" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id6")"
check "chemin xdocs/… : aucun compte rendu écrit" "" "$(git -C "$coord6" status --porcelain)"
# Comparaison impossible : branche de suivi sans ancêtre commun avec la branche d'intégration.
id7="2026-11-23-orpheline"; coord7="$tmp/coord7"
git -C "$proj" worktree add -q --detach "$coord7" origin/main >/dev/null 2>&1
git -C "$coord7" checkout -q --orphan "aic/batch-$id7"; git -C "$coord7" rm -rqf .; git -C "$coord7" clean -fdxq
mk_chantier "$coord7/.docs/batches/$id7"; git -C "$coord7" add .docs; fixture_commit "$coord7" "docs(batch): chantier orphelin"
git -C "$coord7" push -q origin "refs/heads/aic/batch-$id7:refs/heads/aic/batch-$id7"; git -C "$proj" fetch -q origin
state7="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id7")"
rc=0; out="$(dev_on finish "$coord7/.docs/batches/$id7")" || rc=$?
check "comparaison git impossible : code 4" "4" "$rc"
contains "comparaison git impossible : motif" "contrôle du périmètre impossible : git diff en échec entre origin/main et la branche de suivi" "$out"
check "comparaison git impossible : rien de poussé" "$state7" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id7")"
check "comparaison git impossible : aucun compte rendu écrit" "" "$(git -C "$coord7" status --porcelain)"
# Renommage depuis l'extérieur vers le dossier du chantier : le chemin d'origine compte aussi.
id8="2026-11-23-renomme"; coord8="$tmp/coord8"
mk_tracking "$id8" "$coord8" mk_chantier
git -C "$coord8" mv .ai/config.yml ".docs/batches/$id8/deplace.yml"; fixture_commit "$coord8" "docs(batch): déplacer un fichier du dépôt"
git -C "$coord8" push -q origin "aic/batch-$id8"; git -C "$proj" fetch -q origin
state8="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id8")"
rc=0; out="$(dev_on finish "$coord8/.docs/batches/$id8")" || rc=$?
check "renommage extérieur vers le dossier : code 4" "4" "$rc"
contains "renommage extérieur vers le dossier : motif" "branche de suivi qui touche .ai/config.yml, hors du dossier .docs/batches/$id8" "$out"
check "renommage extérieur vers le dossier : rien de poussé" "$state8" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id8")"
check "renommage extérieur vers le dossier : aucun compte rendu écrit" "" "$(git -C "$coord8" status --porcelain)"
# Référence de comparaison détournée : la ligne « Base » de coverage.md pointe vers la branche de suivi.
id9="2026-11-23-base"; coord9="$tmp/coord9"
mk_tracking "$id9" "$coord9" mk_chantier
printf 'code\n' > "$coord9/src9.txt"
sed -i.bak "s|Base : \`origin/main\`|Base : \`origin/aic/batch-$id9\`|" "$coord9/.docs/batches/$id9/coverage.md"; rm -f "$coord9/.docs/batches/$id9/coverage.md.bak"
git -C "$coord9" add -A; fixture_commit "$coord9" "docs(batch): base détournée"
git -C "$coord9" push -q origin "aic/batch-$id9"; git -C "$proj" fetch -q origin
state9="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id9")"
rc=0; out="$(dev_on finish "$coord9/.docs/batches/$id9")" || rc=$?
check "base détournée vers le chantier : code 4" "4" "$rc"
contains "base détournée vers le chantier : motif" "refusée comme référence (origin/<branche> hors aic/ attendu)" "$out"
check "base détournée vers le chantier : rien de poussé" "$state9" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id9")"
sed -i.bak "s|Base : \`origin/aic/batch-$id9\`|Base : \`origin/HEAD\`|" "$coord9/.docs/batches/$id9/coverage.md"; rm -f "$coord9/.docs/batches/$id9/coverage.md.bak"
git -C "$coord9" add -A; fixture_commit "$coord9" "docs(batch): autre base"
git -C "$coord9" push -q origin "aic/batch-$id9"; git -C "$proj" fetch -q origin
rc=0; out="$(dev_on finish "$coord9/.docs/batches/$id9")" || rc=$?
check "base changée depuis la planification : code 4" "4" "$rc"
contains "base changée depuis la planification : motif" "ligne « Base » de coverage.md modifiée depuis la planification (origin/HEAD, écrite : origin/main)" "$out"
# report.md en lien symbolique vers un fichier extérieur, déjà poussé : refus, le fichier visé intact.
id10="2026-11-23-lien"; coord10="$tmp/coord10"
mk_tracking "$id10" "$coord10" mk_chantier
printf 'témoin\n' > "$tmp/temoin.txt"
ln -s "$tmp/temoin.txt" "$coord10/.docs/batches/$id10/report.md"
git -C "$coord10" add -A; fixture_commit "$coord10" "docs(batch): compte rendu en lien"
git -C "$coord10" push -q origin "aic/batch-$id10"; git -C "$proj" fetch -q origin
state10="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id10")"
rc=0; out="$(dev_on finish "$coord10/.docs/batches/$id10")" || rc=$?
check "report.md en lien symbolique : code 4" "4" "$rc"
contains "report.md en lien symbolique : motif" "n'est pas un fichier ordinaire (mode 120000)" "$out"
check "report.md en lien symbolique : fichier visé intact" "témoin" "$(cat "$tmp/temoin.txt")"
check "report.md en lien symbolique : rien de poussé" "$state10" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id10")"
check "aucune PR touchée par les refus de périmètre" "" "$(grep -v "^ready=1 branch=aic/batch-$id2 " "$FAKE_PR_LOG" || true)"
# Commit construit sur la tête distante : parent = tête distante, seul report.md change, copie de
# travail du coordinateur jamais écrite.
id11="2026-11-23-construit"; coord11="$tmp/coord11"
mk_tracking "$id11" "$coord11" mk_chantier
before11="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id11")"
rc=0; out="$(dev_on finish "$coord11/.docs/batches/$id11")" || rc=$?
check "commit construit : code 0" "0" "$rc"
check "commit construit : parent = ancienne tête distante" "$before11" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id11^")"
check "commit construit : seul report.md change" ".docs/batches/$id11/report.md" \
  "$(git -C "$origin" diff-tree --no-commit-id --name-only -r "refs/heads/aic/batch-$id11^" "refs/heads/aic/batch-$id11")"
check "commit construit : copie de travail non écrite" "" "$(git -C "$coord11" status --porcelain)"
check "commit construit : report.md absent de la copie de travail" "absent" "$([[ -e "$coord11/.docs/batches/$id11/report.md" ]] && echo present || echo absent)"

# Contrôles de commit conservés : un pre-commit puis un commit-msg qui refusent bloquent la
# publication (code 5), sans push ni PR, copie de travail du coordinateur intacte.
id12="2026-11-23-hooks"; coord12="$tmp/coord12"
mk_tracking "$id12" "$coord12" mk_chantier
state12="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id12")"
for h in pre-commit commit-msg; do
  rm -rf "$tmp/hooks-$h"; mkdir -p "$tmp/hooks-$h"
  printf '#!/bin/bash\necho "refus simulé du hook %s" >&2\nexit 1\n' "$h" > "$tmp/hooks-$h/$h"; chmod +x "$tmp/hooks-$h/$h"
  git -C "$proj" config core.hooksPath "$tmp/hooks-$h"
  : > "$FAKE_PR_LOG"
  rc=0; out="$(dev_on finish "$coord12/.docs/batches/$id12")" || rc=$?
  git -C "$proj" config core.hooksPath .githooks
  check "hook $h qui refuse : code 5" "5" "$rc"
  contains "hook $h qui refuse : blocage nommé" "Blocage : commit du compte rendu refusé (refus simulé du hook $h)" "$out"
  check "hook $h qui refuse : rien de poussé" "$state12" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id12")"
  check "hook $h qui refuse : aucune PR touchée" "" "$(cat "$FAKE_PR_LOG")"
  check "hook $h qui refuse : copie de travail du coordinateur intacte" "" "$(git -C "$coord12" status --porcelain)"
  # Le blocage garde le dossier temporaire pour la reprise ; le test le retire avant le cas suivant.
  rm -rf "${cmdtmp:?}"/*; git -C "$proj" worktree prune
done
rc=0; out="$(dev_on finish "$coord12/.docs/batches/$id12")" || rc=$?
check "hooks du modèle : le commit passe, code 0" "0" "$rc"

# Hooks déclarés par un chemin relatif, dans un dossier local ignoré : ceux du coordinateur restent
# actifs dans le dossier temporaire (pre-commit, puis commit-msg).
id13="2026-11-23-hooksrel"; coord13="$tmp/coord13"
mk_tracking "$id13" "$coord13" mk_chantier
state13="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id13")"
mkdir -p "$proj/.git/info"; printf '.hooks-local/\n' >> "$proj/.git/info/exclude"
for h in pre-commit commit-msg; do
  rm -rf "$coord13/.hooks-local"; mkdir -p "$coord13/.hooks-local"
  printf '#!/bin/bash\necho "refus simulé du hook local %s" >&2\nexit 1\n' "$h" > "$coord13/.hooks-local/$h"; chmod +x "$coord13/.hooks-local/$h"
  git -C "$proj" config core.hooksPath .hooks-local
  : > "$FAKE_PR_LOG"
  rc=0; out="$(dev_on finish "$coord13/.docs/batches/$id13")" || rc=$?
  git -C "$proj" config core.hooksPath .githooks
  check "hook local relatif $h qui refuse : code 5" "5" "$rc"
  contains "hook local relatif $h qui refuse : blocage nommé" "refus simulé du hook local $h" "$out"
  check "hook local relatif $h qui refuse : rien de poussé" "$state13" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id13")"
  check "hook local relatif $h qui refuse : aucune PR touchée" "" "$(cat "$FAKE_PR_LOG")"
  rm -rf "${cmdtmp:?}"/*; git -C "$proj" worktree prune
done
# pre-push relatif et ignoré qui refuse : l'envoi est bloqué, le commit préparé conservé.
rm -rf "$coord13/.hooks-local"; mkdir -p "$coord13/.hooks-local"
printf '#!/bin/bash\necho "refus simulé du hook local pre-push" >&2\nexit 1\n' > "$coord13/.hooks-local/pre-push"; chmod +x "$coord13/.hooks-local/pre-push"
git -C "$proj" config core.hooksPath .hooks-local
: > "$FAKE_PR_LOG"
rc=0; out="$(dev_on finish "$coord13/.docs/batches/$id13")" || rc=$?
git -C "$proj" config core.hooksPath .githooks
check "hook local relatif pre-push qui refuse : code 5" "5" "$rc"
contains "hook local relatif pre-push qui refuse : blocage nommé" "Blocage : push de aic/batch-$id13 refusé" "$out"
check "hook local relatif pre-push qui refuse : rien de poussé" "$state13" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id13")"
check "hook local relatif pre-push qui refuse : aucune PR touchée" "" "$(cat "$FAKE_PR_LOG")"
contains "hook local relatif pre-push qui refuse : commit préparé conservé" "dont le dossier de travail" "$out"
rm -rf "${cmdtmp:?}"/*; git -C "$proj" worktree prune
rm -rf "$coord13/.hooks-local"

# Push refusé après un commit réussi : dossier de travail temporaire et commit conservés, nommés.
id14="2026-11-23-pushrefus"; coord14="$tmp/coord14"
mk_tracking "$id14" "$coord14" mk_chantier
state14="$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id14")"
printf '#!/bin/bash\nwhile read -r o n r; do [[ "$r" == *pushrefus ]] && { echo "refus simulé du serveur" >&2; exit 1; }; done\nexit 0\n' > "$origin/hooks/pre-receive"
chmod +x "$origin/hooks/pre-receive"
rc=0; out="$(dev_on finish "$coord14/.docs/batches/$id14")" || rc=$?
rm -f "$origin/hooks/pre-receive"
check "push refusé : code 5" "5" "$rc"
contains "push refusé : blocage nommé" "Blocage : push de aic/batch-$id14 refusé" "$out"
kept14="$(git -C "$proj" worktree list --porcelain | sed -n 's/^worktree //p' | grep -F "/${tmp##*/}/cmdtmp/" | sed -n 1p || true)"
check "push refusé : dossier de travail temporaire toujours enregistré" "1" "$([[ -n "$kept14" && -d "$kept14" ]] && echo 1 || echo 0)"
check "push refusé : son HEAD est le commit à reprendre (parent = tête distante)" "$state14" "$(git -C "${kept14:-/nulle-part}" rev-parse HEAD^ 2>/dev/null || true)"
contains "push refusé : dossier et commit nommés" "dont le dossier de travail" "$out"
check "push refusé : branche distante inchangée" "$state14" "$(git -C "$origin" rev-parse "refs/heads/aic/batch-$id14")"
rm -rf "${cmdtmp:?}"/*; git -C "$proj" worktree prune

# Racine documentaire avec espace (AI_CONTEXT_DOCS_ROOT) : le chemin est découpé sur « / » seulement.
id15="2026-11-23-espace"; coord15="$tmp/coord15"; dr="docs metier"
git -C "$proj" worktree add -q -b "aic/batch-$id15" "$coord15" origin/main >/dev/null 2>&1
mk_chantier "$coord15/$dr/batches/$id15"
git -C "$coord15" add -A; fixture_commit "$coord15" "docs(batch): planifier le chantier $id15"
git -C "$coord15" push -q origin "refs/heads/aic/batch-$id15:refs/heads/aic/batch-$id15"; git -C "$proj" fetch -q origin
rc=0; out="$( cd "$proj" && AI_CONTEXT_DOCS_ROOT="$dr" AI_CONTEXT_DEV_UNATTENDED=1 TMPDIR="$cmdtmp" bash .ai/scripts/aic.sh dev finish "$coord15/$dr/batches/$id15" 2>&1 )" || rc=$?
check "racine avec espace : code 0" "0" "$rc"
check "racine avec espace : seul le compte rendu change" "$dr/batches/$id15/report.md" \
  "$(git -C "$origin" diff-tree --no-commit-id --name-only -r "refs/heads/aic/batch-$id15^" "refs/heads/aic/batch-$id15")"
rep15="$(git -C "$origin" show "refs/heads/aic/batch-$id15:$dr/batches/$id15/report.md")"
contains "racine avec espace : chemin protégé dans git add" "git add docs\\ metier/features/core/export.md" "$rep15"

echo "[6/7] sans commande de mise à jour de PR"
printf 'delivery:\n  pr_create_cmd: %s\n  pr_draft: true\n' "'true'" > "$proj/.ai/project/config.yml"
: > "$FAKE_PR_LOG"
id4="2026-11-23-sans"; coord4="$tmp/coord4"
NO_TPR=1 mk_tracking "$id4" "$coord4" mk_chantier
rc=0; out="$(dev_on finish "$coord4/.docs/batches/$id4")" || rc=$?
check "code 0" "0" "$rc"
contains "PR non mise à jour, annoncée" "FINISH: done id=$id4 report=.docs/batches/$id4/report.md pr=not-updated" "$out"
rep="$(git -C "$origin" show "refs/heads/aic/batch-$id4:.docs/batches/$id4/report.md")"
contains "l'action manuelle est dans le compte rendu, avant la fusion" "### 8. Mettre à jour la PR de suivi — branche aic/batch-$id4" "$rep"
contains "l'action manuelle donne la commande qui produit la description" \
  "git worktree add --detach ../suivi-$id4 origin/aic/batch-$id4
AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev report ../suivi-$id4/.docs/batches/$id4 --pr-body" "$rep"
contains "la fusion reste la dernière action" "### 9. Fusionner la PR de suivi, en dernier — branche aic/batch-$id4" "$rep"
contains "adresse non inscrite : la branche est nommée" "**PR de suivi** : la PR de la branche \`aic/batch-$id4\` chez l'hébergeur (adresse non inscrite dans les fichiers de lot)." "$rep"
check "aucune commande de PR lancée" "" "$(cat "$FAKE_PR_LOG")"
config_with_update

echo "[7/7] refus d'une décision : lots d'une même fiche empilés sans depends_on"
id16="2026-11-23-pile"; coord16="$tmp/coord16"
mk_pile() {
  mkdir -p "$1"; printf '# Couverture\n\nBase : `origin/main`. Texte.\n' > "$1/coverage.md"
  lot "$1" 01 core delivered decisions-to-validate https://example.invalid/pr/61 "" "" "$DONE_BODY\n$DECISION"
  lot "$1" 02 core delivered to-review https://example.invalid/pr/62 "" "" "$DONE_BODY"
}
git -C "$proj" worktree add -q --detach "$tmp/pile-code" origin/main >/dev/null 2>&1
printf 'a\n' > "$tmp/pile-code/a.txt"; git -C "$tmp/pile-code" add a.txt; fixture_commit "$tmp/pile-code" "feat: lot 1"
git -C "$tmp/pile-code" push -q origin "HEAD:refs/heads/aic/core-pile-01"
printf 'b\n' > "$tmp/pile-code/b.txt"; git -C "$tmp/pile-code" add b.txt; fixture_commit "$tmp/pile-code" "feat: lot 2"
git -C "$tmp/pile-code" push -q origin "HEAD:refs/heads/aic/core-pile-02"
git -C "$proj" fetch -q origin
mk_tracking "$id16" "$coord16" mk_pile
rc=0; out16="$(dev_on report "$coord16/.docs/batches/$id16")" || rc=$?
check "empilement : code 0" "0" "$rc"
contains "empilement : la PR du lot empilé n'est pas fusionnée" "ne fusionnez pas cette PR, ni la PR du lot 2 (https://example.invalid/pr/62), qui en dépend, avant la correction." "$out16"
contains "empilement : la correction est reportée sur sa branche" "Reporte ensuite la correction sur la branche aic/core-pile-02, qui en dépend" "$out16"
contains "empilement : ordre de fusion" "- **Lot 2 — Lot d'essai 02** : seulement après la fusion du lot 1." "$out16"
# Lot 1 repris depuis la branche du lot 2 (même fiche) : l'ordre de fusion du titre suit l'empilement.
id17="2026-11-23-inverse"; coord17="$tmp/coord17"
mk_inverse() {
  mkdir -p "$1"; printf '# Couverture\n\nBase : `origin/main`. Texte.\n' > "$1/coverage.md"
  lot "$1" 01 core delivered to-review https://example.invalid/pr/71 "" "" "$DONE_BODY"
  lot "$1" 02 core delivered to-review https://example.invalid/pr/72 "" "" "$DONE_BODY"
}
git -C "$proj" worktree add -q --detach "$tmp/inverse-code" origin/main >/dev/null 2>&1
printf 'c\n' > "$tmp/inverse-code/c.txt"; git -C "$tmp/inverse-code" add c.txt; fixture_commit "$tmp/inverse-code" "feat: lot 2"
git -C "$tmp/inverse-code" push -q origin "HEAD:refs/heads/aic/core-inverse-02"
printf 'd\n' > "$tmp/inverse-code/d.txt"; git -C "$tmp/inverse-code" add d.txt; fixture_commit "$tmp/inverse-code" "feat: lot 1"
git -C "$tmp/inverse-code" push -q origin "HEAD:refs/heads/aic/core-inverse-01"
git -C "$proj" fetch -q origin
mk_tracking "$id17" "$coord17" mk_inverse
out17="$(dev_on report "$coord17/.docs/batches/$id17")" || true
contains "empilement inverse : ordre du titre" "Relire puis fusionner 2 PR, dans cet ordre : lot 2 (https://example.invalid/pr/72), puis lot 1 (https://example.invalid/pr/71)" "$out17"
contains "empilement inverse : condition du détail" "- **Lot 1 — Lot d'essai 01** : seulement après la fusion du lot 2." "$out17"

nfail="$(grep -c . "$failures" || true)"
if [[ "$nfail" -eq 0 ]]; then echo "✅ test-dev-report OK"; else echo "❌ test-dev-report : $nfail échec(s)"; exit 1; fi
