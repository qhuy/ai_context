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
   bash .ai/scripts/check-skills-parity.sh
   bash .ai/scripts/check-agent-config.sh
   bash .ai/scripts/check-feature-docs.sh --strict <scope/id>   # fiche principale du delta ; sans fiche connue, ne pas lancer
   bash .ai/scripts/measure-context-size.sh
   # Dépôt source du gabarit seulement (scripts absents ailleurs) : dérive gabarit/rendu, hygiène du texte.
   # Échec, y compris « copier introuvable », ⇒ NO-GO.
   if [ -f .ai/scripts/check-dogfood-drift.sh ]; then bash .ai/scripts/check-dogfood-drift.sh; fi
   if [ -f .ai/scripts/check-text-hygiene.sh ]; then bash .ai/scripts/check-text-hygiene.sh; fi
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
4. **Preuve de revue du delta (bloquante)**. `trivial` admet `session`, `adverse-review` ou `ai-debate`; `standard` admet `adverse-review` ou `ai-debate`; `risky` admet `ai-debate`, une passe `adverse-review` croisée (`crossed: yes`) ou le repli du même fournisseur dans un contexte neuf avec `review_note: revue non croisée`. Le niveau ne s'abaisse jamais.
   ```bash
   bash .ai/scripts/check-review-evidence.sh <scope/id> --staged --require-delta
   ```
   `<scope/id>` : la fiche principale du delta (sans fiche connue, l'omettre : toutes les preuves du dépôt sont examinées). Sans fichier stagé, ne pas passer `--staged`. `--require-delta` interdit qu'un delta vide passe pour `ok` (index vide alors que des fichiers sont modifiés : `missing reason=delta-vide-interdit`, action : indexer ou retirer `--staged`).
   - `REVIEW_EVIDENCE: ok` : continuer. `error` (empreinte ou niveau impossible à calculer) ou `invalid` (preuve hors contrat) : `NO-GO`, jamais un « ok » par défaut.
   - `missing` ou `stale` : `NO-GO`, action « relancer `aic-review` sur le delta courant ». Toute modification du delta après la revue (fiche comprise ; les worklogs, journaux append-only, sont exclus de l'empreinte) la périme : mettre la doc à jour d'abord, relire ensuite.
   - `blocked` : `NO-GO`, action « corriger les constats bloquants puis relancer `aic-review` ».
   - `insufficient` : `NO-GO`, refaire la revue au niveau exigé. Pour `risky`, préférer le débat à deux si disponible, sinon une passe adverse croisée ; si un seul fournisseur répond, `adverse-review.sh --author=<agent> --adverse=self --out=…`, dans un contexte neuf avec « revue non croisée ».
   Sur toute ligne `ok` ou `fallback`, signaler à l’utilisateur `integrite=modifiee` ou `integrite=inconnue`, puis vérifier le dépôt avant d’agir ; un relevé inconnu ne vaut jamais intact.
   Un `ADVERSE_REVIEW: fallback` n'est pas une preuve et une sortie vide, tronquée ou en erreur ne vaut jamais `go`. Une relecture dans la session courante ne vaut preuve que pour `trivial`. La preuve se commite avec la fiche.
5. **Non-régression hors cadrage (bloquante)** :
   ```bash
   bash .ai/scripts/check-baseline-regression.sh --reuse
   ```
   `--reuse` rend le résultat mémorisé (ligne `reused=<horodatage>`, à citer telle quelle) quand l'empreinte du delta, la commande de suite, HEAD et la base sont identiques à ceux d'une exécution déjà aboutie ; sinon la suite tourne. Exception « fiches ignorées » : quand le dossier des fiches ou un fichier sous ce dossier est ignoré par Git, ou que cette inspection échoue, rien n’est mémorisé ni réutilisé : la suite complète tourne à chaque appel et la ligne ne porte jamais `reused=` (les fichiers ignorés n’entrent pas tous dans l’empreinte, ce qui pourrait laisser un résultat périmé). Sans résultat mémorisé, elle rejoue la suite complète (`quality.full_test_cmd`, project-owned) sur la branche puis, si elle est rouge, sur la base. `BASELINE: ok` : continuer. `skipped` : continuer en le disant (« non-régression non vérifiée », avec la raison). `preexisting` : continuer en nommant le rouge hérité pour la PR. `regression` : `NO-GO`, action « corriger la régression introduite (suite verte sur la base, rouge sur la branche) ». `inconclusive reason=base-non-creee` (branche rouge, copie de la base impossible à créer) : `NO-GO` dit une fois avec `branch_log=` ; ne pas relancer tant que ni le delta ni l'environnement n'ont changé. Autre `inconclusive` : `NO-GO`, action « rendre la suite exécutable sur la base et sur la branche » (commande introuvable, suite interrompue) ; la commande doit restaurer ses dépendances elle-même.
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
