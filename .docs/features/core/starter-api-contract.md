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
status: done
type: feature
description: "OpenAPI 3.1 de référence identique pour tous les back, suite de conformité HTTP en boîte noire, émetteur de jetons de test et fournisseur d'identité de développement."
depends_on:
  - core/starter-engine
touches:
  - template/.ai/rules/stack-auth.md.jinja
  - template/apps/api/openapi.yaml
  - template/packages/api-client/openapi.yaml
  - template/infra/conformance/**
  - template/infra/idp/realm-app.json.jinja
  - tests/conformance/**
  - tests/unit/test-starter-api-contract.sh
touches_shared:
  - tests/smoke-test.sh
  - template/starter.mk
  - template/.gitignore
  - template/.github/workflows/app-ci.yml
  - template/docs/starter.md.jinja
  - template/apps/**
  - tests/unit/test-starter-engine.sh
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
  phase: done
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-12-16"
  updated: 2026-12-16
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
- 2026-11-26 — **Emplacement et langage de la suite** (choix du lot 04, sans humain) : la suite est un programme Go unique, `template/infra/conformance/` (rendu dans tout projet avec code de départ, donc lancé par `make check` du projet et par les lots 3, 5 et 8), avec quatre sous-commandes : `lint` (contrat), `issuer` (émetteur de jetons de test), `run` (suite contre une URL), `exec` (lanceur). Le serveur factice et ses témoins vivent seulement dans le gabarit, `tests/conformance/fakeserver/`. Raison : une suite que seul le gabarit possède ne pourrait pas être le critère d'acceptation dans le projet généré (QLT-1) ; Go est la première techno back du cahier, produit un binaire statique, et son repli Docker (image `golang:1.27.4-alpine` figée, compilation croisée pour le poste) respecte le principe 5 (Docker suffit). Écarté : suite seulement dans `tests/conformance/` (hors du projet généré) ; un module séparé `infra/token-issuer/` (deux constructions pour un même outil) ; Node ou Python (pas de signature asymétrique ni de lecteur YAML dans leur bibliothèque standard, et pas plus présents que Go sur un poste back .NET).
- 2026-11-26 — **Linter OpenAPI 3.1** : bibliothèque `pb33f/libopenapi-validator` (schéma officiel OpenAPI 3.1 embarqué) et `libopenapi` (références résolues), plus des règles du contrat écrites dans la suite (version 3.1.x, `operationId` unique, sécurité explicite par opération, rôle nommé, `401`/`403`/`WWW-Authenticate` documentés, erreurs `application/problem+json` et `ErrorCode` énuméré, pagination par curseur bornée, corps sans champ inconnu, route publique hors référence justifiée par `x-public-reason`, inventaire de référence du profil). Dépendances figées par `go.sum` (D13). Écarté : télécharger le schéma officiel à la main ; une image Docker de linter (Redocly, Spectral) en plus de la suite.
- 2026-11-26 — **Droits dans le contrat** : rôles nommés dans les exigences de sécurité (OpenAPI 3.1 autorise des noms de rôle pour tout schéma), lus dans la revendication `roles` du jeton ; le royaume Keycloak de développement publie cette revendication et reçoit `carol`, sans le rôle `user`, pour essayer le refus `403`. Ressource d'autrui : `404` (sans révéler l'existence) ; la suite accepte `403` ou `404`.
- 2026-11-26 — **Session web vérifiable en boîte noire** : cookie `__Host-session` (`HttpOnly`, `Secure`, `SameSite`, `Path=/`), jeton CSRF donné par `GET /auth/session` et renvoyé dans `X-CSRF-Token`, refus `403 csrf_failed`. Pour éprouver ce parcours sans formulaire, l'émetteur de test est aussi un serveur d'autorisation minimal (Authorization Code + PKCE S256, connexion immédiate de l'utilisateur donné par `login_hint`). Écarté : piloter le formulaire de Keycloak (dépend de son HTML, lent, hors boîte noire du back).
- 2026-11-26 — **Interface du back sous test** : le lanceur `exec` passe `PORT`, `OIDC_ISSUER`, `OIDC_AUDIENCE`, `OIDC_CLIENT_ID`, `OIDC_JWKS_URL`, `PUBLIC_BASE_URL`, `WEB_APP_URL`, `CORS_ALLOWED_ORIGINS`, `METRICS_ENABLED`, `METRICS_ADDR` ; le back est prêt quand `GET /readyz` répond `200` et s'arrête sur `SIGTERM`. Les métriques sont servies sur une adresse séparée ; `exec` les vérifie allumées puis éteintes, `run` (contre une URL) les déclare `SKIP`, de même qu'AUT-8. Contrat documenté dans `docs/starter.md` du projet.
- 2026-11-26 — **Documentation dans `docs/starter.md`**, section « Contrat d'API et suite de conformité » (français et anglais), plutôt qu'un nouveau `docs/api-contract.md` : un nouveau fichier du code de départ aurait élargi le manifeste de surface gelé, les protections Copier et les fiches générées. Écarté : le chemin prévu `template/docs/api-contract.md.jinja`.
- 2026-11-26 — **`make check` lint le contrat** (cible `contract`, avant la dérive du client, avec le profil déduit par `starter.mk`) ; l'étape « dérive du contrat » de la CI générée lance aussi `make contract`. Conséquence assumée : un contrat invalide rend `make check` rouge même avec `CONFORMANCE_PROFILE` fourni ; les assertions correspondantes de `tests/unit/test-starter-engine.sh` sont adaptées (la transmission du profil est prouvée par `make conformance`, et `make check` doit être rouge avec `FAIL CTR-1`).
- 2026-11-26 — **Données personnelles injectées (PRV-1)** : les jetons de test portent `email` et `name`, comme ceux de Keycloak ou Supabase, et l'adresse et le nom d'essai sont propres à chaque exécution ; la suite les cherche dans le journal après chaque cas. La règle de `stack-auth.md` « aucune donnée personnelle dans un JWT » vise les jetons que le projet émettrait lui-même ; un back doit supporter ceux d'un fournisseur sans les journaliser.
- 2026-11-26 — **Ronde 1 de Codex : contrôles ajoutés** (17 défauts distincts). L'émetteur de test devient un fournisseur complet pour la session web : jetons de rafraîchissement avec rotation et révocation de la famille sur réutilisation, point de révocation (RFC 7009), jeton d'identité avec `nonce` (et variantes `nonce` absent ou faux), durée de vie courte à la demande, registre des jetons émis (contrôle des journaux) et état des familles consultable. La suite vérifie en plus : chaque réponse contre le schéma de son opération (`libopenapi-validator`), le cycle de vie d'une note par son propriétaire, le rôle sur chaque opération protégée, la clé émetteur + sujet sur trois démarrages, les chemins hors contrat (sonde anonyme) et les routes servies (`ROUTES_FILE`), CSRF sur chaque modification sans effet, rotation et révocation, journal de sécurité, limitation de `/auth/callback` à part, CORS complet, compteur de métriques qui évolue, arrêt propre. Un témoin par contrôle (56 variantes du serveur factice). Écarté : laisser ces points aux lots back (la suite est leur seul critère d'acceptation, elle doit déjà savoir les juger).
- 2026-11-26 — **Ronde 2 de Codex : contrôles ajoutés** (13 défauts distincts). Chaque voie d'entrée est éprouvée séparément (droits et propriété aussi par session web, grâce au paramètre d'essai `test_roles` de l'émetteur) ; jetons privés d'une revendication obligatoire et jetons d'identité fautifs (signature, expiration, émetteur, audience, `none`, `nonce`) ; cache des clés mesuré par le nombre de téléchargements ; événements de sécurité rattachés à la requête qui les cause ; sortie d'erreur et écritures à l'arrêt lues ; CORS par route ; succès CSRF relus ; limites de `PATCH`. Règle ajoutée au contrat : `iss`, `aud`, `sub`, `exp`, `iat` obligatoires. 69 variantes du serveur factice. Écarté : laisser au back le choix de journaliser à l'arrêt ou sur la sortie d'erreur sans contrôle.
- 2026-11-26 — **Ronde 3 de Codex : contrôles ajoutés** (8 défauts distincts) : jetons fautifs essayés sur chaque opération protégée, droits et liste par session web relus avant et après, `state` lié au navigateur, aucune valeur de session ni jeton du fournisseur exposé à la page, contrat validé aussi pendant le dernier passage, arrêt du factice synchronisé. Royaume de développement : rotation imposée (`revokeRefreshToken: true`, `refreshTokenMaxReuse: 0`), comportement de Keycloak 26.8.2 constaté par essai réel (réutilisation refusée, famille révoquée) puis prouvé dans le volet réel du test. 76 variantes du serveur factice.
- 2026-11-26 — **Ronde 4 de Codex : contrôles ajoutés** (7 défauts distincts). **Passage « base injoignable »** : `exec` redémarre le back avec un `DATABASE_URL` sans écoute ; le back doit démarrer, garder `/healthz` à `200`, passer `/readyz` à `503 unavailable` et répondre `problem+json` sans détail interne à une requête qui a besoin de la base (motifs de fuite de pilote ajoutés : `dial tcp`, `connection refused`, `pq:`, `pgx`, `Npgsql`, `psycopg`…). Raison : seul moyen boîte noire et commun aux trois back de provoquer une vraie panne interne, sans point d'injection de fautes dans le code de production. Écarté : un point d'injection de pannes réservé aux essais (surface dangereuse en production). Aussi : rôle autre que `user` refusé (porteur et cookie), session sans rôle éprouvée sur une note de son propre sujet, liste par cookie parcourue sur toutes ses pages, client et adresse de retour vérifiés (l'émetteur n'accepte que le client `app`), sortie illisible après l'arrêt ⇒ échec, sélection `--only` sans faux échec. 84 variantes du serveur factice.
- 2026-11-26 — **Ronde 5 de Codex : contrôles ajoutés** (5 défauts distincts) : `HEAD` et `OPTIONS` comptés dans l'inventaire (admis seulement sur une route du contrat), contrôle du journal de sécurité autonome sous `--only`, demande OpenID Connect exigée (`scope=openid`, aussi par l'émetteur), aucun cookie lisible ne porte la session ou un jeton, refus CORS éprouvé sur des réponses authentifiées (porteur et cookie). 88 variantes du serveur factice.
- 2026-11-26 — **Ronde 6 de Codex : contrôles ajoutés** (5 défauts distincts) : un registre commun à toute l'exécution `exec` garde secrets et données personnelles de chaque passage et lit les jetons des deux émetteurs pour chaque relecture des sorties ; cas autonome `PRV-1 personal-data-flows` (et échec si aucune donnée personnelle n'a été injectée) ; lecture complète de `ROUTES_FILE` exigée ; rôles lus dans la seule revendication `roles` (l'émetteur n'émet `realm_access` que sur demande, pour le témoin) ; `HEAD` anonyme refusé sur chaque `GET` protégé. 91 variantes du serveur factice.
- 2026-11-26 — **Reprise hors option (ronde 8)**, décision du coordinateur (option B). Les deux émetteurs diffèrent aussi par l'audience (`app-api`, `app-api-b`) et le client (`app`, `app-b`), lus par la suite chez l'émetteur (`/test/config`) ; `HEAD` anonyme éprouvé sur une note existante, admis seulement en `401` avec `WWW-Authenticate` ou en `405` quand `HEAD` n'est pas servi ; décodage défensif des réponses, cas protégé contre les paniques, back arrêté dans tous les cas ; validation des réponses autonome sous `--only=CTR-1` ; session close quand le rafraîchissement expire (paramètre d'essai `test_refresh_ttl`) ; durées fixées dans le royaume (jeton d'accès 300 s, session inactive 1800 s, session au plus 36 000 s). 96 variantes du serveur factice.
- 2026-11-26 — **Ronde 9 (reprise hors option)** : `--only` refuse un identifiant inconnu et, sous `run`, AUT-8 et CTR-4 ; sous `exec`, AUT-8 ou CTR-4 sélectionnés font tourner tous les cas ; une exécution qui ne contrôle rien échoue. Les `HEAD` reçoivent les contrôles du `GET` correspondant (jeton fautif, rôle, propriétaire, porteur et session), avec `405` admis seulement quand `HEAD` n'est pas servi. 97 variantes du serveur factice.
- 2026-11-26 — **Ronde 10 (reprise hors option)** : `HEAD` est dit servi s'il figure dans `ROUTES_FILE` ou si un `HEAD` anonyme ne répond pas `405` ; servi, il doit répondre exactement comme son `GET` (`401`, `403`, `403` ou `404` sur la note d'autrui) ; non servi, `405` seulement. Le factice a une variante conforme qui sert `HEAD`. Le format JSON du journal est revérifié après chaque arrêt, passage « base injoignable » compris. 102 variantes du serveur factice.
- 2026-11-26 — **Ronde 11 (reprise hors option)** : entrées de la connexion précisées au contrat et éprouvées dans tous les profils (cas `SEC-1 auth-input-checked`) : `/auth/login` sans paramètre ; `/auth/callback` limité à `code`, `state`, `iss` (RFC 9207, égal à l'émetteur) et `session_state`, bornés. L'émetteur de test ajoute `iss` et `session_state` au retour, comme Keycloak. Raison : refuser tout paramètre inconnu tout en acceptant les métadonnées que les fournisseurs ajoutent réellement. 106 variantes du serveur factice.
- 2026-11-26 — **Ronde 12 (reprise hors option)** : chaque borne de `/auth/callback` a sa preuve propre (code réel de 2049 caractères fourni par l'émetteur de test, état émis ≤ 512 et état prolongé refusé) et tout refus intervient avant l'échange du code (`POST /test/code` de l'émetteur). `Location` documenté sous `302` et exigé par le linter sur toute redirection. Raison : une borne n'est prouvée que si sa seule absence fait échouer la suite. 110 variantes du serveur factice.
- 2026-11-27 — **Ronde 13 (reprise hors option)** : PRV-1 couvre aussi l'analytique : les métriques sont fouillées à la recherche des données personnelles injectées (`PRV-1 metrics-without-personal-data`) ; AUT-7 échoue aussi sur une donnée personnelle du journal (`AUT-7 log-without-personal-data`), y compris en sélection `--only=AUT-7`. Raison : cahier § 6.7 (PRV-1) et § 6.2 (AUT-7). 111 variantes du serveur factice.
- 2026-11-27 — **Ronde 14 (reprise hors option)** : les métriques sont lues jusqu'au bout (au-delà de 4 Mio, échec) et fouillées aussi à la recherche des jetons (`AUT-7 metrics-without-token`). Raison : règle `stack-auth` (« aucun jeton dans […] un outil d'analyse ») et refus de juger une partie de la réponse comme le tout. 113 variantes du serveur factice.
- 2026-11-27 — **Ronde 15 (reprise hors option)** : toute réponse du back est lue jusqu'au bout (au-delà de 1 Mio, échec sous CTR-1) et fouillée, erreurs comprises, à la recherche des jetons, sessions et codes connus (`AUT-6 answers-without-secret`) ; seul le jeton CSRF peut être remis à la page. Raison : un fragment ne prouve rien du tout, et une erreur est aussi lisible par la page qu'un succès. 115 variantes du serveur factice.
- 2026-11-27 — **Ronde 16 (reprise hors option)** : la fouille des réponses couvre tous les passages (dont « métriques désactivées » et « base indisponible »), les en-têtes lisibles par la page (hors cookies `HttpOnly`) et les secrets des démarrages précédents (registre commun, CSRF marqués). Raison : AUT-6 vaut pour toute l'exécution, pas pour le seul passage principal. 118 variantes du serveur factice.
- 2026-11-27 — **Ronde 17 (reprise hors option)** : les recherches portent aussi sur les chaînes JSON décodées ; un jeton CSRF déjà connu comme secret est refusé ; la réponse des métriques désactivées est fouillée ; l'émetteur publie une clé RS384 dont le jeton doit être refusé ; en-têtes de sécurité et CORS sont exigés sur chaque réponse du back. Raison : un contrôle limité à une forme d'écriture, une route ou un passage laisse passer la même fuite ailleurs. 127 variantes du serveur factice.
- 2026-11-27 — **Ronde 18 (reprise hors option)** : un jeton CSRF n'est exempté qu'après relecture de l'émetteur et jamais s'il est aussi un autre secret ; les réponses des sondes de démarrage sont fouillées ; l'origine interdite est essayée sur chaque opération. Raison : même famille que les rondes 15 à 17 (tous les échanges, toutes les formes, tous les passages). 130 variantes du serveur factice.
- 2026-11-27 — **Ronde 19 (reprise hors option)** : les sondes de démarrage ne suivent plus les redirections et leurs réponses sont validées (contrat, format d'erreur, secrets, en-têtes) ; chaque relevé de métriques est fouillé ; l'origine interdite est essayée sur des réponses réussies, par jeton et par cookie. Raison : tout échange avec le back reçoit les mêmes contrôles. 136 variantes du serveur factice.
- 2026-11-27 — **Ronde 20 (reprise hors option)** : le verdict de chaque passage final intègre tout échec enregistré ; les sondes sont validées à part, sans remplacer les échanges de `--only=CTR-1` ; l'origine interdite est essayée sur la création et, en profil `core`, sur la session authentifiée ; la règle `stack-auth` distingue les jetons émis par le projet de ceux du fournisseur (`email`, `name` admis, jamais journalisés). Raison : un échec constaté doit toujours compter, et la règle doit dire la même chose que la décision. 140 variantes du serveur factice.
- 2026-11-27 — **Ronde 21 (reprise hors option)** : toute réponse d'erreur est fouillée à la recherche de détails internes (`SEC-3 errors-without-detail`) ; un jeton signé par l'ancienne clé encore publiée doit rester accepté après rotation ; la sortie d'erreur doit aussi être en JSON. Raison : mêmes contrôles sur toutes les voies, continuité de l'authentification pendant une rotation, journaux structurés sur les deux sorties. 143 variantes du serveur factice.
- 2026-11-27 — **Ronde 22 (reprise hors option)** : toute réponse d'erreur du back, route du contrat ou non, doit suivre le format Problem (`CTR-3 errors-single-format`) ; une ligne de journal `null` est refusée ; `make -C infra/conformance test` fonctionne aussi sans Go local, par Docker. Raison : la règle du format unique vaut pour toutes les erreurs, et chaque commande documentée doit marcher avec les prérequis annoncés. 146 variantes du serveur factice.
- 2026-11-27 — **Ronde 23 (reprise hors option)** : le format d'erreur est vérifié exactement (type de contenu, statut entier, schéma `Problem` hors contrat) ; un refus d'entrée doit n'avoir rien écrit ; l'émetteur peut remettre des jetons d'accès fautifs dans le parcours web, qui ne doivent donner aucun accès. Raison : une preuve doit distinguer le défaut qu'elle vise. 151 variantes du serveur factice.
- 2026-11-27 — **Ronde 24 (reprise hors option)** : chaque type de jeton d'accès fautif est éprouvé dans le parcours web (connexion et rafraîchissement) ; une prérequête CORS doit répondre en 2xx ; la suppression d'un compte rend ses notes illisibles même par identifiant ; `CTR-3` valide le schéma complet de chaque erreur. Limite de connexion du serveur factice portée à 150 par minute pour absorber ces connexions. 157 variantes du serveur factice.
- 2026-11-27 — **Ronde 25 (reprise hors option)** : la réponse des métriques désactivées est fouillée pour les jetons et les données personnelles ; `Access-Control-Allow-Credentials` doit valoir exactement `true`. 160 variantes du serveur factice.
- 2026-11-27 — **Ronde 26 (reprise hors option)** : l'adresse des métriques désactivées est lue sous toute sélection qui contrôle sa confidentialité et fouillée aussi dans ses chaînes JSON décodées ; les méthodes CORS sont comparées exactement. 162 variantes du serveur factice.
- 2026-11-27 — **Ronde 27 (reprise hors option)** : une réponse de l'adresse des métriques impossible à lire jusqu'au bout fait échouer les contrôles de confidentialité sélectionnés, au lieu de passer pour une absence d'écoute. 164 variantes du serveur factice.
- 2026-11-27 — **Ronde 28 (reprise hors option)** : l'adresse des métriques désactivées est lue par le contrôle commun de confidentialité, avec `exec` comme avec `run` ; seule une connexion refusée vaut absence d'écoute ; le défi `WWW-Authenticate` doit avoir exactement le schéma `Bearer`. 167 variantes du serveur factice.
- 2026-11-27 — **Ronde 29 (reprise hors option)** : les relevés de l'adresse des métriques précèdent la dernière recherche dans les journaux ; `HEAD` avec jeton fautif exige aussi exactement le schéma `Bearer`. 170 variantes du serveur factice.
- 2026-11-27 — **Ronde 30 (reprise hors option)** : la suite relit l'émetteur avant d'écrire un échec et masque les secrets de tous les passages, y compris sous forme échappée ; la structure du journal est revérifiée après les derniers relevés. 172 variantes du serveur factice.
- 2026-11-27 — **Ronde 31 (reprise hors option)** : un détail d'échec n'est pas écrit si l'émetteur ne peut pas être relu pour le masquer ; les diagnostics du lanceur sont masqués avec tous les secrets connus de l'exécution. 174 variantes du serveur factice.
- 2026-11-27 — **Ronde 32 (reprise hors option)** : la session posée par le back est un secret dès sa première réponse ; un émetteur illisible fait échouer les recherches de jetons au lieu de les laisser passer. 176 variantes du serveur factice.
- 2026-11-27 — **Livraison sur la ronde 32 (demande du mainteneur, écart à la règle d'arrêt, lot 04 seulement)** : le lot est livré sur la ronde 32 de Codex quel que soit son résultat ; les constats encore ouverts sont listés, avec la gravité donnée par Codex, dans la description de la PR (« À corriger avant fusion ») et dans le worklog (section « Ronde 32 »). Rien n'est corrigé après cette revue : la preuve porte sur le delta exact revu.
- 2026-11-27 — **Règle d'arrêt de la boucle Codex (demande du mainteneur, écart au § 11 du cahier)** : le lot est livré dès qu'une même ronde, sur le même delta, rend une revue adverse sans constat bloquant ni majeur ouvert et une revue de complétude sans manque majeur ; la gravité est celle de Codex, jamais reclassée ; les mineurs restants vont dans la description de la PR et sous « À vérifier avant fusion ». Raison : depuis la ronde 19, chaque ronde de complétude trouvait 2 ou 3 nouveaux manques, de plus en plus à la marge. Inscrite au § 11.2 du cahier dans cette branche.
- 2026-12-10 — **Recherche incrémentale dans les journaux et file glissante des variantes** (lot 1 du cadrage `.docs/frames/2026-12-10-allegement-suite-complete.md`, option « cause d'abord » validée par le mainteneur) : après chaque contrôle, `scanLogs` relit toujours les deux sorties du back en entier, mais ne cherche une valeur déjà cherchée que dans les lignes écrites depuis la lecture précédente (dernière ligne incomplète comprise) et leurs chaînes JSON décodées ; une valeur nouvellement apprise est cherchée dans tout le texte ; une sortie dont les lignes déjà lues ont changé (remplacée, tronquée, supprimée puis réécrite) est refouillée en entier ; une valeur vide ou contenant un saut de ligne garde la recherche complète d'origine. Raison : la recherche complète répétée coûtait un temps qui croît comme le carré du nombre de contrôles (34 s de calcul par exécution sur le serveur conforme) ; la ligne est une unité sûre, car une valeur sans saut de ligne n'est jamais trouvée à cheval sur deux lignes du texte fouillé, en clair comme sans tenir compte de la casse. Mêmes constats qu'avant, prouvés par sept tests Go (dont une comparaison aléatoire à la recherche complète d'origine, copiée mot pour mot, et le cas d'un document JSON à clé écrite deux fois) et par la comparaison des lignes `PASS`/`FAIL` avant et après sur le serveur conforme et les 176 variantes. Dans le test du gabarit, les variantes partent en file glissante (`xargs -P`, défaut 32, réglable par `AIC_STARTER_WITNESS_JOBS`) au lieu de lots de dix, les 20 exécutions du serveur conforme et des profils partent ensemble, et le test échoue si le nombre de variantes jouées diffère du nombre déclaré ou passe sous 176. Mesures (poste du mainteneur, chargé par d'autres sessions) : une exécution sur le serveur conforme passe de 42,96 s réelles et 22,60 s de calcul à 25,32 s et 3,01 s (171 contrôles verts) ; test du gabarit seul de 1 539 s à 331-356 s (sept passages verts) ; suite complète de 1 573 s à 605-639 s (trois suites vertes de 143 tests), désormais bornée par `test-starter-engine` (500-534 s). `scanAnswers` et la fouille des métriques ne sont pas modifiées : 0,25 s et moins de 0,9 s de calcul par exécution au profil. Écarté : mémoriser des résultats entre exécutions, limiter une variante à `--only`, raccourcir les attentes fixes de jetons.
- 2026-12-19 — **Nettoyage protégé d'un second ordre d'arrêt** : une suite interrompue par `check-baseline-regression.sh` reçoit deux fois SIGTERM ; le second coupait `docker compose down` et laissait le projet du rendu sur le poste. `cleanup` ignore désormais INT, TERM et HUP pendant qu'il range. Le délai accordé au nettoyage relève de `quality/gate-rapide`.
- 2026-12-10 — **Le test retire ce qu'il a créé dans Docker, et le prouve** : le projet Compose du rendu (conteneur PostgreSQL de `make check`, fournisseur d'identité du volet réel, réseau, volume) et les trois volumes de cache Node créés hors Compose sont retirés en fin de test comme sur échec ; le test échoue s'il reste un conteneur, un réseau ou un volume du projet rendu. Raison : le nettoyage ne visait que le volet réel, chaque passage laissait un projet, et 25 projets accumulés ont saturé les plages d'adresses de Docker le 2026-12-10. Même lot : un code de sortie absent n'est plus pris pour l'échec attendu (`rc_failed`), et l'échange PKCE du volet réel passe par `localhost`, nom sous lequel le fournisseur d'identité publie ses adresses depuis `0234c55e` (le volet réel échouait depuis, sans être joué).
- 2026-11-26 — **Ralentissement progressif hors de ce lot** (réfutation de R7-5) : le cahier n'exige pour AUT-7 que « Limitation de débit sur les endpoints sensibles ; journal de sécurité sans jeton ni donnée personnelle », prouvés par « Test de déclenchement + test qui cherche un jeton dans les journaux » (§ 6.2), et la fiche reprend ces termes ; la quality gate « Back » de `stack-auth.md` ne liste que « Limitation de débit déclenchée sur la connexion ». Le ralentissement progressif reste une obligation de `stack-auth.md` pour les socles back (lots 3, 5, 8), sans contrôle commun dans la suite. Écarté : imposer une politique de ralentissement commune non demandée.
- 2026-11-26 — **Inventaire réel des routes par `ROUTES_FILE`** : le back écrit au démarrage les routes qu'il sert ; `exec` les compare au contrat (servie hors contrat ⇒ AUT-2, contrat non servi ⇒ CTR-2), et une sonde anonyme de chemins courants (`/debug`, `/admin`, `/swagger`, `/metrics`…) complète en boîte noire. Raison : une suite HTTP ne peut pas découvrir seule une route oubliée dans le contrat. Écarté : la sonde seule (ne voit que les chemins devinés).
- 2026-11-26 — **Royaume de développement en correspondance exacte** : redirections `http://localhost:8000/auth/callback` (API), `http://127.0.0.1:8000/auth/callback`, `http://localhost:3000/auth/callback`, `http://localhost:8081/auth/callback`, sans joker (`stack-auth.md`) ; un échange Authorization Code + PKCE réel contre Keycloak est prouvé en volet réel (audience `app-api`, revendication `roles`).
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
- Back sous test (lanceur `exec`, critère d'acceptation des lots 3, 5 et 8) : variables `PORT`, `OIDC_ISSUER`, `OIDC_AUDIENCE`, `OIDC_CLIENT_ID`, `OIDC_JWKS_URL`, `PUBLIC_BASE_URL`, `WEB_APP_URL`, `CORS_ALLOWED_ORIGINS`, `METRICS_ENABLED`, `METRICS_ADDR`, `ROUTES_FILE` ; prêt quand `GET /readyz` répond `200` ; sortie en code 0 dans les dix secondes après `SIGTERM` ; données persistantes entre redémarrages ; une ligne JSON par route servie dans `ROUTES_FILE` ; journal de sécurité (`event` : `auth.login.succeeded`, `auth.login.failed`, `auth.token.refreshed`, `auth.session.revoked`, `auth.access.denied`, avec `request_id`) ; compteur `http_requests_total` sur `METRICS_ADDR` ; jeton d'identité vérifié (`nonce` compris), rotation du jeton de rafraîchissement, révocation chez le fournisseur à la déconnexion. Décrit dans `docs/starter.md` du projet.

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

- Risques connus : un contrat trop riche alourdit les trois socles ; une suite trop laxiste laisse passer une faille que les trois socles partageraient (parade : un témoin par contrôle, 176 variantes défectueuses du serveur factice et 17 témoins du linter).
- Décisions ouvertes : aucune ; l'image du fournisseur d'identité (Keycloak 26.8.2, lot 1) et le langage de la suite (Go) sont tranchés dans « Décisions ».
- Points à revalider : revue Codex centrée sécurité ; profils de production D5 testés par configuration au lot 11.

## Suites possibles

- Constats encore ouverts à la ronde 32 de Codex (livraison sur cette ronde décidée par le mainteneur) : listés avec leur gravité dans le worklog, section « Ronde 32 », et dans la description de la PR, à corriger avant fusion.
- Diagnostics du lanceur : les erreurs de démarrage pourraient renvoyer un code de motif plutôt qu'un extrait de la sortie d'erreur, ce qui supprimerait tout risque de recopie.

## Cross-refs

- `core/starter-engine` : fournit l'arborescence, le `Makefile`, `infra/compose.yaml` et la CI où s'insèrent ces livrables.
- Lots 3, 5 et 8 : chaque socle back doit passer la suite pour être livré.
- Lots 4, 6 et 10 : les fronts génèrent leur client depuis l'OpenAPI.

## Historique / décisions

- 2026-12-10 — Allègement du test (lot 1 de `.docs/frames/2026-12-10-allegement-suite-complete.md`) : recherche incrémentale dans les journaux de la suite de conformité, file glissante des variantes et compte des variantes vérifié ; mêmes constats, test seul de 1 539 s à 331-356 s, suite complète de 1 573 s à 605-639 s ; restes Docker retirés et vérifiés, volet réel réparé (voir § Décisions et le journal de travail).
- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.
- 2026-11-26 — Implémentation du lot 04 du chantier (aic-dev, option de chantier autonome) : contrat de référence, suite `infra/conformance`, serveur factice et témoins ; preuve `tests/unit/test-starter-api-contract.sh`.
- 2026-11-26 — Création en phase spec depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- 2026-12-19 — Test `tests/unit/test-starter-api-contract.sh` : une ligne de déclaration ajoutée en tête (modules du registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
- 2026-12-20 — Test `tests/unit/test-starter-api-contract.sh` : déclaration étendue au module `cadre-agents` (registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
