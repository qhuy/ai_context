#!/bin/bash
# essai.sh — essayer un changement pour de vrai, et garder la trace qu'il l'a été.
#
# Le projet déclare comment lancer son produit : quality.try_cmd dans .ai/project/config.yml
# (par exemple `bin/caisse` ou `npm run preview --`). Ensuite :
#
#   bash .ai/scripts/aic.sh essai [arguments…]       lance la commande déclarée avec ces arguments
#   bash .ai/scripts/aic.sh essai --non "<raison>"   le changement n'a pas pu être essayé, et pourquoi
#   bash .ai/scripts/essai.sh --fin-de-tour          affiche la demande d'essai, une fois par contenu (hook)
#
# La trace vaut pour le contenu du dépôt hors documentation et tests, commits compris : changer le code la périme. Elle
# prouve qu'une commande a tourné sur ce code, pas que l'essai était bon. Elle vit dans le dossier Git.
# Un essai peut écrire dans le dépôt : le contenu d'avant et celui d'après sont tous deux tenus pour essayés.
#
# Codes : celui de la commande essayée ; 0 pour --non et --fin-de-tour ; 2 usage, réglage absent ou hors Git.
# AIC_TRY_GATE=off coupe la demande de fin de tour. Git seulement : muet sous TFVC.

set -uo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh"

refuse() { echo "essai : $1" >&2; exit 2; }

mode=lancer
case "${1:-}" in
  --non) mode=non; reason="${2:-}"; [[ $# -eq 2 && -n "${reason//[[:space:]]/}" ]] || refuse "usage : essai --non \"<raison>\"" ;;
  --fin-de-tour) mode=signaler ;;
esac

if [[ "$mode" == signaler ]]; then
  case "${AIC_TRY_GATE:-on}" in off|0|false|no) exit 0 ;; esac
fi
if [[ "$(vcs_provider)" != git ]]; then
  [[ "$mode" != signaler ]] || exit 0
  refuse "la trace d'un essai demande Git ; lancer la commande à la main et dire le résultat"
fi
cd "$(vcs_root)" || exit 2
if ! cmd="$(project_config_scalar quality try_cmd AI_CONTEXT_TRY_CMD)"; then
  [[ "$mode" != signaler ]] || { echo "⚠️ Essai réel non contrôlé : quality.try_cmd est illisible."; exit 0; }
  refuse "quality.try_cmd est illisible"
fi
if [[ -z "$cmd" ]]; then
  [[ "$mode" != signaler ]] || exit 0
  refuse "quality.try_cmd n'est pas déclaré dans .ai/project/config.yml"
fi

current_key() { local tree; tree="$(content_tree)" && [[ -n "$tree" ]] && content_key "$tree" sans-tests; }
memory="$(git rev-parse --git-path aic-essais)"
# Une ligne par contenu : empreinte, état (essaye, non-essaye, demande), code ou raison. Les 50 dernières suffisent.
remember() {
  local kept
  kept="$(tail -n 49 "$memory" 2>/dev/null)"
  { [[ -z "$kept" ]] || printf '%s\n' "$kept"; printf '%s\t%s\t%s\n' "$1" "$2" "${3//[$'\t\r\n']/ }"; } > "$memory.$$" \
    && mv -f "$memory.$$" "$memory"
}

key="$(current_key)" || key=""
if [[ -z "$key" ]]; then
  [[ "$mode" != signaler ]] || { echo "⚠️ Essai réel non contrôlé : le contenu courant n'a pas pu être lu."; exit 0; }
  refuse "le contenu courant n'a pas pu être lu"
fi

case "$mode" in
  non)
    remember "$key" non-essaye "$reason" || refuse "trace non écrite"
    echo "⚠️ Non essayé : $reason. À redire dans la réponse."
    ;;
  signaler)
    [[ "$(content_base_key sans-tests)" != "$key" ]] || exit 0
    ! grep -q "^$key"$'\t' "$memory" 2>/dev/null || exit 0
    remember "$key" demande "" 2>/dev/null || true
    echo "⚠️ Changement non essayé pour de vrai. L'essayer : bash .ai/scripts/aic.sh essai <arguments> (lance : $cmd). Impossible : bash .ai/scripts/aic.sh essai --non \"<raison>\", et le dire dans la réponse."
    ;;
  lancer)
    rc=0
    bash -c "$cmd \"\$@\"" essai "$@" || rc=$?
    remember "$key" essaye "$rc" || refuse "trace non écrite"
    after="$(current_key)" || after=""
    [[ -z "$after" || "$after" == "$key" ]] || remember "$after" essaye "$rc" || true
    exit "$rc"
    ;;
esac
