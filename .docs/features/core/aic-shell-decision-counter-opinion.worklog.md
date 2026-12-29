# Worklog — core/aic-shell-decision-counter-opinion

## 2026-12-20 — création

- Les trois fonctions étaient livrées dans `_lib.sh` sans fournisseur déclaré : la relecture croisée du lot 1 l'a bloqué.
- Déclaration de la capacité et `depends_on` chez le consommateur `core/aic-review-adverse-ai`.
- Même lot : une rubrique sans aucun mot est refusée, dans l'avis comme dans la proposition.

## 2026-12-29 — traversée par les contrôles de livraison découpés en parts

- `_lib.sh` reçoit trois fonctions nouvelles (`_aic_jobs_to`, `_aic_parallel_lines`, `_aic_parallel_stop`) ; aucune fonction existante n'est modifiée. Preuves et mesures : `core/hooks-sans-sous-processus`, 2026-12-29.
