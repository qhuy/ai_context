#!/bin/bash
# test-template-jinja-raw-braces.sh — core/dogfood-runtime-sync.
#
# Empêche les expansions Bash de longueur `${#var}` non protégées dans les
# fichiers Jinja. Sans bloc `{% raw %}`, Jinja peut interpréter `{#` comme début
# de commentaire et casser le rendu Copier avant les tests runtime.
#
# Prouve aussi que le code de départ est copié sans interprétation Jinja
# (core/starter-engine, GEN-4) : rendu d'un fichier d'essai plein d'accolades.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
failures="$(mktemp "${TMPDIR:-/tmp}/aic-jinja-raw.XXXXXX")"
trap 'rm -f "$failures"' EXIT

while IFS= read -r file; do
  awk -v file="$file" '
    /\{%-?[[:space:]]*raw[[:space:]]*-?%\}/ { raw = 1 }
    !raw && index($0, "${#") {
      printf "%s:%d:%s\n", file, FNR, $0
    }
    /\{%-?[[:space:]]*endraw[[:space:]]*-?%\}/ { raw = 0 }
  ' "$file" >> "$failures"
done < <(find "$repo_root/template" -type f -name "*.jinja" -print)

if [[ -s "$failures" ]]; then
  echo "FAIL: expansions Bash \${#...} non protégées par {% raw %} :" >&2
  cat "$failures" >&2
  exit 1
fi

# ─── GEN-4 (core/starter-engine) : code de départ copié octet pour octet ───
# Un fichier de code sans suffixe .jinja n'est jamais interprété par Jinja : un
# fichier d'essai plein d'accolades JSX, Go et Dart, posé dans chaque dossier de
# techno du code de départ, doit sortir identique au rendu.
if command -v copier >/dev/null 2>&1; then
  probe_tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-jinja-probe.XXXXXX")"
  trap 'rm -f "$failures"; rm -rf "$probe_tmp"' EXIT
  mkdir -p "$probe_tmp/src"
  cp "$repo_root/copier.yml" "$probe_tmp/src/copier.yml"
  cp -R "$repo_root/template" "$probe_tmp/src/template"
  probe="$probe_tmp/probe.txt"
  cat > "$probe" <<'PROBE'
// Go text/template et littéraux : {{.Name}} {{- range .Items}}{{.}}{{end -}} map[string]int{"a": 1}
// JSX : <div style={{ color: "red" }}>{items.map((i) => <li key={i}>{`${i}`}</li>)}</div> {/* note */}
// Dart : final s = '${user.name} {$count}'; Map<String, int> m = {'a': 1}; {{ value }}
// Pièges Jinja : {% if x %}{% endif %} {# commentaire #} {% raw %}{{ brut }}{% endraw %} ${#arr[@]}
PROBE
  probe_dirs=(
    "apps/{% if back_tech == 'go' %}api{% endif %}|probe.go|go|react|apps/api"
    "apps/{% if front_tech == 'react' %}web{% endif %}|probe.tsx|go|react|apps/web"
    "apps/{% if front_tech == 'flutter' %}mobile{% endif %}|probe.dart|python|flutter|apps/mobile"
  )
  for entry in "${probe_dirs[@]}"; do
    IFS='|' read -r dir name back front out <<<"$entry"
    [[ -d "$probe_tmp/src/template/$dir" ]] || { echo "FAIL: dossier de techno absent du gabarit : $dir" >&2; exit 1; }
    cp "$probe" "$probe_tmp/src/template/$dir/$name"
  done
  for combo in go:react python:flutter; do
    copier copy --defaults --trust --data project_name=probe --data back_tech="${combo%%:*}" \
      --data front_tech="${combo#*:}" --data starter_code=true "$probe_tmp/src" "$probe_tmp/out-${combo/:/-}" \
      >"$probe_tmp/${combo/:/-}.log" 2>&1 || { sed -n '1,30p' "$probe_tmp/${combo/:/-}.log" >&2; echo "FAIL: rendu $combo" >&2; exit 1; }
  done
  for entry in "${probe_dirs[@]}"; do
    IFS='|' read -r dir name back front out <<<"$entry"
    cmp -s "$probe" "$probe_tmp/out-$back-$front/$out/$name" \
      || { echo "FAIL: $out/$name n'est pas copié octet pour octet (accolades interprétées)" >&2; exit 1; }
  done
  echo "  ✓ GEN-4 : accolades JSX, Go et Dart copiées octet pour octet dans apps/api, apps/web, apps/mobile"
else
  echo "  ⏭️  GEN-4 : rendu sauté (copier absent)"
fi

echo "test-template-jinja-raw-braces PASS"
