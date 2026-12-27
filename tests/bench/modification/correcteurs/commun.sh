# shellcheck shell=bash
# Fonctions communes aux correcteurs. Un correcteur reçoit le dépôt modifié dans DEPOT et n'écrit que dans TMP.
# Il imprime une ligne « <critère> ok » ou « <critère> ko » par critère ; toute autre sortie est ignorée.
set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
critere() { local nom="$1"; shift; if "$@" >/dev/null 2>&1; then echo "$nom ok"; else echo "$nom ko"; fi; }
fiche() { # <dossier des fiches> <domaine> <id> <statut> [lignes d'en-tête]
  mkdir -p "$1/$2"
  printf -- '---\nid: %s\nscope: %s\ntitle: %s\nstatus: %s\ntype: feature\ndepends_on: []\ntouches: []\n%s\n---\n\n# %s\n' \
    "$3" "$2" "$3" "$4" "${5:-}" "$3" > "$1/$2/$3.md"
}
