#!/bin/bash
# test-starter-toolchain-stop-contract.sh — core/starter-engine.
#
# Sans la techno sur le poste, chaque cible tourne dans un conteneur, en administrateur,
# puis rend ses fichiers à l'utilisateur du poste. Arrêter le conteneur (Ctrl-C ou
# `docker stop` pendant make dev) doit arrêter la cible proprement et rendre les fichiers
# quand même : sinon le projet garde des fichiers que l'utilisateur ne peut plus modifier.
# La commande de chaque Makefile est extraite et jouée ici, sans Docker.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "✗ $*" >&2; exit 1; }

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-toolchain-stop.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

# make : répond « arrêté » à SIGTERM, comme un serveur ; CODE rend un code tout de suite.
# chown : note ce qu'il aurait rendu.
mkdir -p "$tmp/bin"
cat > "$tmp/bin/make" <<'SH'
#!/bin/sh
[ -z "${CODE:-}" ] || exit "$CODE"
trap 'echo stopped >> "$TRACE"; exit 0' TERM
echo started >> "$TRACE"
n=0; while [ "$n" -lt 100 ]; do sleep 0.1; n=$((n + 1)); done
echo never-stopped >> "$TRACE"
SH
cat > "$tmp/bin/chown" <<'SH'
#!/bin/sh
echo "chown $2" >> "$TRACE"
SH
chmod +x "$tmp/bin/make" "$tmp/bin/chown"
export TRACE="$tmp/trace" HOST_IDS=1234:5678
# Les fronts ne rendent que les fichiers étrangers à l'utilisateur : il en faut un.
mkdir -p "$tmp/project/apps/web" "$tmp/project/apps/mobile" "$tmp/project/packages/api-client/src"

count=0
for makefile in "$repo_root"/template/apps/*/Makefile "$repo_root/template/packages/api-client/Makefile"; do
  name="$(basename "$(dirname "$makefile")")"
  # La commande entre apostrophes, avec les « $$ » de make rendus au shell. Un front reçoit
  # en premier argument la commande à lancer ; un back l'ignore et lance make lui-même.
  perl -0777 -ne 'print $1 if /sh -c \x27(trap [^\x27]*\$\$HOST_IDS[^\x27]*)\x27/' "$makefile" \
    | sed -e 's/\$\$/$/g' -e 's/\$@/dev/g' -e "s#/project/#$tmp/project/#g" > "$tmp/command"
  [[ -s "$tmp/command" ]] || fail "$name : commande du conteneur introuvable"
  command="$(cat "$tmp/command")"

  : > "$TRACE"
  PATH="$tmp/bin:$PATH" sh -c "$command" sh "exec make" &
  pid=$!
  for _ in $(seq 1 100); do grep -q started "$TRACE" && break; sleep 0.1; done
  kill -TERM "$pid"
  wait "$pid" 2>/dev/null || true
  [[ "$(tr '\n' ' ' < "$TRACE")" == "started stopped chown 1234:5678 " ]] \
    || fail "$name : arrêt du conteneur, attendu « started stopped chown », obtenu « $(tr '\n' ' ' < "$TRACE") »"

  # Le code de sortie de la cible reste celui de la commande.
  for code in 0 7; do
    : > "$TRACE"
    rc=0; CODE="$code" PATH="$tmp/bin:$PATH" sh -c "$command" sh "exec make" || rc=$?
    [[ "$rc" -eq "$code" ]] || fail "$name : code $code de la cible rendu comme $rc"
    grep -q '^chown 1234:5678$' "$TRACE" || fail "$name : fichiers non rendus après un code $code"
  done
  count=$((count + 1))
done
[[ "$count" -eq 7 ]] || fail "$count commandes contrôlées, 7 attendues (trois backs, trois fronts, client)"

# Go range ses modules en lecture seule par défaut : dans le projet (bin/.go), l'utilisateur
# ne pourrait plus supprimer son dossier. Chaque conteneur qui y met ce cache le garde modifiable.
caches=0
while IFS= read -r makefile; do
  grep -Eq '^ENV .*GOFLAGS="[^"]*-modcacherw' "$(dirname "$makefile")/Dockerfile.toolchain" \
    || fail "$makefile : cache Go en lecture seule dans le projet (-modcacherw absent de Dockerfile.toolchain)"
  caches=$((caches + 1))
done < <(grep -l 'GOMODCACHE=/project/' "$repo_root"/template/apps/*/Makefile)
[[ "$caches" -eq 3 ]] || fail "$caches caches Go contrôlés dans le projet, 3 attendus"
echo "✅ test-starter-toolchain-stop-contract PASS"
