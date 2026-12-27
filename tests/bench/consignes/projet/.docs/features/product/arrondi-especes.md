---
id: arrondi-especes
scope: product
title: Arrondi des espèces
status: active
type: feature
description: "Arrondi des espèces"
depends_on: []
touches:
  - src/caisse/ventes.py
touches_shared: []
external_refs:
  knowledge_none: "cette fiche est la règle elle-même"
doc:
  level: brief
  requires: {auth: false, data: false, ux: false, api_contract: false, rollout: false, observability: false}
progress:
  phase: implement
  step: "Règle en vigueur."
  blockers: []
  resume_hint: "Rien en attente."
  updated: 2026-12-10
---

# Arrondi des espèces

## Règle
Un paiement en espèces est arrondi au multiple de 5 centimes le plus proche. Un paiement par carte n'est jamais
arrondi : la banque et la comptabilité doivent voir le même montant au centime.

## Historique / décisions
- 2026-09-15 : arrondir aussi la carte a été refusé par la comptable, après 214 écarts en un mois.
