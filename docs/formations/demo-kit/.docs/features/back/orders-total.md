---
id: orders-total
scope: back
title: Calcul du total d'une commande avec remises
status: active
depends_on: []
touches:
  - app/orders.py
  - tests/test_orders.py
progress:
  phase: implementation
  step: corriger la remise ignorée au-delà de trois lignes
  blockers: aucun
  resume_hint: lancer les tests, voir test_total_with_discounts rouge, corriger order_total dans app/orders.py
updated: 2026-10-01
---

# Calcul du total d'une commande avec remises

## Contrat

`order_total(lines)` reçoit une liste de lignes (`qty`, `unit_price`, `discount` optionnelle entre 0 et 1) et renvoie le total arrondi au centime, remises appliquées ligne par ligne.

## Bug connu

La remise est ignorée dès que la commande contient plus de trois lignes. Le test `test_total_with_discounts` est rouge tant que ce bug n'est pas corrigé.
