---
id: socles-techniques-07
scope: core
title: "Lot 5 du cahier — socle back .NET"
status: delivered
outcome: decisions-to-validate
pr: https://github.com/qhuy/ai_context/pull/54
depends_on:
  - socles-techniques-06
feature: core/starter-dotnet-api
rounds: 1
tracking_pr: https://github.com/qhuy/ai_context/pull/23
---

# Lot 5 du cahier — socle back .NET

Lot 07 du chantier `2026-11-26-socles-techniques`, fiche `core/starter-dotnet-api`, périmètre `core`, branche de lot `aic/core-socles-techniques-07`.

## Couverture

- `core/starter-dotnet-api#attendu-1` : Pile (§ 7) : ASP.NET Core API minimale, structure Clean Architecture + CQRS du preset, Dapper, `JwtBearer`, xUnit, image d'exécution réduite.
- `core/starter-dotnet-api#attendu-2` : Contenu minimal (§ 7) : le socle contient tout ce que liste la section Périmètre, du chargement de configuration validée à l'image de production.
- `core/starter-dotnet-api#attendu-3` : ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-dotnet.md.
- `core/starter-dotnet-api#attendu-4` : ARC-2 : les frontières de domaines sont verrouillées par un contrôle statique d'imports propre à .NET qui échoue en CI.
- `core/starter-dotnet-api#attendu-5` : ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable.
- `core/starter-dotnet-api#attendu-6` : ARC-4 : le module `notes` traverse toutes les couches (créer, lire, lister paginé, modifier, supprimer, cloisonné par propriétaire) et sert de modèle docum
- `core/starter-dotnet-api#attendu-7` : AUT-1 : chaque jeton est validé (signature par clés publiques en cache avec rotation, émetteur, audience, expiration, liste blanche d'algorithmes) ; jeton ab
- `core/starter-dotnet-api#attendu-8` : AUT-2 : toute route non déclarée publique exige un utilisateur authentifié.
- `core/starter-dotnet-api#attendu-9` : AUT-3 : les droits sont vérifiés côté serveur par endpoint, rôles ou permissions lus dans le jeton ; droit insuffisant donne `403` et la ressource d'un aut
- `core/starter-dotnet-api#attendu-10` : AUT-4 : l'utilisateur est enregistré à sa première requête valide (clé : émetteur + sujet) ; `GET /v1/me` le renvoie et `DELETE /v1/me` supprime son compt
- `core/starter-dotnet-api#attendu-11` : AUT-6 : le back porte la session web par cookie `HttpOnly; Secure; SameSite` avec protection CSRF et expose `GET /auth/login`, `GET /auth/callback`, `POST /auth
- `core/starter-dotnet-api#attendu-12` : AUT-7 : les endpoints sensibles sont limités en débit ; le journal de sécurité ne contient ni jeton ni donnée personnelle.
- `core/starter-dotnet-api#attendu-13` : AUT-8 : changer de fournisseur d'identité ne demande que de la configuration (trois variables d'environnement).
- `core/starter-dotnet-api#attendu-14` : SEC-1 : les entrées sont validées à la frontière, leur taille est bornée et les champs inconnus sont refusés sur les entrées publiques.
- `core/starter-dotnet-api#attendu-15` : SEC-2 : l'accès aux données est toujours paramétré ; aucun SQL n'est construit par concaténation.
- `core/starter-dotnet-api#attendu-16` : SEC-3 : les erreurs sortent en `application/problem+json` stable, sans détail interne.
- `core/starter-dotnet-api#attendu-17` : SEC-4 : en-têtes de sécurité et CORS sur liste blanche sont gérés en un seul endroit.
- `core/starter-dotnet-api#attendu-18` : SEC-5 : aucun secret dans le dépôt, l'image ou l'application ; `.env.example` sans valeur réelle.
- `core/starter-dotnet-api#attendu-19` : SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI.
- `core/starter-dotnet-api#attendu-20` : SEC-7 : l'image de production est minimale, tourne sans privilège et supporte un système de fichiers en lecture seule.
- `core/starter-dotnet-api#attendu-21` : SEC-8 : chaque exigence OWASP ASVS applicable au back (niveau 2 visé) pointe vers son test ou est marquée « à la charge du projet » dans `docs/security-bas
- `core/starter-dotnet-api#attendu-22` : MOD-1 : ajouter un domaine = copier le module d'exemple, procédure écrite en une page.
- `core/starter-dotnet-api#attendu-23` : REU-1 : les briques transverses (erreurs, pagination, validation, transaction) existent une seule fois.
- `core/starter-dotnet-api#attendu-24` : MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement.
- `core/starter-dotnet-api#attendu-25` : MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique des dépendances générée.
- `core/starter-dotnet-api#attendu-26` : MNT-3 : le `README.md` du socle explique démarrer, structure, ajouter une feature, variables, déployer et retirer l'exemple.
- `core/starter-dotnet-api#attendu-27` : PRF-1 : le back est prêt en moins de trois secondes et s'arrête proprement sur signal.
- `core/starter-dotnet-api#attendu-28` : PRF-2 : aucune requête dans une boucle sur les listes, pagination obligatoire, index présents.
- `core/starter-dotnet-api#attendu-29` : PRF-3 : l'image de production fait moins de 150 Mo ; la mémoire au repos est mesurée et la valeur consignée comme référence.
- `core/starter-dotnet-api#attendu-30` : PRF-5 : après un redémarrage entre deux requêtes, la session reste valide.
- `core/starter-dotnet-api#attendu-31` : DAT-1 : les migrations sont versionnées, rejouables et exécutées dans une étape séparée du démarrage.
- `core/starter-dotnet-api#attendu-32` : DAT-2 : les tests d'intégration tournent contre une vraie base PostgreSQL, isolés et rejouables.
- `core/starter-dotnet-api#attendu-33` : OBS-1 : journaux structurés avec identifiant de requête propagé, endpoints de santé et de disponibilité, métriques de base exposées et désactivables.
- `core/starter-dotnet-api#attendu-34` : EXP-1 : un `Dockerfile` de production et un guide de déploiement pour un hébergement à l'usage existent ; les variables sont documentées dans `.env.example`
- `core/starter-dotnet-api#attendu-35` : PRV-1 : les données personnelles sont minimales, la suppression de compte est effective, rien de personnel dans les journaux.
- `core/starter-dotnet-api#attendu-36` : QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests unitaires, tests d'intégration, conformité, construction et vulnér
- `core/starter-dotnet-api#attendu-37` : QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de l'authentification, seuil imposé en CI.
- `core/starter-dotnet-api#attendu-38` : QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction.
- `core/starter-dotnet-api#attendu-39` : CTR-4 : la suite de conformité du lot 2 est verte contre ce back.
- `core/starter-dotnet-api#validation-1` : `remove-example` par variante : rendu back seul, `packages/api-client` absent, `make remove-example` puis `make check` verts sans créer de client ; rendu paire
- `core/starter-dotnet-api#validation-2` : Pile (§ 7) : `make check` sur un rendu neuf `back_tech=dotnet`, `starter_code=true`, construit le socle avec les outils imposés et les versions figées.
- `core/starter-dotnet-api#validation-3` : Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée (configuration, middlewares, erreurs, `users`, `notes`, santé, mi
- `core/starter-dotnet-api#validation-4` : ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset.
- `core/starter-dotnet-api#validation-5` : ARC-2 : test d'architecture .NET qui échoue en CI sur toute dépendance de couche interdite ; test témoin qui introduit une violation de frontière et vérifi
- `core/starter-dotnet-api#validation-6` : ARC-3 : revue et contrôle statique sur l'absence de variable globale mutable ; test du point d'entrée unique.
- `core/starter-dotnet-api#validation-7` : ARC-4 : présence du module `notes` et de ses tests sur toutes les couches.
- `core/starter-dotnet-api#validation-8` : AUT-1 : suite de conformité, six cas de jeton fautif attendus en `401` ; test unitaire de rotation du cache de clés.
- `core/starter-dotnet-api#validation-9` : AUT-2 : test d'inventaire de la suite de conformité, toutes les routes en anonyme.
- `core/starter-dotnet-api#validation-10` : AUT-3 : conformité `403` et refus sur ressource d'un autre utilisateur.
- `core/starter-dotnet-api#validation-11` : AUT-4 : conformité `/v1/me` : enregistrement à la première requête, lecture, suppression.
- `core/starter-dotnet-api#validation-12` : AUT-6 : conformité « web » : cookie non lisible, requête modifiante sans jeton CSRF refusée.
- `core/starter-dotnet-api#validation-13` : AUT-7 : test de déclenchement de la limitation de débit et test qui cherche un jeton dans les journaux.
- `core/starter-dotnet-api#validation-14` : AUT-8 : suite de conformité rejouée avec deux émetteurs différents.
- `core/starter-dotnet-api#validation-15` : SEC-1 : conformité sur entrée trop grande, champ inconnu, type invalide.
- `core/starter-dotnet-api#validation-16` : SEC-2 : requêtes Dapper paramétrées, contrôle statique qui échoue sur un SQL concaténé et revue.
- `core/starter-dotnet-api#validation-17` : SEC-3 : conformité : erreur provoquée, corps inspecté.
- `core/starter-dotnet-api#validation-18` : SEC-4 : conformité sur en-têtes de sécurité et CORS ; un seul point de configuration.
- `core/starter-dotnet-api#validation-19` : SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté.
- `core/starter-dotnet-api#validation-20` : SEC-6 : `dotnet list package --vulnerable` rejoué en CI ; témoin sur une dépendance vulnérable connue.
- `core/starter-dotnet-api#validation-21` : SEC-7 : inspection de l'image en test : utilisateur non privilégié, démarrage avec système de fichiers en lecture seule.
- `core/starter-dotnet-api#validation-22` : SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p
- `core/starter-dotnet-api#validation-23` : MOD-1 : exécution de la procédure d'ajout de domaine par Codex sur un rendu neuf.
- `core/starter-dotnet-api#validation-24` : REU-1 : test que chaque brique transverse est unique (erreurs, pagination, validation, transaction).
- `core/starter-dotnet-api#validation-25` : MNT-1 : `make lint` sans avertissement (formatage, analyseurs avec avertissements traités en erreurs et analyse statique du preset).
- `core/starter-dotnet-api#validation-26` : MNT-2 : présence du fichier de verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite.
- `core/starter-dotnet-api#validation-27` : MNT-3 : relecture par Codex en suivant le `README.md` pas à pas.
- `core/starter-dotnet-api#validation-28` : PRF-1 : test de démarrage et d'arrêt sur signal ; référence consignée.
- `core/starter-dotnet-api#validation-29` : PRF-2 : test qui compte les requêtes SQL d'un appel de liste.
- `core/starter-dotnet-api#validation-30` : PRF-3 : mesure de la taille de l'image et de la mémoire au repos ; référence consignée, échec de la CI au-delà de 20 % de dégradation.
- `core/starter-dotnet-api#validation-31` : PRF-5 : test de redémarrage entre deux requêtes, session toujours valide.
- `core/starter-dotnet-api#validation-32` : DAT-1 : `make migrate` sur base vide, deux fois.
- `core/starter-dotnet-api#validation-33` : DAT-2 : suite d'intégration sur PostgreSQL réel, rejouable.
- `core/starter-dotnet-api#validation-34` : OBS-1 : conformité sur santé et identifiant de requête ; test de désactivation des métriques.
- `core/starter-dotnet-api#validation-35` : EXP-1 : construction de l'image de production en CI.
- `core/starter-dotnet-api#validation-36` : PRV-1 : conformité de suppression de compte et test de journaux.
- `core/starter-dotnet-api#validation-37` : QLT-1 : exécution de `make check` sur un rendu neuf.
- `core/starter-dotnet-api#validation-38` : QLT-2 : rapport de couverture avec seuil imposé en CI.
- `core/starter-dotnet-api#validation-39` : QLT-3 : historique des commits du lot, test rouge avant chaque correction.
- `core/starter-dotnet-api#validation-40` : CTR-4 : exécution de la suite de conformité contre le back démarré par `make dev`.
- `core/starter-dotnet-api#validation-41` : `remove-example` : rendu neuf, `make remove-example`, puis `make check` sans variable ajoutée : la suite tourne en profil `core` et reste verte ; témoin : `CO

## Révision de l'opérateur

- Le 27/11/2026, le mainteneur a fixé une règle d'arrêt de la boucle Codex, en écart au § 11 du cahier (« Codex n'a plus rien à ajouter ») : le lot est livré dès qu'une même ronde, sur le même delta, rend une revue adverse sans constat bloquant ni majeur ouvert et une revue de complétude sans manque majeur.
- La gravité est celle que Codex attribue : la question de complétude lui demande de classer chaque manque en majeur ou mineur, et l'agent ne reclasse jamais un constat.
- Les constats mineurs encore ouverts sont listés dans la description de la PR et dans le fichier de lot sous `## À vérifier avant fusion` ; la preuve exportée est la revue Codex réelle de cette ronde, sans réécriture de son verdict.
- Motif : depuis la ronde 19 du lot 04, la revue de complétude trouvait à chaque ronde 2 ou 3 nouveaux manques. La règle vaut pour les lots 04 à 11 et s'inscrit dans `## Décisions` de chaque lot comme une demande du mainteneur.

## Rondes

- revue 0 : 7 défaut(s) ouvert(s), verdict blocked
- revue 1 : 3 défaut(s) ouvert(s), verdict go avec réserves

## Fait

- Le socle back .NET 10 (API minimale ASP.NET Core, architecture propre et CQRS par module, Dapper, Npgsql, JwtBearer, xUnit v3) est livré dans le gabarit, avec les modules Users et Notes, trois migrations et une image chiseled sans privilège.
- `make lint` impose le format, zéro avertissement, les frontières ArchUnitNET, l'absence d'état statique mutable, des ports câblés, des routes et des droits égaux au contrat, un SQL constant, le générateur cryptographique et des lectures CQRS en DTO.
- `make check` couvre les tests sur PostgreSQL avec une couverture imposée à 80 %, la publication reproductible, l'image, l'audit des vulnérabilités et la suite de conformité du lot 04 avec deux émetteurs ; un repli conteneurisé fonctionne sans SDK .NET sur le poste.
- Le preset `tech-dotnet.md`, le référentiel ASVS .NET (259 exigences), `docs/starter.md`, la CI générée, Dependabot NuGet et le job `dotnet-api` de la matrice sont à jour.
- Les corrections de la ronde 1 portent sur la rotation exigée du jeton de rafraîchissement, un 429 du fournisseur qui garde la session, un test d'index rendu stable, les droits lus dans le contrat, les preuves SEC-8 renforcées, la mémoire au repos comparée à l'image de base et les lectures CQRS en DTO ; chacune a son test rouge avant la correction.
- La PR est https://github.com/qhuy/ai_context/pull/54, prête à relire (pas en brouillon), tête `f08e2cf8`, base `claude/exciting-mayer-rfk4er`. Deux rondes de Codex : la ronde 1 ouvre 7 défauts (revue adverse « blocked », complétude avec 1 manque majeur) ; la ronde 2 rend « go avec réserves » sans constat adverse ouvert et 3 manques mineurs de complétude.
- Mesures consignées : démarrage jusqu'à `/readyz` en 0,3138 s (médiane de neuf, arm64) ; image de 135 059 456 octets en arm64 et 127 608 320 octets en amd64 ; mémoire du conteneur au repos de 29 590 815 octets en arm64 ; mémoire tenue après 400 requêtes de 5 431 296 octets en arm64.

## Vérifié

- Le volet réel du test du gabarit est vert (966 s) : `make check` sur un rendu neuf, couverture de 95,8 %, `make check` sans .NET sur le poste, connexion réelle par Keycloak, suite de conformité contre `make dev` (74 cas), migrations, `remove-example` (back seul et paire), procédure MOD-1 et les témoins de `make lint`, QLT-2, SEC-5, SEC-6, PRF-1 et PRF-3.
- La suite complète est verte contre la base du lot (`BASELINE: ok reason=suite-verte`), le smoke test est vert, la gate est verte des phases 1 à 3, la fraîcheur indexée stricte et la preuve de revue sont valides.
- Le coordinateur a vérifié la tête locale et distante de la branche (`f08e2cf8`), l'état de la PR 54 par l'API GitHub (ouverte, non fusionnée, hors brouillon) et la preuve `.docs/features/core/starter-dotnet-api/review/2026-11-30-d8078435.md` : relecteur Codex, revue croisée, verdict « go avec réserves », aucun chemin personnel.
- Codex a exécuté le README du rendu deux fois : ajout d'un module, `make check`, `remove-example` puis `make check`, tous verts.

## Non vérifié

- La CI GitHub ne démarre pas (facturation) : ni le job `dotnet-api` de la matrice ni la CI générée n'ont tourné sur Linux ou Windows.
- La mémoire au repos en amd64 n'a pas de référence mesurée, et sa comparaison à l'image de base reste inactive en CI tant que le constat C4 n'est pas corrigé.

## Décisions

- La question : comment appliquer la règle d'arrêt du mainteneur sans la transmettre à Codex ?
- Le choix retenu : livrer à la ronde 2, où la revue adverse n'a aucun constat ouvert et la complétude aucun manque majeur ; la complétude a reçu une copie du cahier sans les paragraphes du mainteneur du § 11.2, et la règle n'a été consignée au worklog qu'après la dernière ronde.
- Pourquoi : c'est une demande du mainteneur, et la consigne interdit de transmettre la règle à Codex alors que la fiche et le cahier la citaient.
- L'option écartée : donner à Codex le cahier entier et la fiche telle quelle.
- Si vous refusez : relancer une ronde avec le cahier complet ; la gravité des constats pourrait changer.
- Où le voir : la section « Ronde 2 » du worklog de `core/starter-dotnet-api` ; le cahier n'est pas modifié dans cette branche.

- La question : la preuve exportée peut-elle garder des chemins personnels absolus ?
- Le choix retenu : les chemins des liens de la revue Codex de la ronde 2 sont rendus relatifs ; c'est la seule transformation, l'en-tête et le verdict restent inchangés.
- Pourquoi : le contrôle d'hygiène interdit les chemins personnels dans les fichiers commités ; même traitement qu'au lot 05.
- L'option écartée : exporter la revue brute.
- Si vous refusez : la revue brute est conservée hors du dépôt, dans le dossier temporaire du lot, et peut remplacer la copie.
- Où le voir : `.docs/features/core/starter-dotnet-api/review/2026-11-30-d8078435.md`.

- La question : faut-il un débat AI Debate ou une revue adverse croisée pour un delta de niveau « risky » ?
- Le choix retenu : une revue adverse croisée par Codex, avec relecteur Codex et revue croisée vérifiés à chaque ronde.
- Pourquoi : la consigne du chantier impose `adverse-review.sh`, et le relecteur est qualifié par la sonde.
- L'option écartée : le débat AI Debate prévu par `dev.md` quand les deux fournisseurs répondent.
- Si vous refusez : relancer la revue par un débat sur le même delta.
- Où le voir : l'en-tête de la preuve (source adverse-review, niveau risky, revue croisée).

- La question : que faire d'un fournisseur qui ne renouvelle pas le jeton de rafraîchissement ou qui répond 429 ?
- Le choix retenu : sans rotation, la session est fermée et le jeton révoqué ; seuls 400 et 401 du point de jeton valent un refus, tout autre statut rend le service indisponible (503) en gardant la session.
- Pourquoi : `stack-auth.md` impose la rotation à chaque usage, et un quota temporaire ne doit pas déconnecter (constats de Codex à la ronde 1).
- L'option écartée : garder l'ancien jeton, comme le socle Go.
- Si vous refusez : un fournisseur configuré sans rotation serait accepté en silence.
- Où le voir : la fiche `core/starter-dotnet-api`, section Décisions, « Rotation du jeton de rafraîchissement exigée ».

- La question : comment protéger la mémoire au repos en amd64 sans mesure native ?
- Le choix retenu : en CI, l'image de la version de base est construite sur la même machine (`PERF_BASELINE_IMAGE`), lancée tour à tour avec la nouvelle, et la build échoue au-delà de 20 % de dégradation.
- Pourquoi : une mesure sous émulation compterait l'émulateur ; la comparaison sur une même machine vaut pour toutes les architectures.
- L'option écartée : une référence amd64 mesurée sous émulation.
- Si vous refusez : la mémoire au repos en amd64 reste sans garde.
- Où le voir : la fiche, section Décisions, « Mémoire au repos comparée sur la même machine », et `ImageTests`.

- La question : faut-il corriger les trois mineurs de la ronde 2 avant de livrer ?
- Le choix retenu : livrer, et lister les trois mineurs dans la PR et sous « À vérifier avant fusion ».
- Pourquoi : c'est la règle d'arrêt du mainteneur ; toute correction changerait le delta et rouvrirait une ronde.
- L'option écartée : une ronde 3.
- Si vous refusez : relancer le lot pour corriger C4, C6 et C7, puis faire une nouvelle ronde.
- Où le voir : la description de la PR 54 et le worklog, « aic-dev : PR ouverte ».

## À vérifier avant fusion

- C4 (mineur, Codex ronde 2) : dans la CI générée, la comparaison de la mémoire au repos à l'image de base est inactive, car `PERF_BASELINE_IMAGE` est défini après l'étape qui lance `make build` ; il faut construire l'image de base avant et éprouver cet ordre.
- C6 (mineur, Codex ronde 2) : la preuve d'ASVS V7.4.3 (`MiddlewareTests.RecoveryAnswersWithoutDetail`) ne vérifie pas qu'une exception inattendue est journalisée.
- C7 (mineur, Codex ronde 2) : le lecteur de droits du contrat (`ArchitectureTests.ContractAccess`) n'accepte que la forme `[rôle]` sur une ligne ; une liste YAML multiligne équivalente bloque `make lint`.
- Le preset `template/.ai/rules/tech-dotnet.md.jinja` a changé sans trace dans la fiche co-propriétaire `core/tech-stack-presets` : à confirmer.
- La PR 54 vise `claude/exciting-mayer-rfk4er`, qui ne contient que le lot 04 : elle porte aussi les commits des lots 05 et 06, à fusionner dans l'ordre.

## Après la fusion

- Reporter au socle Go les corrections faites ici : la rotation exigée, le 429 traité comme une indisponibilité et les preuves SEC-8 du générateur aléatoire.

## Signalements

- Le socle Go du lot 05 garde la session quand le fournisseur ne renouvelle pas le jeton de rafraîchissement, traite un 429 du point de jeton comme un refus définitif (`internal/auth/session.go:178`) et prouve V3.2.2, V3.2.4 et V6.3.1 par la seule unicité et la longueur des jetons.
- Le socle Go lie le rafraîchissement et la déconnexion à la requête : un navigateur qui s'en va pendant le rafraîchissement perd le nouveau jeton.
- `test-starter-expo-app` (lot 06) a échoué une fois dans la suite complète sur « D2 : rendu en échec » ; seul, il passe en 17 s : instabilité sous charge, test non modifié.
- La suite complète laisse un conteneur PostgreSQL et un réseau à chaque passage, à cause du test du lot 04.
- Le projet Compose `aic-lot07-dev` est arrêté mais pas supprimé (conteneur, réseau, volume), conformément à l'interdiction de supprimer donnée à l'agent.
- Dependabot ne suit pas la version du SDK fixée dans `global.json`.
- EdDSA n'est pas pris en charge par Microsoft.IdentityModel : le socle .NET accepte ES256 et RS256 seulement.
