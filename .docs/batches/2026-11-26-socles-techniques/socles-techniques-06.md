---
id: socles-techniques-06
scope: core
title: "Lot 4 du cahier — socle Expo"
status: not-converged
outcome: not-delivered
pr: https://github.com/qhuy/ai_context/pull/42
depends_on:
  - socles-techniques-05
feature: core/starter-expo-app
rounds: 6
tracking_pr: https://github.com/qhuy/ai_context/pull/23
---

# Lot 4 du cahier — socle Expo

Lot 06 du chantier `2026-11-26-socles-techniques`, fiche `core/starter-expo-app`, périmètre `core`, branche de lot `aic/core-socles-techniques-06`.

## Couverture

- `core/starter-expo-app#attendu-1` : Pile (§ 7) : Expo Router, `expo-auth-session`, `expo-secure-store`, TanStack Query, React Hook Form + Zod, Jest, profils EAS ; cible web par cookie.
- `core/starter-expo-app#attendu-2` : Contenu minimal (§ 7) : l'application contient tout ce que liste la section Périmètre, de la navigation à la configuration de construction.
- `core/starter-expo-app#attendu-3` : ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-expo.md.
- `core/starter-expo-app#attendu-4` : ARC-2 : les frontières (une feature n'importe pas une autre, l'interface ne contient pas de logique métier) sont verrouillées par un contrôle statique d'imp
- `core/starter-expo-app#attendu-5` : ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable.
- `core/starter-expo-app#attendu-6` : ARC-4 : le module « notes » traverse toutes les couches (écran liste, formulaire, requêtes, validation) et sert de modèle documenté.
- `core/starter-expo-app#attendu-7` : AUT-5 : la connexion se fait dans le navigateur du système en Authorization Code + PKCE ; les jetons sont dans le trousseau sécurisé ; le rafraîchissement e
- `core/starter-expo-app#attendu-8` : AUT-6 : sur la cible web, aucune donnée de session n'est accessible au JavaScript ; la session passe par le cookie `HttpOnly; Secure; SameSite` porté par le b
- `core/starter-expo-app#attendu-9` : AUT-8 : changer de fournisseur d'identité ne demande que de la configuration côté application (adresse de l'émetteur et identifiant de client public).
- `core/starter-expo-app#attendu-10` : SEC-5 : aucun secret dans le dépôt ni dans l'application ; `.env.example` sans valeur réelle.
- `core/starter-expo-app#attendu-11` : SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI.
- `core/starter-expo-app#attendu-12` : SEC-8 : chaque exigence applicable (ASVS pour le web, MASVS pour le mobile) pointe vers son test ou est marquée « à la charge du projet » dans `docs/securit
- `core/starter-expo-app#attendu-13` : MOD-1 : ajouter une feature = copier le module d'exemple, procédure écrite en une page.
- `core/starter-expo-app#attendu-14` : REU-1 : les composants `ui/` sont documentés dans `docs/design-system-registry.md`, pré-rempli avec les composants livrés.
- `core/starter-expo-app#attendu-15` : REU-2 : le client d'API est généré depuis l'OpenAPI ; `make gen-client` ne produit aucune différence sur un rendu neuf.
- `core/starter-expo-app#attendu-16` : MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement.
- `core/starter-expo-app#attendu-17` : MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique générée.
- `core/starter-expo-app#attendu-18` : MNT-3 : le `README.md` explique démarrer, structure, ajouter une feature, variables, déployer, retirer l'exemple.
- `core/starter-expo-app#attendu-19` : PRF-4 : listes virtualisées, images dimensionnées, chargement différé des écrans ; taille du paquet mesurée et valeur consignée comme référence.
- `core/starter-expo-app#attendu-20` : EXP-2 : profils de construction `development`, `preview`, `production`, version d'exécution explicite et guide de publication sur les stores sont livrés.
- `core/starter-expo-app#attendu-21` : UX-1 : chaque écran livré gère chargement, vide, erreur, succès, en thème clair et sombre, avec textes en français et en anglais.
- `core/starter-expo-app#attendu-22` : UX-2 : libellés, rôles et taille de cible sont corrects, la navigation au clavier fonctionne sur la cible web.
- `core/starter-expo-app#attendu-23` : PRV-1 : données personnelles minimales ; la suppression de compte déclenche `DELETE /v1/me` et purge l'état local ; rien de personnel dans les journaux ni l'
- `core/starter-expo-app#attendu-24` : QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests, construction et vulnérabilités du front.
- `core/starter-expo-app#attendu-25` : QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de la session, seuil imposé en CI.
- `core/starter-expo-app#attendu-26` : QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction.
- `core/starter-expo-app#attendu-27` : CTR-5 : le client généré passe un scénario complet (connexion, création, liste, déconnexion) contre le back Go.
- `core/starter-expo-app#validation-1` : Pile (§ 7) : `make check` sur un rendu neuf `front_tech=expo`, `starter_code=true`, avec les versions figées.
- `core/starter-expo-app#validation-2` : Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée.
- `core/starter-expo-app#validation-3` : ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset.
- `core/starter-expo-app#validation-4` : ARC-2 : contrôle d'imports TypeScript qui échoue en CI sur toute dépendance interdite entre features ; test témoin qui introduit une violation de frontière
- `core/starter-expo-app#validation-5` : ARC-3 : revue et contrôle statique sur le point d'entrée unique et l'absence de variable globale mutable.
- `core/starter-expo-app#validation-6` : ARC-4 : présence du module « notes » et de ses tests.
- `core/starter-expo-app#validation-7` : AUT-5 : tests unitaires du module de session (rafraîchissement unique, purge à la déconnexion, stockage dans le trousseau) et scénario de bout en bout contr
- `core/starter-expo-app#validation-8` : AUT-6 : test de la cible web : aucun jeton dans le stockage du navigateur ni dans le JavaScript, en-tête CSRF envoyé sur les requêtes modifiantes, scénario 
- `core/starter-expo-app#validation-9` : AUT-8 : test de configuration de la session avec deux émetteurs différents, sans changement de code.
- `core/starter-expo-app#validation-10` : SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté.
- `core/starter-expo-app#validation-11` : SEC-6 : `npm audit` rejoué en CI.
- `core/starter-expo-app#validation-12` : SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p
- `core/starter-expo-app#validation-13` : MOD-1 : exécution de la procédure d'ajout de feature par Codex sur un rendu neuf.
- `core/starter-expo-app#validation-14` : REU-1 : test : chaque composant générique livré figure au registry.
- `core/starter-expo-app#validation-15` : REU-2 : CI : régénération du client sans différence.
- `core/starter-expo-app#validation-16` : MNT-1 : `make lint` sans avertissement (formatage, analyse statique et typage strict TypeScript).
- `core/starter-expo-app#validation-17` : MNT-2 : présence du verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite.
- `core/starter-expo-app#validation-18` : MNT-3 : relecture par Codex en suivant le `README.md` pas à pas.
- `core/starter-expo-app#validation-19` : PRF-4 : contrôle statique de virtualisation et d'images dimensionnées ; mesure de la taille du paquet, référence consignée, échec de la CI au-delà de 20 
- `core/starter-expo-app#validation-20` : EXP-2 : présence des trois profils EAS, de la version d'exécution et du guide ; export du paquet en CI.
- `core/starter-expo-app#validation-21` : UX-1 : tests de composants sur les quatre états de chaque écran, les deux thèmes et les deux langues.
- `core/starter-expo-app#validation-22` : UX-2 : contrôle d'accessibilité automatisé et tests de composants sur libellés, rôles et taille de cible ; navigation clavier testée sur la cible web.
- `core/starter-expo-app#validation-23` : PRV-1 : test de suppression de compte (appel `DELETE /v1/me`, état local purgé) et test qui cherche une donnée personnelle dans les journaux.
- `core/starter-expo-app#validation-24` : QLT-1 : exécution de `make check` sur un rendu neuf.
- `core/starter-expo-app#validation-25` : QLT-2 : rapport de couverture avec seuil imposé en CI.
- `core/starter-expo-app#validation-26` : QLT-3 : historique des commits du lot, test rouge avant chaque correction.
- `core/starter-expo-app#validation-27` : CTR-5 : scénario de bout en bout (connexion, création, liste, déconnexion) lancé contre le back Go et le fournisseur d'identité de développement, rejoué 
- `core/starter-expo-app#validation-28` : Front seul : rendu avec `back_tech=none` ; vérifier `apps/api/openapi.yaml` et `packages/api-client`, puis `make gen-client` et `make check` verts.
- `core/starter-expo-app#validation-29` : `make remove-example` : retire les écrans d'exemple (notes) s'ils sont présents et régénère le client depuis l'OpenAPI sans notes ; `make check` reste vert

## Révision de l'opérateur

- Le 26/11/2026, le mainteneur a demandé que les trois technos front utilisent shadcn ; pour Expo, la bibliothèque retenue est `react-native-reusables` (portage communautaire de shadcn/ui pour React Native, qui s'appuie sur NativeWind).
- Le socle généré par ce lot construit ses écrans et composants avec cette bibliothèque, à la version stable courante figée dans le fichier de dépendances, et ses tests le prouvent.
- La règle de la techno, `template/.ai/rules/tech-expo.md.jinja` (aujourd'hui « `StyleSheet` ou NativeWind au choix »), est mise à jour pour imposer cette bibliothèque au lieu de la proposer ; le cahier des charges (§ 7, ligne de la techno) et la fiche du lot sont mis à jour dans la même branche, et le changement est inscrit dans `## Décisions` comme une demande du mainteneur.
- Le 27/11/2026, le mainteneur a fixé une règle d'arrêt de la boucle Codex, en écart au § 11 du cahier (« Codex n'a plus rien à ajouter ») : le lot est livré dès qu'une même ronde, sur le même delta, rend une revue adverse sans constat bloquant ni majeur ouvert et une revue de complétude sans manque majeur.
- La gravité est celle que Codex attribue : la question de complétude lui demande de classer chaque manque en majeur ou mineur, et l'agent ne reclasse jamais un constat.
- Les constats mineurs encore ouverts sont listés dans la description de la PR et dans le fichier de lot sous `## À vérifier avant fusion` ; la preuve exportée est la revue Codex réelle de cette ronde, sans réécriture de son verdict.
- Motif : depuis la ronde 19 du lot 04, la revue de complétude trouvait à chaque ronde 2 ou 3 nouveaux manques. La règle vaut pour les lots 04 à 11 et s'inscrit dans `## Décisions` de chaque lot comme une demande du mainteneur.

## Rondes

- revue 0 : 13 défaut(s) ouvert(s), verdict blocked
- revue 1 : 4 défaut(s) ouvert(s), verdict blocked
- revue 2 : 4 défaut(s) ouvert(s), verdict blocked
- revue 3 : 3 défaut(s) ouvert(s), verdict blocked
- revue 4 : 5 défaut(s) ouvert(s), verdict blocked
- revue 5 : 5 défaut(s) ouvert(s), verdict blocked
- revue 6 : 5 défaut(s) ouvert(s), verdict blocked

## Fait

- Le socle Expo SDK 58 est livré dans `apps/mobile` : Expo Router, `expo-auth-session` (connexion par code avec PKCE), `expo-secure-store`, TanStack Query, React Hook Form avec Zod, i18next en français et en anglais, thèmes clair et sombre, Jest, Playwright et trois profils de construction EAS.
- L'interface est construite avec `react-native-reusables` sur NativeWind, comme l'a demandé le mainteneur : dix composants figés à la révision amont `7df9e76c65c6` et contrôlés par `scripts/check-reusables.mjs`.
- La session existe en deux versions : sur mobile, un jeton porteur rangé dans le trousseau ; sur le web, le cookie `HttpOnly` du back avec un jeton contre la falsification de requêtes (CSRF). Elle suit trois règles : la fin de session est locale et immédiate, chaque résultat est rattaché à sa session, aucune attente n'est sans limite.
- Le client TypeScript est généré depuis le contrat d'API, et `make gen-client` est reproductible.
- Un contrôle statique vérifie les frontières entre modules, l'absence d'état global modifiable, les couleurs et textes écrits en dur, les listes, les images, les icônes, les vues web et `eval` ; chaque règle a un test témoin qui prouve qu'elle détecte la faute.
- Le référentiel de sécurité du projet généré reçoit les 24 contrôles MASVS (mobile) et les 22 exigences ASVS de la cible web ; le README couvre les six sections attendues ; le registre des composants est pré-rempli.
- La CI générée installe Node 26 quand `apps/mobile` existe, Dependabot suit les dépendances npm, et la matrice CI du gabarit gagne un job `expo-app`.
- Les tailles de paquet sont consignées comme référence dans `scripts/bundle-reference.json` (web 2 102 804 octets, iOS 5 254 392, Android 5 246 529) ; la construction échoue au-delà de 20 % de plus. La couverture des lignes est de 96,95 % sur 222 tests.

## Vérifié

- `make check` est vert sur un projet Go × Expo fraîchement généré, et sur un front seul avant et après `make remove-example`, sans différence après `make gen-client`.
- Le scénario web passe contre le vrai back Go et Keycloak : connexion, notes, déconnexion au clavier seul, accessibilité en thème clair et sombre, tailles de cible sur cinq formats d'écran, cookie `HttpOnly; Secure; SameSite`, aucun jeton dans le navigateur.
- La session native passe contre Keycloak et le back Go : PKCE, renouvellement du jeton de rafraîchissement, révocation, puis refus 401.
- Une lecture directe de la base montre qu'une suppression de compte qui attend les requêtes déjà parties ne recrée pas le compte.
- Deux exports successifs du paquet sont identiques octet pour octet, bytecode Hermes compris.
- La suite complète du gabarit (117 tests sur 117), le test de fumée et la non-régression contre le lot 05 sont verts, selon le rapport de l'agent et ses journaux.
- Codex (gpt-6-astra, niveau élevé, revue croisée) a fait sept revues adverses et six revues de complétude ; il a aussi suivi la procédure d'ajout de module et relu le README pas à pas.
- Le coordinateur a vérifié par l'API GitHub le 29/11/2026 que la PR 42 est ouverte, en brouillon, non fusionnée, avec la base `claude/exciting-mayer-rfk4er` et la tête `0b3178b0`.

## Non vérifié

- Les parcours sur simulateur iOS, émulateur Android et appareil réel n'ont pas été vérifiés, car aucun n'existe sur le poste ; les modules natifs ne sont éprouvés qu'avec un navigateur et un trousseau simulés.
- Les constructions EAS, la publication sur les stores et EAS Update n'ont pas été vérifiées.
- La CI GitHub n'a pas démarré, faute de facturation : le job `expo-app` n'a jamais tourné.
- Le coordinateur n'a pas rejoué les tests ; les résultats ci-dessus viennent du rapport de l'agent et de ses journaux.

## Décisions

- La question : quelle bibliothèque d'interface utiliser, après la demande du mainteneur du 26/11/2026 ?
- Le choix retenu : `react-native-reusables` sur NativeWind 4.2.7 et Tailwind 3.4.19, avec l'outil 0.7.1 et les composants figés à la révision amont `7df9e76c65c6` ; la règle `tech-expo.md.jinja` l'impose et la ligne Expo du cahier (§ 7) est modifiée dans la branche du lot.
- Pourquoi : c'est la demande du mainteneur ; la bibliothèque ne publie pas de version de ses composants, la révision amont en tient lieu.
- L'option écartée : NativeWind 5, encore en version candidate.
- Si vous refusez : il faut revenir à `StyleSheet`, ce qui touche toute l'interface.
- Où le voir : cahier § 7, `template/.ai/rules/tech-expo.md.jinja`, `scripts/reusables.json` du socle.

- La question : quelle règle d'arrêt de la boucle Codex appliquer ?
- Le choix retenu : celle du mainteneur du 27/11/2026, sans jamais la transmettre à Codex ; l'agent dit avoir donné à Codex une copie du cahier sans ses deux lignes, et les journaux des revues ne la mentionnent pas.
- Pourquoi : c'est la demande du mainteneur, et la consigne du coordinateur de ne pas influencer les gravités.
- L'option écartée : retirer la règle du § 11.2 du cahier et des fiches des lots 04 et 05, qui la portent encore dans le dépôt.
- Si vous refusez : rien à défaire.
- Où le voir : les journaux des revues, hors dépôt (dossier temporaire `lot06-expo/` de la session).

- La question : la preuve exportée peut-elle différer de la revue de Codex ?
- Le choix retenu : oui, sur six lignes seulement : l'en-tête et la ligne finale passent de `blocked` à `non abouti`, une note de deux lignes dit que Codex a rendu `blocked`, et les chemins du poste deviennent relatifs. Une première preuve, périmée quand le pre-commit a modifié le delta, a été retirée ; la preuve livrée vient d'une septième revue adverse faite sur le delta commité.
- Pourquoi : le contrôle `check-review-evidence.sh` exige « non abouti » dans l'en-tête et dans le corps pour un lot non abouti, et le dépôt interdit les chemins personnels.
- L'option écartée : exporter le verdict `blocked` tel quel, que le contrôle refuse.
- Si vous refusez : la revue brute de Codex reste disponible hors dépôt.
- Où le voir : `.docs/features/core/starter-expo-app/review/2026-11-29-20443d99.md`.

- La question : quelles versions de la pile figer ?
- Le choix retenu : Expo SDK 58.1.0 et les versions qu'`expo install` associe à ce SDK, toutes figées sans intervalle, avec des surcharges pour `glob` 14.0.6, `minimatch` 11.0.9 (avis de sécurité modérés) et `playwright-core` 1.59.1.
- Pourquoi : la décision D13 du cahier, et `npm audit` doit rendre zéro.
- L'option écartée : des versions flottantes.
- Si vous refusez : il faut une montée de SDK dédiée.
- Où le voir : `apps/mobile/package.json` du socle.

- La question : sous quelle forme produire le client généré ?
- Le choix retenu : les types du contrat générés par `openapi-typescript` et appelés par `openapi-fetch` ; les fichiers TypeScript du client ne sont rendus que pour `front_tech=expo`.
- Pourquoi : aucun code écrit à la main, et aucun code d'exécution généré à relire.
- L'option écartée : un SDK complet généré par `@hey-api/openapi-ts`, encore en versions 0.x.
- Si vous refusez : il faut changer de générateur.
- Où le voir : `packages/api-client/Makefile`.

- La question : que faire sur un poste dont la version de Node n'est pas prise en charge par Expo SDK 58 (Node 25 par exemple) ?
- Le choix retenu : exécuter les commandes dans un conteneur Node 26.13.1 figé par son empreinte, comme le back Go le fait avec son image d'outils.
- Pourquoi : le principe 5 du cahier demande qu'un poste neuf avec Docker suffise.
- L'option écartée : exiger un Node local.
- Si vous refusez : il faut documenter Node comme prérequis.
- Où le voir : `apps/mobile/Makefile`.

- La question : comment l'application revient-elle de la connexion sur mobile ?
- Le choix retenu : le royaume Keycloak de développement devient un gabarit, qui déclare l'adresse `com.example.<nom>://auth/callback` pour Expo seulement ; l'identifiant est dérivé du nom du projet, de la même façon dans `app.config.ts`.
- Pourquoi : la règle `stack-auth.md` exige une adresse de retour exacte, jamais un joker.
- L'option écartée : un schéma fixe, ou une adresse à joker.
- Si vous refusez : il faut déclarer l'adresse à la main chez le fournisseur.
- Où le voir : `template/infra/idp/realm-app.json.jinja`.

- La question : sur quel port servir la cible web d'Expo ?
- Le choix retenu : le port 3000, déjà déclaré par le moteur comme adresse du front (`WEB_APP_URL`, CORS, royaume).
- Pourquoi : `.env.example` ne peut pas être un gabarit (règle GEN-4) ; sans ce port, `make dev` ne marcherait pas tel quel.
- L'option écartée : le port 8081 par défaut d'Expo.
- Si vous refusez : il faut changer `WEB_APP_URL`.
- Où le voir : cible `dev` de `apps/mobile/Makefile`.

- La question : la règle `stack-auth.md` dit qu'un rafraîchissement en échec purge la session : faut-il purger sur toute erreur ?
- Le choix retenu : la règle est précisée : un refus du fournisseur, ou une réponse sans nouveau jeton, purge la session ; un fournisseur injoignable ou en erreur garde la session et l'écran propose de réessayer.
- Pourquoi : c'est un constat de Codex à la ronde 1, et le principe 1 du cahier demande de corriger la règle dans le même lot.
- L'option écartée : déconnecter l'utilisateur à chaque coupure réseau.
- Si vous refusez : il faut revenir à la règle d'origine, au prix de déconnexions intempestives.
- Où le voir : `template/.ai/rules/stack-auth.md.jinja`.

- La question : quand le http non chiffré est-il accepté ?
- Le choix retenu : en développement seulement (poste, émulateur, réseau local) ; une construction locale ne peut viser que le poste, et les constructions EAS `preview` et `production` refusent le http dès la construction.
- Pourquoi : l'exigence MASVS-NETWORK-1 et les constats de Codex aux rondes 1 et 2.
- L'option écartée : accepter le http sur le réseau local en toute circonstance.
- Si vous refusez : il faut assouplir `lib/config`.
- Où le voir : `lib/config/index.ts`.

- La question : que faire d'un fournisseur d'identité qui ne déclare pas d'adresse de révocation des jetons ?
- Le choix retenu : le refuser à la connexion sur mobile.
- Pourquoi : la règle `stack-auth.md` exige la révocation à la déconnexion.
- L'option écartée : se contenter d'effacer les jetons sur l'appareil.
- Si vous refusez : rien ne change dans le code, mais certains fournisseurs, peut-être Supabase Auth, ne seront pas utilisables tels quels ; à vérifier au lot 11.
- Où le voir : `lib/auth/oidc.ts`.

- La question : que faire quand le résultat d'une suppression de compte est inconnu (erreur serveur, absence de réponse) ?
- Le choix retenu : un refus explicite (code 4xx) garde la session ; tout autre échec termine la session sans rien relire. Le test qui portait sur une erreur 503 porte désormais sur 403 et 429, et un nouveau test couvre le 503.
- Pourquoi : un compte peut-être supprimé serait recréé par le back à la première lecture.
- L'option écartée : garder la session après tout échec.
- Si vous refusez : le compte peut réapparaître après sa suppression.
- Où le voir : `features/account/hooks/useAccount.ts`.

- La question : comment rendre le bytecode Hermes reproductible d'une construction à l'autre ?
- Le choix retenu : un relais, placé à l'emplacement qu'Expo prévoit pour un autre compilateur (`REACT_NATIVE_OVERRIDE_HERMES_DIR`), qui appelle le compilateur sur un nom relatif ; l'empreinte compare alors tous les octets.
- Pourquoi : Expo donne au compilateur un chemin temporaire aléatoire, qui est écrit dans le bytecode.
- L'option écartée : exclure le bytecode de l'empreinte, ce que Codex a refusé à la ronde 5.
- Si vous refusez : l'exigence MNT-2 n'est plus prouvée pour le mobile.
- Où le voir : `scripts/build.mjs`.

- La question : comment le test du moteur doit-il traiter le front livré ?
- Le choix retenu : hors volet réel, il remplace le Makefile du front et celui du client par un bouchon, comme pour le back au lot 05 ; le vrai socle est éprouvé par `test-starter-expo-app.sh`.
- Pourquoi : la suite reste rapide et n'exige pas Node.
- L'option écartée : lancer le vrai `make check` Expo pour chaque entrée de la matrice.
- Si vous refusez : la suite gagne beaucoup de temps de calcul.
- Où le voir : `tests/unit/test-starter-engine.sh`.

- La question : où éprouver `make remove-example` dans le volet réel ?
- Le choix retenu : sur un projet fraîchement généré, et non plus sur celui que git vient de réécrire ; les assertions restent les mêmes, sans nouvelle tentative silencieuse.
- Pourquoi : deux fois sur neuf passages, le conteneur a déclaré absent un fichier pourtant présent juste après un `git reset` ; la cause n'est pas établie (hypothèse de l'agent : un retard du partage de fichiers de Docker Desktop).
- L'option écartée : relancer l'étape jusqu'à ce qu'elle passe.
- Si vous refusez : il faut revenir au projet réutilisé, et l'incident peut reparaître ; ce changement peut aussi masquer un vrai défaut.
- Où le voir : section « remove-example sur une paire neuve » de `tests/unit/test-starter-expo-app.sh`.

- La question : que faire de l'avancement automatique de quatre fiches d'autres lots par le pre-commit ?
- Le choix retenu : l'accepter tel que le dépôt le produit, le signaler, et refaire la revue de Codex sur le delta qui en résulte.
- Pourquoi : `--no-verify` est interdit, couper l'avancement automatique affaiblirait un contrôle, et écrire dans les fiches de ces lots sortirait du périmètre.
- L'option écartée : modifier les `touches:` de ces fiches.
- Si vous refusez : `/aic undo` remet les quatre fiches en `spec`.
- Où le voir : commit `958f5e33` et `.ai/.progress-history.jsonl`.

## À vérifier avant fusion

- [ ] Constat ouvert K1 (bloquant selon Codex) : sur le web, un compte connecté dans un autre onglet ne remplace pas le cache tant qu'aucune réponse 401 n'arrive (`lib/auth/session.web.ts`, `lib/api/SessionCache.tsx`).
- [ ] Constat ouvert K2 (majeur) : l'éditeur laisse modifier ou supprimer une note pendant son enregistrement (`features/notes/components/NoteEditor.tsx`, `NoteForm.tsx`).
- [ ] Constat ouvert L1 (majeur) : https n'est pas imposé aux adresses découvertes chez le fournisseur d'identité (`lib/auth/oidc.ts`).
- [ ] Constat ouvert L2 (mineur) : MASVS-PRIVACY-1 et Web V1.14.6 ne sont prouvés que par l'existence d'un fichier.
- [ ] Constat ouvert L3 (mineur) : le seuil de couverture est global, et non posé sur la seule logique métier et la session.
- [ ] Fiches co-propriétaires non tracées, à confirmer : `template/.ai/rules/stack-auth.md.jinja` et `template/.ai/rules/tech-expo.md.jinja` (fiche `core/tech-stack-presets`), `template/docs/design-system-registry.md.jinja` (fiche `core/preset-ds-skeletons`).
- [ ] La ligne `progress.step` de la fiche `core/starter-expo-app` dit encore « revue Codex à venir » ; la changer après la revue aurait périmé la preuve.
- [ ] Confirmer la décision sur l'essai `remove-example` déplacé vers un projet neuf, dont la cause d'échec n'est pas établie.

## Signalements

- Le pre-commit a passé de `spec` à `implement` quatre fiches de lots non commencés, `core/starter-flutter-app`, `core/starter-local-accounts`, `core/starter-python-api` et `core/starter-react-web`, parce que leurs `touches:` revendiquent `stack-auth.md.jinja` ou `design-system-registry.md.jinja` ; `/aic undo` défait ce changement.
- L'agent a supprimé, sans vérifier leur origine, des dossiers du dossier temporaire partagé avec les lots précédents (`r1`, `r2`, `r3`, `r5`, `m`, `cj`, `goback`, `tplsrc`), dont une partie appartenait sans doute au lot 05, et a généré un projet par-dessus `r4`, qui appartenait au lot 05 ; les preuves commitées du lot 05 ne sont pas touchées.
- L'agent signale ses écarts de méthode, consignés au worklog : application écrite avant ses tests au départ, deux assertions affaiblies puis rétablies, des comptes de tests annoncés faux, et « ESLint sans avertissement » affirmé alors qu'ESLint ne tournait pas (corrigé, deux vrais constats trouvés puis corrigés).
- Restent sur le poste des volumes Docker de cache de dépendances (`frontseul-3483435675-*`, `proj-*`, `r1-*`, `r5-*`) et de petits fichiers de travail dans `/tmp` laissés par l'agent et par Codex ; aucun conteneur du lot n'est actif.
- Deux fichiers du dépôt hors de ce lot contiennent un chemin personnel : `.docs/features/quality/doc-freshness/a1-complement-validation.md` et `.docs/features/quality/review-evidence-gate/review/2026-10-04-885354f2-discussion-0036.md`.

## Raison

- La boucle de correction ne converge pas : chaque ronde a corrigé ses constats, mais Codex en a trouvé de nouveaux à la suivante, surtout dans la gestion de la session (changement d'utilisateur, attentes sans fin, résultats tardifs, onglets multiples).
- Le nombre de défauts ouverts est passé de 13 à 4, 4, 3, puis 5 et 5 ; `aic.sh dev round` a rendu `not-converged` à la ronde 6, car il n'a pas baissé deux rondes de suite.
- La règle d'arrêt du mainteneur n'a pas permis la livraison : un constat bloquant et deux majeurs restent ouverts.

## Conservé

- La branche `aic/core-socles-techniques-06` (commits `958f5e33` et `0b3178b0`), poussée sans forcer, et la PR https://github.com/qhuy/ai_context/pull/42 en brouillon, titrée « [non abouti] ».
- Le worklog de la fiche `core/starter-expo-app`, avec chaque ronde, ses constats, ses corrections, les preuves rouges puis vertes et la table de traçabilité.
- La copie de travail `aic-wt/lot06`, propre, et hors dépôt les revues brutes de Codex et les journaux des essais réels dans le dossier temporaire de la session (`lot06-expo/`).

## Pour relancer

- Corriger K1, K2, L1, L2 et L3 sur la branche `aic/core-socles-techniques-06`, par une reprise hors de l'option de chantier autonome, comme pour les lots 03 et 04.
- Rejouer `AIC_STARTER_LIVE=1 bash tests/unit/test-starter-expo-app.sh` et la suite complète, puis soumettre de nouveau à Codex la revue adverse et la revue de complétude.
- Une fois livré, faire passer la PR 42 hors brouillon et inscrire le lot en `delivered` ; les lots 07 à 11 en dépendent dans la chaîne.
