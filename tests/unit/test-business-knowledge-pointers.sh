#!/bin/bash
# test-business-knowledge-pointers.sh — workflow/knowledge-business-rule-links.
#
# Le guide .ai/workflows/business-knowledge.md est la source unique de la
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

guide=".ai/workflows/business-knowledge.md"

# Sections du guide citées par les renvois : un renvoi vers une section absente
# serait un lien mort.
for section in "Agents et routines automatiques" "Référence vérifiée" "Règles métier derrière une intention" \
  "Cycle d'une proposition" "Constats de revue" "Plusieurs dépôts" \
  "Reprise des fiches existantes"; do
  grep -qx "## $section" "$guide" || fail "guide : section « $section » absente"
  grep -qx "## $section" "template/$guide.jinja" || fail "miroir du guide : section « $section » absente"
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
for g in "$guide" "template/$guide.jinja"; do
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
for g in "$guide" "template/$guide.jinja"; do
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
for g in "$guide" "template/$guide.jinja"; do
  rep="$(awk '/^Reprise d.une règle existante/ { on = 1 } on && /^$/ { exit } on' "$g" | tr '\n' ' ' | tr -s ' ')"
  [[ "$rep" == *"une copie que le code contredit est une copie périmée"*"sans ouvrir d'incohérence"*"Seul un code qui ne permet pas de trancher ouvre une incohérence"* ]] \
    || fail "$g : reprise d'une règle existante sans la règle « le code tranche »"
  [[ "$rep" != *"une copie divergente ouvre une incohérence"* ]] \
    || fail "$g : toute copie divergente ouvre encore une incohérence"
done
# Qui fait foi (décision du 2026-11-30) : le code pendant la reprise de
# l'existant seulement ; en développement, la référence publiée.
for g in "$guide" "template/$guide.jinja"; do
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
for g in "$guide" "template/$guide.jinja"; do
  g_flat="$(tr '\n' ' ' < "$g" | tr -s ' ')"
  [[ "$g_flat" == *"livrables liés connus"* && "$g_flat" == *"rédigée au cadrage, avant le livrable"*  ]] \
    || fail "$g : limite de la liste d'impacts ou règle nouvelle au cadrage non écrites"
  [[ "$g_flat" != *"la fiche du livrable suffit"* ]] \
    || fail "$g : exception « la fiche du livrable suffit » encore écrite"
  [[ "$g_flat" != *"(fiche \`reference\` ou règle du hub)"* ]] \
    || fail "$g : tableau de reprise sans critère de placement du hub"
  [[ "$g_flat" == *"| Référence absente | Proposer une référence dans le fichier de pilotage : fiche \`reference\` du projet par défaut ; règle du hub seulement si elle est partagée entre projets qui ne partagent pas de dépôt |"* ]] \
    || fail "$g : ligne « Référence absente » du tableau de reprise sans placement local par défaut"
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
grep -q "aic.sh knowledge check-links" .ai/workflows/quality-gate.md || fail "quality-gate : check-links absent"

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
    /^#/ || /^>/ { next }
    { gsub(/[`«»"(),;:.!?*|]/, " "); t = tolower($0); m = split(t, w, /[[:space:]]+/)
      for (i = 1; i <= m; i++) if (w[i] != "") buf[++k] = w[i] }
    END { for (i = 1; i + n - 1 <= k; i++) { s = buf[i]; for (j = 1; j < n; j++) s = s " " buf[i + j]; print s } }
  ' "$1" | sort -u
}
guide_shingles="$(mktemp "${TMPDIR:-/tmp}/aic-guide-shingles.XXXXXX")"
probe="$(mktemp "${TMPDIR:-/tmp}/aic-pointer-probe.XXXXXX")"
trap 'rm -f "$guide_shingles" "$probe"' EXIT
shingles "$guide" > "$guide_shingles"
copies_guide() {
  # Contenu complet de la surface, sans préfiltre lexical.
  shingles "$1" | comm -12 - "$guide_shingles" | grep -q .
}
surfaces=(.docs/FEATURE_TEMPLATE.md "template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja")
for f in "${pointers[@]}"; do surfaces+=("$f" "template/$f.jinja"); done
for f in "${surfaces[@]}"; do
  if copies_guide "$f"; then
    fail "$f : recopie du guide au lieu d'un renvoi ($(shingles "$f" | comm -12 - "$guide_shingles" | head -1))"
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
trap 'rm -f "$guide_shingles" "$probe"; rm -rf "$status_dir"' EXIT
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
  got="$(cd "$status_dir" && bash -c "$cmd" | tr '\n' ' ')"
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
for f in "$guide" "template/$guide.jinja"; do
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
     && "$row" == *"code 3, référence à vérifier d'abord"* ]] \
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

echo "✅ test-business-knowledge-pointers PASS"
