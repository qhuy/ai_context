---
id: socles-techniques-08
scope: core
title: "Lot 6 du cahier — socle React/Next"
status: delivered
outcome: decisions-to-validate
pr: https://github.com/qhuy/ai_context/pull/58
depends_on:
  - socles-techniques-07
feature: core/starter-react-web
rounds: 4
tracking_pr: https://github.com/qhuy/ai_context/pull/23
---

# Lot 6 du cahier — socle React/Next

Lot 08 du chantier `2026-11-26-socles-techniques`, fiche `core/starter-react-web`, périmètre `core`, branche de lot `aic/core-socles-techniques-08`.

## Couverture

- `core/starter-react-web#attendu-1` : Pile (§ 7) : Next.js App Router, session par cookie portée par le back, TanStack Query, Tailwind, Vitest, Playwright.
- `core/starter-react-web#attendu-2` : Contenu minimal (§ 7) : l'application contient tout ce que liste la section Périmètre, de la navigation à la configuration de construction.
- `core/starter-react-web#attendu-3` : ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-react.md.
- `core/starter-react-web#attendu-4` : ARC-2 : les frontières (une feature n'importe pas une autre, l'interface ne contient pas de logique métier) sont verrouillées par un contrôle statique d'imp
- `core/starter-react-web#attendu-5` : ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable.
- `core/starter-react-web#attendu-6` : ARC-4 : le module « notes » traverse toutes les couches (écran liste, formulaire, requêtes, validation) et sert de modèle documenté.
- `core/starter-react-web#attendu-7` : AUT-6 : aucune donnée de session n'est accessible au JavaScript ; le back porte la session par cookie `HttpOnly; Secure; SameSite` avec protection CSRF, et le 
- `core/starter-react-web#attendu-8` : SEC-5 : aucun secret dans le dépôt ni dans l'application ; `.env.example` sans valeur réelle.
- `core/starter-react-web#attendu-9` : SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI.
- `core/starter-react-web#attendu-10` : SEC-8 : chaque exigence applicable (ASVS pour le web, MASVS pour le mobile) pointe vers son test ou est marquée « à la charge du projet » dans `docs/securit
- `core/starter-react-web#attendu-11` : MOD-1 : ajouter une feature = copier le module d'exemple, procédure écrite en une page.
- `core/starter-react-web#attendu-12` : REU-1 : les composants `ui/` sont documentés dans `docs/design-system-registry.md`, pré-rempli avec les composants livrés.
- `core/starter-react-web#attendu-13` : REU-2 : le client d'API est généré depuis l'OpenAPI ; `make gen-client` ne produit aucune différence sur un rendu neuf.
- `core/starter-react-web#attendu-14` : MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement.
- `core/starter-react-web#attendu-15` : MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique générée.
- `core/starter-react-web#attendu-16` : MNT-3 : le `README.md` explique démarrer, structure, ajouter une feature, variables, déployer, retirer l'exemple.
- `core/starter-react-web#attendu-17` : PRF-4 : listes virtualisées, images dimensionnées, chargement différé des écrans ; taille du paquet mesurée et valeur consignée comme référence.
- `core/starter-react-web#attendu-18` : Configuration de construction (§ 7) : la construction de production du web est reproductible et ses variables sont documentées dans `.env.example`.
- `core/starter-react-web#attendu-19` : UX-1 : chaque écran livré gère chargement, vide, erreur, succès, en thème clair et sombre, avec textes en français et en anglais.
- `core/starter-react-web#attendu-20` : UX-2 : libellés, rôles et taille de cible sont corrects, la navigation au clavier fonctionne.
- `core/starter-react-web#attendu-21` : PRV-1 : données personnelles minimales ; la suppression de compte déclenche `DELETE /v1/me` et purge l'état local ; rien de personnel dans les journaux ni l'
- `core/starter-react-web#attendu-22` : QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests, construction et vulnérabilités du front.
- `core/starter-react-web#attendu-23` : QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de la session, seuil imposé en CI.
- `core/starter-react-web#attendu-24` : QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction.
- `core/starter-react-web#attendu-25` : CTR-5 : le client généré passe un scénario complet (connexion, création, liste, déconnexion) contre le back Go.
- `core/starter-react-web#validation-1` : Pile (§ 7) : `make check` sur un rendu neuf `front_tech=react`, `starter_code=true`, avec les versions figées.
- `core/starter-react-web#validation-2` : Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée.
- `core/starter-react-web#validation-3` : ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset.
- `core/starter-react-web#validation-4` : ARC-2 : contrôle d'imports TypeScript qui échoue en CI sur toute dépendance interdite entre features ; test témoin qui introduit une violation de frontière
- `core/starter-react-web#validation-5` : ARC-3 : revue et contrôle statique sur le point d'entrée unique et l'absence de variable globale mutable.
- `core/starter-react-web#validation-6` : ARC-4 : présence du module « notes » et de ses tests.
- `core/starter-react-web#validation-7` : AUT-6 : test Playwright : le cookie de session n'est pas lisible par le script de la page, une requête modifiante sans jeton CSRF est refusée, connexion et d
- `core/starter-react-web#validation-8` : SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté.
- `core/starter-react-web#validation-9` : SEC-6 : `npm audit` rejoué en CI.
- `core/starter-react-web#validation-10` : SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p
- `core/starter-react-web#validation-11` : MOD-1 : exécution de la procédure d'ajout de feature par Codex sur un rendu neuf.
- `core/starter-react-web#validation-12` : REU-1 : test : chaque composant générique livré figure au registry.
- `core/starter-react-web#validation-13` : REU-2 : CI : régénération du client sans différence.
- `core/starter-react-web#validation-14` : MNT-1 : `make lint` sans avertissement (formatage, analyse statique et typage strict TypeScript).
- `core/starter-react-web#validation-15` : MNT-2 : présence du verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite.
- `core/starter-react-web#validation-16` : MNT-3 : relecture par Codex en suivant le `README.md` pas à pas.
- `core/starter-react-web#validation-17` : PRF-4 : contrôle statique de virtualisation et d'images dimensionnées ; mesure de la taille du paquet, référence consignée, échec de la CI au-delà de 20 
- `core/starter-react-web#validation-18` : Configuration de construction (§ 7) : construction de production en CI, deux fois de suite, sortie identique en structure.
- `core/starter-react-web#validation-19` : UX-1 : tests de composants sur les quatre états de chaque écran, les deux thèmes et les deux langues.
- `core/starter-react-web#validation-20` : UX-2 : contrôle d'accessibilité automatisé dans Playwright et tests de composants sur libellés, rôles, taille de cible et navigation clavier.
- `core/starter-react-web#validation-21` : PRV-1 : test de suppression de compte (appel `DELETE /v1/me`, état local purgé) et test qui cherche une donnée personnelle dans les journaux.
- `core/starter-react-web#validation-22` : QLT-1 : exécution de `make check` sur un rendu neuf.
- `core/starter-react-web#validation-23` : QLT-2 : rapport de couverture avec seuil imposé en CI.
- `core/starter-react-web#validation-24` : QLT-3 : historique des commits du lot, test rouge avant chaque correction.
- `core/starter-react-web#validation-25` : CTR-5 : scénario de bout en bout (connexion, création, liste, déconnexion) lancé contre le back Go et le fournisseur d'identité de développement, rejoué 
- `core/starter-react-web#validation-26` : Front seul : rendu avec `back_tech=none` ; vérifier `apps/api/openapi.yaml` et `packages/api-client`, puis `make gen-client` et `make check` verts.
- `core/starter-react-web#validation-27` : `make remove-example` : retire les écrans d'exemple (notes) s'ils sont présents et régénère le client depuis l'OpenAPI sans notes ; `make check` reste vert

## Révision de l'opérateur

- Le 26/11/2026, le mainteneur a demandé que les trois technos front utilisent shadcn ; pour React/Next, la bibliothèque retenue est `shadcn/ui` officiel (outil `shadcn`), sur Tailwind.
- Le socle généré par ce lot construit ses écrans et composants avec cette bibliothèque, à la version stable courante figée dans le fichier de dépendances, et ses tests le prouvent.
- La règle de la techno, `template/.ai/rules/tech-react.md.jinja` (aujourd'hui « shadcn/ui ou Radix »), est mise à jour pour imposer cette bibliothèque au lieu de la proposer ; le cahier des charges (§ 7, ligne de la techno) et la fiche du lot sont mis à jour dans la même branche, et le changement est inscrit dans `## Décisions` comme une demande du mainteneur.
- Le 27/11/2026, le mainteneur a fixé une règle d'arrêt de la boucle Codex, en écart au § 11 du cahier (« Codex n'a plus rien à ajouter ») : le lot est livré dès qu'une même ronde, sur le même delta, rend une revue adverse sans constat bloquant ni majeur ouvert et une revue de complétude sans manque majeur.
- La gravité est celle que Codex attribue : la question de complétude lui demande de classer chaque manque en majeur ou mineur, et l'agent ne reclasse jamais un constat.
- Les constats mineurs encore ouverts sont listés dans la description de la PR et dans le fichier de lot sous `## À vérifier avant fusion` ; la preuve exportée est la revue Codex réelle de cette ronde, sans réécriture de son verdict.
- Motif : depuis la ronde 19 du lot 04, la revue de complétude trouvait à chaque ronde 2 ou 3 nouveaux manques. La règle vaut pour les lots 04 à 11 et s'inscrit dans `## Décisions` de chaque lot comme une demande du mainteneur.


## Rondes

- revue 0 : 11 défaut(s) ouvert(s), verdict blocked
- revue 1 : 7 défaut(s) ouvert(s), verdict blocked
- revue 2 : 3 défaut(s) ouvert(s), verdict blocked
- blocage après la revue 2 : Docker sans plage d'adresses réseau libre (28 réseaux proj-*_default laissés par test-starter-api-contract) ; suppression interdite au lot
- revue 3 : 2 défaut(s) ouvert(s), verdict blocked
- revue 4 : 2 défaut(s) ouvert(s), verdict go avec réserves

## Fait

- Le socle Next.js (App Router, export statique) est livré dans `apps/web`, branché sur le back Go : session par le cookie `HttpOnly` du back, jeton CSRF en mémoire, client généré depuis `apps/api/openapi.yaml`, TanStack Query, React Hook Form avec Zod, i18next en français et en anglais, Vitest et Playwright.
- L'interface utilise shadcn/ui officiel (outil `shadcn` 4.23.1, style `radix-nova`) sur Tailwind CSS 4, comme le demande la révision de l'opérateur ; la règle `tech-react.md`, le § 7 du cahier et la fiche sont mis à jour.
- Le socle porte ses contrôles : architecture (point d'entrée unique vérifié par le vérificateur TypeScript), provenance des huit composants shadcn, politique de sécurité du contenu sur chaque page, construction reproductible, taille du paquet par écran, plage de versions de Node et couverture de 80 %.
- Les défauts relevés par Codex aux rondes 1 à 4 sont corrigés, chacun avec un test rouge constaté avant la correction.
- La PR est https://github.com/qhuy/ai_context/pull/58, prête à relire (pas en brouillon), tête `b162e13f`, base `claude/exciting-mayer-rfk4er`. Cinq rondes de Codex, avec 11, 7, 3, 2 puis 2 défauts ouverts ; à la ronde 5, la revue adverse rend « go avec réserves » avec un mineur, et la complétude un seul manque mineur.
- Mesures consignées : paquet de référence de 976 502 octets de JavaScript et 31 118 octets de CSS, avec échec au-delà de 20 % ; suite complète de 119 tests en 1 513 s.

## Vérifié

- Le volet réel de `test-starter-react-web.sh` est vert sur le delta livré : `make check` d'une paire Go × React neuve, témoins de chaque contrôle, `make dev`, scénario Playwright contre le back Go et Keycloak (clavier, axe en thème clair et sombre, cookie, CSRF, politique de sécurité du contenu), MOD-1, front seul et retrait de l'exemple.
- La suite complète passe à 119 sur 119 contre la base du lot (`BASELINE: ok reason=suite-verte`), avec la maintenance automatique de git coupée par l'environnement (voir Décisions).
- Le coordinateur a vérifié la tête locale et distante de la branche (`b162e13f`), l'état de la PR 58 par l'API GitHub (ouverte, non fusionnée, hors brouillon) et la preuve `.docs/features/core/starter-react-web/review/2026-12-01-babd23c2.md` : relecteur Codex, revue croisée, verdict « go avec réserves », aucun chemin personnel.

## Non vérifié

- La CI GitHub ne démarre pas (facturation) : ni le job `react-web` de la matrice ni la CI générée n'ont tourné, et Linux et Windows ne sont pas vérifiés.
- Les paires React avec les backs .NET et Python seront prouvées au lot 11.
- La suite complète n'a pas été rejouée avec la maintenance automatique de git active depuis que la cause des clones instables est établie.

## Décisions

- La question : quelle bibliothèque d'interface le socle React impose-t-il ?
- Le choix retenu : shadcn/ui officiel (outil `shadcn` 4.23.1 figé, style `radix-nova`) sur Tailwind CSS 4.3.5, à la demande du mainteneur (révision de l'opérateur du 26/11/2026) ; la règle `tech-react.md` l'impose désormais.
- Pourquoi : c'est une demande explicite du mainteneur, transmise à Codex comme exigence du lot.
- L'option écartée : « shadcn/ui ou Radix » au choix, ancienne formulation de la règle, ou le style `base-nova` fondé sur Base UI.
- Si vous refusez : il faut réécrire `ui/primitives`, la règle, le § 7 du cahier et le contrôle `check-shadcn.mjs`.
- Où le voir : `template/.ai/rules/tech-react.md.jinja` et la section Décisions de la fiche `core/starter-react-web`.

- La question : le lot peut-il modifier le cahier des charges ?
- Le choix retenu : la ligne React/Next du § 7 cite désormais shadcn/ui officiel sur Tailwind.
- Pourquoi : la révision de l'opérateur le demande.
- L'option écartée : laisser le cahier en écart avec la règle.
- Si vous refusez : revenir sur cette ligne du cahier.
- Où le voir : le commit `dab2c9ad`, fichier `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.

- La question : quel mode de rendu pour Next.js ?
- Le choix retenu : un export statique ; la session reste le cookie du back, et une note s'édite à l'adresse `/notes/edit/?id=`.
- Pourquoi : aucun serveur Node à héberger, aucun code serveur qui verrait une session, construction reproductible.
- L'option écartée : un serveur Next lancé par `next start`.
- Si vous refusez : il faut ajouter un hébergement Node et revoir la session côté serveur.
- Où le voir : `apps/web/next.config.ts` et la section « Code de départ » de `.ai/rules/front.md`.

- La question : comment construire la session web et le client HTTP ?
- Le choix retenu : reprendre par copie la session web du socle Expo, éprouvée par ses rondes de Codex.
- Pourquoi : un projet généré n'a qu'un seul front, et la règle GEN-4 interdit un gabarit Jinja commun pour du code.
- L'option écartée : réécrire la session.
- Si vous refusez : il faut prouver de nouveau toute la session.
- Où le voir : `apps/web/lib/auth/session.ts` et `apps/web/lib/api/client.ts`.

- La question : comment rendre le contrôle du point d'entrée unique impossible à contourner ?
- Le choix retenu : le contrôle d'architecture demande au vérificateur TypeScript ce que chaque appel et chaque `new` exécutent réellement.
- Pourquoi : Codex a contourné quatre fois le contrôle fondé sur les noms (alias, espace de noms, crochets, réexportation).
- L'option écartée : énumérer les formes syntaxiques.
- Si vous refusez : le contrôle redevient contournable.
- Où le voir : `apps/web/scripts/check-architecture.mjs`.

- La question : comment obtenir une non-régression fiable alors que les clones de copier échouent au hasard ?
- Le choix retenu : la suite de livraison tourne avec la maintenance automatique de git coupée par des variables d'environnement (`maintenance.auto=false`, `gc.auto=0`), sans modifier aucun test, script ni réglage du dépôt.
- Pourquoi : la cause est reproduite hors des tests : juste après un commit, git empaquette en arrière-plan les objets que le clone local de copier est en train de copier.
- L'option écartée : modifier les tests des autres socles (hors périmètre) ou relancer jusqu'à un passage vert.
- Si vous refusez : rejouer la suite sans ces variables ; elle peut échouer au hasard, sur la branche comme sur la base.
- Où le voir : le worklog de la fiche, « Non-régression avant livraison : cause des clones instables établie », et la décision « Instabilité héritée des clones de copier » de la fiche.

- La question : la preuve exportée peut-elle contenir des chemins personnels absolus ?
- Le choix retenu : les chemins absolus sont rendus relatifs ; le verdict et le contenu de la revue Codex de la ronde 5 sont inchangés.
- Pourquoi : le contrôle d'hygiène interdit les chemins personnels dans les fichiers commités.
- L'option écartée : commiter la sortie brute.
- Si vous refusez : réexporter la revue brute conservée dans le dossier temporaire du lot.
- Où le voir : `.docs/features/core/starter-react-web/review/2026-12-01-babd23c2.md`.

- La question : quelles pièces donner à Codex pour la complétude, sans lui transmettre la règle d'arrêt ?
- Le choix retenu : une copie du cahier et des fiches voisines sans les paragraphes du 27/11/2026 ; la règle d'arrêt est appliquée à la ronde 5, à la demande du mainteneur.
- Pourquoi : la consigne interdit de transmettre la règle d'arrêt à Codex.
- L'option écartée : transmettre le cahier intégral.
- Si vous refusez : refaire la complétude avec le cahier intégral.
- Où le voir : le worklog de la fiche, rondes 1 à 5.

## À vérifier avant fusion

- Mineur, revue adverse de Codex à la ronde 5 : quand le back refuse une déconnexion (503 avec `X-Request-Id`), la référence pour le support n'est pas affichée.
- Mineur, complétude de Codex à la ronde 5 : `node scripts/check-shadcn.mjs --add <nom>` ne garde pas les composants shadcn dont dépend le composant ajouté, et `make lint` devient rouge ensuite.
- Fiches co-propriétaires changées sans trace, à confirmer : `tech-react.md.jinja` (`core/tech-stack-presets`) et `design-system-registry.md.jinja` (`core/preset-ds-skeletons`, `core/starter-expo-app`, `core/starter-flutter-app`).
- La PR 58 vise `claude/exciting-mayer-rfk4er`, qui ne contient que le lot 04 : elle porte aussi les commits des lots 05 à 07, à fusionner dans l'ordre.

## Après la fusion

- Faire démarrer la CI GitHub (job `react-web`) dès que la facturation le permet.
- Corriger les deux mineurs, si vous les jugez utiles.

## Signalements

- Le lot s'est arrêté une fois après la ronde 3 : Docker n'avait plus de plage d'adresses réseau, à cause des 28 réseaux laissés par `tests/unit/test-starter-api-contract.sh` (lot 04). Le coordinateur les a supprimés avec l'accord de l'utilisateur, puis le lot a repris ; la fuite a déjà recréé 7 réseaux et 7 conteneurs.
- Les clones de copier instables dans les tests viennent de la maintenance automatique de git juste après un commit ; il faudrait la couper dans les tests qui clonent un dépôt fraîchement commité, ou dans `run-unit-tests.sh` (hors périmètre du lot).
- La correspondance ASVS V2.1.1 (longueur minimale des mots de passe) des lignes web du socle Expo est attribuée à des tests qui ne la prouvent pas ; corrigée pour React seulement.
