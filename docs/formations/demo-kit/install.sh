#!/usr/bin/env bash
# Installe le hook commit-msg du kit dans le dépôt git courant.
set -eu
cd "$(dirname "$0")"
[ -d .git ] || { echo "Lance d'abord 'git init' dans ce dossier." >&2; exit 1; }
cp hooks/commit-msg .git/hooks/commit-msg
chmod +x .git/hooks/commit-msg scripts/aic.sh
echo "Hook installé : .git/hooks/commit-msg"
