# Worklog — core/starter-api-contract

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Contrat OpenAPI de référence et suite de conformité
- Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`
- Phase : spec ; rien d'implémenté.

## 2026-11-26 — Revue Codex des fiches, ronde 0 : constats corrigés
- Constat 1 (blocker) : entrée explicite `CONFORMANCE_LOG_FILE` (journaux JSON, une ligne par événement, fichier créé neuf avant la suite, lu à la fin de chaque cas) ajoutée aux invariants, au comportement (AUT-7, PRV-1), aux contrats, à l'observabilité et à la validation.
- Témoin ajouté : serveur factice avec journal sain (vert), puis jeton volontairement journalisé (rouge) ; témoin PRV-1 avec une adresse e-mail journalisée.
- La suite reste en boîte noire HTTP (D7).

## 2026-11-26 — Revue Codex des fiches, ronde 1 : constats corrigés
- Constat 2 : décision du coordinateur inscrite : profils de conformité `full` et `core` via `CONFORMANCE_PROFILE`, `remove-example` bascule à `core` dans `.env.example` ; contrat, post-condition et validation mis à jour.

## 2026-11-26 — Revue Codex des fiches, ronde 2 : constats corrigés
- N1 : profil de conformité déduit de `apps/api/openapi.yaml` par `make check` (valeur explicite prioritaire) ; `remove-example` n'écrit plus de profil ; décision, post-condition et validation (témoin `CONFORMANCE_PROFILE=full`) mises à jour.

## 2026-11-26 — Revue Codex des fiches, ronde 5 : constat corrigé

- Décision des profils : la régénération du client par `make remove-example` est conditionnée à sa présence, comme dans les fiches back.

## 2026-11-26 — aic-dev (chantier autonome, lot 04) : plan

- Branche `aic/core-socles-techniques-04`, BASE_SHA = 3aa5103f (tête du lot 03, `origin/aic/core-socles-techniques-03`). Base de non-régression : `origin/aic/core-socles-techniques-03`. Sonde : `reviewer=codex:gpt-6-astra:high crossed=yes` (Claude refusé : session OAuth expirée).
- conventions= `template/.ai/rules/stack-auth.md.jinja`, `template/.ai/rules/tech-go.md.jinja` (la suite est un outil Go : gofmt, go vet, bibliothèque standard, dépendances minimales justifiées), `.docs/features/core/starter-engine.md` (arborescence D3, `starter.mk`, profil `core`/`full`).
- Surfaces, dans l'ordre :
  1. Tests d'abord : `tests/unit/test-starter-api-contract.sh` (rouge constaté avant le code).
  2. Contrat `template/apps/api/openapi.yaml` (OpenAPI 3.1 : 13 routes, schémas, `Problem` RFC 9457, codes d'erreur énumérés, pagination par curseur, droits par rôles dans `security`) et son instantané `template/packages/api-client/openapi.yaml`.
  3. Module Go unique `template/infra/conformance/` (rendu dans tout projet avec code de départ) : sous-commandes `lint` (schéma officiel OpenAPI 3.1 + règles du contrat et inventaire de référence par profil), `issuer` (émetteur de jetons de test, deux émetteurs `a` ES256 et `b` RS256, mini-serveur d'autorisation PKCE pour le parcours web), `run` (suite contre une URL), `exec` (lanceur : démarre le back sous test avec chaque émetteur, journal redirigé vers `CONFORMANCE_LOG_FILE`, compare les verdicts : AUT-8). Tests unitaires Go de chaque type de jeton.
  4. Serveur factice de test `tests/conformance/fakeserver/` (gabarit seulement) : version conforme, variante sans notes, et une variante défectueuse par contrôle (témoins).
  5. `template/starter.mk` (cible `contract` = lint du contrat puis dérive du client), `.gitignore` (binaire), `app-ci.yml` (étape contrat), `infra/idp/realm-app.json` (revendication `roles`, utilisatrice sans rôle), docs `template/docs/api-contract.md.jinja` et `docs/starter.md.jinja`, `stack-auth.md.jinja` (renvoi à la preuve).
  6. Adaptation de `tests/unit/test-starter-engine.sh` : le contrat par défaut porte maintenant `/v1/notes` (profil `full`) et `make check` lint le contrat.
- Contrats traversants : interface du back sous test (variables passées par le lanceur : `PORT`, `OIDC_ISSUER`, `OIDC_AUDIENCE`, `OIDC_CLIENT_ID`, `OIDC_JWKS_URL`, `PUBLIC_BASE_URL`, `WEB_APP_URL`, `CORS_ALLOWED_ORIGINS`, `METRICS_ENABLED`, `METRICS_ADDR`), documentée dans `docs/api-contract.md` du projet ; elle s'impose aux lots 3, 5 et 8.
- Checks : `go vet`, `gofmt -l`, `go test` du module ; test du gabarit ; `make check` sur un rendu neuf ; suite complète ; quality gate ; non-régression contre la base.

| Comportement / validation | Test |
|---|---|
| CTR-1 lint + inventaire | `test-starter-api-contract.sh` § CTR-1 (`conformance lint`, témoins) |
| CTR-2 routes par profil | § CTR-2 (`lint --profile`, contrat sans notes vert en `core`, rouge en `full`) |
| CTR-3 curseur, tri, erreurs | § suite contre serveur factice, témoins `bad-cursor`, `unstable-sort`, `plain-errors` |
| CTR-4 suite contre une URL | § CTR-4 (`run` et `exec`, conforme vert, chaque défaut rouge) |
| AUT-1 à AUT-8, SEC-1/3/4, OBS-1, PRV-1 | § témoins du serveur factice, un défaut par contrôle |
| Profils | § Profils (factice sans notes : `core` vert, `full` rouge ; complet : `full` vert) |
| Émetteur de jetons | `go test` (`issuer_test.go`) : chaque type de jeton |
| Fournisseur d'identité de dev | § IdP (royaume validé hors ligne ; démarrage réel avec `AIC_STARTER_LIVE=1` ou `AIC_STARTER_REQUIRE_TOOLS=1`) |

## 2026-11-26 — aic-dev : implémentation et table de traçabilité

- Rouge constaté avant le code (`derived-tests-red.txt` hors dépôt) : `test-starter-api-contract` « suite de conformité absente du rendu : infra/conformance ».
- Vert après implémentation : `bash tests/unit/test-starter-api-contract.sh`, et `AIC_STARTER_LIVE=1` (Keycloak démarré sur le rendu, construction de la suite sans Go local dans `golang:1.27.4-alpine`).
- Défauts trouvés en route et corrigés avant revue : interblocage du verrou de la suite (`record` appelait `redact` sous le même verrou) ; un témoin du linter mal choisi (OpenAPI 3.1 rend `responses` facultatif : le témoin « schéma » porte désormais sur `info.version`).
- `tests/unit/test-starter-engine.sh` adapté : fichiers de `infra/conformance` dans la liste du code de départ, binaire `infra/conformance/bin` ignoré, contrat par défaut en profil `full`, profil `core` prouvé sur le contrat sans notes, `make check` rouge (`FAIL CTR-1`) sur un contrat invalide même avec un profil fourni (la transmission du profil est prouvée par `make conformance`) ; contrôle « aucun profil écrit dans la configuration » restreint hors du code de la suite, plus une garde qui refuse toute affectation de `CONFORMANCE_PROFILE` dans `infra/conformance` ; heuristique « nom = valeur » du détecteur de secrets limitée aux fichiers qui ne sont pas du Go (les motifs stricts et gitleaks parcourent toujours le code de la suite). Vert : `bash tests/unit/test-starter-engine.sh` (matrice des 15 entrées ≈ 81 s, contre ≈ 30 s avant : chaque `make check` construit et lance le linter du contrat).
- Mesures de performance (référence consignée, poste du mainteneur) : suite complète contre le serveur factice ≈ 0,1 à 0,5 s par émetteur ; démarrage du factice jusqu'à `/readyz` ≈ 0,05 s ; `exec` complet (deux émetteurs et métriques éteintes) ≈ 1 s ; test du gabarit ≈ 40 s hors volet réel.

| Exigence | Preuve (`fichier::volet`) |
|---|---|
| CTR-1 | `test-starter-api-contract.sh::CTR-1 / CTR-2` (linter vert sur le contrat ; témoins version, schéma, référence absente, sécurité héritée, `401` manquant) ; `make check` du rendu lint le contrat, témoin `openapi: 3.0.3` ; cas `CTR-1 contract-lint` de la suite |
| CTR-2 | `::CTR-1 / CTR-2` (témoins route manquante, droit changé, route `/auth/session` absente ; contrat sans notes vert en `core`, rouge en `full`) ; cas `CTR-2 reference-routes-served` ; `::Profils` |
| CTR-3 | témoins du linter (erreur non `problem+json`, `ErrorCode` ouvert, liste sans curseur, sans réponse d'erreur par défaut) ; témoins serveur `cursor-unchecked`, `sort-unstable`, `limit-unbounded`, `errors-plain`, `error-code-unknown` |
| CTR-4 | `::CTR-4` (`exec` vert sur le conforme, `run` contre une URL vert) ; `::Témoins` (36 variantes rouges) |
| AUT-1 | cas `token-*` (absent, mal formé, expiré, pas encore valide, mal signé, clé inconnue, mauvais émetteur, mauvaise audience, `none`, HS256 avec la clé publique, RS384 hors liste — ronde 17, témoin `rs384-accepted`) et `key-rotation`, vérifiés pour les deux émetteurs ; témoins `expired-accepted`, `nbf-ignored`, `signature-ignored`, `issuer-ignored`, `audience-ignored`, `alg-none-accepted`, `hs256-accepted`, `jwks-cached-forever`, `www-authenticate-missing` |
| AUT-2 | cas `anonymous-inventory` (toutes les opérations du contrat en anonyme) ; témoin `notes-public` ; règle du linter `public` + témoin `public-extra` |
| AUT-3 | cas `role-required`, `other-user-isolated`, `other-user-notes-refused` ; témoins `role-ignored`, `owner-ignored` |
| AUT-4 | cas `registered-at-first-request`, `account-deleted` ; témoins `not-registered`, `account-kept` |
| AUT-6 | cas `session-cookie-not-readable`, `csrf-required`, `state-checked`, `logout-revokes`, `answers-without-secret` et ses variantes `-last-pass`, `-database-down` (rondes 15 et 16 : toute réponse, erreurs, pannes et en-têtes compris, secrets de tous les passages ; témoins `csrf-detail-session`, `header-session`, `stale-session-in-error`, `db-down-token-detail`) ; témoins `cookie-readable`, `cookie-not-secure`, `csrf-ignored`, `state-unchecked`, `logout-not-revoking` |
| AUT-7 | cas `rate-limited`, `log-without-token`, `log-without-personal-data` (journal lu après chaque cas), `metrics-without-token` (ronde 14) ; témoins `rate-limit-absent`, `token-logged`, `pii-logged` sous `--only=AUT-7` (ronde 13), `metrics-token` ; journal absent ou variable non posée ⇒ rouge (`::CTR-4`) |
| AUT-8 | `exec` compare les deux passes (émetteur `a` ES256, `b` RS256) ; témoin `issuer-pinned` |
| PRV-1 | cas `log-without-personal-data`, `metrics-without-personal-data` (ronde 13) ; témoins `pii-logged`, `metrics-pii`, `metrics-oversized-pii` (ronde 14) ; champs de `/v1/me` limités au contrat (cas AUT-4) |
| SEC-1 | cas `unknown-field-refused`, `invalid-input-refused`, `body-size-bounded`, `media-type-checked`, `auth-input-checked` (rondes 11 et 12 : une borne par témoin, refus avant l'échange du code) ; témoins `unknown-fields-accepted`, `body-unbounded` ; règle du linter `body` + témoin `open-body` |
| SEC-3 | cas `no-internal-detail` et contrôle de chaque corps d'erreur (texte brut et chaînes décodées, ronde 17) ; témoins `errors-leak`, `errors-leak-escaped` |
| SEC-4 | cas `security-headers`, `cors-allow-list`, `headers-on-every-answer` (ronde 17 : chaque réponse de chaque passage ; CORS sur chaque réponse de l'API à l'origine autorisée) ; témoins `headers-missing`, `cors-wildcard`, `notes-headers-missing`, `notes-cors-missing` |
| OBS-1 | cas `health`, `request-id`, `structured-logs`, `metrics` et `metrics-disabled` ; témoins `request-id-dropped`, `logs-not-json`, `metrics-always-on` |
| Profils | `::Profils` (factice sans notes : `core` vert, `full` rouge avec `FAIL CTR-2` ; complet : `full` vert) |
| Émetteur de jetons | `infra/conformance/issuer_test.go::TestMint` (chaque type, ES256 et RS256), `TestRotation`, `TestAuthorizationCodePKCE`, `TestMintRolesAndPersonalData` ; contrôlé par `::Émetteur` |
| Fournisseur d'identité de développement | `::Fournisseur d'identité` (royaume : rôles, `carol`, revendication `roles`, valeurs `dev-only-`) ; `AIC_STARTER_LIVE=1` : conteneur démarré, découverte, PKCE S256, JWKS, utilisateurs |

## 2026-11-26 — aic-dev : ronde 1 (Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:ddc4504f…`) : `VERDICT: blocked`, 6 constats, intégrité intacte. Revue de complétude : `COMPLETUDE: 15 manques`. Défauts distincts ouverts : 17 (`aic.sh dev round --verdict=blocked --open=17` → `continue`).
- R1-1 (bloquant, adverse 1 / complétude 11) : jetons du parcours web (accès, identité) invisibles au contrôle des journaux.
- R1-2 (majeur, adverse 2 / complétude 3) : modification et suppression d'une note par son propriétaire jamais prouvées.
- R1-3 (majeur, adverse 3) : le linter réunit les rôles de toutes les alternatives de sécurité.
- R1-4 (majeur, adverse 4 / complétude 10) : limitation de débit de `/auth/callback` non éprouvée séparément.
- R1-5 (majeur, adverse 5 / complétude 14) : CORS sans contrôle des méthodes, en-têtes autorisés et réponse réelle.
- R1-6 (majeur, adverse 6) : un arrêt forcé du back (SIGTERM ignoré) garde un verdict positif.
- R1-7 (majeur, complétude 1) : royaume avec redirections à joker, sans l'adresse de retour de l'API ; aucun échange Authorization Code + PKCE réel prouvé.
- R1-8 (majeur, complétude 2) : réponses HTTP non validées contre les schémas du contrat.
- R1-9 (majeur, complétude 4) : une route servie mais absente du contrat reste invisible.
- R1-10 (majeur, complétude 5) : rôle manquant testé sur trois opérations seulement.
- R1-11 (majeur, complétude 6) : clé émetteur + sujet non prouvée (sujets différents d'un émetteur à l'autre).
- R1-12 (majeur, complétude 7) : `nonce` du jeton d'identité non vérifié, factice compris.
- R1-13 (majeur, complétude 8) : ni jeton de rafraîchissement, ni rotation, ni révocation éprouvables.
- R1-14 (majeur, complétude 9) : CSRF non éprouvé sur la modification et la suppression d'une note, ni l'absence d'effet d'une création refusée.
- R1-15 (majeur, complétude 12) : présence d'un journal de sécurité non prouvée.
- R1-16 (majeur, complétude 13) : validation des entrées incomplète (modification, `null`, corps suivi d'un suffixe), factice compris.
- R1-17 (majeur, complétude 15) : métriques acceptées sans échantillon ni évolution.
- Corrections (chacune prouvée par un témoin du serveur factice, rouge sous l'exigence visée, dans `test-starter-api-contract.sh::Témoins`, 56 variantes) :
  - R1-1 : l'émetteur tient le registre de tout ce qu'il remet (jetons d'accès, d'identité, de rafraîchissement, codes ; `GET /test/issued`), relu avant chaque lecture du journal. Témoin `callback-token-logged`.
  - R1-2 : cas `CTR-2 notes-lifecycle` (création avec `Location`, lecture, deux modifications relues, suppression, absence relue). Témoins `owner-change-lost`, `owner-delete-ignored`.
  - R1-3 : le linter exige le rôle dans chaque alternative de sécurité. Témoin du linter `role-one-way`.
  - R1-4 : cas `AUT-7 rate-limited-callback` puis `rate-limited-login`, séparés ; limiteurs distincts dans le factice. Témoin `callback-rate-limit-absent`.
  - R1-5 : CORS : prérequêtes `GET`, `POST`, `PATCH`, `DELETE` avec `Authorization`, `Content-Type`, `X-CSRF-Token`, méthodes et en-têtes accordés, réponse réelle avec `Vary: Origin`. Témoin `cors-headers-missing`.
  - R1-6 : `exec` exige un code 0 dans les dix secondes après `SIGTERM` pour chaque démarrage (`CTR-4 clean-stop`). Témoin `sigterm-ignored`.
  - R1-7 : redirections exactes dans le royaume (dont `http://localhost:8000/auth/callback`) ; volet réel : échange Authorization Code + PKCE contre Keycloak (formulaire de connexion), audience et rôles vérifiés pour alice et carol.
  - R1-8 : chaque réponse d'une opération du contrat validée par `libopenapi-validator` (statut, type, schéma, formats) ; cas final `CTR-1 responses-match-contract`. Témoin `response-schema` (`updatedAt` absent).
  - R1-9 : interface `ROUTES_FILE` (une ligne JSON par route servie) comparée au contrat (`AUT-2 served-routes-declared`, `CTR-2 contract-routes-served`) et sonde anonyme de chemins courants (`AUT-2 undeclared-paths-closed`). Témoins `undeclared-route`, `debug-endpoint`.
  - R1-10 : cas `AUT-3 role-required-everywhere` sur chaque opération protégée du contrat, même sujet sans le rôle, sans effet vérifié. Témoin `role-partial`.
  - R1-11 : sujet partagé entre les passes : émetteur `a`, puis `b`, puis `a` après redémarrage (`AUT-4 identity-key-issuer-subject`, `identity-key-after-restart`) ; le factice garde ses données dans un fichier d'état (comme une base). Témoin `subject-only-key`.
  - R1-12 : cas `AUT-6 nonce-checked` (`nonce` absent et faux) ; le factice vérifie le jeton d'identité. Témoin `nonce-unchecked`.
  - R1-13 : rafraîchissement, rotation, réutilisation et révocation dans l'émetteur (`TestRefreshRotationReuseAndRevocation`) ; cas `AUT-6 refresh-rotated` (jetons de deux secondes, deux rafraîchissements, aucune réutilisation) et révocation chez le fournisseur dans `logout-revokes`. Témoins `refresh-reused`, `refresh-absent`, `logout-no-revoke`.
  - R1-14 : CSRF sur `DELETE /v1/me`, `POST /auth/logout`, `POST`, `PATCH`, `DELETE` de notes, jeton absent puis faux, état relu identique. Témoin `csrf-notes-partial`.
  - R1-15 : cas `AUT-7 security-events-logged` (cinq événements nommés, avec `request_id`). Témoin `security-events-missing`.
  - R1-16 : cas `SEC-1 invalid-change-refused` (PATCH : vide, `null`, longueurs, type, champ inconnu, second objet JSON) et compléments à la création (`null`, corps de 10 001 caractères, suffixe après l'objet, aucune note créée) ; factice corrigé. Témoins `json-trailing-accepted`, `null-accepted`.
  - R1-17 : métriques : compteur `http_requests_total` typé et échantillonné, qui augmente d'au moins cinq après cinq requêtes. Témoin `metrics-frozen`.
- Rejoué : `AIC_STARTER_LIVE=1 bash tests/unit/test-starter-api-contract.sh` vert ; suite complète contre le factice conforme ≈ 6 s par émetteur (deux rafraîchissements attendus de 2,5 s chacun).

## 2026-11-26 — aic-dev : ronde 2 (Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:9da7c0fb…`) : `VERDICT: blocked` ; les six constats de la ronde 1 sont levés ; 5 nouveaux constats ; intégrité intacte. Complétude : `COMPLETUDE: 10 manques` (11 des 15 manques de la ronde 1 levés, 4 partiellement). Défauts distincts ouverts : 13, contre 17 (`aic.sh dev round --verdict=blocked --open=13` → `continue`).
- R2-1 (bloquant, adverse N1) : un jeton écrit dans le journal à l'arrêt du back, ou pendant le dernier passage, échappe au verdict.
- R2-2 (majeur, adverse N2 / complétude 8) : rôle et propriété jamais éprouvés avec une session web (cookie).
- R2-3 (majeur, adverse N3) : CORS exige `PATCH` sur `/v1/me`, qui ne le propose pas.
- R2-4 (majeur, adverse N4 / complétude 1) : réponses de `/auth/callback` (URL absolue) hors de la validation OpenAPI.
- R2-5 (majeur, adverse N5) : métriques lues en une seule lecture du corps.
- R2-6 (majeur, complétude 2) : succès avec jeton CSRF correct non prouvé pour `PATCH` et `DELETE` d'une note et `DELETE /v1/me`.
- R2-7 (majeur, complétude 3) : événements de sécurité non rattachés aux requêtes qui doivent les produire.
- R2-8 (majeur, complétude 4) : limites de `PATCH` (corps de plus de 10 000 caractères, plus de 64 Kio, type de contenu) non éprouvées.
- R2-9 (majeur, complétude 5) : jetons privés d'une revendication obligatoire (`iss`, `aud`, `sub`, `exp`, `iat`) jamais essayés.
- R2-10 (majeur, complétude 6) : jeton d'identité : signature, expiration, émetteur, audience non éprouvés (seul le `nonce` l'est).
- R2-11 (majeur, complétude 7) : mise en cache des clés publiques non prouvée.
- R2-12 (majeur, complétude 9) : une création faite malgré un refus `403` reste invisible.
- R2-13 (majeur, complétude 10) : sortie d'erreur du back non lue par le contrôle des secrets.
- Corrections (témoins ajoutés au serveur factice, 69 variantes au total, chacune rouge sous l'exigence visée) :
  - R2-1 et R2-13 : `exec` relit, après chaque arrêt et après le dernier passage, la sortie standard et la sortie d'erreur du back avec tous les secrets connus ; une fuite fait échouer le verdict. Témoins `shutdown-token-logged`, `stderr-token-logged`.
  - R2-2 : cas `AUT-3 web-session-rights` : session web sans le rôle (paramètre d'essai `test_roles=` de l'émetteur), jeton CSRF valide, refus `403 forbidden` sur chaque opération protégée ; note d'un autre utilisateur refusée par cookie, note intacte. Témoins `role-ignored-for-cookie`, `owner-ignored-for-cookie`.
  - R2-3 : une prérequête CORS par opération du contrat, sur sa propre route (méthode exigée sauf `GET`, `HEAD`, `POST`). Témoin `cors-methods-missing`.
  - R2-4 : la suite valide aussi les réponses demandées par URL absolue du back (retour de connexion compris). Témoin `callback-schema` (`303` non documenté).
  - R2-5 : métriques lues jusqu'à la fin du corps ; le factice conforme les envoie désormais en deux fragments.
  - R2-6 : avec le bon jeton CSRF, `PATCH` et `DELETE` d'une note et `DELETE /v1/me` réussissent et leur effet est relu. Témoin `csrf-blocks-valid`.
  - R2-7 : chaque événement de sécurité attendu est rattaché à la requête qui le cause (`X-Request-Id` connu, `request_id` identique dans l'événement). Témoin `security-events-unbound`.
  - R2-8 : limites de `PATCH` (10 001 caractères, plus de 64 Kio, `text/plain`), note intacte. Témoin `patch-unvalidated`.
  - R2-9 : cinq jetons bien signés privés de `iss`, `aud`, `sub`, `exp` ou `iat` (`TestMint`, cas `AUT-1 token-no-*`) ; règle ajoutée au contrat. Témoin `claims-optional`.
  - R2-10 : cas `AUT-6 id-token-checked` : jeton d'identité sans `nonce`, `nonce` faux, mal signé, expiré, autre émetteur, autre audience, `none`. Témoin `id-token-unverified`.
  - R2-11 : cas `AUT-1 keys-cached` (cinq jetons d'une clé connue : aucun téléchargement) et `key-rotation` (nouvelle clé : téléchargement). Témoin `jwks-no-cache`.
  - R2-12 : la liste des notes est comparée avant et après les tentatives sans rôle. Témoin `forbidden-but-created`.

## 2026-11-26 — aic-dev : ronde 3 (Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:2bd9b165…`) : `VERDICT: go avec réserves` ; les onze constats précédents levés ; 3 nouveaux constats majeurs ; intégrité intacte. Complétude : `COMPLETUDE: 5 manques` (9 des 10 manques de la ronde 2 levés). Défauts distincts ouverts : 8, contre 13 (`aic.sh dev round --verdict=blocked --open=8` → `continue`).
- R3-1 (adverse N1) : la liste des notes par session web n'est pas contrôlée contre la fuite des notes d'autrui.
- R3-2 (adverse N2) : le témoin de fuite à l'arrêt peut quitter avant d'écrire (attente de la fin de l'arrêt dans le factice).
- R3-3 (adverse N3) : les violations du contrat pendant le dernier passage (métriques éteintes) ne comptent pas.
- R3-4 (complétude 1) : une mutation refusée par cookie sans rôle n'est pas contrôlée sans effet.
- R3-5 (complétude 2) : les jetons fautifs ne sont essayés que sur `GET /v1/me`.
- R3-6 (complétude 3) : rien n'interdit que `csrfToken` ou une réponse lisible par le navigateur expose la valeur du cookie de session ou un jeton du fournisseur.
- R3-7 (complétude 4) : `state` non prouvé lié au navigateur qui a commencé la connexion.
- R3-8 (complétude 5) : politique de rafraîchissement (rotation, réutilisation, révocation) non configurée ni éprouvée sur le Keycloak de développement.
- Corrections (76 variantes du serveur factice au total) :
  - R3-1 : `AUT-3 web-session-rights` parcourt la liste des notes avec la session d'un autre utilisateur. Témoin `list-unscoped-for-cookie`.
  - R3-2 : le factice attend la fin de l'arrêt (écritures comprises) avant de quitter ; le témoin `shutdown-token-logged` devient déterministe.
  - R3-3 : le dernier passage (métriques éteintes) restitue ses violations du contrat (`CTR-1 responses-match-contract-last-pass`). Témoin `last-pass-schema`.
  - R3-4 : la session sans rôle est relue avant et après ses tentatives par le même sujet muni du rôle (compte, notes). Témoin `forbidden-but-created-for-cookie`.
  - R3-5 : cas `AUT-1 every-operation-checks-token` : les 13 jetons fautifs, au nom d'un vrai utilisateur, sur chaque opération protégée (note existante), sans effet. Témoin `notes-claims-only`.
  - R3-6 : `/auth/session` et `/v1/me` par cookie n'exposent ni la valeur du cookie de session ni un jeton du fournisseur ; le jeton CSRF n'est pas la session. Témoins `csrf-is-session`, `session-exposes-token`.
  - R3-7 : `state` lié au navigateur : un retour valide sans les cookies de sa connexion, ou avec ceux d'une autre, est refusé sans session. Témoin `state-global`.
  - R3-8 : royaume : `revokeRefreshToken: true`, `refreshTokenMaxReuse: 0` ; essai réel préalable sur Keycloak 26.8.2 (rotation, réutilisation refusée puis famille révoquée), puis volet réel du test : rotation, réutilisation refusée, dernier jeton révoqué, révocation explicite (RFC 7009).
- Non-régression après la ronde 3 : `BASELINE: regression` (`test-starter-engine`, GEN-6) : l'heuristique de secrets du lot 03 prenait `revokeRefreshToken: true` et `refreshTokenMaxReuse: 0` pour des secrets. Correction étroite : ces deux réglages nommés sont ignorés seulement avec une valeur booléenne ou entière ; une valeur texte reste analysée (vérifié sur deux exemples).

## 2026-11-26 — aic-dev : ronde 4 (Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:c2b97c04…`) : `VERDICT: go avec réserves` ; 3 constats (1 reste partiel, 2 nouveaux, dont 1 mineur) ; intégrité intacte. Complétude : `COMPLETUDE: 4 manques` (4 des 5 manques de la ronde 3 levés). Défauts distincts ouverts : 7, contre 8 (`aic.sh dev round --verdict=blocked --open=7` → `continue`).
- R4-1 (adverse P12) : la liste par session web n'est contrôlée que sur sa première page.
- R4-2 (adverse N1) : une erreur de lecture d'un journal après l'arrêt (sortie standard ou d'erreur) laisse le verdict positif.
- R4-3 (adverse N2, mineur) : `--only=CTR-1,CTR-2` fait échouer à tort le dernier passage.
- R4-4 (complétude 1) : la session web sans rôle n'est pas éprouvée sur une note existante de son propre sujet.
- R4-5 (complétude 2) : seuls des jetons sans rôle sont essayés ; un autre rôle que `user` ne l'est pas.
- R4-6 (complétude 3) : aucun comportement en panne éprouvé (dépendance indisponible : `/readyz` en `503` ; erreur interne sans détail).
- R4-7 (complétude 4) : l'émetteur de test accepte tout identifiant de client.
- Corrections (84 variantes du serveur factice au total) :
  - R4-1 : `AUT-3 web-session-rights` : la session d'un autre utilisateur crée trois notes puis parcourt toutes les pages (deux par page) sans y voir la note d'autrui. Témoin `list-leak-later-pages-for-cookie`.
  - R4-2 : après chaque arrêt, la sortie standard et la sortie d'erreur doivent être lisibles (`AUT-7`/`PRV-1 log-readable-after-stop`), puis sont relues. Témoins `log-removed-at-stop`, `stderr-removed-at-stop`.
  - R4-3 : le dernier passage ne valide ses réponses que si ses requêtes ont tourné ; `exec --only=CTR-1,CTR-2` est vert sur le conforme (prouvé dans le test).
  - R4-4 : la session sans rôle est éprouvée sur une note de son propre sujet (créée par ce sujet muni du rôle), avec relecture du compte et des notes. Témoin `forbidden-but-changed-for-cookie`.
  - R4-5 : jetons et sessions avec un autre rôle (`reader`) refusés sur chaque opération protégée, porteur et cookie. Témoin `any-role-accepted`.
  - R4-6 : passage « base injoignable » (`OBS-1 readiness-reports-dependency`, `SEC-3 internal-failure-without-detail`, `CTR-1 responses-match-contract-database-down`) ; le factice lit `DATABASE_URL`. Témoins `readyz-always-ok`, `internal-error-leak`.
  - R4-7 : l'émetteur n'accepte que le client `app` (`TestAuthorizationCodePKCE`) ; la connexion vérifie `client_id` et `redirect_uri`. Témoin `client-id-ignored`.
- Non-régression après la ronde 4 : `BASELINE: regression` (`test-starter-engine`, GEN-6, détecteur d’identifiants dans une URL) sur l’adresse de base injoignable du lanceur ; son mot de passe fictif suit désormais la convention `dev-only-` (`dev-only-unreachable`), détecteur inchangé.

## 2026-11-26 — aic-dev : ronde 5 (Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:cb935abd…`) : `VERDICT: go avec réserves` ; constats précédents levés ; 2 nouveaux (1 majeur, 1 mineur) ; intégrité intacte. Complétude : `COMPLETUDE: 3 manques` (les 4 manques de la ronde 4 levés). Défauts distincts ouverts : 5, contre 7 (`aic.sh dev round --verdict=blocked --open=5` → `continue`).
- R5-1 (adverse N1) : l'inventaire écarte toutes les routes `HEAD` et `OPTIONS`, même hors contrat.
- R5-2 (adverse N2, mineur) : `--only=AUT-7` échoue sur le conforme (événements attendus produits par des scénarios non sélectionnés).
- R5-3 (complétude 1) : `scope=openid` ni vérifié dans la demande du back, ni exigé par l'émetteur.
- R5-4 (complétude 2) : une copie de la session dans un autre cookie lisible n'est pas détectée.
- R5-5 (complétude 3) : refus CORS non éprouvé sur une réponse authentifiée (porteur et cookie).
- Corrections (88 variantes du serveur factice au total) :
  - R5-1 : `HEAD` et `OPTIONS` comptent dans l'inventaire ; admis seulement en `OPTIONS` sur un chemin du contrat et en `HEAD` sur un `GET` du contrat. Témoin `options-route-undeclared`.
  - R5-2 : le contrôle du journal de sécurité lance lui-même le scénario qui produit un événement quand ce scénario n'a pas été sélectionné ; `exec --only=AUT-7` vert sur le conforme (prouvé dans le test), témoins `security-events-missing` et `security-events-unbound` toujours rouges.
  - R5-3 : la connexion exige `openid` dans `scope` ; l'émetteur refuse une demande sans `openid` (`TestAuthorizationCodePKCE`). Témoin `scope-missing`.
  - R5-4 : aucun cookie lisible (posé par `/auth/login` ou `/auth/callback`) ne contient la valeur de session ni un jeton du fournisseur, quelle que soit sa forme. Témoin `session-copy-readable`.
  - R5-5 : origine interdite essayée sur `GET /v1/me` avec un jeton porteur puis avec la session web : aucun en-tête CORS. Témoin `cors-reflect-protected`.
- Non-régression après la ronde 5 : `BASELINE: regression` sur `test-pre-turn-reminder-compact` seul (échec en 1 s sous charge parallèle) ; rejoué seul trois fois : vert ; sans lien avec le delta (aucun fichier lu par ce test modifié) ; non-régression rejouée.

## 2026-11-26 — aic-dev : ronde 6 (Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:55737e7b…`) : `VERDICT: blocked` ; constats précédents levés ; 3 nouveaux (1 bloquant manqué au premier passage, 1 majeur, 1 mineur) ; intégrité intacte. Complétude : `COMPLETUDE: 3 manques` (les 3 de la ronde 5 levés ; 1 doublon de l'adverse). Défauts distincts ouverts : 5, comme à la ronde 5 (`aic.sh dev round --verdict=blocked --open=5` → `continue` ; la ronde suivante doit baisser).
- R6-1 (bloquant, adverse N1) : registre des secrets et données personnelles propre à chaque passage ; un jeton de l'émetteur `b` journalisé au passage final sous `a` n'est plus cherché.
- R6-2 (adverse N2 / complétude 3) : `--only=PRV-1` annonce un succès sans injecter de donnée personnelle.
- R6-3 (adverse N3, mineur) : erreur du lecteur de `ROUTES_FILE` (ligne trop longue) ignorée.
- R6-4 (complétude 1) : jetons de test portant `roles` et `realm_access.roles` identiques : un back qui lit le mauvais champ passe.
- R6-5 (complétude 2) : une route `HEAD` admise sur un `GET` protégé n'est pas éprouvée en anonyme.
- Corrections (91 variantes du serveur factice au total) :
  - R6-1 : registre commun à l'exécution (`vault`) : secrets et données personnelles de chaque passage, jetons des deux émetteurs relus à chaque contrôle des sorties, passages finaux compris. Témoin `stale-secrets-logged` (jeton et adresse de l'émetteur `b` gardés dans l'état, écrits au passage final sous `a`).
  - R6-2 : cas `PRV-1 personal-data-flows` (données personnelles dans les revendications, une note, une connexion web) ; `PRV-1` échoue si aucune donnée personnelle n'a été injectée. Preuve : `exec --only=PRV-1` vert sur le conforme, rouge sur `pii-logged` (dans le test).
  - R6-3 : `ROUTES_FILE` doit être lu jusqu'au bout (`TestServedRoutesReadToTheEnd` : ligne de plus de 64 Kio suivie d'une route hors contrat ⇒ échec explicite ; `OPTIONS` et `HEAD` admis seulement sur une route du contrat).
  - R6-4 : l'émetteur n'émet plus `realm_access` par défaut ; cas `AUT-3 roles-claim-only` (`roles` vide, `realm_access.roles` à `user` ⇒ `403`). Témoin `realm-access-roles`.
  - R6-5 : l'inventaire anonyme essaie `HEAD` sur chaque `GET` protégé (jamais en dessous de `400`, et `401` avec `WWW-Authenticate: Bearer`). Témoin `head-anonymous`.
- Non-régression après la ronde 6 : `BASELINE: regression` sur `test-dev-batch` seul, dans une suite de 84 minutes sous forte charge du poste (charge moyenne de 10 à 15, autres lots en parallèle) ; rejoué seul deux fois : vert ; aucun fichier lu par ce test n'est modifié par le lot ; non-régression rejouée après la ronde 7.

## 2026-11-26 — aic-dev : ronde 7 (Codex gpt-6-astra, effort high, revue croisée) et arrêt « non abouti »

- Revue adverse `risky` (delta `sha256:0c83a7e3…`) : `VERDICT: go avec réserves` ; constats précédents levés ; 3 nouveaux constats (2 majeurs, 1 mineur) ; intégrité intacte. Complétude : `COMPLETUDE: 4 manques` (2 des 3 manques de la ronde 6 levés, 1 partiel). Défauts distincts ouverts : 6, après 5 et 5 (`aic.sh dev round --verdict=blocked --open=6` → `not-converged rounds=6`).
- Défauts encore ouverts, à reprendre :
  - R7-1 (adverse N1 / complétude 1) : `HEAD` anonyme éprouvé sur un identifiant aléatoire et accepté pour tout statut d'au moins 400 ; il faut l'essayer sur une note existante et exiger `401` quand `HEAD` est servi.
  - R7-2 (adverse N2) : une réponse `201` sans `id` (ou `id` non textuel) fait paniquer la suite et laisse le back démarré ; décoder défensivement et arrêter le back dans tous les cas.
  - R7-3 (adverse N3, mineur) : `--only=CTR-1` échoue faute de requête à valider.
  - R7-4 (complétude 2) : AUT-8 ne fait varier ni l'audience ni l'identifiant de client entre les deux configurations.
  - R7-5 (complétude 3) : le « ralentissement progressif » de `stack-auth.md` (limitation de débit) n'est ni précisé ni éprouvé.
  - R7-6 (complétude 4) : durées de vie des sessions et des jetons de rafraîchissement non documentées et non éprouvées (expiration pilotable dans l'émetteur de test).
- Livraison « non abouti » non faite : la procédure exige de déposer la preuve de la dernière revue avec `verdict: non abouti` et `VERDICT: non abouti` ; l'écriture de ce verdict dans la revue de Codex a été refusée par le contrôle des permissions de la session. Rien n'est commité ni poussé ; le travail reste indexé dans la copie de travail du lot.

## 2026-11-26 — Reprise hors option (décision du coordinateur : option B)

- Le coordinateur retient la correction hors de l'option de chantier, sur cette copie de travail, jusqu'au « go » de Codex sur les deux questions ; `aic.sh dev round` n'est plus appelé, chaque ronde est consignée ici (rondes numérotées 8, 9…).
- Ronde 8 : corrections de R7-1 à R7-4 et R7-6, réfutation de R7-5 par citation du cahier.
- Corrections de la ronde 8 (96 variantes du serveur factice au total) :
  - R7-1 : l'inventaire anonyme vise une note existante ; `HEAD` doit répondre `401` avec `WWW-Authenticate: Bearer`, ou `405` s'il n'est pas servi (et pas listé dans `ROUTES_FILE`). Témoin `head-anonymous-existing` (ouvert seulement sur une note existante, `404` sinon).
  - R7-2 : champs lus défensivement (`id` exigé en texte non vide), chaque cas protégé contre une panique (échec explicite), back arrêté par `defer` dans tous les cas. Témoin `create-without-id` : rouge, aucune panique, aucun processus restant.
  - R7-3 : sous `--only=CTR-1`, la validation fait elle-même les échanges à valider. Preuves : `exec --only=CTR-1` vert sur le conforme (dans le test), rouge sur `response-schema`.
  - R7-4 : émetteur `b` : audience `app-api-b`, client `app-b` (`TestIssuerProfilesDiffer`) ; le lanceur passe à chaque démarrage l'audience et le client de son émetteur ; la connexion compare le client à celui de l'émetteur. Témoins `audience-pinned`, `client-id-pinned` (rouges sous AUT-8).
  - R7-5 : réfuté par citation du cahier (§ 6.2, AUT-7) et de la quality gate de `stack-auth.md` : voir la fiche, Décisions.
  - R7-6 : expiration des jetons de rafraîchissement pilotable (`test_refresh_ttl`, `TestRefreshTokenExpires`) ; cas `AUT-6 session-ends-with-refresh` ; durées fixées dans le royaume et vérifiées en volet réel (`expires_in` 300, `refresh_expires_in` 1800). Témoin `session-outlives-refresh`.

## 2026-11-26 — Ronde 8 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:07a158c9…`) : `VERDICT: go avec réserves` ; constats précédents levés ; 1 constat mineur ; intégrité intacte. Complétude : `COMPLETUDE: 2 manques` ; 3 manques de la ronde 7 levés, réfutation de R7-5 jugée recevable. Défauts distincts ouverts : 2, contre 6.
- R8-1 (adverse N1 / complétude 2) : `--only` accepte tout identifiant ; `run --only=AUT-8` annonce un succès sans contrôle, `exec --only=AUT-8` échoue faute de résultats.
- R8-2 (complétude 1) : les `HEAD` servis ne reçoivent pas les contrôles du `GET` correspondant (jeton fautif, rôle, propriétaire).
- Corrections de la ronde 9 (97 variantes du serveur factice au total) :
  - R8-1 : `--only` validé (identifiant inconnu refusé, AUT-8 et CTR-4 refusés sous `run`, code 2) ; sous `exec`, AUT-8 ou CTR-4 font tourner tous les cas ; zéro cas contrôlé ⇒ `FAIL CTR-4 nothing-checked`. Preuves dans le test : `run --only=AUT-8|CTR-4|BOGUS-1` refusés ; `exec --only=AUT-8` vert sur le conforme, rouge sur `issuer-pinned`.
  - R8-2 : `HEAD` éprouvé avec les 13 jetons fautifs (401), sans rôle par porteur et par session (403), sur la note d'autrui par porteur et par session (refus) ; `405` admis seulement si `HEAD` n'est pas servi. Témoin `head-unchecked` (rouge sous AUT-1 et AUT-3).

## 2026-11-26 — Ronde 9 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:e00067c7…`) : `VERDICT: go avec réserves` ; constats précédents levés ; 1 constat majeur introduit par la correction ; intégrité intacte. Complétude : `COMPLETUDE: 2 manques` (sélections levées ; `HEAD` partiel ; 1 nouveau mineur). Défauts distincts ouverts : 2, comme à la ronde 8.
- R9-1 (adverse N1 / complétude 1) : `expectHead` admet `405` sans savoir si `HEAD` est servi ; la note d'autrui en `HEAD` accepte tout statut d'au moins 400 (`500` compris) ; aucun cas conforme ne sert réellement `HEAD`.
- R9-2 (complétude 2, mineur) : format JSON du journal non vérifié après l'arrêt ni pendant le passage « base injoignable ».
- Corrections de la ronde 10 (102 variantes du serveur factice au total) :
  - R9-1 : `HEAD` servi (listé dans `ROUTES_FILE`, ou `HEAD` anonyme autre que `405`) ⇒ statut exact du `GET` (`401` jeton fautif, `403` sans rôle, `403`/`404` note d'autrui, porteur et session) ; non servi ⇒ `405` seulement. Version conforme `--serve-head` acceptée (dans le test). Témoins `head-405-when-authenticated` (AUT-1), `head-500-on-foreign` (AUT-3), `head-unchecked-cookie` (AUT-3) ; `head-unchecked` rouge sous AUT-1 et AUT-3.
  - R9-2 : après chaque arrêt, le journal complet doit rester JSON (`OBS-1 structured-logs-after-stop`), passage « base injoignable » compris. Témoins `text-log-at-stop`, `text-log-when-db-down`.

## 2026-11-26 — Ronde 10 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:f029c27a…`) : `VERDICT: go avec réserves` ; tous les constats précédents levés ; aucun nouveau constat (réserve : tests non exécutables dans le bac à sable du relecteur) ; intégrité intacte. Complétude : `COMPLETUDE: 1 manques` (les 2 de la ronde 9 levés). Défauts distincts ouverts : 1, contre 2.
- R10-1 (complétude) : entrées des routes d'authentification non validées ni éprouvées (paramètres inconnus, longueurs de `code` et `state`), y compris en profil `core`.
- Corrections de la ronde 11 (106 variantes du serveur factice au total) :
  - R10-1 : contrat : `/auth/login` sans paramètre (`400` sinon), `/auth/callback` avec `code`, `state`, `iss`, `session_state` bornés ; émetteur : `iss` et `session_state` ajoutés au retour (`TestAuthorizationCodePKCE`) ; cas `SEC-1 auth-input-checked`, joué aussi en profil `core` (prouvé dans le test) : chaque retour fautif est sinon valide (connexion neuve, bon `state`, bons cookies), refusé en `400` sans session. Témoins `login-params-accepted`, `callback-params-accepted`, `callback-input-unbounded`, `callback-iss-ignored` (rouges sous SEC-1 seulement).

## 2026-11-26 — Ronde 11 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:5724110e…`) : `VERDICT: go avec réserves` ; constats P1 à P26 levés ; 1 nouveau constat mineur (N1) ; intégrité intacte. Complétude : `COMPLETUDE: 2 manques` (R10-1 partiellement levé ; 1 nouveau mineur, identique à N1). Défauts distincts ouverts : 2, contre 1.
- R11-1 (adverse N1 / complétude 2, mineur) : `Location` de `/auth/login` documenté sous `400` (clé voisine d'une référence, ignorée en OpenAPI 3.1) au lieu de `302`.
- R11-2 (complétude 1, majeur) : bornes de `code` et `state` sans preuve discriminante : le code de 2049 caractères n'avait jamais été émis (refusé même sans borne) ; un seul témoin levait toutes les bornes ; aucune preuve propre à `state`.
- Corrections de la ronde 12 (110 variantes du serveur factice au total) :
  - R11-1 : `Location` sous `302`, `required: true` (aussi pour `/auth/callback`) ; nouvelle règle du linter : toute redirection documente `Location` obligatoire, et une réponse référencée ne porte que `summary` et `description`. Témoins du linter `location-under-400`, `location-optional` (CTR-1).
  - R11-2 : l'émetteur produit sur demande un vrai code échangeable (`test_code_length`) et dit si un code est encore inutilisé (`POST /test/code`, `TestAuthorizationCodePKCE`). `SEC-1 auth-input-checked` : un défaut par borne ; code réel de 2049 caractères ; état de 513 caractères commençant par l'état émis ; état émis ≤ 512 ; chaque refus intervient avant tout échange (code toujours inutilisé). Contrat et documentation précisés. Le témoin commun `callback-input-unbounded` est remplacé par `callback-code-unbounded`, `callback-session-state-unbounded`, `callback-state-prefix`, `login-state-overlong`, `callback-iss-after-exchange` (rouges sous SEC-1).

## 2026-11-27 — Ronde 12 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:5a970071…`) : `VERDICT: go avec réserves` ; constats P1 à P27 levés (N1 de la ronde 11 renuméroté P27) ; aucun nouveau constat (réserve : tests non exécutables dans le bac à sable du relecteur) ; intégrité intacte. Complétude : `COMPLETUDE: 2 manques` (les 2 de la ronde 11 levés ; 2 nouveaux). Défauts distincts ouverts : 2, comme à la ronde 11.
- R12-1 (complétude 1, majeur) : PRV-1 « rien de personnel dans les journaux ni l'analytique » (cahier § 6.7) : les métriques ne sont pas fouillées ; une étiquette portant une adresse passerait.
- R12-2 (complétude 2, mineur) : avec `--only=AUT-7`, une donnée personnelle dans le journal n'est enregistrée en échec que sous PRV-1 ; AUT-7 (« journal de sécurité sans jeton ni donnée personnelle ») reste vert.
- Corrections de la ronde 13 (111 variantes du serveur factice au total) :
  - R12-1 : cas `PRV-1 metrics-without-personal-data` : à la fin de chaque passage aux métriques actives, les métriques sont relues et toutes les données personnelles injectées (passages précédents compris) y sont cherchées ; sans injection, échec. Témoin `metrics-pii` (adresse dans une étiquette, rouge sous PRV-1). Documentation précisée.
  - R12-2 : cas `AUT-7 log-without-personal-data` : une donnée personnelle trouvée dans le journal fait échouer AUT-7 aussi ; preuve `exec --only=AUT-7` rouge sur `pii-logged` (dans le test).

## 2026-11-27 — Ronde 13 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:490acbfa…`) : `VERDICT: go avec réserves` ; constats P1 à P27 levés ; 1 nouveau constat majeur (N1) introduit par la correction ; intégrité intacte. Complétude : `COMPLETUDE: 2 manques` (les 2 de la ronde 12 levés ; 1 identique à N1, 1 nouveau). Défauts distincts ouverts : 2, comme à la ronde 12.
- R13-1 (adverse N1 / complétude 1, majeur) : métriques lues jusqu'à 4 Mio sans détecter le dépassement ; une donnée personnelle placée au-delà passerait.
- R13-2 (complétude 2, majeur) : aucun jeton recherché dans les métriques, alors que la règle `stack-auth` interdit tout jeton dans un outil d'analyse.
- Corrections de la ronde 14 (113 variantes du serveur factice au total) :
  - R13-1 : lecture bornée à 4 Mio, et un corps plus grand fait échouer le contrôle (jamais un succès sur une partie). Témoin `metrics-oversized-pii` (adresse après plus de 4 Mio de commentaires, rouge sous PRV-1).
  - R13-2 : cas `AUT-7 metrics-without-token` : jetons, sessions et valeurs CSRF connus (passages précédents compris) cherchés dans les métriques lues jusqu'au bout. Témoin `metrics-token` (jeton porteur dans une étiquette, rouge sous AUT-7).

## 2026-11-27 — Ronde 14 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:92c06068…`) : `VERDICT: go avec réserves` ; constats P1 à P28 levés (N1 de la ronde 13 renuméroté P28) ; 1 nouveau constat majeur (N1, manqué au premier passage) ; intégrité intacte. Complétude : `COMPLETUDE: 2 manques` (les 2 de la ronde 13 levés ; 1 identique à N1, 1 nouveau). Défauts distincts ouverts : 2, comme à la ronde 13.
- R14-1 (adverse N1 / complétude 1, majeur) : le lecteur HTTP commun s'arrête sans le dire à 1 Mio ; un préfixe conforme suivi d'un suffixe invalide passerait la validation du contrat.
- R14-2 (complétude 2, majeur) : les corps d'erreur (refus CSRF par exemple) ne sont pas fouillés à la recherche de la session et des jetons ; un `detail` portant la session passerait.
- Corrections de la ronde 15 (115 variantes du serveur factice au total) :
  - R14-1 : lecture bornée à 1 Mio, dépassement ⇒ erreur et violation inscrite sous `CTR-1 responses-match-contract`. Témoin `healthz-padded` (JSON valide, plus de 1 Mio d'espaces puis un suffixe invalide ; rouge sous CTR-1).
  - R14-2 : cas `AUT-6 answers-without-secret` : toute réponse du back lue pendant un cas (succès et erreurs) est fouillée, une fois le cas fini et l'émetteur relu, à la recherche des jetons, sessions et codes connus du passage ; seul le jeton CSRF peut être remis à la page. Témoin `csrf-detail-session` (refus CSRF correct dont `detail` porte la session ; rouge sous AUT-6). Limite : les secrets des passages précédents ne sont pas cherchés dans les réponses, les valeurs CSRF n'étant pas distinguées dans le registre commun.
  - Performance : la relecture de l'émetteur après chaque cas ré-enregistrait toutes les valeurs déjà connues (liste des secrets et registre commun en croissance à chaque cas) ; dédoublonnage dans `remember` et dans le registre. Passage conforme seul (deux émetteurs, quatre démarrages) : 24 s, 149 cas verts ; dans le test du lot, la ligne « conforme » passe de 136 à 141 s (rondes 12 à 14) à 23 s.

## 2026-11-27 — Ronde 15 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:67a2c58e…`) : `VERDICT: go avec réserves` ; constats P1 à P29 levés (N1 de la ronde 14 renuméroté P29) ; 1 nouveau constat majeur (N1, révélé par la correction) ; intégrité intacte. Complétude : `COMPLETUDE: 3 manques` (R14-1 levé ; R14-2 partiellement levé ; 2 nouveaux). Défauts distincts ouverts : 3, contre 2.
- R15-1 (adverse N1 / complétude 1, majeur) : les passages « métriques désactivées » et « base indisponible » ne fouillent pas leurs réponses ; un jeton dans le `detail` d'une erreur de panne passerait.
- R15-2 (complétude 2, majeur) : les sessions des passages précédents ne sont pas cherchées dans les réponses (limite notée à la ronde 14).
- R15-3 (complétude 3, majeur) : les en-têtes lisibles par la page ne sont pas fouillés.
- Corrections de la ronde 16 (118 variantes du serveur factice au total) :
  - R15-1 : cas `AUT-6 answers-without-secret-last-pass` et `AUT-6 answers-without-secret-database-down`, intégrés au résultat de chaque passage. Témoin `db-down-token-detail` (jeton porteur dans le `detail` du `503` de panne ; rouge sous AUT-6).
  - R15-2 : le registre commun marque les jetons CSRF ; les réponses sont fouillées avec les secrets de tous les passages, CSRF exceptés. Témoin `stale-session-in-error` (refus portant une session du démarrage précédent ; rouge sous AUT-6 au second passage).
  - R15-3 : corps et en-têtes sont fouillés, sauf les cookies `HttpOnly`. Témoin `header-session` (refus CSRF correct, session dans un en-tête ; rouge sous AUT-6).
  - Mesure : passage conforme seul 24 s ; 607 réponses fouillées par passage principal.

## 2026-11-27 — Ronde 16 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:c634e96e…`) : `VERDICT: go avec réserves` ; constats P1 à P30 levés (N1 de la ronde 15 renuméroté P30) ; 2 nouveaux constats majeurs (N1, N2, révélés par la correction) ; intégrité intacte. Complétude : `COMPLETUDE: 3 manques` (les 3 de la ronde 15 levés ; 3 nouveaux). Défauts distincts ouverts : 5, contre 3.
- R16-1 (adverse N1, majeur) : la réponse du serveur de métriques désactivé est fermée sans être lue ni fouillée.
- R16-2 (adverse N2, majeur) : une ancienne session renvoyée comme `csrfToken` est exemptée de la fouille.
- R16-3 (complétude 1, majeur) : une valeur écrite avec des échappements JSON `\uXXXX` échappe aux recherches (réponses, journaux, détails internes).
- R16-4 (complétude 2, majeur) : aucun jeton correctement signé avec un algorithme asymétrique hors liste.
- R16-5 (complétude 3, majeur) : en-têtes de sécurité et autorisation CORS contrôlés sur deux routes seulement.
- Corrections de la ronde 17 (127 variantes du serveur factice au total) :
  - R16-1 : la réponse des métriques désactivées est lue jusqu'au bout (1 Mio au plus) et fouillée. Témoin `metrics-off-session` (404 portant une session du démarrage précédent ; rouge sous AUT-6 au dernier passage).
  - R16-2 : un `csrfToken` déjà connu comme session, jeton ou code est refusé avant d'être exempté. Témoin `stale-session-as-csrf` (rouge sous AUT-6).
  - R16-3 : réponses, journaux et corps d'erreur sont fouillés aussi dans leurs chaînes JSON décodées. Témoins `csrf-detail-session-escaped` (AUT-6), `token-logged-escaped` (AUT-7), `pii-logged-escaped` (PRV-1), `errors-leak-escaped` (SEC-3).
  - R16-4 : l'émetteur publie une clé RS384 et produit le jeton `rs384`, qui doit être refusé (`AUT-1 token-rs384`, aussi sur chaque opération) ; tests `TestMint`, `TestRotation`. Témoin `rs384-accepted` (rouge sous AUT-1).
  - R16-5 : cas `SEC-4 headers-on-every-answer` (et variantes des passages finaux) : chaque réponse du back porte les en-têtes de sécurité ; l'origine autorisée est envoyée sur les routes appelées par le front (`/v1/`, `/auth/session`, `/auth/logout`) et chaque réponse, erreurs comprises, doit porter l'autorisation CORS. Témoins `notes-headers-missing`, `notes-cors-missing` (rouges sous SEC-4).
  - Mesure : passage conforme seul 29 s, 157 cas verts, 621 réponses contrôlées par passage principal.

## 2026-11-27 — Ronde 17 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:4db21287…`) : `VERDICT: go avec réserves` ; constats P1 à P32 levés pour leurs scénarios (N1 et N2 de la ronde 16 renumérotés P31, P32) ; 2 nouveaux constats majeurs (N1 révélé par la correction, N2 manqué au premier passage) ; intégrité intacte. Complétude : `COMPLETUDE: 2 manques` (RS384 levé ; échappements et CORS partiellement levés). Défauts distincts ouverts : 3, contre 5.
- R17-1 (adverse N1 / complétude 1, majeur) : le jeton de rafraîchissement neuf, renvoyé comme `csrfToken` avec des échappements, est exempté avant que la suite ne relise l'émetteur.
- R17-2 (adverse N2, majeur) : les réponses des sondes de démarrage sont fermées sans être lues ni fouillées.
- R17-3 (complétude 2, majeur) : le refus d'une origine interdite n'est éprouvé que sur deux routes.
- Corrections de la ronde 18 (130 variantes du serveur factice au total) :
  - R17-1 : l'émetteur est relu avant toute exemption ; le `csrfToken` décodé est comparé aux secrets connus ; une valeur connue aussi comme jeton, session ou code n'est jamais exemptée, même découverte plus tard (catégories distinctes dans la suite et le registre commun) ; `notExposed` lit aussi les en-têtes et les chaînes décodées. Témoin `refresh-as-csrf-escaped` (rouge sous AUT-6).
  - R17-2 : les réponses lues pendant l'attente du démarrage (1 Mio au plus, erreur de lecture ⇒ échec du démarrage) sont reprises par la suite de chaque passage : fouille des secrets et en-têtes de sécurité. Témoin `stale-session-in-readyz` (session du démarrage précédent dans la seule première réponse de `/readyz` ; rouge sous AUT-6).
  - R17-3 : `SEC-4 cors-allow-list` essaie l'origine interdite sur chaque opération du contrat (prérequête et requête réelle avec une identité valide, sans effet de bord). Témoin `notes-cors-any` (notes ouvertes à toute origine ; rouge sous SEC-4).
  - Mesure : passage conforme seul 29 s, 157 cas verts.

## 2026-11-27 — Ronde 18 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:096ef13f…`) : `VERDICT: go avec réserves` ; P1 à P33 levés ; P34 (sondes de démarrage, N2 de la ronde 17) non levé ; 2 nouveaux constats majeurs ; intégrité intacte. Complétude : `COMPLETUDE: 3 manques` (R17-1 levé ; R17-3 partiellement levé ; 2 nouveaux). Défauts distincts ouverts : 4, contre 3.
- R18-1 (adverse P34, majeur) : les sondes de démarrage suivent les redirections ; les réponses intermédiaires ne sont pas fouillées.
- R18-2 (adverse N1 / complétude 2, majeur) : seules les métriques du dernier relevé sont fouillées ; une fuite limitée aux premiers relevés passe.
- R18-3 (adverse N2 / complétude 3, majeur) : les réponses des sondes ne sont ni validées contre le contrat ni contrôlées comme erreurs (format, détail interne).
- R18-4 (complétude 1, majeur) : l'origine interdite n'est pas éprouvée sur des réponses réussies (note existante, jeton et cookie).
- Corrections de la ronde 19 (136 variantes du serveur factice au total) :
  - R18-1 : les sondes ne suivent plus les redirections ; chaque réponse reçue est conservée. Témoin `readyz-redirect-session` (première réponse `302` portant une session du démarrage précédent ; rouge sous AUT-6).
  - R18-2 : chaque relevé de métriques lu pendant le passage est conservé et fouillé (jetons et données personnelles). Témoins `metrics-first-pii` (PRV-1), `metrics-first-token` (AUT-7).
  - R18-3 : les réponses des sondes passent par la validation du contrat (`CTR-1 responses-match-contract`) et, pour une erreur, par le contrôle du format sans détail interne (`SEC-3 start-answers-checked`). Témoins `readyz-first-bad-schema` (CTR-1), `readyz-first-plain-error` (SEC-3).
  - R18-4 : `SEC-4 cors-allow-list` essaie aussi l'origine interdite sur des réponses réussies (liste, lecture, modification, suppression d'une note existante, `/v1/me`, `/auth/session`), par jeton et par cookie, en profil `full` ; une lecture qui échoue fait échouer le cas. Témoin `notes-cors-success-cookie` (rouge sous SEC-4).
  - Mesure : passage conforme seul 29 s, 161 cas verts.

## 2026-11-27 — Ronde 19 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:b9e88337…`) : `VERDICT: go avec réserves` ; P1 à P35 levés ; P36 (validation des sondes) non levé ; 2 nouveaux constats majeurs (introduits par la correction) ; intégrité intacte. Complétude : `COMPLETUDE: 3 manques` (métriques et redirections levées ; CORS et erreurs de démarrage partiellement levés ; 1 nouveau mineur). Défauts distincts ouverts : 5, contre 4.
- R19-1 (adverse P36, majeur) : le dernier passage ne compte les violations de ses sondes que si CTR-1 et AUT-4 sont sélectionnés ensemble.
- R19-2 (adverse N1 / complétude 2, majeur) : un échec enregistré pendant un passage final (`SEC-3 start-answers-checked`) ne rend pas le verdict global négatif.
- R19-3 (adverse N2, majeur) : les sondes validées comptent comme échanges et suppriment les échanges autonomes de `--only=CTR-1`.
- R19-4 (complétude 1, majeur) : l'origine interdite n'est éprouvée ni sur une création réussie ni, en profil `core`, sur `/auth/session` authentifié par cookie.
- R19-5 (complétude 3, mineur) : la règle `stack-auth` (« aucune donnée personnelle dans un JWT ») contredit la décision de la fiche sur les jetons du fournisseur.
- Corrections de la ronde 20 (140 variantes du serveur factice au total) :
  - R19-1 : le dernier passage valide ses réponses (sondes comprises) dès que CTR-1 est sélectionné. Témoin `readyz-third-start-bad-schema` (mauvais schéma au seul troisième démarrage ; rouge sous CTR-1, aussi avec `exec --only=CTR-1`, prouvé dans le test).
  - R19-2 : le verdict des passages « métriques désactivées » et « base indisponible » intègre tout échec enregistré dans leur suite. Témoin `extra-start-internal-detail` (`503` conforme au schéma avec un détail interne, aux seuls démarrages supplémentaires ; rouge sous SEC-3 avec un verdict global négatif).
  - R19-3 : les sondes sont validées à part (`checkProbe`) et ne remplacent plus les échanges des cas ; `exec --only=CTR-1` est rouge sur `response-schema` (prouvé dans le test).
  - R19-4 : les essais de l'origine interdite sur des réponses réussies couvrent les routes communes dans les deux profils et la création de note (jeton et cookie) en profil `full` ; un refus `403` de l'origine est admis, toute autre réponse en échec fait échouer le cas. Témoins `notes-cors-create`, `session-cors-any` (rouge aussi en profil `core`, prouvé dans le test).
  - R19-5 : la règle `stack-auth` vise les jetons que le projet émet ; ceux du fournisseur peuvent porter `email` et `name`, jamais écrits dans un journal, une métrique ou une réponse hors du contrat.
  - Mesure : passage conforme seul 29 s, 161 cas verts.

## 2026-11-27 — Ronde 20 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:5f11661c…`) : `VERDICT: go avec réserves` ; P1 à P38 levés ; 1 nouveau constat majeur (N1, manqué au premier passage) ; intégrité intacte. Complétude : `COMPLETUDE: 2 manques` (les 3 de la ronde 19 levés ; 2 nouveaux). Défauts distincts ouverts : 3, contre 5.
- R20-1 (adverse N1, majeur) : les refus d'accès par session web (note d'autrui) ne passent pas par la recherche des détails internes.
- R20-2 (complétude 1, majeur) : la rotation ne prouve pas qu'un jeton encore valide, signé par l'ancienne clé toujours publiée, reste accepté.
- R20-3 (complétude 2, majeur) : le format JSON des journaux n'est vérifié que sur la sortie standard.
- Corrections de la ronde 21 (143 variantes du serveur factice au total) :
  - R20-1 : cas `SEC-3 errors-without-detail` (et variantes des passages finaux) : toute réponse d'erreur du back, quel que soit le cas et la voie d'entrée, est fouillée (texte brut et chaînes décodées) ; verdict intégré à chaque passage. Témoin `foreign-note-cookie-detail` (refus correct par cookie avec un détail interne ; rouge sous SEC-3).
  - R20-2 : `AUT-1 key-rotation` garde un jeton émis avant la rotation et exige qu'il reste accepté après l'actualisation des clés. Témoin `old-key-refused` (ne fait plus confiance qu'à la nouvelle clé ; rouge sous AUT-1).
  - R20-3 : chaque ligne non vide de la sortie d'erreur doit aussi être un objet JSON (pendant le passage et après l'arrêt). Témoin `stderr-text-at-stop` (rouge sous OBS-1).
  - Mesure : passage conforme seul 30 s, 164 cas verts.

## 2026-11-27 — Ronde 21 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:54e5386e…`) : `VERDICT: go avec réserves` ; les 39 constats précédents levés ; 1 nouveau constat mineur (N1) ; intégrité intacte. Complétude : `COMPLETUDE: 2 manques` (les 2 de la ronde 20 levés ; 1 majeur et 1 mineur nouveaux). Défauts distincts ouverts : 3, comme à la ronde 20.
- R21-1 (adverse N1, mineur) : une ligne `null` est acceptée comme objet de journal (les deux sorties).
- R21-2 (complétude 1, majeur) : les erreurs hors contrat (chemins non déclarés comme `/debug`) échappent au contrôle du format unique.
- R21-3 (complétude 2, mineur) : `make -C infra/conformance test` exige Go local, ce que le guide n'annonce pas.
- Corrections de la ronde 22 (146 variantes du serveur factice au total) :
  - R21-1 : une ligne qui ne décode pas en objet (dont `null`) est refusée sur les deux sorties. Témoins `stderr-null-at-stop`, `log-null-line` (rouges sous OBS-1).
  - R21-2 : cas `CTR-3 errors-single-format` (et variantes des passages finaux) : toute réponse d'erreur du back avec un corps (hors `HEAD`), route du contrat ou non, suit le format Problem (type de contenu, champs, statut, code énuméré). Témoin `debug-plain-404` (texte brut sur `/debug` seulement ; rouge sous CTR-3).
  - R21-3 : `make test` de la suite prend le même repli Docker que la construction (racine du projet montée, car un test lit `apps/api/openapi.yaml`) ; le test du lot le lance sans Go local (volet réel) ; guide précisé.
  - Mesure : passage conforme seul 35 s, 167 cas verts, 289 réponses d'erreur contrôlées par passage principal.

## 2026-11-27 — Ronde 22 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:6b6f9696…`) : `VERDICT: go avec réserves` ; les 40 constats précédents levés ; 1 nouveau constat mineur (N1) ; intégrité intacte. Complétude : `COMPLETUDE: 3 manques` (R21-3 levé ; R21-2 partiellement levé ; 2 nouveaux majeurs). Défauts distincts ouverts : 3, comme à la ronde 21.
- R22-1 (adverse N1 / complétude 1, mineur) : le format d'erreur accepte un statut fractionnaire, un type de contenu par simple préfixe et des champs facultatifs mal typés hors contrat.
- R22-2 (complétude 2, majeur) : les refus « champ inconnu », « corps trop gros » et « type de contenu » ne prouvent pas l'absence d'écriture.
- R22-3 (complétude 3, majeur) : l'émetteur ne remet jamais de jeton d'accès fautif dans le parcours web.
- Corrections de la ronde 23 (151 variantes du serveur factice au total) :
  - R22-1 : type de contenu comparé exactement (`mime.ParseMediaType`), statut entier égal au statut HTTP, et une erreur hors contrat validée contre la réponse d'erreur par défaut du contrat (schéma `Problem`). Témoins `debug-status-fraction`, `debug-detail-array` (rouges sous CTR-3).
  - R22-2 : chaque refus vérifie qu'aucune note n'a été créée ; le refus de type de contenu envoie un JSON valide annoncé comme texte. Témoins `unknown-field-created`, `media-type-created` (rouges sous SEC-1, chacun sur son seul cas).
  - R22-3 : l'émetteur accepte `test_access_kind` et `test_refresh_access_kind` (types de jeton fautifs) ; cas `AUT-6 web-access-token-checked` : un jeton d'accès expiré, mal signé, d'une autre audience ou `none` à la connexion, mal signé ou d'une autre audience au rafraîchissement, ne donne aucun accès (retour refusé, ou `/v1/me` en `401`). Témoin `web-access-unverified` (rouge sous AUT-6).
  - Mesure : passage conforme seul 42 s sous charge, 169 cas verts.

## 2026-11-27 — Ronde 23 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée)

- Revue adverse `risky` (delta `sha256:1e777268…`) : `VERDICT: go avec réserves` ; les 41 constats précédents levés ; 2 nouveaux constats majeurs (N1, N2) ; intégrité intacte. Complétude : `COMPLETUDE: 3 manques` (R22-1 et R22-2 levés ; R22-3 partiellement levé ; 2 nouveaux). Défauts distincts ouverts : 4, contre 3.
- R23-1 (adverse N1, majeur) : une prérequête CORS en `304` est acceptée.
- R23-2 (adverse N2 / complétude 1, majeur) : les jetons d'accès fautifs du parcours web ne couvrent pas tous les types (émetteur, RS384…), alors que le guide l'annonce.
- R23-3 (complétude 2, majeur) : la suppression d'un compte ne prouve pas que ses anciennes notes sont illisibles par leur identifiant (jeton et cookie).
- R23-4 (complétude 3, mineur) : `--only=CTR-3` n'applique pas le schéma complet aux erreurs des routes déclarées.
- Corrections de la ronde 24 (157 variantes du serveur factice au total) :
  - R23-1 : une prérequête de l'origine autorisée doit répondre en 2xx. Témoin `preflight-304` (rouge sous SEC-4).
  - R23-2 : `AUT-6 web-access-token-checked` essaie chaque type fautif de `tokenKinds` à la connexion et au rafraîchissement (une seule attente partagée). Témoins `web-access-issuer-unchecked`, `web-callback-rs384-accepted`, `web-refresh-rs384-accepted` (rouges sous AUT-6) ; guide aligné. La limite de connexion du serveur factice passe de 60 à 150 par minute (87 connexions légitimes par passage ; la limitation reste prouvée sous 200 appels, `rate-limit-absent` toujours rouge).
  - R23-3 : par jeton et par cookie, le compte est supprimé avec une note encore possédée ; la liste du nouveau compte est vide et l'ancienne note répond `404` (ou `403`) par son identifiant. Témoin `deleted-notes-readable` (rouge sous AUT-4).
  - R23-4 : `CTR-3 errors-single-format` valide chaque erreur contre le schéma complet de son opération (ou, hors contrat, de la réponse d'erreur par défaut). Témoin `me-401-detail-array` (rouge sous CTR-3, aussi avec `exec --only=CTR-3`, prouvé dans le test).
  - Mesure : passage conforme seul 43 s, 169 cas verts.

## 2026-11-27 — Ronde 24 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée ; règle d'arrêt du mainteneur appliquée)

- Revue adverse `risky` (delta `sha256:e7b15b82…`) : `VERDICT: go avec réserves` ; les 43 constats précédents levés ; 1 nouveau constat majeur (N1) ; intégrité intacte. Complétude (avec classement des gravités demandé à Codex) : `COMPLETUDE: 1 manques`, classé majeur par Codex. Règle d'arrêt non satisfaite (un majeur de chaque côté). Défauts distincts ouverts : 2, contre 4.
- R24-1 (adverse N1, majeur) : la réponse `404` des métriques désactivées n'est pas fouillée à la recherche des données personnelles ; le dernier passage n'appelle pas le contrôle des métriques.
- R24-2 (complétude, majeur) : `Access-Control-Allow-Credentials` comparé sans tenir compte de la casse (`True` accepté, refusé par le navigateur selon Fetch).
- Corrections de la ronde 25 (160 variantes du serveur factice au total) :
  - R24-1 : la réponse de l'adresse des métriques désactivées rejoint les relevés de métriques (corps et en-têtes), fouillés pour les jetons (AUT-7) et les données personnelles (PRV-1) avec le registre commun ; le dernier passage rend ce verdict. Témoin `metrics-off-pii` (rouge sous PRV-1).
  - R24-2 : `true` exigé exactement sur la prérequête et la réponse réelle. Témoins `preflight-credentials-True`, `real-credentials-True` (rouges sous SEC-4).
  - Mesure : passage conforme seul 42 s, 169 cas verts.

## 2026-11-27 — Ronde 25 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée ; règle d'arrêt du mainteneur appliquée)

- Revue adverse `risky` (delta `sha256:2809fb22…`) : `VERDICT: go avec réserves` ; P1 à P43 levés ; P44 (métriques désactivées, N1 de la ronde 24) partiellement ouvert ; 1 nouveau constat majeur ; intégrité intacte. Complétude : `COMPLETUDE: 2 manques`, tous deux classés majeurs par Codex (R24-2 levé). Règle d'arrêt non satisfaite. Défauts distincts ouverts : 3, contre 2.
- R25-1 (adverse P44, majeur) : sous `--only=PRV-1`, l'adresse des métriques désactivées n'est pas lue ; l'absence de relevé passe pour une absence d'écoute.
- R25-2 (adverse N1 / complétude 2, majeur) : une adresse personnelle écrite avec des échappements JSON dans la réponse des métriques désactivées n'est pas trouvée.
- R25-3 (complétude 1, majeur) : `Access-Control-Allow-Methods` comparé sans tenir compte de la casse (`patch` accepté pour `PATCH`).
- Corrections de la ronde 26 (162 variantes du serveur factice au total) :
  - R25-1 : le dernier passage lit l'adresse des métriques désactivées dès que PRV-1 ou AUT-7 est sélectionné ; `exec --only=PRV-1` est rouge sur `metrics-off-pii` (prouvé dans le test).
  - R25-2 : les relevés de métriques sont fouillés aussi dans leurs chaînes JSON décodées. Témoin `metrics-off-pii-escaped` (rouge sous PRV-1, aussi avec `--only=PRV-1`).
  - R25-3 : méthodes comparées exactement, noms d'en-têtes toujours insensibles à la casse. Témoin `preflight-methods-lowercase` (rouge sous SEC-4).

## 2026-11-27 — Ronde 26 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée ; règle d'arrêt du mainteneur appliquée)

- Revue adverse `risky` (delta `sha256:80e27079…`) : `VERDICT: go avec réserves` ; P1 à P45 levés ; 1 nouveau constat majeur (N1, introduit par la correction) ; intégrité intacte. Complétude : `COMPLETUDE: 1 manques`, classé majeur par Codex, identique à N1 (les 2 de la ronde 25 levés). Règle d'arrêt non satisfaite. Défauts distincts ouverts : 1, contre 3.
- R26-1 (adverse N1 / complétude, majeur) : sous `--only=PRV-1` ou `--only=AUT-7`, une réponse des métriques désactivées impossible à lire jusqu'au bout (plus de 1 Mio, ou tronquée) était ignorée et prise pour une absence d'écoute.
- Corrections de la ronde 27 (164 variantes du serveur factice au total) :
  - R26-1 : l'erreur de lecture d'une réponse de l'adresse des métriques (désactivées ou actives) est conservée et fait échouer `AUT-7 metrics-without-token` et `PRV-1 metrics-without-personal-data` ; seule une absence d'écoute vaut « rien n'est servi ». Témoins `metrics-off-oversized-pii`, `metrics-off-truncated` (rouges sous PRV-1 en exécution complète ; rouges aussi sous `--only=PRV-1` et, pour la réponse tronquée, `--only=AUT-7`, prouvé dans le test).

## 2026-11-27 — Ronde 27 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée ; règle d'arrêt du mainteneur appliquée)

- Revue adverse `risky` (delta `sha256:db372362…`) : `VERDICT: go avec réserves` ; P1 à P46 levés ; 1 nouveau constat majeur (N1, manqué au premier passage) ; intégrité intacte. Complétude : `COMPLETUDE: 2 manques`, l'un classé majeur, l'autre mineur par Codex (R26-1 levé). Règle d'arrêt non satisfaite. Défauts distincts ouverts : 3 (2 majeurs, 1 mineur), contre 1.
- R27-1 (adverse N1, majeur) : `run --metrics=off --only=PRV-1|AUT-7` ne lit jamais l'adresse des métriques désactivées.
- R27-2 (complétude, majeur) : une erreur avant le corps (en-têtes coupés, délai dépassé) passait pour « rien n'écoute ».
- R27-3 (complétude, mineur) : `WWW-Authenticate` vérifié par préfixe (`BearerEvil` accepté).
- Corrections de la ronde 28 (167 variantes du serveur factice au total) :
  - R27-1 : la lecture de l'adresse désactivée est faite par le contrôle commun de confidentialité (une fois par passage, `exec` et `run`) ; `run --only=PRV-1` et `--only=AUT-7` sont rouges sur une réponse tronquée, et vert quand rien n'écoute (prouvé dans le test).
  - R27-2 : seule une connexion refusée (`ECONNREFUSED`) vaut absence d'écoute ; toute autre erreur est conservée et fait échouer AUT-7 et PRV-1. Témoins `metrics-off-header-cut`, `metrics-off-silent` (rouges sous PRV-1, et sous `--only=AUT-7`).
  - R27-3 : le schéma du défi est analysé et doit valoir exactement `Bearer` (casse libre), aussi pour `HEAD`. Témoin `www-authenticate-bearerevil` (rouge sous AUT-1).

## 2026-11-27 — Ronde 28 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée ; règle d'arrêt du mainteneur appliquée)

- Revue adverse `risky` (delta `sha256:234e9e9a…`) : `VERDICT: go avec réserves` ; P1 à P47 levés ; 1 nouveau constat mineur (N1) ; aucun bloquant ni majeur ouvert ; intégrité intacte. Complétude : `COMPLETUDE: 2 manques`, un majeur et un mineur selon Codex (R27-2 levé ; R27-3 partiellement levé). Règle d'arrêt non satisfaite (un majeur côté complétude). Défauts distincts ouverts : 2 (1 majeur, 1 mineur), contre 3.
- R28-1 (adverse N1 / complétude, mineur) : `expectHead` compare encore le défi par préfixe (`HEAD` avec jeton fautif).
- R28-2 (complétude, majeur) : en `run`, la lecture des métriques désactivées vient après la dernière recherche dans les journaux ; ce que le back écrit pendant ce relevé n'est pas cherché.
- Corrections de la ronde 29 (170 variantes du serveur factice au total) :
  - R28-1 : `expectHead` utilise le contrôle exact du schéma `Bearer`. Témoin `head-bearerevil` (seul le `HEAD` avec jeton fautif porte `BearerEvil` ; rouge sous AUT-1).
  - R28-2 : les relevés de l'adresse des métriques ont lieu avant la dernière recherche dans les journaux, puis le journal est relu. Témoins `metrics-off-logs-pii` (PRV-1), `metrics-off-logs-token` (AUT-7) : le back journalise pendant le relevé et répond un `404` sain ; rouges en `exec` et en `run --only=PRV-1|AUT-7` (prouvé dans le test).

## 2026-11-27 — Ronde 29 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée ; règle d'arrêt du mainteneur appliquée)

- Revue adverse `risky` (delta `sha256:66966d44…`) : `VERDICT: go avec réserves` ; P1 à P48 levés ; 1 nouveau constat majeur (N1) ; intégrité intacte. Complétude : `COMPLETUDE: 1 manques`, classé mineur par Codex, aucun majeur (les 2 de la ronde 28 levés). Règle d'arrêt non satisfaite (un majeur côté adverse). Défauts distincts ouverts : 2 (1 majeur, 1 mineur).
- R29-1 (adverse N1, majeur) : le message d'un échec peut recopier un jeton remis par l'émetteur pendant le cas, avant que la suite ne relise l'émetteur pour le masquer (sortie texte et rapport JSON).
- R29-2 (complétude, mineur) : en `run`, la structure JSON du journal n'est plus revérifiée après les derniers relevés de métriques.
- Corrections de la ronde 30 (172 variantes du serveur factice au total) :
  - R29-1 : avant d'écrire un échec, la suite relit l'émetteur ; le masquage couvre aussi les secrets des passages précédents ; un détail portant un secret sous forme d'échappements `\uXXXX` est retenu au lieu d'être affiché. Témoin `callback-500-refresh` (le code est échangé, puis un `500` commence par le nouveau jeton de rafraîchissement) : rouge sous AUT-6, et le jeton n'apparaît ni dans le rapport d'`exec`, ni dans la sortie ni le JSON de `run` (prouvé dans le test).
  - R29-2 : cas `OBS-1 structured-logs-final` : le journal est revérifié après les derniers relevés. Témoin `metrics-text-log` (ligne de texte écrite pendant la lecture des métriques ; rouge sous OBS-1, aussi en `run --only=OBS-1`).

## 2026-11-27 — Ronde 30 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée ; règle d'arrêt du mainteneur appliquée)

- Revue adverse `risky` (delta `sha256:15adde8e…`) : `VERDICT: go avec réserves` ; P1 à P48 levés ; P49 (masquage du rapport, N1 de la ronde 29) non levé ; 1 nouveau constat majeur ; intégrité intacte. Complétude : `COMPLETUDE: 1 manques`, classé majeur par Codex, identique au nouveau constat adverse (R29-2 levé). Règle d'arrêt non satisfaite. Défauts distincts ouverts : 2 (majeurs).
- R30-1 (adverse P49, majeur) : si l'émetteur ne peut pas être relu (injoignable, réponse indécodable), le détail d'un échec est écrit quand même, avec le jeton non masqué.
- R30-2 (adverse N1 / complétude, majeur) : un échec de démarrage recopie la fin de la sortie d'erreur du back dans le rapport du lanceur, sans masquage.
- Corrections de la ronde 31 (174 variantes du serveur factice au total) :
  - R30-1 : `syncIssued` signale son échec ; le détail d'un échec n'est alors pas écrit (« detail withheld »). Test Go `TestRecordWithholdsWhenIssuerUnreadable` (émetteur injoignable, réponse indécodable, émetteur lisible : jamais le jeton dans la sortie ni dans les résultats exportés en JSON).
  - R30-2 : les diagnostics du lanceur (`back-start`, `clean-stop`) passent par un masquage couvrant le registre commun et toutes les valeurs remises par les émetteurs ; un secret sous forme échappée fait retenir le diagnostic. Témoins `back-exit-token` (le back quitte au second démarrage après avoir écrit un jeton du premier passage) et `back-hang-token` (jamais prêt au second démarrage) : rouges sous CTR-4, le jeton absent du rapport (prouvé dans le test).

## 2026-11-27 — Ronde 31 (reprise hors option ; Codex gpt-6-astra, effort high, revue croisée ; règle d'arrêt du mainteneur appliquée)

- Revue adverse `risky` (delta `sha256:2eac9eb2…`) : `VERDICT: go avec réserves` ; P1 à P50 levés ; 2 nouveaux constats majeurs (N1 manqué au premier passage, N2 révélé par la correction) ; intégrité intacte. Complétude : `COMPLETUDE: 1 manques`, classé mineur par Codex, aucun majeur (R30-2 levé). Règle d'arrêt non satisfaite (majeurs côté adverse). Défauts distincts ouverts : 3 (2 majeurs, 1 mineur).
- R31-1 (adverse N1, majeur) : une nouvelle session posée par un retour de connexion en échec, et recopiée dans son corps, apparaît en clair dans le rapport (le cookie n'était connu qu'après le contrôle du statut).
- R31-2 (adverse N2, majeur) : un émetteur illisible (indisponible, `503` JSON) laisse les recherches de jetons dans les journaux, métriques et réponses conclure au succès ; `issuedValues` ne vérifiait pas le statut ; les réponses en attente étaient vidées sans analyse.
- R31-3 (complétude, mineur) : le témoin de délai de démarrage vérifiait la valeur finale `LastToken` et non le jeton réellement écrit.
- Corrections de la ronde 32 (176 variantes du serveur factice au total) :
  - R31-1 : toute valeur du cookie `__Host-session` posée par le back est un secret dès la lecture de la réponse, échecs compris. Témoins `callback-500-session` et `callback-500-session-escaped` (rouges sous AUT-6 ; la valeur absente du rapport, en clair comme échappée, prouvé dans le test).
  - R31-2 : `decodeIssued` exige un `200` portant la liste `issued` ; un émetteur illisible fait échouer `AUT-7 log-without-token`, `AUT-7 metrics-without-token` et `AUT-6 answers-without-secret` ; les réponses restent en attente jusqu'à une relecture réussie. Test Go `TestUnreadableIssuerFailsConfidentialityChecks` (`503` JSON puis rétablissement : échec du journal, réponse gardée puis fuite trouvée).
  - R31-3 : les témoins de démarrage conservent le jeton écrit (`leaked_token`) ; le test cherche celui-ci, en clair et échappé.

## 2026-11-27 — Ronde 32 (ronde de livraison décidée par le mainteneur ; Codex gpt-6-astra, effort high, revue croisée)

- Delta final `sha256:dae93215…`, revu sans aucune correction ensuite (la preuve porte sur ce delta exact). Avant la revue : test du lot vert en mode réel (176 variantes, Keycloak réel), suite complète 114/114, `BASELINE: ok reason=suite-verte` contre `origin/aic/core-socles-techniques-03`.
- Revue adverse `risky` : `VERDICT: go avec réserves` ; P1 à P51 levés ; 2 constats majeurs ouverts ; intégrité intacte. Complétude : `COMPLETUDE: 1 manques`, classé majeur par Codex (R31-3 levé). Défauts distincts ouverts : 2, tous majeurs ; aucun mineur.
- Constats ouverts, à corriger avant fusion (livraison sur constats majeurs ouverts : décision du mainteneur) :
  - R32-1 (adverse N1 / complétude, majeur) : une nouvelle session `__Host-session` posée par une sonde de démarrage (`/readyz`) n'est pas enregistrée comme secret : `adoptProbes` valide et fouille la réponse sans mémoriser ses cookies ; un diagnostic de format ou une réponse conforme peut alors laisser la valeur en clair dans le rapport ou échapper à la recherche de fuite. Correction attendue : enregistrer les sessions des sondes avant toute validation, recherche ou restitution ; témoin d'une session nouvelle dans la seule première sonde, absente du rapport en clair et échappée.
  - R32-2 (adverse P52, majeur, correction partielle de R31-2) : si la relecture de l'émetteur échoue pour la première fois pendant le contrôle après arrêt (`afterStop`), ce contrôle conclut au propre ; `logs.go` ignore le résultat de `syncIssued` à cet endroit. Correction attendue : faire échouer le contrôle après arrêt sur relecture impossible et l'intégrer au verdict de chaque passage ; témoin couvrant une connexion impossible et un `503` JSON valide.
- Livraison : commit `567ec6ea` (delta commité = delta revu `sha256:dae93215…`, preuve `review/2026-11-27-dae93215.md`), branche `aic/core-socles-techniques-04` poussée, PR https://github.com/qhuy/ai_context/pull/36 vers `claude/exciting-mayer-rfk4er` ; les deux constats majeurs ouverts y figurent sous « À corriger avant fusion ». Le crochet pre-commit avait embarqué les fiches `core/starter-local-accounts` et `core/starter-python-api` (phase `spec` → `implement`) : retirées par amend avant le push.

## 2026-11-27 — HANDOFF depuis `core/starter-go-api` (lot 05)

- `tests/unit/test-starter-api-contract.sh` : le rendu porte désormais le vrai back Go, dont `make check` démarre PostgreSQL ; le test écrit un `.env` avec un port libre avant ce `make check` (collision observée sur le port 5432 avec un autre projet du poste : `Bind for 127.0.0.1:5432 failed: port is already allocated`). Aucun changement du contrat ni de la suite.

## 2026-11-29 — Trace du lot 06 (core/starter-expo-app)

- `infra/idp/realm-app.json` devient un gabarit (`realm-app.json.jinja`) : adresse de retour native ajoutée pour `front_tech=expo` ; rendu inchangé pour les autres. Contrat OpenAPI et suite de conformité non modifiés.

## 2026-12-01 — Trace du lot 10 (core/starter-flutter-app)

- Ajout seulement, pour le front Flutter : `docs/security-baseline.md.jinja` gagne la section « Front (apps/mobile, Flutter) » (24 contrôles MASVS, `flutter_rows`), sans toucher aux lignes du back ; `infra/idp/realm-app.json.jinja` déclare l'adresse de retour `com.example.<nom>://auth/callback` aussi pour `front_tech=flutter` (même schéma que pour Expo). Contrat d'API et suite de conformité inchangés.

## 2026-12-07 — test rendu robuste

- 2026-12-07 : test `tests/unit/test-starter-api-contract.sh` rendu robuste ; le bloc « make check du rendu » démarre PostgreSQL par Docker, absent de certains postes : il est sauté sans Docker. Aucun changement de comportement du produit.

## 2026-12-10 — Allègement : recherche incrémentale dans les journaux et file glissante des variantes

- Origine : lot 1 du cadrage `.docs/frames/2026-12-10-allegement-suite-complete.md` (option « cause d'abord », validée par le mainteneur). Cause prouvée par le cadrage et confirmée par un profil CPU (`pprof`, copie hors dépôt) : sur une exécution du serveur conforme, `scanLogs` pesait 15,3 s sur 23,4 s de calcul (11,4 s pour les secrets, 3,7 s pour le passage en minuscules des données personnelles), `scanAnswers` 0,25 s, la fouille finale des métriques moins de 0,9 s (appelée une fois par passage) ; ces deux dernières ne sont donc pas modifiées.
- Ligne de performance d'origine périmée : « exec complet ≈ 1 s ; test du gabarit ≈ 40 s hors volet réel » (entrée du 2026-11-26 ci-dessus) ne vaut plus depuis les rondes de relecture qui ont ajouté la fouille des journaux après chaque contrôle ; les mesures ci-dessous la remplacent.
- `template/infra/conformance/logs.go` : `scanLogs` lit toujours les deux sorties en entier, mais une valeur déjà cherchée n'est cherchée que dans les lignes écrites depuis la lecture précédente (dernière ligne incomplète comprise) et dans leurs chaînes JSON décodées ; une valeur nouvelle est cherchée partout ; une sortie dont les lignes déjà lues ont changé est refouillée en entier ; valeur vide ou avec saut de ligne : recherche complète d'origine. `suite.go` : un champ `logSearch` dans `suite`, et `decodedStrings` découpée en `decodedLineStrings` et `appendStrings` sans changement de résultat.
- Tests Go ajoutés avant le changement, verts sur le code d'origine puis sur le nouveau (`logs_test.go`) : secret appris après avoir été écrit ; secret coupé entre deux lectures (en clair, échappé, dans la sortie d'erreur) et moitiés sur deux lignes jamais prises pour le secret ; deux sorties qui grossissent, sortie remplacée à longueur égale, tronquée, supprimée puis réécrite ; formes échappées, journal formé d'un seul document JSON sur plusieurs lignes, dernière ligne non terminée ; données personnelles sans tenir compte de la casse (accents compris) ; comparaison aléatoire à la recherche complète (300 séries, 2 585 constats dont 1 222 de données personnelles). Quatre mutations volontaires du nouveau code : trois faisaient rougir ces tests ; la quatrième, qui retire la garde `ls.lines` de `logs.go`, ne les faisait pas rougir et avait été jugée redondante à tort (correction ci-dessous, relecture indépendante).
- Test du gabarit (`tests/unit/test-starter-api-contract.sh`) : les 20 exécutions du serveur conforme et des profils partent ensemble (dossier, état et ports propres), mêmes vérifications sur chaque sortie ; la section `run` (émetteur partagé) reste en file ; variantes en file glissante `xargs -P` (défaut 32, `AIC_STARTER_WITNESS_JOBS`) ; échec si le nombre de variantes jouées diffère du nombre déclaré ou passe sous 176.
- Équivalence (hors dépôt, binaire d'origine contre nouveau, file de 16) : serveur conforme, 202 lignes `PASS`/`FAIL`/`VERDICT` identiques ; 176 variantes, 176 rouges sous l'exigence attendue dans les deux cas, 175 sur 176 identiques sur le multi-ensemble « statut, exigence, cas » et le code de sortie. L'écart restant change à chaque série (`callback-500-session-escaped`, puis `sort-unstable` et `db-down-token-detail`) et ne peut pas venir de la fouille des journaux : elle n'enregistre que sous `AUT-7` et `PRV-1`, alors que les trois écarts portent sur `SEC-3` (`callback-500-session-escaped`, `db-down-token-detail`) et sur `AUT-3` et `AUT-8` (`sort-unstable`). Ce qui est prouvé par rejeu : pour `sort-unstable`, l'échec `AUT-8` apparaît avec les deux binaires (3 fois sur 10 avec celui d'origine, 1 fois sur 10 avec le nouveau), c'est l'ordre aléatoire de la variante. Ce qui ne l'est pas : `callback-500-session-escaped` n'a reproduit l'écart avec aucun des deux binaires (20 exécutions sur 20 identiques) et `db-down-token-detail` n'a pas été rejoué. Hypothèse pour ces deux variantes, non montrée car le message `SEC-3` est tronqué : une session ou un jeton aléatoire recopié dans une erreur contient parfois une suite prise pour un détail interne (0,12 % par réponse d'après une simulation).
- Mesures (`/usr/bin/time -l conformance exec --openapi template/apps/api/openapi.yaml -- fakeserver`) : avant 42,96 s réelles et 22,60 s de calcul, 171 `PASS` (charge faible) ; après 25,32 s et 3,01 s, 171 `PASS` (charge 40). Phase des 176 variantes (nouveau binaire, poste chargé par d'autres sessions, charge 40 à 66) : file de 16 en 274 et 290 s, de 24 en 191 s, de 32 en 150 s ; binaire d'origine en file de 16 : 502 s. Test seul (`solo.sh`, horodatage par étape) : 1 539 s avant (variantes 1 014 s, conforme et profils 282 s, `make check` 198 s) ; 335 s après (variantes 150 s, conforme et profils 26 s, section `run` 23 s, `make check` 118 s).
- Relecture indépendante du lot (agent en lecture seule, même jour), verdict « go avec réserves » : aucune différence de détection entre l'ancienne recherche et la nouvelle sur 72 000 lectures aléatoires comparées à une copie mot pour mot de l'ancien code ; quatre réserves, corrigées ci-dessous.
- Garde `ls.lines` de `logs.go` : elle est nécessaire. Quand le journal entier est un seul document JSON où une clé est écrite deux fois, le décodage du document ne garde que la dernière valeur ; un secret échappé placé sous la première n'est trouvé que lorsque le journal redevient une suite de lignes, dans sa ligne décodée seule. Sans la garde, cette ligne déjà lue n'est jamais fouillée seule. Commentaire ajouté sur la garde ; test `TestScanLogsDuplicateKeyThenLines` ajouté (rouge sans la garde, vérifié par mutation).
- Tests renforcés (`logs_test.go`) : la recherche de référence du test aléatoire décode avec une copie mot pour mot de l'ancienne `decodedStrings` (`referenceDecodedStrings`) et non plus avec la fonction réécrite ; le générateur produit des documents à clé écrite deux fois autour d'une valeur déjà connue, des tableaux et objets imbriqués, et des valeurs tirées des octets déjà écrits. Deux mutations rejouées : garde retirée et décodage qui oublie des éléments de tableau, toutes deux détectées par `TestScanLogsMatchesFullSearch` (la seconde ne l'était pas avant l'ajout des tableaux). Constat laissé tel quel : `TestScanLogsSecretCutBetweenTwoReadings` et `TestScanLogsPersonalDataIgnoresCase` ne détectent seuls aucune des douze mutations du relecteur ; ils documentent des cas, la détection repose sur le test aléatoire.
- Test du gabarit : un code de sortie absent n'est plus pris pour l'échec attendu (`rc_failed` exige un nombre non nul ; huit vérifications concernées).
- Restes Docker : le test laissait un projet Compose (conteneur PostgreSQL, réseau, volume) à chaque passage, car son nettoyage ne visait que le volet réel, et trois volumes de cache Node créés hors Compose par les Makefile de `apps/web` et `packages/api-client`. Constaté le 2026-12-10 : 25 projets et 95 volumes accumulés depuis le 2026-12-03, jusqu'au refus de Docker de créer un réseau (« all predefined address pools have been fully subnetted »), supprimés avec l'accord du mainteneur. Le test retire désormais ce qu'il a créé (projet Compose avec ses volumes, puis les trois volumes par leur nom exact), en fin de test comme sur échec, et échoue s'il reste un conteneur, un réseau ou un volume du projet rendu.
- Volet réel (`AIC_STARTER_LIVE=1`) : il échouait à « échange Authorization Code + PKCE échoué pour alice », sans lien avec ce lot. Cause prouvée hors test : depuis `0234c55e` (2026-11-28), le fournisseur d'identité publie ses adresses sous `http://localhost:<port>` (`--hostname` de `infra/compose.yaml`) ; le test demandait la page de connexion par `127.0.0.1`, le formulaire renvoyait vers `localhost`, et les cookies de session ne suivaient pas (`cookie_not_found` dans le journal de Keycloak, réponse 400). L'échange passe désormais par `localhost`. Les tests des socles Go, .NET et Python utilisent déjà `localhost` : pas d'autre occurrence.
- Vérification après corrections (poste du mainteneur, 16 cœurs, d'autres sessions actives) : `go vet ./... && go test -count=1 ./...` et `gofmt -l .` verts dans `template/infra/conformance` ; test seul sept fois vert d'affilée (`solo.sh`, 331 à 356 s), aucun conteneur, réseau ni volume du projet rendu après chaque passage ; `AIC_STARTER_LIVE=1` vert en 423 s (échange PKCE réel d'alice et de carol) ; `check-dogfood-drift.sh` et `check-feature-docs.sh --strict core/starter-api-contract` verts.
- Suite complète `bash tests/run-unit-tests.sh --quiet`, trois fois d'affilée : 143 tests verts en 623 s, 639 s et 605 s (référence du 2026-12-09 : 1 573 s). Dans la suite, ce test dure 378 à 427 s. Le critère « moins de dix minutes » du cadrage est manqué de 5 à 39 s par ce lot seul : la suite est maintenant bornée par `test-starter-engine` (500 à 534 s), qui démarre environ 100 s après le début ; l'ordre de départ des tests longs relève du lot 2 (`quality/gate-rapide`).

## 2026-12-15 — Go 1.27.5 (porteur `core/starter-go-api`)

- `infra/conformance/Makefile` : image de repli `golang:1.27.5-alpine`, passé de Go 1.27.4 à 1.27.5 : `govulncheck` refuse 1.27.4 (cinq failles de la bibliothèque standard). Décision et preuve dans `core/starter-go-api` (2026-12-15) ; `tests/unit/test-starter-api-contract.sh` vert.

## 2026-12-16 10:45 — DONE

### Evidence
- Build : `bash tests/smoke-test.sh` ✅ (rendus du gabarit)
- Tests : `tests/unit/test-starter-api-contract.sh`, rejoué par la suite complète exigée avant le commit de clôture
- Revue du delta : `starter-api-contract/review/2026-12-16-268e75af.md` (codex, go avec réserves ; les deux contrôles que son bac à sable n'a pas pu lancer sont verts hors bac à sable)
- Non-régression : la clôture n'est commitée que sur `BASELINE: ok`

### Résumé livré
- Contrat OpenAPI 3.1 partagé, suite de conformité en boîte noire, serveur factice et témoins (PR #66, sur `main`).
- La recherche incrémentale dans les journaux (`074302be`) et Go 1.27.5 (`1cbd141c`) ne sont que sur la branche `ccr-903b811a-vbuab1` ; ils rejoindront `main` avec la demande de fusion 79.

### Commit suggéré
docs(core): clôturer la fiche starter-api-contract

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-starter-api-contract.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-27 — Premier passage complet sous Windows (core/aic-shell-windows-arguments)

- Le volet Docker du test demande des conteneurs Linux : la machine Windows de GitHub a un Docker limité aux conteneurs Windows.
- Serveur factice construit avec l'extension que Go attend sous Windows.
- La suite de conformité refusait tout back sous Windows, même conforme : Windows n'a pas de SIGTERM, et un refus de connexion y
  porte un autre numéro (10061). Elle demande maintenant l'arrêt par CTRL_BREAK, dans un groupe de processus propre au back, et
  reconnaît ce numéro. Code séparé par système : `process_windows.go`, `process_other.go`. Comportement inchangé ailleurs.
- Confirmé sous Windows : le serveur conforme passe la suite avec les deux émetteurs. Deux défauts volontaires (journal effacé pendant l'arrêt) n'existent pas sous Windows, qui refuse d'effacer un fichier ouvert ; le test les retire là seulement, et nomme maintenant tous les défauts non détectés, pas seulement le premier.

## 2026-12-27 — Connexion trop lente pour un jeton de deux secondes

- Sur Ubuntu, `make check` d'un projet .NET a échoué une fois : `AUT-6 web-access-token-checked`, réussi avec un émetteur, échoué
  avec l'autre. Ce cas ouvre des sessions dont le jeton dure deux secondes ; si la machine ralentit pendant la connexion, le jeton
  expire avant la fin et le back a raison de fermer la session.
- Reproduit en retardant la connexion de 2,1 s : rouge avant, vert après. Que ce soit la cause sur GitHub reste une hypothèse, car
  le rapport affiché n'en montrait pas la ligne.
- Une connexion qui a pris une seconde ou plus est recommencée, deux fois au plus. Un back qui refuse aussitôt échoue toujours.
