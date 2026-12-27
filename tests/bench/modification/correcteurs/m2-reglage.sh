# shellcheck shell=bash
. "$(dirname "$0")/commun.sh"
p="$TMP/projet"; mkdir -p "$p/.ai" "$p/hub"; cd "$p" || exit 1
cp -R "$DEPOT/.ai/scripts" "$DEPOT/.ai/schema" .ai/
printf 'docs_root: ".docs"\nproject_id: "essai"\n' > .ai/config.yml
fiche .docs/features core lien-casse active $'external_refs:\n  knowledge: [knowledge://absent/regle-inconnue]'
git init -q .
reglage() { rm -rf .ai/project; mkdir -p .ai/project; case "$1" in illisible) mkdir .ai/project/config.yml ;; *) printf 'knowledge:\n  %s\n' "$1" > .ai/project/config.yml ;; esac; }
code() { local rc=0; env "${@:2}" bash .ai/scripts/knowledge.sh check-links --hub hub --gate || rc=$?; [[ $rc -eq $1 ]]; }
L=AI_CONTEXT_KNOWLEDGE_LINKS_STRICT=false C=AI_CONTEXT_KNOWLEDGE_COPIES_STRICT=false R=AI_CONTEXT_KNOWLEDGE_REVIEWS_STRICT=false
lisible() { reglage 'links_strict: true'; ! code 0 A=1 && reglage 'links_strict: false' && code 0 A=1 && reglage 'autre: x' && code 0 A=1; }
critere intact lisible
reglage illisible
critere demande code 1 A=1
autres() { code 1 $L $R && code 1 $L $C; }
critere semblable autres
