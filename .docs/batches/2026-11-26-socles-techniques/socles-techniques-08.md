---
id: socles-techniques-08
scope: core
title: "Lot 6 du cahier — socle React/Next"
status: not-started
outcome: not-delivered
depends_on:
  - socles-techniques-07
feature: core/starter-react-web
rounds: 0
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
- Motif : depuis la ronde 19 du lot 04, la revue de complétude trouvait à chaque ronde 2 ou 3 nouveaux manques, de plus en plus à la marge. La règle vaut pour les lots 04 à 11 et s'inscrit dans `## Décisions` de chaque lot comme une demande du mainteneur.

## Raison

- Le lot ne part pas : sa dépendance dans la chaîne du chantier n'est pas livrée (`aic.sh dev base` rend `BASE: not-started`).
- La cause première est le lot 03 (lot 1 du cahier, mécanique de génération), non abouti : sa PR https://github.com/qhuy/ai_context/pull/26 est en brouillon, et un lot non abouti ne sert jamais de base ; d'après le § 10 du cahier, ce lot dépend de lui directement ou à travers d'autres lots.
- Outils propres à ce lot : Node (présent) et le socle back du lot 3. Ils sont tous installés sur le poste de reprise (make, Docker, Go, uv, Node, .NET, Flutter).

## Conservé

- Rien : aucune branche ni copie de travail n'a été créée pour ce lot.

## Pour relancer

- Faire passer d'abord le lot 03 à l'état livré (voir les deux façons dans son fichier), puis les lots qui précèdent celui-ci dans la chaîne.
- Ensuite : `AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev base .docs/batches/2026-11-26-socles-techniques/socles-techniques-08.md`, puis suivre `.ai/workflows/dev-chantier.md`.
