# shellcheck shell=bash
# windows.sh — Écarts de Git Bash (Windows) que les tests absorbent ; sans effet ailleurs.
#
# À charger par un test (`. "$repo_root/tests/lib/windows.sh"`).
#   on_windows                      0 sous Git Bash, MSYS2 ou Cygwin
#   jq, git                         programmes natifs : textes transmis sans réécriture, et
#                                   lignes de jq terminées par LF. Ce sont des fonctions : le
#                                   chemin du vrai programme est donné par `type -P`.
#   link_tool <programme> <dossier> [nom]
#                                   rend un programme visible dans un dossier de PATH réduit.
#                                   Un lien suffit, sauf sous Windows : un .exe y cherche ses
#                                   bibliothèques à côté du lien, d'où un petit script relais.
# Un test ne corrige ici que son propre appel : les scripts du produit gardent les leurs.

on_windows() {
  case "${OSTYPE:-}" in msys*|cygwin*) return 0 ;; esac
  return 1
}

# Mêmes fonctions que le produit, prises dans _lib.sh ; test-windows-arguments.sh les vérifie.
if on_windows; then
  eval "$(sed -n '/^_aic_conv_excl_add()/,/^}/p; /^_aic_jq_native()/,/^}/p; /^_aic_git_native()/,/^}/p' \
    "$(dirname "${BASH_SOURCE[0]}")/../../.ai/scripts/_lib.sh")"
  if command -v jq >/dev/null 2>&1; then jq() { _aic_jq_native "$@"; }; fi
  if command -v git >/dev/null 2>&1; then git() { _aic_git_native "$@"; }; fi
fi

link_tool() {
  local src="$1" dir="$2" name="${3:-${1##*/}}"
  if on_windows; then
    case "$name" in *.dll) return 0 ;; esac
    name="${name%.exe}"
    printf '#!/usr/bin/bash\nexec "%s" "$@"\n' "$src" > "$dir/$name" && chmod +x "$dir/$name"
  else
    ln -sf "$src" "$dir/$name"
  fi
}
