# shellcheck shell=bash
. "$(dirname "$0")/commun.sh"
p="$TMP/projet"; mkdir -p "$p/.ai"; cd "$p" || exit 1
cp -R "$DEPOT/.ai/scripts" "$DEPOT/.ai/schema" .ai/
printf 'docs_root: ".docs"\nproject_id: "essai"\n' > .ai/config.yml
remplir() {
  fiche "$1" core zebre active; fiche "$1" back alpha active; fiche "$1" back finie done; fiche "$1" back brouillon draft
  fiche "$1" back tenue active; echo '# journal' > "$1/back/tenue.worklog.md"
  echo '# Domaine' > "$1/back/index.md"
}
remplir .docs/features; git init -q .
attendu=$'back/alpha\ncore/zebre'
juste() { [[ "$(bash .ai/scripts/fiches-sans-journal.sh 2>/dev/null)" == "$attendu" ]]; }
critere demande juste
# Racine documentaire déplacée : seul un script qui réutilise les chemins communs la suit.
mv .docs documentation; sed -i 's/docs_root: ".docs"/docs_root: "documentation"/' .ai/config.yml
export AI_CONTEXT_DOCS_ROOT=documentation
critere reutilise juste
