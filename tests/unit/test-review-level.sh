#!/bin/bash
# Contrat review-level.sh : le niveau de revue (trivial, standard, risky) se calcule
# depuis le delta ; chaque signal de risque, la règle trivial (type et volume), le
# relèvement et l'erreur ont leur cas. Un delta illisible n'a jamais de niveau.

set -euo pipefail

cd "$(dirname "$0")/../.."
ROOT="$PWD"
SCRIPT="$PWD/.ai/scripts/review-level.sh"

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
run() { local rc=0; OUT="$(bash "$SCRIPT" "$@" 2>/dev/null)" || rc=$?; RC=$rc; }
level_of() { printf '%s\n' "$OUT" | sed -n 1p | sed -nE 's/^REVIEW_LEVEL: ([a-z]+).*/\1/p'; }
has_reason() { printf '%s\n' "$OUT" | sed -n 1p | grep -c "reasons=.*$1" | tr -d ' '; }
# expect <libellé> <niveau> [<raison attendue>] : niveau et, si donnée, une raison.
expect() {
  check "$1" "$2" "$(level_of)"
  [ -z "${3:-}" ] || check "  raison $3" "1" "$(has_reason "$3")"
}

tmp="$(mktemp -d /tmp/aic-review-level-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT
printf '{"schema_version":"1","features":[]}\n' > "$tmp/empty-index.json"
export _AI_CONTEXT_FEATURE_INDEX_FILE="$tmp/empty-index.json"

git init -q "$tmp/repo"
cd "$tmp/repo"
git config user.email test@example.com
git config user.name test
mkdir -p src docs
printf 'initial\n' > src/app.sh
printf 'notes\n' > NOTES.md
printf 'guide\n' > docs/guide.md
git add -A
git commit -qm init
fresh() { rm -rf .docs .ai .githooks template db schema deploy billing; git reset -q --hard; git clean -fdq; }
is_error() { printf '%s\n' "$OUT" | sed -n 1p | grep -c "^REVIEW_LEVEL: error reason=$1" | tr -d ' '; }
lines() { local n="$1" f="$2" i=0; while [ "$i" -lt "$n" ]; do printf 'ligne %s\n' "$i" >> "$f"; i=$((i + 1)); done; }

# --- Usage et erreurs ------------------------------------------------------------------
run --inconnu;                                   check "option inconnue : code 2" "2" "$RC"
run --min-level=extreme;                         check "--min-level invalide : code 2" "2" "$RC"
run --base=a;                                    check "--base sans --head : code 2" "2" "$RC"
run --base=inexistante --head=HEAD
check "référence inexistante : error" "REVIEW_LEVEL: error reason=delta-illisible" "$(head -1 <<<"$OUT")"
check "  code 1" "1" "$RC"
check "  jamais un niveau par défaut" "0" "$(printf '%s\n' "$OUT" | grep -cE '^REVIEW_LEVEL: (trivial|standard|risky)' | tr -d ' ')"
RC=0; OUT="$(AI_CONTEXT_VCS_PROVIDER=none bash "$SCRIPT" 2>/dev/null)" || RC=$?
check "provider sans périmètre : error" "REVIEW_LEVEL: error reason=delta-illisible" "$(head -1 <<<"$OUT")"
check "  code 1" "1" "$RC"

# --- Delta vide ----------------------------------------------------------------------------
run
check "delta vide : trivial, raison nommée" "REVIEW_LEVEL: trivial reasons=delta-vide" "$OUT"
check "  code 0" "0" "$RC"
mkdir -p .docs/features/core/x/review
printf 'journal\n' > .docs/features/core/x.worklog.md
printf '%s\n' '---' 'delta: x' '---' 'revue' > .docs/features/core/x/review/2026-10-04-abcd1234.md
run
check "worklog et preuve de revue seuls : hors périmètre (delta vide)" "REVIEW_LEVEL: trivial reasons=delta-vide" "$OUT"
fresh

# --- Trivial : documentation, petit volume -------------------------------------------------
lines 5 NOTES.md
run
check "cinq lignes de doc : trivial" "REVIEW_LEVEL: trivial reasons=docs-only,lines=5" "$OUT"
fresh
lines 40 NOTES.md
run; expect "40 lignes (le seuil) : trivial" trivial "lines=40"
fresh
lines 41 NOTES.md
run; expect "41 lignes : standard par volume" standard "volume:41>40"
check "  la doc reste doc" "1" "$(has_reason docs-only)"
fresh
printf 'ligne\n' > docs/guide.md; lines 2 docs/guide.md
run; expect "doc dans docs/ : trivial" trivial
fresh
mkdir -p .docs/postman; printf '{"a":1}\n' > .docs/postman/c.json
run; expect "fichier non markdown sous le dossier documentaire : trivial" trivial
fresh
mkdir -p .docs; printf '\000\001\n' > .docs/img.png
run; expect "binaire (volume illisible) : jamais trivial" standard "volume-inconnu"
fresh
printf 'docs\n' > docs/auth.md
run; expect "doc nommée auth : un nom ne fait pas un risque pour une doc" trivial
fresh

# --- Standard : tout le reste ------------------------------------------------------------------
printf 'x\n' >> src/app.sh
run; expect "un script : standard" standard "non-doc:src/app.sh"
fresh
printf 'x\n' >> src/app.sh; printf 'y\n' >> NOTES.md
run; expect "doc et code mêlés : standard" standard "non-doc:src/app.sh"
fresh
mkdir -p .ai/workflows .claude/skills/aic-status
printf 'p\n' > .ai/workflows/feature-done.md
run; expect "procédure .ai/workflows en markdown : pas de la doc, standard" standard "non-doc:.ai/workflows/feature-done.md"
fresh
mkdir -p .claude/skills/aic-status; printf 's\n' > .claude/skills/aic-status/workflow.md
run; expect "skill en markdown : pas de la doc, standard" standard "non-doc:.claude/skills/aic-status/workflow.md"
fresh

# --- Consignes d'agent : jamais de la documentation (standard au minimum) -----------------------------
for f in .ai/rules/core.md .ai/agent/initiative-contract.md \
         template/.ai/rules/core.md.jinja template/.ai/agent/response-style.md.jinja; do
  mkdir -p "$(dirname "$f")"; printf 'x\n' > "$f"
  run; expect "consigne d'agent $f : standard, jamais trivial" standard "agent-instructions:$f"
  fresh
done
mkdir -p .ai/rules; printf 'x\n' > .ai/rules/core.md; printf 'y\n' > NOTES.md
run; expect "consigne d'agent mêlée à de la doc : standard" standard "agent-instructions:.ai/rules/core.md"
fresh
mkdir -p .ai/rules; printf 'x\n' > .ai/rules/core.md
run --min-level=trivial; expect "consigne d'agent : jamais abaissé sous standard" standard
fresh
mkdir -p src; printf 'a\n' > src/author.ts
run; expect "author n'est pas auth : standard" standard
fresh
printf 'a\n' > src/tokenizer.ts
run; expect "tokenizer n'est pas token : standard" standard
fresh

# --- Risky : un seul signal suffit -----------------------------------------------------------------
mkdir -p .githooks; printf '#!/bin/sh\n' > .githooks/pre-commit
run
check "hook git : risky avec la raison de la fiche" "REVIEW_LEVEL: risky reasons=gate:.githooks/pre-commit" "$OUT"
fresh
mkdir -p .ai/scripts; printf '#!/bin/sh\n' > .ai/scripts/check-foo.sh
run; expect "script check-* : risky" risky "gate:.ai/scripts/check-foo.sh"
fresh
mkdir -p .ai/scripts; printf '#!/bin/sh\n' > .ai/scripts/aide.sh
run; expect "autre script .ai/scripts : standard" standard
fresh
mkdir -p .ai/workflows; printf 'gate\n' > .ai/workflows/quality-gate.md
run; expect "procédure quality-gate : risky" risky "gate:.ai/workflows/quality-gate.md"
fresh
for f in .ai/quality/QUALITY_GATE.md template/.ai/quality/QUALITY_GATE.md.jinja; do
  mkdir -p "$(dirname "$f")"; printf 'gate\n' > "$f"
  run; expect "contrat canonique de quality gate $f : risky" risky "gate:$f"
  fresh
done
# Les workflows GitHub exécutent les validations et contrôles de livraison. Les
# deux extensions admises par GitHub et leurs sources template sont couvertes.
for f in .github/workflows/check.yml .github/workflows/check.yaml \
         template/.github/workflows/check.yml.jinja template/.github/workflows/check.yaml.jinja; do
  mkdir -p "$(dirname "$f")"; printf 'name: check\n' > "$f"
  run; expect "workflow GitHub $f : risky" risky "gate:$f"
  fresh
done
# Ces deux configurations câblent directement les gates d'arrêt des agents.
for f in .claude/settings.json .codex/hooks.json \
         template/.claude/settings.json.jinja template/.codex/hooks.json.jinja; do
  mkdir -p "$(dirname "$f")"; printf '{}\n' > "$f"
  run; expect "câblage de gate agent $f : risky" risky "gate:$f"
  fresh
done
# Ces configurations pilotent le plancher de revue, les chemins risqués et la
# commande de non-régression. Le dossier project-owned n'a pas de gabarit.
for f in .ai/config.yml .ai/project/config.yml template/.ai/config.yml.jinja; do
  mkdir -p "$(dirname "$f")"
  printf 'review:\n  min_level: trivial\nquality:\n  full_test_cmd: "true"\n' > "$f"
  run; expect "configuration de gate $f : risky" risky "gate:$f"
  fresh
done
# Les consignes centrales et leur copie Copilot peuvent modifier la validation.
for f in .github/copilot-instructions.md template/.github/copilot-instructions.md.jinja \
         AGENTS.md CLAUDE.md .ai/index.md .ai/reminder.md \
         template/AGENTS.md.jinja template/CLAUDE.md.jinja \
         template/.ai/index.md.jinja template/.ai/reminder.md.jinja; do
  mkdir -p "$(dirname "$f")"; printf 'instruction\n' > "$f"
  run; expect "consigne d'agent sensible $f : risky" risky "gate:$f"
  fresh
done
# Les configurations et documentations ordinaires restent hors des signaux de gate.
mkdir -p .github; printf 'updates: []\n' > .github/dependabot.yml
run; expect "configuration GitHub hors workflows : standard" standard "non-doc:.github/dependabot.yml"
fresh
mkdir -p config; printf 'mode: test\n' > config/app.yml
run; expect "configuration ordinaire : standard" standard "non-doc:config/app.yml"
fresh
mkdir -p .ai/quality; printf 'conseil\n' > .ai/quality/README.md
run; expect "documentation qualité hors contrat de gate : trivial" trivial "docs-only"
fresh
printf 'présentation\n' > README.md
run; expect "README ordinaire : trivial" trivial "docs-only"
fresh
mkdir -p .docs; printf 'guide\n' > .docs/guide.md
run; expect "documentation ordinaire sous .docs : trivial" trivial "docs-only"
fresh
# Outillage d'un GO, d'un push ou d'un blocage de fin de tour (runtime et sources template/).
for f in .ai/scripts/delta-fingerprint.sh .ai/scripts/review-level.sh .ai/scripts/adverse-review.sh \
         .ai/scripts/stop-doc-gate.sh .ai/scripts/stop-sequence.sh .ai/workflows/dev.md \
         .claude/skills/aic-ship/workflow.md .agents/skills/aic-ship/SKILL.md \
         .claude/skills/aic-dev/workflow.md .agents/skills/aic-dev/SKILL.md \
         template/.ai/scripts/delta-fingerprint.sh.jinja template/.ai/scripts/review-level.sh.jinja \
         template/.ai/scripts/adverse-review.sh.jinja template/.ai/scripts/stop-doc-gate.sh.jinja \
         template/.ai/scripts/stop-sequence.sh.jinja template/.ai/workflows/dev.md.jinja \
         template/.claude/skills/aic-ship/workflow.md.jinja template/.agents/skills/aic-ship/SKILL.md.jinja \
         template/.claude/skills/aic-dev/workflow.md.jinja template/.agents/skills/aic-dev/SKILL.md.jinja; do
  mkdir -p "$(dirname "$f")"; printf 'x\n' > "$f"
  run; expect "outillage $f : risky" risky "gate:$f"
  fresh
done
mkdir -p .ai/scripts; printf 'x\n' > .ai/scripts/doctor.sh
run; expect "script hors outillage de GO (doctor.sh) : standard" standard
fresh
mkdir -p .ai/scripts; printf 'x\n' > .ai/scripts/measure-context-size.sh
run; expect "mesure informative hors décision de gate : standard" standard
fresh
mkdir -p template/.githooks template/.ai/scripts template/.ai/workflows
printf 'x\n' > template/.githooks/pre-commit.jinja
printf 'x\n' > template/.ai/scripts/check-foo.sh.jinja
printf 'x\n' > template/.ai/workflows/quality-gate.md.jinja
run; expect "miroirs template des hooks, checks et de la gate : risky" risky "gate:template/.githooks/pre-commit.jinja"
check "  les trois miroirs" "3" "$(printf '%s\n' "$OUT" | sed -n 1p | tr ',' '\n' | grep -cE '^gate:|reasons=gate:' | tr -d ' ')"
fresh
mkdir -p src/auth; printf 'x\n' > src/auth/login.ts
run; expect "chemin d'authentification : risky" risky "auth:src/auth/login.ts"
fresh
mkdir -p src/Services; printf 'x\n' > src/Services/CryptoHelper.cs; printf 'x\n' > src/Services/Crypto.cs
run; expect "mot entier, casse ignorée (Crypto.cs) : risky" risky "auth:src/Services/Crypto.cs"
fresh
printf 'x\n' > secrets.yml
run; expect "fichier de secrets : risky" risky "auth:secrets.yml"
fresh
mkdir -p deploy; printf 'x\n' > deploy/server.pem; printf 'x\n' > .env
run; expect "clé .pem : risky" risky "auth:deploy/server.pem"
check "  .env : risky" "1" "$(has_reason 'auth:.env')"
fresh
mkdir -p src/permissions; printf 'x\n' > src/permissions/policy.ts
run; expect "droits : risky" risky "auth:src/permissions/policy.ts"
fresh
mkdir -p db/migrations; printf 'create table t(a int);\n' > db/migrations/001_init.sql
run; expect "migration : risky" risky "data:db/migrations/001_init.sql"
fresh
mkdir -p schema; printf '{}\n' > schema/user.json
run; expect "schéma de données : risky" risky "data:schema/user.json"
fresh
printf 'select 1;\n' > src/requete.sql
run; expect "fichier SQL : risky" risky "data:src/requete.sql"
fresh

# --- Configuration project-owned : review.* (commitée avant le delta, elle y entrerait sinon) -----------
set_config() {
  git reset -q --hard; git clean -fdq; rm -rf .ai
  mkdir -p .ai/project; printf '%s' "$1" > .ai/project/config.yml
  git add -A; git commit -qm cfg
}
unset_config() {
  git reset -q --hard; git clean -fdq
  git rm -q -r -f .ai; git commit -qm nocfg
}
set_config $'# overlay\nreview:\n  risky_paths:\n    - "billing/**"\n    - src/pay.sh\n    - docs/legal.md\n  trivial_max_lines: 3\n'
mkdir -p billing; printf 'x\n' > billing/invoice.ts
run; expect "glob de review.risky_paths : risky" risky "config:billing/invoice.ts"
fresh
printf 'x\n' > src/pay.sh
run; expect "chemin exact de risky_paths : risky" risky "config:src/pay.sh"
fresh
printf 'x\n' > docs/legal.md
run; expect "une doc listée dans risky_paths : risky" risky "config:docs/legal.md"
fresh
lines 4 NOTES.md
run; expect "review.trivial_max_lines: 3, quatre lignes : standard" standard "volume:4>3"
fresh
lines 3 NOTES.md
run; expect "review.trivial_max_lines: 3, trois lignes : trivial" trivial "lines=3"
fresh
printf 'x\n' > src/other.sh
run; expect "chemin hors risky_paths : standard" standard
set_config $'review:\n  trivial_max_lines: beaucoup\n'
lines 2 NOTES.md
run
check "trivial_max_lines illisible : error, jamais un défaut" "REVIEW_LEVEL: error reason=trivial-max-lines-invalide" "$(head -1 <<<"$OUT")"
check "  code 1" "1" "$RC"
set_config $'review:\n  min_level: tres-haut\n'
lines 2 NOTES.md
run
check "min_level illisible : error" "REVIEW_LEVEL: error reason=min-level-invalide" "$(head -1 <<<"$OUT")"
set_config $'review:\n  min_level: standard\n'
lines 2 NOTES.md
run; expect "review.min_level: standard relève un delta trivial" standard "min-level:standard"
run --min-level=risky; expect "--min-level=risky l'emporte sur le plancher du projet" risky "min-level:risky"
run --min-level=trivial; expect "--min-level=trivial n'abaisse pas le plancher du projet" standard
mkdir -p .githooks; printf 'h\n' > .githooks/pre-commit
run --min-level=trivial; expect "un delta risky n'est jamais abaissé" risky "gate:.githooks/pre-commit"
unset_config

# --- Fiche couvrante : contrat déclaré ----------------------------------------------------------------
write_fiche() {
  # write_fiche <id> <type> <api_contract> <rollout> [<ligne supplémentaire>]
  mkdir -p .docs/features/core
  {
    printf -- '---\nid: %s\nscope: core\ntitle: t\nstatus: active\ntype: %s\ndoc:\n  level: standard\n  requires:\n    auth: false\n    data: false\n    api_contract: %s\n    rollout: %s\n' "$1" "$2" "$3" "$4"
    [ -z "${5:-}" ] || printf '%s\n' "$5"
    printf -- 'progress:\n  phase: implement\n---\n# t\n'
  } > ".docs/features/core/$1.md"
}
write_index() {
  # write_index <touches json> [<touches_shared json>]
  printf '{"schema_version":"1","features":[{"id":"f","scope":"core","path":".docs/features/core/f.md","touches":%s,"touches_shared":%s}]}\n' "$1" "${2:-[]}" > "$tmp/idx.json"
  export _AI_CONTEXT_FEATURE_INDEX_FILE="$tmp/idx.json"
}
write_fiche f feature true false
write_index '["src/app.sh"]'
printf 'x\n' >> src/app.sh
run; expect "fiche couvrante api_contract: true : risky" risky "contract:core/f"
check "  la raison est dédupliquée" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | tr ',' '\n' | grep -c 'contract:core/f' | tr -d ' ')"
write_fiche f feature false true
run; expect "fiche couvrante rollout: true : risky" risky "contract:core/f"
write_fiche f feature false false
run; expect "fiche couvrante sans contrat déclaré : standard" standard
write_fiche f contract false false
run; expect "fiche couvrante type: contract : risky" risky "contract:core/f"
write_fiche f feature false false
sed -i.bak 's/^    auth: false/    auth: true/' .docs/features/core/f.md; rm -f .docs/features/core/f.md.bak
run; expect "fiche couvrante auth: true : risky" risky "contract:core/f"
write_fiche f feature false false
sed -i.bak 's/^    data: false/    data: true/' .docs/features/core/f.md; rm -f .docs/features/core/f.md.bak
run; expect "fiche couvrante data: true : risky" risky "contract:core/f"
# Criticité décidée au cadrage : doc.level: full rend risky, même sans contrat.
write_fiche f feature false false
sed -i.bak 's/^  level: standard/  level: full/' .docs/features/core/f.md; rm -f .docs/features/core/f.md.bak
run; expect "fiche couvrante doc.level: full : risky" risky "critical:core/f"
check "  aucune raison contrat inventée" "0" "$(has_reason 'contract:core/f')"
sed -i.bak 's/^  level: full/  level: "full"   # fiche critique/' .docs/features/core/f.md; rm -f .docs/features/core/f.md.bak
run; expect "doc.level full entre guillemets et commenté : risky" risky "critical:core/f"
write_fiche f feature false false
sed -i.bak 's/^  level: standard/  level: brief/' .docs/features/core/f.md; rm -f .docs/features/core/f.md.bak
run; expect "fiche couvrante doc.level: brief : standard" standard
write_fiche f feature false false
sed -i.bak 's/^  level: standard/  level: critique/' .docs/features/core/f.md; rm -f .docs/features/core/f.md.bak
run; expect "doc.level inconnu : error, jamais un niveau" error
check "  code retour 1" "1" "$RC"
write_fiche f feature false false
sed -i.bak 's/^  level: standard/    level: full/' .docs/features/core/f.md; rm -f .docs/features/core/f.md.bak
run; expect "doc.level full indenté de 4 espaces : risky" risky "critical:core/f"
write_fiche f feature false false
awk '{ if ($0 == "  level: standard") printf "\tlevel: full\n"; else print }' .docs/features/core/f.md > "$tmp/f.md" && mv "$tmp/f.md" .docs/features/core/f.md
run; expect "doc.level full indenté par tabulation : risky" risky "critical:core/f"
write_fiche f feature false false
awk '{ if ($0 == "  level: standard") { print "  level: brief"; print "  level: full" } else print }' .docs/features/core/f.md > "$tmp/f.md" && mv "$tmp/f.md" .docs/features/core/f.md
run; expect "doc.level en double : error, jamais la première valeur" error
check "  raison fiche illisible" "1" "$(printf '%s\n' "$OUT" | grep -c 'fiche-illisible:core/f')"
write_fiche f feature true true
write_index '[]' '["src/app.sh"]'
run; expect "touches_shared seul : ne couvre pas, standard" standard
write_index '["lib/**"]'
run; expect "chemin non couvert : standard" standard
# Une doc couverte par la fiche d'un contrat en modifie la surface.
git checkout -q -- src/app.sh
printf 'doc\n' >> NOTES.md
write_index '["NOTES.md"]'
run; expect "doc couverte par une fiche de contrat : risky" risky "contract:core/f"
git checkout -q -- NOTES.md
# La fiche elle-même, couverte par son propre touches, ne la rend pas risky.
write_index '[".docs/features/core/f.md"]'
run; expect "modifier la fiche d'un contrat n'est pas modifier le contrat : trivial" trivial
# Frontmatter ambigu : lecture ambiguë ⇒ error, jamais un niveau.
printf -- '---\nid: f\ntype: feature\ntype: contract\n---\n# t\n' > .docs/features/core/f.md
write_index '["src/app.sh"]'
printf 'x\n' >> src/app.sh
run
check "fiche couvrante au frontmatter ambigu : error" "1" "$(is_error 'fiche-illisible:core/f')"
check "  code 1" "1" "$RC"
# Commentaires YAML : retirés après un espace, hors guillemets.
write_fiche f feature false false
sed -i.bak 's/^    api_contract: false/    api_contract: true # contrat public/' .docs/features/core/f.md; rm -f .docs/features/core/f.md.bak
run; expect "api_contract: true # commentaire : risky (le commentaire n'est pas la valeur)" risky "contract:core/f"
write_fiche f feature false false
sed -i.bak 's/^    api_contract: false/    api_contract: "true" # note/' .docs/features/core/f.md; rm -f .docs/features/core/f.md.bak
run; expect "valeur entre guillemets suivie d'un commentaire : risky" risky "contract:core/f"
write_fiche f feature false false
sed -i.bak 's/^    api_contract: false/    api_contract: false # pas de contrat/' .docs/features/core/f.md; rm -f .docs/features/core/f.md.bak
run; expect "api_contract: false # commentaire : standard" standard
write_fiche f feature false false
sed -i.bak 's/^    api_contract: false/    api_contract: maybe/' .docs/features/core/f.md; rm -f .docs/features/core/f.md.bak
run; check "booléen non reconnu (maybe) : error" "1" "$(is_error 'fiche-booleen-invalide:core/f')"
write_fiche f feature false false
sed -i.bak 's/^    api_contract: false/    api_contract: true#colle/' .docs/features/core/f.md; rm -f .docs/features/core/f.md.bak
run; check "commentaire collé à la valeur (true#colle) : error" "1" "$(is_error 'fiche-booleen-invalide:core/f')"
write_fiche f feature false false
sed -i.bak 's/^    api_contract: false/    api_contract:/' .docs/features/core/f.md; rm -f .docs/features/core/f.md.bak
run; check "booléen présent sans valeur : error" "1" "$(is_error 'fiche-booleen-invalide:core/f')"
# Formes YAML en ligne (revue croisée, seconde passe) : jamais lues comme une clé absente.
write_fiche f feature false false
awk 'BEGIN{skip=0} /^  requires:/{print "  requires: {api_contract: true}"; skip=1; next} skip && /^    /{next} {skip=0; print}' .docs/features/core/f.md > .docs/features/core/f.md.new && mv .docs/features/core/f.md.new .docs/features/core/f.md
run; check "requires en ligne {api_contract: true} : error" "1" "$(is_error 'fiche-booleen-invalide:core/f')"
export _AI_CONTEXT_FEATURE_INDEX_FILE="$tmp/empty-index.json"
fresh

# --- Maillage : complet et valide, sinon error ---------------------------------------------------------
printf 'x\n' >> src/app.sh
printf 'pas du json\n' > "$tmp/bad-index.json"
export _AI_CONTEXT_FEATURE_INDEX_FILE="$tmp/bad-index.json"
run; check "index non JSON : error" "1" "$(is_error index-invalide)"
printf '{"features": 3}\n' > "$tmp/bad-index.json"
run; check "index sans features[] : error" "1" "$(is_error index-invalide)"
printf '{"features":[{"id":"f","scope":"core","path":".docs/features/core/f.md","touches":["src/**"],"touches_shared":[]}]}\n' > "$tmp/ok-index.json"
mkdir -p "$tmp/fakebin"
cat > "$tmp/fakebin/jq" <<FAKEJQ
#!/bin/bash
case "\$*" in *@tsv*) exit 0 ;; esac
exec "$(command -v jq)" "\$@"
FAKEJQ
chmod +x "$tmp/fakebin/jq"
export _AI_CONTEXT_FEATURE_INDEX_FILE="$tmp/ok-index.json"
RC=0; OUT="$(PATH="$tmp/fakebin:$PATH" bash "$SCRIPT" 2>/dev/null)" || RC=$?
check "matcher qui ne compile rien : error" "1" "$(is_error matcher-incomplet)"
printf '{"features":[{"id":"f","scope":"core","path":".docs/features/core/f.md","touches":["src/a**b"],"touches_shared":[]}]}\n' > "$tmp/ok-index.json"
run; check "motif de touches non supporté : error (couverture ambiguë)" "1" "$(is_error touches-non-supporte)"
export _AI_CONTEXT_FEATURE_INDEX_FILE="$tmp/empty-index.json"
fresh

# Index construit : une fiche illisible, ignorée par la construction, rend l'index incomplet.
mkdir -p "$tmp/mesh/.ai" "$tmp/mesh/.docs/features/core"
cp -R "$ROOT/.ai/scripts" "$tmp/mesh/.ai/scripts"
(cd "$tmp/mesh" && git init -q . && git config user.email t@e.com && git config user.name t \
  && git add .ai && git commit -qm scripts \
  && printf -- '---\nid: ok\nscope: core\ntitle: ok\nstatus: active\ntype: feature\ntouches:\n  - src/x.sh\nprogress:\n  phase: implement\n---\n# ok\n' > .docs/features/core/ok.md \
  && printf -- '---\nid: [casse\n---\n# casse\n' > .docs/features/core/casse.md \
  && mkdir -p src && printf 'x\n' > src/x.sh)
unset _AI_CONTEXT_FEATURE_INDEX_FILE
RC=0; OUT="$(cd "$tmp/mesh" && bash .ai/scripts/review-level.sh 2>/dev/null)" || RC=$?
check_mesh="$(printf '%s\n' "$OUT" | sed -n 1p | cut -c1-60)"
check "fiche illisible ignorée par la construction : error (index incomplet ou fiche illisible)" "1" "$(printf '%s\n' "$check_mesh" | grep -cE '^REVIEW_LEVEL: error reason=(index-incomplet|index-indisponible)' | tr -d ' ')"
rm -f "$tmp/mesh/.docs/features/core/casse.md"
RC=0; OUT="$(cd "$tmp/mesh" && bash .ai/scripts/review-level.sh 2>/dev/null)" || RC=$?
check "même dépôt sans la fiche cassée : un niveau est rendu" "standard" "$(level_of)"
export _AI_CONTEXT_FEATURE_INDEX_FILE="$tmp/empty-index.json"

# --- Métadonnées du périmètre : union base + périmètre ---------------------------------------------------
write_fiche f feature true false
write_index '["src/app.sh"]'
git add -A; git commit -qm "fiche contractuelle"
write_fiche f feature false false
printf 'x\n' >> src/app.sh
run; expect "non commité : indicateur retiré dans le delta, la base le porte : risky" risky "contract:core/f"
git add -A
run --staged; expect "--staged : indicateur retiré dans l'index, HEAD le porte : risky" risky "contract:core/f"
git commit -qm "indicateur retiré"
run --base=HEAD~1 --head=HEAD; expect "--base/--head : indicateur retiré dans la plage : risky" risky "contract:core/f"
run --base=HEAD --head=HEAD; check "plage vide : delta vide" "REVIEW_LEVEL: trivial reasons=delta-vide" "$OUT"
# Indicateur ajouté dans le delta (absent de la base) : risky aussi.
write_fiche f feature true false
printf 'y\n' >> src/app.sh
git add -A
run --staged; expect "--staged : indicateur ajouté dans l'index : risky" risky "contract:core/f"
git reset -q --hard
export _AI_CONTEXT_FEATURE_INDEX_FILE="$tmp/empty-index.json"
fresh

# --- Sources de template : motifs jugés aussi sur le chemin rendu ------------------------------------------
mkdir -p template/db template/deploy template/src/auth template/.ai/scripts
printf 'x\n' > template/db/schema.sql.jinja
run; expect "source .sql.jinja : risky" risky "data:template/db/schema.sql.jinja"
fresh
mkdir -p template/deploy; printf 'x\n' > template/deploy/server.pem.jinja
run; expect "source .pem.jinja : risky" risky "auth:template/deploy/server.pem.jinja"
fresh
mkdir -p template/.ai/scripts; printf 'x\n' > template/.ai/scripts/check-nouveau.sh.jinja
run; expect "source de script de gate : risky" risky "gate:template/.ai/scripts/check-nouveau.sh.jinja"
fresh
mkdir -p template/src/auth; printf 'x\n' > template/src/auth/login.ts.jinja
run; expect "source de chemin d'authentification : risky" risky "auth:template/src/auth/login.ts.jinja"
fresh
mkdir -p template/.ai/rules; printf 'x\n' > template/.ai/rules/core.md.jinja
run; expect "source de consigne d'agent : standard minimum" standard "agent-instructions:"
fresh

# --- Seuil trivial_max_lines : entier de 1 à 9999 -------------------------------------------------------------
for bad in 08 010 0 99999 -3 4.5 ""; do
  set_config "review:"$'\n'"  trivial_max_lines: $bad"$'\n'
  lines 2 NOTES.md
  run
  check "trivial_max_lines '${bad:-vide}' : error" "1" "$(is_error trivial-max-lines-invalide)"
done
set_config $'review: # politique du projet\n  trivial_max_lines: 3 # lignes\n'
lines 3 NOTES.md
run; expect "section commentée et valeur commentée : lues (trois lignes, seuil 3)" trivial "lines=3"
fresh
lines 4 NOTES.md
run; expect "  quatre lignes : standard" standard "volume:4>3"
set_config $'review:\n  trivial_max_lines: 9999\n'
lines 50 NOTES.md
run; expect "9999 accepté" trivial "lines=50"
set_config $'review: # politique\n  risky_paths: # globs\n    # un commentaire seul ne termine pas la liste\n    - "billing/**" # facturation\n    - src/pay.sh # exact\n'
mkdir -p billing; printf 'x\n' > billing/a.ts
run; expect "glob commenté, section et clé commentées : lus" risky "config:billing/a.ts"
fresh
printf 'x\n' > src/pay.sh
run; expect "chemin exact commenté : lu sans son commentaire" risky "config:src/pay.sh"
set_config $'review:\n  risky_paths: [billing/**, src/pay.sh]\n'
printf 'x\n' > src/other.sh
run; check "risky_paths en style flux : error (jamais ignoré)" "1" "$(is_error risky-paths-invalide)"
set_config $'review:\n  risky_paths:\n    - foo**bar\n'
run; check "glob non supporté dans risky_paths : error" "1" "$(is_error risky-paths-invalide)"
unset_config

# --- Configuration illisible : error, jamais le niveau par défaut ---------------------------------------
# Le lecteur commun (_lib.sh) rend le code 2 quand un fichier de configuration présent ne se lit
# pas ; un plancher ou des chemins risqués perdus abaisseraient le niveau sans le dire.
# run_err : comme run, la sortie d'erreur gardée dans ERR. `$1` : script à lancer.
run_err() {
  local script="$1" rc=0 errf="$tmp/stderr"; shift
  OUT="$(bash "$script" "$@" 2>"$errf")" || rc=$?; RC=$rc; ERR="$(cat "$errf")"
}
# expect_unreadable <libellé> <clé> : error nommant la clé, code 1, aucun niveau, la ligne du lecteur visible.
expect_unreadable() {
  check "$1 : error" "REVIEW_LEVEL: error reason=configuration-illisible:review.$2" "$(head -1 <<<"$OUT")"
  check "  code 1" "1" "$RC"
  check "  jamais un niveau" "0" "$(printf '%s\n' "$OUT" | grep -cE '^REVIEW_LEVEL: (trivial|standard|risky)' | tr -d ' ')"
  check "  ligne du lecteur visible" "1" "$(printf '%s\n' "$ERR" | grep -c '^configuration illisible : .* (réglage non lu)$' | sed 's/^[1-9][0-9]*$/1/')"
}
set_config $'review:\n  min_level: risky\n'
printf 'une ligne\n' > docs/note.txt; git add docs/note.txt
run_err "$SCRIPT" --staged
check "témoin lisible : min_level risky relève le niveau" "REVIEW_LEVEL: risky reasons=non-doc:docs/note.txt,min-level:risky" "$OUT"
check "  rien sur la sortie d'erreur" "" "$ERR"
rm .ai/project/config.yml; mkdir .ai/project/config.yml
run_err "$SCRIPT" --staged
expect_unreadable "dossier à la place de .ai/project/config.yml (première lecture : la clé trivial_max_lines)" trivial_max_lines
rmdir .ai/project/config.yml; git checkout -q -- .ai/project/config.yml
chmod 000 .ai/project/config.yml
# Superutilisateur ou Windows : le fichier reste lisible, le cas n'existe pas.
if [ ! -r .ai/project/config.yml ]; then
  run_err "$SCRIPT" --staged
  chmod 644 .ai/project/config.yml
  expect_unreadable "fichier sans droit de lecture" trivial_max_lines
fi
chmod 644 .ai/project/config.yml
# Repli sur .ai/config.yml : la clé que .ai/project/config.yml ne déclare pas y est cherchée.
set_config $'review:\n  trivial_max_lines: 40\n'
mkdir .ai/config.yml; lines 2 NOTES.md; git add NOTES.md
run_err "$SCRIPT" --staged
expect_unreadable ".ai/config.yml illisible, min_level non déclaré dans le projet" min_level
set_config $'review:\n  trivial_max_lines: 40\n  min_level: risky\n'
mkdir .ai/config.yml; lines 2 NOTES.md; git add NOTES.md
run_err "$SCRIPT" --staged
expect_unreadable ".ai/config.yml illisible, risky_paths non déclaré dans le projet" risky_paths
# Chaque lecture, une à une : une copie des scripts dont _lib.sh simule l'échec d'une seule lecture
# (AIC_TEST_FAIL_READ=<fonction>:<section>.<clé>) ; le script testé reste celui du dépôt.
cp -R "$ROOT/.ai/scripts" "$tmp/scripts"
cat >> "$tmp/scripts/_lib.sh" <<'SHIM'
for _f in project_config_has project_config_scalar project_config_list; do
  eval "$(declare -f "$_f" | sed "1s/^$_f /_vrai_$_f /")"
done
_simule_echec() {
  [ "${AIC_TEST_FAIL_READ:-}" = "$1:$2.$3" ] || return 1
  printf 'configuration illisible : %s (réglage non lu)\n' simule >&2
}
project_config_has() { _simule_echec has "$1" "$2" && return 2; _vrai_project_config_has "$@"; }
project_config_scalar() { _simule_echec scalar "$1" "$2" && return 2; _vrai_project_config_scalar "$@"; }
project_config_list() { _simule_echec list "$1" "$2" && return 2; _vrai_project_config_list "$@"; }
SHIM
set_config $'review:\n  trivial_max_lines: 40\n  min_level: risky\n  risky_paths:\n    - "billing/**"\n'
lines 2 NOTES.md; git add NOTES.md
run_err "$tmp/scripts/review-level.sh" --staged
check "copie simulée sans échec : même niveau que le script du dépôt" "REVIEW_LEVEL: risky reasons=docs-only,lines=2,min-level:risky" "$OUT"
check "  rien sur la sortie d'erreur" "" "$ERR"
for read_case in has:trivial_max_lines scalar:trivial_max_lines scalar:min_level scalar:risky_paths list:risky_paths; do
  AIC_TEST_FAIL_READ="${read_case%%:*}:review.${read_case#*:}" run_err "$tmp/scripts/review-level.sh" --staged
  expect_unreadable "lecture $read_case en échec" "${read_case#*:}"
done
# Ce qui ne change pas : clé absente et fichier absent retombent sur le défaut, sans ligne d'erreur.
set_config $'review:\n  risky_paths:\n    - "billing/**"\n'
lines 2 NOTES.md; git add NOTES.md
run_err "$SCRIPT" --staged
check "clé min_level absente : défaut, sans erreur" "REVIEW_LEVEL: trivial reasons=docs-only,lines=2" "$OUT"
check "  rien sur la sortie d'erreur" "" "$ERR"
unset_config
lines 2 NOTES.md; git add NOTES.md
run_err "$SCRIPT" --staged
check "aucun fichier de configuration : défaut, sans erreur" "REVIEW_LEVEL: trivial reasons=docs-only,lines=2" "$OUT"
check "  rien sur la sortie d'erreur" "" "$ERR"
fresh

# --- Plafond de raisons et lecture seule -----------------------------------------------------------------
mkdir -p .githooks
for i in 1 2 3 4 5 6 7 8; do printf 'h\n' > ".githooks/h$i"; done
run
check "huit signaux : six raisons et le compte du reste" "1" "$(printf '%s\n' "$OUT" | sed -n 1p | grep -c '^REVIEW_LEVEL: risky reasons=gate:.githooks/h1,.*,gate:.githooks/h6,+2$')"
printf 'x\n' >> src/app.sh
before="$(git status --porcelain | sort | tr '\n' '|')"; idx_before="$(git ls-files -s | cksum)"
run
check "lecture seule : git status inchangé" "$before" "$(git status --porcelain | sort | tr '\n' '|')"
check "lecture seule : index inchangé" "$idx_before" "$(git ls-files -s | cksum)"
fresh

# --- Modes de périmètre ------------------------------------------------------------------------------------------
lines 3 NOTES.md
run --staged
check "--staged, rien d'indexé : delta vide" "REVIEW_LEVEL: trivial reasons=delta-vide" "$OUT"
git add NOTES.md
run --staged; expect "--staged : la doc indexée" trivial "lines=3"
mkdir -p .githooks; printf 'h\n' > .githooks/pre-commit
run --staged; expect "--staged ignore le non indexé" trivial
git add .githooks/pre-commit
run --staged; expect "--staged voit le hook indexé" risky "gate:.githooks/pre-commit"
git commit -qm "hook"
run --base=HEAD~1 --head=HEAD; expect "--base/--head : la plage" risky "gate:.githooks/pre-commit"
run --base=HEAD --head=HEAD; check "--base/--head identiques : delta vide" "REVIEW_LEVEL: trivial reasons=delta-vide" "$OUT"

help_out="$(bash "$SCRIPT" --help 2>&1)"
case "$help_out" in
  *"entier de 1 à 9999, min_level"*) check "--help : en-tête complet jusqu'au contrat de configuration" ok ok ;;
  *) check "--help : en-tête complet jusqu'au contrat de configuration" ok tronque ;;
esac

echo
if [ "$fails" -eq 0 ]; then
  echo "✅ test-review-level : PASS"
else
  echo "❌ test-review-level : $fails assertion(s) en échec"
  exit 1
fi
