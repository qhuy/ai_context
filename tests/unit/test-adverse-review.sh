#!/bin/bash
# Contrat adverse-review.sh : le repli est toujours un succès (code 0) et nommé,
# le verdict de la revue est vérifiable, et toute modification du dépôt pendant
# la revue est signalée sur la ligne de statut.

set -euo pipefail

cd "$(dirname "$0")/../.."
SCRIPT="$PWD/.ai/scripts/adverse-review.sh"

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

reason_of() { echo "$1" | sed -n 's/.*reason=\([a-z-]*\).*/\1/p'; }

# --- Replis sur le dépôt courant -------------------------------------------
out="$(AI_CONTEXT_ADVERSE_REVIEW=0 bash "$SCRIPT" --adverse=codex 2>/dev/null)"; rc=$?
check "opt-out : code retour 0" "0" "$rc"
check "opt-out : raison nommée" "opt-out" "$(reason_of "$out")"

out="$(bash "$SCRIPT" --adverse=self 2>/dev/null)"; rc=$?
check "--adverse=self : code retour 0" "0" "$rc"
check "--adverse=self : raison nommée" "demande-explicite" "$(reason_of "$out")"

out="$(PATH=/usr/bin:/bin bash "$SCRIPT" --adverse=codex 2>/dev/null)"; rc=$?
check "binaire absent : code retour 0" "0" "$rc"
check "binaire absent : raison nommée" "binaire-absent" "$(reason_of "$out")"

rc=0; bash "$SCRIPT" --argument-inconnu >/dev/null 2>&1 || rc=$?
check "argument inconnu : erreur d'usage" "2" "$rc"

rc=0; bash "$SCRIPT" --adverse=pipo >/dev/null 2>&1 || rc=$?
check "--adverse invalide : erreur d'usage" "2" "$rc"

out="$(env -u CLAUDECODE -u CLAUDE_CODE_ENTRYPOINT -u CODEX_SANDBOX -u CODEX_HOME \
  bash "$SCRIPT" 2>/dev/null)"; rc=$?
check "hôte indéterminé : code retour 0" "0" "$rc"
check "hôte indéterminé : raison nommée" "host-inconnu" "$(reason_of "$out")"

# --- Dépôt jetable : delta vide et reviewer qui écrit ----------------------
tmp="$(mktemp -d /tmp/aic-adverse-review-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT

git init -q "$tmp/repo"
cd "$tmp/repo"
git config user.email test@example.com
git config user.name test
printf 'contenu initial\n' > suivi.txt
git add suivi.txt
git commit -qm "init"

# Faux reviewer paramétrable, posé AVANT tout scénario : le script vérifie la
# présence du binaire avant le périmètre, donc un poste sans CLI adverse ferait
# échouer le cas « delta vide » sur `binaire-absent`.
mkdir -p "$tmp/bin"
cat > "$tmp/bin/claude" <<'FAUX'
#!/bin/bash
[ -n "${FAUX_ECRIT:-}" ] && printf 'reecrit par le reviewer\n' > "$FAUX_ECRIT"
# Modifie la seule version indexée : contenu du worktree restauré derrière,
# donc ni `git status --short` ni `git diff HEAD` ne bougent.
if [ -n "${FAUX_STAGE:-}" ]; then
  garde="$(cat "$FAUX_STAGE")"
  printf 'staged par le reviewer\n' > "$FAUX_STAGE"
  git add "$FAUX_STAGE"
  printf '%s\n' "$garde" > "$FAUX_STAGE"
fi
printf '%s\n' "${FAUX_SORTIE:-Revue plausible.
VERDICT: go}"
if [ -n "${FAUX_ENFANT:-}" ]; then
  if [ -n "${FAUX_ENFANT_SOURD:-}" ]; then
    bash -c 'trap "" TERM; sleep 120' & echo "$!" > "$FAUX_ENFANT"
  else
    sleep 120 & echo "$!" > "$FAUX_ENFANT"
  fi
  sleep 120
fi
exit "${FAUX_RC:-0}"
FAUX
chmod +x "$tmp/bin/claude"
export PATH="$tmp/bin:$PATH"

out="$(bash "$SCRIPT" --adverse=claude 2>/dev/null)"; rc=$?
check "delta vide : code retour 0" "0" "$rc"
check "delta vide : raison nommée" "delta-vide" "$(reason_of "$out")"

rc=0; bash "$SCRIPT" --adverse=claude --timeout=0 >/dev/null 2>&1 || rc=$?
check "timeout nul : erreur d'usage" "2" "$rc"
rc=0; bash "$SCRIPT" --adverse=claude --timeout=abc >/dev/null 2>&1 || rc=$?
check "timeout non numérique : erreur d'usage" "2" "$rc"

# Delta réel pour les scénarios suivants.
printf 'modifie avant la revue\n' > suivi.txt
printf 'non suivi avant la revue\n' > non-suivi.txt

# Le reviewer réécrit un fichier déjà modifié : `git status --short` est
# identique, seule l'empreinte de contenu détecte l'altération.
status_before="$(git status --short)"
out="$(FAUX_ECRIT=suivi.txt bash "$SCRIPT" --adverse=claude --out="$tmp/rev.md" 2>/dev/null)"; rc=$?
integrite_of() { echo "$1" | sed -n 's/.*integrite=\([a-z]*\).*/\1/p'; }
check "reviewer qui écrit : code retour 0" "0" "$rc"
check "reviewer qui écrit : intégrité signalée" "modifiee" "$(integrite_of "$out")"
check "reviewer qui écrit : git status seul ne voit rien" "$status_before" "$(git status --short)"

# Modification de la seule version indexée d'un fichier déjà `MM`.
printf 'contenu worktree\n' > suivi.txt; git add suivi.txt
printf 'divergence worktree\n' > suivi.txt
status_before="$(git status --short)"
out="$(FAUX_STAGE=suivi.txt bash "$SCRIPT" --adverse=claude 2>/dev/null)"
check "index seul modifié : détecté" "modifiee" "$(integrite_of "$out")"
check "index seul modifié : git status seul ne voit rien" "$status_before" "$(git status --short)"

git checkout -q -- suivi.txt 2>/dev/null || true
printf 'modifie proprement\n' > suivi.txt
git add suivi.txt 2>/dev/null || true

# Le reviewer écrit PUIS échoue : le signal d'intégrité prime sur le repli
# ordinaire, sinon l'écriture passe inaperçue.
out="$(FAUX_ECRIT=suivi.txt FAUX_RC=1 bash "$SCRIPT" --adverse=claude 2>/dev/null)"
check "écriture puis échec : repli sur l'échec" "erreur-appel" "$(reason_of "$out")"

# Sortie non vide mais sans ligne de verdict : ce n'est pas une revue.
out="$(FAUX_SORTIE="Je n ai pas pu analyser le depot." bash "$SCRIPT" --adverse=claude 2>/dev/null)"
check "sortie sans verdict : rejetée" "sortie-incomplete" "$(reason_of "$out")"

# Une phrase contenant le mot « verdict » n'est pas un verdict.
out="$(FAUX_SORTIE="Je ne peux pas rendre de verdict." bash "$SCRIPT" --adverse=claude 2>/dev/null)"
check "négation contenant 'verdict' : rejetée" "sortie-incomplete" "$(reason_of "$out")"

verdict_of() { echo "$1" | sed -n 's/.*verdict=\(.*\) integrite=.*/\1/p'; }
out="$(FAUX_SORTIE="Analyse.
VERDICT: blocked" bash "$SCRIPT" --adverse=claude 2>/dev/null)"
check "verdict blocked : reconnu" "blocked" "$(verdict_of "$out")"
out="$(FAUX_SORTIE="Analyse.
VERDICT: go avec réserves" bash "$SCRIPT" --adverse=claude 2>/dev/null)"
check "verdict avec réserves : reconnu" "go avec réserves" "$(verdict_of "$out")"

# Contenu ajouté après le verdict : réponse hors contrat.
out="$(FAUX_SORTIE="Analyse.
VERDICT: go
Erreur : revue interrompue" bash "$SCRIPT" --adverse=claude 2>/dev/null)"
check "texte après le verdict : rejeté" "sortie-incomplete" "$(reason_of "$out")"

# Sortie entièrement blanche : repli nommé, jamais une sortie en erreur.
out="$(FAUX_SORTIE="$(printf ' \n\t\n ')" bash "$SCRIPT" --adverse=claude 2>/dev/null)"; rc=$?
check "sortie blanche : code retour 0" "0" "$rc"
check "sortie blanche : repli nommé" "sortie-incomplete" "$(reason_of "$out")"

# Provider VCS non git : repli nommé, jamais une sortie en erreur nue.
out="$(AI_CONTEXT_VCS_PROVIDER=tfvc bash "$SCRIPT" --adverse=claude 2>/dev/null)"; rc=$?
check "provider non git : code retour 0" "0" "$rc"
check "provider non git : repli nommé" "provider-non-supporte" "$(reason_of "$out")"

# TMPDIR interne au worktree : les artefacts ne doivent pas fausser le relevé.
mkdir -p "$PWD/tmp-interne"
out="$(TMPDIR="$PWD/tmp-interne" bash "$SCRIPT" --adverse=claude 2>/dev/null)"
check "TMPDIR dans le worktree : intégrité intacte" "intacte" "$(integrite_of "$out")"
rm -rf "$PWD/tmp-interne"

# Destination --out inaccessible : code d'usage explicite, pas un abandon muet.
rc=0; bash "$SCRIPT" --adverse=claude --out=/repertoire/inexistant/x.md >/dev/null 2>&1 || rc=$?
check "--out inaccessible : erreur d'usage" "2" "$rc"

# Timeout : l'enfant lancé par le reviewer ne doit pas survivre à la borne.
pidfile="$tmp/enfant.pid"
out="$(FAUX_ENFANT="$pidfile" bash "$SCRIPT" --adverse=claude --timeout=2 2>/dev/null)"
check "timeout : raison nommée" "timeout" "$(reason_of "$out")"
sleep 1
if [ -f "$pidfile" ]; then
  enfant="$(cat "$pidfile")"
  check "timeout : enfant du reviewer arrêté" "mort" \
    "$(kill -0 "$enfant" 2>/dev/null && echo vivant || echo mort)"
  kill "$enfant" 2>/dev/null || true
fi

# Descendant qui ignore SIGTERM : le délai de grâce doit être suivi d'un SIGKILL.
pidfile2="$tmp/enfant-sourd.pid"
out="$(FAUX_ENFANT="$pidfile2" FAUX_ENFANT_SOURD=1 KILL_GRACE=2 \
  bash "$SCRIPT" --adverse=claude --timeout=2 2>/dev/null)"
check "timeout : raison nommée (enfant sourd)" "timeout" "$(reason_of "$out")"
if [ -f "$pidfile2" ]; then
  sourd="$(cat "$pidfile2")"
  check "timeout : enfant sourd à SIGTERM tué" "mort" \
    "$(kill -0 "$sourd" 2>/dev/null && echo vivant || echo mort)"
  kill -KILL "$sourd" 2>/dev/null || true
fi

# Destination interne au dépôt : ne doit pas déclencher de faux positif.
out="$(bash "$SCRIPT" --adverse=claude --out="rapport-revue.md" 2>/dev/null)"
check "sortie dans le dépôt : acceptée" "" "$(reason_of "$out")"
check "sortie dans le dépôt : intégrité intacte" "intacte" "$(integrite_of "$out")"
check "sortie dans le dépôt : fichier écrit" "0" "$([ -s rapport-revue.md ] && echo 0 || echo 1)"

cd - >/dev/null

echo
if [ "$fails" -eq 0 ]; then
  echo "✅ test-adverse-review : PASS"
else
  echo "❌ test-adverse-review : $fails assertion(s) en échec"
  exit 1
fi
