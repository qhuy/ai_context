#!/bin/bash
# Contrôles structurels de la validation de livraison : une seule liste
# (`structural_checks` d'aic.sh), lancée par `aic.sh ship`, jamais recopiée dans la
# procédure. Vérifie la liste et ses options (runtime et miroir), le renvoi de la
# procédure, puis le comportement : ordre, pas d'arrêt au premier échec, états
# selon la nature, outillage source omis s'il est absent, code 1 pour chaque contrôle
# bloquant en échec, code 0 quand seuls des avertissements restent.

set -euo pipefail

cd "$(dirname "$0")/../.."
ROOT="$PWD"
TMP="$(mktemp -d)" || { echo "✗ mktemp a échoué" >&2; exit 1; }
trap 'rm -rf "$TMP"' EXIT

fail() { echo "✗ test-ship-structural-checks : $1" >&2; exit 1; }

# Contrat attendu : retirer un contrôle, changer son ordre, ses options ou sa nature
# doit faire échouer ce test.
cat > "$TMP/expected" <<'EOF'
bloquant check-shims.sh
bloquant check-skills-parity.sh
bloquant check-agent-config.sh
bloquant check-ai-references.sh
bloquant check-features.sh --no-write
bloquant check-feature-docs.sh
informatif check-feature-coverage.sh
informatif check-feature-freshness.sh --worktree --warn
indicatif check-touches-breadth.sh
informatif check-product-links.sh
bloquant aic.sh knowledge check-links --gate --copies --reviews --changed
source check-dogfood-drift.sh
source check-text-hygiene.sh
EOF

# list_of <fichier> : « nature commande » de chaque ligne de la liste.
list_of() {
  awk '/^structural_checks\(\)/ { f = 1; next } f && /^EOF$/ { exit } f && /\|/' "$1" \
    | sed -E 's/^([^|]*)\|.*\|([^|]*)$/\1 \2/'
}
# Rendu minimal de la seule condition utilisée par le miroir : mode <> strict / strict.
render() {
  if [[ "$1" == strict ]]; then
    sed -E "s/\{% if adoption_mode == 'strict' %\}([^{]*)(\{% else %\}[^{]*)?\{% endif %\}/\1/g" "$2"
  else
    sed -E "s/\{% if adoption_mode == 'strict' %\}[^{]*(\{% else %\}([^{]*))?\{% endif %\}/\2/g" "$2"
  fi
}
MIRROR=template/.ai/scripts/aic.sh.jinja
list_of .ai/scripts/aic.sh > "$TMP/runtime"
diff "$TMP/expected" "$TMP/runtime" || fail "liste des contrôles d'aic.sh différente du contrat"
render standard "$MIRROR" > "$TMP/standard.sh"
list_of "$TMP/standard.sh" | diff "$TMP/expected" - || fail "liste du miroir (standard) différente du contrat"
render strict "$MIRROR" > "$TMP/strict.sh"
sed -E 's/^bloquant check-feature-docs\.sh$/& --strict/; s/^informatif (check-feature-coverage\.sh)$/bloquant \1 --strict/' \
  "$TMP/expected" > "$TMP/expected-strict"
list_of "$TMP/strict.sh" | diff "$TMP/expected-strict" - || fail "liste du miroir (strict) différente du contrat"

# La procédure renvoie à la commande, sans copie de la liste.
check_gate() {
  local gate="$1" phase1 commands name
  phase1="$(awk '/^### Phase 1 /{ f = 1; next } /^### /{ f = 0 } f' "$gate")"
  commands="$(grep -E '^[[:space:]]*(if .*)?bash ' <<<"$phase1" || true)"
  [[ "$commands" == "bash .ai/scripts/aic.sh ship" ]] \
    || { echo "$gate : la Phase 1 doit lancer la seule commande aic.sh ship, lu : $commands"; return 1; }
  # Aucune ligne du tableau de preuve ne redouble un contrôle de la commande.
  while read -r _ name _; do
    [[ "$name" == aic.sh ]] && name=check-links
    if grep -E "^\| *(aic\.sh knowledge )?${name%.sh}" "$gate" | grep -v -- '--strict <scope/id>' >/dev/null; then
      echo "$gate : le tableau recopie $name"; return 1
    fi
  done < "$TMP/expected"
  # Tout contrôle cité par la procédure est lancé par la commande ou par sa phase propre.
  while IFS= read -r name; do
    case "$name" in check-review-evidence.sh|check-baseline-regression.sh) continue ;; esac
    grep -E "^[a-z]+ $name( |\$)" "$TMP/runtime" >/dev/null \
      || { echo "$gate : $name cité par la procédure mais absent de la commande"; return 1; }
  done < <(grep -oE 'check-[a-z-]+\.sh' "$gate" | sort -u)
}
GATE=.ai/workflows/quality-gate.md
for gate in "$GATE" "template/$GATE.jinja"; do
  msg="$(check_gate "$gate")" || fail "$msg"
done
# Le garde mord : contrôle ajouté à la procédure seule, commande ou ligne de tableau recopiée.
{ cat "$GATE"; echo 'Lancer aussi `check-nouveau.sh`.'; } > "$TMP/g1.md"
check_gate "$TMP/g1.md" >/dev/null && fail "un contrôle cité hors de la commande passe inaperçu"
awk '{ print } /^bash .ai\/scripts\/aic.sh ship$/ { print "bash .ai/scripts/check-shims.sh" }' "$GATE" > "$TMP/g2.md"
check_gate "$TMP/g2.md" >/dev/null && fail "une commande recopiée passe inaperçue"
{ cat "$GATE"; echo '| check-shims | ✅ / ❌ | x |'; } > "$TMP/g3.md"
check_gate "$TMP/g3.md" >/dev/null && fail "une ligne de tableau recopiée passe inaperçue"
echo "  ✓ une seule liste, renvoi de la procédure, miroir standard et strict"

# ── Comportement, contrôles simulés ──
W="$TMP/w"
mkdir -p "$W/.ai/scripts"
(cd "$W" && git init -q && git config user.email t@example.com && git config user.name T \
  && printf 'x\n' > a.txt && git add a.txt && git commit -qm init)
cp .ai/scripts/aic.sh .ai/scripts/_vcs.sh .ai/scripts/_lib.sh "$W/.ai/scripts/"
export STUB_LOG="$TMP/log"
stub() { # <script> <code> <sortie>
  printf '#!/bin/bash\necho "%s${*:+ $*}" >> "$STUB_LOG"\nprintf "%%b\\n" %q\nexit %s\n' "$1" "$3" "$2" > "$W/.ai/scripts/$1"
}
for s in check-review-evidence.sh check-baseline-regression.sh measure-context-size.sh review-delta.sh; do
  stub "$s" 0 "ok"
done
stub check-shims.sh 1 "détail shims\n❌ FAIL"
stub check-skills-parity.sh 0 "✅ PASS"
stub check-agent-config.sh 0 "  \033[33m⚠\033[0m réglage douteux\n⚠️  PASS avec 1 warning(s)"
stub check-ai-references.sh 2 "référence a|b cassée"
stub check-features.sh 0 "✅ PASS"
stub check-feature-docs.sh 0 "✅ PASS"
stub check-feature-coverage.sh 3 "panne"
stub check-feature-freshness.sh 0 "    - core/x (x.md) ← a.sh\n✅ OK (--warn)"
stub check-touches-breadth.sh 0 "    - a  (5 features : x)\nAdvisory"
stub check-product-links.sh 0 "  Décalages produit :\n    - core/x : écart\n✅ OK (--warn)"
stub knowledge.sh 0 "Liens métier : aucun problème."

ship() { : > "$STUB_LOG"; (cd "$W" && bash .ai/scripts/aic.sh ship) > "$TMP/out" 2>&1; }
expect_rc() { # <code attendu> <cas>
  local rc=0
  ship || rc=$?
  [[ "$rc" -eq "$1" ]] || { cat "$TMP/out" >&2; fail "$2 : code $1 attendu, lu $rc"; }
  grep -F "Prochaine action minimale" "$TMP/out" >/dev/null || fail "$2 : rapport incomplet"
}
expect_rc 1 "contrôles bloquants en échec"
row() { grep -F "| $1 | $2 | $3 | $4" "$TMP/out" >/dev/null || { cat "$TMP/out" >&2; fail "ligne absente : $1 | $2 | $3 | $4"; }; }
row "check-shims.sh" bloquant "❌" "code 1 ; ❌ FAIL"
row "check-skills-parity.sh" bloquant "✅" ""
row "check-agent-config.sh" bloquant "⚠️" "2 ligne(s) de constat"
row "check-ai-references.sh" bloquant "❌" "code 2 ; référence a/b cassée"
row "check-feature-coverage.sh" informatif "⚠️" "code 3 ; panne"
row "check-feature-freshness.sh --worktree --warn" informatif "⚠️" "1 ligne(s) de constat"
row "check-touches-breadth.sh" indicatif "ℹ️" "1 ligne(s) de constat"
row "check-product-links.sh" informatif "⚠️" "1 ligne(s) de constat"
row "aic.sh knowledge check-links --gate --copies --reviews --changed" bloquant "✅" ""
grep -F "> détail shims" "$TMP/out" >/dev/null || fail "extrait du contrôle rouge absent"
if grep -E '^\| check-(dogfood-drift|text-hygiene)' "$TMP/out" >/dev/null; then fail "outillage source absent mais affiché"; fi

stub check-dogfood-drift.sh 1 "❌ dérive"
stub check-text-hygiene.sh 0 "ok"
stub knowledge.sh 0 "- core/x -> feature://a/b : fiche absente"
expect_rc 1 "outillage source en échec"
row "check-dogfood-drift.sh" bloquant "❌" "code 1"
row "check-text-hygiene.sh" bloquant "✅" ""
row "aic.sh knowledge check-links --gate --copies --reviews --changed" bloquant "⚠️" "1 ligne(s) de constat"

# Ordre et options réellement passés ; une seule exécution par contrôle.
sed -E 's/^[a-z]+ //; s/^aic\.sh knowledge /knowledge.sh /' "$TMP/expected" > "$TMP/calls-expected"
grep -vE '^(check-review-evidence|check-baseline-regression|measure-context-size|review-delta)\.sh' "$STUB_LOG" \
  | diff "$TMP/calls-expected" - || fail "ordre, options ou nombre d'exécutions différents du contrat"

# Un test par contrôle bloquant : seul en échec, il suffit à rendre 1. Un contrôle
# informatif ou indicatif, en constat ou en panne, laisse 0.
while read -r _ check _; do
  [[ "$check" == aic.sh ]] && check=knowledge.sh
  stub "$check" 0 "✅ PASS"
done < "$TMP/expected"
expect_rc 0 "tous les contrôles verts"
while read -r nature check _; do
  [[ "$check" == aic.sh ]] && check=knowledge.sh
  case "$nature" in
    bloquant|source) stub "$check" 1 "❌ FAIL"; expect_rc 1 "$check seul en échec" ;;
    *) stub "$check" 0 "    - constat"; expect_rc 0 "$check en constat"
       stub "$check" 2 "panne"; expect_rc 0 "$check en panne" ;;
  esac
  stub "$check" 0 "✅ PASS"
done < "$TMP/expected"
stub check-features.sh 0 "⚠️  avertissement"
expect_rc 0 "avertissement d'un contrôle bloquant"
echo "  ✓ ordre, options, états, code 1 par contrôle bloquant, 0 sur avertissement"

# ── Fiche nommée (`aic.sh ship <scope/id>`) : blocage ouvert refusé, le reste signalé ──
if command -v jq >/dev/null 2>&1; then
  stub check-features.sh 0 "✅ PASS"
  mkdir -p "$W/.docs/features/t"
  today="$(date -u +%Y-%m-%d)"
  printf '## %s — entrée\n' "$today" > "$W/.docs/features/t/frais.worklog.md"
  printf '## 2020-01-01 — vieille entrée\n' > "$W/.docs/features/t/vieux.worklog.md"
  cat > "$W/.ai/scripts/build-feature-index.sh" <<'IDX'
#!/bin/bash
cat <<'JSON'
{"features":[
 {"id":"bloque","scope":"t","path":".docs/features/t/frais.md","progress":{"phase":"review","blockers":["attente externe"]}},
 {"id":"sain","scope":"t","path":".docs/features/t/frais.md","progress":{"phase":"test","blockers":[]}},
 {"id":"tot","scope":"t","path":".docs/features/t/vieux.md","progress":{"phase":"implement","blockers":[]}}
]}
JSON
IDX
  ship_named() { : > "$STUB_LOG"; (cd "$W" && bash .ai/scripts/aic.sh ship "$1") > "$TMP/out" 2>&1; }
  rc=0; ship_named t/sain || rc=$?
  [[ "$rc" -eq 0 ]] || { cat "$TMP/out" >&2; fail "fiche saine nommée : code 0 attendu, lu $rc"; }
  grep -F "aucun blocage ouvert" "$TMP/out" >/dev/null && grep -F "phase test" "$TMP/out" >/dev/null \
    && grep -F "dernière entrée du $today" "$TMP/out" >/dev/null || { cat "$TMP/out" >&2; fail "fiche saine : constats verts attendus"; }
  rc=0; ship_named t/bloque || rc=$?
  [[ "$rc" -eq 1 ]] || { cat "$TMP/out" >&2; fail "fiche avec blocage ouvert nommée : code 1 attendu, lu $rc"; }
  grep -F "attente externe" "$TMP/out" >/dev/null || fail "le blocage n'est pas nommé"
  rc=0; ship_named t/tot || rc=$?
  [[ "$rc" -eq 0 ]] || { cat "$TMP/out" >&2; fail "phase tôt et journal ancien : avertissements seulement, code 0 attendu, lu $rc"; }
  grep -F "phase 'implement'" "$TMP/out" >/dev/null && grep -F "plus de 14 jours" "$TMP/out" >/dev/null \
    || { cat "$TMP/out" >&2; fail "phase hors test/review/done et journal ancien : avertissements attendus"; }
  rc=0; ship_named t/inconnue || rc=$?
  [[ "$rc" -eq 0 ]] || fail "fiche inconnue : avertissement seulement"
  rc=0; ship || rc=$?
  [[ "$rc" -eq 0 ]] || fail "sans fiche nommée, le blocage d'une fiche ne doit rien changer"
  grep -F "Fiche nommée" "$TMP/out" >/dev/null && fail "section fiche nommée affichée sans fiche"
  # Sans nom, une fiche ou un journal indexé désigne sa fiche : blocage signalé, code 0.
  printf '# fiche\n' > "$W/.docs/features/t/frais.md"
  (cd "$W" && git add .docs/features/t/frais.worklog.md)
  rc=0; ship || rc=$?
  [[ "$rc" -eq 0 ]] || { cat "$TMP/out" >&2; fail "blocage d'une fiche indexée sans nom : code 0 attendu, lu $rc"; }
  grep -F -- "- ⚠️ t/bloque : attente externe" "$TMP/out" >/dev/null || { cat "$TMP/out" >&2; fail "blocage de la fiche indexée non signalé"; }
  (cd "$W" && git reset -q && git add .docs/features/t/vieux.worklog.md)
  ship || fail "fiche indexée sans blocage : code 0 attendu"
  grep -F "Blocages ouverts" "$TMP/out" >/dev/null && fail "blocage signalé alors que sa fiche n'est pas indexée"
  (cd "$W" && git reset -q)
  echo "  ✓ fiche nommée : blocage ouvert refusé, phase et journal signalés, sans nom aucun effet"
fi

# ── Les motifs de constat reconnaissent les vraies sorties (code 0 avec constat) ──
R="$TMP/r"
mkdir -p "$R/.ai" "$R/.docs/features/core" "$R/src"
cp -R "$ROOT/.ai/scripts" "$ROOT/.ai/schema" "$R/.ai/"
rm -f "$R/.ai/scripts/check-dogfood-drift.sh" "$R/.ai/scripts/check-text-hygiene.sh"
printf 'docs_root: ".docs"\nproject_id: "ship-test"\nknowledge:\n  reviews_strict: false\n' > "$R/.ai/config.yml"
printf 'export const a = 1;\n' > "$R/src/a.ts"
cp "$R/src/a.ts" "$R/src/orphelin.ts"
printf -- '---\nid: x\nscope: core\ntitle: X\nstatus: active\ntype: feature\ndepends_on: []\ntouches:\n  - src/a.ts\n  - src*/**.css\nexternal_refs:\n  knowledge_applies: [feature://core/absente]\nprogress:\n  phase: implement\n  updated: 2026-12-20\n---\n\n# X\n' \
  > "$R/.docs/features/core/x.md"
(cd "$R" && git init -q && git config user.email t@example.com && git config user.name T \
  && git add . && git commit -qm init && printf '// modifié\n' >> src/a.ts)
# Dépôt sans shims : code 1 par un vrai contrôle bloquant. Le cas sain (code 0) est
# vérifié sur un vrai rendu par test-quality-gate-adoption-mode.sh et le smoke.
rc=0
(cd "$R" && bash .ai/scripts/aic.sh ship) > "$TMP/out" 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || { cat "$TMP/out" >&2; fail "aic.sh ship (vrais contrôles) : code 1 attendu, lu $rc"; }
row "check-shims.sh" bloquant "❌" "code 1"
row "check-feature-coverage.sh" informatif "⚠️" "1 ligne(s) de constat"
row "check-feature-freshness.sh --worktree --warn" informatif "⚠️" "1 ligne(s) de constat"
row "check-touches-breadth.sh" indicatif "ℹ️" "1 ligne(s) de constat"
row "aic.sh knowledge check-links --gate --copies --reviews --changed" bloquant "⚠️" "1 ligne(s) de constat"
echo "  ✓ constats réels reconnus malgré un code 0"

echo "✅ test-ship-structural-checks"
