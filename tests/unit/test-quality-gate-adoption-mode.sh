#!/bin/bash
# test-quality-gate-adoption-mode.sh — La quality gate ne bloque une session que
# sur la fiche qu'elle ferme, sauf en adoption_mode=strict.
#
# Régression corrigée : `.ai/workflows/quality-gate.md` lançait
# check-feature-docs.sh --strict et check-feature-coverage.sh --strict en dur,
# repo-wide, alors que le gabarit CI conditionne ces deux --strict sur
# adoption_mode. Tout repo `standard` porteur de fiches legacy incomplètes
# héritait donc d'un ❌ FAIL indépendant du travail de la session.
#
# Volet 1 (toujours) : gabarit + runtime sans --strict repo-wide inconditionnel,
#                      et check ciblé <scope/id> présent.
# Volet 2 (si copier) : rendu standard vs strict, puis comportement sur un repo
#                      standard porteur d'une fiche incomplète. Exception du
#                      contrat verrouillée : une fiche `status: done` incomplète
#                      reste bloquante même en mode par défaut.

set -euo pipefail

cd "$(dirname "$0")/../.."
repo_root="$PWD"

tmp="$(mktemp -d /tmp/aic-gate-adoption-XXXXXX)"
trap 'rm -rf "$tmp"' EXIT

fail() {
  echo "  ✗ $*" >&2
  exit 1
}

echo "═══ test-quality-gate-adoption-mode ═══"

gate_tpl="template/.ai/workflows/quality-gate.md.jinja"
gate_rt=".ai/workflows/quality-gate.md"

# ── Volet 1 — garde statique sur les deux faces du miroir ──
for f in "$gate_tpl" "$gate_rt"; do
  [[ -f "$f" ]] || fail "$f absent"
  if grep -qE '^bash \.ai/scripts/check-feature-(docs|coverage)\.sh --strict( |$)' "$f"; then
    fail "$f : --strict repo-wide inconditionnel en Phase 1 (doit dépendre de adoption_mode)"
  fi
  grep -q 'check-feature-docs.sh --strict <scope/id>' "$f" \
    || fail "$f : check ciblé --strict <scope/id> absent (Phase 3)"
done
grep -q "check-feature-docs.sh{% if adoption_mode == 'strict' %} --strict" template/.ai/scripts/aic.sh.jinja \
  || fail "template/.ai/scripts/aic.sh.jinja : aucune conditionnelle adoption_mode (alignement gabarit CI perdu)"
echo "  ✓ gabarit et runtime : --strict repo-wide conditionné, ciblé <scope/id> présent"

if ! command -v copier >/dev/null 2>&1; then
  echo "  ⚠ copier introuvable — volets rendu et comportement ignorés"
  echo "✅ test-quality-gate-adoption-mode (statique)"
  exit 0
fi

# ── Volet 2 — rendu des deux profils ──
src="$tmp/src"
mkdir -p "$src"
cp "$repo_root/copier.yml" "$src/copier.yml"
rsync -a "$repo_root/template/" "$src/template/"

render() {
  local mode="$1"
  local out="$2"
  if ! copier copy --defaults --trust \
    --data project_name=gate-adoption \
    --data project_description='fixture test quality gate' \
    --data scope_profile=minimal \
    --data adoption_mode="$mode" \
    --data tech_profile=generic \
    --data commit_language=fr \
    --data docs_root=.docs \
    --data agents='["claude"]' \
    --data enable_ci_guard=true \
    "$src" "$out" >"$tmp/$mode.log" 2>&1; then
    sed -n '1,40p' "$tmp/$mode.log" >&2
    fail "rendu copier échoué ($mode)"
  fi
}

out_standard="$tmp/out-standard"
out_strict="$tmp/out-strict"
render standard "$out_standard"
render strict "$out_strict"

for mode in standard strict; do
  rendered="$tmp/out-$mode/.ai/workflows/quality-gate.md"
  [[ -f "$rendered" ]] || fail "quality-gate.md non rendu ($mode)"
  if grep -qE '\{\{|\{%' "$rendered"; then
    fail "quality-gate.md ($mode) contient du Jinja non résolu"
  fi
  grep -q 'check-feature-docs.sh --strict <scope/id>' "$rendered" \
    || fail "quality-gate.md ($mode) : check ciblé absent"
done

# La Phase 1 lance `aic.sh ship` : la liste des contrôles et le --strict conditionné
# vivent dans `structural_checks` (.ai/scripts/aic.sh).
for mode in standard strict; do
  if grep -qE '\{\{|\{%' "$tmp/out-$mode/.ai/scripts/aic.sh"; then
    fail "aic.sh ($mode) contient du Jinja non résolu"
  fi
  grep -qxF 'bash .ai/scripts/aic.sh ship' "$tmp/out-$mode/.ai/workflows/quality-gate.md" \
    || fail "rendu $mode : la Phase 1 ne lance pas aic.sh ship"
done
for script in check-feature-docs check-feature-coverage; do
  grep -qE "\|$script\.sh$" "$out_standard/.ai/scripts/aic.sh" \
    || fail "rendu standard : $script absent des contrôles structurels, ou lancé en --strict repo-wide"
  grep -qE "^bloquant\|.*\|$script\.sh --strict$" "$out_strict/.ai/scripts/aic.sh" \
    || fail "rendu strict : $script devrait être bloquant et en --strict repo-wide"
done
echo "  ✓ rendu : standard sans --strict repo-wide, strict avec"

# ── Volet 2b — comportement sur un repo standard à fiche incomplète ──
mkdir -p "$out_standard/.docs/features/core"
cat > "$out_standard/.docs/features/core/gate-incomplete.md" <<'FEAT'
---
id: gate-incomplete
scope: core
title: Fiche legacy incomplète
status: draft
type: feature
depends_on: []
touches: []
doc:
  level: standard
  requires:
    auth: true
---

# Fiche legacy incomplète

## Objectif

Reproduire une fiche héritée que la session ne touche pas.
FEAT
cat > "$out_standard/.docs/features/core/gate-complete.md" <<'FEAT'
---
id: gate-complete
scope: core
title: Fiche fermée par la session
status: draft
type: feature
depends_on: []
touches: []
doc:
  level: standard
  requires:
    auth: true
    data: true
    rollout: true
---

# Fiche fermée par la session

## Résumé
Fiche conforme au gabarit.

## Objectif
Valider que le check ciblé passe sur une fiche complète.

## Périmètre
Inclus : la fiche fermée. Hors périmètre : les fiches héritées.

## Invariants
Le check ciblé reste déterministe.

## Décisions
La Phase 1 reste repo-wide et informative hors adoption_mode=strict.

## Comportement attendu
Le check ciblé accepte cette fiche et refuse la fiche incomplète.

## Contrats
Commande : bash .ai/scripts/check-feature-docs.sh --strict core/gate-complete.

## Validation
Test unitaire test-quality-gate-adoption-mode.sh.

## Droits / accès
Rôle requis : mainteneur du repo.

## Données
Aucune donnée applicative ; uniquement des fichiers markdown.

## Déploiement / rollback
Rollback par revert du commit template.

## Historique / décisions
Créée pour verrouiller la régression des --strict repo-wide.
FEAT

if ! ( cd "$out_standard" && bash .ai/scripts/check-feature-docs.sh ) >/dev/null 2>&1; then
  ( cd "$out_standard" && bash .ai/scripts/check-feature-docs.sh ) >&2 || true
  fail "Phase 1 rendue (standard) : une fiche legacy incomplète fait échouer la gate"
fi
if ( cd "$out_standard" && bash .ai/scripts/check-feature-docs.sh --strict ) >/dev/null 2>&1; then
  fail "symptôme non reproduit : --strict repo-wide devrait échouer sur la fiche incomplète"
fi
if ( cd "$out_standard" && bash .ai/scripts/check-feature-docs.sh --strict core/gate-incomplete ) >/dev/null 2>&1; then
  fail "check ciblé : une fiche incomplète devrait rester bloquante"
fi
if ! ( cd "$out_standard" && bash .ai/scripts/check-feature-docs.sh --strict core/gate-complete ) >/dev/null 2>&1; then
  ( cd "$out_standard" && bash .ai/scripts/check-feature-docs.sh --strict core/gate-complete ) >&2 || true
  fail "check ciblé : une fiche complète devrait passer"
fi
(cd "$out_standard" && git init -q && git add -A \
  && git -c user.email=t@example.com -c user.name=T commit -qm init --no-verify)
ship_rc=0; (cd "$out_standard" && bash .ai/scripts/aic.sh ship) >"$tmp/ship.out" 2>&1 || ship_rc=$?
[[ "$ship_rc" -eq 0 ]] || { cat "$tmp/ship.out" >&2; fail "aic.sh ship : une fiche legacy incomplète ne doit qu'avertir (code $ship_rc)"; }
grep -E '^\| check-feature-docs\.sh \| bloquant \| ⚠️ ' "$tmp/ship.out" >/dev/null || fail "aic.sh ship : avertissement de complétude absent du tableau"
echo "  ✓ comportement : Phase 1 passe, ciblé bloque la fiche incomplète et accepte la complète"

# ── Volet 2c — exception du contrat : une fiche done incomplète bloque en mode par défaut ──
cat > "$out_standard/.docs/features/core/gate-legacy-done.md" <<'FEAT'
---
id: gate-legacy-done
scope: core
title: Fiche legacy close mais incomplète
status: done
type: feature
depends_on: []
touches: []
doc:
  level: brief
---

# Fiche legacy close mais incomplète

## Résumé
Fiche héritée marquée done, sans section Historique / décisions.

## Objectif
Vérifier que le mode par défaut reste bloquant sur une fiche close incomplète.

## Décisions
Contrat de check-feature-docs.sh, volontairement non assoupli.

## Validation
Ce test.
FEAT
if ( cd "$out_standard" && bash .ai/scripts/check-feature-docs.sh ) >/dev/null 2>&1; then
  fail "mode par défaut : une fiche status: done incomplète devrait rester bloquante (contrat du script)"
fi
if (cd "$out_standard" && bash .ai/scripts/aic.sh ship) >/dev/null 2>&1; then
  fail "aic.sh ship : une fiche status: done incomplète devrait rendre un code non nul"
fi
rm -f "$out_standard/.docs/features/core/gate-legacy-done.md"
if ! ( cd "$out_standard" && bash .ai/scripts/check-feature-docs.sh ) >/dev/null 2>&1; then
  fail "mode par défaut : la gate devrait repasser une fois la fiche done retirée"
fi
echo "  ✓ exception done : le mode par défaut bloque une fiche close incomplète, et repasse sans elle"

echo "✅ test-quality-gate-adoption-mode"
