---
id: starter-api-contract
scope: core
title: Contrat OpenAPI de référence et suite de conformité
keywords:
  - contrat d'API unique entre back et front
  - OpenAPI 3.1 apps/api/openapi.yaml
  - suite de conformité boîte noire indépendante de la techno
  - critère d'acceptation d'un socle back
  - émetteur de jetons de test
  - fournisseur d'identité de développement en conteneur
  - jeton expiré mal signé algorithme none refusé
  - refus par défaut inventaire des routes
status: draft
type: feature
description: "OpenAPI 3.1 de référence identique pour tous les back, suite de conformité HTTP en boîte noire, émetteur de jetons de test et fournisseur d'identité de développement."
depends_on:
  - core/starter-engine
touches:
  - template/.ai/rules/stack-auth.md.jinja
touches_shared:
  - tests/smoke-test.sh
external_refs:
  frame: .docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md
doc:
  level: full
  requires:
    auth: true
    data: true
    ux: false
    api_contract: true
    rollout: true
    observability: true
progress:
  phase: spec
  step: "fiche créée depuis le cahier des charges ; rien d'implémenté"
  blockers: []
  resume_hint: "Lot 2 du cahier (§ 6.2, § 8). Écrire d'abord l'OpenAPI, puis la suite de conformité contre un serveur factice minimal, avant qu'un socle back existe. Dépend du lot 1 livré."
  updated: 2026-11-26
---

# Contrat OpenAPI de référence et suite de conformité

## Résumé

Ce lot fixe le contrat que tout socle back doit respecter et l'outil qui le vérifie. Il livre `apps/api/openapi.yaml` (OpenAPI 3.1), une suite de conformité qui teste un back par HTTP en boîte noire, un émetteur de jetons de test et un fournisseur d'identité de développement en conteneur. Go, .NET et Python seront acceptés ou refusés par cette même suite.

## Objectif

Garantir que trois socles back de technos différentes offrent exactement le même contrat et la même sécurité (D6, D7), et que le client TypeScript et le client Dart générés ne dépendent que d'un fichier. Sans cette suite unique, les tests de sécurité seraient réécrits par techno et divergeraient.

## Périmètre

### Inclus

- `apps/api/openapi.yaml` : routes de référence, schémas, erreurs, droits requis (CTR-1, CTR-2, CTR-3).
- Suite de conformité versionnée dans le gabarit, lancée contre une URL (CTR-4, D7).
- Émetteur de jetons de test : jetons valides et jetons volontairement fautifs, y compris pour une seconde identité d'émetteur (AUT-8).
- Fournisseur d'identité de développement en conteneur, utilisateurs et rôles d'essai chargés, sans secret réel (D4).
- Cas de conformité des exigences du § 6.2 qui s'éprouvent par HTTP : AUT-1, AUT-2, AUT-3, AUT-4, AUT-6, AUT-7, AUT-8.
- Chemins prévus, à inscrire dans `touches` à leur création (le contrôle des fiches refuse un chemin qui n'existe pas encore) : `template/apps/api/openapi.yaml`, `template/infra/idp/**`, `template/infra/token-issuer/**`, `tests/conformance/**`, `tests/unit/test-starter-api-contract.sh`, `template/docs/api-contract.md.jinja`, `template/infra/compose.yaml`, `template/Makefile`.

### Hors périmètre

- Implémentation d'un back : lots 3 (Go), 5 (.NET) et 8 (Python), qui satisfont ce contrat.
- Client généré et écrans front : lots 4, 6, 10 ; la génération du client à partir de l'OpenAPI est livrée avec chaque front.
- Mécanique de génération, `Makefile`, `infra/compose.yaml` et CI : lot 1 (`core/starter-engine`).
- Matrice remplie de toutes les paires et table de traçabilité : lot 11.
- Comptes gérés par le back : lot 12, facultatif.

### Granularité / nommage

L'id nomme le livrable : le contrat d'API et la suite qui le vérifie, commun à tous les back.

## Invariants

- L'OpenAPI est unique et identique pour Go, .NET et Python (CTR-1) ; un écart de comportement entre socles est un défaut du socle, pas du contrat.
- La suite de conformité ne dépend d'aucune techno : seulement d'une URL, d'un émetteur de jetons, d'un fournisseur d'identité et, pour les contrôles de journaux, d'un chemin de fichier de journal (`CONFORMANCE_LOG_FILE`) ; elle n'accède jamais au processus du back.
- Aucun secret réel dans les fixtures ni dans le fournisseur d'identité de développement.
- Le back ne stocke aucun mot de passe (D4) : la suite n'attend jamais de route d'inscription par mot de passe.

## Décisions

- 2026-11-25 — Décision du cahier (D3) : arborescence fixe `apps/api` (back), `apps/mobile` (Expo, Flutter), `apps/web` (React), `packages/api-client` (client généré), `infra/` (services locaux), `Makefile` à la racine. Raison : un seul schéma à documenter, tester et enseigner aux agents. Écarté : chemins configurables.
- 2026-11-25 — Décision du cahier (D4) : le back ne stocke aucun mot de passe. Il valide des jetons émis par un fournisseur d'identité OpenID Connect ; le socle fournit un fournisseur d'identité de développement en conteneur et un émetteur de jetons de test. Raison : ne jamais écrire son propre serveur d'identité (RFC 9700, OWASP ASVS). Écarté : comptes et mots de passe gérés par le back (lot facultatif 12).
- 2026-11-25 — Décision du cahier (D5) : fournisseurs de production documentés et testés par configuration : Supabase Auth (profil par défaut), Keycloak, Auth0, Entra ID, Zitadel. Changer de fournisseur = changer trois variables d'environnement. Écarté : coupler le code à un fournisseur.
- 2026-11-25 — Décision du cahier (D6) : le contrat d'API est un fichier OpenAPI 3.1 versionné (`apps/api/openapi.yaml`). Le back est testé contre lui ; le client TypeScript et le client Dart sont générés depuis lui. Écarté : types recopiés à la main.
- 2026-11-25 — Décision du cahier (D7) : une suite de conformité unique, indépendante de la techno, teste tout socle back en boîte noire par HTTP (authentification, droits, erreurs, pagination, en-têtes). Écarté : tests de sécurité réécrits par techno.
- 2026-11-25 — Décision du cahier (D10) : aucun script nouveau dans le moteur bash livré aux projets (`.ai/scripts`). L'outillage des socles vit dans le projet généré (`Makefile`, Go, Node) ; les preuves vivent dans `tests/`. Raison : moratoire bash de `CONTRIBUTING.md`.
- 2026-11-25 — Décision du cahier (D12) : code et identifiants en anglais ; documentation du projet généré dans la langue de `commit_language`.
- 2026-11-25 — Décision du cahier (D14) : revue de ce lot par Codex, sans plafond de rondes (§ 11). Écarté : relecture par l'auteur.
- 2026-11-26 — Décision de rédaction : la suite de conformité vit dans `tests/conformance/` du gabarit (CTR-4 : « dans le dépôt du gabarit »), l'émetteur de jetons et le fournisseur d'identité de développement dans `template/infra/` (D3) pour que le projet généré les utilise aussi. Hypothèse de nommage, à confirmer à l'implémentation.
- 2026-11-26 — Décision de rédaction : les cas SEC-1, SEC-3, SEC-4, OBS-1 et PRV-1 que le cahier prouve « par conformité » sont hébergés dans cette suite ; leur satisfaction reste celle des lots back.
- 2026-11-26 — Décision du coordinateur du chantier : la suite de conformité a deux profils, `full` (défaut, routes notes comprises) et `core` (sans module d'exemple : santé, `/v1/me`, `/auth/*` web). Le profil est déduit du contrat présent : `make check` (et la cible de conformité qu'elle appelle) lit `apps/api/openapi.yaml` ; sans chemin `/v1/notes` il passe `CONFORMANCE_PROFILE=core` à la suite, sinon `full` ; une valeur `CONFORMANCE_PROFILE` fournie par l'appelant l'emporte (sert au témoin). `make remove-example` retire notes du code, des migrations et de l'OpenAPI, régénère le client `packages/api-client` seulement s'il existe (rendu avec un front ; un back seul n'en a pas et n'en reçoit pas), retire les écrans d'exemple côté front si présents, sans écrire aucun profil. Raison : une seule source de vérité (D6), aucun état à garder synchrone. Écarté : profil écrit dans `.env.example` ou dans une configuration séparée ; garder les routes notes obligatoires.

## Comportement attendu

- CTR-1 : `apps/api/openapi.yaml` décrit toutes les routes, les schémas, les erreurs et les droits requis, et le fichier est le même pour Go, .NET et Python.
- CTR-2 : (profil `full`) les routes de référence sont décrites : `GET /healthz`, `GET /readyz`, `GET /v1/me`, `DELETE /v1/me`, `GET` et `POST /v1/notes`, `GET`, `PATCH` et `DELETE /v1/notes/{id}` ; pour le web : `GET /auth/login`, `GET /auth/callback`, `POST /auth/logout`, `GET /auth/session`.
- CTR-3 : le contrat impose la pagination par curseur, un tri stable, une forme d'erreur unique et des codes d'erreur énumérés.
- CTR-4 : la suite de conformité se lance contre une URL et son verdict constitue le critère d'acceptation de tout socle back.
- AUT-1 : la suite répond `401` pour un jeton absent, expiré, mal signé, d'un mauvais émetteur, d'une mauvaise audience ou d'algorithme `none`.
- AUT-2 : un test d'inventaire parcourt toutes les routes de l'OpenAPI en anonyme et vérifie que toute route non déclarée publique répond `401`.
- AUT-3 : un droit insuffisant donne `403` et la ressource d'un autre utilisateur est refusée.
- AUT-4 : la première requête valide enregistre l'utilisateur (clé : émetteur + sujet), `GET /v1/me` le renvoie et `DELETE /v1/me` supprime le compte.
- AUT-6 : la conformité « web » constate que le cookie de session n'est pas lisible par JavaScript et qu'une requête modifiante sans jeton CSRF est refusée.
- AUT-7 : la suite déclenche la limitation de débit sur les endpoints sensibles et, après chaque scénario, lit le fichier désigné par `CONFORMANCE_LOG_FILE` pour y chercher un jeton ; un fichier absent ou illisible fait échouer le cas.
- PRV-1 (journaux) : après chaque scénario, la suite lit le même fichier et y cherche toute donnée personnelle injectée par le scénario (adresse e-mail, nom d'essai) ; un journal conforme n'en contient aucune.
- Profils : `CONFORMANCE_PROFILE=full` (défaut) exige toutes les routes de CTR-2 ; `core` exige santé, `/v1/me` et `/auth/*` web, sans `/v1/notes`. L'inventaire des routes obligatoires dépend du profil ; le profil est déduit de `apps/api/openapi.yaml` par `make check` (aucun chemin `/v1/notes` ⇒ `core`, sinon `full`), une valeur explicite de l'appelant l'emporte, et `make remove-example` n'écrit aucun profil.
- AUT-8 : la suite est rejouée avec deux émetteurs différents ; le résultat est identique.
- Émetteur de jetons de test : il produit à la demande un jeton valide, expiré, mal signé, d'émetteur ou d'audience erronés, d'algorithme `none`, avec les rôles demandés.
- Fournisseur d'identité de développement : il démarre en conteneur avec `make dev`, avec des utilisateurs et rôles d'essai.

## Contrats

- Fichier : `apps/api/openapi.yaml`, OpenAPI 3.1, versionné ; erreurs au format `application/problem+json` avec codes énumérés.
- Routes : celles de CTR-2, avec pour chacune le droit requis et les réponses `401`, `403`, `404`, `422` ou `429` applicables.
- Pagination : curseur opaque, tri stable, taille bornée.
- Interface de la suite : une URL de base, les paramètres de l'émetteur de jetons (émetteur, audience, clés de test) `CONFORMANCE_PROFILE` (`full` ou `core`, déduit de l'OpenAPI si absent) et `CONFORMANCE_LOG_FILE`, le chemin du fichier de journal du back sous test ; sortie : un verdict par identifiant d'exigence.
- Entrée journaux (`CONFORMANCE_LOG_FILE`) : journaux structurés JSON, une ligne par événement, écrits par le back sur sa sortie standard que le lanceur de test redirige vers ce fichier. Cycle de vie : le lanceur crée le fichier neuf (ou le vide) avant la suite ; la suite le lit en entier à la fin de chaque cas, sans le modifier ; si la variable est absente, les cas de journaux échouent (jamais ignorés en silence). La suite reste en boîte noire HTTP (D7) : le fichier est la seule entrée hors HTTP.
- Pré-condition : le back sous test est démarré avec une configuration qui fait confiance à l'émetteur de test.

## Validation

- CTR-1 : validation du fichier par un linter OpenAPI 3.1 et test qui compare chaque route de l'OpenAPI à l'inventaire de la suite ; un écart échoue.
- CTR-2 : test qui vérifie, selon le profil, la présence des treize routes (`full`) ou des routes sans notes (`core`) de référence et de leurs droits dans l'OpenAPI.
- CTR-3 : cas de conformité sur curseur invalide, tri stable sur deux appels, forme d'erreur et code énuméré.
- CTR-4 : la suite tourne contre un serveur factice minimal fourni avec le test, vert sur la version conforme, rouge sur chaque variante défectueuse (témoin).
- AUT-1 : six cas de conformité (jeton absent, expiré, mal signé, mauvais émetteur, mauvaise audience, algorithme `none`), tous attendus en `401`.
- AUT-2 : test d'inventaire anonyme ; témoin : une route publique non déclarée fait échouer le test.
- AUT-3 : cas `403` pour droit insuffisant et refus sur ressource d'un autre utilisateur, avec deux identités de test.
- AUT-4 : cas d'enregistrement à la première requête, lecture et suppression via `/v1/me`.
- AUT-6 : cas « web » : lecture du cookie impossible côté script, requête modifiante sans jeton CSRF refusée.
- AUT-7 : cas de déclenchement de `429` et recherche de jeton dans le fichier `CONFORMANCE_LOG_FILE` ; témoin : la suite tourne contre le serveur factice avec un journal sain (vert), puis avec un jeton volontairement journalisé (rouge) ; le second cas échoue sans dépendre d'un accès au processus.
- AUT-8 : exécution de la suite avec deux émetteurs configurés, résultats identiques.
- Émetteur de jetons et fournisseur d'identité : test unitaire de chaque type de jeton produit et démarrage du conteneur de développement sur un rendu neuf.
- SEC-1, SEC-3, SEC-4, OBS-1, PRV-1 : cas de conformité présents dans la suite (entrée invalide et champ inconnu, corps d'erreur sans détail interne, en-têtes et CORS, santé et identifiant de requête, journaux sans donnée personnelle, lus dans `CONFORMANCE_LOG_FILE` ; témoin PRV-1 : un journal contenant l'adresse e-mail d'essai fait échouer le cas).

- Profils : serveur factice sans notes, suite verte en `core` et rouge en `full` sur ce même serveur ; serveur factice complet vert en `full`.

Terminé, pour ce lot (§ 10 du cahier) : toutes ses exigences ont leur preuve dans la table de traçabilité ; `make check` est vert sur un rendu neuf ; la suite complète du gabarit est verte ; la compatibilité est prouvée ; la documentation est à jour ; Codex n'a plus rien à ajouter (§ 11).

## Droits / accès

- Acteurs / rôles concernés : anonyme, utilisateur authentifié, utilisateur sans le droit requis, administrateur d'essai ; deux utilisateurs distincts pour tester le cloisonnement.
- Permissions requises : toute route est protégée par défaut ; seules `GET /healthz`, `GET /readyz` et les routes `/auth/*` sont déclarées publiques dans l'OpenAPI.
- Données visibles / modifiables : un utilisateur ne voit et ne modifie que ses propres notes et son propre compte.
- Cas refusés : jeton invalide (AUT-1), droit insuffisant, ressource d'autrui, requête modifiante web sans CSRF.
- Réponse attendue en cas d'accès interdit : `401` sans jeton valide, `403` avec jeton valide mais droit insuffisant, corps `application/problem+json`.

## Données

- Modèles / tables / index : aucun schéma applicatif dans ce lot ; le fournisseur d'identité de développement charge des utilisateurs et rôles d'essai.
- Migrations : sans objet ici ; les migrations sont livrées par chaque socle back (DAT-1).
- Rétention / confidentialité : données d'essai fictives uniquement, aucune donnée personnelle réelle.
- Compatibilité / backfill : sans objet ; l'ajout est neutre pour les projets existants (voir lot 1).

## UX

Sans objet : aucune interface ; le parcours de connexion des fronts est livré par les lots 4, 6 et 10.

## Observabilité

- Logs : la suite lit le fichier désigné par `CONFORMANCE_LOG_FILE` (journaux JSON du back sous test, une ligne par événement) pour y chercher un jeton ou une donnée personnelle (AUT-7, PRV-1).
- Métriques : la suite vérifie que les métriques de base sont exposées et désactivables (OBS-1).
- Alertes : sans objet.
- Debug / support : chaque échec de la suite cite l'identifiant d'exigence, la requête envoyée et la réponse reçue sans jeton en clair.

## Déploiement / rollback

- Feature flag : aucun ; fichiers livrés dans le gabarit, utilisés seulement avec `starter_code=true`.
- Migration progressive : version mineure (D11), sans effet sur les projets existants.
- Plan de rollback : revert du commit.
- Vérifications post-déploiement : lancement de la suite contre le serveur factice, puis contre chaque socle back au fil des lots 3, 5 et 8.

## Risques

- Risques connus : un contrat trop riche alourdit les trois socles ; une suite trop laxiste laisse passer une faille que les trois socles partageraient.
- Décisions ouvertes : choix de l'image du fournisseur d'identité de développement et du langage de la suite de conformité (à justifier ici).
- Points à revalider : revue Codex centrée sécurité ; profils de production D5 testés par configuration au lot 11.

## Cross-refs

- `core/starter-engine` : fournit l'arborescence, le `Makefile`, `infra/compose.yaml` et la CI où s'insèrent ces livrables.
- Lots 3, 5 et 8 : chaque socle back doit passer la suite pour être livré.
- Lots 4, 6 et 10 : les fronts génèrent leur client depuis l'OpenAPI.

## Historique / décisions

- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.
- 2026-11-26 — Création en phase spec depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
