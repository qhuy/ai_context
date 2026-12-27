#!/bin/bash
# test-controles-github.sh — .ai/project/scripts/controles-github.sh, avec un faux gh : seul un passage complet et
# vert de chaque contrôle autorise la publication.

set -euo pipefail

script="$(cd "$(dirname "$0")/../.." && pwd)/.ai/project/scripts/controles-github.sh"
command -v jq >/dev/null 2>&1 || { echo "⚠ jq absent, test sauté"; exit 0; }
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "  ✗ $*" >&2; exit 1; }

mkdir "$tmp/bin" "$tmp/depot"
cat > "$tmp/bin/gh" <<'EOF'
#!/bin/bash
echo "$*" >> "$FAUX_GH.appels"
[[ -f "$FAUX_GH" ]] && cat "$FAUX_GH"
EOF
chmod +x "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH" FAUX_GH="$tmp/reponse"
cd "$tmp/depot"
git init -q; git remote add origin https://github.com/acme/outil.git
git -c user.email=t@t -c user.name=t commit -q --allow-empty -m un

p() { printf '{"name":"%s","event":"%s","status":"%s","conclusion":%s,"created_at":"%s","html_url":"u"}' "$@"; }
reponse() { local IFS=,; printf '{"workflow_runs":[%s]}' "$*" > "$FAUX_GH"; }
essai() { # <code attendu> <texte attendu> <cas>
  local rc=0; bash "$script" > "$tmp/out" 2>&1 || rc=$?
  [[ "$rc" -eq "$1" ]] && grep -qF -- "$2" "$tmp/out" || { cat "$tmp/out"; fail "$3 (code $rc)"; }
  echo "  ✓ $3"
}
a="$(p ai-context-check push completed '"success"' 1)"; b="$(p template-smoke-test push completed '"success"' 1)"
c="$(p starters-matrix workflow_dispatch completed '"success"' 1)"; d="$(p copier-floor push completed '"success"' 1)"

reponse "$a" "$b" "$c" "$d"; essai 0 "CONTROLES: ok commit=$(git rev-parse HEAD)" "quatre passages verts"
grep -qF "repos/acme/outil/actions/runs?head_sha=$(git rev-parse HEAD)" "$FAUX_GH.appels" || fail "dépôt ou commit mal demandé"
reponse "$a" "$b" "$d"; essai 1 "starters-matrix : aucun passage complet" "contrôle jamais lancé"
reponse "$a" "$b" "$d" "$(p starters-matrix pull_request completed '"success"' 2)"; essai 1 "aucun passage complet" "passage partiel d'une demande de fusion"
reponse "$a" "$b" "$d" "$(p starters-matrix workflow_dispatch completed '"success"' 2 | sed 's/^{/{"display_title":"starters-matrix (essai à vide)",/')"; essai 1 "aucun passage complet" "essai à vide"
reponse "$a" "$b" "$c" "$d" "$(p copier-floor push completed '"failure"' 2)"; essai 1 "copier-floor : failure" "dernier passage rouge"
reponse "$a" "$b" "$c" "$d" "$(p copier-floor push in_progress null 2)"; essai 1 "copier-floor : in_progress" "passage en cours"
echo '{"message":"Not Found"}' > "$FAUX_GH"; essai 2 "illisibles" "réponse inattendue"
rm "$FAUX_GH"; essai 2 "illisibles" "GitHub injoignable"
echo "✅ test-controles-github PASS"
