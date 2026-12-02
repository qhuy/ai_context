---
id: socles-techniques-10
scope: core
title: "Lot 10 du cahier — socle Flutter"
status: running
depends_on:
  - socles-techniques-09
feature: core/starter-flutter-app
rounds: 3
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
