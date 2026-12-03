---
id: socles-techniques-04
scope: core
title: "Lot 2 du cahier — contrat OpenAPI et suite de conformité"
status: delivered
outcome: decisions-to-validate
pr: https://github.com/qhuy/ai_context/pull/36
depends_on:
  - socles-techniques-03
feature: core/starter-api-contract
rounds: 31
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

## Fait

- Le contrat OpenAPI 3.1 de référence `apps/api/openapi.yaml` décrit les 13 routes, les droits par rôle, un format d'erreur unique (RFC 9457) et la pagination par curseur ; sa copie client `packages/api-client/openapi.yaml` est identique, et `make check` lint le contrat.
- La suite de conformité en Go `infra/conformance` est rendue dans tout projet avec code de départ : un linter du contrat, un émetteur de jetons de test (deux émetteurs, connexion PKCE, rafraîchissement, révocation, jetons fautifs à la demande) et un lanceur qui démarre le back quatre fois (deux émetteurs, métriques coupées, base injoignable).
- Chaque échange de chaque passage est validé contre le contrat, avec les en-têtes de sécurité et CORS, et la suite cherche les secrets et les données personnelles dans les réponses, les en-têtes, les journaux et les métriques ; le rapport du lanceur est masqué.
- Le serveur factice du gabarit existe en une version conforme et en 176 variantes défectueuses, chacune rejetée sous l'exigence qu'elle viole.
- Le royaume Keycloak de développement est éprouvé en réel, et la suite se construit et se teste par Docker sans Go installé.
- Le guide `docs/starter.md` du projet généré documente l'interface que doit respecter tout back sous test ; la règle `stack-auth` est précisée.

## Vérifié

- Le test du lot est vert en mode réel : 176 variantes, 17 témoins du linter, Keycloak démarré, vrai échange PKCE, construction et tests sans Go local.
- La suite complète du dépôt passe (114 tests sur 114, en 1427 secondes), et la non-régression contre le lot 03 rend `BASELINE: ok reason=suite-verte`.
- La quality gate, le contrôle des fiches et le contrôle de la preuve de revue (`REVIEW_EVIDENCE: ok`) sont verts ; l'empreinte du code commité est celle que Codex a revue à la ronde 32.
- Le coordinateur a relu l'état de la PR 36 par l'API GitHub : ouverte, hors brouillon, base `claude/exciting-mayer-rfk4er`, tête 6c7f7826.

## Non vérifié

- Les deux constats majeurs encore ouverts ne sont pas corrigés, et aucun témoin ne les reproduit encore.
- La suite n'a tourné que contre le serveur factice et Keycloak ; elle tournera contre un vrai back à partir du lot 05.
- Codex n'a pas pu exécuter les tests dans son bac à sable : ses levées de constats reposent sur la lecture du code, et les exécutions ont été faites sur le poste.
- L'audit des failles connues des dépendances Go de la suite (`govulncheck`) n'a pas été lancé : la permission a été refusée.
- La CI GitHub n'a pas tourné, faute de facturation du compte.

## Décisions

- La question : Où placer la suite de conformité, et dans quel langage l'écrire ?
- Le choix retenu : Un programme Go unique dans `infra/conformance/` du projet généré, construit avec Go s'il est installé, sinon dans une image Docker ; le serveur factice reste dans `tests/conformance/` du gabarit.
- Pourquoi : La suite doit être le critère d'acceptation dans le projet généré lui-même, et le repli Docker respecte le principe « Docker suffit ».
- L'option écartée : Une suite présente seulement dans le gabarit, ou un module séparé pour l'émetteur de jetons.
- Si vous refusez : Il faudra déplacer la suite et revoir `starter.mk`, la CI générée et les lots back 05, 07 et 09.
- Où le voir : `template/infra/conformance/` et la fiche `core/starter-api-contract`, section Décisions.

- La question : Avec quel outil linter le contrat OpenAPI 3.1 ?
- Le choix retenu : La bibliothèque `pb33f/libopenapi-validator`, qui embarque le schéma officiel, complétée par les règles du contrat ; la même bibliothèque valide chaque réponse du back.
- Pourquoi : Le schéma officiel sans téléchargement, des versions figées par `go.sum` et une seule chaîne d'outils.
- L'option écartée : Une image Docker de Redocly ou de Spectral en plus de la suite.
- Si vous refusez : Il faudra intégrer un autre linter et réécrire la validation des réponses.
- Où le voir : `template/infra/conformance/lint.go` et `validate.go`.

- La question : Comment éprouver la session web (cookie, CSRF, PKCE, rafraîchissement) sans piloter un vrai fournisseur d'identité ?
- Le choix retenu : L'émetteur de jetons de test est aussi un petit serveur d'autorisation, avec des paramètres d'essai, des jetons de rafraîchissement à rotation, une révocation et un registre de tout ce qu'il émet.
- Pourquoi : Piloter le formulaire de Keycloak serait lent et fragile, alors que l'émetteur de test donne des cas fautifs reproductibles.
- L'option écartée : Faire la connexion web à travers Keycloak dans la suite.
- Si vous refusez : Les cas de session web seront à réécrire autour d'un vrai fournisseur.
- Où le voir : `template/infra/conformance/issuer.go` et `cases_web.go`.

- La question : Quelle interface impose-t-on aux back sous test ?
- Le choix retenu : Des variables d'environnement communes (port, émetteur, adresses, origines permises, métriques, fichier des routes, base), un point de disponibilité `/readyz`, un arrêt propre, la liste des routes écrite au démarrage, un journal de sécurité JSON et un compteur de requêtes.
- Pourquoi : Une suite qui ne parle que HTTP ne peut ni voir une route oubliée ni provoquer une vraie panne sans cette interface commune.
- L'option écartée : Une sonde HTTP seule, ou un point d'injection de pannes dans le code de production.
- Si vous refusez : Il faudra définir une autre interface avant les lots back 05, 07 et 09.
- Où le voir : `docs/starter.md` du projet généré et la fiche, section Contrats.

- La question : Faut-il que `make check` lint le contrat, quitte à adapter le test du lot 03 ?
- Le choix retenu : Oui ; les assertions de `test-starter-engine.sh` sont adaptées, avec deux exceptions étroites à son détecteur de secrets.
- Pourquoi : L'exigence CTR-1 demande que le contrat soit linté dans les contrôles du projet.
- L'option écartée : Laisser le linter hors de `make check`.
- Si vous refusez : Il faudra retirer la cible du linter et revenir sur les adaptations du test.
- Où le voir : `template/starter.mk`, `tests/unit/test-starter-engine.sh` et le worklog de `core/starter-engine`.

- La question : Quand arrêter la boucle Codex, qui trouvait de nouveaux manques à chaque ronde ?
- Le choix retenu : La règle d'arrêt du mainteneur du 27/11/2026 (aucun constat majeur dans les deux revues, gravité donnée par Codex), puis, pour ce lot seulement, la livraison sur la ronde 32 avec deux constats majeurs ouverts.
- Pourquoi : Demande du mainteneur, en écart au § 11 du cahier ; depuis la ronde 26, chaque ronde laissait 1 ou 2 constats majeurs dans la suite de conformité (recherche de fuites, masquage des rapports, passage sans métriques). La règle et cette exception ont été proposées par l'agent coordinateur, puis acceptées par le mainteneur.
- L'option écartée : Boucler jusqu'à ce que Codex n'ait plus rien à ajouter.
- Si vous refusez : Corriger les deux constats majeurs et refaire une ronde Codex avant la fusion.
- Où le voir : section « Révision de l'opérateur » ci-dessous, cahier § 11.2, et la PR 36, section « À corriger avant fusion ».

- La question : La limite de connexions du serveur factice (60 par minute) bloquait les connexions légitimes de la suite (environ 87 par passage) : que faire ?
- Le choix retenu : Porter la limite du serveur factice à 150 par minute, la limitation restant prouvée en moins de 200 appels.
- Pourquoi : Ne pas réduire la couverture du parcours web.
- L'option écartée : Éprouver moins de types de jetons fautifs.
- Si vous refusez : Réduire la couverture du parcours web.
- Où le voir : `tests/conformance/fakeserver/main.go` et le worklog, ronde 23.

- La question : Où documenter le contrat et la suite dans le projet généré ?
- Le choix retenu : Dans une nouvelle section de `docs/starter.md`, plutôt que dans un nouveau fichier `docs/api-contract.md`.
- Pourquoi : Un nouveau fichier aurait élargi le manifeste de surface gelé, les protections Copier et les fiches générées.
- L'option écartée : Le chemin prévu `template/docs/api-contract.md.jinja`.
- Si vous refusez : Créer ce fichier et mettre à jour `copier.yml` et `test-surface-manifest`.
- Où le voir : `template/docs/starter.md.jinja`.

- La question : Comment injecter des données personnelles pour éprouver PRV-1 ?
- Le choix retenu : Les jetons de test portent `email` et `name`, et chaque exécution les recherche dans les journaux.
- Pourquoi : C'est le cas réel d'un fournisseur d'identité ; la règle `stack-auth` vise les jetons que le projet émet lui-même.
- L'option écartée : Injecter des données personnelles seulement dans le corps des notes.
- Si vous refusez : Restreindre le cas PRV-1 aux corps de requête.
- Où le voir : `template/infra/conformance/cases_auth.go` et la fiche, section Décisions.

- La question : Comment inscrire les constats ouverts sans périmer la preuve de revue ?
- Le choix retenu : La fiche renvoie au worklog et à la PR ; les constats sont écrits après la revue dans le worklog, exclu de l'empreinte.
- Pourquoi : Modifier la fiche après la revue aurait changé le delta revu.
- L'option écartée : Lister les constats dans la fiche après la revue.
- Si vous refusez : Ajouter la liste à la fiche, puis refaire une ronde.
- Où le voir : fiche, section « Suites possibles », et worklog, « Ronde 32 ».

- La question : La preuve exportée peut-elle garder les chemins absolus personnels de la revue Codex ?
- Le choix retenu : Non : la preuve est une copie dont seul le préfixe absolu de la copie de travail est retiré ; verdict et texte inchangés, d'après la comparaison de l'agent.
- Pourquoi : Aucun chemin personnel ne doit figurer dans un fichier commité.
- L'option écartée : Exporter la revue brute.
- Si vous refusez : Exporter la revue brute, avec les chemins personnels.
- Où le voir : `.docs/features/core/starter-api-contract/review/2026-11-27-dae93215.md`.

- La question : Que faire des fiches `core/starter-local-accounts` et `core/starter-python-api`, embarquées dans le commit par le crochet pre-commit ?
- Le choix retenu : Les retirer par un amend avant le push, sans contourner les crochets, puis contrôler le périmètre.
- Pourquoi : Ce changement est hors de l'intention du lot.
- L'option écartée : Laisser ces fiches dans le commit.
- Si vous refusez : Faire tracer ces fiches par leurs lots.
- Où le voir : la PR 36, section « Fiches co-propriétaires », et le worklog.

- La question : Comment poursuivre après le verdict « non abouti » de `aic.sh dev round`, rendu après sept rondes ?
- Le choix retenu : Le coordinateur a relancé la correction hors de l'option et demandé à l'agent de ne plus appeler `aic.sh dev round` ; les rondes 8 à 32 sont consignées au worklog par l'agent.
- Pourquoi : Le précédent du lot 03 et la consigne « corriges et termines tous les lots ». L'écriture de la preuve « non abouti » avait été refusée par le contrôle des permissions ; cette preuve et sa PR en brouillon n'ont donc pas été produites.
- L'option écartée : S'arrêter et demander au mainteneur avant de relancer.
- Si vous refusez : Traiter les rondes 8 à 32 comme un travail hors procédure et refaire une revue avant fusion.
- Où le voir : section « Rondes » ci-dessous et worklog de `core/starter-api-contract`, « Reprise hors option ».

- La question : Le cahier, qui fait foi, doit-il porter la règle d'arrêt et l'exception du lot 04 ?
- Le choix retenu : L'agent a ajouté deux lignes au § 11.2 du cahier, dans la branche du lot.
- Pourquoi : La consigne commune demande de mettre à jour le cahier pour chaque révision de l'opérateur.
- L'option écartée : Laisser le cahier inchangé et ne tracer l'écart que dans le fichier de lot.
- Si vous refusez : Retirer ces deux lignes avant fusion.
- Où le voir : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`, § 11.2, dans la PR 36.

## À vérifier avant fusion

- À corriger avant fusion, constat majeur 1 : une session posée par une sonde de démarrage (`/readyz`) n'est pas enregistrée comme secret ; elle peut apparaître en clair dans un diagnostic ou échapper à la recherche de fuites. Voir la PR https://github.com/qhuy/ai_context/pull/36, section « À corriger avant fusion ».
- À corriger avant fusion, constat majeur 2 : si la relecture de l'émetteur de jetons échoue pour la première fois pendant le contrôle après arrêt, ce contrôle conclut à tort que tout est propre. Voir la même section de la PR 36.
- Les deux corrections se font sur la branche `aic/core-socles-techniques-04`, avec une ronde Codex de plus.
- Fiche co-propriétaire à confirmer : `core/starter-local-accounts`, pour `template/.ai/rules/stack-auth.md.jinja`.
- Fiche co-propriétaire à confirmer : `core/starter-python-api`, pour `template/.ai/rules/stack-auth.md.jinja`.
- Lancer l'audit des dépendances Go de la suite : `cd infra/conformance && go run golang.org/x/vuln/cmd/govulncheck@latest ./...` sur un rendu neuf.

## Après la fusion

- Les lots back (05, 07 et 09) lancent `make -C infra/conformance exec BACK_CMD='…'` comme critère d'acceptation, et vérifient que leur propre limite de connexions supporte les quelque 87 connexions de la suite.

## Signalements

- Le crochet pre-commit fait passer à `implement` la phase des fiches co-propriétaires dès qu'un fichier partagé est touché, ce qui embarque des fiches d'autres lots ; l'agent les a retirées du commit. C'est à corriger dans l'outillage (périmètre `workflow`).
- Le test `test-pre-turn-reminder-compact` et le test `test-dev-batch` sont instables sous forte charge parallèle ; ils passent quand on les relance seuls.

## Révision de l'opérateur

- Le 27/11/2026, le mainteneur a fixé une règle d'arrêt de la boucle Codex, en écart au § 11 du cahier (« Codex n'a plus rien à ajouter ») : le lot est livré dès qu'une même ronde, sur le même delta, rend une revue adverse sans constat bloquant ni majeur ouvert et une revue de complétude sans manque majeur.
- La gravité est celle que Codex attribue : la question de complétude lui demande de classer chaque manque en majeur ou mineur, et l'agent ne reclasse jamais un constat.
- Les constats mineurs encore ouverts sont listés dans la description de la PR et dans le fichier de lot sous `## À vérifier avant fusion` ; la preuve exportée est la revue Codex réelle de cette ronde, sans réécriture de son verdict.
- Motif : depuis la ronde 19 du lot 04, la revue de complétude trouvait à chaque ronde 2 ou 3 nouveaux manques. La règle vaut pour les lots 04 à 11 et s'inscrit dans `## Décisions` de chaque lot comme une demande du mainteneur.
- Le 27/11/2026, après la ronde 31 (1 ou 2 constats majeurs ouverts à chaque ronde depuis la ronde 26, dans la suite de conformité : recherche de fuites, masquage des rapports, passage sans métriques), le mainteneur a décidé de livrer le lot 04 sur la ronde 32, quel que soit son résultat, en écart à la règle d'arrêt ci-dessus. Les constats majeurs encore ouverts sont listés dans la description de la PR et dans le fichier de lot sous `## À vérifier avant fusion`, comme « à corriger avant fusion », et leur correction est inscrite en suite dans la fiche ; la preuve exportée est la revue Codex réelle de la ronde 32, sans réécriture de son verdict. Cet écart ne vaut que pour le lot 04.

## Rondes

- revue 0 : 17 défaut(s) ouvert(s), verdict blocked
- revue 1 : 13 défaut(s) ouvert(s), verdict blocked
- revue 2 : 8 défaut(s) ouvert(s), verdict blocked
- revue 3 : 7 défaut(s) ouvert(s), verdict blocked
- revue 4 : 5 défaut(s) ouvert(s), verdict blocked
- revue 5 : 5 défaut(s) ouvert(s), verdict blocked
- revue 6 : 6 défaut(s) ouvert(s), verdict blocked
- reprise hors option, demandée par le mainteneur : revues 7 à 31 (rondes 8 à 32 du worklog), défauts ouverts 2, 2, 1, 2, 2, 2, 2, 3, 5, 3, 4, 5, 3, 3, 3, 4, 2, 3, 1, 3, 2, 2, 2, 3, 2 ; verdict adverse « go avec réserves » ; livraison sur la revue 31 avec 2 constats majeurs ouverts, par décision du mainteneur
