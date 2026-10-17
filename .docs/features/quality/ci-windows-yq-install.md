---
id: ci-windows-yq-install
scope: quality
title: CI Windows — installer yq au lieu de le supposer préinstallé
status: active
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
  phase: review
  step: "installation Windows de yq implémentée dans les deux workflows ; revue aic-dev en cours"
  blockers: []
  resume_hint: "vérifier sur la PR que l'étape d'installation Windows affiche yq --version, puis merge humain"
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
- Windows télécharge l'asset officiel `yq_windows_amd64.exe` dans `$RUNNER_TEMP/yq-bin`, vérifie
  son empreinte par `sha256sum -c` avant tout usage, puis ajoute ce dossier au `PATH` de l'étape
  et, en chemin Windows (`cygpath -w`), à `GITHUB_PATH` pour les étapes suivantes.
- Empreinte épinglée : colonne SHA-256 du fichier `checksums` de la release v4.44.3 (rang donné
  par `checksums_hashes_order`), recoupée par téléchargement de l'asset ; la même colonne redonne
  les empreintes Linux et macOS déjà épinglées.
- Hors périmètre, divergence assumée : la CI générée pour les projets consommateurs
  (`template/.github/workflows/ai-context-check.yml.jinja`) garde la même branche Windows qui
  suppose `yq` préinstallé. Cette fiche ne couvre que les deux workflows du dépôt source ; aligner
  le template change ce que reçoivent les consommateurs et relève d'une fiche à cadrer séparément
  (invariant de `quality/ci-guard` : divergence source/générée intentionnelle et nommée ici).

## Validation

- Les deux workflows restent valides (YAML) et identiques pour Linux/macOS.
- Sur la PR, l'étape d'installation Windows passe (`yq --version` affiché) ; les jobs ubuntu et
  macos restent verts.
- `shellcheck`, smoke et tests unitaires inchangés.

## Historique / décisions

- 2026-10-04 : fiche créée comme témoin du premier run réel d'`aic-dev` (dogfood de la v1.8.0).
- 2026-10-04 : installation Windows de yq implémentée par le run aic-dev (branche `aic/quality-ci-windows-yq-install`).
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.github/workflows/template-smoke-test.yml` et les filtres de `ai-context-check.yml` (dépôt et modèle) surveillent désormais `.github/workflows/review-evidence.yml`, pour qu'une modification de ce workflow lance ses tests ; contrat de cette fiche inchangé.
