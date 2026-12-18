#!/bin/bash
# tests/unit/test-auto-progress-filter.sh
#
# Couvre _lib.sh::is_structural_feature_edit (helper Phase 2 #4) et le
# comportement du filtre de transition spec→implement dans
# auto-progress.sh.
#
# 7 cas obligatoires (cf. workflow/auto-progress-file-filter Validation) :
#   1. .docs/features/** seul → no-bump
#   2. *.worklog.md seul → no-bump
#   3. source matchant touches: direct → bump
#   4. test matchant touches: direct → bump (TDD)
#   5. touches_shared: seul → no-bump (helper agnostique : caller filtre)
#   6. feature sans touches: → no-bump (en pratique, pas dans trace)
#   7. override env d'extensions exclues
#   8. docs_root=docs : dossier des fiches (checkpoint inclus) et
#      documentation sous docs_root ne font pas passer en implement ;
#      opt-out progress.auto_transitions.docs_count_as_edit (E2E W/X)
#
# Plus : tests directs sur is_structural_feature_edit isolément.

set -uo pipefail

cd "$(dirname "$0")/../.." || exit 1
repo_root=$(pwd)

# shellcheck source=../../.ai/scripts/_lib.sh
. "$repo_root/.ai/scripts/_lib.sh"

pass=0
fail=0
failures=()

assert_structural() {
  local desc="$1" feat="$2" file="$3"
  if is_structural_feature_edit "$feat" "$file"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    failures+=("STRUCTUREL attendu : $desc — feat='$feat' file='$file'")
  fi
}

assert_not_structural() {
  local desc="$1" feat="$2" file="$3"
  if is_structural_feature_edit "$feat" "$file"; then
    fail=$((fail + 1))
    failures+=("NON-STRUCTUREL attendu : $desc — feat='$feat' file='$file'")
  else
    pass=$((pass + 1))
  fi
}

FEAT=".docs/features/quality/example.md"

# ─── Cas 1 : édit fiche feature seule → non-structurel ───
assert_not_structural "fiche feature exclue" "$FEAT" ".docs/features/quality/example.md"
assert_not_structural "autre fiche feature exclue" "$FEAT" ".docs/features/core/other.md"

# ─── Cas 2 : worklog seul → non-structurel ───
assert_not_structural "worklog dans .docs exclu" "$FEAT" ".docs/features/quality/example.worklog.md"
assert_not_structural "worklog hors .docs exclu" "$FEAT" "tests/foo.worklog.md"

# ─── Cas 3 : source structurel → structurel ───
assert_structural "source bash" "$FEAT" ".ai/scripts/foo.sh"
assert_structural "source ts" "$FEAT" "src/auth/login.ts"
assert_structural "source python" "$FEAT" "lib/utils.py"

# ─── Cas 4 : test = structurel (TDD valide) ───
assert_structural "test unit bash" "$FEAT" "tests/unit/test-foo.sh"
assert_structural "test source" "$FEAT" "tests/foo.test.ts"

# ─── Cas 5 : touches_shared → helper agnostique, structurel ───
# Le helper ne sait pas si touches/shared. C'est au caller (auto-progress.sh)
# de filtrer en amont via features_matching_path. Le helper reste structurel
# sur n'importe quel chemin non-noise.
assert_structural "fichier transverse (caller filtre direct vs shared)" "$FEAT" "shared/utils.sh"

# ─── Cas 6 : .lock exclu ───
assert_not_structural ".lock exclu" "$FEAT" "package-lock.json.lock"
assert_not_structural "Cargo.lock exclu" "$FEAT" "Cargo.lock"

# ─── Cas 7 : .ai/.* fichiers cachés (logs/cache auto) exclus ───
assert_not_structural ".ai/.feature-index.json" "$FEAT" ".ai/.feature-index.json"
assert_not_structural ".ai/.session-edits.log" "$FEAT" ".ai/.session-edits.log"
assert_not_structural ".ai/.context-relevance.jsonl" "$FEAT" ".ai/.context-relevance.jsonl"
assert_structural ".ai/scripts/x.sh OK (pas dans .ai/.*)" "$FEAT" ".ai/scripts/foo.sh"

# ─── Cas 8 : .md normal NON exclu (livrable doc possible) ───
assert_structural "README.md non exclu" "$FEAT" "README.md"
assert_structural ".md hors .docs/features OK" "$FEAT" "docs/architecture.md"

# ─── Cas 9 : override env AI_CONTEXT_AUTO_PROGRESS_FILTER_EXT ───
(
  export AI_CONTEXT_AUTO_PROGRESS_FILTER_EXT=".tmp,.bak"
  if is_structural_feature_edit "$FEAT" "src/foo.tmp"; then
    fail=$((fail + 1))
    failures+=("override env : .tmp devrait être exclu")
  else
    pass=$((pass + 1))
  fi
  if is_structural_feature_edit "$FEAT" "src/foo.sh"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    failures+=("override env : .sh non listé devrait rester structurel")
  fi
)

# ─── Cas 10 : path normalisé (./prefix retiré) ───
assert_structural "path avec ./ prefix" "$FEAT" "./src/foo.sh"
assert_not_structural ".docs avec ./ prefix exclu" "$FEAT" "./.docs/features/x.md"

# ─── Cas 11 : entrées vides → non-structurel (best-effort) ───
assert_not_structural "feature_path vide" "" "src/foo.sh"
assert_not_structural "file_path vide" "$FEAT" ""

# ─── Cas 12 : docs_root ≠ .docs (dépôt généré avec docs_root=docs) ───
# Régression ticketing.apps : le dossier des fiches était codé en dur sur
# .docs/features, et la documentation sous docs_root comptait comme un début
# d'implémentation.
assert_implementation() {
  local desc="$1" feat="$2" file="$3" cfg="${4:-}"
  if is_implementation_edit "$feat" "$file" "$cfg"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    failures+=("IMPLÉMENTATION attendue : $desc — file='$file'")
  fi
}

assert_not_implementation() {
  local desc="$1" feat="$2" file="$3" cfg="${4:-}"
  if is_implementation_edit "$feat" "$file" "$cfg"; then
    fail=$((fail + 1))
    failures+=("NON-IMPLÉMENTATION attendue : $desc — file='$file'")
  else
    pass=$((pass + 1))
  fi
}

saved_docs_root="$AI_CONTEXT_DOCS_ROOT"
saved_features_dir="$AI_CONTEXT_FEATURES_DIR"
AI_CONTEXT_DOCS_ROOT="docs"
AI_CONTEXT_FEATURES_DIR="docs/features"
FEAT_DOCS="docs/features/front/order-entry.md"
cfg_dir=$(mktemp -d 2>/dev/null || mktemp -d -t 'apf-cfg') || {
  echo "FAIL: impossible de créer la fixture de configuration" >&2
  exit 1
}
[[ -n "$cfg_dir" && -d "$cfg_dir" ]] || exit 1
printf 'progress:\n  auto_transitions:\n    docs_count_as_edit: false\n' > "$cfg_dir/off.yml"
printf 'progress:\n  auto_transitions:\n    docs_count_as_edit: true\n' > "$cfg_dir/on.yml"

assert_not_structural "docs_root=docs : fiche exclue" "$FEAT_DOCS" "docs/features/front/order-entry.md"
assert_not_structural "docs_root=docs : checkpoint de fiche exclu" "$FEAT_DOCS" "docs/features/front/order-entry/checkpoint.md"
assert_not_structural "docs_root=docs : .docs/features reste exclu (compat)" "$FEAT_DOCS" ".docs/features/front/x.md"
assert_structural "docs_root=docs : référence sous docs_root reste tracée par le journal" "$FEAT_DOCS" "docs/reference/migration/order-entry.md"
assert_not_implementation "docs_root=docs : checkpoint ne fait pas passer en implement" "$FEAT_DOCS" "docs/features/front/order-entry/checkpoint.md" "$cfg_dir/off.yml"
assert_not_implementation "docs_root=docs : référence sous docs_root ne fait pas passer en implement" "$FEAT_DOCS" "docs/reference/migration/order-entry.md" "$cfg_dir/off.yml"
assert_not_implementation "docs_root=docs : référence sans config (défaut false)" "$FEAT_DOCS" "./docs/reference/migration/order-entry.md" "$cfg_dir/absent.yml"
assert_implementation "docs_root=docs : source = implémentation" "$FEAT_DOCS" "src/order-entry/page.ts" "$cfg_dir/off.yml"
assert_implementation "docs_root=docs : docs hors docs_root/ (préfixe seul) = implémentation" "$FEAT_DOCS" "docsite/index.md" "$cfg_dir/off.yml"
if command -v yq >/dev/null 2>&1; then
  assert_implementation "opt-out docs_count_as_edit=true : référence redevient implémentation" "$FEAT_DOCS" "docs/reference/migration/order-entry.md" "$cfg_dir/on.yml"
  assert_not_implementation "opt-out docs_count_as_edit=true : checkpoint reste exclu" "$FEAT_DOCS" "docs/features/front/order-entry/checkpoint.md" "$cfg_dir/on.yml"
else
  echo "SKIP: opt-out docs_count_as_edit (yq absent, read_config retombe sur le défaut)"
fi

AI_CONTEXT_DOCS_ROOT="$saved_docs_root"
AI_CONTEXT_FEATURES_DIR="$saved_features_dir"

# docs_root par défaut (.docs) : même règle, référence hors fiches exclue de la transition.
assert_structural ".docs/reference reste tracé par le journal" "$FEAT" ".docs/reference/x.md"
assert_not_implementation ".docs/reference ne fait pas passer en implement" "$FEAT" ".docs/reference/x.md" "$cfg_dir/off.yml"
assert_implementation "README.md hors docs_root = implémentation" "$FEAT" "README.md" "$cfg_dir/off.yml"
rm -rf "$cfg_dir"

# ─── E2E : auto-progress.sh complet (Finding 2 Codex post-77d6d16) ───
# Setup : tmp repo avec mini structure .ai/, fiche feature spec + index
# + .session-edits.flushed. Lance auto-progress.sh, vérifie phase finale.

setup_tmp_repo_e2e() {
  local d
  d=$(mktemp -d 2>/dev/null || mktemp -d -t 'apf-e2e') || return 1
  [[ -n "$d" && -d "$d" ]] || return 1
  mkdir -p "$d/.ai/scripts" "$d/.docs/features/test" || return 1
  cp "$repo_root/.ai/scripts/_lib.sh" "$d/.ai/scripts/_lib.sh" || return 1
  cp "$repo_root/.ai/scripts/auto-progress.sh" "$d/.ai/scripts/auto-progress.sh" || return 1
  cp "$repo_root/.ai/scripts/build-feature-index.sh" "$d/.ai/scripts/build-feature-index.sh" || return 1
  # Mini config schema
  mkdir -p "$d/.ai/schema" || return 1
  cat > "$d/.ai/schema/feature.schema.json" <<'EOF'
{"$schema":"https://json-schema.org/draft-07/schema#","type":"object","required":["id","scope","title","status"]}
EOF
  printf '%s\n' "$d"
}

# Cas E2E A : trace source direct → phase devient implement
tmp_a=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_a/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
EOF
cat > "$tmp_a/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_a/.ai/.session-edits.flushed"
(cd "$tmp_a" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_a=$?
if [[ $rc_a -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E A : auto-progress.sh a rendu rc=$rc_a (contrat : 0 toujours)"); fi
phase_after=$(grep '^  phase:' "$tmp_a/.docs/features/test/feat.md" | sed -n 1p | sed 's/^  phase:[[:space:]]*//')
if [[ "$phase_after" == "implement" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E A trace source direct → phase=implement"
else
  fail=$((fail + 1))
  failures+=("cas E2E A : phase attendue=implement, obtenue=$phase_after")
fi
rm -rf "$tmp_a"

# Cas E2E B : trace .docs/features/** seule → no-bump
tmp_b=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_b/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
EOF
# Index : feat touches src/foo.sh ET .docs/features/** (cas où la fiche
# elle-même serait listée artificiellement). Trace : seule la fiche éditée.
cat > "$tmp_b/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh",".docs/features/test/feat.md"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":".docs/features/test/feat.md","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_b/.ai/.session-edits.flushed"
(cd "$tmp_b" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_b=$?
if [[ $rc_b -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E B : auto-progress.sh a rendu rc=$rc_b (contrat : 0 toujours)"); fi
phase_after=$(grep '^  phase:' "$tmp_b/.docs/features/test/feat.md" | sed -n 1p | sed 's/^  phase:[[:space:]]*//')
if [[ "$phase_after" == "spec" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E B trace .docs/features/** seule → no-bump"
else
  fail=$((fail + 1))
  failures+=("cas E2E B : phase attendue=spec (no-bump), obtenue=$phase_after")
fi
rm -rf "$tmp_b"

# Cas E2E C : trace stale (fichier sans touches direct dans index) → no-bump
# (Finding 1 Codex post-77d6d16 : revalidation index courant.)
tmp_c=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_c/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
EOF
# Index : feat touches uniquement src/foo.sh. Trace : src/stale.sh
# (pas dans touches: direct, simulant trace stale après rebuild index).
cat > "$tmp_c/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/stale.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_c/.ai/.session-edits.flushed"
(cd "$tmp_c" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_c=$?
if [[ $rc_c -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E C : auto-progress.sh a rendu rc=$rc_c (contrat : 0 toujours)"); fi
phase_after=$(grep '^  phase:' "$tmp_c/.docs/features/test/feat.md" | sed -n 1p | sed 's/^  phase:[[:space:]]*//')
if [[ "$phase_after" == "spec" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E C trace stale → no-bump (revalidation index)"
else
  fail=$((fail + 1))
  failures+=("cas E2E C : phase attendue=spec (no-bump trace stale), obtenue=$phase_after")
fi
rm -rf "$tmp_c"

# Cas E2E D : trace mix structurel + non-structurel matchant touches: → bump
tmp_d=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_d/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
  - .docs/features/test/feat.md
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
EOF
cat > "$tmp_d/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh",".docs/features/test/feat.md"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":".docs/features/test/feat.md","ts":"2026-05-07T00:00:00Z"}\n{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:01Z"}\n' > "$tmp_d/.ai/.session-edits.flushed"
(cd "$tmp_d" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_d=$?
if [[ $rc_d -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E D : auto-progress.sh a rendu rc=$rc_d (contrat : 0 toujours)"); fi
phase_after=$(grep '^  phase:' "$tmp_d/.docs/features/test/feat.md" | sed -n 1p | sed 's/^  phase:[[:space:]]*//')
if [[ "$phase_after" == "implement" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E D mix .md + source structurel → bump"
else
  fail=$((fail + 1))
  failures+=("cas E2E D : phase attendue=implement (au moins 1 source), obtenue=$phase_after")
fi
rm -rf "$tmp_d"

# Cas E2E E : chemin de fiche contenant un espace → TSV parse sur tab uniquement
tmp_e=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_e/.docs/features/test/feat space.md" <<'EOF'
---
id: feat space
scope: test
title: Test path with space
status: active
touches:
  - src/foo.sh
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
EOF
cat > "$tmp_e/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat space","path":".docs/features/test/feat space.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat space","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_e/.ai/.session-edits.flushed"
(cd "$tmp_e" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_e=$?
if [[ $rc_e -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E E : auto-progress.sh a rendu rc=$rc_e (contrat : 0 toujours)"); fi
phase_after=$(grep '^  phase:' "$tmp_e/.docs/features/test/feat space.md" | sed -n 1p | sed 's/^  phase:[[:space:]]*//')
if [[ "$phase_after" == "implement" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E E chemin fiche avec espace → phase=implement"
else
  fail=$((fail + 1))
  failures+=("cas E2E E : phase attendue=implement avec chemin espace, obtenue=$phase_after")
fi
rm -rf "$tmp_e"

# Cas E2E F : fiche status: archived + phase: spec → jamais de bump (D-H2,
# garde de scellement — cf. .ai/workflows/feature-done.md § NON-NEGOTIABLE).
# Le témoin actif/spec (cas E2E A) continue de transitionner normalement.
tmp_f=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_f/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: archived
touches:
  - src/foo.sh
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
EOF
cat > "$tmp_f/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"archived","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_f/.ai/.session-edits.flushed"
cp "$tmp_f/.docs/features/test/feat.md" "$tmp_f/.docs/features/test/feat.md.before"
(cd "$tmp_f" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_f=$?
if [[ $rc_f -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E F : auto-progress.sh a rendu rc=$rc_f (contrat : 0 toujours)"); fi
if diff -q "$tmp_f/.docs/features/test/feat.md" "$tmp_f/.docs/features/test/feat.md.before" >/dev/null 2>&1; then
  pass=$((pass + 1))
  echo "PASS: cas E2E F status archived + phase spec → fiche byte-identique (garde scellement)"
else
  fail=$((fail + 1))
  failures+=("cas E2E F : la fiche status:archived a été modifiée par auto-progress.sh")
fi
if [[ -f "$tmp_f/.docs/features/test/feat.worklog.md" ]]; then
  fail=$((fail + 1))
  failures+=("cas E2E F : un worklog a été créé pour une feature status:archived")
else
  pass=$((pass + 1))
  echo "PASS: cas E2E F aucun worklog créé (garde scellement)"
fi
rm -rf "$tmp_f"

# ─── Rapport ───
# Cas E2E G : index périmé (phase cachée spec) mais fiche réelle en phase review
# → aucun bump, aucun worklog, aucun snapshot (D-H4 : la fiche est la source de vérité).
tmp_g=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_g/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase: review
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
EOF
cat > "$tmp_g/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_g/.ai/.session-edits.flushed"
cp "$tmp_g/.docs/features/test/feat.md" "$tmp_g/.docs/features/test/feat.md.before"
(cd "$tmp_g" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_g=$?
if [[ $rc_g -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E G : auto-progress.sh a rendu rc=$rc_g (contrat : 0 toujours)"); fi
if diff -q "$tmp_g/.docs/features/test/feat.md" "$tmp_g/.docs/features/test/feat.md.before" >/dev/null 2>&1 \
   && [[ ! -f "$tmp_g/.docs/features/test/feat.worklog.md" ]] && [[ ! -s "$tmp_g/.ai/.progress-history.jsonl" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E G index périmé (phase spec) vs fiche review → aucun bump, aucun worklog, aucun snapshot"
else
  fail=$((fail + 1))
  failures+=("cas E2E G : un cache périmé a fabriqué une transition (fiche modifiée, worklog ou snapshot créé)")
fi
rm -rf "$tmp_g"

# Cas E2E H : index périmé (statut caché done) mais fiche réelle active/spec
# → la transition a lieu et le snapshot mémorise le statut réel (active), pas
# le cache — sinon /aic undo rescellerait la fiche (D-H4).
tmp_h=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_h/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
EOF
cat > "$tmp_h/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"done","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_h/.ai/.session-edits.flushed"
(cd "$tmp_h" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_h=$?
if [[ $rc_h -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E H : auto-progress.sh a rendu rc=$rc_h (contrat : 0 toujours)"); fi
phase_h=$(grep '^  phase:' "$tmp_h/.docs/features/test/feat.md" | sed -n 1p | sed 's/^  phase:[[:space:]]*//')
snap_status_h=$(tail -n 1 "$tmp_h/.ai/.progress-history.jsonl" 2>/dev/null | jq -r '.from.status + "/" + .to.status' 2>/dev/null)
if [[ "$phase_h" == "implement" && "$snap_status_h" == "active/active" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E H index périmé (status done) vs fiche active/spec → bump et snapshot from/to status=active"
else
  fail=$((fail + 1))
  failures+=("cas E2E H : phase=$phase_h (attendu implement), snapshot status=$snap_status_h (attendu active/active)")
fi
rm -rf "$tmp_h"

# Cas E2E I : `phase: "spec"` (quoté) → le patch doit remplacer la forme quotée, sinon
# la garde (qui normalise) accepterait une transition non appliquée (revue adverse n°3).
tmp_i=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_i/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase: "spec"
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
EOF
cat > "$tmp_i/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_i/.ai/.session-edits.flushed"
(cd "$tmp_i" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_i=$?
if [[ $rc_i -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E I : auto-progress.sh a rendu rc=$rc_i (contrat : 0 toujours)"); fi
phase_i=$(grep '^  phase:' "$tmp_i/.docs/features/test/feat.md" | sed -n 1p | sed 's/^  phase:[[:space:]]*//')
if [[ "$phase_i" == "implement" ]] && [[ -f "$tmp_i/.docs/features/test/feat.worklog.md" ]] && [[ -s "$tmp_i/.ai/.progress-history.jsonl" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E I phase quotée \"spec\" → implement, worklog et snapshot écrits"
else
  fail=$((fail + 1))
  failures+=("cas E2E I : phase=$phase_i (attendu implement), worklog/snapshot manquants")
fi
rm -rf "$tmp_i"

# Cas E2E J : fiche réellement en `review`, mais le CORPS markdown contient « phase: implement »
# et l'index périmé dit `spec` → la preuve post-patch doit rester bornée au frontmatter :
# aucune modification, aucun worklog, aucun snapshot.
tmp_j=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_j/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase: review
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test

Exemple de frontmatter cible :

  phase: implement

EOF
cat > "$tmp_j/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_j/.ai/.session-edits.flushed"
cp "$tmp_j/.docs/features/test/feat.md" "$tmp_j/.docs/features/test/feat.md.before"
(cd "$tmp_j" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_j=$?
if [[ $rc_j -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E J : auto-progress.sh a rendu rc=$rc_j (contrat : 0 toujours)"); fi
if diff -q "$tmp_j/.docs/features/test/feat.md" "$tmp_j/.docs/features/test/feat.md.before" >/dev/null 2>&1 \
   && [[ ! -f "$tmp_j/.docs/features/test/feat.worklog.md" ]] && [[ ! -s "$tmp_j/.ai/.progress-history.jsonl" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E J « phase: implement » dans le corps + fiche review → aucune transition fabriquée"
else
  fail=$((fail + 1))
  failures+=("cas E2E J : une transition a été enregistrée alors que le frontmatter reste en review")
fi
rm -rf "$tmp_j"

# Cas E2E K : `phase: spec # à confirmer` (commentaire inline) → remplacé comme un `spec` nu.
tmp_k=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_k/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase: spec # à confirmer
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
EOF
cat > "$tmp_k/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_k/.ai/.session-edits.flushed"
(cd "$tmp_k" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_k=$?
if [[ $rc_k -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E K : auto-progress.sh a rendu rc=$rc_k (contrat : 0 toujours)"); fi
phase_k=$(grep '^  phase:' "$tmp_k/.docs/features/test/feat.md" | sed -n 1p | sed 's/^  phase:[[:space:]]*//')
if [[ "$phase_k" == "implement" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E K phase spec avec commentaire inline → implement"
else
  fail=$((fail + 1))
  failures+=("cas E2E K : phase=$phase_k (attendu implement)")
fi
rm -rf "$tmp_k"

# Cas E2E L : `phase: "spec # TODO"` (commentaire DANS les guillemets) → la valeur lue est
# « spec # TODO », pas `spec` : aucune transition, aucun worklog, aucun snapshot (revue n°4).
tmp_l=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_l/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase: "spec # TODO"
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
EOF
cat > "$tmp_l/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_l/.ai/.session-edits.flushed"
cp "$tmp_l/.docs/features/test/feat.md" "$tmp_l/.docs/features/test/feat.md.before"
(cd "$tmp_l" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_l=$?
if [[ $rc_l -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E L : auto-progress.sh a rendu rc=$rc_l (contrat : 0 toujours)"); fi
if diff -q "$tmp_l/.docs/features/test/feat.md" "$tmp_l/.docs/features/test/feat.md.before" >/dev/null 2>&1 \
   && [[ ! -f "$tmp_l/.docs/features/test/feat.worklog.md" ]] && [[ ! -s "$tmp_l/.ai/.progress-history.jsonl" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E L phase \"spec # TODO\" → valeur mal formée, aucune transition"
else
  fail=$((fail + 1))
  failures+=("cas E2E L : une transition a été appliquée sur une phase mal formée")
fi
rm -rf "$tmp_l"

# Cas E2E M : `status: "active" junk` (guillemets suivis de bruit) avec index périmé `active`
# et phase spec → valeur brute hors énumération ⇒ scellée : rien n'est écrit (revue n°5).
tmp_m=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_m/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: "active" junk
touches:
  - src/foo.sh
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
EOF
cat > "$tmp_m/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_m/.ai/.session-edits.flushed"
cp "$tmp_m/.docs/features/test/feat.md" "$tmp_m/.docs/features/test/feat.md.before"
(cd "$tmp_m" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_m=$?
if [[ $rc_m -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E M : auto-progress.sh a rendu rc=$rc_m (contrat : 0 toujours)"); fi
if diff -q "$tmp_m/.docs/features/test/feat.md" "$tmp_m/.docs/features/test/feat.md.before" >/dev/null 2>&1 \
   && [[ ! -f "$tmp_m/.docs/features/test/feat.worklog.md" ]] && [[ ! -s "$tmp_m/.ai/.progress-history.jsonl" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E M status \"active\" junk + index périmé active → brut, scellé, rien écrit"
else
  fail=$((fail + 1))
  failures+=("cas E2E M : une valeur mal formée a été réparée en active (fiche, worklog ou snapshot modifiés)")
fi
rm -rf "$tmp_m"

# Cas E2E N : status vide (clé présente) + index périmé active (revue adverse n°6).
tmp_n=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_n/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: ""
touches:
  - src/foo.sh
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
EOF
cat > "$tmp_n/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_n/.ai/.session-edits.flushed"
cp "$tmp_n/.docs/features/test/feat.md" "$tmp_n/.docs/features/test/feat.md.before"
(cd "$tmp_n" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_n=$?
if [[ $rc_n -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E N : auto-progress.sh a rendu rc=$rc_n (contrat : 0 toujours)"); fi
if diff -q "$tmp_n/.docs/features/test/feat.md" "$tmp_n/.docs/features/test/feat.md.before" >/dev/null 2>&1 \
   && [[ ! -f "$tmp_n/.docs/features/test/feat.worklog.md" ]] && [[ ! -s "$tmp_n/.ai/.progress-history.jsonl" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E N status vide (clé présente) + index périmé active → rien écrit"
else
  fail=$((fail + 1))
  failures+=("cas E2E N : un statut vide a été replié sur l index active et a écrit")
fi
rm -rf "$tmp_n"

# Cas E2E O : phase vide (clé présente) + index périmé spec (revue adverse n°6).
tmp_o=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_o/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase:
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
EOF
cat > "$tmp_o/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_o/.ai/.session-edits.flushed"
cp "$tmp_o/.docs/features/test/feat.md" "$tmp_o/.docs/features/test/feat.md.before"
(cd "$tmp_o" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_o=$?
if [[ $rc_o -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E O : auto-progress.sh a rendu rc=$rc_o (contrat : 0 toujours)"); fi
if diff -q "$tmp_o/.docs/features/test/feat.md" "$tmp_o/.docs/features/test/feat.md.before" >/dev/null 2>&1 \
   && [[ ! -f "$tmp_o/.docs/features/test/feat.worklog.md" ]] && [[ ! -s "$tmp_o/.ai/.progress-history.jsonl" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E O phase vide (clé présente) + index périmé spec → rien écrit"
else
  fail=$((fail + 1))
  failures+=("cas E2E O : une phase vide a été repliée sur l index spec et a transitionné")
fi
rm -rf "$tmp_o"

# Cas E2E P : le corps markdown contient un second bloc `---` avec `progress:` / `phase: spec` /
# `updated:` → seul le frontmatter (premier bloc) est patché, le corps reste intact (revue n°7).
tmp_p=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_p/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test

Exemple de frontmatter cible, à ne jamais modifier :

---
progress:
  phase: spec
  updated: 2020-01-01
---
EOF
cat > "$tmp_p/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_p/.ai/.session-edits.flushed"
(cd "$tmp_p" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_p=$?
if [[ $rc_p -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E P : auto-progress.sh a rendu rc=$rc_p (contrat : 0 toujours)"); fi
first_phase_p=$(grep -m1 '^  phase:' "$tmp_p/.docs/features/test/feat.md" | sed 's/^  phase:[[:space:]]*//')
spec_count_p=$(grep -c '^  phase: spec$' "$tmp_p/.docs/features/test/feat.md")
if [[ "$first_phase_p" == "implement" && "$spec_count_p" -eq 1 ]] && grep -q '^  updated: 2020-01-01$' "$tmp_p/.docs/features/test/feat.md"; then
  pass=$((pass + 1))
  echo "PASS: cas E2E P second bloc --- dans le corps → seul le frontmatter est patché"
else
  fail=$((fail + 1))
  failures+=("cas E2E P : corps modifié ou frontmatter non patché (phase1=$first_phase_p, specs=$spec_count_p)")
fi
rm -rf "$tmp_p"

# Cas E2E Q : status dupliqué (active puis done) → !ambiguous, scellé (revue adverse n°8).
tmp_q=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_q/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
status: done
touches:
  - src/foo.sh
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
EOF
cat > "$tmp_q/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_q/.ai/.session-edits.flushed"
cp "$tmp_q/.docs/features/test/feat.md" "$tmp_q/.docs/features/test/feat.md.before"
(cd "$tmp_q" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_q=$?
if [[ $rc_q -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E Q : auto-progress.sh a rendu rc=$rc_q (contrat : 0 toujours)"); fi
if diff -q "$tmp_q/.docs/features/test/feat.md" "$tmp_q/.docs/features/test/feat.md.before" >/dev/null 2>&1 \
   && [[ ! -f "$tmp_q/.docs/features/test/feat.worklog.md" ]] && [[ ! -s "$tmp_q/.ai/.progress-history.jsonl" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E Q status dupliqué (active puis done) → !ambiguous, scellé → rien écrit"
else
  fail=$((fail + 1))
  failures+=("cas E2E Q : un status dupliqué a été traité comme active")
fi
rm -rf "$tmp_q"

# Cas E2E R : phase dupliquée (spec puis review) → !ambiguous, jamais éligible (revue adverse n°8).
tmp_r=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_r/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase: spec
  phase: review
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
EOF
cat > "$tmp_r/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_r/.ai/.session-edits.flushed"
cp "$tmp_r/.docs/features/test/feat.md" "$tmp_r/.docs/features/test/feat.md.before"
(cd "$tmp_r" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_r=$?
if [[ $rc_r -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E R : auto-progress.sh a rendu rc=$rc_r (contrat : 0 toujours)"); fi
if diff -q "$tmp_r/.docs/features/test/feat.md" "$tmp_r/.docs/features/test/feat.md.before" >/dev/null 2>&1 \
   && [[ ! -f "$tmp_r/.docs/features/test/feat.worklog.md" ]] && [[ ! -s "$tmp_r/.ai/.progress-history.jsonl" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E R phase dupliquée (spec puis review) → !ambiguous, jamais éligible → rien écrit"
else
  fail=$((fail + 1))
  failures+=("cas E2E R : une phase dupliquée a déclenché une transition")
fi
rm -rf "$tmp_r"

# Cas E2E S : deux blocs `progress:` dont un seul porte `phase: spec` → `!ambiguous`, rien (revue n°9).
tmp_s=$(setup_tmp_repo_e2e) || exit 1
cat > "$tmp_s/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase: spec
  step: ""
type: feature
progress:
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
EOF
cat > "$tmp_s/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_s/.ai/.session-edits.flushed"
cp "$tmp_s/.docs/features/test/feat.md" "$tmp_s/.docs/features/test/feat.md.before"
(cd "$tmp_s" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_s=$?
if [[ $rc_s -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E S : auto-progress.sh a rendu rc=$rc_s (contrat : 0 toujours)"); fi
if diff -q "$tmp_s/.docs/features/test/feat.md" "$tmp_s/.docs/features/test/feat.md.before" >/dev/null 2>&1 \
   && [[ ! -f "$tmp_s/.docs/features/test/feat.worklog.md" ]] && [[ ! -s "$tmp_s/.ai/.progress-history.jsonl" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E S deux blocs progress (phase dans un seul) → !ambiguous, rien écrit"
else
  fail=$((fail + 1))
  failures+=("cas E2E S : un bloc progress dupliqué a déclenché une transition")
fi
rm -rf "$tmp_s"

# Cas E2E T : fiche sans frontmatter (illisible, état 2) avec index périmé active/spec → rien (revue n°10).
tmp_t=$(setup_tmp_repo_e2e) || exit 1
printf '# fiche sans frontmatter\n\nstatus: active\n  phase: spec\n' > "$tmp_t/.docs/features/test/feat.md"
cat > "$tmp_t/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_t/.ai/.session-edits.flushed"
cp "$tmp_t/.docs/features/test/feat.md" "$tmp_t/.docs/features/test/feat.md.before"
(cd "$tmp_t" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_t=$?
if [[ $rc_t -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E T : auto-progress.sh a rendu rc=$rc_t (contrat : 0 toujours)"); fi
if diff -q "$tmp_t/.docs/features/test/feat.md" "$tmp_t/.docs/features/test/feat.md.before" >/dev/null 2>&1 \
   && [[ ! -f "$tmp_t/.docs/features/test/feat.worklog.md" ]] && [[ ! -s "$tmp_t/.ai/.progress-history.jsonl" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E T fiche sans frontmatter + index périmé → scellée, rien écrit"
else
  fail=$((fail + 1))
  failures+=("cas E2E T : une fiche illisible a été repliée sur l index et modifiée")
fi
rm -rf "$tmp_t"

# Cas E2E U : frontmatter jamais refermé (un seul `---`) avec index périmé active/spec → état 2, rien (revue n°11).
tmp_u=$(setup_tmp_repo_e2e) || exit 1
printf -- '---\nid: feat\nscope: test\ntitle: Test\nstatus: active\ntouches:\n  - src/foo.sh\nprogress:\n  phase: spec\n  updated: 2026-05-07\n# Test sans fermeture de frontmatter\n' > "$tmp_u/.docs/features/test/feat.md"
cat > "$tmp_u/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_u/.ai/.session-edits.flushed"
cp "$tmp_u/.docs/features/test/feat.md" "$tmp_u/.docs/features/test/feat.md.before"
(cd "$tmp_u" && bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_u=$?
if [[ $rc_u -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E U : auto-progress.sh a rendu rc=$rc_u (contrat : 0 toujours)"); fi
if diff -q "$tmp_u/.docs/features/test/feat.md" "$tmp_u/.docs/features/test/feat.md.before" >/dev/null 2>&1 \
   && [[ ! -f "$tmp_u/.docs/features/test/feat.worklog.md" ]] && [[ ! -s "$tmp_u/.ai/.progress-history.jsonl" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E U frontmatter non refermé → indéterminable, rien écrit"
else
  fail=$((fail + 1))
  failures+=("cas E2E U : un frontmatter non refermé a été accepté et modifié")
fi
rm -rf "$tmp_u"

# Cas E2E V : `awk` du patch défaillant (écrit un frontmatter complet puis rend 1) → la fiche reste
# byte-identique, aucun snapshot, aucun worklog (revue n°13 : intégrité du temporaire avant tout mv).
# Injection : un faux `awk` en tête de PATH qui n'échoue QUE pour l'invocation du patch (`-v today=`).
tmp_v=$(setup_tmp_repo_e2e) || exit 1
real_awk="$(command -v awk)"
mkdir -p "$tmp_v/bin"
cat > "$tmp_v/bin/awk" <<EOF
#!/bin/bash
for a in "\$@"; do
  if [[ "\$a" == today=* ]]; then "$real_awk" "\$@"; exit 1; fi
done
exec "$real_awk" "\$@"
EOF
chmod +x "$tmp_v/bin/awk"
cat > "$tmp_v/.docs/features/test/feat.md" <<'EOF'
---
id: feat
scope: test
title: Test
status: active
touches:
  - src/foo.sh
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test

Corps à préserver.
EOF
cat > "$tmp_v/.ai/.feature-index.json" <<EOF
{"features":[{"scope":"test","id":"feat","path":".docs/features/test/feat.md","status":"active","touches":["src/foo.sh"],"progress":{"phase":"spec"}}]}
EOF
printf '{"feature":"test/feat","file":"src/foo.sh","ts":"2026-05-07T00:00:00Z"}\n' > "$tmp_v/.ai/.session-edits.flushed"
cp "$tmp_v/.docs/features/test/feat.md" "$tmp_v/.docs/features/test/feat.md.before"
(cd "$tmp_v" && PATH="$tmp_v/bin:$PATH" bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_v=$?
if [[ $rc_v -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E V : auto-progress.sh a rendu rc=$rc_v (contrat : 0 toujours)"); fi
if diff -q "$tmp_v/.docs/features/test/feat.md" "$tmp_v/.docs/features/test/feat.md.before" >/dev/null 2>&1 \
   && [[ ! -f "$tmp_v/.docs/features/test/feat.worklog.md" ]] && [[ ! -s "$tmp_v/.ai/.progress-history.jsonl" ]] \
   && [[ -z "$(ls "$tmp_v/.docs/features/test/" | grep -v -e '^feat.md$' -e '^feat.md.before$')" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E V awk défaillant → fiche intacte, aucun temporaire résiduel, aucun snapshot ni worklog"
else
  fail=$((fail + 1))
  failures+=("cas E2E V : un awk défaillant a modifié la fiche, laissé un temporaire ou enregistré une transition")
fi
rm -rf "$tmp_v"

# Cas E2E W/X : dépôt docs_root=docs, trace = checkpoint de fiche + référence
# sous docs_root (régression ticketing.apps). W : défaut → aucune transition.
# X : opt-out docs_count_as_edit=true → transition (yq requis).
setup_docs_root_e2e() {
  local d
  d=$(setup_tmp_repo_e2e) || return 1
  [[ -n "$d" && -d "$d" ]] || return 1
  mkdir -p "$d/docs/features/front" || return 1
  cat > "$d/docs/features/front/feat.md" <<'FEAT'
---
id: feat
scope: front
title: Test
status: active
touches:
  - docs/reference/migration/feat.md
  - docs/features/front/feat/checkpoint.md
progress:
  phase: spec
  step: ""
  blockers: []
  resume_hint: ""
  updated: 2026-05-07
---
# Test
FEAT
  cat > "$d/.ai/.feature-index.json" <<'IDX'
{"features":[{"scope":"front","id":"feat","path":"docs/features/front/feat.md","status":"active","touches":["docs/reference/migration/feat.md","docs/features/front/feat/checkpoint.md"],"progress":{"phase":"spec"}}]}
IDX
  {
    printf '{"feature":"front/feat","file":"docs/reference/migration/feat.md","ts":"2026-05-07T00:00:00Z"}\n'
    printf '{"feature":"front/feat","file":"docs/features/front/feat/checkpoint.md","ts":"2026-05-07T00:00:00Z"}\n'
  } > "$d/.ai/.session-edits.flushed"
  printf '%s\n' "$d"
}

tmp_w=$(setup_docs_root_e2e) || exit 1
(cd "$tmp_w" && AI_CONTEXT_DOCS_ROOT=docs bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_w=$?
if [[ $rc_w -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E W : auto-progress.sh a rendu rc=$rc_w (contrat : 0 toujours)"); fi
phase_after=$(grep '^  phase:' "$tmp_w/docs/features/front/feat.md" | sed -n 1p | sed 's/^  phase:[[:space:]]*//')
if [[ "$phase_after" == "spec" && ! -s "$tmp_w/.ai/.progress-history.jsonl" ]]; then
  pass=$((pass + 1))
  echo "PASS: cas E2E W docs_root=docs, documentation seule → no-bump"
else
  fail=$((fail + 1))
  failures+=("cas E2E W : documentation seule sous docs_root=docs, phase attendue=spec, obtenue=$phase_after")
fi
rm -rf "$tmp_w"

if command -v yq >/dev/null 2>&1; then
  tmp_x=$(setup_docs_root_e2e) || exit 1
  printf 'progress:\n  auto_transitions:\n    spec_to_implement: true\n    docs_count_as_edit: true\n' > "$tmp_x/.ai/config.yml"
  (cd "$tmp_x" && AI_CONTEXT_DOCS_ROOT=docs bash .ai/scripts/auto-progress.sh >/dev/null 2>&1); rc_x=$?
  if [[ $rc_x -ne 0 ]]; then fail=$((fail + 1)); failures+=("cas E2E X : auto-progress.sh a rendu rc=$rc_x (contrat : 0 toujours)"); fi
  phase_after=$(grep '^  phase:' "$tmp_x/docs/features/front/feat.md" | sed -n 1p | sed 's/^  phase:[[:space:]]*//')
  if [[ "$phase_after" == "implement" ]]; then
    pass=$((pass + 1))
    echo "PASS: cas E2E X opt-out docs_count_as_edit=true → référence sous docs_root fait passer en implement"
  else
    fail=$((fail + 1))
    failures+=("cas E2E X : opt-out actif, phase attendue=implement, obtenue=$phase_after")
  fi
  rm -rf "$tmp_x"
else
  echo "SKIP: cas E2E X (yq absent)"
fi

total=$((pass + fail))
echo "═══ test-auto-progress-filter ═══"
echo "Total : $total | OK : $pass | KO : $fail"
if [[ $fail -gt 0 ]]; then
  printf '\nÉchecs :\n'
  for f in "${failures[@]}"; do
    printf '  ✗ %s\n' "$f"
  done
  exit 1
fi
echo "✅ Tous les cas passent"
exit 0
