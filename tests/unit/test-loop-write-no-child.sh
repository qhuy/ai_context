#!/bin/bash
# test-loop-write-no-child.sh — core/feature-index-cache (boucles qui écrivent).
#
# Avec Bash 3.2 (celui de macOS), une boucle du shell qui écrit dans un tube
# pendant que son propre processus enfant se termine voit son écriture refusée
# (« printf: write error: Interrupted system call ») : la ligne est perdue,
# souvent sans message. L'enfant typique est la substitution de processus qui
# nourrit la boucle (`done < <(commande)`). Seules les lignes de 512 octets au
# plus sont touchées : une ligne plus longue s'écrit en plusieurs morceaux et le
# shell reprend l'écriture.
#
# 1. Comportement : un lecteur lent, un producteur qui finit pendant que la
#    boucle attend ; toutes les lignes doivent arriver (rouge avant la
#    conversion : 136 chemins sur 250, 158 fiches sur 250, code 1).
# 2. Garde : dans les scripts du runtime et du modèle, aucune boucle close par
#    `done < <(…)` n'écrit elle-même (printf ou echo) vers la sortie standard.
#    Formes sûres : la commande en amont d'un tube (`commande | while …`), ou
#    toute l'entrée lue dans un tableau avant d'écrire. Hors du champ de la garde :
#    une écriture faite par une fonction appelée dans la boucle (à juger à la
#    lecture), une écriture vers un fichier ou vers la sortie d'erreur.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-loop-write.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $1"; exit 1; }

# ─── 1. Comportement ───
if command -v git >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
  # Cale qui lance le vrai programme puis attend avant de finir ; cale qui attend
  # avant de lire. Plus de 64 Ko de lignes de moins de 512 octets remplissent le
  # tube : l'écrivain attend, et le producteur finit pendant cette attente.
  slow() { printf '#!/bin/sh\n"%s" "$@"\nrc=$?\nsleep 0.5\nexit $rc\n' "$(type -P "$1")" > "$2/$1"; chmod +x "$2/$1"; }
  late() { printf '#!/bin/sh\nsleep 1\nexec "%s" "$@"\n' "$(type -P "$1")" > "$2/$1"; chmod +x "$2/$1"; }
  # Windows refuse un chemin de plus de 260 caractères : noms plus courts, plus nombreux.
  long="$(printf 'x%.0s' {1..240})"; count=250
  if on_windows; then long="${long:0:60}"; count=700; fi

  mkdir -p "$tmp/r/$long" "$tmp/b1" "$tmp/solo"
  (cd "$tmp/r" && git init -q && for ((i = 1001; i <= 1000 + count; i++)); do : > "$long/$long$i"; done)
  slow git "$tmp/b1"; late sort "$tmp/b1"
  cp "$repo_root/.ai/scripts/_lib.sh" "$tmp/solo/"
  for lib_dir in "$repo_root/.ai/scripts" "$tmp/solo"; do
    rc=0
    n="$(cd "$tmp/r" && PATH="$tmp/b1:$PATH" bash -c 'set -euo pipefail; . "$1/_lib.sh"; vcs_pending_paths | wc -l | tr -d " "' _ "$lib_dir" 2>"$tmp/e1")" || rc=$?
    [[ "$rc" -eq 0 && "$n" == "$count" && ! -s "$tmp/e1" ]] \
      || fail "vcs_pending_paths (${lib_dir##*/}), lecteur lent : code $rc, $n chemins sur $count : $(cut -c1-200 "$tmp/e1" | head -n 2)"
  done
  echo "  ✓ vcs_pending_paths (_vcs.sh et copie de secours de _lib.sh), lecteur lent : $count chemins"

  mkdir -p "$tmp/b2"
  slow jq "$tmp/b2"; late awk "$tmp/b2"
  jq -n --arg l "$(printf 'x%.0s' {1..200})" '{features: [range(101;351) | {scope: "core", id: ($l + tostring), path: ("f/" + $l + tostring), touches_shared: ["src/a.sh"]}]}' > "$tmp/index.json"
  rc=0
  n="$(PATH="$tmp/b2:$PATH" bash -c 'set -euo pipefail; . "$1/_lib.sh"; features_matching_shared_path "$2" src/a.sh | wc -l | tr -d " "' _ "$repo_root/.ai/scripts" "$tmp/index.json" 2>"$tmp/e2")" || rc=$?
  [[ "$rc" -eq 0 && "$n" == 250 && ! -s "$tmp/e2" ]] \
    || fail "features_matching_shared_path, lecteur lent : code $rc, $n fiches sur 250 : $(cut -c1-200 "$tmp/e2" | head -n 2)"
  echo "  ✓ features_matching_shared_path, lecteur lent : 250 fiches"
else
  echo "  (git ou jq absent : comportement non vérifié)"
fi

# ─── 2. Garde ───
# Une ligne « fichier:fonction » par boucle fautive. Commentaires et contenu des
# chaînes ignorés ; écriture exclue si elle part dans un tube, une substitution, un
# fichier, /dev/null, la sortie d'erreur, ou un bloc « { … } > fichier ».
# shellcheck disable=SC2016 # programme awk
guard_awk='
function strip(s) { sub(/[[:space:]]#.*$/, "", s); if (s ~ /^[[:space:]]*#/) s = ""; return s }
function unquote(s) { gsub(/'"'"'[^'"'"']*'"'"'/, "", s); gsub(/"([^"\\]|\\.)*"/, "\"\"", s); return s }
function count(s, re,   n) { n = 0; while (match(s, re)) { n++; s = substr(s, RSTART + RLENGTH) } return n }
function to_file(k,   m, d, t) {
  d = 0
  for (m = k + 1; m <= NR; m++) {
    t = code[m]
    if (t ~ /^[[:space:]]*\{[[:space:]]*$/) { d++; continue }
    if (t ~ /^[[:space:]]*\}/) {
      if (d > 0) { d--; continue }
      return (t ~ /^[[:space:]]*\}[[:space:]]*>>?[[:space:]]*[^&[:space:]]/)
    }
  }
  return 0
}
{
  code[NR] = unquote(strip($0))
  if ($0 ~ /^[[:space:]]*(function[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\(\)/) {
    f = $0; sub(/^[[:space:]]*(function[[:space:]]+)?/, "", f); sub(/[[:space:]]*\(.*/, "", f); fn = f
  } else if ($0 ~ /^\}/) fn = ""
  func_at[NR] = (fn == "" ? "(script)" : fn)
}
END {
  for (i = 1; i <= NR; i++) {
    if (code[i] !~ /(^|[;[:space:]])done[[:space:]]*<[[:space:]]*<\(/) continue
    if (code[i] ~ /\)[[:space:]]*>>?[[:space:]]*[^&[:space:]|]+[[:space:]]*$/) continue
    depth = 0
    for (j = i; j >= 1; j--) {
      depth += count(code[j], "(^|[;[:space:]])done([;[:space:]]|$)")
      depth -= count(code[j], "(^|[;[:space:]])do([[:space:]]|$)")
      if (depth <= 0) break
    }
    for (k = j; k <= i; k++) {
      s = code[k]
      if (k == i) sub(/done[[:space:]]*<[[:space:]]*<\(.*/, "done", s)
      for (m = k; s ~ /\\$/ && m < i; ) { m++; s = s " " code[m] }
      if (s !~ /(^|[;&|{(!][[:space:]]*|^[[:space:]]*|[[:space:]])(printf|echo)([[:space:]]|;|$)/) continue
      if (s ~ /printf[[:space:]]+-v[[:space:]]/) continue
      if (s ~ /[$<]\([^)]*(printf|echo)/) continue
      if (s ~ /(printf|echo)[^|;]*\|[^|]/) continue
      if (s ~ /(printf|echo)[^;|]*(>&2|>[[:space:]]*\/dev\/null|>>?[[:space:]]*[^&[:space:]])/) continue
      if (to_file(k)) continue
      print REL ":" func_at[j]
      break
    }
  }
}'

# Exceptions nommées et comptées (une ligne par boucle). report_build écrit un seul
# message de refus puis rend 4, et ses deux appelants (dev report, dev finish)
# envoient sa sortie standard dans un fichier : une écriture dans un fichier
# ordinaire n'attend jamais, elle ne peut donc pas être interrompue.
expected_exceptions='.ai/scripts/dev-batch.sh:report_build
template/.ai/scripts/dev-batch.sh.jinja:report_build'

found=""
for f in "$repo_root"/.ai/scripts/*.sh "$repo_root"/template/.ai/scripts/*.jinja; do
  [[ -f "$f" ]] || continue
  found+="$(awk -v REL="${f#"$repo_root"/}" "$guard_awk" "$f")"$'\n'
done
found="$(printf '%s' "$found" | LC_ALL=C sort | sed '/^$/d')"
expected="$(printf '%s\n' "$expected_exceptions" | LC_ALL=C sort)"
if [[ "$found" != "$expected" ]]; then
  diff <(printf '%s\n' "$expected") <(printf '%s\n' "$found") | sed -n '1,40p' || true
  fail "boucle close par « done < <(…) » qui écrit elle-même (« > » : nouvelle ; « < » : exception disparue, à retirer de la liste) ; lire toute l'entrée dans un tableau avant d'écrire, ou mettre la commande en amont d'un tube"
fi
echo "  ✓ garde : aucune boucle écrivante nourrie par une substitution de processus, hors $(printf '%s\n' "$expected" | grep -c .) exceptions nommées"

echo "✅ test-loop-write-no-child PASS"
