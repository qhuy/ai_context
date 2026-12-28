#!/bin/bash
# test-business-knowledge-pointers.sh — workflow/knowledge-business-rule-links.
#
# Le guide .ai/workflows/business-knowledge.md et ses annexes sont la source unique de la
# logique des liens vers les règles métier. Ce test vérifie que chaque
# procédure, skill, module de revue et gate qui agit sur une règle y renvoie
# (runtime et miroir template), que le guide porte les sections citées par ces
# renvois, et qu'aucun renvoi ne recopie le guide.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"

fail() {
  echo "✗ $*" >&2
  exit 1
}

entree=".ai/workflows/business-knowledge.md"
annexes=(liens nouvelle reference verification reprise)

# Le guide tient en une page d'entrée et cinq annexes (plan 3.1, module 6).
# Les exigences de texte valent pour l'ensemble : page et annexes mises bout à
# bout, dépôt et modèle.
famille="$(mktemp -d "${TMPDIR:-/tmp}/aic-guide-famille.XXXXXX")"
trap 'rm -rf "$famille"' EXIT
guide="$famille/guide.md"
miroir="$famille/guide.md.jinja"
cp "$entree" "$guide"
cp "template/$entree.jinja" "$miroir"
for a in "${annexes[@]}"; do
  [[ -f "${entree%.md}-$a.md" && -f "template/${entree%.md}-$a.md.jinja" ]] || fail "annexe « $a » absente du dépôt ou du modèle"
  cat "${entree%.md}-$a.md" >> "$guide"
  cat "template/${entree%.md}-$a.md.jinja" >> "$miroir"
done
# La page d'entrée reste courte, et chaque section d'une annexe s'y retrouve
# avec le fichier qui la porte : un renvoi « guide, section » mène toujours au texte.
# Un mot contient une lettre ou un chiffre sans accent : `wc -w` compte ou non les guillemets et les tirets isolés
# selon le système et la langue du poste (1 566 ou 1 628 pour la même page).
mots="$(LC_ALL=C awk '{ for (i = 1; i <= NF; i++) if ($i ~ /[A-Za-z0-9]/) n++ } END { print n + 0 }' "$entree")"
((mots <= 1400)) || fail "page d'entrée du guide : $mots mots (plafond 1 400), déplacer le détail vers une annexe"
for f in "$entree" "template/$entree.jinja"; do
  for a in "${annexes[@]}"; do
    corps="${f/business-knowledge.md/business-knowledge-$a.md}"
    ligne="$(grep -F "| \`business-knowledge-$a.md\` |" "$f" || true)"
    [[ -n "$ligne" ]] || fail "$f : annexe « $a » absente du tableau « Où lire la suite »"
    while IFS= read -r titre; do
      case "$titre" in Exemple*) continue ;; esac
      [[ "$ligne" == *"« $titre »"* ]] || fail "$f : section « $titre » de l'annexe « $a » absente du tableau"
    done < <(awk '/^```/ { code = !code; next } !code && /^#+ / && !/^# / { sub(/^#+ /, ""); print }' "$corps")
  done
done

# Sections du guide citées par les renvois : un renvoi vers une section absente
# serait un lien mort.
for section in "Agents et routines automatiques" "Référence vérifiée" "Règles métier derrière une intention" \
  "Cycle d'une proposition" "Constats de revue" "Plusieurs dépôts" \
  "Reprise des fiches existantes"; do
  grep -qx "## $section" "$guide" || fail "guide : section « $section » absente"
  grep -qx "## $section" "$miroir" || fail "miroir du guide : section « $section » absente"
done

# Rédaction d'une référence (workflow/knowledge-reference-extraction) : la
# sous-section, ses exigences et son miroir. Une exigence retirée du guide ou
# du modèle doit faire échouer ce test.
redaction_block() {
  awk '/^### Rédaction$/ {on=1} /^### Extraire une règle du code$/ {on=0} on' "$1"
}
redaction="$(redaction_block "$guide")"
[[ -n "$redaction" ]] || fail "guide : sous-section « Rédaction » absente"
[[ "$redaction" == "$(redaction_block "$miroir")" ]] \
  || fail "miroir du guide : sous-section « Rédaction » différente du guide"
redaction_flat="$(printf '%s' "$redaction" | tr '\n' ' ' | tr -s ' ')"
for rule in "s'ouvre par la règle en une phrase" \
  "dès que la règle compte au moins deux conditions, cas ou seuils" \
  "avec sa source dans la dernière colonne" \
  "dès deux exceptions, elles vont dans un tableau de même forme" \
  "reste écrite en une phrase, sans tableau" \
  "ils vont dans un tableau sous \`## Règle\`" \
  "tableau de même forme sous \`## Exceptions\`" \
  "jamais reprise dans le tableau de la règle" \
  "Aucune flèche ni symbole ne remplace un mot" \
  "expliqué en mots courants avant d'être cité" \
  "une puce porte une seule idée" \
  "les titres de section, que les contrôles lisent tels quels" \
  "elles ne sont pas remises en forme en masse" \
  "son rapport est périmé et une nouvelle vérification est due"; do
  [[ "$redaction_flat" == *"$rule"* ]] || fail "guide : exigence de rédaction absente : « $rule »"
done

# Priorité sur une consigne du projet (prompt de routine), jamais sur une
# instruction explicite de l'utilisateur dans la session.
guide_flat="$(tr '\n' ' ' < "$guide" | tr -s ' ')"
[[ "$guide_flat" == *"prime seulement sur une consigne locale de niveau inférieur"* ]] \
  || fail "guide : priorité non bornée aux consignes locales de niveau inférieur"
[[ "$guide_flat" == *"ne remplace jamais une instruction de niveau supérieur (système, développeur, utilisateur ou session)"* ]] \
  || fail "guide : les instructions de niveau supérieur doivent rester prioritaires"

# Règle sans référence : une issue unique par condition, sans référence en
# brouillon appliquée.
for branch in "Si aucune référence n'existe, la créer" "règle déjà écrite dans la fiche (reprise d'une fiche existante) : ce texte reste l'unique autorité tant que la référence n'est pas publiée" "versions contradictoires, lors de la reprise de l'existant : le code fait foi"; do
  [[ "$guide_flat" == *"$branch"* ]] || fail "guide : cas « $branch » absent de la règle sans référence"
done
[[ "$guide_flat" == *"la lier par \`knowledge_proposes\`, jamais \`knowledge_applies\`"* ]] \
  || fail "guide : une référence proposée ne doit jamais être appliquée avant validation"

# Chaque surface d'action, et son miroir, renvoie au guide.
pointers=(
  .ai/workflows/document-feature.md
  .ai/workflows/feature-new.md
  .ai/workflows/feature-update.md
  .ai/workflows/feature-done.md
  .ai/workflows/feature-audit.md
  .ai/review/business.md
  .ai/review/documentation.md
  .ai/workflows/quality-gate.md
  .ai/quality/QUALITY_GATE.md
  .claude/skills/aic-document-feature/workflow.md
  .agents/skills/aic-document-feature/workflow.md
  .claude/skills/aic-frame/workflow.md
  .agents/skills/aic-frame/workflow.md
  .ai/workflows/dev-plan.md
  .claude/skills/aic-dev/workflow.md
  .agents/skills/aic-dev/workflow.md
  .claude/skills/aic-pilot/workflow.md
  .agents/skills/aic-pilot/workflow.md
  .claude/skills/aic-status/workflow.md
  .agents/skills/aic-status/workflow.md
  .claude/skills/aic-onboard/workflow.md
  .agents/skills/aic-onboard/workflow.md
)
for f in "${pointers[@]}"; do
  grep -q "business-knowledge.md" "$f" || fail "$f : renvoi au guide absent"
  grep -q "business-knowledge.md" "template/$f.jinja" || fail "template/$f.jinja : renvoi au guide absent"
done
# Cadrage, pilotage et plan de développement renvoient aux règles derrière
# une intention (une référence par règle métier, décision du 2026-11-29).
for f in .claude/skills/aic-frame/workflow.md .agents/skills/aic-frame/workflow.md \
  .claude/skills/aic-pilot/workflow.md .agents/skills/aic-pilot/workflow.md .ai/workflows/dev-plan.md; do
  for g in "$f" "template/$f.jinja"; do
    grep -q "« Règles métier derrière une intention »" "$g" || fail "$g : renvoi aux règles derrière une intention absent"
  done
done
# Règle nouvelle sans référence ni code (revue du 2026-11-30) : le guide
# décrit sa rédaction, la référence avant la fiche du livrable, et le cadrage
# comme le pilotage y renvoient.
for g in "$guide" "$miroir"; do
  grep -qx "### Rédiger une règle nouvelle" "$g" || fail "$g : section « Rédiger une règle nouvelle » absente"
  section="$(awk '/^### Rédiger une règle nouvelle$/ { on = 1; next } on && /^##/ { exit } on' "$g" | tr '\n' ' ' | tr -s ' ')"
  for term in "confirmation humaine" "feature-new.md" "type: reference" "status: draft" "accuracy: to_validate" "knowledge_proposes" \
    "planned" "HANDOFF" "« Règle nouvelle, validée avant son code »"; do
    [[ "$section" == *"$term"* ]] || fail "$g : « Rédiger une règle nouvelle » ne cite pas « $term »"
  done
  [[ "$section" == *"Créer la référence d'abord"*"Faire valider la règle"*"Passer le relais"*"Créer ensuite la fiche du livrable"* ]] \
    || fail "$g : référence, validation, relais puis fiche du livrable : ordre absent"
done
# Le cycle d'une règle nouvelle est celui de main (planned, 2026-11-30) : plus de
# « brouillon validé » propre à ce guide.
for g in "$guide" "$miroir"; do
  grep -qx "### Règle nouvelle, validée avant son code" "$g" || fail "$g : section « Règle nouvelle, validée avant son code » absente"
  g_flat="$(tr '\n' ' ' < "$g" | tr -s ' ')"
  for old in "brouillon validé" "règle validée par <auteur>"; do
    [[ "$g_flat" != *"$old"* ]] || fail "$g : ancien cycle du brouillon validé encore écrit (« $old »)"
  done
  # Une seule transition pour une règle nouvelle (revue du 2026-11-30) : la
  # phrase générale du cycle ne la rattache plus à la publication.
  [[ "$g_flat" != *"(« Agents et routines automatiques », étape 4), suit le même cycle : à sa publication, le texte local de la règle, s'il existait"* ]] \
    || fail "$g : règle nouvelle encore rattachée à la publication dans « Cycle d'une proposition »"
  [[ "$g_flat" == *"Une règle nouvelle, posée par l'intention elle-même, ne suit pas ce cycle : son lien passe en \`knowledge_applies\` dès le développement"* ]] \
    || fail "$g : transition d'une règle nouvelle absente de « Cycle d'une proposition »"
done
for f in .claude/skills/aic-frame/workflow.md .agents/skills/aic-frame/workflow.md \
  .claude/skills/aic-pilot/workflow.md .agents/skills/aic-pilot/workflow.md; do
  for g in "$f" "template/$f.jinja"; do
    grep -q "« Rédiger une règle nouvelle »" "$g" || fail "$g : renvoi à « Rédiger une règle nouvelle » absent"
    case "$f" in *aic-frame*) grep -q "HANDOFF confirmé avant toute fiche d'un autre scope" "$g" || fail "$g : relais entre référence et livrable absent" ;; esac
  done
done
# Reprise d'une règle existante (décision du 2026-11-30, « le code tranche ») :
# une copie que le code contredit ne fait pas passer la règle en conflict.
for g in "$guide" "$miroir"; do
  rep="$(awk '/^Reprise d.une règle existante/ { on = 1 } on && /^$/ { exit } on' "$g" | tr '\n' ' ' | tr -s ' ')"
  [[ "$rep" == *"une copie que le code contredit est une copie périmée"*"sans ouvrir d'incohérence"*"Seul un code qui ne permet pas de trancher ouvre une incohérence"* ]] \
    || fail "$g : reprise d'une règle existante sans la règle « le code tranche »"
  [[ "$rep" != *"une copie divergente ouvre une incohérence"* ]] \
    || fail "$g : toute copie divergente ouvre encore une incohérence"
done
# Qui fait foi (décision du 2026-11-30) : le code pendant la reprise de
# l'existant seulement ; en développement, la référence publiée.
for g in "$guide" "$miroir"; do
  grep -qx "## Qui fait foi" "$g" || fail "$g : section « Qui fait foi » absente"
  foi="$(awk '/^## Qui fait foi$/ { on = 1; next } on && /^## / { exit } on' "$g" | tr '\n' ' ' | tr -s ' ')"
  [[ "$foi" == *"Pendant la reprise de l'existant"*"le code"*"pendant le développement"*"la référence publiée"*"le code ne change jamais la règle"* ]] \
    || fail "$g : « Qui fait foi » ne borne pas le code à la reprise"
  g_flat="$(tr '\n' ' ' < "$g" | tr -s ' ')"
  [[ "$g_flat" != *"versions contradictoires : le code fait foi"* ]] \
    || fail "$g : « le code fait foi » écrit sans la borne de la reprise"
done
[[ "$guide_flat" == *"aic.sh knowledge impacts <lien>"*"livrables"* ]] || fail "guide : livrables impactés par un changement de règle non cités"
# Limite de la liste d'impacts et placement du hub, guide et miroir.
for g in "$guide" "$miroir"; do
  g_flat="$(tr '\n' ' ' < "$g" | tr -s ' ')"
  [[ "$g_flat" == *"livrables liés connus"* && "$g_flat" == *"rédigée au cadrage, avant le livrable"*  ]] \
    || fail "$g : limite de la liste d'impacts ou règle nouvelle au cadrage non écrites"
  [[ "$g_flat" != *"la fiche du livrable suffit"* ]] \
    || fail "$g : exception « la fiche du livrable suffit » encore écrite"
  [[ "$g_flat" != *"(fiche \`reference\` ou règle du hub)"* ]] \
    || fail "$g : tableau de reprise sans critère de placement du hub"
  [[ "$g_flat" == *"| Référence absente | Proposer une référence dans le fichier de pilotage : fiche \`reference\` du dépôt dont le code porte la règle |"* ]] \
    || fail "$g : ligne « Référence absente » du tableau de reprise sans placement dans le dépôt du code"
  # Référence rangée dans le dépôt dont le code porte la règle (décision du 2026-12-01).
# Toute variante de l'ancien placement est refusée, dans le guide, le miroir et la fiche.
for doc in "$guide" "$miroir" ".docs/features/workflow/knowledge-business-rule-links.md" ".docs/features/workflow/knowledge-reference-extraction.md"; do
  d_flat="$(tr '\n' ' ' < "$doc" | tr -s ' ')"
  if printf '%s' "$d_flat" | grep -E 'fiche (`reference` |de référence )(du|de ce) projet|Chacun la rapatrie à son tour' >/dev/null; then
    fail "$doc : ancienne règle de placement (référence du projet) encore écrite"
  fi
done
# Ancienne formulation refusée dans les sections normatives des fiches ; seul
# l'historique (dernière section) peut la citer.
for doc in ".docs/features/workflow/knowledge-business-rule-links.md" ".docs/features/workflow/knowledge-reference-extraction.md"; do
  n_flat="$(awk '/^## Historique/{exit} {print}' "$doc" | tr '\n' ' ' | tr -s ' ')"
  if printf '%s' "$n_flat" | grep -Ei 'chaque projet (porte )?ses propres (fiches de )?références?|dans sa propre fiche de référence' >/dev/null; then
    fail "$doc : ancienne formulation (références propres à chaque projet) hors historique"
  fi
done
# Retrouver la règle applicable : fiches d'abord, hub hérité ensuite (guide,
# objectif et invariants de la fiche).
for doc in "$guide" "$miroir"; do
  grep -Fq '| Quelle règle s'"'"'applique ? | `features-search.sh --rules -- <termes>` d'"'"'abord (fiches `reference` ou `contract` seulement, à mots trouvés égaux les applicables d'"'"'abord, relecture affichée) ; puis, pour une règle héritée du hub, `aic.sh knowledge search <termes>`' "$doc" \
    || fail "$doc : tableau « Retrouver » sans recherche des fiches avant le hub hérité"
done
for doc in "$guide" "$miroir"; do
  grep -Fq '1. Chercher la référence : `bash .ai/scripts/features-search.sh --rules --' "$doc" \
    || fail "$doc : « Agents et routines automatiques » sans recherche --rules des références"
  grep -Fq '2. Chercher sa référence : `features-search.sh --rules -- <termes>`' "$doc" \
    || fail "$doc : « Règles métier derrière une intention » sans recherche --rules des références"
done
fb_flat="$(awk '/^## Historique/{exit} {print}' .docs/features/workflow/knowledge-business-rule-links.md | tr '\n' ' ' | tr -s ' ')"
[[ "$fb_flat" == *"recherche des fiches \`reference\` ou \`contract\` par \`features-search --rules\`, puis des règles héritées du hub par \`knowledge search\`"* ]] \
  || fail "fiche knowledge-business-rule-links : objectif sans recherche des fiches avant le hub hérité"
[[ "$fb_flat" == *"Une fiche \`reference\` ou \`contract\` est « applicable » au statut \`active\` ou \`done\`"* && "$fb_flat" == *"Une règle héritée du hub n'est « applicable » que si elle est \`published\`"* ]] \
  || fail "fiche knowledge-business-rule-links : critères d'applicabilité des fiches et du hub hérité non distingués"
[[ "$fb_flat" != *"(recherche dans le hub, avec l'autorité affichée)"* ]] \
  || fail "fiche knowledge-business-rule-links : l'objectif renvoie encore au seul hub"
# Suite « s'arrêter et demander » d'une règle héritée du hub : contrat de
# campagne et tableau récapitulatif du guide.
grep -Fq "\`s'arrêter et demander\` pour une règle héritée du hub" .docs/features/workflow/knowledge-rule-copy-campaign.md \
  || fail "fiche knowledge-rule-copy-campaign : suite « s'arrêter et demander » absente du contrat de --check"
for doc in "$guide" "$miroir"; do
  grep -Fq "code 3, aucun renvoi : référence à vérifier d'abord, ou règle héritée du hub : s'arrêter et demander à l'utilisateur, sa migration n'a pas de procédure" "$doc" \
    || fail "$doc : tableau « Retrouver » sans l'arrêt pour une règle héritée du hub"
  ! grep -Fq 'règle héritée du hub à migrer en fiche' "$doc" \
    || fail "$doc : le tableau « Retrouver » ordonne encore la migration d'une règle héritée du hub"
done
# Aide intégrée de `knowledge copies` : même arrêt, jamais l'ancienne suite.
copies_help="$(bash .ai/scripts/knowledge.sh copies --help 2>&1 | tr '\n' ' ' | tr -s ' ')"
[[ "$copies_help" == *"« s'arrêter et demander » pour une règle héritée du hub"* ]] \
  || fail "aide knowledge copies : suite « s'arrêter et demander » absente pour une règle héritée du hub"
[[ "$copies_help" != *"migrer la référence"* ]] \
  || fail "aide knowledge copies : ordonne encore « migrer la référence »"
grep -Fq 'Recherche incomplète' .ai/scripts/features-search.sh \
  || fail "features-search.sh : libellé « Recherche incomplète » cité par le guide introuvable"
for script in .ai/scripts/knowledge.sh template/.ai/scripts/knowledge.sh.jinja; do
  ! grep -Fq '« migrer la' "$script" \
    || fail "$script : l'aide ordonne encore « migrer la référence »"
done
  [[ "$g_flat" != *"dans le dépôt du projet qui l'applique"* && "$g_flat" != *"fiche \`reference\` du projet"* ]] \
    || fail "$g : ancienne règle de placement (dépôt du projet qui applique la règle) encore écrite"
  [[ "$g_flat" == *"rangée dans le dépôt dont le code porte la règle"* && "$g_flat" == *"la référence vit dans ce dépôt-là"* ]] \
    || fail "$g : placement de la référence dans le dépôt du code non écrit"
  # La recherche montre les références des autres dépôts (core/rule-reference-search) :
  # le guide s'y fie, avec le même libellé que le script, et garde le seul cas
  # que la recherche ne couvre pas, le texte des règles voisines.
  [[ "$g_flat" != *"outil documentaire dont dispose le projet"* && "$g_flat" == *"« Recherche incomplète » n'est jamais une absence"* \
    && "$g_flat" == *"Avant de créer une référence, lancer aussi \`--rules\` dans le dépôt qui code la règle"* ]] \
    || fail "$g : recherche dans les autres dépôts non alignée sur features-search.sh"
  [[ "$g_flat" == *"le code produit le résultat de la règle (le refus renvoyé, la date ou l'état enregistré)"* ]] \
    || fail "$g : critère du dépôt canonique quand plusieurs dépôts codent la règle non écrit"
  [[ "$g_flat" == *"La référence est créée dans ce dépôt (décision du 2026-12-01)"* && "$g_flat" == *"Tant que ce dépôt n'est pas décidé, le cadrage s'arrête là"* ]] \
    || fail "$g : dépôt d'une règle nouvelle sans code (dépôt qui la codera, sinon arrêt) non écrit"
  [[ "$g_flat" == *"Seulement pour une référence hébergée hors du dépôt dont le code porte la règle"* && "$g_flat" == *"garde le lien inter-dépôts vers la référence de ce dépôt, sans la copier"* ]] \
    || fail "$g : rapatriement sans précondition (code dans un autre dépôt)"
  # Le dépôt du code prime sur le hub ; le rapatriement est une migration unique.
  [[ "$g_flat" != *"partagée entre projets qui ne partagent pas de dépôt"* && "$g_flat" != *"partagée entre projets sans dépôt commun"* && "$g_flat" != *"Chacun la rapatrie à son tour"* ]] \
    || fail "$g : hub choisi pour toute règle partagée, ou rapatriement par chaque projet, encore écrit"
  [[ "$g_flat" == *"sans recopier la référence"* ]] \
    || fail "$g : migration unique non écrite"
  # Ancienne formulation normative, refusée dans le guide (l'historique des fiches peut la citer).
  ! printf '%s' "$g_flat" | grep -Ei 'chaque projet porte ses propres (fiches de )?références?' >/dev/null \
    || fail "$g : ancienne formulation « chaque projet porte ses propres références » encore normative"
  # Toute nouvelle règle métier va dans une fiche de référence. Le hub ne
  # reçoit plus de nouvelle règle ; une règle héritée n'a pas de procédure de
  # migration : le cadrage s'arrête et demande à l'utilisateur.
  [[ "$g_flat" == *"Toute nouvelle règle métier va dans une fiche \`reference\` (décision du 2026-12-01) : le hub de connaissances n'en reçoit plus"* ]] \
    || fail "$g : fiche de référence comme destination de toute nouvelle règle métier non écrite"
  [[ "$g_flat" == *"La campagne ne part jamais d'une règle héritée du hub : \`copies --check\` la refuse toujours (code 3, motif \`hub_rule_to_migrate\`)"* && "$g_flat" == *"sa migration vers une fiche \`reference\` n'a pas de procédure : si elle devient nécessaire (campagne de reprise, changement de la règle), le cadrage s'arrête et demande à l'utilisateur"* && "$g_flat" != *"ou une règle héritée du hub, par exemple"* ]] \
    || fail "$g : arrêt sur une règle héritée du hub (migration sans procédure) non écrit"
  ! printf '%s' "$g_flat" | grep -E "hub seulement (pour|quand)|règle du hub non publiée|Le hub sert seulement" >/dev/null \
    || fail "$g : le hub est encore proposé comme rangement d'une règle métier"
  [[ "$g_flat" == *"codent chacun de leur côté n'est pas couverte : le cadrage s'arrête et demande à l'utilisateur où ranger la référence"* ]] \
    || fail "$g : arrêt du cadrage pour une règle codée séparément par plusieurs dépôts non écrit"
  [[ "$g_flat" != *"aucun dépôt ne code seul"* && "$g_flat" != *"cite le code de chacun"* ]] \
    || fail "$g : régime du hub pour une règle codée par plusieurs dépôts encore écrit"
  # Exemple 1 : une fiche de référence du dépôt du code, liée par feature://.
  ex1="$(awk '/^## Exemple 1/{f=1} /^## Exemple 2/{f=0} f' "$g" | tr '\n' ' ' | tr -s ' ')"
  [[ "$ex1" == *"Sa référence est donc une fiche \`reference\` du dépôt du CRM"* && "$ex1" == *"feature://reference/relance-eligibilite-produits"* && "$ex1" == *"feature://<dépôt du CRM>/reference/relance-eligibilite-produits"* ]] \
    || fail "$g : exemple 1 sans fiche de référence du dépôt du code ni liens feature://"
  [[ "$ex1" != *"Elle est codée dans le dépôt du CRM et appliquée par le front"* ]] \
    || fail "$g : exemple 1 annonce le dépôt du CRM puis montre une règle du hub"
  [[ "$ex1" != *"knowledge://"* && "$ex1" != *"type: business_rule"* ]] \
    || fail "$g : exemple 1 montre encore une règle du hub"
  [[ "$g_flat" != *"ou règle du hub non publiée)"* ]] \
    || fail "$g : alternative vers le hub sans critère de placement"
  [[ "$g_flat" != *"Le hub sert quand aucune fiche ne porte la règle"* ]] \
    || fail "$g : l'absence de fiche suffit encore à choisir le hub"
  for old in "reste dans l'OKF" "Aucun lien, aucune fiche dans le hub" "alors seulement on le publie" "Elle est réutilisée : elle va dans le hub"; do
    [[ "$g_flat" != *"$old"* ]] || fail "$g : exemple resté sur l'ancien contrat (« $old »)"
  done
done
# La fiche feature ne garde pas l'ancienne règle de placement du hub.
fiche_flat="$(tr '\n' ' ' < .docs/features/workflow/knowledge-business-rule-links.md | tr -s ' ')"
[[ "$fiche_flat" != *"règles sans fiche"* ]] || fail "fiche knowledge-business-rule-links : l'absence de fiche suffit encore à choisir le hub"
grep -q "business-knowledge.md" .docs/FEATURE_TEMPLATE.md || fail "gabarit de fiche : renvoi absent"
grep -q "business-knowledge.md" "template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja" || fail "miroir du gabarit : renvoi absent"

# Les gates lancent le contrôle mécanique des liens.
grep -qxF "bash .ai/scripts/aic.sh ship" .ai/workflows/quality-gate.md || fail "quality-gate : aic.sh ship absent"
grep -q "|aic.sh knowledge check-links --gate --copies --reviews --changed$" .ai/scripts/aic.sh || fail "aic.sh ship : check-links absent"

# Gabarit du fichier de pilotage de reprise (runtime et miroir).
for f in .docs/pilots/0000-template-reprise.md "template/{{docs_root}}/pilots/0000-template-reprise.md.jinja"; do
  [[ -f "$f" ]] || fail "$f : gabarit de reprise absent"
  for section in "## Copies contredites par le code" "## Cas que le code ne permet pas de trancher" "## Questions de consultation" "## Temps humain consigné"; do
    grep -qx "$section" "$f" || fail "$f : section « $section » absente"
  done
done
grep -q "0000-template-reprise.md" "$guide" || fail "guide : gabarit de reprise non cité"

# Aucun renvoi ne recopie le guide : aucune suite de 7 mots du guide (hors
# titres de section et en-tête du guide, cités par les renvois) ne se retrouve
# dans une surface.
shingles() {
  # $1 : fichier ; une suite de N mots normalisés par ligne.
  awk -v n=7 '
    /^#/ || /^>/ || /\| `business-knowledge-/ { next } # titres, en-tête et tableau des annexes
    { gsub(/[`«»"(),;:.!?*|]/, " "); t = tolower($0); m = split(t, w, /[[:space:]]+/)
      for (i = 1; i <= m; i++) if (w[i] != "") buf[++k] = w[i] }
    END { for (i = 1; i + n - 1 <= k; i++) { s = buf[i]; for (j = 1; j < n; j++) s = s " " buf[i + j]; print s } }
  ' "$1" | sort -u
}
guide_shingles="$(mktemp "${TMPDIR:-/tmp}/aic-guide-shingles.XXXXXX")"
probe="$(mktemp "${TMPDIR:-/tmp}/aic-pointer-probe.XXXXXX")"
trap 'rm -f "$guide_shingles" "$probe"; rm -rf "$famille"' EXIT
shingles "$guide" > "$guide_shingles"
copies_guide() {
  # Contenu complet de la surface, sans préfiltre lexical.
  shingles "$1" | comm -12 - "$guide_shingles" | grep . >/dev/null
}
surfaces=(.docs/FEATURE_TEMPLATE.md "template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja")
for f in "${pointers[@]}"; do surfaces+=("$f" "template/$f.jinja"); done
for f in "${surfaces[@]}"; do
  if copies_guide "$f"; then
    fail "$f : recopie du guide au lieu d'un renvoi ($(shingles "$f" | comm -12 - "$guide_shingles" | sed -n 1p))"
  fi
done
# Cas négatifs : une phrase du guide injectée dans un miroir, ou recopiée sur
# plusieurs lignes sans aucun mot du vocabulaire des liens, est détectée.
{ cat template/.ai/review/business.md.jinja
  echo "- Une copie qui contredit le code : remplacer aussi par le renvoi, qui cite l'écart, et le lien ; consigner avant l'ancien texte."
} > "$probe"
copies_guide "$probe" || fail "détection de recopie inopérante dans un miroir"
{ cat .ai/workflows/feature-new.md
  printf '%s\n' "Avant d'écrire une condition, un seuil, un délai," "une exception ou un périmètre dans une fiche :"
} > "$probe"
copies_guide "$probe" || fail "détection de recopie inopérante sur plusieurs lignes"

# Commande d'aic-status (propositions en cours), exécutée telle qu'écrite dans
# chaque copie : échec du constructeur d'index visible, listes vides ignorées.
status_dir="$(mktemp -d "${TMPDIR:-/tmp}/aic-status-cmd.XXXXXX")"
trap 'rm -f "$guide_shingles" "$probe"; rm -rf "$famille" "$status_dir"' EXIT
mkdir -p "$status_dir/.ai/scripts"
cat > "$status_dir/idx.json" <<'JSON'
{"features":[
 {"scope":"a","id":"absent","status":"active","external_refs":{}},
 {"scope":"a","id":"nul","status":"active","external_refs":{"knowledge_proposes":null}},
 {"scope":"a","id":"vide","status":"active","external_refs":{"knowledge_proposes":[]}},
 {"scope":"a","id":"chaine-vide","status":"active","external_refs":{"knowledge_proposes":""}},
 {"scope":"a","id":"crochets","status":"draft","external_refs":{"knowledge_proposes":"[]"}},
 {"scope":"a","id":"liste","status":"active","external_refs":{"knowledge_proposes":["feature://x/y"]}},
 {"scope":"a","id":"en-ligne","status":"draft","external_refs":{"knowledge_proposes":"[feature://x/y]"}},
 {"scope":"a","id":"close","status":"done","external_refs":{"knowledge_proposes":["feature://x/y"]}},
 {"scope":"a","id":"abandonnee","status":"deprecated","external_refs":{"knowledge_proposes":["feature://x/y"]}},
 {"scope":"a","id":"archivee","status":"archived","external_refs":{"knowledge_proposes":"[feature://x/y]"}},
 {"scope":"a","id":"refs-chaine","status":"active","external_refs":"texte"}
]}
JSON
for f in .claude/skills/aic-status/workflow.md .agents/skills/aic-status/workflow.md \
  template/.claude/skills/aic-status/workflow.md.jinja template/.agents/skills/aic-status/workflow.md.jinja; do
  cmd="$(sed -n 's/.*propositions en cours (`\([^`]*\)`).*/\1/p' "$f")"
  [[ -n "$cmd" ]] || fail "$f : commande des propositions en cours introuvable"
  printf '#!/bin/bash\ncat "%s/idx.json"\n' "$status_dir" > "$status_dir/.ai/scripts/build-feature-index.sh"
  got="$(cd "$status_dir" && bash -c "$cmd" | tr -d '\r' | tr '\n' ' ')"
  [[ "$got" == "a/liste a/en-ligne " ]] || fail "$f : propositions en cours inattendues ($got)"
  printf '#!/bin/bash\nexit 1\n' > "$status_dir/.ai/scripts/build-feature-index.sh"
  if (cd "$status_dir" && bash -c "$cmd" >/dev/null 2>&1); then
    fail "$f : un constructeur d'index en échec doit faire échouer la commande"
  fi
done

# Les sections citées par un renvoi existent bien (renvois « … », « <section> »),
# au niveau ## ou ###.
for f in "${pointers[@]}"; do
  while IFS= read -r cited; do
    grep -qx "## $cited" "$guide" || grep -qx "### $cited" "$guide" || fail "$f : section citée « $cited » absente du guide"
  done < <(grep -o 'business-knowledge.md`, « [^»]*»' "$f" | sed 's/.*« \(.*\) »$/\1/' | sort -u)
done

# Contrat d'empreinte (revue 2026-11-30-extraction) : la liste des trois
# sections exclues est énoncée une seule fois dans le guide et son miroir, et
# le passage « Copies remplacées » y renvoie ; le tableau « Retrouver » décrit
# les codes 0, 2 et 3 de --check, jamais « code 0 seulement ».
for f in "$guide" "$miroir"; do
  flat="$(tr '\n' ' ' < "$f" | tr -s ' ')"
  liste="sections exclues de l'empreinte, liste unique de ce guide : \`## Historique / décisions\`, \`## Incohérences ouvertes\` et \`## Copies remplacées\`."
  [[ "$(grep -o -F -- "$liste" <<<"$flat" | wc -l | tr -d ' ')" == 1 ]] \
    || fail "$f : liste des trois sections exclues de l'empreinte absente ou répétée"
  [[ "$(grep -o -F -- "sections exclues de l'empreinte" <<<"$flat" | wc -l | tr -d ' ')" == 2 ]] \
    || fail "$f : un passage énonce les sections exclues de l'empreinte sans renvoyer à la liste unique"
  grep -qF -- "l'une des trois sections exclues de l'empreinte (« Rapport de vérification », ci-dessus)" <<<"$flat" \
    || fail "$f : « Copies remplacées » ne renvoie pas à la liste unique des sections exclues"
  grep -qx '#### Rapport de vérification' "$f" || fail "$f : section « Rapport de vérification » absente"
  grep -qF 'code 0 seulement' "$f" && fail "$f : le tableau « Retrouver » garde l'ancien contrat (code 0 seulement)"
  row="$(grep -F '| Cette copie peut-elle devenir un renvoi ? |' "$f")"
  [[ "$row" == *"code 0, renvoi après confirmation"* && "$row" == *"code 2, renvoi seulement si le code contredit la copie"* \
     && "$row" == *"code 3, aucun renvoi : référence à vérifier d'abord"* ]] \
    || fail "$f : le tableau « Retrouver » ne décrit pas les deux parcours autorisés et le code 3"
done

# Gabarit de pilotage de reprise (revue 2026-11-30-reference-applicable) : le
# code 3 de --check est décrit, avec sa consigne d'arrêt.
for f in .docs/pilots/0000-template-reprise.md "template/{{docs_root}}/pilots/0000-template-reprise.md.jinja"; do
  flat="$(tr '\n' ' ' < "$f" | tr -s ' ')"
  [[ "$flat" == *"3 référence non vérifiée contre le code ou non applicable"* \
     && "$flat" == *"Code 3 : aucune écriture, quel que soit le classement"* \
     && "$flat" == *"vérifier la référence, puis relancer le contrôle"* ]] \
    || fail "$f : code 3 de copies --check absent du classement des candidates"
done

# Barrière des liens (réserve de la revue 2026-12-21-9a50a719) : le guide dit
# les trois règles de --gate, jamais « informatif sauf links_strict » seul.
for f in "$guide" "$miroir"; do
  flat="$(tr '\n' ' ' < "$f" | tr -s ' ')"
  grep -qF -- "Avec \`--gate\`, les liens ne bloquent que si \`knowledge.links_strict\` vaut vrai, les copies restantes (\`--copies\`) que si \`knowledge.copies_strict\` vaut vrai, et les règles non relues ou prévues (\`--reviews\`) bloquent sauf si \`knowledge.reviews_strict\` vaut faux." <<<"$flat" \
    || fail "$f : les trois règles de check-links --gate sont absentes"
  ! grep -qF -- "(Phase 1 de la gate) est informatif, sauf si" <<<"$flat" \
    || fail "$f : check-links --gate encore résumé par links_strict seul"
done

echo "✅ test-business-knowledge-pointers PASS"
