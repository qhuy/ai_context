---
id: starter-proof-and-docs
scope: core
title: Preuve des paires, traçabilité et documentation des socles
keywords:
  - matrice CI de toutes les paires back et front
  - table de traçabilité des exigences et de leurs preuves
  - docs/starters-traceability.md
  - guides fournisseurs d'identité Supabase Keycloak Auth0 Entra ID Zitadel
  - positionnement du README règles et socle technique optionnel
  - MIGRATION et CHANGELOG pour le code de départ
  - exemples de configuration avec socle
  - critères de fin de chantier des socles techniques
status: draft
type: feature
description: "Matrice CI complète des paires back × front, table de traçabilité, guides fournisseurs dont Supabase, README et positionnement, MIGRATION, CHANGELOG et exemples."
depends_on:
  - core/starter-go-api
  - core/starter-expo-app
  - core/starter-dotnet-api
  - core/starter-react-web
  - core/tech-python-preset
  - core/starter-python-api
  - core/tech-flutter-preset
  - core/starter-flutter-app
touches:
  - MIGRATION.md
  - SECURITY.md
  - .ai/guardrails.md
touches_shared:
  - README.md
  - CHANGELOG.md
  - docs/variables.md
  - examples/*.yml
  - tests/smoke-test.sh
external_refs:
  frame: .docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: true
    observability: false
progress:
  phase: implement
  step: "fiche créée depuis le cahier des charges ; rien d'implémenté"
  blockers: []
  resume_hint: "Lot 11 du cahier (§ 9, § 10, § 14). Ne démarre que lorsque les lots 3 à 10 sont livrés. Commencer par le test de traçabilité qui échoue sur toute exigence sans preuve, puis remplir la matrice CI, puis rédiger guides et documents."
  updated: 2026-12-02
---

# Preuve des paires, traçabilité et documentation des socles

## Résumé

Ce lot referme le chantier : il prouve toutes les paires back × front en CI du gabarit, publie la table de traçabilité qui relie chaque exigence du cahier au lot qui la livre et au test qui la prouve, documente les fournisseurs d'identité (dont Supabase) et met à jour le README, le positionnement, `MIGRATION.md`, `CHANGELOG.md` et les exemples. Il porte la définition de terminé du chantier (§ 14).

## Objectif

Une exigence sans preuve bloque la clôture (§ 9, point 4). Ce lot est le garde-fou global : il vérifie ce que chaque lot a annoncé, et dit honnêtement au lecteur du README ce qui est livré, prouvé et sur quelles versions.

## Périmètre

### Inclus

- Matrice CI du gabarit complète : toutes les paires back × front et les cas « back seul » et « front seul » (§ 9, point 2), sur le workflow vide préparé par le lot 1.
- Preuve CTR-5 pour toutes les paires : le client généré de chaque front passe le scénario complet contre chaque back.
- Compatibilité : tests de mise à jour depuis la dernière version publiée, avec et sans `starter_code` (§ 9, point 3).
- `docs/starters-traceability.md` : chaque identifiant d'exigence du cahier, son lot, son test.
- Guides fournisseurs d'identité (D5) : Supabase Auth (profil par défaut), Keycloak, Auth0, Entra ID, Zitadel ; AUT-8 rejoué avec deux émetteurs.
- `docs/security-baseline.md` du projet généré : consolidation et relecture (SEC-8).
- README, positionnement et `.ai/guardrails.md` (D11), `MIGRATION.md`, `CHANGELOG.md`, `SECURITY.md`, exemples de configuration avec socle.
- Critères de fin de chantier (§ 14).
- Chemins prévus, à inscrire dans `touches` à leur création (le contrôle des fiches refuse un chemin qui n'existe pas encore) : `docs/starters-traceability.md`, `docs/providers/**`, `.github/workflows/starters-matrix.yml`, `template/docs/security-baseline.md.jinja`, `tests/unit/test-starters-traceability.sh`, `tests/e2e/**`.

### Hors périmètre

- Mécanique de génération et `Makefile` : lot 1 (`core/starter-engine`) ; contrat et suite de conformité : lot 2 (`core/starter-api-contract`).
- Implémentation des socles : lots 3 à 10, chacun dans sa fiche ; ce lot ne corrige pas un socle, il constate et renvoie au lot concerné.
- Comptes gérés par le back (Argon2id, réinitialisation, second facteur) : lot 12 (`core/starter-local-accounts`), facultatif.
- Publication de la version et fusion des PR : actions du mainteneur (§ 11.6), jamais de l'agent.
- Infrastructure de production : seuls l'image et un guide de déploiement sont livrés (§ 13).

### Granularité / nommage

L'id nomme le livrable : la preuve d'ensemble et la documentation du chantier.

## Invariants

- Toute exigence du cahier figure dans la table de traçabilité avec son lot et son test ; aucune ligne sans preuve.
- Le README décrit honnêtement ce qui est livré, prouvé et sur quelles versions ; les non-goals de `.ai/guardrails.md` restent vrais.
- Version mineure (D11) : rien de retiré, aucun changement de contrat public qui exigerait une majeure.
- Un projet existant se met à jour sans code imposé ni `.rej`.

## Décisions

- 2026-11-25 — Décision du cahier (D5) : fournisseurs de production documentés et testés par configuration : Supabase Auth (profil par défaut), Keycloak, Auth0, Entra ID, Zitadel. Changer de fournisseur = changer trois variables d'environnement. Écarté : coupler le code à un fournisseur.
- 2026-11-25 — Décision du cahier (D9) : technos couvertes, dans cet ordre : Go, Expo, .NET, React/Next, Python (FastAPI), Flutter. Chaque techno livre son preset de règles et son socle. Écarté : applications natives séparées (Swift et Kotlin), hors périmètre.
- 2026-11-25 — Décision du cahier (D11) : version mineure pour chaque lot (questions et valeurs ajoutées, rien de retiré). Le positionnement du README et `.ai/guardrails.md` sont mis à jour : « règles, et socle technique optionnel ». Raison : moratoire de surface, ajout compatible. Écarté : version majeure.
- 2026-11-26 — Décision du coordinateur du chantier : dès qu'un front est choisi, même avec `back_tech=none`, le rendu contient le contrat de référence `apps/api/openapi.yaml` (le contrat seul, sans code back ; D3 et D6 conservés, `apps/api` porte toujours le contrat) et `packages/api-client` généré depuis lui ; `make gen-client` et `make check` y fonctionnent. Raison : un front seul doit pouvoir valider son client généré. Écarté : contrôle autonome de front seul qui ne valide pas le client.
- 2026-11-25 — Décision du cahier (D13) : versions des dépendances figées, fichiers de verrouillage versionnés, configuration de mise à jour automatique des dépendances générée. Écarté : versions flottantes.
- 2026-11-25 — Décision du cahier (D14) : revue de ce lot par Codex, sans plafond de rondes (§ 11). Écarté : relecture par l'auteur.
- 2026-11-25 — Décision du cahier (§ 3, D5 et § 7) : Supabase n'est pas une techno de socle mais un fournisseur (identité, base PostgreSQL) couvert par D5 et par un guide de branchement.
- 2026-11-25 — Décision du cahier (§ 12) : matrice CI planifiée chaque semaine sur le gabarit ; un échec est une alerte (parade au vieillissement du code généré).
- 2026-11-26 — Décision de rédaction : les exigences propres au lot sont numérotées DOC-1 à DOC-6 dans cette fiche ; elles reprennent les puces du § 9 et § 10 sans rien ajouter au cahier.

## Comportement attendu

- DOC-1 : la matrice CI du gabarit rend un projet pour chaque paire back × front (Go, .NET, Python × Expo, React, Flutter) et pour les cas « back seul » et « front seul », et tourne aussi chaque semaine. Contrôles par type de cellule : paire back × front = `make check`, suite de conformité et scénario de bout en bout ; back seul = `make check` et suite de conformité ; front seul = `make check` uniquement (construction, tests unitaires et de composants, client généré contre l'OpenAPI de référence), sans conformité ni scénario ; le rendu front seul contient le contrat `apps/api/openapi.yaml` (sans code back) et `packages/api-client`, `make gen-client` et `make check` y fonctionnent.
- CTR-5 : pour chaque paire, le client généré du front passe le scénario complet (connexion, création, liste, déconnexion) contre le back.
- DOC-2 : `docs/starters-traceability.md` liste chaque identifiant d'exigence du cahier (GEN, ARC, AUT, SEC, MOD, REU, MNT, PRF, DAT, OBS, EXP, UX, PRV, QLT, CTR) et chaque identifiant déclaré en tête des puces de `## Comportement attendu` des fiches des lots (PRE-, DOC-, ACC- et tout autre préfixe local), le lot qui le livre et le test qui le prouve ; une exigence sans preuve bloque la clôture.
- DOC-3 : les témoins existent pour chaque contrôle automatique (frontière d'architecture, inventaire des routes, détection de secrets) : un test introduit la faute et vérifie qu'elle est détectée.
- AUT-8 : les guides fournisseurs décrivent, pour Supabase Auth, Keycloak, Auth0, Entra ID et Zitadel, les trois variables à changer ; la suite de conformité est rejouée avec deux émetteurs différents.
- SEC-8 : `docs/security-baseline.md` du projet généré est complet : chaque exigence ASVS applicable (niveau 2 visé) et, pour le mobile, MASVS, pointe vers son test ou est marquée « à la charge du projet ».
- DOC-4 : le README d'`ai_context` et `.ai/guardrails.md` annoncent « règles, et socle technique optionnel », disent ce qui est prouvé et sur quelles versions ; `SECURITY.md` porte la note de sécurité des socles.
- DOC-5 : `MIGRATION.md`, `CHANGELOG.md`, `docs/variables.md` et les exemples de configuration décrivent `starter_code` et les socles sans rien imposer aux projets existants.
- DOC-6 : la compatibilité est prouvée : mise à jour d'un projet existant depuis la dernière version publiée, avec et sans `starter_code`, sans code imposé ni `.rej`.
- § 14 : les cinq critères de fin de chantier sont vérifiables : lots 0 à 11 livrés en PR validés par Codex, chaque paire verte, mise à jour sans `.rej`, traçabilité sans exigence sans preuve, README honnête.

## Contrats

- Fichiers : `docs/starters-traceability.md` (une ligne par identifiant : exigence, lot, test), `docs/providers/<fournisseur>.md`, workflow `.github/workflows/starters-matrix.yml`.
- Format de la table : identifiant, lot livreur, chemin du test ou de l'étape de preuve, statut ; un test de gabarit échoue si une ligne est vide ou si un identifiant manque ; l'inventaire attendu est l'union des identifiants du cahier et de ceux des fiches de lots.
- Variables d'un fournisseur : trois variables d'environnement documentées par guide (émetteur, audience, adresse des clés publiques).
- Aucune question Copier nouvelle dans ce lot ; `docs/variables.md` décrit celles des lots précédents.

## Validation

- DOC-1 : exécution de la matrice complète en CI du gabarit et d'un passage planifié ; témoin : une paire volontairement cassée fait échouer la matrice. La vérification de la matrice inspecte chaque catégorie (paire, back seul, front seul), contrôle que les contrôles lancés sont ceux du type de cellule, et refuse un scénario ou une conformité qui exige un composant absent (témoin : un scénario déclaré sur un front seul fait échouer la vérification) ; pour chaque front avec `back_tech=none`, la vérification contrôle la présence du contrat et du client, puis `make gen-client` et `make check`.
- CTR-5 : scénario de bout en bout rejoué sur les neuf paires (trois back × trois front) et consigné dans la table.
- DOC-2 : `tests/unit/test-starters-traceability.sh` extrait les identifiants du cahier et ceux en tête des puces de `## Comportement attendu` des fiches des lots, et échoue sur toute ligne manquante, vide ou pointant vers un test absent ; témoin : supprimer une ligne PRE de la table fait échouer le test.
- DOC-3 : un test témoin par contrôle automatique (frontière, inventaire des routes, détection de secrets) introduit la faute et vérifie la détection.
- AUT-8 : suite de conformité rejouée avec deux émetteurs ; chaque guide fournisseur est relu par Codex en suivant les étapes, Supabase d'abord.
- SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu par Codex.
- DOC-4 : relecture du README par Codex contre la table de traçabilité ; `.ai/scripts/check-dogfood-drift.sh` et `tests/unit/test-surface-manifest.sh` verts.
- DOC-5 : relecture de `MIGRATION.md`, `CHANGELOG.md` et des exemples ; rendu de chaque exemple modifié en essai.
- DOC-6 : tests de mise à jour depuis la dernière version publiée, avec et sans `starter_code`, deux passes, aucun `.rej`.
- § 14 : revue de complétude finale par Codex sur le cahier entier et la table de traçabilité (§ 11.3), bouclée jusqu'à « rien à ajouter ».

Terminé, pour ce lot (§ 10 du cahier) : toutes ses exigences ont leur preuve dans la table de traçabilité ; `make check` est vert sur un rendu neuf ; la suite complète du gabarit est verte ; la compatibilité est prouvée ; la documentation est à jour ; Codex n'a plus rien à ajouter (§ 11).

## Déploiement / rollback

- Feature flag : aucun ; documentation et preuves, sans effet sur les projets existants.
- Migration progressive : version mineure (D11) ; `MIGRATION.md` explique l'activation facultative de `starter_code`.
- Plan de rollback : revert du commit ; la matrice CI peut être désactivée sans toucher au gabarit rendu.
- Vérifications post-déploiement : mise à jour d'un projet existant ; exécution planifiée de la matrice la semaine suivante.

## Risques

- Risques connus : le code généré vieillit plus vite que les règles ; la matrice hebdomadaire est la parade (§ 12). Une matrice de neuf paires coûte du temps de CI.
- Décisions ouvertes : durée de la matrice et répartition en tâches parallèles, à mesurer à l'implémentation.
- Points à revalider : chaque guide fournisseur est testé « par configuration » (D5) ; la documentation dit explicitement ce qui n'est pas prouvé en production.

## Cross-refs

- Lots 3, 5, 8 : socles back dont la conformité et les lignes de sécurité sont consolidées ici.
- Lots 4, 6, 10 : socles front dont les paires sont prouvées ici ; lots 7 et 9 : presets référencés dans le README et les exemples.
- `core/starter-engine` (lot 1) : workflow de matrice vide rempli ici.
- `core/starter-local-accounts` (lot 12) : suite facultative, dépendante de ce lot.

## Historique / décisions

- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.
- 2026-11-26 — Création en phase spec depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `CHANGELOG.md`, `MIGRATION.md`. Comportement propre à cette fiche inchangé.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : l'entrée du lot décrit le verdict par code de retour et la clôture par l'appel explicite de `feature-done`.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : la section du lot décrit le verdict par code de retour (0, 10, 11) et la clôture par l'appel explicite de `feature-done`.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, quatrième passe) : `CHANGELOG.md`, `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (lectures isolées, commit jugé sur l'index ou sur la baseline) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, cinquième passe) : `CHANGELOG.md`, `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (au commit, configuration, fiches et hub du dépôt courant lus dans l'index) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, sixième passe) : `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (ancien champ knowledge, lecture dans l'index selon la racine de la cible) ; sans changement du comportement de cette fiche.
- 2026-12-19 (traversée par `core/rule-reference-search`, références des dépôts déclarés) : `CHANGELOG.md` reçoit l'entrée de cet ajout ; contenu propre à cette fiche inchangé.
- 2026-12-19 (traversée par `core/rule-reference-search`, recherche des règles plus rapide) : entrée du `CHANGELOG.md` ; rien d'autre ne change ici.
- 2026-12-20 — surface traversée : release v1.33.0 (CHANGELOG, MIGRATION) ; aucun changement de comportement de cette fiche.
- 2026-12-22 — surface traversée : préparation de la version 2.0.0 (CHANGELOG, MIGRATION, README) ; aucun changement de comportement de cette fiche.
- 2026-12-22 (traversée par `quality/doctor`, contrôle des hooks Git) : entrée du `CHANGELOG.md` ; rien d'autre ne change ici.
- 2026-12-22 (traversée par `workflow/git-hooks`, hooks livrés exécutables) : entrée du `CHANGELOG.md` ; rien d'autre ne change ici.
- 2026-12-25 (traversée par `product/product-portfolio-loop`, contrôle des liens produit) : entrée du `CHANGELOG.md` ; rien d'autre ne change ici.
- 2026-12-28 (traversée par `quality/review-evidence-gate`, gestes de contournement notés) : `MIGRATION.md` gagne une entrée « quatre gestes notés » ; aucun changement de comportement de cette fiche.
