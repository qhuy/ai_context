#!/bin/bash
# test-tfvc-e2e.sh — core/vcs-provider-abstraction.
#
# Chantier B4 du gel v1.0 : jusqu'ici `vcs_provider=tfvc` n'était exercé qu'au
# niveau de `_vcs.sh` en isolation (test-vcs-provider.sh, faux binaire `tf`),
# ce que copier.yml avouait lui-même — « best-effort, non testé end-to-end ».
# TFVC étant le provider principal de l'organisation utilisatrice, ce test
# ferme l'écart : scaffold Copier réel + pending change réel + CHAÎNE
# D'ENFORCEMENT complète, pas seulement le parsing de `tf status`.
#
# Ce qui est vérifié :
#   1. scaffold tfvc : pas de .githooks (contrat de la matrice de capacités) ;
#   2. un overlay projet sans `vcs` ne masque pas le provider de `.ai/config.yml` ;
#   3. le format TEE réel `[machine] <chemin>` produit exactement les chemins
#      relatifs attendus, sous Unix comme sous Windows, sans faux positifs ;
#   4. doctor/review voient le provider et plusieurs pending changes TFVC ;
#   5. client absent ou `tf status` en échec : erreur claire et fail-closed ;
#   6. check-feature-freshness --staged --strict BLOQUE quand du code couvert
#      change sans sa fiche/worklog — jamais de faux PASS « aucun pending » ;
#   7. le même gate PASSE quand la fiche et le worklog sont dans le pending set.
#
# Non couvert ici (gate mainteneur, hors CI) : le `tf` réel de l'organisation,
# sa version et sa langue. Voir la fiche core/vcs-provider-abstraction.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"

command -v copier >/dev/null 2>&1 || { echo "⏭️  test-tfvc-e2e SKIP (copier absent)"; exit 0; }
command -v jq >/dev/null 2>&1 || { echo "⏭️  test-tfvc-e2e SKIP (jq absent)"; exit 0; }

tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-tfvc-e2e.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "✗ $1"; exit 1; }

src="$tmp/src"
out="$tmp/proj"
fake_bin="$tmp/bin"
mkdir -p "$fake_bin"

# Copier rend depuis HEAD quand la source est un repo git : on passe par une
# copie rsync pour tester le WORKING TREE (même raison que $SRC dans smoke-test).
rsync -a --exclude='.git' "$repo_root/" "$src/"

copier copy --defaults --trust \
  --data project_name=tfvc-e2e \
  --data vcs_provider=tfvc \
  --data scope_profile=backend \
  "$src" "$out" >"$tmp/copy.log" 2>&1 \
  || { sed -n '1,40p' "$tmp/copy.log"; fail "scaffold vcs_provider=tfvc échoué"; }

# ─── 1. Matrice de capacités : pas de git hooks en TFVC ───
[[ ! -d "$out/.githooks" ]] \
  || fail ".githooks rendu alors que vcs_provider=tfvc (contrat de la matrice)"
[[ -f "$out/.ai/scripts/_vcs.sh" ]] \
  || fail "_vcs.sh absent du scaffold tfvc"
grep -q 'provider: "tfvc"' "$out/.ai/config.yml" \
  || grep -q 'vcs_provider: tfvc' "$out/.copier-answers.yml" \
  || fail "provider tfvc non persisté dans la config du scaffold"
echo "  ✓ scaffold tfvc : pas de .githooks, provider persisté"

# Overlay projet réel : il ne configure que la couverture. La config globale doit
# donc rester consultée pour `vcs.provider: tfvc`. On neutralise l'auto-détection
# du client dans un shell frais afin que ce test discrimine bien la précédence.
mkdir -p "$out/.ai/project"
cat > "$out/.ai/project/config.yml" <<'YAML'
coverage:
  roots:
    - src
YAML

overlay_provider="$({
  cd "$out"
  bash -c '
    unset AI_CONTEXT_VCS_PROVIDER
    . .ai/scripts/_vcs.sh
    _vcs_tf_cmd() { return 1; }
    vcs_provider
  '
})"
[[ "$overlay_provider" == "tfvc" ]] \
  || fail "overlay coverage-only masque .ai/config.yml : provider=$overlay_provider"
echo "  ✓ précédence config : overlay sans vcs → fallback .ai/config.yml=tfvc"

# ─── Faux `tf` : sortie TEE/macOS réelle, pilotée par un fichier de contrôle ───
# Le client réel accepte `-recursive -format:detailed` et préfixe chaque chemin
# local par `[nom-machine] `. Les lignes bruitées verrouillent les rejets serveur,
# non-chemin et hors workspace.
cat > "$fake_bin/tf" <<'FAKE_TF'
#!/bin/sh
case "$1" in
  status)
    [ "${AI_CONTEXT_FAKE_TFVC_FAIL:-0}" = "0" ] || {
      echo "Authentication credentials were not explicitly provided" >&2
      exit 42
    }
    [ "${2:-}" = "-recursive" ] && [ "${3:-}" = "-format:detailed" ] || exit 2
    root="$AI_CONTEXT_FAKE_TFVC_ROOT"
    list="$AI_CONTEXT_FAKE_TFVC_PENDING"
    machine="${AI_CONTEXT_FAKE_TFVC_MACHINE:-MacBook-Pro-de-Huy}"
    [ -f "$list" ] || exit 0
    case "$root" in
      [A-Za-z]:*) outside='D:\Outside\ghost.cs' ;;
      *) outside='/outside/ghost.cs' ;;
    esac
    while IFS= read -r rel; do
      [ -n "$rel" ] || continue
      printf '  Server item: $/Project/%s\n' "$rel"
      printf '  Change: edit\n'
      printf '  Local item: [%s] %s/%s\n' "$machine" "$root" "$rel"
      printf '  Local item: [%s] %s\n' "$machine" "$outside"
      printf '  Local item: [%s] relative/not-a-path\n' "$machine"
      printf '  Other item: [%s] $/Project/%s\n\n' "$machine" "$rel"
    done < "$list"
    ;;
  *) exit 1 ;;
esac
FAKE_TF
chmod +x "$fake_bin/tf"

pending_list="$tmp/pending.txt"
export PATH="$fake_bin:$PATH"
export AI_CONTEXT_FAKE_TFVC_ROOT="$out"
export AI_CONTEXT_FAKE_TFVC_PENDING="$pending_list"
export AI_CONTEXT_FAKE_TFVC_MACHINE="MacBook-Pro-de-Huy"
unset AI_CONTEXT_VCS_PROVIDER
unset AI_CONTEXT_FAKE_TFVC_FAIL

# Une feature qui couvre src/service.cs, pour que le gate ait quelque chose à exiger.
mkdir -p "$out/.docs/features/back" "$out/src"
cat > "$out/.docs/features/back/service.md" <<'FEAT'
---
id: service
scope: back
title: Service métier
status: active
type: feature
depends_on: []
touches:
  - src/service.cs
---

# Service métier

## Résumé
Feature de test pour le gate de fraîcheur en TFVC.
FEAT
printf '# worklog\n' > "$out/.docs/features/back/service.worklog.md"
printf '// code\n' > "$out/src/service.cs"
printf '// autre code\n' > "$out/src/secondary.cs"
( cd "$out" && bash .ai/scripts/build-feature-index.sh --write >/dev/null 2>&1 )

# ─── 2. Parsing exact Unix + préfixe machine TEE ───
printf 'src/secondary.cs\nsrc/service.cs\n' > "$pending_list"
unix_pending="$( cd "$out" && bash -c '. .ai/scripts/_vcs.sh; vcs_pending_paths' )"
expected_pending="$(printf 'src/secondary.cs\nsrc/service.cs\n')"
[[ "$unix_pending" == "$expected_pending" ]] \
  || fail "pending Unix inexacts : attendu '$expected_pending', obtenu '$unix_pending'"
echo "  ✓ pending Unix : préfixe machine accepté, chemins exacts, bruit rejeté"

# ─── 3. Parsing exact Windows + préfixe machine TEE ───
windows_pending="$(
  cd "$out"
  AI_CONTEXT_REPO_ROOT='C:\Work\Src' \
  AI_CONTEXT_FAKE_TFVC_ROOT='C:\Work\Src' \
  AI_CONTEXT_FAKE_TFVC_MACHINE='BUILD-01' \
  AI_CONTEXT_VCS_PROVIDER=tfvc \
    bash -c '. .ai/scripts/_vcs.sh; vcs_pending_paths'
)"
[[ "$windows_pending" == "$expected_pending" ]] \
  || fail "pending Windows inexacts : attendu '$expected_pending', obtenu '$windows_pending'"
echo "  ✓ pending Windows : préfixe machine accepté, chemins exacts, bruit rejeté"

# Le provider doit retourner lui-même un échec même si le shell appelant n'a pas
# pipefail. Sinon un consommateur peut confondre l'absence du client avec zéro
# pending change.
if (
  cd "$out"
  AI_CONTEXT_REPO_ROOT="$out" AI_CONTEXT_VCS_PROVIDER=tfvc bash -c '
    . .ai/scripts/_vcs.sh
    set +o pipefail
    _vcs_tf_cmd() { return 1; }
    vcs_pending_paths
  '
) >"$tmp/missing-client.log" 2>&1; then
  cat "$tmp/missing-client.log"
  fail "client TFVC absent : vcs_pending_paths devrait échouer sans dépendre de pipefail"
fi
grep -qi "TFVC" "$tmp/missing-client.log" \
  && grep -qi "PATH" "$tmp/missing-client.log" \
  || { cat "$tmp/missing-client.log"; fail "diagnostic client TFVC absent non actionnable"; }
echo "  ✓ client TFVC absent : échec autonome et diagnostic PATH"

# ─── 4. doctor : passe et voit le provider tfvc ───
doctor_out="$( cd "$out" && bash .ai/scripts/doctor.sh 2>&1 )" \
  || { printf '%s\n' "$doctor_out"; fail "doctor échoue sur un scaffold tfvc sain"; }
printf '%s' "$doctor_out" | grep -i "tfvc" >/dev/null \
  || { printf '%s\n' "$doctor_out"; fail "doctor n'annonce pas le provider tfvc"; }
echo "  ✓ doctor : PASS et provider tfvc détecté"

# ─── 5. review : rapporte plusieurs pending changes TFVC ───
review_out="$( cd "$out" && bash .ai/scripts/review-delta.sh 2>&1 || true )"
printf '%s' "$review_out" | grep "src/service.cs" >/dev/null \
  || { printf '%s\n' "$review_out"; fail "review-delta ne voit pas le pending change TFVC"; }
printf '%s' "$review_out" | grep "src/secondary.cs" >/dev/null \
  || { printf '%s\n' "$review_out"; fail "review-delta ne voit pas le second pending change TFVC"; }
echo "  ✓ review : plusieurs pending changes TFVC visibles dans le rapport"

# ─── 6. `tf status` en échec : freshness doit échouer clairement ───
if (
  export AI_CONTEXT_FAKE_TFVC_FAIL=1
  cd "$out"
  bash .ai/scripts/check-feature-freshness.sh --staged --strict
) >"$tmp/status-failure.log" 2>&1; then
  cat "$tmp/status-failure.log"
  fail "tf status en échec : freshness devrait être fail-closed"
fi
grep -qi "TFVC" "$tmp/status-failure.log" \
  && grep -qi "tf status" "$tmp/status-failure.log" \
  || { cat "$tmp/status-failure.log"; fail "échec tf status sans diagnostic explicite"; }
if grep -Fq "aucun fichier pending" "$tmp/status-failure.log"; then
  cat "$tmp/status-failure.log"
  fail "échec tf status transformé en faux PASS sans pending"
fi
echo "  ✓ tf status indisponible : freshness fail-closed, diagnostic explicite"

# Les rapports utilisaient historiquement des substitutions de processus, qui
# perdaient le statut non nul du provider et publiaient alors un faux delta vide.
if (
  export AI_CONTEXT_FAKE_TFVC_FAIL=1
  cd "$out"
  bash .ai/scripts/review-delta.sh --staged --committed-only
) >"$tmp/review-failure.log" 2>&1; then
  cat "$tmp/review-failure.log"
  fail "tf status en échec : review-delta devrait être fail-closed"
fi
grep -qi "TFVC" "$tmp/review-failure.log" \
  || { cat "$tmp/review-failure.log"; fail "review-delta sans diagnostic TFVC"; }

if (
  export AI_CONTEXT_FAKE_TFVC_FAIL=1
  cd "$out"
  bash .ai/scripts/pr-report.sh
) >"$tmp/pr-report-failure.log" 2>&1; then
  cat "$tmp/pr-report-failure.log"
  fail "tf status en échec : pr-report devrait être fail-closed"
fi
grep -qi "TFVC" "$tmp/pr-report-failure.log" \
  || { cat "$tmp/pr-report-failure.log"; fail "pr-report sans diagnostic TFVC"; }
echo "  ✓ tf status indisponible : review et rapport PR fail-closed"

# ─── 7. Le gate de fraîcheur BLOQUE : code couvert sans fiche/worklog ───
if ( cd "$out" && bash .ai/scripts/check-feature-freshness.sh --staged --strict ) >"$tmp/fresh1.log" 2>&1; then
  cat "$tmp/fresh1.log"
  fail "freshness --staged --strict devrait BLOQUER (code couvert, fiche absente du pending)"
fi
grep -q "back/service" "$tmp/fresh1.log" \
  || { cat "$tmp/fresh1.log"; fail "le gate ne nomme pas la feature à documenter"; }
if grep -Fq "aucun fichier pending" "$tmp/fresh1.log"; then
  cat "$tmp/fresh1.log"
  fail "freshness a répondu à tort « aucun fichier pending »"
fi
echo "  ✓ freshness strict : BLOQUE via les pending changes TFVC (chaîne d'enforcement)"

# ─── 8. Le même gate PASSE quand fiche + worklog sont dans le pending set ───
printf 'src/secondary.cs\nsrc/service.cs\n.docs/features/back/service.md\n.docs/features/back/service.worklog.md\n' \
  > "$pending_list"
( cd "$out" && bash .ai/scripts/check-feature-freshness.sh --staged --strict ) >"$tmp/fresh2.log" 2>&1 \
  || { cat "$tmp/fresh2.log"; fail "freshness devrait PASSER quand la fiche est dans le pending set"; }
echo "  ✓ freshness strict : PASSE quand la doc accompagne le code"

echo "✅ test-tfvc-e2e PASS"
