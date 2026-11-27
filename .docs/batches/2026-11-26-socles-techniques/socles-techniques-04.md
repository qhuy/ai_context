---
id: socles-techniques-04
scope: core
title: "Lot 2 du cahier — contrat OpenAPI et suite de conformité"
status: running
depends_on:
  - socles-techniques-03
feature: core/starter-api-contract
rounds: 6
tracking_pr: https://github.com/qhuy/ai_context/pull/23
---

# Lot 2 du cahier — contrat OpenAPI et suite de conformité

Lot 04 du chantier `2026-11-26-socles-techniques`, fiche `core/starter-api-contract`, périmètre `core`, branche de lot `aic/core-socles-techniques-04`.

## Couverture

- `core/starter-api-contract#attendu-1` : CTR-1 : `apps/api/openapi.yaml` décrit toutes les routes, les schémas, les erreurs et les droits requis, et le fichier est le même pour Go, .NET et Python.
- `core/starter-api-contract#attendu-2` : CTR-2 : (profil `full`) les routes de référence sont décrites : `GET /healthz`, `GET /readyz`, `GET /v1/me`, `DELETE /v1/me`, `GET` et `POST /v1/notes`, `GET
- `core/starter-api-contract#attendu-3` : CTR-3 : le contrat impose la pagination par curseur, un tri stable, une forme d'erreur unique et des codes d'erreur énumérés.
- `core/starter-api-contract#attendu-4` : CTR-4 : la suite de conformité se lance contre une URL et son verdict constitue le critère d'acceptation de tout socle back.
- `core/starter-api-contract#attendu-5` : AUT-1 : la suite répond `401` pour un jeton absent, expiré, mal signé, d'un mauvais émetteur, d'une mauvaise audience ou d'algorithme `none`.
- `core/starter-api-contract#attendu-6` : AUT-2 : un test d'inventaire parcourt toutes les routes de l'OpenAPI en anonyme et vérifie que toute route non déclarée publique répond `401`.
- `core/starter-api-contract#attendu-7` : AUT-3 : un droit insuffisant donne `403` et la ressource d'un autre utilisateur est refusée.
- `core/starter-api-contract#attendu-8` : AUT-4 : la première requête valide enregistre l'utilisateur (clé : émetteur + sujet), `GET /v1/me` le renvoie et `DELETE /v1/me` supprime le compte.
- `core/starter-api-contract#attendu-9` : AUT-6 : la conformité « web » constate que le cookie de session n'est pas lisible par JavaScript et qu'une requête modifiante sans jeton CSRF est refusée.
- `core/starter-api-contract#attendu-10` : AUT-7 : la suite déclenche la limitation de débit sur les endpoints sensibles et, après chaque scénario, lit le fichier désigné par `CONFORMANCE_LOG_FILE`
- `core/starter-api-contract#attendu-11` : PRV-1 (journaux) : après chaque scénario, la suite lit le même fichier et y cherche toute donnée personnelle injectée par le scénario (adresse e-mail, nom
- `core/starter-api-contract#attendu-12` : Profils : `CONFORMANCE_PROFILE=full` (défaut) exige toutes les routes de CTR-2 ; `core` exige santé, `/v1/me` et `/auth/*` web, sans `/v1/notes`. L'inventaire
- `core/starter-api-contract#attendu-13` : AUT-8 : la suite est rejouée avec deux émetteurs différents ; le résultat est identique.
- `core/starter-api-contract#attendu-14` : Émetteur de jetons de test : il produit à la demande un jeton valide, expiré, mal signé, d'émetteur ou d'audience erronés, d'algorithme `none`, avec les r
- `core/starter-api-contract#attendu-15` : Fournisseur d'identité de développement : il démarre en conteneur avec `make dev`, avec des utilisateurs et rôles d'essai.
- `core/starter-api-contract#validation-1` : CTR-1 : validation du fichier par un linter OpenAPI 3.1 et test qui compare chaque route de l'OpenAPI à l'inventaire de la suite ; un écart échoue.
- `core/starter-api-contract#validation-2` : CTR-2 : test qui vérifie, selon le profil, la présence des treize routes (`full`) ou des routes sans notes (`core`) de référence et de leurs droits dans l'O
- `core/starter-api-contract#validation-3` : CTR-3 : cas de conformité sur curseur invalide, tri stable sur deux appels, forme d'erreur et code énuméré.
- `core/starter-api-contract#validation-4` : CTR-4 : la suite tourne contre un serveur factice minimal fourni avec le test, vert sur la version conforme, rouge sur chaque variante défectueuse (témoin).
- `core/starter-api-contract#validation-5` : AUT-1 : six cas de conformité (jeton absent, expiré, mal signé, mauvais émetteur, mauvaise audience, algorithme `none`), tous attendus en `401`.
- `core/starter-api-contract#validation-6` : AUT-2 : test d'inventaire anonyme ; témoin : une route publique non déclarée fait échouer le test.
- `core/starter-api-contract#validation-7` : AUT-3 : cas `403` pour droit insuffisant et refus sur ressource d'un autre utilisateur, avec deux identités de test.
- `core/starter-api-contract#validation-8` : AUT-4 : cas d'enregistrement à la première requête, lecture et suppression via `/v1/me`.
- `core/starter-api-contract#validation-9` : AUT-6 : cas « web » : lecture du cookie impossible côté script, requête modifiante sans jeton CSRF refusée.
- `core/starter-api-contract#validation-10` : AUT-7 : cas de déclenchement de `429` et recherche de jeton dans le fichier `CONFORMANCE_LOG_FILE` ; témoin : la suite tourne contre le serveur factice avec u
- `core/starter-api-contract#validation-11` : AUT-8 : exécution de la suite avec deux émetteurs configurés, résultats identiques.
- `core/starter-api-contract#validation-12` : Émetteur de jetons et fournisseur d'identité : test unitaire de chaque type de jeton produit et démarrage du conteneur de développement sur un rendu neuf.
- `core/starter-api-contract#validation-13` : SEC-1, SEC-3, SEC-4, OBS-1, PRV-1 : cas de conformité présents dans la suite (entrée invalide et champ inconnu, corps d'erreur sans détail interne, en-tête
- `core/starter-api-contract#validation-14` : Profils : serveur factice sans notes, suite verte en `core` et rouge en `full` sur ce même serveur ; serveur factice complet vert en `full`.

## Révision de l'opérateur

- Le 27/11/2026, le mainteneur a fixé une règle d'arrêt de la boucle Codex, en écart au § 11 du cahier (« Codex n'a plus rien à ajouter ») : le lot est livré dès qu'une même ronde, sur le même delta, rend une revue adverse sans constat bloquant ni majeur ouvert et une revue de complétude sans manque majeur.
- La gravité est celle que Codex attribue : la question de complétude lui demande de classer chaque manque en majeur ou mineur, et l'agent ne reclasse jamais un constat.
- Les constats mineurs encore ouverts sont listés dans la description de la PR et dans le fichier de lot sous `## À vérifier avant fusion` ; la preuve exportée est la revue Codex réelle de cette ronde, sans réécriture de son verdict.
- Motif : depuis la ronde 19 du lot 04, la revue de complétude trouvait à chaque ronde 2 ou 3 nouveaux manques, de plus en plus à la marge. La règle vaut pour les lots 04 à 11 et s'inscrit dans `## Décisions` de chaque lot comme une demande du mainteneur.
- Le 27/11/2026, après la ronde 31 (1 ou 2 constats majeurs ouverts à chaque ronde depuis la ronde 26, tous dans les chemins d'échec de la suite de conformité), le mainteneur a décidé de livrer le lot 04 sur la ronde 32, quel que soit son résultat, en écart à la règle d'arrêt ci-dessus. Les constats majeurs encore ouverts sont listés dans la description de la PR et dans le fichier de lot sous `## À vérifier avant fusion`, comme « à corriger avant fusion », et leur correction est inscrite en suite dans la fiche ; la preuve exportée est la revue Codex réelle de la ronde 32, sans réécriture de son verdict. Cet écart ne vaut que pour le lot 04.

## Rondes

- revue 0 : 17 défaut(s) ouvert(s), verdict blocked
- revue 1 : 13 défaut(s) ouvert(s), verdict blocked
- revue 2 : 8 défaut(s) ouvert(s), verdict blocked
- revue 3 : 7 défaut(s) ouvert(s), verdict blocked
- revue 4 : 5 défaut(s) ouvert(s), verdict blocked
- revue 5 : 5 défaut(s) ouvert(s), verdict blocked
- revue 6 : 6 défaut(s) ouvert(s), verdict blocked
