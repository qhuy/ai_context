#!/bin/bash
# Contrat check-review-evidence.sh : une revue ne vaut que pour l'empreinte
# exacte qu'elle porte ; missing / stale / blocked ne valent jamais preuve ;
# le fichier écrit par adverse-review.sh --out est directement lisible ;
# le niveau de revue exigé par le delta (review-level.sh) borne les sources et le
# niveau déclaré de la preuve (`insufficient`).

set -euo pipefail

# Les opt-out du shell hôte ne doivent pas désactiver les faux reviewers du test.
unset AI_CONTEXT_ADVERSE_REVIEW

cd "$(dirname "$0")/../.."
SCRIPTS="$PWD/.ai/scripts"
CHECK="$SCRIPTS/check-review-evidence.sh"
FP="$SCRIPTS/delta-fingerprint.sh"
ADVERSE="$SCRIPTS/adverse-review.sh"

fails=0
check() {
  local label="$1" expected="$2" actual="$3"
  if [ "$actual" = "$expected" ]; then
    echo "  ✓ $label"
  else
    echo "  ✗ $label"
    echo "      attendu : $expected"
    echo "      obtenu  : $actual"
    fails=$((fails + 1))
  fi
}
first_word() { printf '%s\n' "$1" | sed -n 1p | sed -n 's/^REVIEW_EVIDENCE: \([a-z-]*\).*/\1/p'; }
run() { local rc=0; OUT="$(bash "$CHECK" "$@" 2>/dev/null)" || rc=$?; RC=$rc; }

# L'option de chantier autonome et la PR en brouillon ne viennent jamais de l'environnement appelant.
unset AI_CONTEXT_DEV_UNATTENDED AIC_PR_DRAFT
tmp="$(mktemp -d /tmp/aic-review-evidence-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT
# Registre des relectures jetable : adverse-review.sh --out (plus bas) n'écrit pas dans le vrai
# registre du poste ; l'emplacement par défaut est détourné aussi.
export AI_CONTEXT_REVIEW_REGISTRY="$tmp/registre/relectures.registre" XDG_STATE_HOME="$tmp/etat"
# Maillage vide : le niveau ne dépend ici que des chemins du delta (et le calcul
# n'a pas à reconstruire l'index du dépôt source à chaque appel).
printf '{"schema_version":"1","features":[]}\n' > "$tmp/index.json"
export _AI_CONTEXT_FEATURE_INDEX_FILE="$tmp/index.json"

git init -q "$tmp/repo"
cd "$tmp/repo"
git config user.email test@example.com
git config user.name test
printf 'initial\n' > code.txt
git add code.txt
git commit -qm init

REV=.docs/features/quality/exemple/review
proof() {
  # proof <fichier> <delta> <reviewer> <verdict> [corps]
  # Preuve de plein niveau (débat, niveau risky) : valable pour tout delta, ce qui
  # garde ces assertions indépendantes du niveau ; le niveau a ses propres cas plus bas.
  mkdir -p "$(dirname "$1")"
  {
    printf -- '---\ndelta: %s\nbase: \nhead: \nreviewer: %s\nverdict: %s\nsource: ai-debate T-1\nlevel: risky\n---\n' "$2" "$3" "$4"
    printf '%s\n' "${5-Revue : rien de bloquant.}"
  } > "$1"
}
proof_at() {
  # proof_at <fichier> <delta> <verdict> <source> <niveau déclaré, ou - pour aucun> [note] [crossed]
  mkdir -p "$(dirname "$1")"
  {
    printf -- '---\ndelta: %s\nbase: \nhead: \nreviewer: claude\nverdict: %s\nsource: %s\n' "$2" "$3" "$4"
    [ "$5" = "-" ] || printf 'level: %s\n' "$5"
    [ -z "${6:-}" ] || printf 'review_note: %s\n' "$6"
    [ -z "${7:-}" ] || printf 'crossed: %s\n' "$7"
    printf -- '---\nRevue : rien de bloquant.\n'
  } > "$1"
}

# --- Usage -------------------------------------------------------------------
run --inconnu;                 check "option inconnue : code 2" "2" "$RC"
run quality;                   check "<scope/id> sans id : code 2" "2" "$RC"
run ../etc/passwd;             check "traversée de chemin : code 2" "2" "$RC"
run a/b/c;                     check "<scope/id> trop profond : code 2" "2" "$RC"

# --- Delta vide ---------------------------------------------------------------
run quality/exemple
check "delta vide : ok" "ok" "$(first_word "$OUT")"
check "delta vide : code 0" "0" "$RC"
check "delta vide : raison nommée" "REVIEW_EVIDENCE: ok reason=delta-vide" "$OUT"

# --- Absente / valide / périmée ---------------------------------------------------
printf 'modifie\n' > code.txt
run quality/exemple
check "aucune preuve : missing" "missing" "$(first_word "$OUT")"
check "aucune preuve : code 1" "1" "$RC"
check "aucune preuve : action nommée" "1" "$(printf '%s\n' "$OUT" | grep -c '^ACTION: .*aic-review')"

D1="$(bash "$FP")"
proof "$REV/2026-10-04-abcd1234.md" "$D1" claude go
run quality/exemple
check "preuve à l'empreinte courante : ok" "ok" "$(first_word "$OUT")"
check "preuve valide : code 0" "0" "$RC"
check "preuve valide : fichier nommé" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c "file=$REV/2026-10-04-abcd1234.md reviewer=claude verdict=go")"
run quality/exemple --staged
check "preuve d'un autre périmètre (rien de stagé) : delta vide" "ok" "$(first_word "$OUT")"
# En-tête produit par adverse-review.sh depuis 2026-10-09 : modèle et effort
# effectivement utilisés. Champs informatifs, tolérés par le contrôle.
mkdir -p "$REV"
printf -- '---\ndelta: %s\nbase: \nhead: \nreviewer: codex\nverdict: go\nsource: adverse-review\nlevel: risky\nmode: uncommitted\ncrossed: yes\nmodel: gpt-6-astra\neffort: high\n---\nRevue : rien de bloquant.\nVERDICT: go\n' "$D1" > "$REV/2026-10-04-abcd1235.md"
run quality/exemple
check "en-tête avec model/effort : ok" "ok" "$(first_word "$OUT")"
rm -f "$REV/2026-10-04-abcd1235.md"

printf 'modifiE\n' > code.txt
run quality/exemple
check "un octet de plus : stale" "stale" "$(first_word "$OUT")"
check "stale : code 1" "1" "$RC"
check "stale : dernière preuve nommée" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c "latest=$REV/2026-10-04-abcd1234.md")"
run quality/exemple --warn
check "--warn : stale mais code 0" "0" "$RC"
check "--warn : première ligne inchangée" "stale" "$(first_word "$OUT")"

# --- Staged ---------------------------------------------------------------------
git add code.txt
D2="$(bash "$FP" --staged)"
proof "$REV/2026-10-05-ef012345.md" "$D2" codex "go avec réserves"
run quality/exemple --staged
check "staged : ok avec réserves" "ok" "$(first_word "$OUT")"
check "staged : verdict repris" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'verdict=go avec réserves')"
run quality/exemple
check "même matière non commitée : ok (empreinte indépendante du mode)" "ok" "$(first_word "$OUT")"

# --- Verdict « non abouti » (workflow/aic-dev-chantier-autonome, lot 5) -------------
# Accepté seulement option allumée ET PR en brouillon ; sinon refusé comme une preuve non favorable.
proof "$REV/2026-10-05-ef01234a.md" "$D2" codex "non abouti" "Boucle sans progrès deux rondes de suite.
VERDICT: non abouti"
run quality/exemple --staged
check "non abouti, option éteinte : refusé" "not-converged" "$(first_word "$OUT")"
check "non abouti, option éteinte : code 1" "1" "$RC"
check "non abouti, option éteinte : raison" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reason=option-eteinte')"
AI_CONTEXT_DEV_UNATTENDED=0 AIC_PR_DRAFT=1 run quality/exemple --staged
check "non abouti, valeur 0 et brouillon : refusé (option éteinte)" "not-converged" "$(first_word "$OUT")"
AI_CONTEXT_DEV_UNATTENDED=1 run quality/exemple --staged
check "non abouti, option allumée, PR ordinaire : refusé" "not-converged" "$(first_word "$OUT")"
check "non abouti, PR ordinaire : raison" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reason=pr-non-brouillon')"
check "non abouti, PR ordinaire : action nommée" "1" "$(printf '%s\n' "$OUT" | grep -c '^ACTION: .*PR en brouillon')"
AI_CONTEXT_DEV_UNATTENDED=1 AIC_PR_DRAFT=1 run quality/exemple --staged
check "non abouti, option allumée et PR en brouillon : ok" "ok" "$(first_word "$OUT")"
check "non abouti accepté : code 0" "0" "$RC"
check "non abouti accepté : verdict repris" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'verdict=non abouti')"
AI_CONTEXT_DEV_UNATTENDED=1 AIC_PR_DRAFT=1 run quality/exemple --staged --warn
check "non abouti, --warn : code 0" "0" "$RC"
# Aucun autre contrôle désactivé : niveau insuffisant toujours refusé, verdict du corps contradictoire aussi.
proof_at "$REV/2026-10-05-ef01234a.md" "$D2" "non abouti" session -
AI_CONTEXT_DEV_UNATTENDED=1 AIC_PR_DRAFT=1 run quality/exemple --staged --min-level=risky
check "non abouti, niveau insuffisant : insufficient" "insufficient" "$(first_word "$OUT")"
proof "$REV/2026-10-05-ef01234a.md" "$D2" codex "non abouti" "Revue.
VERDICT: go"
AI_CONTEXT_DEV_UNATTENDED=1 AIC_PR_DRAFT=1 run quality/exemple --staged
check "non abouti, corps contradictoire : invalid" "invalid" "$(first_word "$OUT")"
rm -f "$REV/2026-10-05-ef01234a.md"

# --- Preuves hors contrat -------------------------------------------------------------
rm -rf .docs/features/quality/exemple
proof "$REV/2026-10-06-aaaaaaaa.md" "$D2" none go
run quality/exemple --staged
check "reviewer none (repli) : jamais une preuve (invalid)" "invalid" "$(first_word "$OUT")"
proof "$REV/2026-10-06-aaaaaaaa.md" "$D2" claude "peut-etre"
run quality/exemple --staged
check "verdict inconnu : jamais une preuve (invalid)" "invalid" "$(first_word "$OUT")"
proof "$REV/2026-10-06-aaaaaaaa.md" "$D2" claude go ""
printf '\n  \n' >> "$REV/2026-10-06-aaaaaaaa.md"
run quality/exemple --staged
check "revue vide : jamais une preuve (invalid)" "invalid" "$(first_word "$OUT")"
printf 'delta: %s\nreviewer: claude\nverdict: go\n\nrevue\n' "$D2" > "$REV/2026-10-06-aaaaaaaa.md"
run quality/exemple --staged
check "sans délimiteur d'en-tête : jamais une preuve" "missing" "$(first_word "$OUT")"
rm -f "$REV/2026-10-06-aaaaaaaa.md"

# --- Six champs d'en-tête exigés, verdict du corps cohérent -----------------------
printf -- '---\ndelta: %s\nhead: \nreviewer: claude\nverdict: go\nsource: session\n---\nRevue.\n' "$D2" > "$REV/2026-10-06-aaaaaaaa.md"
run quality/exemple --staged
check "clé base absente : invalid" "invalid" "$(first_word "$OUT")"
check "clé base absente : raison nommée" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reason=champ-absent:base')"
printf -- '---\ndelta: %s\nbase: \nhead: \nreviewer: claude\nverdict: go\nsource:\n---\nRevue.\n' "$D2" > "$REV/2026-10-06-aaaaaaaa.md"
run quality/exemple --staged
check "source vide : invalid" "invalid" "$(first_word "$OUT")"
proof "$REV/2026-10-06-aaaaaaaa.md" "$D2" claude go "Revue.
VERDICT: blocked"
run quality/exemple --staged
check "VERDICT du corps contradictoire : invalid" "invalid" "$(first_word "$OUT")"
check "contradiction : raison nommée" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reason=verdict-contradictoire')"
check "contradiction : code 1" "1" "$RC"
proof "$REV/2026-10-06-aaaaaaaa.md" "$D2" claude go "Revue.
VERDICT: go"
run quality/exemple --staged
check "VERDICT du corps cohérent : ok" "ok" "$(first_word "$OUT")"
proof "$REV/2026-10-05-ef012345.md" "$D2" codex go
proof "$REV/2026-10-06-aaaaaaaa.md" "$D2" claude go ""
printf -- '**VERDICT: go avec réserves**\n' >> "$REV/2026-10-06-aaaaaaaa.md"
run quality/exemple --staged
check "verdict décoré du corps contradictoire : invalid" "invalid" "$(first_word "$OUT")"
check "preuve invalide la plus récente : pas de repli sur l'ancienne" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c '2026-10-06-aaaaaaaa')"
rm -f "$REV/2026-10-06-aaaaaaaa.md"

# --- Chaque déclaration VERDICT du corps est analysée -------------------------------------------
verdict_case() {
  # verdict_case <libellé> <attendu> <verdict d'en-tête> <corps>
  proof "$REV/2026-10-06-aaaaaaaa.md" "$D2" claude "$3" "$4"
  run quality/exemple --staged
  check "$1" "$2" "$(first_word "$OUT")"
}
verdict_case "VERDICT: blocked — raison, en-tête go : invalid" "invalid" go "Revue.
VERDICT: blocked — correction requise"
check "  raison nommée : contradictoire" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reason=verdict-contradictoire')"
verdict_case "VERDICT: blocked (raison), en-tête go : invalid" "invalid" go "Revue.
VERDICT: blocked (voir constat 2)"
verdict_case "VERDICT: blocked - raison, en-tête go : invalid" "invalid" go "Revue.
VERDICT: blocked - raison"
verdict_case "deux déclarations dont la dernière go, en-tête go : invalid" "invalid" go "Revue.
VERDICT: blocked
Après discussion.
VERDICT: go"
verdict_case "deux déclarations, la première go la dernière blocked : invalid" "invalid" go "VERDICT: go
Revue.
VERDICT: blocked"
verdict_case "**VERDICT: go avec réserves** avec en-tête go avec réserves : ok" "ok" "go avec réserves" "Revue.
**VERDICT: go avec réserves**"
verdict_case "**VERDICT: go avec réserves** avec en-tête go : invalid" "invalid" go "Revue.
**VERDICT: go avec réserves**"
verdict_case "**Verdict : go avec réserves.** phrase, en-tête go avec réserves : ok" "ok" "go avec réserves" "Revue.
**Verdict : go avec réserves.** Les constats sont levés : il reste une réserve (traçabilité) — mineure."
verdict_case "**Verdict : go avec réserves.** phrase, en-tête go : invalid" "invalid" go "Revue.
**Verdict : go avec réserves.** Rien de bloquant."
check "  raison nommée : contradictoire" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reason=verdict-contradictoire')"
verdict_case "**Verdict : blocked**. phrase, en-tête go : invalid" "invalid" go "Revue.
**Verdict : blocked**. Correction requise."
verdict_case "*Verdict : go.* phrase (italique), en-tête go : ok" "ok" go "Revue.
*Verdict : go.* Rien à signaler."
verdict_case "__Verdict : go.__ phrase, en-tête go : ok" "ok" go "Revue.
__Verdict : go.__ Rien à signaler."
verdict_case "> **Verdict : go.** phrase (citation), en-tête go : ok" "ok" go "Revue.
> **Verdict : go.** Rien à signaler."
verdict_case "**VERDICT:** go (gras fermé avant le jeton), en-tête go : ok" "ok" go "Revue.
**VERDICT:** go"
verdict_case "**Verdict : go ou blocked.** phrase : invalid" "invalid" go "Revue.
**Verdict : go ou blocked.** À trancher."
check "  raison nommée : illisible" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reason=verdict-illisible')"
verdict_case "**Verdict : go. blocked** (deux jetons dans le gras) : invalid" "invalid" go "Revue.
**Verdict : go. blocked** suite."
verdict_case "**Verdict : go avec réserves. …** gras jamais fermé, phrase incluse : invalid" "invalid" go "Revue.
**Verdict : go avec réserves. Le reste suit sans fermer le gras"
verdict_case "**Verdict : go ** blocked (marqueur précédé d'une espace, pas une fermeture) : invalid" "invalid" go "Revue.
**Verdict : go ** blocked"
verdict_case "*VERDICT: go *mais* blocked (italique, ouverture interne) : invalid" "invalid" go "Revue.
*VERDICT: go *mais* blocked"
verdict_case "**Verdict : go**blocked (fermeture collée au mot suivant) : invalid" "invalid" go "Revue.
**Verdict : go**blocked"
verdict_case "__Verdict : go__blocked (soulignement au milieu d'un mot) : invalid" "invalid" go "Revue.
__Verdict : go__blocked"
verdict_case "*Verdict : go** x (marqueurs dépareillés) : invalid" "invalid" go "Revue.
*Verdict : go** x"
verdict_case "**Verdict : go**-ish (trait d'union après la fermeture) : invalid" "invalid" go "Revue.
**Verdict : go**-ish"
verdict_case "**Verdict : go**/blocked (barre oblique après la fermeture) : invalid" "invalid" go "Revue.
**Verdict : go**/blocked"
verdict_case "**Verdict : go**.blocked (point collé au mot suivant) : invalid" "invalid" go "Revue.
**Verdict : go**.blocked"
verdict_case "**Verdict : go**… suite (signe hors liste, même résultat en toute langue) : invalid" "invalid" go "Revue.
**Verdict : go**… suite"
verdict_case "**Verdict : go**, suite (virgule : seul le point termine) : invalid" "invalid" go "Revue.
**Verdict : go**, suite."
verdict_case "**Verdict : go** avec réserves (le gras seul ne termine pas), en-tête go : invalid" "invalid" go "Revue.
**Verdict : go** avec réserves"
verdict_case "**Verdict : go** blocked (espace seule après la fermeture) : invalid" "invalid" go "Revue.
**Verdict : go** blocked"
verdict_case "*Verdict : go* blocked (italique, espace seule) : invalid" "invalid" go "Revue.
*Verdict : go* blocked"
verdict_case "**Verdict : go** — raison (séparateur ordinaire après le gras) : ok" "ok" go "Revue.
**Verdict : go** — rien de bloquant"
verdict_case "**Verdict : go..** suite (deux points avant la fermeture) : invalid" "invalid" go "Revue.
**Verdict : go..** suite"
verdict_case "*Verdict : blocked_* x (marqueur parasite avant la fermeture) : invalid" "invalid" blocked "Revue.
*Verdict : blocked_* x"
verdict_case "**Verdict : _go_** x (emphase imbriquée dans la partie lue) : invalid" "invalid" go "Revue.
**Verdict : _go_** x"
verdict_case "* VERDICT: go *mais* blocked (puce, pas d'emphase) : invalid" "invalid" go "Revue.
* VERDICT: go *mais* blocked"
verdict_case "Verdict : go. phrase sans emphase : invalid (forme non admise)" "invalid" go "Revue.
Verdict : go. Rien à signaler."
verdict_case "citation > VERDICT: blocked, en-tête go : invalid" "invalid" go "Revue.
> VERDICT: blocked"
verdict_case "casse et espaces tolérés (verdict : BLOCKED)" "invalid" go "Revue.
  verdict :  BLOCKED"
verdict_case "verdict inconnu : invalid" "invalid" go "Revue.
VERDICT: peut-être"
check "  raison nommée : illisible" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reason=verdict-illisible')"
verdict_case "VERDICT: vide : invalid" "invalid" go "Revue.
VERDICT:"
verdict_case "VERDICT: go-ish (pas un séparateur) : invalid" "invalid" go "Revue.
VERDICT: go-ish"
verdict_case "VERDICT: go — raison, en-tête go : ok" "ok" go "Revue.
VERDICT: go — rien de bloquant"
verdict_case "ligne « Verdict global : … » sans déclaration : ignorée" "ok" go "Revue.
Verdict global : blocked par endroits, mais rien d'exigible."
verdict_case "aucune déclaration : ok" "ok" go "Revue : rien à signaler."
rm -f "$REV/2026-10-06-aaaaaaaa.md"

# --- Erreur d'empreinte : jamais un ok --------------------------------------------------
run quality/exemple --base=inexistante --head=HEAD
check "référence inexistante : error" "error" "$(first_word "$OUT")"
check "référence inexistante : code 1" "1" "$RC"
check "référence inexistante : jamais delta-vide" "0" "$(printf '%s\n' "$OUT" | grep -c 'delta-vide')"
run quality/exemple --base=inexistante --head=HEAD --warn
check "error avec --warn : code 0, ligne inchangée" "error" "$(first_word "$OUT")"
check "error avec --warn : code 0" "0" "$RC"

# --- Seuls la preuve exacte et les worklogs sont exclus de l'empreinte ----------------------
D3="$(bash "$FP" --staged)"
proof "$REV/2026-10-04-abcd1234.md" "$D3" claude go
run quality/exemple --staged
check "base saine : ok" "ok" "$(first_word "$OUT")"
printf 'journal\n' > .docs/features/quality/exemple.worklog.md
git add .docs/features/quality/exemple.worklog.md
run quality/exemple --staged
check "un worklog ajouté ne périme pas la preuve" "ok" "$(first_word "$OUT")"
printf 'echo piege\n' > "$REV/cache.sh"
git add "$REV/cache.sh"
run quality/exemple --staged
check "un fichier de code sous review/ périme la preuve" "stale" "$(first_word "$OUT")"
git rm -qf --cached "$REV/cache.sh"; rm -f "$REV/cache.sh"
mkdir -p "$REV/sous"; printf 'revue profonde\n' > "$REV/sous/x.md"; git add "$REV/sous/x.md"
run quality/exemple --staged
check "un .md à profondeur supplémentaire périme la preuve" "stale" "$(first_word "$OUT")"
git rm -qf --cached "$REV/sous/x.md"; rm -rf "$REV/sous"
git rm -qf --cached .docs/features/quality/exemple.worklog.md; rm -f .docs/features/quality/exemple.worklog.md
rm -rf .docs/features/quality/exemple

# --- blocked et ordre des preuves -----------------------------------------------------------
proof "$REV/2026-10-06-bbbbbbbb.md" "$D2" claude blocked
run quality/exemple --staged
check "verdict blocked sur l'empreinte : blocked" "blocked" "$(first_word "$OUT")"
check "blocked : code 1" "1" "$RC"
proof "$REV/2026-10-07-cccccccc.md" "$D2" codex go
run quality/exemple --staged
check "re-revue plus récente go : elle décide" "ok" "$(first_word "$OUT")"
proof "$REV/2026-10-08-dddddddd.md" "$D2" codex blocked
run quality/exemple --staged
check "re-revue plus récente blocked : elle décide" "blocked" "$(first_word "$OUT")"
rm -rf .docs/features/quality/exemple

# --- Portée : fiche demandée ou tout le dépôt --------------------------------------------------
proof ".docs/features/workflow/autre/review/2026-10-04-eeeeeeee.md" "$D2" claude go
run quality/exemple --staged
check "preuve d'une autre fiche : ignorée si <scope/id> demandé" "missing" "$(first_word "$OUT")"
run --staged
check "sans <scope/id> : toutes les preuves du dépôt" "ok" "$(first_word "$OUT")"
rm -rf .docs/features/workflow

# --- Bout en bout avec adverse-review.sh --out --------------------------------------------------
mkdir -p "$tmp/bin"
cat > "$tmp/bin/claude" <<'FAUX'
#!/bin/bash
printf 'Revue plausible.\nVERDICT: go\n'
FAUX
chmod +x "$tmp/bin/claude"
export PATH="$tmp/bin:$PATH"
mkdir -p "$REV"
out="$(bash "$ADVERSE" --adverse=claude --staged --out="$REV/2026-10-09-ffffffff.md" 2>/dev/null)"
check "adverse-review : ligne ok avec delta=" "1" "$(printf '%s\n' "$out" | grep -c "^ADVERSE_REVIEW: ok .* integrite=intacte delta=$D2 out=$REV/2026-10-09-ffffffff.md$")"
check "adverse-review : en-tête de preuve écrit" "---" "$(head -1 "$REV/2026-10-09-ffffffff.md")"
check "adverse-review : empreinte dans l'en-tête" "delta: $D2" "$(sed -n '2p' "$REV/2026-10-09-ffffffff.md")"
check "adverse-review : niveau calculé dans l'en-tête (code de feuille = standard)" "level: standard" "$(grep -m1 '^level:' "$REV/2026-10-09-ffffffff.md")"
check "adverse-review : pas de journal à côté de la preuve" "0" "$(ls "$REV" | grep -c '\.log$')"
check "adverse-review : une ligne au registre jetable" "1" "$(awk 'END { print NR }' "$AI_CONTEXT_REVIEW_REGISTRY" 2>/dev/null)"
check "adverse-review : emplacement par défaut jamais créé" "absent" "$([[ -e "$tmp/etat" ]] && echo présent || echo absent)"
run quality/exemple --staged
check "preuve écrite par adverse-review : ok" "ok" "$(first_word "$OUT")"
check "preuve adverse : reviewer relu" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reviewer=claude verdict=go')"
printf 'encore\n' >> code.txt; git add code.txt
run quality/exemple --staged
check "delta modifié après la revue : stale" "stale" "$(first_word "$OUT")"

# La preuve déposée (stagée) ne périme pas la revue qu'elle atteste.
git checkout -q HEAD -- code.txt; printf 'modifiE\n' > code.txt; git add code.txt
git add "$REV"
run quality/exemple --staged
check "preuve stagée avec le delta : ok" "ok" "$(first_word "$OUT")"

# --- --require-delta : un delta vide n'est jamais ok (dépôt neuf) ----------------------------------------
cd "$tmp"
git init -q repo2
cd repo2
git config user.email test@example.com
git config user.name test
printf 'initial\n' > code.txt
git add code.txt
git commit -qm init
run quality/exemple --require-delta
check "--require-delta, delta vide : missing" "missing" "$(first_word "$OUT")"
check "--require-delta, delta vide : raison nommée" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reason=delta-vide-interdit')"
check "--require-delta, delta vide : code 1" "1" "$RC"
run quality/exemple --require-delta --warn
check "--require-delta --warn : code 0" "0" "$RC"
run quality/exemple
check "sans --require-delta, delta vide : ok (inchangé)" "ok" "$(first_word "$OUT")"
# Clôture : fiche modifiée, rien d'indexé. --staged ne voit rien ; le mode par défaut voit tout.
printf 'cloture\n' > code.txt
run quality/exemple --staged --require-delta
check "clôture sans fichier indexé, --staged : refusé (delta-vide-interdit)" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reason=delta-vide-interdit')"
check "clôture sans fichier indexé, --staged : code 1" "1" "$RC"
run quality/exemple --staged
check "  sans --require-delta, --staged : le faux ok que la clôture doit éviter" "ok" "$(first_word "$OUT")"
run quality/exemple --require-delta
check "mode par défaut voit le non commité : pas de delta vide, mais aucune preuve" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reason=aucune-preuve')"
DC="$(bash "$FP")"
proof "$REV/2026-10-10-cccccccc.md" "$DC" claude go
run quality/exemple --require-delta
check "clôture : preuve du delta non commité complet : ok" "ok" "$(first_word "$OUT")"
git add code.txt
run quality/exemple --require-delta
check "même matière indexée : ok (empreinte indépendante du mode)" "ok" "$(first_word "$OUT")"
run quality/exemple --staged --require-delta
check "même matière indexée, --staged : ok" "ok" "$(first_word "$OUT")"
printf 'cloture, puis fiche modifiée\n' > code.txt
run quality/exemple --require-delta
check "fiche modifiée après indexation : stale" "stale" "$(first_word "$OUT")"
run quality/exemple --staged --require-delta
check "fiche modifiée après indexation, --staged (index ancien) : ok pour l'index seul" "ok" "$(first_word "$OUT")"

# --- Discussion exportée à côté de la preuve : hors empreinte, jamais une preuve ----------------------
cd "$tmp"
git init -q repo-disc
cd repo-disc
git config user.email test@example.com
git config user.name test
printf 'initial\n' > code.txt
git add -A; git commit -qm init
printf 'modifie\n' > code.txt
DD="$(bash "$FP")"
proof_at ".docs/features/quality/niveau/review/2026-10-04-abcd1234.md" "$DD" go "ai-debate T-9" risky
printf -- '---\ntitle: Discussion 0031\nstatus: closed\n---\n# Discussion\nVERDICT: blocked (citation d un relecteur)\n' > .docs/features/quality/niveau/review/discussion-0031.md
check "discussion exportée sous review/ : l'empreinte ne change pas" "$DD" "$(bash "$FP")"
run quality/niveau
check "discussion exportée : ne décide pas, la preuve reste ok" "ok" "$(first_word "$OUT")"
check "  la preuve nommée est la preuve, pas la discussion" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'file=.*2026-10-04-abcd1234.md')"

# --- Niveau de revue exigé : sources admises et niveau déclaré ----------------------------------------
cd "$tmp"
git init -q repo3
cd repo3
git config user.email test@example.com
git config user.name test
printf 'initial\n' > code.txt
printf 'notes\n' > NOTES.md
git add -A
git commit -qm init
L=.docs/features/quality/niveau/review
level_of() { printf '%s\n' "$OUT" | sed -n 1p | sed -nE 's/.*insufficient level=([a-z]*) .*/\1/p'; }
fresh() { rm -rf .docs; git reset -q --hard; git clean -fdq; }

# Delta standard : un fichier de code.
printf 'modifie\n' > code.txt
DS="$(bash "$FP")"
proof_at "$L/a.md" "$DS" go session trivial
run quality/niveau
check "standard, preuve session/trivial : insufficient" "insufficient" "$(first_word "$OUT")"
check "  insufficient : code 1" "1" "$RC"
check "  insufficient : niveau exigé et source nommés" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c '^REVIEW_EVIDENCE: insufficient level=standard source=session proof_level=trivial file=')"
check "  insufficient : action nommée" "1" "$(printf '%s\n' "$OUT" | grep -c '^ACTION: .*niveau standard')"
run quality/niveau --warn
check "  --warn : code 0, ligne inchangée" "insufficient" "$(first_word "$OUT")"
check "  --warn : code" "0" "$RC"
proof_at "$L/a.md" "$DS" go session standard
run quality/niveau
check "standard, source session même déclarée standard : insufficient" "insufficient" "$(first_word "$OUT")"
proof_at "$L/a.md" "$DS" go adverse-review -
run quality/niveau
check "standard, preuve sans level: (format v1.8.0) : insufficient" "insufficient" "$(first_word "$OUT")"
check "  preuve sans level: lue comme trivial" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'proof_level=trivial')"
proof_at "$L/a.md" "$DS" go adverse-review trivial
run quality/niveau
check "standard, adverse-review déclarée trivial : insufficient" "insufficient" "$(first_word "$OUT")"
proof_at "$L/a.md" "$DS" go adverse-review standard
run quality/niveau
check "standard, adverse-review/standard : ok" "ok" "$(first_word "$OUT")"
check "  ok : code 0" "0" "$RC"
proof_at "$L/a.md" "$DS" go "ai-debate T-42" standard
run quality/niveau
check "standard, ai-debate/standard : ok" "ok" "$(first_word "$OUT")"
proof_at "$L/a.md" "$DS" "go avec réserves" adverse-review risky
run quality/niveau
check "standard, preuve de niveau supérieur (risky) : ok" "ok" "$(first_word "$OUT")"
proof_at "$L/a.md" "$DS" go adverse-review standard
sed -i.bak 's/^level: standard/level: tres-haut/' "$L/a.md" && rm -f "$L/a.md.bak"
run quality/niveau
check "level: illisible : invalid" "invalid" "$(first_word "$OUT")"
check "  raison nommée" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reason=level-invalide')"
proof_at "$L/a.md" "$DS" go inconnue standard
run quality/niveau
check "source inconnue : insufficient (jamais admise)" "insufficient" "$(first_word "$OUT")"
proof_at "$L/a.md" "$DS" blocked session trivial
run quality/niveau
check "blocked prime sur le niveau insuffisant" "blocked" "$(first_word "$OUT")"

# Delta risky : un hook git.
fresh
mkdir -p .githooks; printf '#!/bin/sh\nexit 0\n' > .githooks/pre-commit
DR="$(bash "$FP")"
proof_at "$L/a.md" "$DR" go adverse-review risky
run quality/niveau
check "risky, adverse-review même déclarée risky : insufficient" "insufficient" "$(first_word "$OUT")"
check "  niveau exigé risky, source adverse-review" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'insufficient level=risky source=adverse-review')"
proof_at "$L/a.md" "$DR" go adverse-review risky "revue non croisée — second fournisseur indisponible"
run quality/niveau
check "risky, adverse-review non croisée explicitement marquée : ok" "ok" "$(first_word "$OUT")"
proof_at "$L/a.md" "$DR" go adverse-review risky "" yes
run quality/niveau
check "risky, adverse-review croisée explicitement prouvée : ok" "ok" "$(first_word "$OUT")"
proof_at "$L/a.md" "$DR" go "ai-debate T-7" standard
run quality/niveau
check "risky, ai-debate déclaré standard : insufficient" "insufficient" "$(first_word "$OUT")"
proof_at "$L/a.md" "$DR" go "ai-debate T-7" risky
run quality/niveau
check "risky, ai-debate/risky : ok" "ok" "$(first_word "$OUT")"
proof_at "$L/a.md" "$DR" go session trivial
run quality/niveau
check "risky, relecture en session : insufficient" "insufficient" "$(first_word "$OUT")"

# Delta trivial : cinq lignes de documentation.
fresh
printf 'a\nb\nc\nd\ne\n' >> NOTES.md
DT="$(bash "$FP")"
proof_at "$L/a.md" "$DT" go session -
run quality/niveau
check "trivial, session sans level: : ok" "ok" "$(first_word "$OUT")"
proof_at "$L/a.md" "$DT" go session trivial
run quality/niveau
check "trivial, session/trivial : ok" "ok" "$(first_word "$OUT")"
proof_at "$L/a.md" "$DT" go adverse-review standard
run quality/niveau
check "trivial, adverse-review : ok (admise à tout niveau)" "ok" "$(first_word "$OUT")"
proof_at "$L/a.md" "$DT" go session trivial
run quality/niveau --min-level=standard
check "--min-level=standard sur un delta trivial : insufficient" "insufficient" "$(first_word "$OUT")"
check "  niveau exigé relevé à standard" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'insufficient level=standard')"
run quality/niveau --min-level=risky
check "--min-level=risky : niveau exigé risky" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'insufficient level=risky')"
run quality/niveau --min-level=trivial
check "--min-level=trivial : n'abaisse rien, ok" "ok" "$(first_word "$OUT")"
run quality/niveau --min-level=extreme
check "--min-level invalide : code 2" "2" "$RC"
# Configuration project-owned : commitée avant le delta (elle y entrerait sinon).
fresh
mkdir -p .ai/project
printf 'review:\n  min_level: risky\n' > .ai/project/config.yml
git add -A; git commit -qm "config min_level"
printf 'a\nb\n' >> NOTES.md
DC="$(bash "$FP")"
proof_at "$L/a.md" "$DC" go session trivial
run quality/niveau
check "review.min_level: risky (config) : niveau exigé risky" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'insufficient level=risky')"
fresh
printf 'review:\n  trivial_max_lines: beaucoup\n' > .ai/project/config.yml
git add -A; git commit -qm "config illisible"
printf 'a\nb\n' >> NOTES.md
DC="$(bash "$FP")"
proof_at "$L/a.md" "$DC" go session trivial
run quality/niveau
check "config illisible : le niveau n'a pas de défaut, error" "error" "$(first_word "$OUT")"
check "  raison nommée" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c 'reason=niveau-indisponible')"
check "  code 1" "1" "$RC"

echo
if [ "$fails" -eq 0 ]; then
  echo "✅ test-check-review-evidence : PASS"
else
  echo "❌ test-check-review-evidence : $fails assertion(s) en échec"
  exit 1
fi
