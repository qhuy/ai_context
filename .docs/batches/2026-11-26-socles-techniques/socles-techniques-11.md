---
id: socles-techniques-11
scope: core
title: "Lot 11 du cahier — preuves, traçabilité et documentation"
status: not-started
outcome: not-delivered
depends_on:
  - socles-techniques-10
feature: core/starter-proof-and-docs
rounds: 0
tracking_pr: https://github.com/qhuy/ai_context/pull/23
---

# Lot 11 du cahier — preuves, traçabilité et documentation

Lot 11 du chantier `2026-11-26-socles-techniques`, fiche `core/starter-proof-and-docs`, périmètre `core`, branche de lot `aic/core-socles-techniques-11`.

## Couverture

- `core/starter-proof-and-docs#attendu-1` : DOC-1 : la matrice CI du gabarit rend un projet pour chaque paire back × front (Go, .NET, Python × Expo, React, Flutter) et pour les cas « back seul » et «
- `core/starter-proof-and-docs#attendu-2` : CTR-5 : pour chaque paire, le client généré du front passe le scénario complet (connexion, création, liste, déconnexion) contre le back.
- `core/starter-proof-and-docs#attendu-3` : DOC-2 : `docs/starters-traceability.md` liste chaque identifiant d'exigence du cahier (GEN, ARC, AUT, SEC, MOD, REU, MNT, PRF, DAT, OBS, EXP, UX, PRV, QLT, CTR)
- `core/starter-proof-and-docs#attendu-4` : DOC-3 : les témoins existent pour chaque contrôle automatique (frontière d'architecture, inventaire des routes, détection de secrets) : un test introduit la
- `core/starter-proof-and-docs#attendu-5` : AUT-8 : les guides fournisseurs décrivent, pour Supabase Auth, Keycloak, Auth0, Entra ID et Zitadel, les trois variables à changer ; la suite de conformité e
- `core/starter-proof-and-docs#attendu-6` : SEC-8 : `docs/security-baseline.md` du projet généré est complet : chaque exigence ASVS applicable (niveau 2 visé) et, pour le mobile, MASVS, pointe vers so
- `core/starter-proof-and-docs#attendu-7` : DOC-4 : le README d'`ai_context` et `.ai/guardrails.md` annoncent « règles, et socle technique optionnel », disent ce qui est prouvé et sur quelles versions
- `core/starter-proof-and-docs#attendu-8` : DOC-5 : `MIGRATION.md`, `CHANGELOG.md`, `docs/variables.md` et les exemples de configuration décrivent `starter_code` et les socles sans rien imposer aux proje
- `core/starter-proof-and-docs#attendu-9` : DOC-6 : la compatibilité est prouvée : mise à jour d'un projet existant depuis la dernière version publiée, avec et sans `starter_code`, sans code imposé 
- `core/starter-proof-and-docs#attendu-10` : § 14 : les cinq critères de fin de chantier sont vérifiables : lots 0 à 11 livrés en PR validés par Codex, chaque paire verte, mise à jour sans `.rej`, t
- `core/starter-proof-and-docs#validation-1` : DOC-1 : exécution de la matrice complète en CI du gabarit et d'un passage planifié ; témoin : une paire volontairement cassée fait échouer la matrice. La 
- `core/starter-proof-and-docs#validation-2` : CTR-5 : scénario de bout en bout rejoué sur les neuf paires (trois back × trois front) et consigné dans la table.
- `core/starter-proof-and-docs#validation-3` : DOC-2 : `tests/unit/test-starters-traceability.sh` extrait les identifiants du cahier et ceux en tête des puces de `## Comportement attendu` des fiches des lot
- `core/starter-proof-and-docs#validation-4` : DOC-3 : un test témoin par contrôle automatique (frontière, inventaire des routes, détection de secrets) introduit la faute et vérifie la détection.
- `core/starter-proof-and-docs#validation-5` : AUT-8 : suite de conformité rejouée avec deux émetteurs ; chaque guide fournisseur est relu par Codex en suivant les étapes, Supabase d'abord.
- `core/starter-proof-and-docs#validation-6` : SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p
- `core/starter-proof-and-docs#validation-7` : DOC-4 : relecture du README par Codex contre la table de traçabilité ; `.ai/scripts/check-dogfood-drift.sh` et `tests/unit/test-surface-manifest.sh` verts.
- `core/starter-proof-and-docs#validation-8` : DOC-5 : relecture de `MIGRATION.md`, `CHANGELOG.md` et des exemples ; rendu de chaque exemple modifié en essai.
- `core/starter-proof-and-docs#validation-9` : DOC-6 : tests de mise à jour depuis la dernière version publiée, avec et sans `starter_code`, deux passes, aucun `.rej`.
- `core/starter-proof-and-docs#validation-10` : § 14 : revue de complétude finale par Codex sur le cahier entier et la table de traçabilité (§ 11.3), bouclée jusqu'à « rien à ajouter ».

## Révision de l'opérateur

- Le 27/11/2026, le mainteneur a fixé une règle d'arrêt de la boucle Codex, en écart au § 11 du cahier (« Codex n'a plus rien à ajouter ») : le lot est livré dès qu'une même ronde, sur le même delta, rend une revue adverse sans constat bloquant ni majeur ouvert et une revue de complétude sans manque majeur.
- La gravité est celle que Codex attribue : la question de complétude lui demande de classer chaque manque en majeur ou mineur, et l'agent ne reclasse jamais un constat.
- Les constats mineurs encore ouverts sont listés dans la description de la PR et dans le fichier de lot sous `## À vérifier avant fusion` ; la preuve exportée est la revue Codex réelle de cette ronde, sans réécriture de son verdict.
- Motif : depuis la ronde 19 du lot 04, la revue de complétude trouvait à chaque ronde 2 ou 3 nouveaux manques, de plus en plus à la marge. La règle vaut pour les lots 04 à 11 et s'inscrit dans `## Décisions` de chaque lot comme une demande du mainteneur.

## Raison

- Le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`).
- La cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots.
- Outils propres à ce lot : tous les outils des lots 3 à 10. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter).

## Conservé

- Rien : aucune branche ni copie de travail n'a été créée pour ce lot.

## Pour relancer

- Faire passer d'abord le lot 03 à l'état livré (voir les deux façons dans son fichier), puis les lots qui précèdent celui-ci dans la chaîne.
- Ensuite : `AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev base .docs/batches/2026-11-26-socles-techniques/socles-techniques-11.md`, puis suivre `.ai/workflows/dev-chantier.md`.
