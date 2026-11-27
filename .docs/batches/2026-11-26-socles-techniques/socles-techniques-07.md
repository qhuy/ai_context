---
id: socles-techniques-07
scope: core
title: "Lot 5 du cahier — socle back .NET"
status: not-started
outcome: not-delivered
depends_on:
  - socles-techniques-06
feature: core/starter-dotnet-api
rounds: 0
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
- Motif : depuis la ronde 19 du lot 04, la revue de complétude trouvait à chaque ronde 2 ou 3 nouveaux manques, de plus en plus à la marge. La règle vaut pour les lots 04 à 11 et s'inscrit dans `## Décisions` de chaque lot comme une demande du mainteneur.

## Raison

- Le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`).
- La cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots.
- Outils propres à ce lot : .NET (présent) et Docker. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter).

## Conservé

- Rien : aucune branche ni copie de travail n'a été créée pour ce lot.

## Pour relancer

- Faire passer d'abord le lot 03 à l'état livré (voir les deux façons dans son fichier), puis les lots qui précèdent celui-ci dans la chaîne.
- Ensuite : `AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev base .docs/batches/2026-11-26-socles-techniques/socles-techniques-07.md`, puis suivre `.ai/workflows/dev-chantier.md`.
