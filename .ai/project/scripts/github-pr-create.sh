#!/bin/bash
# github-pr-create.sh — ouverture de PR pour `delivery.pr_create_cmd` (aic-dev), dépôt GitHub qhuy/ai_context.
# Entrées (variables posées par la procédure aic-dev) : AIC_PR_BRANCH, AIC_PR_BASE, AIC_PR_TITLE, AIC_PR_BODY_FILE.
# AIC_PR_DRAFT=1 (chantier autonome) ouvre la PR en brouillon ; toute autre valeur ou absence : PR ordinaire.
# Jeton : credential helper git (host github.com) ; jamais affiché. Sortie : l'URL de la PR, code 0 ; sinon code 1.
set -euo pipefail
: "${AIC_PR_BRANCH:?}" "${AIC_PR_BASE:?}" "${AIC_PR_TITLE:?}" "${AIC_PR_BODY_FILE:?}"
token="$(printf 'protocol=https\nhost=github.com\n\n' | GIT_TERMINAL_PROMPT=0 git credential fill 2>/dev/null | sed -n 's/^password=//p' | head -1)"
[ -n "$token" ] || { echo "github-pr-create : aucun jeton GitHub dans le credential helper" >&2; exit 1; }
# Le JSON part depuis un fichier, jamais en argument : sous Windows, un argument passé à curl.exe
# est réencodé dans la page de code locale et casse l'UTF-8 (accents) ; GitHub répond alors
# « Problems parsing JSON ».
payload_file="$(mktemp "${TMPDIR:-/tmp}/github-pr-create.XXXXXX")"
trap 'rm -f "$payload_file"' EXIT
jq -n --arg t "$AIC_PR_TITLE" --arg h "$AIC_PR_BRANCH" --arg b "$AIC_PR_BASE" --rawfile body "$AIC_PR_BODY_FILE" --arg d "${AIC_PR_DRAFT:-}" '{title:$t, head:$h, base:$b, body:$body, draft:($d == "1")}' > "$payload_file"
resp="$(curl -sS -X POST -H "Authorization: Bearer $token" -H "Accept: application/vnd.github+json" \
  -H "X-GitHub-Api-Version: 2022-11-28" https://api.github.com/repos/qhuy/ai_context/pulls --data-binary @"$payload_file")"
url="$(printf '%s' "$resp" | jq -r '.html_url // empty')"
[ -n "$url" ] || { echo "github-pr-create : $(printf '%s' "$resp" | jq -r '.message // "réponse inattendue"')" >&2; exit 1; }
echo "$url"
