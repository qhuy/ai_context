# Worklog — core/aic-shell-review-evidence-deposit

## 2026-12-20 — création

- `review_roots`, `deposit_review_text` et la garde du dossier `review/` étaient livrées dans `adverse-review.sh` sans
  fournisseur déclaré : la seconde relecture croisée du lot l'a bloqué (constat N1).
- Déclaration de la capacité et `depends_on` chez le consommateur `core/aic-review-adverse-ai`. `adverse-review.sh`
  reste revendiqué aussi par `core/aic-review-adverse-ai` et `core/dogfood-runtime-sync` : aucune couverture retirée.
