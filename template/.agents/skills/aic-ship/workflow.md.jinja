# Workflow — aic-ship

**Goal** : décider si le changement est prêt à être commité ou poussé.

## Actions

1. Lire `.ai/index.md`, `.ai/quality/QUALITY_GATE.md`, `.ai/agent/response-style.md` (la restitution du verdict suit son contrat) et, si un verdict détaillé est nécessaire, `.ai/workflows/quality-gate.md`.
2. Exécuter :
   ```bash
   bash .ai/scripts/check-feature-freshness.sh --staged --strict
   bash .ai/scripts/check-shims.sh
   bash .ai/scripts/check-ai-references.sh
   bash .ai/scripts/check-features.sh
   bash .ai/scripts/measure-context-size.sh
   ```
3. Exécuter les tests ciblés pertinents si l'utilisateur ne les a pas déjà fournis.
4. Produire un verdict `GO` ou `NO-GO`.
5. Si `GO`, proposer un message de commit en français. Attendre confirmation avant `git commit` ou `git push`.
6. Juste avant le `git commit` confirmé, capturer le périmètre prévu : `git diff --cached --name-only > <liste>`. Après le commit, comparer au périmètre réel : `bash .ai/scripts/check-commit-perimeter.sh --expected <liste> --commit HEAD`. Tout fichier entré hors liste (re-stage d'un hook, fichier d'une autre tâche sur un checkout partagé) est annoncé ; s'il est hors intention, le retirer par un nouveau commit ou un amend avant tout push, jamais en silence.

## Restitution

Commencer par `GO` ou `NO-GO` et sa raison décisive. Citer les checks exécutés,
tous les échecs et avertissements, puis les risques seulement s'ils existent.
En cas de `GO`, donner le message de commit proposé et poser une seule question
d'autorisation selon `.ai/agent/response-style.md`. Ne pas recopier les sorties
complètes déjà conservées dans le rapport de gate.

Ne jamais commit/push sans confirmation explicite.
