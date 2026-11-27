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
for section in "Agents et routines automatiques" "Référence vérifiée" \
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
for branch in "aucune condition remplie" "condition 1 ou 2" "condition 3 (versions contradictoires) : ne rien trancher et ne créer aucune référence"; do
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
grep -q "business-knowledge.md" .docs/FEATURE_TEMPLATE.md || fail "gabarit de fiche : renvoi absent"
grep -q "business-knowledge.md" "template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja" || fail "miroir du gabarit : renvoi absent"

# Les gates lancent le contrôle mécanique des liens.
grep -q "aic.sh knowledge check-links" .ai/workflows/quality-gate.md || fail "quality-gate : check-links absent"

# Gabarit du fichier de pilotage de reprise (runtime et miroir).
for f in .docs/pilots/0000-template-reprise.md "template/{{docs_root}}/pilots/0000-template-reprise.md.jinja"; do
  [[ -f "$f" ]] || fail "$f : gabarit de reprise absent"
  for section in "## Divergences" "## Questions métier" "## Temps humain consigné"; do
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
  echo "- Une copie qui diverge de la référence : ne jamais trancher ; laisser la copie, l'inscrire dans le fichier de pilotage de la famille."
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

# Les sections citées par un renvoi existent bien (renvois « … », « <section> »).
for f in "${pointers[@]}"; do
  while IFS= read -r cited; do
    grep -qx "## $cited" "$guide" || fail "$f : section citée « $cited » absente du guide"
  done < <(grep -o 'business-knowledge.md`, « [^»]*»' "$f" | sed 's/.*« \(.*\) »$/\1/' | sort -u)
done

echo "✅ test-business-knowledge-pointers PASS"
