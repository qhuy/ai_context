#!/bin/bash
# test-features-for-path-session-dedup.sh
#
# Dedup d'injection par session : en hook, le corps d'une fiche ne part qu'une
# fois par session_id ; les appels suivants n'emettent qu'un rappel court.
# Couvre aussi les sorties de secours : session differente, fiche modifiee
# (mtime), opt-out par variable, et mode CLI (jamais dedupliqué).

set -euo pipefail

cd "$(dirname "$0")/../.."
repo_root=$(pwd)

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-session-dedup.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
# Journal de pertinence coupé : écrit en arrière-plan, il croiserait le nettoyage ci-dessus.
export AI_CONTEXT_RELEVANCE_DISABLED=1

mkdir -p "$tmp/.ai/scripts" "$tmp/.docs/features/quality"
cp "$repo_root/.ai/scripts/_lib.sh" "$tmp/.ai/scripts/_lib.sh"
cp "$repo_root/.ai/scripts/features-for-path.sh" "$tmp/.ai/scripts/features-for-path.sh"
cp "$repo_root/.ai/scripts/context-relevance-log.sh" "$tmp/.ai/scripts/context-relevance-log.sh"

# Fiche d'abord, index ensuite : l'index doit rester plus recent que les fiches
# pour que ensure_index ne tente pas un rebuild (build-feature-index.sh absent).
cat > "$tmp/.docs/features/quality/solo.md" <<'MD'
---
id: solo
scope: quality
title: Fiche temoin
status: active
touches:
  - src/foo.ts
---

# Fiche temoin

CORPS_SENTINELLE_UNIQUE
MD

cat > "$tmp/.ai/.feature-index.json" <<'JSON'
{
  "features": [
    {
      "scope": "quality",
      "id": "solo",
      "path": ".docs/features/quality/solo.md",
      "status": "active",
      "touches": ["src/foo.ts"],
      "depends_on": [],
      "touches_shared": []
    }
  ]
}
JSON
touch "$tmp/.ai/.feature-index.json"
printf '[".docs/features/quality/solo.md"]\n' > "$tmp/.ai/.feature-index.checked"
# Un build réussi inscrit aussi dans l'index l'empreinte du contenu des fiches
# (mesh_digest), calculée ici par la même fonction que la fraîcheur.
digest="$(cd "$tmp" && bash -c '. .ai/scripts/_lib.sh && feature_mesh_digest_from_witness .ai/.feature-index.checked "$PWD"')"
[[ -n "$digest" ]] || { echo "✗ empreinte de la fixture non calculée" >&2; exit 1; }
jq --arg d "$digest" '. + {mesh_digest: $d}' "$tmp/.ai/.feature-index.json" > "$tmp/index.json" \
  && mv "$tmp/index.json" "$tmp/.ai/.feature-index.json"

hook_ctx() {
  local session="$1"
  shift
  printf '{"session_id":"%s","tool_name":"Edit","tool_input":{"file_path":"src/foo.ts"}}' "$session" \
    | (cd "$tmp" && "$@" bash .ai/scripts/features-for-path.sh) \
    | jq -r '.hookSpecificOutput.additionalContext // ""'
}

assert_body() {
  local desc="$1" out="$2"
  if ! printf '%s' "$out" | grep 'CORPS_SENTINELLE_UNIQUE' >/dev/null; then
    echo "FAIL: $desc -- le corps de la fiche est absent" >&2
    exit 1
  fi
  echo "PASS: $desc"
}

assert_reminder_only() {
  local desc="$1" out="$2"
  if printf '%s' "$out" | grep 'CORPS_SENTINELLE_UNIQUE' >/dev/null; then
    echo "FAIL: $desc -- le corps a ete reinjecte alors qu'il devait etre dedupliqué" >&2
    exit 1
  fi
  if ! printf '%s' "$out" | grep 'quality/solo' >/dev/null; then
    echo "FAIL: $desc -- la fiche a disparu de la sortie (rappel attendu)" >&2
    exit 1
  fi
  if ! printf '%s' "$out" | grep 'déjà injectée' >/dev/null; then
    echo "FAIL: $desc -- rappel court absent" >&2
    exit 1
  fi
  echo "PASS: $desc"
}

assert_no_marker() {
  local desc="$1" dir="$2"
  if find "$dir" -maxdepth 1 -type f -name 'quality_solo.*' -print 2>/dev/null | grep . >/dev/null; then
    echo "FAIL: $desc -- un marqueur est sorti du sous-dossier de session" >&2
    exit 1
  fi
  echo "PASS: $desc"
}

# 1-2. Coeur du contrat : premier appel = corps, second appel = rappel court.
assert_body "premier appel de la session injecte le corps" "$(hook_ctx sess-A env)"
assert_reminder_only "second appel de la meme session n'injecte qu'un rappel" "$(hook_ctx sess-A env)"

# 3. Isolation : une autre session repart d'un etat vierge.
assert_body "une session differente reinjecte le corps" "$(hook_ctx sess-B env)"

# 4. Date seule changee, contenu identique : simple rappel (aucune injection inutile).
sleep 1
touch "$tmp/.docs/features/quality/solo.md"
printf '[".docs/features/quality/solo.md"]\n' > "$tmp/.ai/.feature-index.checked"
assert_reminder_only "date seule changee, contenu identique : rappel court" "$(hook_ctx sess-A env)"
assert_reminder_only "apres reinjection, le nouveau marqueur redevient un rappel" "$(hook_ctx sess-A env)"

# 5. Opt-out explicite : la borne existante reste pilotable.
assert_body "AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0 restaure l'injection complete" \
  "$(hook_ctx sess-A env AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0)"

# 6. Mode CLI : pas de session_id, jamais de dedup (non-regression --with-docs).
cli_out=$(cd "$tmp" && bash .ai/scripts/features-for-path.sh --with-docs src/foo.ts)
assert_body "le mode CLI --with-docs n'est jamais dedupliqué" "$cli_out"
cli_out2=$(cd "$tmp" && bash .ai/scripts/features-for-path.sh --with-docs src/foo.ts)
assert_body "le mode CLI reste stable au second appel" "$cli_out2"

# 7. Etat illisible : fallback silencieux sur l'injection complete, exit 0.
chmod 500 "$tmp/.ai/.session-injected-docs"
ro_out=$(hook_ctx sess-C env)
chmod 700 "$tmp/.ai/.session-injected-docs"
assert_body "etat non inscriptible => fallback injection complete sans erreur" "$ro_out"

# 8. Les composants réservés ne doivent ni fusionner avec la racine d'état (`.`),
# ni remonter dans `.ai/` (`..`). Ils restent deux sessions distinctes.
assert_body "session point reste isolee au premier appel" "$(hook_ctx . env)"
assert_body "session point-point reste isolee au premier appel" "$(hook_ctx .. env)"
assert_reminder_only "session point se deduplique dans son sous-dossier" "$(hook_ctx . env)"
assert_reminder_only "session point-point se deduplique dans son sous-dossier" "$(hook_ctx .. env)"
[[ -d "$tmp/.ai/.session-injected-docs/_." ]] \
  || { echo "FAIL: sous-dossier attendu pour la session . absent" >&2; exit 1; }
[[ -d "$tmp/.ai/.session-injected-docs/_.." ]] \
  || { echo "FAIL: sous-dossier attendu pour la session .. absent" >&2; exit 1; }
assert_no_marker "aucun marqueur a la racine de session-injected-docs" "$tmp/.ai/.session-injected-docs"
assert_no_marker "aucun marqueur remonte dans .ai" "$tmp/.ai"

# 9. Mémoire par contenu : budgets variables, modification à date égale,
# fiche raccourcie, appels simultanés.
doc="$tmp/.docs/features/quality/solo.md"
{
  printf -- '---\nid: solo\nscope: quality\ntitle: Fiche temoin\nstatus: active\ntouches:\n  - src/foo.ts\n---\n\n# Fiche temoin\n\nCORPS_SENTINELLE_UNIQUE\n'
  i=0
  while [[ "$i" -lt 40 ]]; do printf 'REMPLISSAGE_%02d_abcdefghijklmnopqrstuvwxyz\n' "$i"; i=$((i + 1)); done
} > "$doc"
printf '[".docs/features/quality/solo.md"]\n' > "$tmp/.ai/.feature-index.checked"
short=(env AI_CONTEXT_FEATURE_DOC_PER_DOC_CHARS=200)
not_seen() {
  if printf '%s' "$2" | grep 'déjà injectée' >/dev/null; then echo "FAIL: $1 -- declare deja vu" >&2; exit 1; fi
  printf '%s' "$2" | grep "$3" >/dev/null || { echo "FAIL: $1 -- contenu attendu absent : $3" >&2; exit 1; }
  echo "PASS: $1"
}

assert_body "budget complet : corps injecte" "$(hook_ctx sess-D env)"
assert_reminder_only "extrait plus court, fichier inchange : deja vu" "$(hook_ctx sess-D "${short[@]}")"
[[ "$(wc -c < "$tmp/.ai/.session-injected-docs/sess-D/quality_solo.seen" | tr -d ' ')" -gt 200 ]] \
  || { echo "FAIL: memoire du plus long extrait remplacee par plus court" >&2; exit 1; }
echo "PASS: memoire du plus long extrait conservee"

assert_body "budget court : corps injecte" "$(hook_ctx sess-E "${short[@]}")"
not_seen "extrait plus long que la memoire : reinjecte" "$(hook_ctx sess-E env)" "REMPLISSAGE_39"
assert_reminder_only "budget court apres extrait long : deja vu" "$(hook_ctx sess-E "${short[@]}")"

assert_body "session F : corps injecte" "$(hook_ctx sess-F env)"
cp -p "$doc" "$tmp/ref"
sed 's/CORPS_SENTINELLE_UNIQUE/CORPS_SENTINELLE_MODIFIE/' "$tmp/ref" > "$doc"
touch -r "$tmp/ref" "$doc"
not_seen "contenu modifie a date et taille egales : reinjecte" "$(hook_ctx sess-F env)" "CORPS_SENTINELLE_MODIFIE"

cp -p "$tmp/ref" "$doc"
assert_body "session G : corps injecte" "$(hook_ctx sess-G env)"
head -n 12 "$doc" > "$tmp/court" && cp "$tmp/court" "$doc" && touch -r "$tmp/ref" "$doc"
not_seen "fiche raccourcie : reinjectee" "$(hook_ctx sess-G "${short[@]}")" "CORPS_SENTINELLE_UNIQUE"

# Frontmatter : absent de l'extrait, et sa retouche ne reinjecte pas la fiche ;
# une fiche avec sections donne Resume, Invariants et Decisions d'abord.
cp -p "$tmp/ref" "$doc"
out_m="$(hook_ctx sess-M env)"
assert_body "session M : corps injecte" "$out_m"
if grep -qE '^touches:|^id: solo' <<< "$out_m"; then echo "FAIL: frontmatter injecte" >&2; exit 1; fi
sed 's/^title: .*/title: Autre titre/' "$tmp/ref" > "$doc"
assert_reminder_only "frontmatter retouche : deja vu" "$(hook_ctx sess-M env)"
{
  printf -- '---\nid: solo\nscope: quality\nstatus: active\ntouches:\n  - src/foo.ts\nprogress:\n  resume_hint: "REPRISE_ICI"\n---\n\n# Fiche\n\n## Résumé\n\nTEXTE_RESUME\n\n## Objectif\n\n'
  i=0; while [[ "$i" -lt 100 ]]; do printf 'OBJECTIF_%02d_abcdefghijklmnopqrstuvwxyz\n' "$i"; i=$((i + 1)); done
  printf '\n## Invariants\n\nTEXTE_INVARIANTS\n\n## Décisions\n\nTEXTE_DECISIONS\n'
} > "$doc"
out_n="$(hook_ctx sess-N env)"
order="$(grep -oE 'REPRISE_ICI|TEXTE_[A-Z]+|OBJECTIF_00' <<< "$out_n" | tr '\n' ' ')"
[[ "$order" == "REPRISE_ICI TEXTE_RESUME TEXTE_INVARIANTS TEXTE_DECISIONS OBJECTIF_00 " ]] \
  || { echo "FAIL: ordre des sections : $order" >&2; exit 1; }
echo "PASS: extrait sans frontmatter, sections utiles d'abord"
printf -- '---\nid: solo\nstatus: active\n---\n\n# Fiche\n\n## Objectif\n\nTEXTE_OBJECTIF\n\n```\n## Décisions\nTEXTE_EXEMPLE\n```\n\n## Résumé\n\nTEXTE_RESUME\n' > "$doc"
order="$(hook_ctx sess-O env | grep -oE 'TEXTE_[A-Z]+' | tr '\n' ' ')"
[[ "$order" == "TEXTE_RESUME TEXTE_OBJECTIF TEXTE_EXEMPLE " ]] \
  || { echo "FAIL: titre d'un bloc de code pris pour une section : $order" >&2; exit 1; }
echo "PASS: titre dans un bloc de code ignore"

# Appels simultanes de budgets differents, chacun dans une session neuve : l'appel
# complet injecte toujours tout, l'appel court donne son corps ou un rappel, et la
# memoire finit egale a l'extrait complet, quel que soit l'ordre d'arrivee.
# Au-dela du delai d'attente du verrou, un appel injecte tout sans ecrire la memoire :
# voulu, et verifie plus bas (sess-L). Ici, seule l'exclusion mutuelle est eprouvee : la
# copie du script attend jusqu'a 60 s, pour ne pas dependre de la vitesse de la machine.
hook_copy="$tmp/.ai/scripts/features-for-path.sh"
sed 's/$((SECONDS - began)) -ge 2 /$((SECONDS - began)) -ge 60 /' "$repo_root/.ai/scripts/features-for-path.sh" > "$hook_copy"
if cmp -s "$repo_root/.ai/scripts/features-for-path.sh" "$hook_copy"; then
  echo "FAIL: delai d'attente du verrou introuvable dans features-for-path.sh" >&2; exit 1
fi
cp -p "$tmp/ref" "$doc"
{ printf 'statut : active\n'; tail -n +9 "$doc"; } | LC_ALL=C head -c 3000 > "$tmp/extrait-long"
for n in 1 2 3 4 5; do
  hook_ctx "sess-H$n" env > "$tmp/par-long" & pid_l=$!
  hook_ctx "sess-H$n" "${short[@]}" > "$tmp/par-court" & pid_c=$!
  rc_l=0; wait "$pid_l" || rc_l=$?
  rc_c=0; wait "$pid_c" || rc_c=$?
  [[ "$rc_l" -eq 0 && "$rc_c" -eq 0 ]] \
    || { echo "FAIL: budgets differents : code retour $rc_l/$rc_c (iteration $n)" >&2; exit 1; }
  grep -q 'REMPLISSAGE_39' "$tmp/par-long" \
    || { echo "FAIL: budgets differents : l'appel complet n'a pas injecte tout le corps (iteration $n)" >&2; exit 1; }
  grep -q 'CORPS_SENTINELLE_UNIQUE' "$tmp/par-court" || grep -q 'déjà injectée' "$tmp/par-court" \
    || { echo "FAIL: budgets differents : l'appel court n'a ni corps ni rappel (iteration $n)" >&2; exit 1; }
  cmp -s "$tmp/extrait-long" "$tmp/.ai/.session-injected-docs/sess-H$n/quality_solo.seen" \
    || { echo "FAIL: budgets differents : memoire differente de l'extrait complet (iteration $n)" >&2; exit 1; }
  [[ ! -e "$tmp/.ai/.session-injected-docs/sess-H$n/quality_solo.seen.lock" ]] \
    || { echo "FAIL: verrou residuel (iteration $n)" >&2; exit 1; }
done
echo "PASS: appels simultanes de budgets differents : extrait complet injecte et memorise, aucun verrou residuel"

# Deux appels simultanes de meme budget dans une session neuve : un seul corps.
for n in 1 2 3 4 5; do
  hook_ctx "sess-I$n" env > "$tmp/par-a" & pid_a=$!
  hook_ctx "sess-I$n" env > "$tmp/par-b" & pid_b=$!
  rc_a=0; wait "$pid_a" || rc_a=$?
  rc_b=0; wait "$pid_b" || rc_b=$?
  [[ "$rc_a" -eq 0 && "$rc_b" -eq 0 ]] || { echo "FAIL: appels simultanes : code retour $rc_a/$rc_b" >&2; exit 1; }
  body_a=0; grep -q 'CORPS_SENTINELLE_UNIQUE' "$tmp/par-a" && body_a=1
  body_b=0; grep -q 'CORPS_SENTINELLE_UNIQUE' "$tmp/par-b" && body_b=1
  [[ $((body_a + body_b)) -eq 1 ]] || { echo "FAIL: appels simultanes : $((body_a + body_b)) corps (attendu 1)" >&2; exit 1; }
  other="$tmp/par-a"; [[ "$body_a" -eq 1 ]] && other="$tmp/par-b"
  grep -q 'déjà injectée' "$other" && grep -q 'quality/solo' "$other" \
    || { echo "FAIL: appels simultanes : l'autre sortie n'a pas le rappel" >&2; exit 1; }
done
echo "PASS: appels simultanes de meme budget : un corps, un rappel, deux succes"

# Suite avec le script reel et son delai.
cp "$repo_root/.ai/scripts/features-for-path.sh" "$hook_copy"

# `mkdir` d'Ubuntu 26.04 rend 0 meme si un autre processus vient de creer le dossier : le
# verrou ne doit pas en dependre. Ici, un `mkdir` qui rend toujours 0 pour un verrou.
mkdir -p "$tmp/faux"
printf '#!/bin/bash\n"%s" "$@" && exit 0\ncase "$*" in *.lock) exit 0 ;; esac\nexit 1\n' "$(type -P mkdir)" > "$tmp/faux/mkdir"
chmod +x "$tmp/faux/mkdir"
mkdir -p "$tmp/.ai/.session-injected-docs/sess-Q"
: > "$tmp/.ai/.session-injected-docs/sess-Q/quality_solo.seen.lock"
assert_body "verrou tenu, mkdir trompeur : injection complete" "$(hook_ctx sess-Q env PATH="$tmp/faux:$PATH")"
[[ ! -e "$tmp/.ai/.session-injected-docs/sess-Q/quality_solo.seen" && -e "$tmp/.ai/.session-injected-docs/sess-Q/quality_solo.seen.lock" ]] \
  || { echo "FAIL: verrou accorde deux fois" >&2; exit 1; }

# Verrou orphelin ancien (dossier d'une version precedente) : repris, injection et memoire normales.
mkdir -p "$tmp/.ai/.session-injected-docs/sess-J/quality_solo.seen.lock"
touch -t 202001010000 "$tmp/.ai/.session-injected-docs/sess-J/quality_solo.seen.lock"
assert_body "verrou orphelin : corps injecte" "$(hook_ctx sess-J env)"
[[ -f "$tmp/.ai/.session-injected-docs/sess-J/quality_solo.seen" && ! -d "$tmp/.ai/.session-injected-docs/sess-J/quality_solo.seen.lock" ]] \
  || { echo "FAIL: verrou orphelin non repris" >&2; exit 1; }
assert_reminder_only "verrou orphelin repris : deja vu ensuite" "$(hook_ctx sess-J env)"

# Verrou ancien impossible a retirer (dossier non vide) : sortie bornee, injection complete.
mkdir -p "$tmp/.ai/.session-injected-docs/sess-K/quality_solo.seen.lock/reste"
touch -t 202001010000 "$tmp/.ai/.session-injected-docs/sess-K/quality_solo.seen.lock"
# La borne se compte en plus d'un appel ordinaire : sur une machine lente, celui-ci prend déjà des secondes.
start_s=$(date +%s); hook_ctx sess-K0 env > /dev/null; usual=$(( $(date +%s) - start_s ))
start_s=$(date +%s)
out_k="$(hook_ctx sess-K env)"
elapsed=$(( $(date +%s) - start_s ))
[[ "$elapsed" -le $((usual + 3)) ]] || { echo "FAIL: verrou bloque : appel trop long (${elapsed}s, ${usual}s sans verrou)" >&2; exit 1; }
assert_body "verrou impossible a retirer : injection complete, sortie bornee" "$out_k"

# Verrou recent tenu par un autre appel (cas deterministe de la concurrence) :
# l'appel injecte tout le corps sans ecrire la memoire et sans prendre le verrou.
# Sans respect du verrou, la memoire serait ecrite : echec a chaque execution.
mkdir -p "$tmp/.ai/.session-injected-docs/sess-L/quality_solo.seen.lock"
# Capture sur sa propre ligne : sous `set -e` et `pipefail`, un code non nul
# du hook arrete le test (masque s'il etait passe directement a assert_body).
out_l="$(hook_ctx sess-L env)"
assert_body "verrou tenu : injection complete, code retour nul" "$out_l"
[[ ! -e "$tmp/.ai/.session-injected-docs/sess-L/quality_solo.seen" ]] \
  || { echo "FAIL: verrou tenu : memoire ecrite malgre le verrou" >&2; exit 1; }
[[ -d "$tmp/.ai/.session-injected-docs/sess-L/quality_solo.seen.lock" ]] \
  || { echo "FAIL: verrou tenu : verrou recent retire par l'appel" >&2; exit 1; }
echo "PASS: verrou tenu : memoire intacte, verrou laisse a son detenteur"

# Detenteur lent : le verrou est rendu au bout d'une seconde. L'appel l'attend et ecrit
# la memoire ; une attente comptee en essais abandonnait apres 0,7 seconde sur une
# machine rapide, et deux appels simultanes injectaient chacun le corps.
lent="$tmp/.ai/.session-injected-docs/sess-P/quality_solo.seen.lock"
mkdir -p "$lent"
( sleep 1; rmdir "$lent" ) & pid_v=$!
assert_body "detenteur lent : corps injecte" "$(hook_ctx sess-P env)"
wait "$pid_v"
[[ -f "$tmp/.ai/.session-injected-docs/sess-P/quality_solo.seen" ]] \
  || { echo "FAIL: detenteur lent : verrou abandonne trop tot, memoire non ecrite" >&2; exit 1; }
echo "PASS: detenteur lent attendu"

echo "✅ test-features-for-path-session-dedup PASS"
