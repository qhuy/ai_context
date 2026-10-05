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
   Conserver la sortie complète du contrôle de fraîcheur (stdout et stderr), avec
   son code de retour. Reprendre chaque ligne préfixée `CO-OWNER-UNTRACED:` telle
   quelle dans le verdict et la description de PR, sous « Fiches co-propriétaires non tracées, à confirmer » : vérifier que le changement ne touche pas le
   comportement de ces fiches. Cet avertissement ne transforme pas un succès
   en `NO-GO`, même en `--strict`. Si aucune ligne n'est émise, ne rien écrire
   (ni rubrique vide, ni mention « aucune »). Utiliser le dernier contrôle du
   delta livré ; après modification du delta, refaire le contrôle et remplacer
   cette liste. La capture ne doit pas masquer un code de retour non nul.
3. Exécuter les tests ciblés pertinents si l'utilisateur ne les a pas déjà fournis.
4. **Preuve de revue du delta (bloquante)**. Son niveau dépend du risque du delta : `bash .ai/scripts/review-level.sh --staged` (sans `--staged` quand rien n'est stagé) rend `REVIEW_LEVEL: trivial|standard|risky reasons=…`. Source de preuve admise : `trivial` : `session`, `adverse-review` ou `ai-debate` ; `standard` : `adverse-review` ou `ai-debate` ; `risky` : `ai-debate` seul. Le niveau ne s'abaisse jamais (relevable par `--min-level` ou `review.min_level`) et figure dans le verdict.
   ```bash
   bash .ai/scripts/check-review-evidence.sh <scope/id> --staged --require-delta
   ```
   `<scope/id>` : la fiche principale du delta (sans fiche connue, l'omettre : toutes les preuves du dépôt sont examinées). Sans fichier stagé, ne pas passer `--staged`. `--require-delta` interdit qu'un delta vide passe pour `ok` (index vide alors que des fichiers sont modifiés : `missing reason=delta-vide-interdit`, action : indexer ou retirer `--staged`).
   - `REVIEW_EVIDENCE: ok` : continuer. `error` (empreinte ou niveau impossible à calculer) ou `invalid` (preuve hors contrat) : `NO-GO`, jamais un « ok » par défaut.
   - `missing` ou `stale` : `NO-GO`, action « relancer `aic-review` sur le delta courant ». Toute modification du delta après la revue (fiche comprise ; les worklogs, journaux append-only, sont exclus de l'empreinte) la périme : mettre la doc à jour d'abord, relire ensuite.
   - `blocked` : `NO-GO`, action « corriger les constats bloquants puis relancer `aic-review` ».
   - `insufficient` : `NO-GO`, la preuve ne couvre pas le niveau exigé (sa `source` n'est pas admise ou son `level:` est inférieur ; une preuve sans `level:` vaut `trivial`). Action « refaire la revue au niveau exigé » : `risky` ⇒ débat AI Debate arbitré (procédure `aic-dev`, étape 5) ; `standard` ⇒ `adverse-review.sh --out` ; `trivial` ⇒ relecture en session déposée.
   Un `ADVERSE_REVIEW: fallback` n'est pas une preuve. Une relecture en session ne vaut preuve que pour un delta `trivial` : la déposer à la main dans `.docs/features/<scope>/<id>/review/` avec le même en-tête que celui d'`adverse-review.sh --out` (`reviewer: claude|codex`, `source: session`, `level: trivial`, empreinte lue par `bash .ai/scripts/delta-fingerprint.sh --staged`). Pour un delta `standard` ou `risky`, un repli (adverse indisponible) ne produit pas de preuve : `NO-GO`, relancer plus tard ou passer au niveau supérieur. La preuve se commite avec la fiche.
5. **Non-régression hors cadrage (bloquante)** :
   ```bash
   bash .ai/scripts/check-baseline-regression.sh --reuse
   ```
   `--reuse` rend le résultat mémorisé (ligne `reused=<horodatage>`, à citer telle quelle) quand l'empreinte du delta, la commande de suite, HEAD et la base sont identiques à ceux d'une exécution déjà aboutie ; sinon la suite tourne. Exception « fiches ignorées » : quand le dossier des fiches est ignoré par git (fiches hors VCS, même si certaines y sont suivies par ajout forcé), rien n'est mémorisé ni réutilisé : la suite complète tourne à chaque appel et la ligne ne porte jamais `reused=` (les fiches n'entrent pas dans l'empreinte, un résultat mémorisé ne serait jamais invalidé par leur modification). Sans résultat mémorisé, elle rejoue la suite complète (`quality.full_test_cmd`, project-owned) sur la branche puis, si elle est rouge, sur la base. `BASELINE: ok` : continuer. `skipped` : continuer en le disant (« non-régression non vérifiée », avec la raison). `preexisting` : continuer en nommant le rouge hérité pour la PR. `regression` : `NO-GO`, action « corriger la régression introduite (suite verte sur la base, rouge sur la branche) ». `inconclusive` : `NO-GO`, action « rendre la suite exécutable sur la base et sur la branche » (commande introuvable, worktree de base non créé, suite interrompue) ; la commande doit restaurer ses dépendances elle-même.
6. **Revérifier la preuve de revue** (même commande qu'à l'étape 4) : la suite complète tourne dans le dépôt et peut régénérer ou indexer un fichier déjà relu. Tout résultat autre que `REVIEW_EVIDENCE: ok` ⇒ `NO-GO`, action « relancer `aic-review` sur le delta courant ».
7. Produire un verdict `GO` ou `NO-GO`. `NO-GO` nomme toujours l'action qui le lève.
8. Si `GO`, proposer un message de commit en français. Attendre confirmation avant `git commit` ou `git push`.
9. Juste avant le `git commit` confirmé, relancer une dernière fois l'étape 4 (une édition entre le verdict et le commit périme la preuve : pas de commit hors `ok`), puis capturer le périmètre prévu : `git diff --cached --name-only > <liste>`. Après le commit, comparer au périmètre réel : `bash .ai/scripts/check-commit-perimeter.sh --expected <liste> --commit HEAD`. Tout fichier entré hors liste (re-stage d'un hook, fichier d'une autre tâche sur un checkout partagé) est annoncé ; s'il est hors intention, le retirer par un nouveau commit ou un amend avant tout push, jamais en silence.

## Restitution

Commencer par `GO` ou `NO-GO` et sa raison décisive. Citer les checks exécutés,
la preuve de revue (fichier, reviewer, verdict) et le résultat de non-régression,
tous les échecs et avertissements, puis les risques seulement s'ils existent.
En cas de `GO`, donner le message de commit proposé et poser une seule question
d'autorisation selon `.ai/agent/response-style.md`. Ne pas recopier les sorties
complètes déjà conservées dans le rapport de gate.

Ne jamais commit/push sans confirmation explicite.
