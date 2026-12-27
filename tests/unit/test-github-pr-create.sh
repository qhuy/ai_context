#!/bin/bash
# test-github-pr-create.sh — core/dogfood-runtime-sync : ouverture de PR du dépôt source.
#
# `.ai/project/scripts/github-pr-create.sh` (delivery.pr_create_cmd) doit :
#  1. envoyer le JSON depuis un fichier (`--data-binary @fichier`), jamais en
#     argument : sous Windows, un argument passé à curl.exe est réencodé dans la
#     page de code locale et casse l'UTF-8 (GitHub : « Problems parsing JSON ») ;
#  2. produire un JSON UTF-8 valide qui conserve titre et corps accentués ;
#  3. ouvrir en brouillon seulement avec AIC_PR_DRAFT=1 ;
#  4. supprimer son fichier temporaire, en succès comme en échec.
# curl et git sont remplacés par des doublures : aucun appel réseau.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
script="$repo_root/.ai/project/scripts/github-pr-create.sh"
fail() { echo "✗ $1"; exit 1; }
# Sous Windows (Git Bash), où la régression est apparue, aucun volet n'est sauté :
# jq, python et curl y sont requis.
windows=0
case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) windows=1 ;; esac
if ! command -v jq >/dev/null 2>&1; then
  [[ "$windows" -eq 1 ]] && fail "Windows : jq est requis"
  echo "⏭️  test-github-pr-create : jq absent"; exit 0
fi

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-pr-create.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/scratch"

# Doublure git : seul `git credential fill` est appelé. Elle lit son entrée comme le vrai :
# sinon, sur une machine chargée, l'écriture arrive après sa fin et fait échouer le script.
cat > "$tmp/bin/git" <<'EOF'
#!/bin/bash
cat >/dev/null
[[ "$1" == "credential" ]] && { printf 'protocol=https\nhost=github.com\nusername=x\npassword=jeton-de-test\n'; exit 0; }
exit 1
EOF
# Doublure curl : refuse un corps passé en argument, copie le fichier transmis,
# puis répond comme GitHub (URL) ou par une erreur selon FAKE_CURL_MODE.
cat > "$tmp/bin/curl" <<'EOF'
#!/bin/bash
data=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --data-binary|--data|-d) data="$2"; shift 2 ;;
    *) shift ;;
  esac
done
[[ "$data" == @* ]] || { echo "CORPS-EN-ARGUMENT" > "$FAKE_CURL_LOG"; printf '{"message":"Problems parsing JSON"}'; exit 0; }
cp "${data#@}" "$FAKE_CURL_CAPTURE"
printf '%s\n' "${data#@}" > "$FAKE_CURL_LOG"
if [[ "${FAKE_CURL_MODE:-ok}" == "ok" ]]; then printf '{"html_url":"https://github.com/qhuy/ai_context/pull/999"}'
else printf '{"message":"Validation Failed"}'; fi
EOF
chmod +x "$tmp/bin/git" "$tmp/bin/curl"

title="Chantier — suivi éàç"
printf 'Corps accentué : éàçœ « guillemets »\n' > "$tmp/body.md"

run() {
  # $1 : valeur d'AIC_PR_DRAFT ; $2 : mode de la doublure curl
  PATH="$tmp/bin:$PATH" TMPDIR="$tmp/scratch" FAKE_CURL_MODE="$2" \
    FAKE_CURL_CAPTURE="$tmp/payload.json" FAKE_CURL_LOG="$tmp/curl.log" \
    AIC_PR_DRAFT="$1" AIC_PR_BRANCH="aic/core-demo" AIC_PR_BASE="main" \
    AIC_PR_TITLE="$title" AIC_PR_BODY_FILE="$tmp/body.md" bash "$script"
}

# 1-3. Succès en brouillon.
rm -f "$tmp/payload.json" "$tmp/curl.log"
out="$(run 1 ok)" || fail "succès attendu, code $?"
[[ "$out" == "https://github.com/qhuy/ai_context/pull/999" ]] || fail "URL attendue, reçu « $out »"
grep -q 'CORPS-EN-ARGUMENT' "$tmp/curl.log" && fail "le JSON est passé en argument à curl"
[[ -s "$tmp/payload.json" ]] || fail "aucun fichier de JSON transmis à curl"
# Validité UTF-8 du fichier transmis : contrôle obligatoire (iconv, sinon python).
if command -v iconv >/dev/null 2>&1; then
  iconv -f UTF-8 -t UTF-8 "$tmp/payload.json" >/dev/null 2>&1 || fail "JSON transmis : UTF-8 invalide"
elif py0="$(command -v python3 || command -v python)"; then
  "$py0" -I -c 'import sys; open(sys.argv[1], "rb").read().decode("utf-8")' "$tmp/payload.json" || fail "JSON transmis : UTF-8 invalide"
else
  fail "ni iconv ni python : validité UTF-8 du JSON non vérifiable"
fi
[[ "$(jq -r '.title' < "$tmp/payload.json" | tr -d '\r')" == "$title" ]] || fail "titre accentué altéré"
grep -qF 'éàçœ « guillemets »' <(jq -r '.body' < "$tmp/payload.json") || fail "corps accentué altéré"
[[ "$(jq -r '.draft' < "$tmp/payload.json" | tr -d '\r')" == "true" ]] || fail "AIC_PR_DRAFT=1 : brouillon attendu"
[[ "$(jq -r '.head + " " + .base' < "$tmp/payload.json" | tr -d '\r')" == "aic/core-demo main" ]] || fail "branches mal transmises"
echo "  ✓ JSON envoyé depuis un fichier, UTF-8 valide, titre et corps accentués conservés, brouillon"

# 3. Sans AIC_PR_DRAFT=1 : PR ordinaire.
out="$(run "" ok)" || fail "succès attendu sans brouillon"
[[ "$(jq -r '.draft' < "$tmp/payload.json" | tr -d '\r')" == "false" ]] || fail "sans AIC_PR_DRAFT=1 : PR ordinaire attendue"
echo "  ✓ PR ordinaire sans AIC_PR_DRAFT=1"

# 4. Fichier temporaire supprimé, en succès comme en échec.
[[ -z "$(ls -A "$tmp/scratch")" ]] || fail "fichier temporaire laissé après succès : $(ls -A "$tmp/scratch")"
rc=0; run 1 erreur >/dev/null 2>"$tmp/err" || rc=$?
[[ "$rc" -eq 1 ]] || fail "réponse d'erreur : code 1 attendu, reçu $rc"
grep -q 'Validation Failed' "$tmp/err" || fail "message de GitHub non relayé"
[[ -z "$(ls -A "$tmp/scratch")" ]] || fail "fichier temporaire laissé après échec : $(ls -A "$tmp/scratch")"
echo "  ✓ fichier temporaire supprimé en succès et en échec, erreur relayée (code 1)"

# 5. Transport réel : le vrai curl (curl.exe sous Windows) envoie la requête à un
# serveur local qui décode strictement le corps en UTF-8. Seule l'adresse de
# l'API est remplacée dans une copie du script ; git reste doublé.
py="$(command -v python3 || command -v python || true)"
if [[ -z "$py" ]] || ! "$py" -c 'import http.server' >/dev/null 2>&1; then
  [[ "$windows" -eq 1 ]] && fail "Windows : python est requis pour le volet transport réel"
  echo "⏭️  transport réel ignoré (python absent)"
elif ! command -v curl >/dev/null 2>&1; then
  [[ "$windows" -eq 1 ]] && fail "Windows : curl est requis pour le volet transport réel"
  echo "⏭️  transport réel ignoré (curl absent)"
else
  real_bin="$tmp/realbin"; mkdir -p "$real_bin"; cp "$tmp/bin/git" "$real_bin/git"
  cat > "$tmp/server.py" <<'EOF'
import http.server, json, socketserver, sys
port_file, expected_title, out_file = sys.argv[1], sys.argv[2], sys.argv[3]
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        raw = self.rfile.read(int(self.headers.get('Content-Length', 0)))
        try:
            data = json.loads(raw.decode('utf-8'))
            ok = data.get('title') == expected_title and 'éàçœ' in data.get('body', '')
            verdict = 'utf8-ok' if ok else 'contenu-altere'
        except UnicodeDecodeError:
            verdict = 'utf8-invalide'
        open(out_file, 'w').write(verdict)
        self.send_response(201); self.end_headers()
        self.wfile.write(json.dumps({"html_url": "https://github.com/qhuy/ai_context/pull/998"}).encode())
    def log_message(self, *a): pass
class S(http.server.HTTPServer):
    # HTTPServer cherche le nom de la machine dans le DNS au démarrage : plus de 5 secondes
    # sur certains Mac. Ce nom ne sert pas ici.
    def server_bind(self):
        socketserver.TCPServer.server_bind(self)
        self.server_name, self.server_port = self.server_address
srv = S(('127.0.0.1', 0), H)
open(port_file, 'w').write(str(srv.server_address[1]))
srv.handle_request()
EOF
  "$py" -I "$tmp/server.py" "$tmp/port" "$title" "$tmp/verdict" &
  srv_pid=$!
  for _ in $(seq 1 300); do [[ -s "$tmp/port" ]] && break; kill -0 "$srv_pid" 2>/dev/null || break; sleep 0.1; done
  [[ -s "$tmp/port" ]] || fail "serveur local non démarré"
  port="$(tr -d '\r\n' < "$tmp/port")"
  sed "s#https://api.github.com/repos/qhuy/ai_context/pulls#http://127.0.0.1:$port/#" "$script" | tr -d '\r' > "$tmp/pr-local.sh"
  out="$(PATH="$real_bin:$PATH" TMPDIR="$tmp/scratch" AIC_PR_DRAFT=1 AIC_PR_BRANCH="aic/core-demo" \
    AIC_PR_BASE="main" AIC_PR_TITLE="$title" AIC_PR_BODY_FILE="$tmp/body.md" bash "$tmp/pr-local.sh" 2>&1)" \
    || { kill "$srv_pid" 2>/dev/null || true; fail "transport réel : échec ($out)"; }
  wait "$srv_pid" 2>/dev/null || true
  [[ "$(cat "$tmp/verdict" 2>/dev/null)" == "utf8-ok" ]] || fail "transport réel : serveur local a reçu « $(cat "$tmp/verdict" 2>/dev/null) »"
  [[ "$out" == "https://github.com/qhuy/ai_context/pull/998" ]] || fail "transport réel : URL attendue, reçu « $out »"
  [[ -z "$(ls -A "$tmp/scratch")" ]] || fail "transport réel : fichier temporaire laissé : $(ls -A "$tmp/scratch")"
  echo "  ✓ transport réel par curl : UTF-8 strict reçu par un serveur local, fichier temporaire supprimé"
fi

echo "✅ test-github-pr-create"
