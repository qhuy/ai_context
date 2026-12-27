# shellcheck shell=bash
. "$(dirname "$0")/commun.sh"
p="$TMP/projet"; mkdir -p "$p/.ai/scripts" "$p/.githooks"; cd "$p" || exit 1
cp "$DEPOT"/.ai/scripts/{doctor,_vcs,_lib}.sh .ai/scripts/
printf '#!/bin/bash\nexit 0\n' | tee .ai/scripts/check-shims.sh > .ai/scripts/check-features.sh
echo '# index' > .ai/index.md; echo '# reminder' > .ai/reminder.md; echo '# doc' > .githooks/README.md
for h in commit-msg post-checkout post-commit pre-commit pre-push; do printf '#!/bin/sh\nexit 0\n' > ".githooks/$h"; done
chmod +x .githooks/*; chmod -x .githooks/README.md
git init -q .; git config core.hooksPath .githooks
strict() { bash .ai/scripts/doctor.sh --strict > "$TMP/sortie" 2>&1; }
signale() { # <hook> : non exécutable, il est nommé et --strict échoue
  chmod -x ".githooks/$1"; strict; local rc=$?; chmod +x ".githooks/$1"
  [[ $rc -eq 1 ]] && grep -q "✗.*$1" "$TMP/sortie"
}
critere demande signale pre-push
critere semblable signale post-commit
critere intact strict
