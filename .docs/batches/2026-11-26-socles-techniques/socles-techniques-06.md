---
id: socles-techniques-06
scope: core
title: "Lot 4 du cahier — socle Expo"
status: delivered
outcome: decisions-to-validate
pr: https://github.com/qhuy/ai_context/pull/42
depends_on:
  - socles-techniques-05
feature: core/starter-expo-app
rounds: 13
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
- revue 7 : 3 défaut(s) ouvert(s), verdict blocked
- revue 8 : 2 défaut(s) ouvert(s), verdict blocked
- revue 9 : 4 défaut(s) ouvert(s), verdict blocked
- revue 10 : 2 défaut(s) ouvert(s), verdict blocked
- revue 11 : 2 défaut(s) ouvert(s), verdict blocked
- revue 12 : 2 défaut(s) ouvert(s), verdict blocked
- revue 13 : 2 défaut(s) ouvert(s), verdict go

## Fait

- Le socle Expo SDK 58 est livré dans `apps/mobile`. Il comprend Expo Router, `expo-auth-session` (connexion par code avec PKCE), `expo-secure-store`, TanStack Query, React Hook Form avec Zod, i18next en français et en anglais, les thèmes clair et sombre, Jest, Playwright et trois profils de construction EAS.
- L'interface est construite avec `react-native-reusables` sur NativeWind, comme l'a demandé le mainteneur. Les composants sont figés à la révision amont `7df9e76c65c6` et contrôlés par `scripts/check-reusables.mjs`. L'ajout d'un nouveau composant est prouvé jusqu'à `make lint`.
- La session existe en deux versions. Sur mobile, elle repose sur un jeton porteur rangé dans le trousseau. Sur le web, elle repose sur le cookie `HttpOnly` du back et sur un jeton contre la falsification de requêtes (CSRF).
- Sur le web, la session est rattachée au compte lu dans `/auth/session`, et les onglets se préviennent par `BroadcastChannel`, sans donnée personnelle.
- Toute relecture de la session vaut vérification du compte. C'est le cas qu'elle suive le signal d'un onglet, un retour au premier plan, un refus 401, un jeton CSRF refusé ou une déconnexion refusée.
- Tant que le compte n'est pas vérifié, aucune requête ne part et aucune réponse n'est remise. Seule la lecture la plus récente peut confirmer le compte, et un échec de cette lecture laisse le compte « inconnu ».
- Une seule opération à la fois est possible sur une note, et la saisie est bloquée pendant l'enregistrement.
- Le https est imposé aux adresses annoncées par le fournisseur d'identité.
- La référence de support s'affiche sous chaque erreur.
- `openapi-fetch` n'est permis que dans `lib/api` et `lib/auth`.
- Les seuils de couverture sont de 80 % sur `features/` et sur `lib/auth/`, en plus du seuil global.
- Le référentiel de sécurité du projet généré pointe vers des tests ou des contrôles nommés. Il couvre les 24 contrôles MASVS et 23 exigences ASVS de la cible web, dont V9.1.1. Les permissions sont contrôlées sur la configuration réellement produite : Face ID et le stockage externe sont retirés.
- Le client TypeScript est généré depuis le contrat d'API, et `make gen-client` est reproductible. Le chargement des écrans à la demande est prouvé route par route.
- La CI générée installe Node 26 quand `apps/mobile` existe, Dependabot suit les dépendances npm, et la matrice CI du gabarit gagne un job `expo-app`.
- La PR https://github.com/qhuy/ai_context/pull/42 est à jour. Elle porte les commits `bfd34e64` (le code) et `fd47699b` (le worklog), et elle est sortie du brouillon.

## Vérifié

- Codex (gpt-6-astra, niveau élevé, revue croisée) a fait 13 rondes après la mise en route. À la ronde 13, la revue adverse rend `VERDICT: go` et la revue de complétude rend « 2 manques (0 majeurs, 2 mineurs) ». La règle d'arrêt du mainteneur est donc remplie. Le coordinateur l'a lu lui-même dans les journaux de Codex, `codex/adverse-r13.md` et `codex/completude-r13.log`, du dossier temporaire `lot06-expo/`.
- Le coordinateur a vérifié la preuve exportée `.docs/features/core/starter-expo-app/review/2026-11-30-07189951.md`. Elle indique `reviewer: codex`, `crossed: yes` et `verdict: go`, et ne contient aucun chemin personnel.
- Le coordinateur a vérifié que la branche locale et la branche distante sont toutes les deux à `fd47699b`, avec une copie de travail propre.
- Le 30/11/2026, le coordinateur a vérifié par l'API GitHub que la PR 42 n'est plus en brouillon, qu'elle a pour base `claude/exciting-mayer-rfk4er` et pour tête `fd47699b`.
- D'après le rapport de l'agent et ses journaux, sur le delta relu par Codex (`sha256:07189951…`) :
  - Jest passe 270 tests sur 270, avec 95,9 % des lignes couvertes ;
  - les 14 mutations des gardes de session sont toutes détectées ;
  - le volet réel de `tests/unit/test-starter-expo-app.sh`, contre le vrai back Go et Keycloak, est vert en 683 s ;
  - la suite complète passe 117 tests sur 117, et le test de fumée est vert ;
  - la non-régression contre le lot 05 rend `BASELINE: ok` ;
  - aic-ship rend `GO`, et la fraîcheur stricte et le contrôle de périmètre du commit sont verts.
- Toujours d'après l'agent, `test-dev-batch` et `test-debate-config` ont échoué une fois sous charge pendant la suite complète. Relancés seuls, ils sont verts. La suite a ensuite été rejouée en entier, et elle est verte.

## Non vérifié

- Le vrai `BroadcastChannel` entre deux pages n'est éprouvé que par un faux canal sous Jest.
- Les parcours sur simulateur iOS, émulateur Android et appareil réel n'ont pas été vérifiés, car aucun n'existe sur le poste. Les constructions EAS, la publication sur les stores et EAS Update ne l'ont pas été non plus.
- La CI GitHub n'a pas démarré, faute de facturation : le job `expo-app` n'a jamais tourné.
- Le coordinateur n'a pas rejoué les tests. Les résultats viennent du rapport de l'agent et de ses journaux.

## Décisions

- La question : quelle bibliothèque d'interface utiliser, après la demande du mainteneur du 26/11/2026 ?
- Le choix retenu : `react-native-reusables` sur NativeWind 4.2.7 et Tailwind 3.4.19, avec l'outil 0.7.1 et les composants figés à la révision amont `7df9e76c65c6`. La règle `tech-expo.md.jinja` l'impose, et la ligne Expo du cahier (§ 7) est modifiée dans la branche du lot.
- Pourquoi : c'est la demande du mainteneur. La bibliothèque ne publie pas de version de ses composants, et la révision amont en tient lieu.
- L'option écartée : NativeWind 5, encore en version candidate.
- Si vous refusez : il faut revenir à `StyleSheet`, ce qui touche toute l'interface.
- Où le voir : cahier § 7, `template/.ai/rules/tech-expo.md.jinja`, `scripts/reusables.json` du socle.

- La question : quelle règle d'arrêt de la boucle Codex appliquer ?
- Le choix retenu : celle du mainteneur du 27/11/2026, sans jamais la transmettre à Codex. L'agent a donné à Codex une copie du cahier sans ses deux lignes, et un classement en majeur ou mineur demandé sans critère.
- Pourquoi : c'est la demande du mainteneur, et la consigne du coordinateur est de ne pas influencer les gravités.
- L'option écartée : retirer la règle du § 11.2 du cahier et des fiches des lots 04 et 05, qui la portent encore dans le dépôt.
- Si vous refusez : rien à défaire.
- Où le voir : `codex/prompt.sh` et les journaux des revues, hors dépôt (dossier temporaire `lot06-expo/` de la session).

- La question : comment reprendre le lot après son inscription « non abouti » à la ronde 6 ?
- Le choix retenu : le mainteneur a demandé la correction le 29/11/2026. Elle a été faite sur la branche du lot, hors de l'option de chantier autonome, sans lancer `aic.sh dev round`, qui écrit dans la branche de suivi. Le coordinateur a recopié les revues 7 à 13 dans `## Rondes`, à partir des journaux de Codex.
- Pourquoi : la procédure de relance d'un lot non abouti (`dev-chantier.md`, « Relance demandée par l'opérateur ») exclut cette commande. De plus, la consigne interdisait à l'agent d'écrire dans la branche de suivi.
- L'option écartée : laisser l'agent lancer `aic.sh dev round`, ce qui aurait écrit dans la copie de suivi.
- Si vous refusez : les lignes 7 à 13 de `## Rondes` peuvent être retirées. Les journaux de Codex restent la source.
- Où le voir : `codex/adverse-r7.md` à `codex/adverse-r13.md` et `codex/completude-r*.log`, dans le dossier temporaire `lot06-expo/`.

- La question : quelles preuves de revue garder dans le dépôt ?
- Le choix retenu : la preuve « non abouti » du commit `958f5e33` reste en place, et la nouvelle preuve de la ronde 13 s'y ajoute. Dans la nouvelle preuve, seule une modification a été faite : un chemin du poste, à la ligne « Sources », est rendu relatif. Le verdict `go` n'est pas touché.
- Pourquoi : le dépôt interdit les chemins personnels, et la preuve doit être la vraie revue de Codex.
- L'option écartée : toute autre retouche de la revue.
- Si vous refusez : la revue brute de Codex reste disponible hors dépôt.
- Où le voir : `.docs/features/core/starter-expo-app/review/2026-11-30-07189951.md` et `review/2026-11-29-20443d99.md`.

- La question : quels verdicts de Codex retenir quand le relecteur a changé en cours de route ?
- Le choix retenu : seuls les verdicts rendus par Codex en revue croisée (`reviewer=codex crossed=yes`) sont retenus. Le premier essai de la ronde 8 n'est pas retenu : faute de crédit Codex, `adverse-review.sh` l'avait confié à Claude, tout en affichant `ok`. Une ancienne septième revue adverse est rangée à part.
- Pourquoi : la consigne du mainteneur est de ne jamais remplacer Codex.
- L'option écartée : retenir le verdict de Claude.
- Si vous refusez : rien à défaire. La ronde 8 a été rejouée par Codex après la recharge du crédit.
- Où le voir : `codex/repli-claude-essai1-*` et `codex/adverse-r7-delta-final-ancien.md`, dans le dossier temporaire `lot06-expo/`.

- La question : comment rendre la session web sûre quand plusieurs onglets changent de compte (constats K1, M1, N1, P1, Q1, R1, S1 et S2) ?
- Le choix retenu : une seule cause est traitée : l'identité de la session est le compte lu dans `/auth/session`. Toute relecture devient une attente commune, numérotée, que les requêtes attendent avant d'envoyer et avant de remettre une réponse (`AuthTransport.settled`, attente bornée à 10 s). Une lecture expirée ou remplacée ne change rien. Un échec laisse le compte inconnu, et la requête suivante retente. Un signal reçu pendant une suppression de compte rend le compte inconnu, sans relecture.
- Pourquoi : chaque correction ponctuelle faisait apparaître un cas voisin à la ronde suivante.
- L'option écartée : garder l'état de la session dans `localStorage`, ou terminer la session à chaque signal d'un autre onglet.
- Si vous refusez : il faut réécrire `lib/auth/session.web.ts`. Plus de 50 tests de session en dépendent.
- Où le voir : `lib/auth/session.web.ts`, `lib/api/client.ts`, `lib/auth/session.web.test.ts`, `lib/testing/browser.ts`.

- La question : `settled` doit-il être obligatoire dans l'interface de transport ?
- Le choix retenu : non, il est facultatif. Seule la session web le fournit, et elle est testée.
- Pourquoi : la session native n'a pas d'onglets, donc rien à attendre.
- L'option écartée : rendre `settled` obligatoire pour toutes les plateformes.
- Si vous refusez : il faut ajouter une attente vide à la session native. Un futur transport web qui oublierait `settled` perdrait sinon la protection.
- Où le voir : `lib/api/client.ts`.

- La question : comment éviter qu'une note perde ce qui est tapé pendant un enregistrement (constat K2) ?
- Le choix retenu : une seule opération à la fois. Les actions sont désactivées et les champs sont en lecture seule pendant un enregistrement ou une suppression.
- Pourquoi : rien de ce que l'utilisateur tape ne doit être perdu.
- L'option écartée : une file d'attente des opérations.
- Si vous refusez : il faut concevoir une file d'attente et ses tests.
- Où le voir : `features/notes/components/NoteEditor.tsx`.

- La question : faut-il imposer le https aux adresses annoncées par le fournisseur d'identité (constat L1) ?
- Le choix retenu : oui. `allowsAddress` vient de la configuration et est appliqué par `discover()`. Une adresse refusée a pour raison `insecure_endpoint`. L'attendu du test de configuration est complété, sans être affaibli.
- Pourquoi : l'exigence MASVS-NETWORK-1.
- L'option écartée : contrôler seulement l'adresse de l'émetteur.
- Si vous refusez : une adresse en http annoncée par le fournisseur serait suivie.
- Où le voir : `lib/auth/oidc.ts`, `lib/config/index.ts`.

- La question : qu'est-ce qui vaut preuve dans le référentiel de sécurité (constats L2, P4 et R2) ?
- Le choix retenu : un test ou un contrôle nommé. Un fichier seul n'est accepté que pour trois contrôles. La ligne Web V9.1.1 est ajoutée. MASVS-PRIVACY-1 est vérifié sur la configuration produite par `expo config --type introspect`, avec `faceIDPermission: false`, et `VIBRATE` et le stockage externe dans `blockedPermissions`.
- Pourquoi : l'existence d'un fichier ne prouve rien.
- L'option écartée : garder les preuves par fichier, et tester seulement `app.config.ts` brut.
- Si vous refusez : il faut revenir à des preuves que Codex a jugées insuffisantes.
- Où le voir : `template/docs/security-baseline.md.jinja`, `lib/config/appConfig.test.ts`.

- La question : où poser les seuils de couverture (constat L3) ?
- Le choix retenu : 80 % pour `./features/` et pour `./lib/auth/`, en plus du seuil global.
- Pourquoi : l'exigence QLT-2 vise la logique métier et la session.
- L'option écartée : un seuil global seul.
- Si vous refusez : une logique peu couverte pourrait passer sous la moyenne globale.
- Où le voir : `jest.config.js`.

- La question : comment étendre les contrôles statiques après les constats M2, P2 et P3 ?
- Le choix retenu : `openapi-fetch` est refusé hors de `lib/api` et `lib/auth`. `Pressable` est refusé hors des primitives, et `NoteRow` passe par `Button`. Chaque route doit produire un fichier web non vide. Chaque règle a un témoin rouge.
- Pourquoi : un client construit ailleurs contournerait la session, et compter les fichiers ne prouvait pas le chargement à la demande.
- L'option écartée : déclarer des exceptions, ou comparer seulement un total de fichiers.
- Si vous refusez : il faut retirer ces règles de `check-architecture.mjs` et `bundle-size.mjs`.
- Où le voir : `scripts/check-architecture.mjs`, `scripts/bundle-size.mjs`.

- La question : comment prouver l'ajout d'un composant d'interface (constat N2) et fixer ses versions (constat Q2) ?
- Le choix retenu : après `--add`, une installation à version exacte, puis `make lint`, qui est rouge sans les dépendances. `expo-updates` est figé à `58.0.23`, la version du SDK lue dans `bundledNativeModules.json`. Le test vérifie toute commande `expo install` du guide.
- Pourquoi : la provenance seule ne prouve pas que le composant compile, et la décision D13 exige des versions exactes.
- L'option écartée : une installation automatique par le script, ou `npx expo install` sans version.
- Si vous refusez : il faut revenir à une procédure non prouvée.
- Où le voir : `scripts/check-reusables.mjs`, `template/docs/design-system-registry.md.jinja`, `README.md.jinja`.

- La question : que faire des mutations qui survivaient aux tests ?
- Le choix retenu : les gardes équivalentes sont retirées, par exemple `!gate.isClosed()` dans `check`. Les tests sont rendus déterministes ou renforcés, jusqu'à ce que toutes les mutations soient détectées.
- Pourquoi : pas de code mort, et pas de garde sans test.
- L'option écartée : ignorer les mutations survivantes.
- Si vous refusez : rien ne change dans le comportement.
- Où le voir : worklog de `core/starter-expo-app`.

- La question : comment garder les tests R1 valides après `make remove-example` ?
- Le choix retenu : leur requête modifiante passe par `/v1/any`, un chemin hors de l'exemple.
- Pourquoi : `make remove-example` retire `notes` du contrat, et le typage échouait.
- L'option écartée : supprimer ces tests.
- Si vous refusez : le retrait de l'exemple redevient rouge.
- Où le voir : `lib/auth/session.web.test.ts`.

- La question : quelles versions de la pile figer ?
- Le choix retenu : Expo SDK 58.1.0 et les versions qu'`expo install` associe à ce SDK, toutes figées sans intervalle. Des surcharges fixent `glob` 14.0.6, `minimatch` 11.0.9 (avis de sécurité modérés) et `playwright-core` 1.59.1.
- Pourquoi : la décision D13 du cahier, et `npm audit` doit rendre zéro.
- L'option écartée : des versions flottantes.
- Si vous refusez : il faut une montée de SDK dédiée.
- Où le voir : `apps/mobile/package.json` du socle.

- La question : sous quelle forme produire le client généré ?
- Le choix retenu : les types du contrat sont générés par `openapi-typescript` et appelés par `openapi-fetch`. Les fichiers TypeScript du client ne sont rendus que pour `front_tech=expo`.
- Pourquoi : aucun code écrit à la main, et aucun code d'exécution généré à relire.
- L'option écartée : un SDK complet généré par `@hey-api/openapi-ts`, encore en versions 0.x.
- Si vous refusez : il faut changer de générateur.
- Où le voir : `packages/api-client/Makefile`.

- La question : que faire sur un poste dont la version de Node n'est pas prise en charge par Expo SDK 58 (Node 25 par exemple) ?
- Le choix retenu : exécuter les commandes dans un conteneur Node 26.13.1, figé par son empreinte, comme le back Go le fait avec son image d'outils.
- Pourquoi : le principe 5 du cahier demande qu'un poste neuf avec Docker suffise.
- L'option écartée : exiger un Node local.
- Si vous refusez : il faut documenter Node comme prérequis.
- Où le voir : `apps/mobile/Makefile`.

- La question : comment l'application revient-elle de la connexion sur mobile ?
- Le choix retenu : le royaume Keycloak de développement devient un gabarit. Il déclare l'adresse `com.example.<nom>://auth/callback`, pour Expo seulement. L'identifiant est dérivé du nom du projet, de la même façon dans `app.config.ts`.
- Pourquoi : la règle `stack-auth.md` exige une adresse de retour exacte, jamais un joker.
- L'option écartée : un schéma fixe, ou une adresse à joker.
- Si vous refusez : il faut déclarer l'adresse à la main chez le fournisseur.
- Où le voir : `template/infra/idp/realm-app.json.jinja`.

- La question : sur quel port servir la cible web d'Expo ?
- Le choix retenu : le port 3000, déjà déclaré par le moteur comme adresse du front (`WEB_APP_URL`, CORS, royaume).
- Pourquoi : `.env.example` ne peut pas être un gabarit (règle GEN-4). Sans ce port, `make dev` ne marcherait pas tel quel.
- L'option écartée : le port 8081 par défaut d'Expo.
- Si vous refusez : il faut changer `WEB_APP_URL`.
- Où le voir : cible `dev` de `apps/mobile/Makefile`.

- La question : la règle `stack-auth.md` dit qu'un rafraîchissement en échec purge la session : faut-il purger sur toute erreur ?
- Le choix retenu : la règle est précisée. Un refus du fournisseur, ou une réponse sans nouveau jeton, purge la session. Un fournisseur injoignable ou en erreur garde la session, et l'écran propose de réessayer.
- Pourquoi : c'est un constat de Codex à la ronde 1, et le principe 1 du cahier demande de corriger la règle dans le même lot.
- L'option écartée : déconnecter l'utilisateur à chaque coupure réseau.
- Si vous refusez : il faut revenir à la règle d'origine, au prix de déconnexions intempestives.
- Où le voir : `template/.ai/rules/stack-auth.md.jinja`.

- La question : quand le http non chiffré est-il accepté ?
- Le choix retenu : en développement seulement (poste, émulateur, réseau local). Une construction locale ne peut viser que le poste, et les constructions EAS `preview` et `production` refusent le http dès la construction.
- Pourquoi : l'exigence MASVS-NETWORK-1 et les constats de Codex aux rondes 1 et 2.
- L'option écartée : accepter le http sur le réseau local en toute circonstance.
- Si vous refusez : il faut assouplir `lib/config`.
- Où le voir : `lib/config/index.ts`.

- La question : que faire d'un fournisseur d'identité qui ne déclare pas d'adresse de révocation des jetons ?
- Le choix retenu : le refuser à la connexion sur mobile.
- Pourquoi : la règle `stack-auth.md` exige la révocation à la déconnexion.
- L'option écartée : se contenter d'effacer les jetons sur l'appareil.
- Si vous refusez : rien ne change dans le code, mais certains fournisseurs, peut-être Supabase Auth, ne seront pas utilisables tels quels. C'est à vérifier au lot 11.
- Où le voir : `lib/auth/oidc.ts`.

- La question : que faire quand le résultat d'une suppression de compte est inconnu (erreur serveur, absence de réponse) ?
- Le choix retenu : un refus explicite (code 4xx) garde la session. Tout autre échec termine la session sans rien relire, et les requêtes sont retenues pendant la suppression.
- Pourquoi : un compte peut-être supprimé serait recréé par le back à la première lecture.
- L'option écartée : garder la session après tout échec.
- Si vous refusez : le compte peut réapparaître après sa suppression.
- Où le voir : `features/account/hooks/useAccount.ts`.

- La question : comment rendre le bytecode Hermes reproductible d'une construction à l'autre ?
- Le choix retenu : un relais, placé à l'emplacement qu'Expo prévoit pour un autre compilateur (`REACT_NATIVE_OVERRIDE_HERMES_DIR`), appelle le compilateur sur un nom relatif. L'empreinte compare alors tous les octets.
- Pourquoi : Expo donne au compilateur un chemin temporaire aléatoire, qui est écrit dans le bytecode.
- L'option écartée : exclure le bytecode de l'empreinte, ce que Codex a refusé à la ronde 5.
- Si vous refusez : l'exigence MNT-2 n'est plus prouvée pour le mobile.
- Où le voir : `scripts/build.mjs`.

- La question : comment le test du moteur doit-il traiter le front livré ?
- Le choix retenu : hors volet réel, il remplace le Makefile du front et celui du client par un bouchon, comme pour le back au lot 05. Le vrai socle est éprouvé par `test-starter-expo-app.sh`.
- Pourquoi : la suite reste rapide et n'exige pas Node.
- L'option écartée : lancer le vrai `make check` Expo pour chaque entrée de la matrice.
- Si vous refusez : la suite demande beaucoup plus de temps de calcul.
- Où le voir : `tests/unit/test-starter-engine.sh`.

- La question : où éprouver `make remove-example` dans le volet réel ?
- Le choix retenu : sur un projet fraîchement généré, et non plus sur celui que git vient de réécrire. Les assertions restent les mêmes, sans nouvelle tentative silencieuse.
- Pourquoi : deux fois sur neuf passages, le conteneur a déclaré absent un fichier pourtant présent juste après un `git reset`. La cause n'est pas établie (hypothèse de l'agent : un retard du partage de fichiers de Docker Desktop).
- L'option écartée : relancer l'étape jusqu'à ce qu'elle passe.
- Si vous refusez : il faut revenir au projet réutilisé, et l'incident peut reparaître. Ce changement peut aussi masquer un vrai défaut.
- Où le voir : section « remove-example sur une paire neuve » de `tests/unit/test-starter-expo-app.sh`.

- La question : que faire de l'avancement automatique de quatre fiches d'autres lots par le pre-commit ?
- Le choix retenu : l'accepter tel que le dépôt le produit, le signaler, et refaire la revue de Codex sur le delta qui en résulte.
- Pourquoi : `--no-verify` est interdit, couper l'avancement automatique affaiblirait un contrôle, et écrire dans les fiches de ces lots sortirait du périmètre.
- L'option écartée : modifier les `touches:` de ces fiches.
- Si vous refusez : `/aic undo` remet les quatre fiches en `spec`.
- Où le voir : commit `958f5e33` et `.ai/.progress-history.jsonl`.

- La question : quand mettre à jour l'étape `progress.step` de la fiche ?
- Le choix retenu : avant la revue de Codex, avec l'indication de reprise de la fiche.
- Pourquoi : la fiche compte dans l'empreinte du delta (`delta-fingerprint.sh`, lignes 33 à 38). La changer après la revue périmerait la preuve.
- L'option écartée : la modifier après coup.
- Si vous refusez : il faut une nouvelle revue après la modification.
- Où le voir : `.docs/features/core/starter-expo-app.md`.

- La question : la fraîcheur stricte exige une trace chez `core/starter-go-api`, co-propriétaire du référentiel de sécurité. Comment la fournir ?
- Le choix retenu : une entrée dans son worklog.
- Pourquoi : c'est la trace demandée par le contrôle, sans toucher à sa fiche.
- L'option écartée : reclasser le fichier dans les `touches:`.
- Si vous refusez : la fraîcheur stricte redevient rouge.
- Où le voir : `.docs/features/core/starter-go-api.worklog.md`.

- La question : que faire quand deux tests hors du lot échouent sous charge pendant la suite complète ?
- Le choix retenu : les relancer seuls (`test-dev-batch` et `test-debate-config`, verts tous les deux), puis rejouer la suite entière, verte à 117 sur 117, et consigner l'instabilité.
- Pourquoi : c'est la consigne du coordinateur, et le delta ne touche aucun de ces fichiers.
- L'option écartée : modifier ou affaiblir ces tests.
- Si vous refusez : il faut ouvrir un suivi sur l'instabilité de ces deux tests.
- Où le voir : worklog de `core/starter-expo-app`.

- La question : qui met à jour la PR 42, alors que le contrôle des permissions a refusé l'appel à l'API GitHub à l'agent ?
- Le choix retenu : l'agent n'a pas contourné le refus, et il a préparé le titre et la description. Le coordinateur a demandé l'accord du mainteneur. Il l'a obtenu le 30/11/2026, puis il a appliqué le titre et la description, et sorti la PR du brouillon.
- Pourquoi : une action refusée à un agent n'est pas refaite à sa place sans l'accord humain.
- L'option écartée : laisser le mainteneur le faire à la main.
- Si vous refusez : il suffit de remettre la PR en brouillon dans GitHub.
- Où le voir : https://github.com/qhuy/ai_context/pull/42.

## À vérifier avant fusion

- [ ] Manque mineur T1 (Codex, ronde 13) : l'interdiction des composants natifs à côté de `react-native-reusables` est vérifiée par une recherche sur une seule ligne, dans `tests/unit/test-starter-expo-app.sh`. Un import sur plusieurs lignes ou renommé passe. Correction attendue : porter la règle dans `scripts/check-architecture.mjs`.
- [ ] Manque mineur T2 (Codex, ronde 13) : la preuve Web V3.1.1, dans `e2e/web.spec.ts`, n'inspecte pas le fragment `#` des adresses.
- [ ] Vrai `BroadcastChannel` entre deux pages, parcours sur appareil et sur simulateur, et publication EAS : rien de cela n'a été vérifié.
- [ ] Les quatre fiches passées de `spec` à `implement` au commit `958f5e33` : `core/starter-flutter-app`, `core/starter-local-accounts`, `core/starter-python-api` et `core/starter-react-web`. `/aic undo` défait ce changement.
- [ ] Fiches co-propriétaires non tracées, à confirmer : `template/.ai/rules/tech-expo.md.jinja` (fiche `core/tech-stack-presets`), et `template/docs/design-system-registry.md.jinja` (fiches `core/preset-ds-skeletons`, `core/starter-flutter-app` et `core/starter-react-web`).
- [ ] Confirmer la décision sur l'essai `remove-example` déplacé vers un projet neuf, dont la cause d'échec n'est pas établie.

## Signalements

- `tests/unit/test-starter-api-contract.sh` (lot 04, PR 36) laisse un conteneur PostgreSQL actif à chaque passage de la suite. `make check` (ligne 508) démarre toujours la base, mais `cleanup` (lignes 45 à 51) n'arrête Compose qu'en volet réel (ligne 423). Ces conteneurs ont épuisé les réseaux de Docker et bloqué la vérification de la ronde 9. Le coordinateur a supprimé 32 conteneurs et leurs réseaux, avec l'accord du mainteneur. Depuis, 11 autres sont apparus.
- `adverse-review.sh` confie la revue à Claude quand Codex échoue, par exemple faute de crédit, et rend quand même `ADVERSE_REVIEW: ok`. Il faut lire `reviewer=` et `crossed=` dans sa sortie.
- Le pre-commit a passé de `spec` à `implement` quatre fiches de lots non commencés, `core/starter-flutter-app`, `core/starter-local-accounts`, `core/starter-python-api` et `core/starter-react-web`, parce que leurs `touches:` revendiquent `stack-auth.md.jinja` ou `design-system-registry.md.jinja`. `/aic undo` défait ce changement.
- L'agent a supprimé, sans vérifier leur origine, des dossiers du dossier temporaire partagé avec les lots précédents (`r1`, `r2`, `r3`, `r5`, `m`, `cj`, `goback`, `tplsrc`), dont une partie appartenait sans doute au lot 05. Il a aussi généré un projet par-dessus `r4`, qui appartenait au lot 05. Les preuves commitées du lot 05 ne sont pas touchées.
- Pendant la correction, l'agent a tenté deux `docker rm -f` et un `rm -rf` sur une cible calculée, et le contrôle des permissions les a refusés. Il a refait le `rm -rf` avec un chemin complet dans son dossier temporaire, et n'a plus touché aux conteneurs.
- L'agent signale ses écarts de méthode, consignés au worklog : au départ, l'application a été écrite avant ses tests ; deux assertions ont été affaiblies puis rétablies ; des comptes de tests annoncés étaient faux ; « ESLint sans avertissement » a été affirmé alors qu'ESLint ne tournait pas (corrigé, et deux vrais constats ont été trouvés puis corrigés).
- Restent sur le poste des volumes Docker de cache de dépendances, ainsi que les rendus d'essai `run.*` et les journaux de Codex, dans le dossier temporaire `lot06-expo/` de la session.
- Deux fichiers du dépôt hors de ce lot contiennent un chemin personnel : `.docs/features/quality/doc-freshness/a1-complement-validation.md` et `.docs/features/quality/review-evidence-gate/review/2026-10-04-885354f2-discussion-0036.md`.
