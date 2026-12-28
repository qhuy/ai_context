#!/bin/bash
# ci-selection.sh — Partage la suite unitaire entre les deux contrôles GitHub (quality/gate-rapide).
#
# Usage :
#   bash tests/ci-selection.sh courants             tests joués par ai-context-check
#   bash tests/ci-selection.sh longs                tests du code de départ, joués par template-smoke-test
#   bash tests/ci-selection.sh longs --base=<ref>   les mêmes, seulement si les changements depuis <ref> les
#                                                   concernent ; sinon rien
#
# Sortie : un chemin de test par ligne. Les deux parts réunies font toujours tests/unit/*.sh entier : les longs
# sont ceux du registre tests/test-modules.conf, les courants sont tous les autres. Un doute (référence inconnue,
# historique incomplet, `git diff` en échec) garde les tests longs.
# Code de sortie : 0, ou 2 si l'argument est invalide ou le registre illisible.
# Une liste vide ne se passe jamais à run-unit-tests.sh : sans argument, il joue la suite complète.

set -uo pipefail

cd "$(dirname "$0")/.." || exit 2
registry=tests/test-modules.conf
usage() { sed -n '4,9p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }

part="${1:-}"
base=""
case "$part" in courants|longs) ;; *) usage ;; esac
case "$#:${2:-}" in
  1:) ;;
  2:--base=?*) [[ "$part" == longs ]] || usage; base="${2#--base=}" ;;
  *) usage ;;
esac

# Git pour Windows peut réécrire le registre avec des fins de ligne CRLF : un nom suivi d'un retour chariot ne
# correspondrait plus à aucun fichier, et un changement du code de départ passerait inaperçu.
lignes="$(tr -d '\r' 2>/dev/null < "$registry")"
longs="$(sed -n 's/^test \(.*\)$/\1/p' <<<"$lignes")"
[[ -n "$longs" ]] || { echo "ci-selection.sh : aucun test long lu dans $registry" >&2; exit 2; }

# Vrai si un fichier dont dépendent les tests longs a changé depuis $base, ou si on ne peut pas le savoir.
# Le module « cadre-agents » (le reste du gabarit) n'est pas regardé : une règle seule ne relance pas le code de
# départ sur une demande de fusion ; la branche principale rejoue tout.
concerned() {
  local kind name path n specs=(tests/ci-selection.sh tests/run-unit-tests.sh tests/lib "$registry" .github/workflows/template-smoke-test.yml)
  while read -r kind name path; do
    [[ "$kind" == module ]] && specs+=(":(glob)$path" ":(glob)$path/**")
  done <<<"$lignes"
  while IFS= read -r n; do specs+=("tests/unit/$n.sh"); done <<<"$longs"
  git diff --quiet "$base...HEAD" -- "${specs[@]}" 2>/dev/null && return 1
  return 0
}

if [[ "$part" == longs && -n "$base" ]] && ! concerned; then exit 0; fi

for t in tests/unit/*.sh; do
  n="$(basename "$t" .sh)"
  if grep -qxF -- "$n" <<<"$longs"; then [[ "$part" == longs ]] && echo "$t"
  else [[ "$part" == courants ]] && echo "$t"; fi
done
exit 0
