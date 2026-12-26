#!/bin/bash
# test-check-shims-dynamic-agents.sh — core/agents-md-shim-canonical.
#
# Verrouille le contrat: check-shims lit les agents actives depuis
# .copier-answers.yml et echoue si un shim active manque.
#
# Les fixtures utilisent volontairement `gemini`, DEPRECIE en v1.0 : ce test
# verrouille les deux moities du contrat de deprecation —
#   - un GEMINI.md residuel (projet pre-v1.0) reste VALIDE normalement ;
#   - un GEMINI.md ABSENT ne fait PAS echouer le check (aucun artefact n'est plus
#     rendu pour cet agent), contrairement a un agent actif non deprecie.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-shims-agents.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() {
  echo "X $*" >&2
  exit 1
}

make_repo() {
  local d="$1"
  local rule

  mkdir -p "$d/.ai/scripts" "$d/.ai/rules" "$d/.ai/quality" "$d/.ai/workflows"
  cp "$repo_root/.ai/scripts/check-shims.sh" "$d/.ai/scripts/check-shims.sh"
  cp "$repo_root/.ai/index.md" "$d/.ai/index.md"
  cp "$repo_root/.ai/reminder.md" "$d/.ai/reminder.md"
  cp "$repo_root/.ai/context-ignore.md" "$d/.ai/context-ignore.md"
  cp "$repo_root/.ai/modules.tsv" "$d/.ai/modules.tsv"
  cp "$repo_root/.ai/rules/utility-reuse.md" "$d/.ai/rules/utility-reuse.md"
  cp "$repo_root/.ai/quality/QUALITY_GATE.md" "$d/.ai/quality/QUALITY_GATE.md"
  for rule in core quality workflow product; do
    cp "$repo_root/.ai/rules/$rule.md" "$d/.ai/rules/$rule.md"
  done
  printf '# feature-new\n' > "$d/.ai/workflows/feature-new.md"

  cat > "$d/AGENTS.md" <<'MD'
# AGENTS.md
> **Tu DOIS lire [`.ai/index.md`](.ai/index.md) avant toute action.**

Hard rules :
- Un scope primaire par tache ; cross-scope => HANDOFF.
- Avant DONE : quality gate + docs impactees.

Source unique : `.ai/`.
MD
}

write_claude() {
  cat > "$1/CLAUDE.md" <<'MD'
# CLAUDE.md
> **Tu DOIS lire [`.ai/index.md`](.ai/index.md) avant toute action.**

@AGENTS.md
MD
}

write_gemini() {
  cat > "$1/GEMINI.md" <<'MD'
# GEMINI.md
> **Tu DOIS lire [`.ai/index.md`](.ai/index.md) avant toute action.**

@AGENTS.md
MD
}

write_copilot() {
  mkdir -p "$1/.github"
  cat > "$1/.github/copilot-instructions.md" <<'MD'
# Copilot Instructions
> **Tu DOIS lire [`../.ai/index.md`](../.ai/index.md) avant toute action.**

Hard rules :
- Un scope primaire par tache ; cross-scope => HANDOFF.
MD
}

write_skill() {
  local d="$1"
  local root="$2"
  local name="${3:-aic-demo}"

  mkdir -p "$d/$root/$name"
  cat > "$d/$root/$name/SKILL.md" <<'MD'
# Skill demo

Référence interne : .ai/workflows/feature-new.md
MD
  cat > "$d/$root/$name/workflow.md" <<'MD'
# Workflow demo

Voir .ai/workflows/feature-new.md.
MD
}

repo_fallback="$tmp/fallback"
make_repo "$repo_fallback"
write_claude "$repo_fallback"
(
  cd "$repo_fallback"
  out="$(bash .ai/scripts/check-shims.sh 2>&1)" \
    || { echo "$out"; fail "fallback sans .copier-answers.yml devrait passer"; }
  grep -q "Shims (2 fichiers)" <<<"$out" \
    || { echo "$out"; fail "fallback doit verifier AGENTS.md + CLAUDE.md"; }
)

repo_multi="$tmp/multi"
make_repo "$repo_multi"
write_claude "$repo_multi"
write_gemini "$repo_multi"
write_copilot "$repo_multi"
cat > "$repo_multi/.copier-answers.yml" <<'YAML'
agents:
  - claude
  - codex
  - cursor
  - gemini
  - copilot
YAML
(
  cd "$repo_multi"
  out="$(bash .ai/scripts/check-shims.sh 2>&1)" \
    || { echo "$out"; fail "agents actives avec shims presents devrait passer"; }
  grep -q "Shims (4 fichiers)" <<<"$out" \
    || { echo "$out"; fail "agents actives doivent verifier AGENTS/CLAUDE/GEMINI/Copilot"; }
)

# Shim d'un agent ACTIF et non deprecie absent => echec (contrat principal).
# On utilise claude : `pending` au registre natif, donc son shim reste requis.
rm "$repo_multi/CLAUDE.md"
(
  cd "$repo_multi"
  set +e
  out="$(bash .ai/scripts/check-shims.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] \
    || { echo "$out"; fail "CLAUDE.md manquant devrait faire echouer check-shims"; }
  grep -q "CLAUDE.md manquant" <<<"$out" \
    || { echo "$out"; fail "message attendu pour le shim Claude manquant"; }
)
write_claude "$repo_multi"

# Shim d'un agent DEPRECIE absent => PAS d'echec (contrat v1.0). `gemini` reste une
# valeur acceptee pour ne pas faire reinitialiser la reponse `agents` entiere au
# defaut chez un consommateur existant, mais aucun artefact n'est plus rendu :
# exiger GEMINI.md casserait tout projet mis a jour vers v1.0.
rm "$repo_multi/GEMINI.md"
(
  cd "$repo_multi"
  out="$(bash .ai/scripts/check-shims.sh 2>&1)" \
    || { echo "$out"; fail "GEMINI.md absent ne doit PAS echouer : gemini est deprecie en v1.0"; }
  grep -q "gemini : agent déprécié" <<<"$out" \
    || { echo "$out"; fail "check-shims doit annoncer explicitement que gemini est deprecie"; }
)

repo_flow="$tmp/flow"
make_repo "$repo_flow"
write_claude "$repo_flow"
write_gemini "$repo_flow"
write_copilot "$repo_flow"
cat > "$repo_flow/.copier-answers.yml" <<'YAML'
agents: ["claude", "gemini", "copilot"]
YAML
(
  cd "$repo_flow"
  out="$(bash .ai/scripts/check-shims.sh 2>&1)" \
    || { echo "$out"; fail "agents en liste YAML inline devrait passer"; }
  grep -q "Shims (4 fichiers)" <<<"$out" \
    || { echo "$out"; fail "liste inline doit verifier les trois shims derives"; }
)

# Registre natif confirmed : shim copilot absent devient optionnel (opt-out)
repo_native="$tmp/native"
make_repo "$repo_native"
write_claude "$repo_native"
cat > "$repo_native/.copier-answers.yml" <<'YAML'
agents: ["claude", "copilot"]
YAML
cat > "$repo_native/.ai/native-context-support.tsv" <<'TSV'
# agent	shared_entrypoint	status	checked_at	evidence	note
copilot	AGENTS.md	confirmed	2026-07-06	https://example.invalid/copilot-agents-md	Coding agent lit AGENTS.md nativement.
TSV
(
  cd "$repo_native"
  out="$(bash .ai/scripts/check-shims.sh 2>&1)" \
    || { echo "$out"; fail "copilot confirmed + shim absent devrait passer (AGENTS.md natif)"; }
  grep -q "copilot : shim dédié absent" <<<"$out" \
    || { echo "$out"; fail "message de skip natif attendu pour copilot"; }
)

# Registre pending (ou absent) : le shim copilot reste requis
cat > "$repo_native/.ai/native-context-support.tsv" <<'TSV'
# agent	shared_entrypoint	status	checked_at	evidence	note
copilot	AGENTS.md	pending	2026-07-06	https://example.invalid/copilot-agents-md	Non confirme.
TSV
(
  cd "$repo_native"
  set +e
  out="$(bash .ai/scripts/check-shims.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] \
    || { echo "$out"; fail "copilot pending + shim absent devrait echouer"; }
  grep -q "copilot-instructions.md manquant" <<<"$out" \
    || { echo "$out"; fail "message de shim copilot manquant attendu (pending)"; }
)

# Shim compat present : valide normalement meme si confirmed
write_copilot "$repo_native"
cat > "$repo_native/.ai/native-context-support.tsv" <<'TSV'
# agent	shared_entrypoint	status	checked_at	evidence	note
copilot	AGENTS.md	confirmed	2026-07-06	https://example.invalid/copilot-agents-md	Coding agent lit AGENTS.md nativement.
TSV
(
  cd "$repo_native"
  out="$(bash .ai/scripts/check-shims.sh 2>&1)" \
    || { echo "$out"; fail "shim compat present + confirmed devrait passer"; }
  grep -q "copilot-instructions.md OK" <<<"$out" \
    || { echo "$out"; fail "le shim compat present doit etre valide normalement"; }
)

# Skills : une surface seule est valide ; la parité stricte ne s'applique que
# quand Claude et Codex sont tous deux générés.
repo_claude_skill="$tmp/claude-skill"
make_repo "$repo_claude_skill"
write_claude "$repo_claude_skill"
write_skill "$repo_claude_skill" ".claude/skills"
cat > "$repo_claude_skill/.copier-answers.yml" <<'YAML'
agents: ["claude"]
YAML
(
  cd "$repo_claude_skill"
  out="$(bash .ai/scripts/check-shims.sh 2>&1)" \
    || { echo "$out"; fail "skill Claude seul devrait passer sans surface Codex"; }
  grep -q ".claude/skills/aic-demo présent" <<<"$out" \
    || { echo "$out"; fail "skill Claude seul doit etre valide comme surface unique"; }
)

repo_pair_skill="$tmp/pair-skill"
make_repo "$repo_pair_skill"
write_claude "$repo_pair_skill"
write_skill "$repo_pair_skill" ".claude/skills"
mkdir -p "$repo_pair_skill/.agents/skills"
cat > "$repo_pair_skill/.copier-answers.yml" <<'YAML'
agents: ["claude", "codex"]
YAML
(
  cd "$repo_pair_skill"
  set +e
  out="$(bash .ai/scripts/check-shims.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] \
    || { echo "$out"; fail "skill non paire devrait echouer quand Claude+Codex sont presents"; }
  grep -q "sans pair .agents/skills" <<<"$out" \
    || { echo "$out"; fail "message de skill non paire attendu"; }
)

# Résidu de désélection : codex a été retiré de .copier-answers.yml après un
# scaffold Claude+Codex, mais .agents/skills/* reste physiquement présent
# (copier update ne supprime pas les fichiers retirés du rendu). require_skill_pairs
# ne doit plus se baser sur la seule présence disque : le résidu doit être signalé.
repo_residue="$tmp/residue"
make_repo "$repo_residue"
write_claude "$repo_residue"
write_skill "$repo_residue" ".claude/skills"
write_skill "$repo_residue" ".agents/skills"
cat > "$repo_residue/.copier-answers.yml" <<'YAML'
agents: ["claude"]
YAML
(
  cd "$repo_residue"
  set +e
  out="$(bash .ai/scripts/check-shims.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] \
    || { echo "$out"; fail "résidu .agents/skills après désélection codex devrait échouer"; }
  grep -q "résidu de désélection" <<<"$out" \
    || { echo "$out"; fail "message de résidu de désélection attendu pour .agents/skills"; }
  if grep -q ".claude/skills/aic-demo pairé" <<<"$out"; then
    fail ".claude/skills ne doit pas être validé comme pairé face à un résidu codex non sélectionné"
  fi
)

# Restitution : AGENTS.md peut dépasser la borne historique de 15 lignes, mais
# les shims dérivés la conservent. Le bloc balisé doit rester strictement égal à
# la source canonique dans AGENTS.md et dans l'output style Claude.
repo_restitution="$tmp/restitution"
make_repo "$repo_restitution"
mkdir -p "$repo_restitution/.ai/agent" "$repo_restitution/.claude/output-styles"
cp "$repo_root/AGENTS.md" "$repo_restitution/AGENTS.md"
cp "$repo_root/.ai/agent/response-style.md" "$repo_restitution/.ai/agent/response-style.md"
cp "$repo_root/.claude/output-styles/aic-restitution.md" "$repo_restitution/.claude/output-styles/aic-restitution.md"
write_claude "$repo_restitution"
cat > "$repo_restitution/.copier-answers.yml" <<'YAML'
agents: ["claude", "codex"]
YAML
(
  cd "$repo_restitution"
  agents_lines="$(wc -l < AGENTS.md | tr -d ' ')"
  [[ "$agents_lines" -gt 15 ]] \
    || fail "la fixture AGENTS.md doit exercer la borne spéciale supérieure à 15 lignes"
  out="$(bash .ai/scripts/check-shims.sh 2>&1)" \
    || { echo "$out"; fail "AGENTS.md avec condensé canonique devrait passer sous sa borne dédiée"; }
  grep -q "AGENTS.md aligné sur le condensé canonique" <<<"$out" \
    || { echo "$out"; fail "parité du condensé AGENTS.md non vérifiée"; }
  grep -q ".claude/output-styles/aic-restitution.md aligné sur le condensé canonique" <<<"$out" \
    || { echo "$out"; fail "parité du condensé output style non vérifiée"; }
)

cp "$repo_restitution/.claude/output-styles/aic-restitution.md" "$tmp/output-style.bak"
awk '
  /<!-- END AIC-RESTITUTION-CONDENSE -->/ { print "- Dérive volontaire." }
  { print }
' "$repo_restitution/.claude/output-styles/aic-restitution.md" > "$tmp/output-style-drift.md"
mv "$tmp/output-style-drift.md" "$repo_restitution/.claude/output-styles/aic-restitution.md"
(
  cd "$repo_restitution"
  set +e
  out="$(bash .ai/scripts/check-shims.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] \
    || { echo "$out"; fail "un output style divergent devrait faire échouer check-shims"; }
  grep -q "output-styles/aic-restitution.md diverge de la source unique" <<<"$out" \
    || { echo "$out"; fail "message de dérive du condensé output style attendu"; }
)
cp "$tmp/output-style.bak" "$repo_restitution/.claude/output-styles/aic-restitution.md"

cp "$repo_restitution/AGENTS.md" "$tmp/agents-restitution.bak"
awk '
  !/<!-- BEGIN AIC-RESTITUTION-CONDENSE -->/ { print }
' "$repo_restitution/AGENTS.md" > "$tmp/agents-incomplete.md"
mv "$tmp/agents-incomplete.md" "$repo_restitution/AGENTS.md"
(
  cd "$repo_restitution"
  set +e
  out="$(bash .ai/scripts/check-shims.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] \
    || { echo "$out"; fail "un marqueur de fin isolé dans AGENTS.md devrait faire échouer check-shims"; }
  grep -q "AGENTS.md ne porte pas un bloc AIC-RESTITUTION-CONDENSE complet" <<<"$out" \
    || { echo "$out"; fail "message de bloc AGENTS.md incomplet attendu"; }
)
cp "$tmp/agents-restitution.bak" "$repo_restitution/AGENTS.md"

awk '
  /<!-- BEGIN AIC-RESTITUTION-CONDENSE -->/ { skip=1; next }
  skip && /<!-- END AIC-RESTITUTION-CONDENSE -->/ { skip=0; next }
  !skip { print }
' "$repo_restitution/AGENTS.md" > "$tmp/agents-without-restitution.md"
mv "$tmp/agents-without-restitution.md" "$repo_restitution/AGENTS.md"
(
  cd "$repo_restitution"
  set +e
  out="$(bash .ai/scripts/check-shims.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] \
    || { echo "$out"; fail "l'absence complète du bloc AGENTS.md devrait faire échouer check-shims"; }
  grep -q "AGENTS.md ne porte pas un bloc AIC-RESTITUTION-CONDENSE complet" <<<"$out" \
    || { echo "$out"; fail "message de bloc AGENTS.md entièrement absent attendu"; }
)
cp "$tmp/agents-restitution.bak" "$repo_restitution/AGENTS.md"

for n in 1 2 3 4 5 6 7 8 9 10 11 12; do
  printf '# extra %s\n' "$n" >> "$repo_restitution/CLAUDE.md"
done
(
  cd "$repo_restitution"
  set +e
  out="$(bash .ai/scripts/check-shims.sh 2>&1)"
  rc=$?
  set -e
  [[ "$rc" -ne 0 ]] \
    || { echo "$out"; fail "CLAUDE.md à 16 lignes devrait dépasser sa borne historique"; }
  grep -q "CLAUDE.md dépasse 15 lignes (16)" <<<"$out" \
    || { echo "$out"; fail "borne spécifique de 15 lignes attendue pour CLAUDE.md"; }
)

echo "PASS test-check-shims-dynamic-agents"
