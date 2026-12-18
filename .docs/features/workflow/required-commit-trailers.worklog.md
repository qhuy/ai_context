# Worklog — workflow/required-commit-trailers

## 2026-10-06 — fraîcheur de docs/variables.md

- La documentation des variables reçoit les tables de modèles de revue ; les lignes contractuelles au commit restent inchangées.

## 2026-10-05 — cadrage et test rouge

- Périmètre : contrôle optionnel des préfixes de lignes dans le message complet reçu par `commit-msg`.
- Réutilisation : `project_config_list delivery required_commit_trailers`, déjà fourni par `.ai/scripts/_lib.sh` ; aucun nouveau helper.
- Test ajouté : absence, liste vide, liste satisfaite et préfixe manquant avec message de refus attendu.
- Prochaine étape : constater le rouge du cas manquant, puis implémenter et synchroniser le miroir Jinja.

## 2026-10-05 — implémentation

- Rouge constaté : `test-required-commit-trailers.sh` sortait en code 1 sur « un préfixe requis manquant doit être refusé ».
- Implémentation : lecture de `delivery.required_commit_trailers` par `project_config_list`, comparaison littérale au début de chaque ligne du fichier de message et refus détaillant les préfixes absents.
- Compatibilité : le nouveau contrôle ne s'exécute que lorsque le vrai hook fournit un fichier complet ; les modes agent et variable d'environnement gardent leur comportement.
- Tests ciblés verts : `test-required-commit-trailers.sh`, `test-check-commit-features-relevance.sh`, `test-features-out-of-vcs.sh`, puis `shellcheck -S error` sur le script et son test.

## 2026-10-05 — gate et auto-relecture

- Suite unitaire complète : 83/83 tests verts en 70 s avec 8 tâches (`unit-tests.log`). Un premier run sandboxé avait produit 2 faux rouges parce que le worktree hors racines inscriptibles empêchait la création de `.ai/.feature-index.checked`; le replay avec les droits adaptés est entièrement vert, sans correction hors périmètre.
- Smoke : PASS (`smoke-test.log`). Non-régression : `BASELINE: ok reason=suite-verte` (`baseline-regression.log`), avec `TMPDIR={dépôt}/.worktrees`.
- Contrôles déterministes : `check-skills-parity`, `check-shims`, `check-dogfood-drift`, `check-features --no-write`, `check-feature-docs --strict workflow/required-commit-trailers` et `check-feature-freshness --staged --strict` verts.
- Shellcheck CI : 160 fichiers contrôlés avec `-S error`, aucun constat (`shellcheck.log`).
- Auto-relecture selon `.ai/review/common.md` : aucun constat. Contrat opt-in et rétrocompatible ; refus explicite ; comparaison littérale sans interprétation d'entrée ; coût borné au nombre de préfixes et aux lignes du message ; nominal, vide et erreur couverts.
- Risques : aucun changement cassant, aucune migration, aucun impact sécurité/auth/tenancy, compatibilité arrière préservée par le no-op absent/vide.
- Décision documentation : **C — fiche feature mise à jour**, avec contrat `workflow/git-hooks`, référence de variable et worklogs couvrants.

## 2026-11-22 — rappel dédupliqué par défaut (surface traversée)

- `docs/variables.md` : seules les lignes de la dédup du rappel changent ; aucune variable de trailers touchée. Référence : [workflow/pre-turn-reminder](../workflow/pre-turn-reminder.md) ; cette fiche n'évolue pas.

## 2026-11-22 — lecture groupée de l'index (surface traversée)

- `docs/variables.md` : seule la ligne `AI_CONTEXT_INDEX_BATCH` est ajoutée ; aucune variable de trailers touchée. Référence : [core/feature-index-cache](../core/feature-index-cache.md) ; cette fiche n'évolue pas.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/check-commit-features.sh`, `template/.ai/scripts/check-commit-features.sh.jinja`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
