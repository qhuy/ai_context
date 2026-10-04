---
id: ci-windows-yq-install
scope: quality
title: CI Windows — installer yq au lieu de le supposer préinstallé
status: draft
type: feature
description: "Les jobs Windows des deux workflows CI échouent sur « yq: command not found » : l'image du runner ne fournit plus yq. Les installer explicitement, version et empreinte épinglées comme sur Linux et macOS."
depends_on: []
touches:
  - .github/workflows/ai-context-check.yml
  - .github/workflows/template-smoke-test.yml
touches_shared: []
keywords:
  - yq command not found sur le runner windows
  - ci windows rouge sur l'installation des dépendances
doc:
  level: brief
progress:
  phase: spec
  step: "fiche cadrée, prête pour aic-dev (dogfood)"
  blockers: []
  resume_hint: "lancer aic-dev sur quality/ci-windows-yq-install"
  updated: 2026-10-04
---

# CI Windows — installer yq au lieu de le supposer préinstallé

## Résumé

Les jobs `check (windows-latest)` et `smoke-test (windows-latest)` des workflows
`ai-context-check.yml` et `template-smoke-test.yml` échouent dès l'étape d'installation des
dépendances : `yq: command not found` (code 127), constaté sur les runs des PR #4 et #5 du
2026-10-04. Le commentaire du workflow suppose « jq + yq préinstallés sur les runners GitHub »,
ce qui n'est plus vrai pour `yq`. Les jobs Windows sont `continue-on-error`, donc l'échec ne
bloque pas les merges, mais il masque toute régression Windows.

## Objectif

Rétablir une couverture Windows informative : installer `yq` explicitement sur Windows, dans la
même version (`YQ_VERSION`) et avec la même discipline d'intégrité (empreinte SHA-256 épinglée
des checksums officiels) que sur Linux et macOS, dans les deux workflows.

## Décisions

- Même version que les autres OS : une seule variable `YQ_VERSION` par workflow.
- Intégrité vérifiée par empreinte épinglée, jamais un téléchargement non vérifié.
- Les jobs Windows restent `continue-on-error` : cette fiche rétablit l'installation, pas le
  statut bloquant de Windows.
- Hors périmètre : les autres échecs Windows éventuels révélés une fois `yq` présent ; ils seront
  nommés dans la PR, pas corrigés ici.

## Validation

- Les deux workflows restent valides (YAML) et identiques pour Linux/macOS.
- Sur la PR, l'étape d'installation Windows passe (`yq --version` affiché) ; les jobs ubuntu et
  macos restent verts.
- `shellcheck`, smoke et tests unitaires inchangés.

## Historique / décisions

- 2026-10-04 : fiche créée comme témoin du premier run réel d'`aic-dev` (dogfood de la v1.8.0).
