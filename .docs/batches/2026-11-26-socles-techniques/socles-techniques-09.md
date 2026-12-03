---
id: socles-techniques-09
scope: core
title: "Lot 8 du cahier — socle back FastAPI"
status: delivered
outcome: decisions-to-validate
pr: https://github.com/qhuy/ai_context/pull/59
depends_on:
  - socles-techniques-08
feature: core/starter-python-api
rounds: 4
tracking_pr: https://github.com/qhuy/ai_context/pull/23
---

# Lot 8 du cahier — socle back FastAPI

Lot 09 du chantier `2026-11-26-socles-techniques`, fiche `core/starter-python-api`, périmètre `core`, branche de lot `aic/core-socles-techniques-09`.

## Couverture

- `core/starter-python-api#attendu-1` : Pile (§ 7) : FastAPI, Pydantic v2, SQLAlchemy 2 asynchrone ou `asyncpg`, Alembic, `pytest`, `ruff`, `mypy` strict, `uv` pour les dépendances.
- `core/starter-python-api#attendu-2` : Contenu minimal (§ 7) : le socle contient tout ce que liste la section Périmètre, du chargement de configuration validée à l'image de production.
- `core/starter-python-api#attendu-3` : ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-python.md.
- `core/starter-python-api#attendu-4` : ARC-2 : les frontières de domaines sont verrouillées par un contrôle statique d'imports propre à Python qui échoue en CI.
- `core/starter-python-api#attendu-5` : ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable.
- `core/starter-python-api#attendu-6` : ARC-4 : le module `notes` traverse toutes les couches (créer, lire, lister paginé, modifier, supprimer, cloisonné par propriétaire) et sert de modèle docum
- `core/starter-python-api#attendu-7` : AUT-1 : chaque jeton est validé (signature par clés publiques en cache avec rotation, émetteur, audience, expiration, liste blanche d'algorithmes) ; jeton ab
- `core/starter-python-api#attendu-8` : AUT-2 : toute route non déclarée publique exige un utilisateur authentifié.
- `core/starter-python-api#attendu-9` : AUT-3 : les droits sont vérifiés côté serveur par endpoint, rôles ou permissions lus dans le jeton ; droit insuffisant donne `403` et la ressource d'un aut
- `core/starter-python-api#attendu-10` : AUT-4 : l'utilisateur est enregistré à sa première requête valide (clé : émetteur + sujet) ; `GET /v1/me` le renvoie et `DELETE /v1/me` supprime son compt
- `core/starter-python-api#attendu-11` : AUT-6 : le back porte la session web par cookie `HttpOnly; Secure; SameSite` avec protection CSRF et expose `GET /auth/login`, `GET /auth/callback`, `POST /auth
- `core/starter-python-api#attendu-12` : AUT-7 : les endpoints sensibles sont limités en débit ; le journal de sécurité ne contient ni jeton ni donnée personnelle.
- `core/starter-python-api#attendu-13` : AUT-8 : changer de fournisseur d'identité ne demande que de la configuration (trois variables d'environnement).
- `core/starter-python-api#attendu-14` : SEC-1 : les entrées sont validées à la frontière, leur taille est bornée et les champs inconnus sont refusés sur les entrées publiques.
- `core/starter-python-api#attendu-15` : SEC-2 : l'accès aux données est toujours paramétré ; aucun SQL n'est construit par concaténation.
- `core/starter-python-api#attendu-16` : SEC-3 : les erreurs sortent en `application/problem+json` stable, sans détail interne.
- `core/starter-python-api#attendu-17` : SEC-4 : en-têtes de sécurité et CORS sur liste blanche sont gérés en un seul endroit.
- `core/starter-python-api#attendu-18` : SEC-5 : aucun secret dans le dépôt, l'image ou l'application ; `.env.example` sans valeur réelle.
- `core/starter-python-api#attendu-19` : SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI.
- `core/starter-python-api#attendu-20` : SEC-7 : l'image de production est minimale, tourne sans privilège et supporte un système de fichiers en lecture seule.
- `core/starter-python-api#attendu-21` : SEC-8 : chaque exigence OWASP ASVS applicable au back (niveau 2 visé) pointe vers son test ou est marquée « à la charge du projet » dans `docs/security-bas
- `core/starter-python-api#attendu-22` : MOD-1 : ajouter un domaine = copier le module d'exemple, procédure écrite en une page.
- `core/starter-python-api#attendu-23` : REU-1 : les briques transverses (erreurs, pagination, validation, transaction) existent une seule fois.
- `core/starter-python-api#attendu-24` : MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement.
- `core/starter-python-api#attendu-25` : MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique des dépendances générée.
- `core/starter-python-api#attendu-26` : MNT-3 : le `README.md` du socle explique démarrer, structure, ajouter une feature, variables, déployer et retirer l'exemple.
- `core/starter-python-api#attendu-27` : PRF-1 : le back est prêt en moins de trois secondes et s'arrête proprement sur signal.
- `core/starter-python-api#attendu-28` : PRF-2 : aucune requête dans une boucle sur les listes, pagination obligatoire, index présents.
- `core/starter-python-api#attendu-29` : PRF-3 : l'image de production fait moins de 150 Mo ; la mémoire au repos est mesurée et la valeur consignée comme référence.
- `core/starter-python-api#attendu-30` : PRF-5 : après un redémarrage entre deux requêtes, la session reste valide.
- `core/starter-python-api#attendu-31` : DAT-1 : les migrations sont versionnées, rejouables et exécutées dans une étape séparée du démarrage.
- `core/starter-python-api#attendu-32` : DAT-2 : les tests d'intégration tournent contre une vraie base PostgreSQL, isolés et rejouables.
- `core/starter-python-api#attendu-33` : OBS-1 : journaux structurés avec identifiant de requête propagé, endpoints de santé et de disponibilité, métriques de base exposées et désactivables.
- `core/starter-python-api#attendu-34` : EXP-1 : un `Dockerfile` de production et un guide de déploiement pour un hébergement à l'usage existent ; les variables sont documentées dans `.env.example`
- `core/starter-python-api#attendu-35` : PRV-1 : les données personnelles sont minimales, la suppression de compte est effective, rien de personnel dans les journaux.
- `core/starter-python-api#attendu-36` : QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests unitaires, tests d'intégration, conformité, construction et vulnér
- `core/starter-python-api#attendu-37` : QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de l'authentification, seuil imposé en CI.
- `core/starter-python-api#attendu-38` : QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction.
- `core/starter-python-api#attendu-39` : CTR-4 : la suite de conformité du lot 2 est verte contre ce back.
- `core/starter-python-api#validation-1` : `remove-example` par variante : rendu back seul, `packages/api-client` absent, `make remove-example` puis `make check` verts sans créer de client ; rendu paire
- `core/starter-python-api#validation-2` : Pile (§ 7) : `make check` sur un rendu neuf `back_tech=python`, `starter_code=true`, construit le socle avec les outils imposés et les versions figées.
- `core/starter-python-api#validation-3` : Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée (configuration, middlewares, erreurs, `users`, `notes`, santé, mi
- `core/starter-python-api#validation-4` : ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset.
- `core/starter-python-api#validation-5` : ARC-2 : contrôle d'imports Python qui échoue en CI sur toute dépendance interdite entre domaines ; test témoin qui introduit une violation de frontière et 
- `core/starter-python-api#validation-6` : ARC-3 : revue et contrôle statique sur l'absence de variable globale mutable ; test du point d'entrée unique.
- `core/starter-python-api#validation-7` : ARC-4 : présence du module `notes` et de ses tests sur toutes les couches.
- `core/starter-python-api#validation-8` : AUT-1 : suite de conformité, six cas de jeton fautif attendus en `401` ; test unitaire de rotation du cache de clés.
- `core/starter-python-api#validation-9` : AUT-2 : test d'inventaire de la suite de conformité, toutes les routes en anonyme.
- `core/starter-python-api#validation-10` : AUT-3 : conformité `403` et refus sur ressource d'un autre utilisateur.
- `core/starter-python-api#validation-11` : AUT-4 : conformité `/v1/me` : enregistrement à la première requête, lecture, suppression.
- `core/starter-python-api#validation-12` : AUT-6 : conformité « web » : cookie non lisible, requête modifiante sans jeton CSRF refusée.
- `core/starter-python-api#validation-13` : AUT-7 : test de déclenchement de la limitation de débit et test qui cherche un jeton dans les journaux.
- `core/starter-python-api#validation-14` : AUT-8 : suite de conformité rejouée avec deux émetteurs différents.
- `core/starter-python-api#validation-15` : SEC-1 : conformité sur entrée trop grande, champ inconnu, type invalide.
- `core/starter-python-api#validation-16` : SEC-2 : requêtes paramétrées (SQLAlchemy ou `asyncpg`), contrôle statique qui échoue sur un SQL concaténé et revue.
- `core/starter-python-api#validation-17` : SEC-3 : conformité : erreur provoquée, corps inspecté.
- `core/starter-python-api#validation-18` : SEC-4 : conformité sur en-têtes de sécurité et CORS ; un seul point de configuration.
- `core/starter-python-api#validation-19` : SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté.
- `core/starter-python-api#validation-20` : SEC-6 : `pip-audit` rejoué en CI ; témoin sur une dépendance vulnérable connue.
- `core/starter-python-api#validation-21` : SEC-7 : inspection de l'image en test : utilisateur non privilégié, démarrage avec système de fichiers en lecture seule.
- `core/starter-python-api#validation-22` : SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p
- `core/starter-python-api#validation-23` : MOD-1 : exécution de la procédure d'ajout de domaine par Codex sur un rendu neuf.
- `core/starter-python-api#validation-24` : REU-1 : test que chaque brique transverse est unique (erreurs, pagination, validation, transaction).
- `core/starter-python-api#validation-25` : MNT-1 : `make lint` sans avertissement (`ruff` et `mypy` strict sans avertissement).
- `core/starter-python-api#validation-26` : MNT-2 : présence du fichier de verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite.
- `core/starter-python-api#validation-27` : MNT-3 : relecture par Codex en suivant le `README.md` pas à pas.
- `core/starter-python-api#validation-28` : PRF-1 : test de démarrage et d'arrêt sur signal ; référence consignée.
- `core/starter-python-api#validation-29` : PRF-2 : test qui compte les requêtes SQL d'un appel de liste.
- `core/starter-python-api#validation-30` : PRF-3 : mesure de la taille de l'image et de la mémoire au repos ; référence consignée, échec de la CI au-delà de 20 % de dégradation.
- `core/starter-python-api#validation-31` : PRF-5 : test de redémarrage entre deux requêtes, session toujours valide.
- `core/starter-python-api#validation-32` : DAT-1 : `make migrate` sur base vide, deux fois.
- `core/starter-python-api#validation-33` : DAT-2 : suite d'intégration sur PostgreSQL réel, rejouable.
- `core/starter-python-api#validation-34` : OBS-1 : conformité sur santé et identifiant de requête ; test de désactivation des métriques.
- `core/starter-python-api#validation-35` : EXP-1 : construction de l'image de production en CI.
- `core/starter-python-api#validation-36` : PRV-1 : conformité de suppression de compte et test de journaux.
- `core/starter-python-api#validation-37` : QLT-1 : exécution de `make check` sur un rendu neuf.
- `core/starter-python-api#validation-38` : QLT-2 : rapport de couverture avec seuil imposé en CI.
- `core/starter-python-api#validation-39` : QLT-3 : historique des commits du lot, test rouge avant chaque correction.
- `core/starter-python-api#validation-40` : CTR-4 : exécution de la suite de conformité contre le back démarré par `make dev`.
- `core/starter-python-api#validation-41` : `remove-example` : rendu neuf, `make remove-example`, puis `make check` sans variable ajoutée : la suite tourne en profil `core` et reste verte ; témoin : `CO

## Révision de l'opérateur

- Le 27/11/2026, le mainteneur a fixé une règle d'arrêt de la boucle Codex, en écart au § 11 du cahier (« Codex n'a plus rien à ajouter ») : le lot est livré dès qu'une même ronde, sur le même delta, rend une revue adverse sans constat bloquant ni majeur ouvert et une revue de complétude sans manque majeur.
- La gravité est celle que Codex attribue : la question de complétude lui demande de classer chaque manque en majeur ou mineur, et l'agent ne reclasse jamais un constat.
- Les constats mineurs encore ouverts sont listés dans la description de la PR et dans le fichier de lot sous `## À vérifier avant fusion` ; la preuve exportée est la revue Codex réelle de cette ronde, sans réécriture de son verdict.
- Motif : depuis la ronde 19 du lot 04, la revue de complétude trouvait à chaque ronde 2 ou 3 nouveaux manques. La règle vaut pour les lots 04 à 11 et s'inscrit dans `## Décisions` de chaque lot comme une demande du mainteneur.


## Rondes

- revue 0 : 10 défaut(s) ouvert(s), verdict blocked
- revue 1 : 6 défaut(s) ouvert(s), verdict blocked
- revue 2 : 4 défaut(s) ouvert(s), verdict blocked
- revue 3 : 3 défaut(s) ouvert(s), verdict blocked
- revue 4 : 1 défaut(s) ouvert(s), verdict go avec réserves

## Fait

- Le socle back FastAPI (Python 3.14) est dans le gabarit sous `apps/api` quand `back_tech == 'python'` : SQL écrit à la main sur asyncpg, migrations Alembic en SQL, jetons vérifiés par PyJWT avec un cache de clés asynchrone, session web en base avec rotation exigée du jeton de rafraîchissement, règle d'accès obligatoire à l'enregistrement de chaque route, format d'erreur unique, corps JSON stricts et image distroless.
- Les lignes Python du référentiel de sécurité (259 exigences ASVS de niveau 2), la CI générée, Dependabot et le job `python-api` de la matrice sont écrits.
- Tous les constats des rondes 1 à 4 sont corrigés, chacun après un test rouge constaté (pool de connexions saturé, nombre trop long, JSON trop imbriqué, expiration en texte, domaine au nom long, `remove-example` sur une base déjà migrée, preuves de sécurité).
- La PR https://github.com/qhuy/ai_context/pull/59 est ouverte vers `claude/exciting-mayer-rfk4er` (commits `1413285b` et `af980f62`).

## Vérifié

- Le coordinateur a vérifié : branche poussée à `af980f62` ; PR 59 ouverte, hors brouillon, non fusionnée ; preuve `core/starter-python-api/review/2026-12-01-c1609e28.md` signée par Codex (`gpt-6-astra`, niveau risky), revue croisée, verdict « go avec réserves », sans chemin personnel.
- L'agent rapporte : `make check` vert sur un rendu (119 tests, couverture des services 100 %, de `auth` 95 %) ; volet réel du test du gabarit vert contre Keycloak, témoins rouges comme attendu ; suite complète sans régression (`BASELINE: ok reason=suite-verte`).
- Mesures sur arm64 : démarrage médian 0,768 s (base 0,758 s, plafond 3 s) ; image 126,6 Mo (plafond 150 Mo) ; mémoire au repos 54,3 Mo.

## Non vérifié

- La CI GitHub (Linux, amd64) n'a pas tourné, faute de facturation ; amd64 n'a pas de référence de performance mesurée.
- Le constat mineur P3 de Codex n'est pas corrigé.
- La règle `tech-python` n'a pas été relue par un praticien.

## Décisions

- La question : comment appliquer la règle d'arrêt du mainteneur (27/11), alors que `aic.sh dev round` livre dès le verdict « go avec réserves » ?
- Le choix retenu : les rondes 2 à 4 sont inscrites `blocked` tant qu'un majeur restait ouvert dans l'une des deux revues ; la ronde 5 porte le verdict réel de Codex. La gravité est celle de Codex et la règle ne lui a jamais été transmise.
- Pourquoi : c'est une demande du mainteneur, qui exige zéro majeur dans les deux revues sur le même delta.
- L'option écartée : inscrire « go avec réserves » dès la ronde 2 et livrer avec des majeurs ouverts.
- Si vous refusez : relire les rondes 2 à 4 ; le code ne change pas.
- Où le voir : `## Rondes` ci-dessus et le worklog de la fiche.

- La question : quel cahier donner à Codex pour la complétude ?
- Le choix retenu : une copie sans les paragraphes de la règle d'arrêt, gardée hors du dépôt.
- Pourquoi : la consigne interdit de transmettre cette règle à Codex.
- L'option écartée : le cahier intégral.
- Si vous refusez : relancer une ronde de complétude avec le cahier intégral.
- Où le voir : l'invite de complétude décrite dans le worklog.

- La question : comment `remove-example` traite-t-il l'historique des migrations ?
- Le choix retenu : la révision 0003 reste inchangée ; une dernière révision supprime la table, et sa descente la recrée.
- Pourquoi : une migration fusionnée ne se modifie jamais, une base déjà migrée doit encore migrer, et la descente complète doit rester possible.
- L'option écartée : rattacher les révisions à 0002 (casse les bases existantes) ou vider 0003.
- Si vous refusez : changer la cible `remove-example` et le test du gabarit.
- Où le voir : la fiche `core/starter-python-api` (§ Décisions) et le `Makefile` du socle.

- La question : que faire quand l'essai contredit la règle `tech-python` du preset ?
- Le choix retenu : corriger la règle après avoir éprouvé chaque écart (téléchargement synchrone des clés par `PyJWKClient`, portée de la transaction, lecture du corps après la règle d'accès, code 143 d'uvicorn, `Protocol` déclaré par son consommateur, `response_model` exigé, taille de l'image allégée, `InputModel` à profondeur bornée).
- Pourquoi : la règle sert de spécification (principe 1 du cahier).
- L'option écartée : suivre la règle telle quelle.
- Si vous refusez : revenir sur `tech-python.md.jinja` et sur le code qui en dépend.
- Où le voir : la fiche, « Autres règles du preset corrigées ».

- La question : quel accès à la base et quelles versions ?
- Le choix retenu : asyncpg direct, Python 3.14, versions exactes et verrouillées (fastapi 0.165.0, pydantic 2.14.4, pyjwt 2.15.1, alembic 1.20.1).
- Pourquoi : le même SQL écrit à la main que les socles Go et .NET, avec un contrôle statique du SQL constant.
- L'option écartée : l'ORM SQLAlchemy, ou Python 3.15.
- Si vous refusez : réécrire les dépôts et les migrations.
- Où le voir : la fiche (§ Décisions) et `pyproject.toml` du socle.

- La question : comment éviter les clones de copier instables et traiter les passes rouges sans rapport avec le lot ?
- Le choix retenu : la maintenance automatique de git est coupée par l'environnement pendant la suite ; une passe rouge par disque plein et un rouge de `test-hook-index-bounded-refresh` sous charge ont été rejoués, verts.
- Pourquoi : la cause des clones est établie au lot 08, et la consigne demande de rejouer un test instable.
- L'option écartée : modifier ces tests.
- Si vous refusez : rejouer la suite sans ces variables, sur un poste moins chargé.
- Où le voir : le worklog, « Vérifications avant la cinquième ronde ».

- La question : faut-il une référence de performance amd64 ?
- Le choix retenu : non ; la CI compare à l'image de la version de base construite sur son propre runner.
- Pourquoi : la construction émulée bloquait l'assistant d'identifiants de Docker Desktop.
- L'option écartée : une mesure émulée.
- Si vous refusez : mesurer sur une machine amd64.
- Où le voir : `perf-reference.json` du socle et le worklog.

## À vérifier avant fusion

- Mineur, revue adverse de Codex à la ronde 5 (P3) : la borne de 32 Kio des en-têtes porte sur les en-têtes déjà lus par uvicorn ; un en-tête précédé de 40 000 espaces reçu d'un seul bloc passe. Accepter ce mineur ou confier la borne au frontal de l'hébergement.
- Fiche co-propriétaire sans trace : la gate de fraîcheur avertit que `core/tech-python-preset` n'a pas de trace pour la règle `tech-python` modifiée.
- La PR 59 vise `claude/exciting-mayer-rfk4er`, qui ne contient que le lot 04 : elle porte aussi les commits des lots 05 à 08, à fusionner dans l'ordre.

## Après la fusion

- Faire démarrer la CI GitHub (job `python-api`, amd64) dès que la facturation le permet.
- Faire relire la règle `tech-python` par un praticien Python.

## Signalements

- Un conteneur arrêté `admiring_keller`, issu d'une construction échouée du lot, reste sur le poste : l'agent ne l'a pas supprimé.
- `tests/unit/test-starter-api-contract.sh` (lot 04) laisse toujours un réseau et un conteneur PostgreSQL par passe ; le disque du poste s'est aussi rempli pendant une passe.
- Hypothèse à vérifier dans un lot dédié : les socles Go et .NET pourraient avoir le même défaut de borne des en-têtes (P3), et leurs lignes de sécurité V5.1.3, V13.1.4 et V12.1.1 les mêmes preuves faibles après le retrait de l'exemple ; les lignes .NET V3.2.4 et V6.3.1 reprises côté Python n'ont été corrigées que pour Python.
- L'agent a écrit par erreur un fichier jetable `/tmp/dummy` pendant la gate.
