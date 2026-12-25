#!/bin/bash
# test-alleger-journaux.sh — alleger-journaux.py ne retire que les preuves de
# relecture anciennes, non citées et sans `kind:`, et les entrées « — auto » des
# journaux que personne n'a complétées ; sans --appliquer, rien n'est modifié.

set -euo pipefail

script="$(cd "$(dirname "$0")/../.." && pwd)/.ai/project/scripts/alleger-journaux.py"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "✗ $*" >&2; exit 1; }

cd "$tmp"
git init -q .
review=.docs/features/back/facture/review
journal=.docs/features/back/facture.worklog.md
mkdir -p "$review" .docs/features/back/seule/review
recent="$(date +%Y-%m-%d)"
for name in 2020-01-01-aaaaaaaa 2020-01-01-bbbbbbbb 2020-01-01-cccccccc "$recent-dddddddd"; do
  printf -- '---\nsource: session\nverdict: go\n---\nTexte.\n' > "$review/$name.md"
done
printf -- '---\nkind: business-review\n---\nTexte.\n' > "$review/2020-01-01-eeeeeeee.md"
printf 'Texte.\n' > .docs/features/back/seule/review/2020-01-01-relecture.md
printf 'Décision : voir la relecture `bbbbbbbb`.\n' > .docs/features/back/facture.md
printf '# Journal\n\nVoir 2020-01-01-aaaaaaaa.md.\n\n## 2020-01-01 10:00 — auto\n- Fichiers modifiés :\n  - src/a.cs\n\n## 2020-01-02 — décision\n- gardée\n\n## 2020-01-03 10:00 — auto\n- Fichiers modifiés :\n  - src/b.cs\n\n### Ronde\n- écrit à la main\n\n## 2020-01-04 10:00 — auto\n- Fichiers modifiés :\n  - src/c.cs\n- 2020-01-05 — écrit à la main\n\n## 2020-01-06 10:00 — auto\n- Bascule phase : spec → implement\n- Fichiers modifiés :\n  - src/d.cs\n' > "$journal"
printf 'Voir 2020-01-01-cccccccc.md\n' > README.md
git add -A

before="$(find .docs -type f -exec cksum {} + | sort)"
python3 "$script" > annonce
grep -qF 'retirées : 2 sur 6' annonce || fail "annonce inattendue : $(cat annonce)"
[ "$before" = "$(find .docs -type f -exec cksum {} + | sort)" ] || fail "l'annonce a modifié des fichiers"

python3 "$script" --appliquer > /dev/null
[ ! -e "$review/2020-01-01-aaaaaaaa.md" ] || fail "preuve ancienne citée par le seul journal gardée"
[ ! -e .docs/features/back/seule ] || [ ! -e .docs/features/back/seule/review ] || fail "dossier vide gardé"
for name in 2020-01-01-bbbbbbbb 2020-01-01-cccccccc 2020-01-01-eeeeeeee "$recent-dddddddd"; do
  [ -e "$review/$name.md" ] || fail "preuve $name retirée à tort"
done
expected="$(printf '# Journal\n\nVoir 2020-01-01-aaaaaaaa.md.\n\n## 2020-01-02 — décision\n- gardée\n\n## 2020-01-03 10:00 — auto\n- Fichiers modifiés :\n  - src/b.cs\n\n### Ronde\n- écrit à la main\n\n## 2020-01-04 10:00 — auto\n- Fichiers modifiés :\n  - src/c.cs\n- 2020-01-05 — écrit à la main')"
[ "$(cat "$journal")" = "$expected" ] || fail "journal inattendu : $(cat "$journal")"

echo "✅ test-alleger-journaux PASS"
