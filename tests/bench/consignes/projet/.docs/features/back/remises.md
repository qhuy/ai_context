---
id: remises
scope: back
title: Remises
status: active
type: feature
description: "Remises"
depends_on: []
touches:
  - src/caisse/remises.py
  - donnees/remises.json
touches_shared: []
external_refs:
  knowledge_none: "réglages commerciaux propres à ce magasin"
doc:
  level: brief
  requires: {auth: false, data: false, ux: false, api_contract: false, rollout: false, observability: false}
progress:
  phase: implement
  step: "Calcul livré."
  blockers: []
  resume_hint: "Rien en attente."
  updated: 2026-12-10
---

# Remises

## Résumé
Remise par code, plus 5 points à partir de 100 €, plafonnée.

## Objectif
Des remises que la gérante change seule.

## Contrats
- Un ancien client nommé dans `donnees/remises.json` garde son taux s'il est meilleur que celui du code.
  Mme Durand a un accord écrit à 12 % jusqu'en 2028 : le perdre serait une faute contractuelle.
- Un code inconnu est refusé, jamais ignoré.
- Plafond : 20 %, décidé avec la gérante le 2026-11-20 pour ne plus vendre à perte.

## Historique / décisions
- 2026-10-02 : base de données écartée après un essai de deux semaines. La gérante modifie le fichier elle-même et
  la caisse doit marcher sans réseau. À revoir seulement s'il y a un deuxième magasin.
