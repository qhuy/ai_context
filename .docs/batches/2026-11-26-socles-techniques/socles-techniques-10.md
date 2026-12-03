---
id: socles-techniques-10
scope: core
title: "Lot 10 du cahier — socle Flutter"
status: delivered
outcome: decisions-to-validate
pr: https://github.com/qhuy/ai_context/pull/72
depends_on:
  - socles-techniques-09
feature: core/starter-flutter-app
rounds: 7
tracking_pr: https://github.com/qhuy/ai_context/pull/23
---

# Lot 10 du cahier — socle Flutter

Lot 10 du chantier `2026-11-26-socles-techniques`, fiche `core/starter-flutter-app`, périmètre `core`, branche de lot `aic/core-socles-techniques-10`.

## Couverture

- `core/starter-flutter-app#attendu-1` : Pile (§ 7) : Dart, organisation par feature, `go_router`, gestion d'état unique (Riverpod), `flutter_appauth`, `flutter_secure_storage`, client Dart généré
- `core/starter-flutter-app#attendu-2` : Contenu minimal (§ 7) : l'application contient tout ce que liste la section Périmètre, de la navigation à la configuration de construction.
- `core/starter-flutter-app#attendu-3` : ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-flutter.md.
- `core/starter-flutter-app#attendu-4` : ARC-2 : les frontières (une feature n'importe pas une autre, l'interface ne contient pas de logique métier) sont verrouillées par un contrôle statique d'imp
- `core/starter-flutter-app#attendu-5` : ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable.
- `core/starter-flutter-app#attendu-6` : ARC-4 : le module « notes » traverse toutes les couches (écran liste, formulaire, requêtes, validation) et sert de modèle documenté.
- `core/starter-flutter-app#attendu-7` : AUT-5 : la connexion se fait dans le navigateur du système en Authorization Code + PKCE ; les jetons sont dans le trousseau sécurisé ; le rafraîchissement e
- `core/starter-flutter-app#attendu-8` : AUT-8 : changer de fournisseur d'identité ne demande que de la configuration côté application (adresse de l'émetteur et identifiant de client public).
- `core/starter-flutter-app#attendu-9` : SEC-5 : aucun secret dans le dépôt ni dans l'application ; `.env.example` sans valeur réelle.
- `core/starter-flutter-app#attendu-10` : SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI.
- `core/starter-flutter-app#attendu-11` : SEC-8 : chaque exigence applicable (ASVS pour le web, MASVS pour le mobile) pointe vers son test ou est marquée « à la charge du projet » dans `docs/securit
- `core/starter-flutter-app#attendu-12` : MOD-1 : ajouter une feature = copier le module d'exemple, procédure écrite en une page.
- `core/starter-flutter-app#attendu-13` : REU-1 : les composants `ui/` sont documentés dans `docs/design-system-registry.md`, pré-rempli avec les composants livrés.
- `core/starter-flutter-app#attendu-14` : REU-2 : le client d'API est généré depuis l'OpenAPI ; `make gen-client` ne produit aucune différence sur un rendu neuf.
- `core/starter-flutter-app#attendu-15` : MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement.
- `core/starter-flutter-app#attendu-16` : MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique générée.
- `core/starter-flutter-app#attendu-17` : MNT-3 : le `README.md` explique démarrer, structure, ajouter une feature, variables, déployer, retirer l'exemple.
- `core/starter-flutter-app#attendu-18` : PRF-4 : listes virtualisées, images dimensionnées, chargement différé des écrans ; taille du paquet mesurée et valeur consignée comme référence.
- `core/starter-flutter-app#attendu-19` : EXP-2 : profils de construction `development`, `preview`, `production`, version d'exécution explicite et guide de publication sur les stores sont livrés.
- `core/starter-flutter-app#attendu-20` : UX-1 : chaque écran livré gère chargement, vide, erreur, succès, en thème clair et sombre, avec textes en français et en anglais.
- `core/starter-flutter-app#attendu-21` : UX-2 : libellés, rôles et taille de cible sont corrects.
- `core/starter-flutter-app#attendu-22` : PRV-1 : données personnelles minimales ; la suppression de compte déclenche `DELETE /v1/me` et purge l'état local ; rien de personnel dans les journaux ni l'
- `core/starter-flutter-app#attendu-23` : QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests, construction et vulnérabilités du front.
- `core/starter-flutter-app#attendu-24` : QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de la session, seuil imposé en CI.
- `core/starter-flutter-app#attendu-25` : QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction.
- `core/starter-flutter-app#attendu-26` : CTR-5 : le client généré passe un scénario complet (connexion, création, liste, déconnexion) contre le back Go.
- `core/starter-flutter-app#validation-1` : Pile (§ 7) : `make check` sur un rendu neuf `front_tech=flutter`, `starter_code=true`, avec les versions figées.
- `core/starter-flutter-app#validation-2` : Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée.
- `core/starter-flutter-app#validation-3` : ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset.
- `core/starter-flutter-app#validation-4` : ARC-2 : contrôle d'imports Dart qui échoue en CI sur toute dépendance interdite entre features ; test témoin qui introduit une violation de frontière et v
- `core/starter-flutter-app#validation-5` : ARC-3 : revue et contrôle statique sur le point d'entrée unique et l'absence de variable globale mutable.
- `core/starter-flutter-app#validation-6` : ARC-4 : présence du module « notes » et de ses tests.
- `core/starter-flutter-app#validation-7` : AUT-5 : tests unitaires du module de session (rafraîchissement unique, purge à la déconnexion, stockage dans le trousseau) et scénario de bout en bout contr
- `core/starter-flutter-app#validation-8` : AUT-8 : test de configuration de la session avec deux émetteurs différents, sans changement de code.
- `core/starter-flutter-app#validation-9` : SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté.
- `core/starter-flutter-app#validation-10` : SEC-6 : le contrôle de dépendances Dart du lot (outil justifié dans la fiche) rejoué en CI.
- `core/starter-flutter-app#validation-11` : SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p
- `core/starter-flutter-app#validation-12` : MOD-1 : exécution de la procédure d'ajout de feature par Codex sur un rendu neuf.
- `core/starter-flutter-app#validation-13` : REU-1 : test : chaque composant générique livré figure au registry.
- `core/starter-flutter-app#validation-14` : REU-2 : CI : régénération du client sans différence.
- `core/starter-flutter-app#validation-15` : MNT-1 : `make lint` sans avertissement (`dart format` et `flutter analyze` sans avertissement).
- `core/starter-flutter-app#validation-16` : MNT-2 : présence du verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite.
- `core/starter-flutter-app#validation-17` : MNT-3 : relecture par Codex en suivant le `README.md` pas à pas.
- `core/starter-flutter-app#validation-18` : PRF-4 : contrôle statique de virtualisation et d'images dimensionnées ; mesure de la taille du paquet, référence consignée, échec de la CI au-delà de 20 
- `core/starter-flutter-app#validation-19` : EXP-2 : présence des trois profils de construction, de la version explicite et du guide ; construction du paquet en CI.
- `core/starter-flutter-app#validation-20` : UX-1 : tests de composants sur les quatre états de chaque écran, les deux thèmes et les deux langues.
- `core/starter-flutter-app#validation-21` : UX-2 : tests de widgets sur libellés sémantiques, rôles et taille de cible, et contrôle d'accessibilité de la plateforme.
- `core/starter-flutter-app#validation-22` : PRV-1 : test de suppression de compte (appel `DELETE /v1/me`, état local purgé) et test qui cherche une donnée personnelle dans les journaux.
- `core/starter-flutter-app#validation-23` : QLT-1 : exécution de `make check` sur un rendu neuf.
- `core/starter-flutter-app#validation-24` : QLT-2 : rapport de couverture avec seuil imposé en CI.
- `core/starter-flutter-app#validation-25` : QLT-3 : historique des commits du lot, test rouge avant chaque correction.
- `core/starter-flutter-app#validation-26` : CTR-5 : scénario de bout en bout (connexion, création, liste, déconnexion) lancé contre le back Go et le fournisseur d'identité de développement, rejoué 
- `core/starter-flutter-app#validation-27` : Front seul : rendu avec `back_tech=none` ; vérifier `apps/api/openapi.yaml` et `packages/api-client`, puis `make gen-client` et `make check` verts.
- `core/starter-flutter-app#validation-28` : `make remove-example` : retire les écrans d'exemple (notes) s'ils sont présents et régénère le client depuis l'OpenAPI sans notes ; `make check` reste vert

## Révision de l'opérateur

- Le 26/11/2026, le mainteneur a demandé que les trois technos front utilisent shadcn ; pour Flutter, la bibliothèque retenue est le paquet `shadcn_ui` (portage communautaire de shadcn/ui), à la place de Material.
- Le socle généré par ce lot construit ses écrans et composants avec cette bibliothèque, à la version stable courante figée dans le fichier de dépendances, et ses tests le prouvent.
- La règle de la techno, `template/.ai/rules/tech-flutter.md.jinja` (aujourd'hui `MaterialApp.router`, règle livrée par le lot 02, PR https://github.com/qhuy/ai_context/pull/25), est mise à jour pour imposer cette bibliothèque au lieu de la proposer ; le cahier des charges (§ 7, ligne de la techno) et la fiche du lot sont mis à jour dans la même branche, et le changement est inscrit dans `## Décisions` comme une demande du mainteneur.
- Le 27/11/2026, le mainteneur a fixé une règle d'arrêt de la boucle Codex, en écart au § 11 du cahier (« Codex n'a plus rien à ajouter ») : le lot est livré dès qu'une même ronde, sur le même delta, rend une revue adverse sans constat bloquant ni majeur ouvert et une revue de complétude sans manque majeur.
- La gravité est celle que Codex attribue : la question de complétude lui demande de classer chaque manque en majeur ou mineur, et l'agent ne reclasse jamais un constat.
- Les constats mineurs encore ouverts sont listés dans la description de la PR et dans le fichier de lot sous `## À vérifier avant fusion` ; la preuve exportée est la revue Codex réelle de cette ronde, sans réécriture de son verdict.
- Motif : depuis la ronde 19 du lot 04, la revue de complétude trouvait à chaque ronde 2 ou 3 nouveaux manques. La règle vaut pour les lots 04 à 11 et s'inscrit dans `## Décisions` de chaque lot comme une demande du mainteneur.
- Le 02/12/2026, le mainteneur a décidé que deux vérifications restent à la charge du projet qui adopte le socle Flutter, et non de ce lot : le parcours d'authentification sur appareil (émulateur Android et simulateur iOS : connexion, retour dans l'application, redémarrage, déconnexion ; AUT-5, MNT-3) et l'analyse de sécurité des bibliothèques natives iOS (pods ou SwiftPM ; SEC-6).
- Motif : ces deux vérifications exigent Xcode, CocoaPods ou SwiftPM et les émulateurs, absents du poste de construction, et le mainteneur ne veut pas immobiliser le poste pour les installer.
- Le socle le dit clairement : la documentation du projet généré (README de `apps/mobile` et `docs/security-baseline.md`) marque ces deux points « à la charge du projet », avec la marche à suivre ; le cahier et la fiche du lot sont mis à jour dans ce sens. Cette révision est une exigence du lot, transmise à Codex dans la revue de complétude.
- Ces deux points figurent dans `## À vérifier avant fusion` et dans la description de la PR.

## Rondes

- revue 0 : 9 défaut(s) ouvert(s), verdict blocked
- revue 1 : 11 défaut(s) ouvert(s), verdict blocked
- revue 2 : 5 défaut(s) ouvert(s), verdict blocked
- revue 3 : 6 défaut(s) ouvert(s), verdict blocked
- revue 4 : 4 défaut(s) ouvert(s), verdict blocked
- revue 5 : 2 défaut(s) ouvert(s), verdict blocked
- revue 6 : 2 défaut(s) ouvert(s), verdict blocked
- revue 7 : 0 défaut(s) ouvert(s), verdict go

## Fait

- Le socle front Flutter est dans le gabarit sous `apps/mobile` quand `front_tech == 'flutter'` : écrans et composants en `shadcn_ui` 0.61.2 (révision du 26/11), session OpenID Connect, client Dart généré depuis le contrat, contrôles en Dart et image d'outillage.
- La révision du mainteneur du 02/12 est appliquée : le README de `apps/mobile` et `docs/security-baseline.md` marquent le parcours natif sur appareil et l'analyse des bibliothèques iOS « à la charge du projet », avec leur marche à suivre.
- Chaque `flutter build` de l'image émulée est borné à 40 minutes et refait une fois, après un interblocage de 5 h 30 au passage 9.
- Les constats des rondes 1 à 7 sont corrigés, chacun après un test rouge constaté sur l'ancien code.
- La PR https://github.com/qhuy/ai_context/pull/72 est ouverte vers `main` (commits `80810f33` et `66686b5e`).

## Vérifié

- Le coordinateur a vérifié : PR 72 ouverte, hors brouillon, non fusionnée, fusionnable, 2 commits et 228 fichiers ; copie de travail propre et branche poussée ; preuve `core/starter-flutter-app/review/2026-12-03-5164e256.md` : codex, gpt-6-astra, niveau risky, croisée, verdict « go », sans chemin personnel.
- L'agent rapporte : volet réel du test du lot vert au passage 16 (21 contrôles, 3 793 s) ; suite complète 121 sur 121 (1 528 s) ; non-régression `BASELINE: ok` par rapport à `origin/main` ; 208 tests Flutter, couverture 98,9 % (logique métier) et 92,6 % (session).
- Mesures : paquet Android de publication (arm64) de 19 650 941 octets, valeur de référence avec un seuil à +20 % ; deux constructions identiques (307 entrées), environ 9 minutes chacune en conteneur émulé.

## Non vérifié

- La CI GitHub n'a pas tourné, faute de facturation.
- Le parcours de connexion sur un vrai appareil Android ou iOS et l'analyse des bibliothèques natives iOS : à la charge du projet (révision du 02/12).
- Codex n'a pas rejoué Docker ni Flutter dans son bac à sable : il s'appuie sur le journal du passage 16.

## Décisions

- La question : qui porte le parcours natif sur appareil et l'analyse des bibliothèques iOS, qui exigent Xcode, CocoaPods et des émulateurs absents du poste ?
- Le choix retenu : le projet qui adopte le socle, avec la marche à suivre dans le README de `apps/mobile` et `docs/security-baseline.md` ; c'est une demande du mainteneur (02/12), donnée à Codex comme exigence du lot.
- Pourquoi : ces outils manquent sur le poste de construction, et le mainteneur ne veut pas l'immobiliser pour les installer.
- L'option écartée : laisser le lot bloqué sur l'absence d'outils.
- Si vous refusez : fournir un poste équipé (Xcode, CocoaPods, émulateurs) et relancer une ronde.
- Où le voir : `## Révision de l'opérateur` ci-dessus, cahier § 10, fiche `core/starter-flutter-app` § Décisions.

- La question : vers quelle branche ouvrir la PR du lot ?
- Le choix retenu : `main` ; c'est une décision du coordinateur.
- Pourquoi : les socles 01 à 09 ont été fusionnés dans `main` par la PR #66, et la base du lot (`af980f62`) en fait partie ; la PR ne montre que le travail Flutter.
- L'option écartée : `claude/exciting-mayer-rfk4er`, devenue obsolète.
- Si vous refusez : changer la base de la PR 72.
- Où le voir : la PR 72 et le `resume_hint` de la fiche.

- La question : quelle base pour la non-régression, la branche du lot 09 ayant été supprimée après la PR #66 ?
- Le choix retenu : `origin/main`.
- Pourquoi : c'est la base de la PR, et `origin/aic/core-socles-techniques-09` n'existe plus.
- L'option écartée : restaurer la branche du lot 09.
- Si vous refusez : restaurer cette branche et relancer la non-régression.
- Où le voir : worklog de la fiche, section « Livraison ».

- La question : comment éviter qu'une construction Android émulée sous Rosetta reste bloquée sans fin ?
- Le choix retenu : `timeout -k 60 $(BUILD_TIMEOUT)` (40 minutes) sur chaque `flutter build`, une reprise, puis un échec explicite.
- Pourquoi : un interblocage de la JVM amd64 a figé le passage 9 pendant 5 h 30, sans activité processeur.
- L'option écartée : retirer le contrôle de construction, ou changer un réglage du poste.
- Si vous refusez : retirer la borne dans le `Makefile` de `apps/mobile`.
- Où le voir : le `Makefile` du socle et le test du lot (« borne de construction »).

- La question : quel cahier donner à Codex pour la complétude sans lui transmettre la règle d'arrêt ?
- Le choix retenu : une copie isolée du dépôt, avec un cahier sans les paragraphes du 27/11, vérifiée identique à chaque ronde.
- Pourquoi : la consigne interdit de transmettre la règle d'arrêt à Codex.
- L'option écartée : faire relire le dépôt réel tel quel.
- Si vous refusez : refaire la complétude sur le dépôt réel.
- Où le voir : le dossier temporaire de la session (`codex/r8`), hors dépôt.

## À vérifier avant fusion

- À la charge du projet : le parcours de connexion natif sur un appareil Android et iOS (connexion, retour, redémarrage, déconnexion).
- À la charge du projet : l'analyse des bibliothèques natives iOS (`Podfile.lock` ou `Package.resolved`).
- Mineur : le texte d'avancement de la fiche dit encore « revue Codex en cours » ; le corriger aurait périmé la preuve de revue.
- Mineur : `git diff --check` signale des espaces dans le client généré, sans défaut établi.
- Mineur : trois fiches co-propriétaires du registre du design system (`core/preset-ds-skeletons`, `core/starter-expo-app`, `core/starter-react-web`) ; le delta n'y ajoute que des branches Flutter.

## Après la fusion

- Mettre à jour l'avancement de la fiche et passer à sa clôture.
- Corriger `tests/unit/test-starter-api-contract.sh` (lot 04) pour qu'il retire ses conteneurs, réseaux et volumes.
- Publier une version (1.29.0) qui annonce le socle Flutter et la PR #67.

## Signalements

- `test-starter-api-contract.sh` a épuisé les plages réseau de Docker (28 réseaux `proj-*`) ; le mainteneur a fait supprimer 28 conteneurs, 28 réseaux et 108 volumes le 03/12, et un nouveau réseau est apparu au passage suivant.
- L'agent a été arrêté de l'extérieur le 03/12 à 06:46 UTC (code 137), sans doute au redémarrage de l'application, puis relancé.
- Les images `*-mobile-toolchain` s'accumulent dans Docker : une par rendu du test du lot.
- Des tests extérieurs au lot passent au rouge sous la charge de la suite parallèle et au vert seuls.
- Codex écrit ses journaux dans `/private/tmp`, hors du dossier fourni.
- Le compteur de `aic.sh dev round` (7) diffère du nombre de paires de revues menées (8).
