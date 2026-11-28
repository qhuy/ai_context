---
id: socles-techniques-05
scope: core
title: "Lot 3 du cahier — socle back Go"
status: delivered
outcome: decisions-to-validate
pr: https://github.com/qhuy/ai_context/pull/38
depends_on:
  - socles-techniques-04
feature: core/starter-go-api
rounds: 5
tracking_pr: https://github.com/qhuy/ai_context/pull/23
---

# Lot 3 du cahier — socle back Go

Lot 05 du chantier `2026-11-26-socles-techniques`, fiche `core/starter-go-api`, périmètre `core`, branche de lot `aic/core-socles-techniques-05`.

## Couverture

- `core/starter-go-api#attendu-1` : Pile (§ 7) : bibliothèque standard HTTP, `pgx` + `sqlc`, `goose`, `slog`, `golang-jwt` avec cache de clés, binaire statique, image distroless.
- `core/starter-go-api#attendu-2` : Contenu minimal (§ 7) : le socle contient tout ce que liste la section Périmètre, du chargement de configuration validée à l'image de production.
- `core/starter-go-api#attendu-3` : ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-go.md.
- `core/starter-go-api#attendu-4` : ARC-2 : les frontières de domaines sont verrouillées par un contrôle statique d'imports propre à Go qui échoue en CI.
- `core/starter-go-api#attendu-5` : ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable.
- `core/starter-go-api#attendu-6` : ARC-4 : le module `notes` traverse toutes les couches (créer, lire, lister paginé, modifier, supprimer, cloisonné par propriétaire) et sert de modèle docum
- `core/starter-go-api#attendu-7` : AUT-1 : chaque jeton est validé (signature par clés publiques en cache avec rotation, émetteur, audience, expiration, liste blanche d'algorithmes) ; jeton ab
- `core/starter-go-api#attendu-8` : AUT-2 : toute route non déclarée publique exige un utilisateur authentifié.
- `core/starter-go-api#attendu-9` : AUT-3 : les droits sont vérifiés côté serveur par endpoint, rôles ou permissions lus dans le jeton ; droit insuffisant donne `403` et la ressource d'un aut
- `core/starter-go-api#attendu-10` : AUT-4 : l'utilisateur est enregistré à sa première requête valide (clé : émetteur + sujet) ; `GET /v1/me` le renvoie et `DELETE /v1/me` supprime son compt
- `core/starter-go-api#attendu-11` : AUT-6 : le back porte la session web par cookie `HttpOnly; Secure; SameSite` avec protection CSRF et expose `GET /auth/login`, `GET /auth/callback`, `POST /auth
- `core/starter-go-api#attendu-12` : AUT-7 : les endpoints sensibles sont limités en débit ; le journal de sécurité ne contient ni jeton ni donnée personnelle.
- `core/starter-go-api#attendu-13` : AUT-8 : changer de fournisseur d'identité ne demande que de la configuration (trois variables d'environnement).
- `core/starter-go-api#attendu-14` : SEC-1 : les entrées sont validées à la frontière, leur taille est bornée et les champs inconnus sont refusés sur les entrées publiques.
- `core/starter-go-api#attendu-15` : SEC-2 : l'accès aux données est toujours paramétré ; aucun SQL n'est construit par concaténation.
- `core/starter-go-api#attendu-16` : SEC-3 : les erreurs sortent en `application/problem+json` stable, sans détail interne.
- `core/starter-go-api#attendu-17` : SEC-4 : en-têtes de sécurité et CORS sur liste blanche sont gérés en un seul endroit.
- `core/starter-go-api#attendu-18` : SEC-5 : aucun secret dans le dépôt, l'image ou l'application ; `.env.example` sans valeur réelle.
- `core/starter-go-api#attendu-19` : SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI.
- `core/starter-go-api#attendu-20` : SEC-7 : l'image de production est minimale, tourne sans privilège et supporte un système de fichiers en lecture seule.
- `core/starter-go-api#attendu-21` : SEC-8 : chaque exigence OWASP ASVS applicable au back (niveau 2 visé) pointe vers son test ou est marquée « à la charge du projet » dans `docs/security-bas
- `core/starter-go-api#attendu-22` : MOD-1 : ajouter un domaine = copier le module d'exemple, procédure écrite en une page.
- `core/starter-go-api#attendu-23` : REU-1 : les briques transverses (erreurs, pagination, validation, transaction) existent une seule fois.
- `core/starter-go-api#attendu-24` : MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement.
- `core/starter-go-api#attendu-25` : MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique des dépendances générée.
- `core/starter-go-api#attendu-26` : MNT-3 : le `README.md` du socle explique démarrer, structure, ajouter une feature, variables, déployer et retirer l'exemple.
- `core/starter-go-api#attendu-27` : PRF-1 : le back est prêt en moins de une seconde et s'arrête proprement sur signal.
- `core/starter-go-api#attendu-28` : PRF-2 : aucune requête dans une boucle sur les listes, pagination obligatoire, index présents.
- `core/starter-go-api#attendu-29` : PRF-3 : l'image de production fait moins de 30 Mo ; la mémoire au repos est mesurée et la valeur consignée comme référence.
- `core/starter-go-api#attendu-30` : PRF-5 : après un redémarrage entre deux requêtes, la session reste valide.
- `core/starter-go-api#attendu-31` : DAT-1 : les migrations sont versionnées, rejouables et exécutées dans une étape séparée du démarrage.
- `core/starter-go-api#attendu-32` : DAT-2 : les tests d'intégration tournent contre une vraie base PostgreSQL, isolés et rejouables.
- `core/starter-go-api#attendu-33` : OBS-1 : journaux structurés avec identifiant de requête propagé, endpoints de santé et de disponibilité, métriques de base exposées et désactivables.
- `core/starter-go-api#attendu-34` : EXP-1 : un `Dockerfile` de production et un guide de déploiement pour un hébergement à l'usage existent ; les variables sont documentées dans `.env.example`
- `core/starter-go-api#attendu-35` : PRV-1 : les données personnelles sont minimales, la suppression de compte est effective, rien de personnel dans les journaux.
- `core/starter-go-api#attendu-36` : QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests unitaires, tests d'intégration, conformité, construction et vulnér
- `core/starter-go-api#attendu-37` : QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de l'authentification, seuil imposé en CI.
- `core/starter-go-api#attendu-38` : QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction.
- `core/starter-go-api#attendu-39` : CTR-4 : la suite de conformité du lot 2 est verte contre ce back.
- `core/starter-go-api#validation-1` : `remove-example` par variante : rendu back seul, `packages/api-client` absent, `make remove-example` puis `make check` verts sans créer de client ; rendu paire
- `core/starter-go-api#validation-2` : Pile (§ 7) : `make check` sur un rendu neuf `back_tech=go`, `starter_code=true`, construit le socle avec les outils imposés et les versions figées.
- `core/starter-go-api#validation-3` : Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée (configuration, middlewares, erreurs, `users`, `notes`, santé, mi
- `core/starter-go-api#validation-4` : ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset.
- `core/starter-go-api#validation-5` : ARC-2 : contrôle d'imports Go qui échoue en CI sur toute dépendance interdite entre domaines ; test témoin qui introduit une violation de frontière et vér
- `core/starter-go-api#validation-6` : ARC-3 : revue et contrôle statique sur l'absence de variable globale mutable ; test du point d'entrée unique.
- `core/starter-go-api#validation-7` : ARC-4 : présence du module `notes` et de ses tests sur toutes les couches.
- `core/starter-go-api#validation-8` : AUT-1 : suite de conformité, six cas de jeton fautif attendus en `401` ; test unitaire de rotation du cache de clés.
- `core/starter-go-api#validation-9` : AUT-2 : test d'inventaire de la suite de conformité, toutes les routes en anonyme.
- `core/starter-go-api#validation-10` : AUT-3 : conformité `403` et refus sur ressource d'un autre utilisateur.
- `core/starter-go-api#validation-11` : AUT-4 : conformité `/v1/me` : enregistrement à la première requête, lecture, suppression.
- `core/starter-go-api#validation-12` : AUT-6 : conformité « web » : cookie non lisible, requête modifiante sans jeton CSRF refusée.
- `core/starter-go-api#validation-13` : AUT-7 : test de déclenchement de la limitation de débit et test qui cherche un jeton dans les journaux.
- `core/starter-go-api#validation-14` : AUT-8 : suite de conformité rejouée avec deux émetteurs différents.
- `core/starter-go-api#validation-15` : SEC-1 : conformité sur entrée trop grande, champ inconnu, type invalide.
- `core/starter-go-api#validation-16` : SEC-2 : requêtes `sqlc` générées et paramétrées, contrôle statique qui échoue sur un SQL concaténé et revue.
- `core/starter-go-api#validation-17` : SEC-3 : conformité : erreur provoquée, corps inspecté.
- `core/starter-go-api#validation-18` : SEC-4 : conformité sur en-têtes de sécurité et CORS ; un seul point de configuration.
- `core/starter-go-api#validation-19` : SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté.
- `core/starter-go-api#validation-20` : SEC-6 : `govulncheck` rejoué en CI ; témoin sur une dépendance vulnérable connue.
- `core/starter-go-api#validation-21` : SEC-7 : inspection de l'image en test : utilisateur non privilégié, démarrage avec système de fichiers en lecture seule.
- `core/starter-go-api#validation-22` : SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p
- `core/starter-go-api#validation-23` : MOD-1 : exécution de la procédure d'ajout de domaine par Codex sur un rendu neuf.
- `core/starter-go-api#validation-24` : REU-1 : test que chaque brique transverse est unique (erreurs, pagination, validation, transaction).
- `core/starter-go-api#validation-25` : MNT-1 : `make lint` sans avertissement (formatage, `go vet` et analyse statique du preset).
- `core/starter-go-api#validation-26` : MNT-2 : présence du fichier de verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite.
- `core/starter-go-api#validation-27` : MNT-3 : relecture par Codex en suivant le `README.md` pas à pas.
- `core/starter-go-api#validation-28` : PRF-1 : test de démarrage et d'arrêt sur signal ; référence consignée.
- `core/starter-go-api#validation-29` : PRF-2 : test qui compte les requêtes SQL d'un appel de liste.
- `core/starter-go-api#validation-30` : PRF-3 : mesure de la taille de l'image et de la mémoire au repos ; référence consignée, échec de la CI au-delà de 20 % de dégradation.
- `core/starter-go-api#validation-31` : PRF-5 : test de redémarrage entre deux requêtes, session toujours valide.
- `core/starter-go-api#validation-32` : DAT-1 : `make migrate` sur base vide, deux fois.
- `core/starter-go-api#validation-33` : DAT-2 : suite d'intégration sur PostgreSQL réel, rejouable.
- `core/starter-go-api#validation-34` : OBS-1 : conformité sur santé et identifiant de requête ; test de désactivation des métriques.
- `core/starter-go-api#validation-35` : EXP-1 : construction de l'image de production en CI.
- `core/starter-go-api#validation-36` : PRV-1 : conformité de suppression de compte et test de journaux.
- `core/starter-go-api#validation-37` : QLT-1 : exécution de `make check` sur un rendu neuf.
- `core/starter-go-api#validation-38` : QLT-2 : rapport de couverture avec seuil imposé en CI.
- `core/starter-go-api#validation-39` : QLT-3 : historique des commits du lot, test rouge avant chaque correction.
- `core/starter-go-api#validation-40` : CTR-4 : exécution de la suite de conformité contre le back démarré par `make dev`.
- `core/starter-go-api#validation-41` : `remove-example` : rendu neuf, `make remove-example`, puis `make check` sans variable ajoutée : la suite tourne en profil `core` et reste verte ; témoin : `CO

## Fait

- Un projet rendu avec `back_tech=go` et le code de départ reçoit un back Go complet dans `apps/api`, accepté par la suite de conformité du lot 04.
- Les jetons OpenID Connect sont vérifiés avec un cache de clés partagé et borné ; l'accès est refusé par défaut et les rôles sont lus dans le jeton.
- La session web passe par un cookie `HttpOnly` protégé contre la falsification de requête (CSRF) ; l'inactivité est comptée à chaque requête et une authentification récente (`max_age`) est demandée à chaque connexion.
- L'arrêt est borné par `SHUTDOWN_GRACE`, la commande `migrate` ne touche que la base, et les paramètres de requête sont déclarés route par route.
- Un repli conteneurisé permet `make check` sans Go sur le poste.
- Le projet généré reçoit un référentiel de sécurité ASVS 4.0.3 de niveau 2 complet (259 exigences) et un inventaire des données, que `make remove-example` ajuste aussi.
- En CI, le temps de démarrage est comparé à celui du back de la version de base, construit sur la même machine.
- L'outil commun `check-features.sh` est corrigé (guillemets des chemins), avec son miroir du gabarit et un nouveau test.

## Vérifié

- Le test du lot est vert en mode réel (environ 20 minutes) : `make check` avec et sans Go, `make dev` avec une vraie connexion Keycloak, `max_age` éprouvé contre Keycloak, commande `migrate` du README exécutée telle quelle, ajout d'un domaine puis retrait de l'exemple sur le même rendu, et témoins rouges pour la couverture, une faille connue, un secret et un démarrage ralenti.
- La suite de conformité du lot 04 est verte contre ce back.
- La suite complète du dépôt passe et la non-régression contre le lot 04 rend `BASELINE: ok reason=suite-verte`.
- La quality gate, la fraîcheur des fiches et le contrôle de la preuve de revue sont verts.
- Le coordinateur a relu l'état de la PR 38 par l'API GitHub : ouverte, hors brouillon, base `claude/exciting-mayer-rfk4er`, tête 19965fa8.
- Mesures sur le poste (arm64) : démarrage jusqu'à `/readyz` en 14,9 ms (médiane de neuf démarrages), image de 15,3 Mo, mémoire au repos de 6,6 à 7,3 Mo, `make check` en 82 à 96 s avec 88,4 à 88,7 % de couverture.

## Non vérifié

- La CI GitHub n'a pas tourné (facturation du compte en échec) : la comparaison du démarrage en CI n'a jamais tourné sur une vraie machine de CI.
- Le comportement de Dependabot sur `/apps/*` sans manifeste n'est pas vérifié (hypothèse).

## Décisions

- La question : Quand arrêter les rondes, alors que `aic.sh dev round` répondait « livrer » dès la ronde 3 ?
- Le choix retenu : Appliquer la règle d'arrêt du mainteneur : livrer seulement quand une même ronde rend une revue adverse sans constat bloquant ni majeur et une revue de complétude sans manque majeur, la gravité étant celle de Codex ; il a fallu six rondes.
- Pourquoi : C'est la règle inscrite par le mainteneur dans ce fichier de lot ; elle prime sur la réponse du script.
- L'option écartée : Livrer dès la ronde 3, avec des constats majeurs ouverts.
- Si vous refusez : Aligner `aic.sh dev round` sur cette règle, ou retirer la révision de l'opérateur.
- Où le voir : worklog de `core/starter-go-api`, entrées « Ronde 3 » à « Ronde 6 ».

- La question : Faut-il fermer les sessions web à la suppression du compte (ASVS V8.3.2) ?
- Le choix retenu : Non : la session en cours survit jusqu'à la déconnexion ou son échéance, et c'est écrit dans le référentiel et l'inventaire.
- Pourquoi : Un cas de la suite de conformité du lot 04 (`AUT-6 csrf-required`) exige qu'après `DELETE /v1/me` la même session recrée le compte.
- L'option écartée : Fermer toutes les sessions et révoquer leurs jetons dans `DELETE /v1/me`.
- Si vous refusez : Changer d'abord ce cas de la suite (lot 04), puis fermer les sessions.
- Où le voir : fiche `core/starter-go-api`, décision « La session web survit à la suppression du compte ».

- La question : Faut-il refuser un jeton d'identité sans `auth_time` ?
- Le choix retenu : Non : le back demande `max_age` et refuse un `auth_time` trop ancien ; sans `auth_time`, la fraîcheur de l'authentification repose sur le fournisseur.
- Pourquoi : L'émetteur de test de la suite de conformité (lot 04) n'émet pas `auth_time`.
- L'option écartée : Exiger `auth_time`, ce qui rendait la suite rouge.
- Si vous refusez : Faire émettre `auth_time` par la suite (lot 04), puis l'exiger.
- Où le voir : fiche, décision « Authentification récente exigée à chaque connexion ».

- La question : Contre quelle référence comparer le temps de démarrage en CI (cahier § 6.5, plus 20 % au maximum) ?
- Le choix retenu : Contre le back de la version de base, construit sur la même machine de CI, les deux démarrant tour à tour ; la référence chiffrée du fichier ne s'applique que sur le poste du lot.
- Pourquoi : Un temps de démarrage ne se compare que sur une même machine.
- L'option écartée : Une référence chiffrée par architecture, appliquée à la machine de CI.
- Si vous refusez : Mesurer une référence sur la machine de CI et la sélectionner explicitement.
- Où le voir : fiche, décision « Démarrage comparé à la version de base sur la même machine », et `app-ci.yml`, étape `perf-baseline`.

- La question : La preuve exportée peut-elle garder les chemins absolus des liens de Codex ?
- Le choix retenu : Non : la preuve est une copie de la revue de la ronde 6 avec les chemins rendus relatifs, contenu et verdict inchangés.
- Pourquoi : Aucun chemin personnel ne doit figurer dans un fichier commité, preuves comprises.
- L'option écartée : Commiter la sortie brute de Codex.
- Si vous refusez : Exporter la sortie brute et accepter les chemins personnels.
- Où le voir : `.docs/features/core/starter-go-api/review/2026-11-28-bf8f016d.md`.

- La question : Faut-il corriger `check-features.sh`, outil commun du feature mesh, depuis ce lot ?
- Le choix retenu : Oui (constat bloquant de Codex à la ronde 2) : seuls les guillemets qui entourent une valeur YAML sont retirés, le miroir du gabarit est aligné et un test est ajouté.
- Pourquoi : Sans cette correction, aucune capacité du socle Go n'était déclarable, à cause des apostrophes du nom de dossier de la techno.
- L'option écartée : Garder les capacités du socle hors du contrôle du mesh.
- Si vous refusez : Retirer la correction et accepter que ces capacités ne soient pas contrôlées.
- Où le voir : historique de la fiche `core/feature-mesh` et `tests/unit/test-check-features-quoted-paths.sh`.

## À vérifier avant fusion

- Constat mineur de Codex (ronde 6) : sur `/auth/callback`, un paramètre inconnu ou répété est refusé avant la limitation de débit et avant le journal `auth.login.failed` ; ces refus ne consomment pas le quota et ne sont pas journalisés comme échecs de connexion (aucun échange avec le fournisseur ni session). Voir la PR https://github.com/qhuy/ai_context/pull/38.
- Fiches co-propriétaires à confirmer pour `copier.yml` : `core/tech-flutter-preset`, `core/tech-python-preset`, `core/tech-stack-presets`, `core/template-engine`, `core/vcs-provider-abstraction`, `workflow/aic-release`.
- Fiche co-propriétaire à confirmer pour `template/.ai/rules/tech-go.md.jinja` : `core/tech-stack-presets`.

## Après la fusion

- Au premier passage de la CI sur une vraie machine, vérifier l'étape `perf-baseline` (comparaison du démarrage avec la version de base).
- Vérifier sur GitHub le comportement de Dependabot sur `/apps/*`.

## Signalements

- Le royaume Keycloak de développement (lot 04) n'active pas `bruteForceProtected` ; la limite d'échecs par compte (ASVS V2.2.1) est attribuée au fournisseur et au projet dans le référentiel.
- La suite de conformité (lot 04) n'émet pas `auth_time`, exige qu'une session survive à `DELETE /v1/me`, et n'a aucun cas qui envoie un paramètre de requête inconnu ou répété à une route de liste.
- `test-starter-api-contract.sh` a échoué une fois parce que le port 5432 était déjà pris sur le poste ; il choisit maintenant un port libre (tracé dans le worklog de `core/starter-api-contract`).
- L'index `.docs/features/workflow/index.md` était déjà périmé sur la base ; il n'a pas été touché.
- Les deux constats majeurs ouverts du lot 04 n'ont pas gêné ce back : la suite est verte contre lui.
- Des conteneurs Docker du lot sont restés actifs, leur arrêt ayant été refusé par le contrôle des actions : `aic-lot05-pg`, `aic-lot05-meas2-postgres-1`, `out-1389207263-postgres-1`, `proj-905470453-postgres-1` et trois conteneurs de l'image `aic-lot05-api:amd64`. Ils sont à arrêter à la main.

## Révision de l'opérateur

- Le 27/11/2026, le mainteneur a fixé une règle d'arrêt de la boucle Codex, en écart au § 11 du cahier (« Codex n'a plus rien à ajouter ») : le lot est livré dès qu'une même ronde, sur le même delta, rend une revue adverse sans constat bloquant ni majeur ouvert et une revue de complétude sans manque majeur.
- La gravité est celle que Codex attribue : la question de complétude lui demande de classer chaque manque en majeur ou mineur, et l'agent ne reclasse jamais un constat.
- Les constats mineurs encore ouverts sont listés dans la description de la PR et dans le fichier de lot sous `## À vérifier avant fusion` ; la preuve exportée est la revue Codex réelle de cette ronde, sans réécriture de son verdict.
- Motif : depuis la ronde 19 du lot 04, la revue de complétude trouvait à chaque ronde 2 ou 3 nouveaux manques, de plus en plus à la marge. La règle vaut pour les lots 04 à 11 et s'inscrit dans `## Décisions` de chaque lot comme une demande du mainteneur.

## Rondes

- revue 0 : 11 défaut(s) ouvert(s), verdict blocked
- revue 1 : 6 défaut(s) ouvert(s), verdict blocked
- revue 2 : 6 défaut(s) ouvert(s), verdict go avec réserves
- revue 3 : 4 défaut(s) ouvert(s), verdict go avec réserves
- revue 4 : 2 défaut(s) ouvert(s), verdict go avec réserves
- revue 5 : 1 défaut(s) ouvert(s), verdict go avec réserves
