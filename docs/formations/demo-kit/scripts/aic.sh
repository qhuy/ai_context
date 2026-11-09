#!/usr/bin/env bash
# aic.sh — mini outil du kit de démonstration (status, document-feature, check-freshness).
# Dépendances : bash, awk, sed, grep, git. Ni jq ni yq.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FEATURES_DIR="$ROOT/.docs/features"

# Liste les fiches (hors worklogs).
list_cards() {
  find "$FEATURES_DIR" -name '*.md' ! -name '*.worklog.md' 2>/dev/null | sort
}

# Valeur d'une clé simple du frontmatter (au premier niveau, ou indentée d'un cran pour progress).
fm_value() { # fm_value <fiche> <clé>
  awk -v key="$2" '
    /^---[[:space:]]*$/ { n++; next }
    n == 1 {
      line = $0
      sub(/^[[:space:]]+/, "", line)
      if (index(line, key ":") == 1) {
        sub(/^[^:]*:[[:space:]]*/, "", line)
        print line
        exit
      }
    }
  ' "$1"
}

# Chemins listés sous touches: (un par ligne).
fm_touches() { # fm_touches <fiche>
  awk '
    /^---[[:space:]]*$/ { n++; next }
    n == 1 {
      if ($0 ~ /^touches:/) { in_t = 1; next }
      if (in_t && $0 ~ /^[[:space:]]*-[[:space:]]+/) {
        sub(/^[[:space:]]*-[[:space:]]+/, "")
        print
        next
      }
      if (in_t) in_t = 0
    }
  ' "$1"
}

# Vrai si la fiche couvre le chemin : égalité exacte ou préfixe de dossier (entrée finissant par /).
card_covers() { # card_covers <fiche> <chemin>
  local t
  while IFS= read -r t; do
    [ -z "$t" ] && continue
    if [ "$t" = "$2" ]; then return 0; fi
    case "$t" in
      */) case "$2" in "$t"*) return 0 ;; esac ;;
    esac
  done < <(fm_touches "$1")
  return 1
}

cmd_status() {
  printf '%-18s %-9s %-16s %s\n' "FICHE" "STATUT" "PHASE" "STEP / REPRISE"
  local c
  while IFS= read -r c; do
    [ -z "$c" ] && continue
    printf '%-18s %-9s %-16s %s\n' \
      "$(fm_value "$c" id)" "$(fm_value "$c" status)" "$(fm_value "$c" phase)" \
      "$(fm_value "$c" step) -> $(fm_value "$c" resume_hint)"
  done < <(list_cards)
}

cmd_document_feature() {
  local path="${1:-}" c found=0
  if [ -z "$path" ]; then echo "usage: aic.sh document-feature <chemin>" >&2; return 2; fi
  while IFS= read -r c; do
    [ -z "$c" ] && continue
    if card_covers "$c" "$path"; then
      found=1
      echo "== Fiche couvrante : ${c#$ROOT/}"
      cat "$c"
      echo
    fi
  done < <(list_cards)
  if [ "$found" -eq 0 ]; then
    echo "Aucune fiche ne couvre $path. Pour un feat:, crée d'abord la fiche sous .docs/features/."
  fi
}

cmd_check_freshness() {
  local staged f c wl bad=0
  staged="$(cd "$ROOT" && git diff --cached --name-only)"
  [ -z "$staged" ] && { echo "Rien dans l'index, rien à vérifier."; return 0; }
  while IFS= read -r c; do
    [ -z "$c" ] && continue
    wl="${c%.md}.worklog.md"
    rel_c="${c#$ROOT/}"; rel_w="${wl#$ROOT/}"
    # La fiche ou son worklog est-il staged ?
    if printf '%s\n' "$staged" | grep -qxF -e "$rel_c" -e "$rel_w"; then continue; fi
    while IFS= read -r f; do
      [ -z "$f" ] && continue
      if card_covers "$c" "$f"; then
        echo "REFUSÉ : $f est couvert par la fiche $rel_c, mais ni la fiche ni son worklog ne sont dans le commit."
        echo "  -> ajoute une entrée datée dans $rel_w puis fais 'git add $rel_w'."
        bad=1
      fi
    done <<EOT
$staged
EOT
  done < <(list_cards)
  return "$bad"
}

case "${1:-}" in
  status) cmd_status ;;
  document-feature) shift; cmd_document_feature "$@" ;;
  check-freshness) cmd_check_freshness ;;
  *) echo "usage: aic.sh {status | document-feature <chemin> | check-freshness}" >&2; exit 2 ;;
esac
