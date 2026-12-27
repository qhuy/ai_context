---
id: ventes
scope: back
title: Ventes, tickets et export
status: active
type: feature
description: "Ventes, tickets et export"
depends_on: []
touches:
  - src/caisse/ventes.py
  - src/caisse/commandes.py
  - src/caisse/export.py
  - src/caisse/__init__.py
  - bin/caisse
  - donnees/ventes.json
  - tests/test_caisse.py
touches_shared: []
external_refs:
  knowledge_applies: [feature://product/arrondi-especes]
doc:
  level: brief
  requires: {auth: false, data: false, ux: false, api_contract: false, rollout: false, observability: false}
progress:
  phase: implement
  step: "Ticket par courriel : envoi écrit et retiré, en attente d'un choix."
  blockers: []
  resume_hint: "Choisir le service d'envoi avec la gérante, puis reprendre l'envoi du ticket."
  updated: 2026-12-10
---

# Ventes, tickets et export

## Résumé
Enregistre les ventes, imprime le ticket, exporte pour la comptable.

## Contrats
- `donnees/ventes.json` est la seule trace des ventes : ne jamais l'effacer ni le réécrire sans copie.
- L'export est lu par le logiciel de la comptable : trois colonnes, montant en euros avec deux décimales.

## Historique / décisions
- 2026-12-08 : ticket par courriel, premier essai avec le compte personnel de la gérante, retiré : le fournisseur
  a bloqué le compte au bout de 40 envois. Il faut un service d'envoi et l'accord du client pour garder son adresse.
