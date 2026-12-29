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
#      et réponse rendue sans attendre le journal de pertinence ;
#   5 bis. le même hook sous sa limite de 3 s avec 1 200 fiches et 18 000 motifs ;
#   6. la fin de tour ne reconstruit plus un index frais, et reconstruit un périmé.
# Le comportement réel sous Windows n'est pas testé ici : un dossier nommé `C:`
# simule le préfixe de lecteur pour `test -ef`.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
# Chemin physique et normalisé (TMPDIR finit souvent par `/`) : le hook compare
# le chemin reçu à la racine qu'il calcule.
# `mktemp` contrôlé à part : sous Bash 3.2, `cd ""` réussit et rend le dossier courant, que le
# nettoyage effacerait.
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-hooks-nosub.XXXXXX")" && [[ -n "$tmp" && -d "$tmp" ]] \
  || { echo "✗ dossier temporaire impossible à créer" >&2; exit 1; }
tmp="$(cd "$tmp" && pwd -P)"
[[ -n "$tmp" && "$tmp" != "$repo_root" ]] || exit 1
trap 'rm -rf "$tmp"' EXIT
fail() { echo "✗ $*" >&2; exit 1; }
recent_bash=0
[[ "${BASH_VERSINFO[0]}" -gt 5 || ( "${BASH_VERSINFO[0]}" -eq 5 && "${BASH_VERSINFO[1]}" -ge 1 ) ]] && recent_bash=1
self_bash="$BASH"

# Dépôt d'essai sous un dossier `C:` : « C:\r\… » y désigne le dépôt depuis $tmp.
r="$tmp/C:/r" win='C:\r'
if on_windows; then r="$tmp/r"; mkdir -p "$r"; win="$(cygpath -w "$r")"; fi   # le vrai chemin Windows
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
  _aic_repo_rel_path_to got "$r" "$win\\src\\a.sh"; [[ "$got" == "src/a.sh" ]] || fail "C:\\ : '$got'"
  _aic_repo_rel_path_to got "$r" "${win//\\//}/src/a.sh"; [[ "$got" == "src/a.sh" ]] || fail "C:/ : '$got'"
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
# Le journal s'écrit après la réponse. `9>&1 >fichier | cat` rend la main quand il est écrit :
# le journal garde le descripteur 9 ouvert jusqu'à sa fin.
payload "$r/src/a.sh" | AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0 bash .ai/scripts/features-for-path.sh 9>&1 >"$tmp/posix.json" | cat
out_posix="$(cat "$tmp/posix.json")"
printf '%s' "$out_posix" | jq -e '.hookSpecificOutput.additionalContext | contains("core/alpha") and contains("core/beta")' >/dev/null \
  || { printf '%s\n' "$out_posix" >&2; fail "hook : alpha et sa dépendance beta attendues"; }
(cd "$tmp" && payload "${win//\\/\\\\}\\\\src\\\\a.sh" | AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0 bash "$r/.ai/scripts/features-for-path.sh" 9>&1 >"$tmp/win.json" | cat)
out_win="$(cat "$tmp/win.json")"
[[ "$out_win" == "$out_posix" ]] || fail "hook : chemin Windows non reconnu (sortie différente du chemin POSIX)"
live_mtime="$(stat -c %Y .ai/.feature-index.json 2>/dev/null || stat -f %m .ai/.feature-index.json)"
logged="$(jq -r 'select(.event == "inject") | .feature_index_mtime' .ai/.context-relevance.jsonl | tail -1)"
[[ "$logged" == "$live_mtime" ]] || fail "feature_index_mtime '$logged' au lieu de '$live_mtime' (date de la copie temporaire)"
# Réponse avant le journal : ici le journal attend un feu vert, donné une fois la réponse reçue.
mv .ai/scripts/context-relevance-log.sh "$tmp/journal.sh"
printf '#!/bin/bash\nfor ((i = 0; i < 200; i++)); do [[ ! -e "%s" ]] || { echo ok > "%s"; exit 0; }; sleep 0.1; done\necho delai > "%s"\n' \
  "$tmp/feu-vert" "$tmp/journal-ecrit" "$tmp/journal-ecrit" > .ai/scripts/context-relevance-log.sh
for f in src/a.sh src/sans-fiche.txt; do
  rm -f "$tmp/feu-vert" "$tmp/journal-ecrit"
  out="$(payload "$r/$f" | AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0 bash .ai/scripts/features-for-path.sh)"
  [[ ! -e "$tmp/journal-ecrit" ]] || fail "hook ($f) : la réponse attend le journal"
  [[ "$f" != src/a.sh || "$out" == "$out_posix" ]] || fail "hook : réponse différente quand le journal tarde"
  : > "$tmp/feu-vert"
  for ((i = 0; i < 200; i++)); do [[ ! -s "$tmp/journal-ecrit" ]] || break; sleep 0.1; done
  [[ "$(cat "$tmp/journal-ecrit" 2>/dev/null)" == ok ]] || fail "hook ($f) : journal jamais écrit après la réponse"
done
# Journal coupé : aucun travail ne survit à la réponse. Sous Windows, il empêchait d'effacer le dossier.
printf '#!/bin/bash\necho lance > "%s"\n' "$tmp/journal-lance" > .ai/scripts/context-relevance-log.sh
for f in src/a.sh src/sans-fiche.txt; do
  payload "$r/$f" | AI_CONTEXT_RELEVANCE_DISABLED=1 AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0 \
    bash .ai/scripts/features-for-path.sh 9>&1 >/dev/null | cat
  [[ ! -e "$tmp/journal-lance" ]] || fail "hook ($f) : journal lancé alors qu'il est coupé"
done
mv "$tmp/journal.sh" .ai/scripts/context-relevance-log.sh
# Programmes lancés par un appel : cales qui notent chaque commande externe.
mkdir -p "$tmp/cales"
for c in jq awk sed grep find cksum cut date stat mktemp cp mv rm mkdir cat tr wc sort head dirname basename id xargs; do
  real="$(type -P "$c")" || continue
  printf '#!/bin/sh\necho %s >> "%s"\nexec "%s" "$@"\n' "$c" "$tmp/lances" "$real" > "$tmp/cales/$c"
  chmod +x "$tmp/cales/$c"
done
: > "$tmp/lances"
payload "$r/src/a.sh" | PATH="$tmp/cales:$PATH" AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0 "$self_bash" .ai/scripts/features-for-path.sh 9>&1 >/dev/null | cat
n="$(wc -l < "$tmp/lances" | tr -d ' ')"; n_jq="$(grep -c '^jq$' "$tmp/lances" || true)"
# v1.31.1 : 126 programmes dont 31 jq sur un maillage réel de 226 fiches (mesuré
# le 2026-12-16) ; ici, deux fiches. Plafonds larges : ils protègent l'ordre de
# grandeur, pas le compte exact.
max=40; [[ "$recent_bash" -eq 1 ]] || max=60
[[ "$n" -le "$max" && "$n_jq" -le 12 ]] || { sort "$tmp/lances" | uniq -c | sort -rn >&2; fail "hook : $n programmes lancés (dont $n_jq jq), plafond $max"; }

# ─── 5 bis. Grand maillage ───
# Le hook a 3 s. Sur 745 fiches et 10 000 motifs, il en prenait 4 à 10, et plus d'une minute sous
# Bash 3.2 quand une fiche longue contient des blocs de code.
(
  g="$tmp/grand"
  mkdir -p "$g/.ai/scripts" "$g/.docs/features/core"
  cp .ai/scripts/*.sh "$g/.ai/scripts/"
  [[ ! -d .ai/schema ]] || cp -R .ai/schema "$g/.ai/"
  cd "$g"
  for ((i = 1; i <= 1200; i++)); do printf -- '---\nid: f%s\n---\n\nFiche %s.\n' "$i" "$i" > ".docs/features/core/f$i.md"; done
  # f1200 : 120 Ko avec des blocs de code avant les Décisions.
  { printf -- '---\nid: f1200\nstatus: active\n---\n\n## Contexte\n\n'
    awk 'BEGIN { for (i = 0; i < 1500; i++) { if (i % 50 == 0) print "```"; print "ligne " i " du contexte, assez longue pour peser dans la fiche : abcdefghijklmnopqrstuvwxyz" } }'
    printf '\n## Décisions\n\nDécision-repère.\n'; } > .docs/features/core/f1200.md
  jq -n '{schema_version: "1", features: [range(1; 1201) as $i | {scope: "core", id: "f\($i)", path: ".docs/features/core/f\($i).md",
      status: "active", touches_shared: [], depends_on: (if $i < 6 then ["core/f\($i + 1)", "core/f1"] else [] end),
      touches: ([range(0; 15) | "src/m\($i)/dossier/fichier\(.).cs"] + (if $i == 1200 then ["src/cible.cs"] elif $i == 1 then ["src/cible.cs", "src/*.cs"] else [] end))}]}' \
    > .ai/.feature-index.json
  jq -c '[.features[].path] | sort' .ai/.feature-index.json > .ai/.feature-index.checked
  d="$("$self_bash" -c '. .ai/scripts/_lib.sh && feature_mesh_digest_from_witness .ai/.feature-index.checked "$PWD"')"
  jq --arg d "$d" '. + {mesh_digest: $d}' .ai/.feature-index.json > i && mv i .ai/.feature-index.json
  touch .ai/.feature-index.checked
  # Trois essais, le meilleur compte : un poste chargé ne doit pas faire échouer le test.
  # En millisecondes dès Bash 5 : `SECONDS` compte des secondes entières et peut lire 3 pour 2,1 s.
  now_ms() { if [[ -n "${EPOCHREALTIME:-}" ]]; then ms=$((${EPOCHREALTIME/[^0-9]/} / 1000)); else ms=$((SECONDS * 1000)); fi; }
  best=99999
  for n in 1 2 3; do
    now_ms; began=$ms
    out="$(payload "$g/src/cible.cs" | AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0 "$self_bash" .ai/scripts/features-for-path.sh)"
    now_ms; took=$((ms - began))
    [[ "$took" -ge "$best" ]] || best="$took"
    [[ "$best" -ge 3000 ]] || break
  done
  # Journaux partis en arrière-plan : attendus ici, le nettoyage du test ne doit pas les croiser.
  for ((i = 0; i < 300; i++)); do
    [[ ! -f .ai/.context-relevance.jsonl || "$(grep -c '"event":"inject"' .ai/.context-relevance.jsonl)" -lt "$n" ]] || break
    sleep 0.1
  done
  for k in core/f1 core/f1200 core/f2 core/f6 Décision-repère; do
    [[ "$out" == *"$k"* ]] || fail "grand maillage : $k absent de la sortie"
  done
  [[ -z "${EPOCHREALTIME:-}" ]] || echo "grand maillage : $best ms au mieux, pour un hook limité à 3000 ms"
  [[ "$best" -lt 3000 ]] || fail "grand maillage : $best ms au mieux, pour un hook limité à 3000 ms"
) || exit 1

# Fins de ligne Windows : même texte utile que la même fiche en fins de ligne Unix.
(
  . .ai/scripts/_lib.sh
  eval "$(sed -n -e '/^_ft_fences_even() {/,/^}/p' -e '/^feature_text_to() {/,/^}/p' .ai/scripts/features-for-path.sh)"
  lf="$tmp/grand/.docs/features/core/f1200.md"
  awk '{ printf "%s\r\n", $0 }' "$lf" > "$tmp/crlf.md"
  feature_text_to text_lf "$lf"; feature_text_to text_crlf "$tmp/crlf.md"
  [[ "$text_lf" == $'statut : active\n## Décisions\n\nDécision-repère.'* ]] || fail "texte utile : ordre inattendu : ${text_lf:0:80}"
  [[ "$text_crlf" == "$text_lf" ]] || fail "texte utile : différent avec des fins de ligne Windows"
) || exit 1

# Tri préalable des motifs dans jq : même réponse et mêmes avertissements que la comparaison de
# chaque motif par path_matches_touch.
(
  . .ai/scripts/_lib.sh
  jq -n '{features: [{scope: "s", id: "i", path: "p", touches: ["src", "src/", "src//", "src/a.sh", "src/a", "src/*.sh", "src/**",
    "**/a.sh", "sr", "src/[ab].sh", "foo**bar", "src\\a.sh", "a\tb", "é/x", "", "/", "src/a?sh", "src]a"]}]}' > "$tmp/motifs.json"
  for p in src src/a.sh src/a "src]a" "é/x/y" /abs/x autre "src\\a.sh" "a b"; do
    want="$(jq -r '.features[0].touches[] | [.] | @tsv' "$tmp/motifs.json" | while IFS= read -r t; do
      [[ -z "$t" ]] || ! path_matches_touch "$p" "$t" || printf '%s\n' "$t"; done 2>&1 | sort -u)"
    got="$(features_matching_path_ranked "$tmp/motifs.json" "$p" 2>&1 | awk -F'\t' '{ print (NF > 3 ? $4 : $0) }' | sort -u)"
    [[ "$got" == "$want" ]] || { diff <(printf '%s\n' "$want") <(printf '%s\n' "$got") >&2; fail "tri préalable : résultat différent pour '$p'"; }
  done
) || exit 1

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
