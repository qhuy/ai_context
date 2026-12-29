#!/bin/bash
# test-controles-par-parts.sh — les contrôles découpés en parts lancées ensemble
# (_aic_parallel_lines) rendent la même chose qu'en une seule part.
#
# Couvre :
#   1. _aic_parallel_lines : ordre et contenu des deux flux, code d'une part en échec, arrêt
#      imprévu sous `set -e`, liste vide, dossier temporaire retiré, parts arrêtées ;
#   2. check-features.sh : maillage sain puis fautif, mêmes sorties et même code avec 1 ou 5
#      parts ; nombre de programmes lancés par fiche borné ;
#   3. build-feature-index.sh sans yq : même index et mêmes avertissements ;
#   4. check-feature-docs.sh : mêmes sorties, nombre d'avertissements compris ; programmes bornés,
#      comme pour migrate-okf-indexes.sh, qui lit l'en-tête des fiches en bash ;
#   5. knowledge check-links --copies --reviews : même sortie, et mêmes copies que
#      `knowledge copies` lancé seul (qui n'utilise pas le texte réuni des fiches).

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-parts.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "✗ $*" >&2; exit 1; }
export AI_CONTEXT_VCS_PROVIDER=none
mkdir "$tmp/t"
export TMPDIR="$tmp/t"

# ─── 1. Le découpage lui-même ───
cat > "$tmp/lib.sh" <<'SH'
set -euo pipefail
. "$1/.ai/scripts/_lib.sh"
part() { local l; while IFS= read -r l; do echo "o$l $1"; echo "e$l" >&2; done; }
part_ko() { local l; while IFS= read -r l; do [[ "$l" != 7 ]] || return 3; echo "$l"; done; }
part_stop() { local l; while IFS= read -r l; do [[ "$l" != 7 ]] || false; echo "$l"; done; }
case "$2" in
  ordre) _aic_parallel_lines 1 part "a b" < <(seq 1 23); echo "rc=$_aic_parallel_rc" ;;
  ko) _aic_parallel_lines 1 part_ko < <(seq 1 23) >/dev/null; echo "rc=$_aic_parallel_rc" ;;
  arret) _aic_parallel_lines 1 part_stop < <(seq 1 23) >/dev/null; echo "rc=$_aic_parallel_rc" ;;
  vide) _aic_parallel_lines 1 part x </dev/null; echo "rc=$_aic_parallel_rc" ;;
  jobs) _aic_jobs_to n; echo "$n" ;;
  long) part_long() { cat >/dev/null; echo "$BASHPID" >> "$pids"; exec sleep 60; }
        pids="$3"; trap '_aic_parallel_stop; exit 143' TERM
        _aic_parallel_lines 1 part_long < <(seq 1 4) ;;
esac
SH
{ for i in $(seq 1 23); do echo "o$i a b"; done; echo "rc=0"; } > "$tmp/attendu"
seq 1 23 | sed 's/^/e/' > "$tmp/attendu.err"
for j in 1 2 5 40; do
  AI_CONTEXT_JOBS=$j bash "$tmp/lib.sh" "$repo_root" ordre > "$tmp/o" 2> "$tmp/e"
  cmp -s "$tmp/o" "$tmp/attendu" || fail "ordre de la sortie avec $j parts"
  cmp -s "$tmp/e" "$tmp/attendu.err" || fail "ordre des messages avec $j parts"
  [[ "$(AI_CONTEXT_JOBS=$j bash "$tmp/lib.sh" "$repo_root" ko)" == "rc=3" ]] || fail "code d'une part en échec perdu ($j parts)"
  [[ "$(AI_CONTEXT_JOBS=$j bash "$tmp/lib.sh" "$repo_root" arret)" == "rc=1" ]] || fail "arrêt imprévu d'une part non vu ($j parts)"
done
[[ "$(bash "$tmp/lib.sh" "$repo_root" vide)" == "rc=0" ]] || fail "liste vide"
[[ "$(AI_CONTEXT_JOBS=zz NUMBER_OF_PROCESSORS=32 bash "$tmp/lib.sh" "$repo_root" jobs)" == 8 ]] || fail "plafond de 8 parts"
[[ "$(AI_CONTEXT_JOBS=12 bash "$tmp/lib.sh" "$repo_root" jobs)" == 12 ]] || fail "AI_CONTEXT_JOBS ignoré"
if [[ "${BASH_VERSINFO[0]}" -ge 4 ]]; then
  : > "$tmp/pids"
  AI_CONTEXT_JOBS=4 "$BASH" "$tmp/lib.sh" "$repo_root" long "$tmp/pids" & main=$!
  for _ in $(seq 1 100); do [[ "$(grep -c . "$tmp/pids")" -ge 4 ]] && break; sleep 0.1; done
  kill -TERM "$main"
  wait "$main" && fail "interruption sans code d'erreur" || true
  sleep 0.3
  while read -r pid; do
    kill -0 "$pid" 2>/dev/null && fail "part encore active après l'interruption"
  done < "$tmp/pids"
fi
[[ -z "$(ls -A "$TMPDIR")" ]] || fail "dossier temporaire laissé : $(ls -A "$TMPDIR")"

# ─── Dépôt d'essai ───
r="$tmp/repo"
mkdir -p "$r/.docs/features/core" "$r/src"
cp -R "$repo_root/.ai" "$r/.ai"
rm -rf "$r/.ai/.feature-index"* "$r/.ai/project" "$r/.ai/neighbors.local"
printf 'docs_root: ".docs"\nproject_id: "parts"\n' > "$r/.ai/config.yml"
: > "$r/src/a.ts"
for i in $(seq 1 45); do
  type=feature; extra=""
  if [[ $((i % 5)) -eq 0 ]]; then
    type=reference; extra=$'accuracy: to_validate\ncopy_terms:\n  - Terme-Unique-'"$i"$'\n  - phrase coupée '"$i"
  fi
  dep="[]"; [[ $i -eq 1 ]] || dep="[core/f$((i - 1))]"
  cat > "$r/.docs/features/core/f$i.md" <<MD
---
id: f$i
scope: core
title: "Fiche $i"
status: active
type: $type
depends_on: $dep
touches: [src/a.ts]
keywords: [mot]
${extra:-external_refs: {\}}
---

# Fiche $i

Reprend TERME-UNIQUE-$((i + 1)) sans lien.

La phrase
coupée $((i + 2)) aussi.
MD
  printf '# Journal\n' > "$r/.docs/features/core/f$i.worklog.md"
done
cd "$r"

# pareil <libellé> <commande…> : mêmes flux et même code avec 1 et 5 parts.
pareil() {
  local label="$1" j rc; shift
  for j in 1 5; do
    rc=0
    AI_CONTEXT_JOBS=$j "$@" > "$tmp/$j.out" 2> "$tmp/$j.err" || rc=$?
    echo "rc=$rc" >> "$tmp/$j.out"
    sed 's/"generated_at": "[^"]*"//' "$tmp/$j.out" > "$tmp/$j.cmp"
  done
  cmp -s "$tmp/1.cmp" "$tmp/5.cmp" || { diff "$tmp/1.cmp" "$tmp/5.cmp" | sed -n 1,10p >&2; fail "$label : sortie différente"; }
  cmp -s "$tmp/1.err" "$tmp/5.err" || { diff "$tmp/1.err" "$tmp/5.err" | sed -n 1,10p >&2; fail "$label : messages différents"; }
}

# ─── 2. check-features ───
pareil "check-features sain" bash .ai/scripts/check-features.sh --no-write
grep -qx 'rc=0' "$tmp/5.out" || { cat "$tmp/5.err" >&2; fail "maillage sain refusé"; }
[[ "$(grep -c '✓.*features/core/f' "$tmp/5.out")" -eq 45 ]] || fail "fiches contrôlées : 45 attendues"

mkdir "$tmp/bin"
for c in awk sed grep jq yq tr cat basename dirname head sort; do
  p="$(type -P "$c")" || continue
  printf '#!/bin/sh\nprintf . >> "$AIC_COUNT"\nexec "%s" "$@"\n' "$p" > "$tmp/bin/$c"; chmod +x "$tmp/bin/$c"
done
compte() { : > "$tmp/n"; AIC_COUNT="$tmp/n" PATH="$tmp/bin:$PATH" bash .ai/scripts/check-features.sh --no-write >/dev/null 2>&1 || true; wc -c < "$tmp/n"; }
n45="$(compte)"
mkdir "$tmp/hors"; for i in $(seq 26 45); do mv ".docs/features/core/f$i.md" "$tmp/hors/"; done
n25="$(compte)"
mv "$tmp/hors"/*.md .docs/features/core/
par_fiche=$(((n45 - n25) / 20))
[[ "$par_fiche" -le 20 ]] || fail "check-features lance $par_fiche programmes par fiche (20 au plus)"

cp -R .docs "$tmp/docs.sain"
sed -i.bak 's/^status: active/status: zz/' .docs/features/core/f3.md
sed -i.bak 's/^id: f12/id: "F 12"/' .docs/features/core/f12.md
sed -i.bak 's/^touches: .*/touches: [src\/absent.ts]/' .docs/features/core/f20.md
sed -i.bak 's/^type: .*//' .docs/features/core/f31.md
sed -i.bak 's/^scope: core/scope: back/' .docs/features/core/f44.md
printf 'sans frontmatter\n' > .docs/features/core/f45.md
sed -i.bak '/^scope:/d' .docs/features/core/f2.md
rm -f .docs/features/core/*.bak
pareil "check-features fautif" bash .ai/scripts/check-features.sh --no-write
grep -qx 'rc=1' "$tmp/5.out" || fail "maillage fautif accepté"
for m in "f3.md : status='zz'" "f12.md : id='F12' invalide" "f20.md : touches 'src/absent.ts'" \
  "f31.md : clé frontmatter 'type' manquante" "f44.md : scope 'back'" "f45.md : frontmatter manquant" \
  "f2.md : clé frontmatter 'scope' manquante"; do
  grep -qF -- "$m" "$tmp/5.err" || fail "défaut non signalé : $m"
done

# ─── 3. Index sans yq ───
mkdir "$tmp/noyq"
printf '#!/bin/sh\nexit 1\n' > "$tmp/noyq/yq"; chmod +x "$tmp/noyq/yq"
pareil "index sans yq" env PATH="$tmp/noyq:$PATH" bash .ai/scripts/build-feature-index.sh
[[ "$(sed '$d' "$tmp/5.out" | jq '.features | length')" -ge 43 ]] || fail "index sans yq incomplet"
rm -rf .docs; cp -R "$tmp/docs.sain" .docs

# ─── 4. Contrôle documentaire et pages d'index ───
cat >> .docs/features/core/f7.md <<'MD'

## Résumé

Vrai contenu.

## Résumé

## Objectif

À renseigner si besoin

## Décisions
## Décisions

Suite du même titre.
MD
pareil "check-feature-docs" bash .ai/scripts/check-feature-docs.sh
grep -q "PASS avec $(grep -c '⚠' "$tmp/5.err") warning" "$tmp/5.out" || fail "nombre d'avertissements faux"
grep -qF "f7.md : section 'Objectif' vide" "$tmp/5.err" || fail "section d'attente acceptée"
grep -qF "f7.md : section 'Validation' manquante" "$tmp/5.err" || fail "section absente acceptée"
! grep -qE "f7.md : section '(Résumé|Décisions)'" "$tmp/5.err" || fail "section remplie refusée"
sed -i.bak "s/^title: .*/title: 'Un [titre] à crochets'/" .docs/features/core/f8.md; rm -f .docs/features/core/f8.md.bak
bash .ai/scripts/migrate-okf-indexes.sh --apply >/dev/null
grep -qxF -- '- [Un \[titre\] à crochets](f8.md) — `f8` · `active` · `feature`' .docs/features/core/index.md || fail "page d'index : titre mal lu"
grep -qxF -- '- [Fiche 10](f10.md) — `f10` · `active` · `reference`' .docs/features/core/index.md || fail "page d'index : en-tête mal lu"
for s in check-feature-docs.sh:12 migrate-okf-indexes.sh:1; do
  : > "$tmp/n"
  AIC_COUNT="$tmp/n" PATH="$tmp/bin:$PATH" bash ".ai/scripts/${s%:*}" >/dev/null 2>&1
  n=$(($(wc -c < "$tmp/n") / 45))
  [[ "$n" -le "${s#*:}" ]] || fail "${s%:*} lance $n programmes par fiche (${s#*:} au plus)"
done
rm -rf .docs; cp -R "$tmp/docs.sain" .docs

# ─── 5. Liens, copies et relectures ───
mkdir -p "$tmp/hub"
pareil "check-links" bash .ai/scripts/knowledge.sh check-links --hub "$tmp/hub" --json --copies --reviews
sed '$d' "$tmp/5.out" > "$tmp/liens.json"
jq -e 'any(.[]; .problem == "unlinked_copy") and any(.[]; .relation == "review")' "$tmp/liens.json" >/dev/null \
  || { cat "$tmp/5.err" >&2; fail "ni copie ni relecture signalée"; }
for i in 10 25 45; do
  bash .ai/scripts/knowledge.sh copies "feature://core/f$i" --hub "$tmp/hub" --json \
    | jq -c '[.candidates[] | .scope + "/" + .id]' > "$tmp/seul"
  jq -c --arg u "feature://core/f$i" '[.[] | select(.uri == $u and .problem == "unlinked_copy") | .feature]' "$tmp/liens.json" > "$tmp/lot"
  cmp -s "$tmp/seul" "$tmp/lot" || fail "copies de f$i : $(cat "$tmp/seul") seul, $(cat "$tmp/lot") en lot"
  [[ "$(cat "$tmp/seul")" == "[\"core/f$((i - 1))\",\"core/f$((i - 2))\"]" || "$(cat "$tmp/seul")" == "[\"core/f$((i - 2))\",\"core/f$((i - 1))\"]" ]] \
    || fail "copies de f$i inattendues : $(cat "$tmp/seul")"
done
[[ -z "$(ls -A "$TMPDIR")" ]] || fail "dossier temporaire laissé : $(ls -A "$TMPDIR")"

echo "✓ contrôles par parts : même résultat qu'en une seule part ($par_fiche programmes par fiche)"
