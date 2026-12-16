#!/bin/bash
# test-hooks-sans-sous-processus.sh — core/hooks-sans-sous-processus.
#
# Sous Git Bash, chaque programme lancé peut coûter plusieurs secondes : les hooks
# d'édition (délai 3 s) en lançaient plus d'une centaine par appel. Ce test vérifie,
# avec le bash qui le lance (Bash 3.2 de macOS ou un bash récent) :
#   1. les outils `_aic_*_to` de _lib.sh rendent le même résultat que les commandes
#      qu'ils remplacent (dirname, cd && pwd, wc -c, head -c, date -u,
#      sanitize_state_token, _glob_to_regex, read_schema_enum, jq sur le payload) ;
#   2. un chemin Windows (C:\…) est rendu relatif au dépôt, un chemin POSIX garde
#      son traitement d'avant ;
#   3. le contrôle rapide de fraîcheur voit une fiche modifiée, ajoutée, supprimée,
#      et répond « je ne sais pas » avant Bash 5.1 ;
#   4. un marqueur de reconstruction au pid mort est repris, un vivant est gardé ;
#   5. le hook features-for-path : même sortie, fiche trouvée pour un chemin
#      Windows, feature_index_mtime de l'index réel, peu de programmes lancés ;
#   6. la fin de tour ne reconstruit plus un index frais, et reconstruit un périmé.
# Le comportement réel sous Windows n'est pas testé ici : un dossier nommé `C:`
# simule le préfixe de lecteur pour `test -ef`.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# Chemin physique et normalisé (TMPDIR finit souvent par `/`) : le hook compare
# le chemin reçu à la racine qu'il calcule.
tmp="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/aic-hooks-nosub.XXXXXX")" && pwd -P)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "✗ $*" >&2; exit 1; }
recent_bash=0
[[ "${BASH_VERSINFO[0]}" -gt 5 || ( "${BASH_VERSINFO[0]}" -eq 5 && "${BASH_VERSINFO[1]}" -ge 1 ) ]] && recent_bash=1
self_bash="$BASH"

# Dépôt d'essai sous un dossier `C:` : « C:\r\… » y désigne le dépôt depuis $tmp.
r="$tmp/C:/r"
mkdir -p "$r/.ai/scripts" "$r/.ai/schema" "$r/.docs/features/core" "$r/src"
for s in _lib.sh _vcs.sh build-feature-index.sh features-for-path.sh auto-worklog-log.sh \
  fiche-consolidation-nudge.sh auto-worklog-flush.sh auto-progress.sh context-relevance-log.sh; do
  cp "$repo_root/.ai/scripts/$s" "$r/.ai/scripts/$s"
done
cp "$repo_root/.ai/schema/feature.schema.json" "$r/.ai/schema/"
printf 'docs_root: ".docs"\nproject_id: "nosub-test"\n' > "$r/.ai/config.yml"
git -C "$r" init -q
cat > "$r/.docs/features/core/alpha.md" <<'MD'
---
id: alpha
scope: core
title: Alpha
status: active
type: feature
depends_on: [core/beta]
touches:
  - src/**
---
# Alpha
Corps de la fiche alpha.
MD
cat > "$r/.docs/features/core/beta.md" <<'MD'
---
id: beta
scope: core
title: Beta
status: active
type: feature
depends_on: []
touches:
  - lib/[ab]*.sh
---
# Beta
MD
echo 'x' > "$r/src/a.sh"

# ─── 1. Outils de _lib.sh ───
(
  cd "$r"
  # shellcheck source=/dev/null
  . .ai/scripts/_lib.sh
  mkdir -p "$tmp/d i r/l'été" && ln -s "$tmp/d i r" "$tmp/lien"
  for p in "$tmp/d i r/l'été" "$tmp/lien/l'été" "$tmp/d i r/l'été/" "/" "src" "./src" "$tmp//d i r"; do
    _aic_dirname_to got "$p"; [[ "$got" == "$(dirname "$p")" ]] || fail "dirname '$p' : '$got'"
    if [[ -d "$p" ]]; then
      if _aic_abs_dir_to got "$p"; then
        [[ "$got" == "$(cd "$p" && pwd)" ]] || fail "abs_dir '$p' : '$got' au lieu de '$(cd "$p" && pwd)'"
      fi
    fi
  done
  _aic_abs_dir_to got "$tmp/lien/.." && fail "abs_dir doit refuser '..' (cd -L peut résoudre physiquement)"
  for t in "" "é" $'a\r\nb' "$(printf 'x%.0s' {1..300})"; do
    _aic_byte_len_to got "$t"; [[ "$got" -eq "$(printf '%s' "$t" | LC_ALL=C wc -c | tr -d ' ')" ]] || fail "byte_len '$t'"
  done
  printf 'ab\r\nété\n\n' > "$tmp/f.txt"
  _aic_read_file_to got "$tmp/f.txt"; [[ "$got" == "$(cat "$tmp/f.txt"; printf x)" ]] && fail "read_file : x parasite"
  exp="$(cat "$tmp/f.txt"; printf x)"; [[ "$got" == "${exp%x}" ]] || fail "read_file complet"
  _aic_read_file_to got "$tmp/f.txt" 6; exp="$(LC_ALL=C head -c 6 "$tmp/f.txt"; printf x)"; [[ "$got" == "${exp%x}" ]] || fail "read_file borné"
  _aic_read_file_to got "$tmp/absent" && fail "read_file d'un fichier absent"
  export TZ=Europe/Paris
  _aic_now_utc_to u; d="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  [[ "$u" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] || fail "now_utc format '$u'"
  [[ "${u:0:16}" == "${d:0:16}" || "$(date -u +%Y-%m-%dT%H:%M)" == "${u:0:16}" ]] || fail "now_utc '$u' contre date -u '$d'"
  [[ "$(date +%H)" == "$(TZ=Europe/Paris date +%H)" ]] || fail "TZ modifié après now_utc"
  _aic_epoch_to e; [[ $(( $(date +%s) - e )) -le 1 ]] || fail "epoch '$e'"
  for t in "s1" "abc-DEF_1.2/x y" "." ".." "core/alpha" "$(printf 'k%.0s' {1..150})"; do
    _aic_sanitize_state_token_to got "$t"; [[ "$got" == "$(sanitize_state_token "$t")" ]] || fail "sanitize '$t' : '$got'"
  done
  for g in 'src/*.ts' 'app/*/page.tsx' 'lib/[ab].js' 'src/**/*.ts' '**/x.ts' 'a.b+c(d)/{e}|f\g' 'x?y'; do
    _glob_to_regex_to got "$g"; [[ "$got" == "$(_glob_to_regex "$g")" ]] || fail "glob_to_regex '$g'"
  done
  _glob_pattern_supported 'lib/[ab.js' && fail "crochets déséquilibrés acceptés"
  _glob_pattern_supported 'lib/[ab].js' || fail "crochets équilibrés refusés"
  for v in STATUS_ENUM PHASE_ENUM TYPE_ENUM ACCURACY_ENUM; do
    case "$v" in
      STATUS_ENUM) q='.properties.status.enum' ;;
      PHASE_ENUM) q='.properties.progress.properties.phase.enum' ;;
      TYPE_ENUM) q='.properties.type.enum' ;;
      ACCURACY_ENUM) q='.properties.accuracy.enum' ;;
    esac
    [[ "${!v}" == "$(read_schema_enum "$q" "défaut")" ]] || fail "$v : '${!v}'"
  done
  # Payload : même valeurs que les jq d'origine, y compris tabulation et guillemets.
  for p in '{"session_id":"s","tool_name":"Edit","tool_input":{"file_path":"/a b/\"q\"\té.md"}}' \
           '{"tool_name":"Write","tool_input":{"path":"rel/x"}}' \
           '{"tool_name":null,"tool_input":{"file_path":null,"path":"p"},"session_id":7}'; do
    _aic_hook_payload_read "$p" || fail "payload refusé : $p"
    [[ "$_AIC_HP_TOOL_NAME" == "$(printf '%s' "$p" | jq -r '.tool_name // ""')" ]] || fail "tool_name : $p"
    [[ "$_AIC_HP_TARGET" == "$(printf '%s' "$p" | jq -r '.tool_input.file_path // .tool_input.path // ""')" ]] || fail "cible : $p"
    [[ "$_AIC_HP_FILE_PATH" == "$(printf '%s' "$p" | jq -r '.tool_input.file_path // empty')" ]] || fail "file_path : $p"
    [[ "$_AIC_HP_SESSION_ID" == "$(printf '%s' "$p" | jq -r '.session_id // ""')" ]] || fail "session : $p"
  done
  _aic_hook_payload_read '{"tool_name":' && fail "payload invalide accepté"
  [[ -z "$_AIC_HP_TOOL_NAME$_AIC_HP_TARGET" ]] || fail "payload invalide : champs non vidés"
) || exit 1
# Chargement différé : variables définies d'emblée, lues au premier is_valid_*.
printf '{"properties":{"status":{"enum":["x","y"]}}}' > "$tmp/schema.json"
out="$(cd "$r" && AI_CONTEXT_SCHEMA_FILE="$tmp/schema.json" AI_CONTEXT_LAZY_SCHEMA_ENUMS=1 "$self_bash" -uc \
  '. .ai/scripts/_lib.sh; printf "%s|" "$STATUS_ENUM"; is_valid_status x && printf "%s|%s" "$STATUS_ENUM" "$PHASE_ENUM"')"
[[ "$out" == "draft planned active done deprecated archived|x y|spec implement test review done blocked" ]] \
  || fail "chargement différé : '$out'"

# ─── 2. Chemins Windows et POSIX ───
(
  cd "$tmp"
  . "$r/.ai/scripts/_lib.sh"
  _aic_repo_rel_path_to got "$r" 'C:\r\src\a.sh'; [[ "$got" == "src/a.sh" ]] || fail "C:\\ : '$got'"
  _aic_repo_rel_path_to got "$r" 'C:/r/src/a.sh'; [[ "$got" == "src/a.sh" ]] || fail "C:/ : '$got'"
  _aic_repo_rel_path_to got "$r" 'D:\ailleurs\a.sh'; [[ "$got" == 'D:\ailleurs\a.sh' ]] || fail "hors dépôt : '$got'"
  _aic_repo_rel_path_to got "$r" "$r/src/a.sh"; [[ "$got" == "src/a.sh" ]] || fail "POSIX sous la racine"
  _aic_repo_rel_path_to got "$r" "/autre/$r/src"; [[ "$got" == "/autre/$r/src" ]] || fail "POSIX hors racine modifié"
  _aic_repo_rel_path_to got "$r" "/$r/src/a.sh"; [[ "$got" == "/$r/src/a.sh" ]] || fail "// POSIX modifié"
  _aic_repo_rel_path_to got "$r" "src/a.sh"; [[ "$got" == "src/a.sh" ]] || fail "relatif modifié"
) || exit 1

# ─── 3. Contrôle rapide de fraîcheur ───
cd "$r"
bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1 || fail "build initial"
qf() { "$self_bash" -c '. .ai/scripts/_lib.sh; _aic_feature_index_quick_fresh "$PWD/.docs/features" "$PWD/.ai/.feature-index.json" "$PWD/.ai/.feature-index.checked" "$PWD"'; }
if [[ "$recent_bash" -eq 1 ]]; then
  qf || fail "quick_fresh : index frais jugé périmé"
  sleep 0.05; touch .docs/features/core/beta.md
  qf && fail "quick_fresh : fiche modifiée non vue"
  bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1; qf || fail "quick_fresh après reconstruction"
  mkdir -p .docs/features/quality; printf -- '---\nid: g\nstatus: active\n---\n' > .docs/features/quality/g.md
  touch -t 202001010000 .docs/features/quality/g.md
  qf && fail "quick_fresh : fiche ajoutée (ancienne date) non vue"
  bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1; rm .docs/features/quality/g.md
  qf && fail "quick_fresh : fiche supprimée non vue"
  bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1; qf || fail "quick_fresh final"
else
  qf && fail "quick_fresh doit répondre « je ne sais pas » avant Bash 5.1"
fi

# ─── 4. Marqueur de reconstruction ───
(
  . .ai/scripts/_lib.sh
  m="$tmp/marker"
  mkdir "$m"; sleep 30 & dead=$!; kill "$dead"; wait "$dead" 2>/dev/null || true
  echo "$dead" > "$m/pid"; _aic_index_marker_reclaim "$m"; [[ ! -d "$m" ]] || fail "marqueur au pid mort gardé"
  mkdir "$m"; echo "$$" > "$m/pid"; _aic_index_marker_reclaim "$m"; [[ -d "$m" ]] || fail "marqueur vivant repris"
  rm -f "$m/pid"; rmdir "$m"; mkdir "$m"; _aic_index_marker_reclaim "$m"; [[ -d "$m" ]] || fail "marqueur récent sans pid repris"
  rmdir "$m"
) || exit 1

# ─── 5. Hook features-for-path ───
payload() { printf '{"session_id":"s","tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$1"; }
# Index daté du passé : sa copie temporaire, elle, porte la date du jour.
touch -t 202001010000 .ai/.feature-index.json
out_posix="$(payload "$r/src/a.sh" | AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0 bash .ai/scripts/features-for-path.sh)"
printf '%s' "$out_posix" | jq -e '.hookSpecificOutput.additionalContext | contains("core/alpha") and contains("core/beta")' >/dev/null \
  || { printf '%s\n' "$out_posix" >&2; fail "hook : alpha et sa dépendance beta attendues"; }
out_win="$(cd "$tmp" && payload 'C:\\r\\src\\a.sh' | AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0 bash "$r/.ai/scripts/features-for-path.sh")"
[[ "$out_win" == "$out_posix" ]] || fail "hook : chemin Windows non reconnu (sortie différente du chemin POSIX)"
live_mtime="$(stat -c %Y .ai/.feature-index.json 2>/dev/null || stat -f %m .ai/.feature-index.json)"
logged="$(jq -r 'select(.event == "inject") | .feature_index_mtime' .ai/.context-relevance.jsonl | tail -1)"
[[ "$logged" == "$live_mtime" ]] || fail "feature_index_mtime '$logged' au lieu de '$live_mtime' (date de la copie temporaire)"
# Programmes lancés par un appel : cales qui notent chaque commande externe.
mkdir -p "$tmp/cales"
for c in jq awk sed grep find cksum cut date stat mktemp cp mv rm mkdir cat tr wc sort head dirname basename id xargs; do
  real="$(command -v "$c")" || continue
  printf '#!/bin/sh\necho %s >> "%s"\nexec "%s" "$@"\n' "$c" "$tmp/lances" "$real" > "$tmp/cales/$c"
  chmod +x "$tmp/cales/$c"
done
: > "$tmp/lances"
payload "$r/src/a.sh" | PATH="$tmp/cales:$PATH" AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0 "$self_bash" .ai/scripts/features-for-path.sh >/dev/null
n="$(wc -l < "$tmp/lances" | tr -d ' ')"; n_jq="$(grep -c '^jq$' "$tmp/lances" || true)"
# v1.31.1 : 126 programmes dont 31 jq sur un maillage réel de 226 fiches (mesuré
# le 2026-12-16) ; ici, deux fiches. Plafonds larges : ils protègent l'ordre de
# grandeur, pas le compte exact.
max=40; [[ "$recent_bash" -eq 1 ]] || max=60
[[ "$n" -le "$max" && "$n_jq" -le 12 ]] || { sort "$tmp/lances" | uniq -c | sort -rn >&2; fail "hook : $n programmes lancés (dont $n_jq jq), plafond $max"; }

# ─── 6. Fin de tour ───
# Constructeur enveloppé : chaque lancement est noté (un index inchangé n'est pas
# réécrit, sa date ne prouve rien).
mv .ai/scripts/build-feature-index.sh .ai/scripts/build-feature-index.real.sh
printf '#!/bin/bash\necho build >> "%s"\nexec bash "$(dirname "$0")/build-feature-index.real.sh" "$@"\n' \
  "$tmp/builds" > .ai/scripts/build-feature-index.sh
: > "$tmp/builds"
printf '{"feature":"core/alpha","file":"src/a.sh","ts":"2026-12-16T10:00:00Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh >/dev/null 2>&1 || true
[[ -f .docs/features/core/alpha.worklog.md ]] || fail "flush : journal de la fiche non écrit"
[[ ! -s "$tmp/builds" ]] || fail "fin de tour : index frais reconstruit"
sleep 1.1; printf '\nModifié.\n' >> .docs/features/core/beta.md
printf '{"feature":"core/alpha","file":"src/a.sh","ts":"2026-12-16T10:00:01Z"}\n' > .ai/.session-edits.log
bash .ai/scripts/auto-worklog-flush.sh >/dev/null 2>&1 || true
[[ -s "$tmp/builds" ]] || fail "fin de tour : index périmé non reconstruit"
grep -q 'Modifié' <(jq -r '.features[] | select(.id == "beta") | .path' .ai/.feature-index.json | xargs cat) \
  || fail "fin de tour : fiche modifiée absente"

echo "✓ test-hooks-sans-sous-processus : outils, chemins Windows, fraîcheur rapide, hook et fin de tour (bash $BASH_VERSION)"
