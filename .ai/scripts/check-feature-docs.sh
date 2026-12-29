#!/bin/bash
# check-feature-docs.sh — Vérifie la complétude documentaire des fiches feature.
#
# Objectif : faire de chaque fiche feature une source de vérité utile sans
# rendre tout le legacy bloquant par défaut.
#
# Mode par défaut : warnings seulement.
# Mode strict      : missing/empty/TODO deviennent bloquants.
#
# Usage :
#   bash .ai/scripts/check-feature-docs.sh
#   bash .ai/scripts/check-feature-docs.sh --strict
#   bash .ai/scripts/check-feature-docs.sh --strict core/feature-mesh

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

cd "$script_dir/../.."

FEATURES_DIR="$AI_CONTEXT_FEATURES_DIR"
STRICT=0
TARGET=""

for arg in "$@"; do
  case "$arg" in
    --strict) STRICT=1 ;;
    -h|--help)
      sed -n '1,15p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      if [[ -z "$TARGET" ]]; then
        TARGET="$arg"
      else
        echo "Argument inconnu: $arg" >&2
        exit 2
      fi
      ;;
  esac
done

fail=0
warn_count=0

ok() { printf "  \033[32m✓\033[0m %s\n" "$1"; }
warn() { printf "  \033[33m⚠\033[0m %s\n" "$1" >&2; warn_count=$((warn_count + 1)); }
ko() { printf "  \033[31m✗\033[0m %s\n" "$1" >&2; fail=1; }

report_issue() {
  local blocking="$1"
  local message="$2"
  if [[ "$blocking" -eq 1 ]]; then
    ko "$message"
  else
    warn "$message"
  fi
}

# Lecture de `doc.level` : helper partagé de _lib.sh (feature_doc_level).
doc_level() { feature_doc_level "$1"; }

# Lecture de `doc.requires.<flag>` : helper partagé de _lib.sh (feature_doc_requires).
doc_requires() {
  feature_doc_requires "$1" "$2"
}

# feature_doc_facts <fiche> — en une seule lecture : `status` sur la première ligne, puis une
# ligne « <section><tab><0|1> » par titre `## ` (1 : contenu réel, 0 : vide ou texte d'attente du
# gabarit). Section répétée : la première fait foi. Lire chaque section à part lançait une centaine
# de programmes par fiche.
feature_doc_facts() {
  awk '
    /^---$/ { fence++ }
    fence == 1 && !found && !/^---$/ {
      split($0, field, /: */)
      if (field[1] == "status") { status = field[2]; found = 1 }
    }
    /^## / {
      name = substr($0, 4)
      if (capture && name == current) next
      capture = !(name in content)
      current = name
      if (capture) { content[name] = 0; order[++n] = name }
      next
    }
    !capture || content[current] { next }
    /^[[:space:]]*(À renseigner si |A renseigner si |Synthèse courte :|Pourquoi cette feature existe|Description fonctionnelle|Choix marquants)/ { next }
    /[[:alnum:]]/ { content[current] = 1 }
    END {
      sub(/^["\047]/, "", status); sub(/["\047]$/, "", status); gsub(/[[:space:]]/, "", status)
      print status
      for (i = 1; i <= n; i++) print order[i] "\t" content[order[i]]
    }
  ' "$1"
}

has_placeholder() {
  local file="$1"
  # Ignore les spans de code inline (backticks) : la notation type/chemin comme
  # `<scope>/<id>`, `Result<T>` ou `brief <path>` n'est PAS un placeholder à remplir.
  # Un vrai placeholder a un libellé collé au `<` (`<Titre court…>`, `<product | …>`) ;
  # une comparaison « x < y … z > n » a un espace juste après `<` → non bloquante.
  # Même contrainte de lecture complète pour ne pas masquer un vrai placeholder.
  sed 's/`[^`]*`//g' "$file" | grep -iE 'TODO|TBD|à compléter|a completer|<[^>[:space:]][^>]*>|À renseigner|A renseigner' >/dev/null
}

# validate_section <fiche> <section> <bloquant> : lit `facts`, posé par check_feature_doc.
validate_section() {
  local file="$1"
  local section="$2"
  local blocking="$3"
  case "$facts"$'\n' in
    *$'\n'"$section"$'\t1\n'*) ;;
    *$'\n'"$section"$'\t0\n'*) report_issue "$blocking" "$file : section '$section' vide ou placeholder" ;;
    *) report_issue "$blocking" "$file : section '$section' manquante" ;;
  esac
}

echo "═══ check-feature-docs ═══"

if [[ ! -d "$FEATURES_DIR" ]]; then
  echo "  ⚠️  $FEATURES_DIR absent (aucune feature documentée)"
  exit 0
fi

files=()
if [[ -n "$TARGET" ]]; then
  target_file="$TARGET"
  if [[ "$target_file" != *.md ]]; then
    target_file="$FEATURES_DIR/$target_file.md"
  fi
  if [[ "$target_file" != "$FEATURES_DIR/"* && ! -f "$target_file" ]]; then
    target_file="$FEATURES_DIR/$TARGET"
  fi
  if [[ ! -f "$target_file" ]]; then
    echo "  ✗ feature introuvable: $TARGET" >&2
    exit 1
  fi
  files+=("$target_file")
else
  while IFS= read -r -d '' f; do
    files+=("$f")
  done < <(find_feature_docs "$FEATURES_DIR")
fi

if [[ -z "${files[*]-}" ]]; then
  echo "  ⚠️  aucune feature sous $FEATURES_DIR"
  exit 0
fi

# Contrôle d'une fiche, joué par parts dans des sous-shells (_aic_parallel_lines).
check_feature_doc() {
  local f="$1" facts
  facts="$(feature_doc_facts "$f")"
  status="${facts%%$'\n'*}"
  level="$(doc_level "$f")"
  [[ -n "$level" ]] || level="standard"

  blocking=0
  if [[ "$STRICT" -eq 1 || "$status" == "done" ]]; then
    blocking=1
  fi

  case "$level" in
    brief|standard|full) ;;
    '?')
      report_issue "$blocking" "$f : doc.level en double (clé level: présente plusieurs fois sous doc:)"
      level="standard"
      ;;
    *)
      report_issue "$blocking" "$f : doc.level='$level' invalide (brief|standard|full)"
      level="standard"
      ;;
  esac

  if [[ "$level" == "brief" ]]; then
    required_sections=( "Résumé" "Objectif" "Décisions" "Validation" "Historique / décisions" )
  else
    required_sections=( "Résumé" "Objectif" "Périmètre" "Invariants" "Décisions" "Comportement attendu" "Contrats" "Validation" "Historique / décisions" )
  fi

  for section in "${required_sections[@]}"; do
    validate_section "$f" "$section" "$blocking"
  done

  # Modules conditionnels. Le flag explicite active le module ; doc.level=full
  # demande aussi tous les modules pour les fiches à fort enjeu.
  for spec in \
    "auth:Droits / accès" \
    "data:Données" \
    "ux:UX" \
    "api_contract:Contrats" \
    "rollout:Déploiement / rollback" \
    "observability:Observabilité"; do
    flag="${spec%%:*}"
    section="${spec#*:}"
    required="$(doc_requires "$f" "$flag")"
    if [[ "$required" == "true" || "$level" == "full" ]]; then
      validate_section "$f" "$section" "$blocking"
    fi
  done

  if [[ "$status" == "done" ]] && has_placeholder "$f"; then
    ko "$f : status=done contient encore TODO/TBD/placeholder"
  elif [[ "$STRICT" -eq 1 ]] && has_placeholder "$f"; then
    ko "$f : contient encore TODO/TBD/placeholder"
  fi

  ok "$f"
}

# Une part des fiches. Son nombre d'avertissements passe par un fichier commun : une variable ne
# revient pas d'un sous-shell.
check_feature_doc_files() {
  local file
  while IFS= read -r file; do
    check_feature_doc "$file"
  done
  printf '%s\n' "$warn_count" >> "$warn_counts"
  return "$fail"
}

warn_counts="$(mktemp "${TMPDIR:-/tmp}/aic-feature-docs.XXXXXX")"
trap '_aic_parallel_stop; rm -f "$warn_counts"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
_aic_parallel_lines 8 check_feature_doc_files < <(printf '%s\n' "${files[@]}")
[[ "$_aic_parallel_rc" -eq 0 ]] || fail=1
while IFS= read -r part_count; do
  warn_count=$((warn_count + part_count))
done < "$warn_counts"

echo
if [[ "$fail" -eq 0 ]]; then
  if [[ "$warn_count" -gt 0 ]]; then
    echo "⚠️  PASS avec $warn_count warning(s)"
  else
    echo "✅ PASS"
  fi
  exit 0
else
  echo "❌ FAIL"
  exit 1
fi
