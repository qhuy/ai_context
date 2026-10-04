#!/bin/bash
# Contrat check-review-evidence.sh : une revue ne vaut que pour l'empreinte
# exacte qu'elle porte ; missing / stale / blocked ne valent jamais preuve ;
# le fichier écrit par adverse-review.sh --out est directement lisible.

set -euo pipefail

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
first_word() { printf '%s\n' "$1" | head -1 | sed -n 's/^REVIEW_EVIDENCE: \([a-z]*\).*/\1/p'; }
run() { local rc=0; OUT="$(bash "$CHECK" "$@" 2>/dev/null)" || rc=$?; RC=$rc; }

tmp="$(mktemp -d /tmp/aic-review-evidence-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT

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
  mkdir -p "$(dirname "$1")"
  {
    printf -- '---\ndelta: %s\nbase: \nhead: \nreviewer: %s\nverdict: %s\nsource: session\n---\n' "$2" "$3" "$4"
    printf '%s\n' "${5-Revue : rien de bloquant.}"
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
check "preuve valide : fichier nommé" "1" "$(printf '%s\n' "$OUT" | head -1 | grep -c "file=$REV/2026-10-04-abcd1234.md reviewer=claude verdict=go")"
run quality/exemple --staged
check "preuve d'un autre périmètre (rien de stagé) : delta vide" "ok" "$(first_word "$OUT")"

printf 'modifiE\n' > code.txt
run quality/exemple
check "un octet de plus : stale" "stale" "$(first_word "$OUT")"
check "stale : code 1" "1" "$RC"
check "stale : dernière preuve nommée" "1" "$(printf '%s\n' "$OUT" | head -1 | grep -c "latest=$REV/2026-10-04-abcd1234.md")"
run quality/exemple --warn
check "--warn : stale mais code 0" "0" "$RC"
check "--warn : première ligne inchangée" "stale" "$(first_word "$OUT")"

# --- Staged ---------------------------------------------------------------------
git add code.txt
D2="$(bash "$FP" --staged)"
proof "$REV/2026-10-05-ef012345.md" "$D2" codex "go avec réserves"
run quality/exemple --staged
check "staged : ok avec réserves" "ok" "$(first_word "$OUT")"
check "staged : verdict repris" "1" "$(printf '%s\n' "$OUT" | head -1 | grep -c 'verdict=go avec réserves')"
run quality/exemple
check "même matière non commitée : ok (empreinte indépendante du mode)" "ok" "$(first_word "$OUT")"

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
check "clé base absente : raison nommée" "1" "$(printf '%s\n' "$OUT" | head -1 | grep -c 'reason=champ-absent:base')"
printf -- '---\ndelta: %s\nbase: \nhead: \nreviewer: claude\nverdict: go\nsource:\n---\nRevue.\n' "$D2" > "$REV/2026-10-06-aaaaaaaa.md"
run quality/exemple --staged
check "source vide : invalid" "invalid" "$(first_word "$OUT")"
proof "$REV/2026-10-06-aaaaaaaa.md" "$D2" claude go "Revue.
VERDICT: blocked"
run quality/exemple --staged
check "VERDICT du corps contradictoire : invalid" "invalid" "$(first_word "$OUT")"
check "contradiction : raison nommée" "1" "$(printf '%s\n' "$OUT" | head -1 | grep -c 'reason=verdict-contradictoire')"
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
check "preuve invalide la plus récente : pas de repli sur l'ancienne" "1" "$(printf '%s\n' "$OUT" | head -1 | grep -c '2026-10-06-aaaaaaaa')"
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
check "  raison nommée : contradictoire" "1" "$(printf '%s\n' "$OUT" | head -1 | grep -c 'reason=verdict-contradictoire')"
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
verdict_case "citation > VERDICT: blocked, en-tête go : invalid" "invalid" go "Revue.
> VERDICT: blocked"
verdict_case "casse et espaces tolérés (verdict : BLOCKED)" "invalid" go "Revue.
  verdict :  BLOCKED"
verdict_case "verdict inconnu : invalid" "invalid" go "Revue.
VERDICT: peut-être"
check "  raison nommée : illisible" "1" "$(printf '%s\n' "$OUT" | head -1 | grep -c 'reason=verdict-illisible')"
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
check "adverse-review : pas de journal à côté de la preuve" "0" "$(ls "$REV" | grep -c '\.log$')"
run quality/exemple --staged
check "preuve écrite par adverse-review : ok" "ok" "$(first_word "$OUT")"
check "preuve adverse : reviewer relu" "1" "$(printf '%s\n' "$OUT" | head -1 | grep -c 'reviewer=claude verdict=go')"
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
check "--require-delta, delta vide : raison nommée" "1" "$(printf '%s\n' "$OUT" | head -1 | grep -c 'reason=delta-vide-interdit')"
check "--require-delta, delta vide : code 1" "1" "$RC"
run quality/exemple --require-delta --warn
check "--require-delta --warn : code 0" "0" "$RC"
run quality/exemple
check "sans --require-delta, delta vide : ok (inchangé)" "ok" "$(first_word "$OUT")"
# Clôture : fiche modifiée, rien d'indexé. --staged ne voit rien ; le mode par défaut voit tout.
printf 'cloture\n' > code.txt
run quality/exemple --staged --require-delta
check "clôture sans fichier indexé, --staged : refusé (delta-vide-interdit)" "1" "$(printf '%s\n' "$OUT" | head -1 | grep -c 'reason=delta-vide-interdit')"
check "clôture sans fichier indexé, --staged : code 1" "1" "$RC"
run quality/exemple --staged
check "  sans --require-delta, --staged : le faux ok que la clôture doit éviter" "ok" "$(first_word "$OUT")"
run quality/exemple --require-delta
check "mode par défaut voit le non commité : pas de delta vide, mais aucune preuve" "1" "$(printf '%s\n' "$OUT" | head -1 | grep -c 'reason=aucune-preuve')"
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

cd - >/dev/null
echo
if [ "$fails" -eq 0 ]; then
  echo "✅ test-check-review-evidence : PASS"
else
  echo "❌ test-check-review-evidence : $fails assertion(s) en échec"
  exit 1
fi
