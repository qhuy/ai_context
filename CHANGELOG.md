# CHANGELOG

## [Unreleased]

## [3.2.1] — 2026-12-30

> **PATCH.** Les relectures de niveau bas et moyen sont de nouveau faites par Codex : les deux modèles demandés par défaut sont
> refusés avec un compte ChatGPT. Aucun réglage à changer, sauf dans un projet qui fixe lui-même ses modèles de relecture.
> Les codes de départ React et Expo passent de nouveau leur contrôle des failles connues.

### Corrigé

- **Relectures de niveau bas et moyen de nouveau croisées** (`workflow/aic-dev-skill`) : Codex refuse, avec un compte ChatGPT, les
  modèles pris par défaut pour ces deux niveaux (`gpt-5.4-mini`, `gpt-5.6-sol`). Sans `--model`, la relecture se repliait sur Claude :
  `ok`, code 0, `crossed=no`. Les défauts deviennent `codex|gpt-5.6-luna|low` et `codex|gpt-6-astra|medium`. Un projet qui règle
  lui-même `debate.review_trivial` ou `debate.review_standard` garde ses noms : les vérifier. **Un nom écrit en dur périme au
  prochain refus : lire `crossed=` dans la première ligne de chaque relecture.**
- **Codes de départ React et Expo sans faille connue** (`core/starter-react-web`, `core/starter-expo-app`) : deux avis de
  sécurité publiés dans la nuit du 29 au 30 décembre faisaient échouer `make audit`, donc `make check`, dès la génération :
  `minimatch` 11.0.0 à 11.0.24 (GHSA-p9q2-3w37-w9wr) et, côté Expo, `ua-parser-js` jusqu'à 1.0.41 (GHSA-xmcr-vgrj-vxj8).
  `minimatch` passe en 11.0.31 et `ua-parser-js` en 1.0.42. Rien à faire pour un projet déjà généré, sauf s'il garde ces
  versions : avec React, `npm audit fix` suffit ; avec Expo, relever d'abord `overrides.minimatch` à 11.0.31 dans
  `package.json`, puis `npm install` et `npm update minimatch ua-parser-js`.

## [3.2.0] — 2026-12-29

> **MINOR.** Les contrôles de livraison d'un grand projet vont environ dix fois plus vite (mesuré sous macOS, pas encore sous Windows).
> Le rappel des fiches répond plus tôt. Quatre gestes qui contournent les contrôles sont notés au journal, sans rien refuser. Aucun
> réglage n'est à changer.

### Ajouté

- **Gestes de contournement notés** (`quality/review-evidence-gate`) : quand Claude s'apprête à lancer `git commit` ou `git push`
  sans les hooks, un envoi forcé sur la branche par défaut, un changement de `core.hooksPath` ou une écriture dans les réglages
  des hooks, le journal ou le registre de la barrière, une ligne est ajoutée au journal de la barrière. Rien n'est refusé ni
  affiché. Ce n'est pas une protection de sécurité : voir ce qui n'est pas vu dans [MIGRATION.md](MIGRATION.md).

### Corrigé

- **Rappel des fiches avant une modification** (`core/hooks-sans-sous-processus`) : la réponse part avant l'écriture du journal de
  pertinence, qui lançait près de la moitié des programmes. Le rappel est plus rapide et son texte ne change pas. Si le rappel
  est interrompu, une ligne du journal peut manquer. **Gain non mesuré sous Windows.**
- **Contrôles de livraison beaucoup plus courts sur un grand maillage** (`core/hooks-sans-sous-processus`) : `check-features`,
  `check-feature-docs`, les pages d'index, `check-links` et l'index sans `yq` lancent moins de programmes et se découpent en parts
  lancées ensemble. Sur 752 fiches (macOS) : 50 s → 4 s pour les fiches, 639 s → 55 s pour les liens et copies. Le gain sous Windows
  n'est pas encore mesuré. `AI_CONTEXT_JOBS` règle le nombre de parts (8 au plus par défaut).
- **`check-features` ne s'arrête plus sans message** à la première fiche sans `scope:` ou `id:` (`core/feature-mesh`) : elle est signalée et
  les suivantes sont contrôlées.
- **Code de départ Expo sans faille connue** (`core/starter-expo-app`) : un avis de sécurité de gravité faible sur `node-forge`
  (GHSA-4f24-j528-49r3) rendait `make audit`, donc `make check`, rouge sur un projet neuf. Le verrou passe à la 1.5.0. Un projet déjà
  généré n'est pas réécrit : lancer `npm audit fix` dans `apps/mobile`, puis commiter `package-lock.json`.

## [3.1.0] — 2026-12-28

> **MINOR.** L'agent lit moins de texte avant d'agir et essaie ses changements pour de vrai. Aucun contrôle bloquant n'est retiré, aucun
> réglage n'est à changer. Après la mise à jour, relire [MIGRATION.md](MIGRATION.md) si tes textes de règles ont été modifiés à la main.

### Ajouté

- **Essayer un changement pour de vrai** (`workflow/stop-turn-doc-gate`) : un projet qui déclare `quality.try_cmd` peut lancer son
  produit par `aic.sh essai`. En fin de tour, un changement que personne n'a essayé est signalé une fois, sans bloquer.
  Sans ce réglage, rien ne change. Git seulement.

### Changé

- **`aic.sh knowledge` n'est plus annoncé comme obsolète** (`core/aic-surface-canonical`) : les contrôles de livraison s'en servent. L'aide
  dit quelles sous-commandes ne servent que l'ancien hub. Aucun changement de comportement.
- **Règles de réponse et de démarrage plus courtes** (`workflow/agent-behavior`) : répondre tient en six points, avec les mêmes
  exigences. Un « travail important » (réécriture, migration, données, sécurité, contrat public) suit quatre points dans
  `.ai/index.md` ; une correction isolée n'est pas concernée. Une ligne ajoutée à la main dans ces textes peut demander une reprise.
- **Déléguer et livrer : textes plus courts** (`workflow/subagent-contract`, `quality/gate-rapide`) : mêmes règles et mêmes contrôles bloquants. Le
  travail réparti en plusieurs lots passe dans `.ai/workflows/subagent-lots.md`, à lire seulement pour un tel chantier.
- **Fiches et règles métier : lire moins pour agir** (`workflow/knowledge-business-rule-links`) : le guide des règles métier tient en
  une page de 1 500 mots ; le détail est déplacé tel quel dans cinq annexes `business-knowledge-*.md`, ouvertes au besoin. Les
  procédures de fiche perdent un quart de leur texte. Les renvois existants vers le guide restent valables.
- **« Crée la fiche » vaut accord** (`workflow/feature-new-approval-step`) : la fiche est écrite en brouillon sans aller-retour. L'agent
  propose et attend toujours quand une règle métier est nouvelle, modifiée ou ambiguë.
- Un clone de ce dépôt sous Windows garde des fins de ligne LF (`.gitattributes`).
- Le contrôle GitHub complet se lance à la main sur un seul système et sur quelques tests.

### Corrigé

- **Deux projets Go vérifiés en même temps sur un poste** (`core/starter-go-api`) : le second `make lint` échouait avec « parallel
  golangci-lint is running ». Il attend maintenant son tour. Un projet déjà créé garde son ancien Makefile : ajouter
  `--allow-serial-runners` après `golangci-lint run`.
- Projet de départ Python : `make test` compile d'abord les paquets installés, comme le fait l'image. Sans cela, sur une machine lente, le premier démarrage du service dépassait les 3 secondes exigées par son propre test.
- Sous Windows, `aic.sh repair-copier-metadata --src-path /c/modele` écrit un chemin que Copier sait lire.
- Sous Ubuntu 26.04, deux traitements simultanés ne peuvent plus obtenir le même verrou. La commande `mkdir` de ce système peut répondre « réussi » à deux processus pour le même dossier : une fiche pouvait être injectée deux fois, et l'index reconstruit deux fois en même temps. Les verrous sont maintenant des fichiers créés par le shell lui-même.
- **Windows (Git Bash) : des scripts lisaient une autre valeur que celle qu'ils avaient donnée** (`core/aic-shell-windows-arguments`).
  Git Bash réécrit les textes qui ressemblent à un chemin avant de les donner à `jq` ou à `git` : une fiche présente dans
  `origin/main` semblait absente, un chemin changeait de forme. Ces textes sont maintenant transmis intacts.
- **Windows : un archivage TFVC pouvait passer sans contrôle** (`quality/review-evidence-gate`). Le garde-fou de Claude Code lisait le
  nom de l'outil suivi d'un retour chariot et ne le reconnaissait pas. **Non essayé** avec un vrai client TFVC.
- **Windows : un commit pouvait rester bloqué sans fin** (`core/vcs-provider-abstraction`) quand le contrôle ne trouvait pas de fichier
  `.ai/index.md` : la remontée des dossiers s'arrêtait à `C:` et recommençait indéfiniment.
- **Windows : les contrôles lancés par git ne chargeaient pas la gestion de TFVC ni la liste des modules**
  (`core/vcs-provider-abstraction`), car git leur donne des chemins en `C:/…`.
- **Windows : la fin d'un chantier autonome était toujours refusée** (`workflow/aic-dev-chantier-autonome`), car git écrit `C:/…` là où
  Bash écrit `/c/…`.
- **Windows : une liste de dépôts voisins aux fins de ligne Windows était refusée** (`workflow/knowledge-business-rule-links`).
- **Windows : la recherche de règles métier et la vérification de leurs liens** (`workflow/knowledge-publish-search-link`) ne
  pouvaient pas ouvrir leurs index ; la revue adverse (`core/aic-review-adverse-ai`) s'arrêtait faute de `shasum`.
- **Windows : `make conformance` d'un back Go ne pouvait pas démarrer le back** (`core/starter-go-api`), construit sans `.exe`.
  Correction non essayée sous Windows.
- **Windows : la suite de conformité refusait tout back** (`core/starter-api-contract`), même conforme : elle ne savait ni
  demander son arrêt (Windows n'a pas de SIGTERM) ni reconnaître une connexion refusée.
- La suite de conformité ne refuse plus un back quand une machine lente laisse expirer un jeton d'essai de deux secondes
  pendant la connexion (`core/starter-api-contract`).

## [3.0.3] — 2026-12-27

> **PATCH.** Défauts révélés par les contrôles GitHub, de nouveau actifs, par une relecture de la 3.0.2 et par son essai
> sur un grand projet TFVC. Aucun réglage à changer.

### Corrigé

- **Le rappel des fiches arrive aussi dans un grand projet** (`core/hooks-sans-sous-processus`) : avant une modification, il a
  3 secondes ; avec 745 fiches et 10 000 chemins déclarés, il en prenait 4 à 10 et était coupé. Il prend maintenant moins d'une
  seconde, avec la même sortie. Avec le Bash 3.2 de macOS, une longue fiche contenant des blocs de code le bloquait plus d'une
  minute : corrigé aussi. Le contrôle des fiches, le journal des modifications et `aic.sh review` profitent du même gain.
- Sur une machine lente, un verrou resté en place ne retient plus le rappel des fiches au-delà de ses 3 secondes, et
  deux rappels simultanés ne donnent plus chacun la même fiche (`core/session-injection-dedup`).
- **TFVC : les changements en attente sont lus en 1 seconde au lieu de 26** pour 788 fichiers (`core/vcs-provider-abstraction`).
  Le gain devrait être plus grand sous Git Bash, où lancer un programme coûte cher : **non mesuré**.
- **TFVC : un relevé détaillé en échec est refusé** (`core/vcs-provider-abstraction`). `_vcs.sh` se rabattait sur le relevé bref,
  dont il ne sait lire aucun chemin : les contrôles voyaient « aucun changement » et acceptaient à tort.
- **Le `yq` écrit en Python faisait encore refuser des fiches saines** (`core/feature-index-cache`) quand un chemin contient des
  apostrophes, comme `{% if back_tech == 'dotnet' %}` : la lecture de secours les effaçait. Elle ne retire plus que ce qui entoure
  la valeur.
- **`make remove-example` échouait toujours** dans les projets de départ (`core/starter-engine`) : yq refusait une coupure de
  ligne, alors que les dossiers de l'exemple étaient déjà supprimés dans le back. Un projet déjà créé garde son ancien Makefile :
  y mettre l'expression donnée à `yq` sur une seule ligne, sans `\` à l'intérieur.
- **Les commandes lancées en conteneur laissaient des fichiers de l'administrateur** (`core/starter-engine`) sous Linux : après
  l'arrêt de `make dev` pour un back, et toujours pour React et Expo. Les commandes suivantes pouvaient échouer. L'arrêt est
  maintenant propre et rend les fichiers. Un projet déjà créé garde son ancien Makefile ;
  `sudo chown -R "$(id -u):$(id -g)" apps packages` répare les fichiers.
- **Un projet créé avec un back sans la techno sur le poste ne pouvait pas être supprimé** (`core/starter-engine`) : Go rangeait ses
  bibliothèques en lecture seule dans `apps/api/bin/` (constaté sous Linux). Un projet déjà créé garde ce réglage ;
  `chmod -R u+w apps/api/bin` avant de supprimer suffit.
- **Projets de départ React et Expo** (`core/starter-react-web`, `core/starter-expo-app`) : Playwright passe à 1.60.0, car la 1.59.1
  n'arrivait pas à installer Chromium avec Node 26. Un projet déjà créé doit relever `@playwright/test` et `playwright-core`.
- **Projet de départ .NET** (`core/starter-dotnet-api`) : `Microsoft.Bcl.Cryptography` passe à 10.0.16, les versions 10.0.0 à 10.0.15
  étant vulnérables (GHSA-jhxf-6qff-p2jg). Un projet déjà créé doit relever ce paquet lui-même.
- **Projet de départ Python** (`core/starter-python-api`) : `make lint` n'examine plus les bibliothèques gardées dans `bin/` quand
  le projet n'est pas encore un dépôt Git.
- **TFVC avec Bash 3.2, celui de macOS** (`quality/review-evidence-gate`) : le contrôle avant archivage n'affiche plus par moments
  « Terminated ». Son verdict n'était pas touché.
- **Bash 5.3, celui d'Ubuntu 26.04** (`quality/features-for-path-ranking-and-matcher-correctness`) : un motif de fichier mal formé
  dans une fiche n'affiche plus de message interne de Bash pendant les contrôles.
- **Un projet au noyau seul n'est plus renvoyé vers des fichiers qu'il n'a pas** (`core/noyau-et-modules`) dans le modèle de fiche,
  le glossaire, `.ai/OWNERSHIP.md`, `.ai/config.yml` et les messages d'`audit-features.sh`. Un test contrôle désormais tous les
  fichiers livrés.

### Interne

- L'allègement des journaux ne retire plus une entrée automatique complétée à la main.
- Rapport du 25 décembre sur les règles : un relevé non recalculable est signalé et les conclusions qui en dépendaient sont adoucies.
- Contrôles GitHub : `rsync` fourni sous Windows, langage des scripts du banc d'essai annoncé, Ubuntu 24.04 pour Playwright.

## [3.0.2] — 2026-12-26

> **PATCH.** Des contrôles qui refusaient, ou acceptaient, à tort. Aucun réglage à changer.

### Corrigé

- **Le contrôle de commit ne bloque plus Claude à tort** (`workflow/git-hooks`, `quality/doc-freshness`) :
  - une panne du contrôle, un dossier temporaire absent par exemple, était présentée comme un refus. Elle est maintenant
    annoncée et la commande passe. Le hook Git, lui, refuse toujours un commit qu'il n'a pas pu contrôler ;
  - un `git commit` cité dans un texte, comme dans `rg -n "x\"y; git commit -m wip" .`, ou placé dans un commentaire
    n'est plus pris pour une commande. À l'inverse, un vrai commit après une apostrophe citée est maintenant contrôlé ;
  - quand une fiche manque, la raison du refus arrive jusqu'à Claude, qui ne recevait qu'un refus muet.
- `check-feature-freshness.sh` rend le code 3 pour une panne ; le code 1 reste « fiche à compléter ».
- **Le `yq` écrit en Python ne fait plus accuser des fiches saines** (`core/feature-mesh`) : c'est celui qu'installent apt et
  pip. `check-features.sh` déclarait chaque fiche « YAML invalide ». Il annonce maintenant la vraie cause et lit les fiches
  sans `yq`. Avec les versions 4.x de ce même outil, l'index des fiches était vide et le contrôle des fiches ne voyait plus
  rien : corrigé aussi. Installer yq v4 de mikefarah reste recommandé, lui seul permet de contrôler la syntaxe YAML.
- **TFVC sous Git Bash : `tf status -recursive` est essayé avant `/recursive`** (`core/vcs-provider-abstraction`), que Git Bash
  peut réécrire en chemin. Le contrôle pouvait alors ne voir aucun changement et accepter à tort. **Non essayé** avec un vrai
  client Windows.
- **Le hook Git n'accepte plus un commit quand l'index des fiches ne peut pas être généré** (`quality/doc-freshness`) : sans index
  en cache, le contrôle répondait « rien à vérifier ». En mode strict, il refuse et dit comment lire l'erreur.

## [3.0.1] — 2026-12-26

> **PATCH.** Corrections de la 3.0.0, aucun réglage à changer.

### Corrigé

- **Retirer un module ne fait plus perdre sans trace ce que le projet y avait modifié** (`core/noyau-et-modules`) : la
  commande affichée par `aic.sh modules` oubliait `--conflict=rej`. Sans cette option, Copier supprime le fichier modifié
  sans créer de `.rej` et sans rien annoncer. La commande affichée la porte maintenant et `docs/upgrading.md` l'explique ;
  `README_AI_CONTEXT.md`, `.ai/OWNERSHIP.md` et l'en-tête de `.ai/modules.tsv` écrivent aussi la commande avec l'option.
  Un projet qui a déjà retiré un module sans l'option retrouve ses ajouts dans l'historique de son gestionnaire de version.
- **Un projet au noyau seul n'est plus renvoyé vers des outils qu'il n'a pas** (`core/noyau-et-modules`,
  `workflow/pre-turn-reminder`, `workflow/aic-init`) : le rappel de tour ne propose `aic-dev` que si le module `lots` est
  installé ; `aic.sh init` et `aic.sh frame` ne citent les skills `aic-*` que si le module `procedures` l'est ;
  `aic.sh onboard`, `pilot` et `dev-plan` sortent en 2 en disant quel module manque, comme `dev` et `knowledge`.
  L'alerte de session longue ne renvoie plus à une procédure absente. Les messages affichés par Copier après une
  installation ou une mise à jour, `.ai/context-ignore.md` et les sections « Premier
  pas » et « Scopes » de `README_AI_CONTEXT.md` ne citent plus de fichier ni de commande absents ; le reste du guide garde
  son avertissement. Rien ne change avec tous les modules.
- **`aic.sh modules` refuse une liste abîmée** (`core/noyau-et-modules`) : une ligne de `.ai/modules.tsv` qui nomme un
  chemin absolu, un chemin avec `..` ou `//`, ou un fichier sous `.ai/project/` arrête la commande (code 2) avant toute
  suppression.
- **Précision sur la 3.0.0** : `aic.sh modules --prune --apply` garde un fichier dont la modification est en cours. Un
  fichier dont la modification est déjà enregistrée (commit, archivage) est supprimé comme les autres, et reste
  récupérable ; relire la liste donnée sans `--apply`.

## [3.0.0] — 2026-12-26

> **MAJOR.** Un projet neuf reçoit un noyau, et le reste en modules à cocher. Un projet existant ne perd aucun fichier.
> Avant de mettre à jour, lire « v2.1.1 → v3.0.0 » dans `MIGRATION.md`. **Non essayé** : vrai serveur TFVC, Windows,
> session d'agent réelle sur la nouvelle page de règles.

### Changé (incompatible)

- **Un noyau et six modules** (`core/noyau-et-modules`) : un projet neuf reçoit les fiches, leur recherche, leur rappel au
  moment de modifier, les règles propres au projet et les contrôles, TFVC compris. Règles par domaine, contrats d'agent,
  procédures et skills, relectures croisées, règles métier entre dépôts et exécution par lots sont à cocher dans la
  nouvelle question `modules`. Un projet existant les garde tous tant qu'il ne change pas sa réponse.
- **`.ai/index.md` tient en une page** : l'ancien détail est dans `.ai/workflows/recherche-documentaire.md` (module
  `procedures`). Les sections « Pack A » et « On Demand » n'existent plus.
- **Demande contraire à une décision écrite** (`workflow/agent-behavior`) : l'agent cite la décision et demande
  confirmation avant de modifier, même quand la demande est explicite.

### Ajouté

- `bash .ai/scripts/aic.sh modules` : état des modules ; `--prune --apply` retire les fichiers restés d'un module enlevé,
  par `tf delete` sous TFVC. Un fichier modifié est gardé et signalé.
- `check-review-evidence.sh` répond `sans-module` quand les relectures croisées ne sont pas installées.

### Changé

- **Contrat de réponse raccourci** (`workflow/agent-behavior`) : `.ai/agent/response-style.md` passe de 26 915 à
  10 103 octets, une règle par ligne et deux exemples. Même chemin, même condensé dans `AGENTS.md` : rien à
  faire dans un projet installé, TFVC compris.
- **Dépôt AI Context seulement** : les preuves de relecture de plus de quatorze jours et les entrées automatiques des
  journaux sont retirées avant chaque version (`quality/review-evidence-gate`) ; un script propose la fiche d'un fichier
  d'après l'historique Git (`quality/touches-breadth-guard`) ; les tests longs lancent ensemble leurs parties
  indépendantes (`quality/gate-rapide`).
- **Un « go » donné avec une demande de réexamen reste valable si rien ne change** (`workflow/feature-id-naming-guard`) :
  quand l'agent garde la proposition présentée, il l'annonce en une ligne et continue sans redemander d'accord. En
  contrepartie, le cadrage redemande une validation quand le scope, le périmètre ou les touches changent, et plus
  seulement l'identifiant, comme la création de fiche.

### Corrigé

- **Mise à jour d'un espace TFVC : les fichiers nouveaux ne sont plus oubliés** (`core/noyau-et-modules`) : la procédure de
  `docs/upgrading.md` ne listait que les fichiers modifiés et ne parlait pas de `tf add`. Elle met maintenant chaque fichier
  en attente et n'utilise plus `rsync`, absent de Git Bash. Un test joue cette procédure telle qu'elle est écrite.
- **Le contrôle d'image du modèle Go ne laisse plus de conteneur quand il échoue** (`core/starter-go-api`) : le nettoyage
  est enregistré avant l'export et le lancement.
- **Code de départ Expo sans faille connue** (`core/starter-expo-app`) : des avis de sécurité sur `css-what`, `domutils`
  et `parse5` rendaient `make audit`, donc `make check`, rouge sur un projet neuf. Ces paquets et `css-select` sont mis à
  jour, et un test vérifie que Jest lit encore `react-native-svg/css`. Un projet déjà généré n'est pas réécrit : reporter
  dans `apps/mobile` les `overrides` de `package.json` et la liste `transformIgnorePatterns` de `jest.config.js`, lancer
  `npm install`, puis commiter `package-lock.json`.
- **Fichiers de lot acceptés avec `yq` 4.45.2 à 4.45.4** (`workflow/aic-dev-chantier-autonome`) : avec ces versions,
  `aic.sh dev check-lot` refusait un fichier sain.

## [2.1.1] — 2026-12-25

> **PATCH.** Deux corrections, aucun réglage à changer.

### Corrigé

- **Le rappel de tour et la recherche tiennent sur Mac même si un fichier d'aide est abîmé**
  (`core/feature-intent-retrieval`, `workflow/pre-turn-reminder`) : sous Bash 3.2, une erreur de syntaxe dans
  `_features-near.sh`, un reste de conflit Git par exemple, vidait le rappel de tour et arrêtait `features-search.sh`. Les
  deux continuent maintenant sans les fiches proches.
- **Le contrôle des liens produit n'alerte plus à tort** (`product/product-portfolio-loop`) : la limite de trois ne compte que les initiatives `active` ; les brouillons n'y entrent plus ; un lien vers une initiative close n'est signalé que si la fiche liée est encore ouverte. La preuve d'une initiative `done` et la justification au-delà de trois actives restent des consignes écrites, non contrôlées.

## [2.1.0] — 2026-12-25

> **MINOR.** Ajouts compatibles, aucune réponse Copier ni clé à changer. À savoir avant de mettre à jour : un commit non
> conforme lancé par Claude est désormais réellement refusé, alors qu'il passait malgré le message d'erreur
> (`MIGRATION.md`).

### Ajouté

- **Fiches proches de la demande** (`core/feature-intent-retrieval`, `workflow/pre-turn-reminder`) : le rappel de tour cite
  jusqu'à trois fiches trouvées par les mots du message, une seule fois par session. `context.prompt_candidates: 0` coupe
  cet ajout. `features-search.sh` les montre après ses résultats et accepte `--near` ; son JSON ne change pas.
- **Extraits de fiches plus utiles** (`core/session-injection-dedup`) : à chaque modification, l'agent reçoit l'état, le
  résumé, les invariants et les décisions, et non plus l'en-tête technique de la fiche. Budgets inchangés.
- **Tests rapides en fin de tour** (`workflow/stop-turn-doc-gate`) : si le projet pose `quality.fast_test_cmd`, un échec
  bloque la fin de tour, une fois par contenu. Sans ce réglage, rien ne change. Le délai du hook `Stop` passe de 20 à
  120 secondes.
- **Hooks Git inactifs signalés** (`workflow/pre-turn-reminder`) : le rappel donne la commande d'activation dans une copie
  où ils ne tournent pas.

### Corrigé

- **Le contrôle du commit appelé par Claude bloque enfin** (`workflow/git-hooks`) : il rendait le code 1, que Claude Code
  laisse passer ; il rend 2. Une commande qui prépare et commite à la fois (`git add … && git commit`) n'est jugée que sur
  son message, le hook Git contrôle le reste.
- **Tous les hooks Git sont livrés exécutables** (`workflow/git-hooks`) : dans un projet neuf, `pre-commit` et `post-checkout` tournent dès que `core.hooksPath` est réglé. Après une mise à jour, des hooks non modifiés et non exécutables le restent : lancer `chmod +x .githooks/*`.
- **`doctor` dit la vérité sur les hooks Git** (`quality/doctor`) : il contrôle chaque hook de `.githooks` dans le dossier que Git utilise vraiment, chemin complet compris, et signale les hooks absents ou non exécutables (`--strict` rend alors 1).

## [2.0.0] — 2026-12-22

> **MAJOR.** Des commandes et des hooks refusent désormais ce qu'ils laissaient passer. Avant de mettre à jour, lire
> « Ce qui casse » et `MIGRATION.md`, qui donne les étapes pour un projet Git, pour un espace de travail TFVC et pour
> un projet qui a déjà son propre hook `pre-push`. Aucune réponse Copier ni clé de configuration n'est à changer. Une
> barrière de livraison arrive en mode « signale » : elle avertit et ne refuse pas. Aucun retrait n'est fait : tout ce
> qui était annoncé « en v2 » est reporté à une version majeure ultérieure.

### Ce qui casse

- **`bash .ai/scripts/aic.sh ship` rend 1 quand un contrôle bloquant échoue** (`core/aic-surface-canonical`) : il rendait
  toujours 0. Un avertissement garde 0. `aic.sh ship <scope/id>` rend aussi 1 quand la fiche nommée a un blocage ouvert.
- **Le commit refuse une clé secrète de forme connue** (`workflow/git-hooks`) dans une ligne ajoutée.
- **Nouveau hook `pre-push`** (`workflow/git-hooks`) : un envoi forcé qui réécrit la branche par défaut du dépôt distant,
  ou sa suppression, est refusé.
- **`check-agent-config.sh` refuse un hook `Stop` qui cite `check-feature-freshness.sh`**
  (`quality/agent-config-validation`) : son code de retour y est ignoré.
- **Un fichier de configuration présent mais illisible arrête au lieu d'être ignoré** : contrôle de fraîcheur, mentions
  obligatoires du message de commit, `knowledge check-links --gate`, niveau de relecture, et commit ou envoi quand la
  barrière ne peut pas lire son réglage. Chacun appliquait en silence la valeur par défaut, parfois la moins stricte.
- **TFVC sous Git Bash ou Cygwin** (`core/vcs-provider-abstraction`) : les changements en attente sont enfin vus ; la
  fraîcheur, qui passait sans rien contrôler, peut maintenant refuser.

### Ajouté

- **Barrière de livraison, qui signale** (`quality/review-evidence-gate`) : au commit, à l'envoi, dans `aic.sh ship` et,
  sous TFVC, avant un `tf checkin` lancé par Claude, `check-delivery-barrier.sh` dit s'il manque une relecture du contenu
  exact, si une fiche liée est bloquée et, à l'envoi, s'il manque un verdict vert de la suite. Elle tient un journal, jamais
  versionné ; `check-delivery-barrier.sh report` le résume. Elle ne refuse rien par défaut ; `delivery.barrier` vaut
  `signale`, `refuse` ou `eteinte`. Un commit fait sans les contrôles (`--no-verify`, cherry-pick, revert, rebase) est
  affiché après coup.
- **Registre des relectures du poste** (`core/aic-review-adverse-ai`, `quality/review-evidence-gate`) : chaque preuve
  déposée est notée hors du dépôt (`~/.local/state/ai-context/relectures.registre` par défaut). La barrière signale une
  preuve que ce registre ne connaît pas, sans jamais refuser. C'est la première fois qu'un script d'AI Context écrit hors
  du dossier du projet.
- **Contre-avis d'un autre modèle sur une décision** (`core/aic-review-adverse-ai`) :
  `adverse-review.sh --decision=<fichier>#D1`. L'avis ne bloque rien.
- **Verdict de la suite lu sans la lancer** : `check-baseline-regression.sh --lookup`.

### Modifié

- **`aic.sh ship` lance tous les contrôles structurels de livraison** (`core/aic-surface-canonical`), sans s'arrêter au
  premier échec, et imprime leur tableau. La commande dure plus longtemps.
- **Nouveaux avertissements, jamais bloquants** (`core/feature-mesh`, `core/aic-surface-canonical`) : écarts de
  `check-product-links.sh` ; fiche nommée `passage`, `global`, `misc` ou `common` ; fiche sans journal ou journal sans
  fiche ; champs `progress.step` ou `progress.resume_hint` de plus de 200 caractères ; blocages ouverts des fiches livrées ;
  en-tête de clé privée ajouté ; avec `ship <scope/id>`, phase trop peu avancée ou journal de plus de 14 jours.

### Corrigé

- **Preuve de relecture déposée sans retouche à la main** (`core/aic-review-adverse-ai`) : `adverse-review.sh --out` crée
  le dossier `review/` d'une fiche existante, rend les chemins relatifs au dépôt et retire les blancs en trop.
- **Plus de ligne perdue dans les listes sous le Bash 3.2 de macOS** : des fichiers, des fiches ou des messages de refus
  pouvaient disparaître, souvent sans message.
- **`aic.sh dev launch` dit pourquoi il refuse** quand la copie de la branche d'intégration échoue
  (`workflow/aic-dev-chantier-autonome`) : l'étape en échec et son erreur.
- **L'aide de `knowledge check-links --gate` dit ses trois réglages** (liens, copies, relectures), et non le seul
  `knowledge.links_strict`.
- **Exemples d'identifiants de fiche** (`workflow/feature-id-naming-guard`) : ils portaient des tirets bas, que
  `check-features.sh` refuse.

### Tests

- Suite du dépôt source (`quality/gate-rapide`) : entretien automatique de Git coupé, registre des relectures jetable, et
  relevé des tests longs fiabilisé.

### Limites connues

- La cause de tests parfois rouges puis verts sans aucune modification n'est pas trouvée.
- Vérifié sous macOS seulement : ni Linux, ni Windows, ni l'intégration continue GitHub. Le volet TFVC n'a été essayé ni
  avec le vrai client `tf`, ni sur un vrai serveur.
- La barrière ne détecte pas une fraude délibérée : un faux programme de relecture, ou une ligne ajoutée à la main au
  registre, passent.

## [1.33.0] — 2026-12-20

> **MINOR.** La recherche montre aussi les références métier des dépôts déclarés sur le poste, et la recherche des règles
> répond en moins d'une seconde. Sept contradictions entre règles sont levées. `copier update` suffit ; pour en profiter,
> indiquer les dépôts voisins sur chaque poste, voir `MIGRATION.md`.

### Ajouté

- **La recherche montre les références des autres dépôts** (`core/rule-reference-search`) : `features-search.sh` rend
  aussi les fiches `reference` et `contract` des dépôts déclarés dans `.ai/neighbors.local`, avec leur dépôt, leur
  applicabilité et le lien à recopier. Un dépôt déclaré mais non lu est nommé : « Recherche incomplète ». Sans dépôt
  déclaré, rien ne change. Avec un voisin, `--limit N` borne chaque liste à part, et la première recherche après un
  changement chez lui est plus lente de quelques secondes.

### Modifié

- **Règles qui se contredisaient alignées** (`workflow/agent-behavior`, `quality/doc-freshness`) : un seul scope « par
  tâche » partout, et non plus « par tour » dans les rappels ; une reprise sans ambiguïté n'attend plus d'accord ; une
  référence métier se crée avant le développement ; un `fix:` laisse sa trace au journal, ou dans l'Historique d'une
  fiche close ; la page des contrôles ne promet plus un blocage qui n'existait pas. Aucun contrôle retiré.
  `copier update` suffit.
- **Recherche des règles métier plus rapide et mieux classée** (`core/rule-reference-search`) : sur un dépôt de 112
  références, `features-search.sh --rules` passe de 15 secondes à moins d'une. La référence qui contient le plus de mots
  cherchés passe devant ; à égalité, les applicables d'abord. Un brouillon au nom exact n'est plus caché sous la coupure,
  et reste étiqueté non applicable. La recherche ordinaire est plus rapide aussi, avec les mêmes résultats.

### Retiré

- **Option `--apply` de `audit-features.sh`** (`workflow/feature-audit`) : elle créait des fiches presque vides sans
  demander. Le script propose seulement et refuse l'option ; créer chaque fiche par `.ai/workflows/feature-new.md`.

### Tests

- Suite du dépôt source (`quality/gate-rapide`) : un test bloqué est arrêté après 30 minutes, compté rouge et nommé
  (`TIMEOUT`), avec 30 secondes pour nettoyer Docker. Le lanceur relève aussi les tests longs qui auraient pu être sautés
  (`WOULD_SKIP`, `WOULD_MISS`), sans en sauter aucun.

## [1.32.0] — 2026-12-18

> **MINOR.** Une fiche de fonction créée ou close déclare désormais les règles métier qu'elle applique ou veut changer
> (actif par défaut, interrupteur `knowledge.rule_declaration: off`). Corrections : des clés de fiche annoncées
> manquantes alors qu'elles sont présentes, Go 1.27.5 dans le code de départ. `copier update` suffit ; voir
> `MIGRATION.md`.

### Ajouté

- **Déclarer les règles métier d'une fiche de fonction et ranger chaque contenu à sa place**
  (`workflow/rangement-regles-metier-et-decisions`) : une fiche de type `feature` créée ou close répond dans
  `external_refs` par `knowledge_applies`, `knowledge_proposes` ou `knowledge_none: "<motif>"` ; refus à la fin de tour,
  au commit Git (tout ce qui appartient au dépôt courant est lu dans l'index : fiches, configuration (dont `features.vcs_tracked`), règles du hub du dépôt courant, même sans fichier suivi ; fiches non suivies par Git jugées sur les fichiers de travail et la baseline ; seuls restent lus sur le disque le hub extérieur, les dépôts voisins et le fichier de voisins du poste) et à la clôture par l'appel explicite de `feature-done` (`knowledge check-links --declaration`, verdict par code de retour : 0, 10 non conforme, 11 contrôle impossible), jamais sur une simple retouche ni en CI. Les
  liens des fiches du changement sont contrôlés au même passage. Interrupteur par dépôt `knowledge.rule_declaration: off`.
  Une proposition vers une référence à créer dans un dépôt déclaré est acceptée jusqu'à la clôture. Le guide
  `business-knowledge` gagne « Déclarer les règles d'une fiche » et « Ranger une fiche » (décisions numérotées retirées
  à la clôture, en-têtes courts) ; `feature-resume` et `feature-done` lisent la dernière entrée du journal. Voir
  `MIGRATION.md`.

### Corrigé

- **Clés de fiche annoncées manquantes alors qu'elles sont présentes** (`core/tubes-lecteur-sortie-precoce`) : sous
  `set -o pipefail`, une commande comme `echo "$x" | grep -q …` échouait au hasard quand `grep` s'arrêtait avant la fin
  de l'écriture (code 141). `check-features.sh` signalait alors une clé de frontmatter manquante, et des tests
  échouaient sans raison. Tous les tubes de ce genre sont remplacés dans les scripts livrés (89 lignes du gabarit) ;
  un test le garde. `copier update` suffit.
- **Go 1.27.5 dans le code de départ** (`core/starter-go-api`) : l'audit de sécurité de Go (`govulncheck`) refuse
  Go 1.27.4, touché par cinq failles de sa bibliothèque standard, et `make check` d'un projet Go rendu échouait.
  `go.mod`, les images Docker des socles Go, Python et .NET et l'image de repli de la suite de conformité passent en
  1.27.5. Un projet déjà rendu doit faire la même montée de version (`copier update`, ou à la main).

### Changé

- **Suite de conformité du code de départ plus rapide** (`core/starter-api-contract`) : la recherche dans les journaux
  du serveur ne relit plus que les lignes nouvelles. Aucune vérification retirée.
- **Compte rendu de chantier** (`workflow/aic-dev-chantier-autonome`) : la branche distante de chaque lot n'est
  vérifiée qu'une fois ; compte rendu identique, beaucoup moins de processus lancés.

### Tests

- Suite complète du dépôt source d'environ 26 à 10 minutes : les tests les plus longs partent en premier ; signaux
  non bloquants `SLOW` (test trop long) et `DOCKER_LEFTOVERS` (objets Docker laissés), recopiés par
  `aic-release.sh`.

## [1.31.2] — 2026-12-16

> **PATCH.** Une correction : sous Git Bash (Windows), les hooks d'édition et la reconstruction de l'index des fiches
> lancent beaucoup moins de programmes. Reprise, en un seul chemin de code, d'une correction faite par Alex Brouck dans
> un dépôt client. Non mesuré sous Windows à la publication. `copier update` suffit ; aucune configuration à changer.

### Corrigé

- **Hooks d'édition et index des fiches sous Git Bash** (`core/hooks-sans-sous-processus`) : sous Windows, chaque
  programme lancé peut coûter plusieurs secondes, et les hooks d'édition, limités à 3 s, en lançaient plus d'une
  centaine. Le hook d'injection des fiches passe de 126 à 37 programmes par appel (Bash 5) ou 53 (Bash 3.2 de macOS),
  pour une sortie identique ; un chemin Windows (`C:\…`) envoyé par Claude Code est enfin rattaché au dépôt ; la fin de
  tour ne reconstruit plus un index déjà frais ; une fiche au YAML illisible n'envoie plus toute la reconstruction au
  traitement fiche par fiche ; une reconstruction de plus de deux minutes n'en déclenche plus une seconde ; le journal
  de pertinence note la date de l'index réel. Le contenu de l'index ne change pas. `copier update` suffit.

## [1.31.1] — 2026-12-10

> **PATCH.** Deux corrections : dans Claude Code, les fiches injectées au début d'un tour n'arrivent plus tronquées, et
> deux contrats ne citent plus comme locaux des registres de mesures du dépôt source. `copier update` suffit ; aucune
> configuration à changer.

### Corrigé

- **Fiches injectées tronquées dans Claude Code** (`core/session-injection-dedup`) : Claude Code remplace par un aperçu
  de 2 Ko toute sortie de hook de plus de 10 000 caractères. Le budget de `features-for-path.sh` ne comptait ni
  l'en-tête ni la liste des fiches : 58 injections sur 115 arrivaient tronquées, et la mémoire de session tenait les
  fiches pour reçues. En mode hook, le budget est ramené à la place restante sous 9 500 octets ; la ligne de commande
  garde le budget configuré (`AI_CONTEXT_FEATURE_DOC_MAX_CHARS`). `copier update` suffit.
- **Renvois vers des registres absents d'un projet généré** (`workflow/agent-behavior`, `workflow/subagent-contract`) :
  le contrat de restitution et le contrat des agents délégués citaient deux registres de mesures sous `.docs/pilots/`
  comme s'ils étaient dans le projet. Ces fichiers ne vivent que dans le dépôt source du gabarit : le texte le dit
  désormais. `copier update` suffit.

## [1.31.0] — 2026-12-09

> **MINOR.** Avant de corriger, l'agent prouve la cause du défaut et cherche les défauts semblables ; à la deuxième
> correction du même problème, il repart du problème de départ. Deux corrections : les parts d'une règle sont réservées
> aux références, et le verdict d'une relecture écrit en gras est lu correctement. `copier update` suffit ; aucune
> configuration à changer.

### Nouveau

- **Corriger un défaut : cause prouvée, puis seuil de recul** (`workflow/agent-behavior`) : avant de proposer ou
  d'appliquer une correction, l'agent établit la cause du défaut, les défauts semblables, ce qui dépend du code changé et
  ce que la correction ne couvre pas ; le remède suggéré par un relecteur est une piste, jamais un correctif à recopier.
  À la deuxième correction du même problème, dès qu'une correction révèle un défaut ou quand une revue signale une
  « famille récurrente », l'agent arrête de corriger et repart du problème de départ : il compare « continuer à
  corriger » et « défaire puis reconcevoir », puis recommande. Règle dans `.ai/agent/posture.md` ; la règle dure
  « Aucune supposition » d'`AGENTS.md` est prolongée d'une phrase ; renvois dans la ronde de correction d'`aic-dev` et
  dans le skill `aic-review`. La posture ajoute « partir de la solution la plus simple » : une solution plus lourde
  exige une raison prouvée et un coût récurrent chiffré. `copier update` suffit.

### Corrigé

- **Parts d'une règle réservées aux références** (`workflow/knowledge-reference-repo-routing`) : `knowledge_parts` n'est
  pris en compte que sur une fiche de type `reference` ou `contract`. Posé sur une autre fiche, il n'exclut plus rien de
  l'inventaire de `knowledge copies`, et `check-features.sh` le signale sans bloquer. `knowledge.reference_repos: []`
  est accepté comme liste vide. Le schéma des fiches décrit le champ.
- **Verdict d'une relecture en gras suivi d'une phrase** (`quality/review-evidence-gate`) : `check-review-evidence.sh`
  rendait `verdict-illisible` pour une déclaration comme `**Verdict : go avec réserves.** …`. La déclaration se termine
  désormais à la fermeture de l'emphase, dans trois formes seulement : point juste avant, point juste après, ou fin de
  ligne. Les formes ambiguës restent refusées.

## [1.30.0] — 2026-12-08

> **MINOR.** Un dépôt de cadrage peut déclarer une fois quelle application vit dans quel dépôt : l'agent propose alors
> le dépôt d'une référence de règle nouvelle au lieu d'arrêter le cadrage. `copier update` suffit ; la déclaration
> est facultative.

### Nouveau

- **Dépôt de cadrage : le dépôt d'une référence est proposé, plus demandé** (`workflow/knowledge-reference-repo-routing`) :
  un projet peut déclarer une fois quelle application vit dans quel dépôt, et facultativement dans quel dossier, sous
  `knowledge.reference_repos` dans `.ai/project/config.yml` (lignes `application|dépôt|dossier`). Pour une règle
  nouvelle, l'agent propose alors le dépôt de l'application qui la codera au lieu d'arrêter le cadrage ; le propriétaire
  valide toujours la règle. `aic.sh knowledge repos` lit et contrôle la déclaration. Une règle codée par plusieurs
  applications peut être répartie en parts, une par dépôt, qui se nomment par `external_refs.knowledge_parts` ;
  `knowledge copies` ne prend plus une part pour une copie de l'autre (motif `part`). Sans déclaration, rien ne change.
  **Action possible** : `copier update` ; la déclaration est facultative.

## [1.29.0] — 2026-12-07

> **MINOR.** Le cadrage écoute mieux la demande, les décisions prises par l'agent s'écrivent sous une forme imposée,
> les processus en cours restent visibles dans les réponses, le guide des règles métier dit comment rédiger une
> référence, et le code de départ Flutter est livré. `copier update` suffit ; aucune configuration à changer.

### Nouveau

- **Socle Flutter branché sur le back** (`core/starter-flutter-app`) : un projet généré avec `front_tech=flutter` et
  `starter_code=true` reçoit dans `apps/mobile` une application dont la connexion, la navigation, les écrans de
  notes, le thème, la traduction et les tests fonctionnent contre le back Go. Le client d'API est généré depuis
  l'OpenAPI. Comme pour les autres socles, le code est généré une seule fois : `copier update` ne l'ajoute pas à un
  projet existant.

### Changé

- **Processus en cours visibles, relais plus propres** (`workflow/agent-behavior`, `workflow/subagent-contract`) :
  tant qu'une commande, un agent ou une relecture tourne, chaque réponse porte un tableau à jour de ce qui tourne
  (état vérifié par une commande) ; l'agent attend la fin d'un processus et donne son verdict avant de proposer une
  session neuve, et l'alerte de taille de session le rappelle ; une session qui coordonne relaie en entier les
  messages d'une session qu'elle a lancée. Les repères chiffrés de longueur des réponses et de coût de délégation se
  recalculent depuis le dépôt (`.docs/pilots/2026-12-02-*.md`). **Action possible** : `copier update` ; aucune
  configuration à changer.
- **Références de règles métier plus lisibles** (`workflow/knowledge-reference-extraction`) : le guide des règles
  métier dit comment rédiger une référence : la règle en une phrase, un tableau dès qu'elle compte au moins deux
  conditions ou exceptions, des phrases complètes, un identifiant du code expliqué avant d'être cité. Les références
  déjà écrites ne sont pas à reprendre. **Action possible** : `copier update` ; aucune configuration à changer.
- **Décisions de l'agent écrites sous une forme imposée** (`workflow/decision-trace-format`) : quand l'agent tranche
  sans l'utilisateur (ambiguïté levée, écart au plan, option écartée), il l'écrit « Décision : ce qui est décidé —
  la raison — le coût si elle est fausse », dans sa réponse du tour et dans le journal de bord de la fiche. **Action
  possible** : `copier update` ; aucune configuration à changer.
- **Cadrage plus à l'écoute de la demande** (`workflow/aic-frame-dialogue-intention`) : pendant un cadrage, l'agent
  redit la demande avec ses propres mots, demande la raison par une question ouverte quand elle n'a pas été dite,
  relève ce qui ferait de la livraison un échec même si elle fonctionne, puis compare deux ou trois façons de faire
  avant le plan. Il ne pose une question que si la réponse change ce qui sera construit, et sépare ce que
  l'utilisateur a dit de ce qu'il propose lui-même. Un cadrage de niveau moyen ou élevé peut prendre un ou deux
  échanges de plus.
  **Action possible** : `copier update` ; aucune configuration à changer.

### Corrigé

- **Codes de départ React et Expo sans faille connue** (`core/starter-react-web`, `core/starter-expo-app`) : un
  avis de sécurité publié sur `minimatch` 11.0.6 à 11.0.9 faisait échouer `make audit`, donc `make check`, dès la
  génération. `minimatch` passe en 11.0.11 et, côté Expo, `cross-spawn` passe de 7.0.6 à 7.1.2 (avis critiques).
  Rien à faire pour un projet déjà généré, sauf s'il garde ces versions : `npm audit fix` suffit.

## [1.28.0] — 2026-12-02

> **MINOR.** Presets techniques par scope : deux questions Copier `back_tech` et `front_tech`, quatre nouveaux
> presets (Go, Expo, Python, Flutter), un socle commun à tous les presets et un protocole d'authentification partagé.
> `tech_profile` est déprécié et reste valide. Code de départ optionnel (`starter_code`, défaut `false`) : backs Go,
> .NET et Python, fronts React et Expo ; le code de départ Flutter n'est pas encore livré.
> Copier 9.14.3 minimum ; ensuite `copier update` suffit. Aucun code n'est imposé aux projets existants.

### Nouveau

- **Une techno par scope** (`core/tech-stack-presets`). `back_tech` (`none`, `dotnet`, `go`, `python`) et `front_tech`
  (`none`, `react`, `expo`, `flutter`) remplacent `tech_profile`, qui aplatissait les deux en une liste de combinaisons.
  Ajouter une techno ne demande plus une valeur par paire.
- **Preset Go** (`.ai/rules/tech-go.md`) : API performante et légère à héberger — un paquet par domaine
  métier, bibliothèque standard HTTP, `pgx` et `sqlc`, binaire statique, arrêt propre.
- **Preset Expo** (`.ai/rules/tech-expo.md`) : application iOS, iPadOS, Android et web — organisation par
  feature, Expo Router, EAS Build, Submit et Update, conformité stores. Il reçoit les squelettes de design
  system, comme React.
- **Preset Python** (`.ai/rules/tech-python.md`, `core/tech-python-preset`) : API typée en FastAPI et Pydantic v2,
  SQLAlchemy 2 asynchrone ou `asyncpg`, Alembic, `pytest`, `ruff`, `mypy --strict`, `uv`, frontières entre
  domaines verrouillées par `import-linter`, format d'erreur `application/problem+json`. Nouvelle valeur
  `python` de `back_tech` ; le code de départ est livré par le socle Python (ci-dessous).
- **Preset Flutter** (`.ai/rules/tech-flutter.md`, `core/tech-flutter-preset`) : application iOS et Android — organisation
  par feature, `go_router`, Riverpod comme seule gestion d'état, `flutter_appauth` et `flutter_secure_storage`,
  client Dart généré depuis OpenAPI, tests de widgets, `dart format` et `flutter analyze` bloquants, format
  d'erreur `application/problem+json`. Nouvelle valeur `flutter` de `front_tech`, avec les squelettes de design
  system ; règles seulement, le code de départ viendra d'un lot séparé.
- **Socle commun des presets.** Les six presets suivent les mêmes dix sections : stack, architecture,
  structure des dossiers, modularité, réutilisabilité, maintenabilité, sécurité, performance, interdits,
  quality gate. `tests/unit/test-tech-stack-presets.sh` refuse un preset qui en omet une.
- **Protocole d'authentification partagé** (`.ai/rules/stack-auth.md`), rendu dès qu'une techno est
  choisie : Authorization Code + PKCE, jetons d'accès courts signés par clé asymétrique, rotation des
  jetons de rafraîchissement, obligations du back, obligations du front, tests exigés. Ce sont des règles
  pour les agents ; le code applicatif n'est généré que sur demande (`starter_code`, ci-dessous).
- **Code de départ optionnel** (`core/starter-engine`). Question `starter_code` (booléen, défaut `false`),
  posée dès qu'une techno est choisie. `true` génère une arborescence fixe : `apps/api` (et son contrat
  `openapi.yaml`), `apps/web` ou `apps/mobile`, `packages/api-client`, `infra/compose.yaml` (PostgreSQL et
  fournisseur d'identité de développement, données d'essai, aucun secret réel), `Makefile` racine qui inclut
  `starter.mk` (`make dev`, `make check`…), `.env.example`, CI applicative `app-ci.yml`. Services Docker isolés
  par projet ; `make check` refuse un `.env` que git versionnerait. Le code est généré **une seule fois** :
  `copier update` ne le réécrit jamais, ne recrée pas un fichier supprimé et ne produit aucun `.rej`
  (marqueur `starter_code_generated` dans `.copier-answers.yml`). `quality.full_test_cmd` lance alors
  la suite de `make check` (`make -f starter.mk check`). Seul Flutter n'a pas encore de socle : avec `front_tech=flutter`,
  `apps/mobile` ne contient qu'un `Makefile` qui annonce « no … step yet ». Matrice CI du gabarit
  `starters-matrix.yml` (paires, back seul, front seul).
- **Contrat d'API commun et suite de conformité** (`core/starter-api-contract`) : `apps/api/openapi.yaml`
  (OpenAPI 3.1) fixe le contrat que tout back respecte ; une suite de conformité teste le back par HTTP, sans
  connaître sa techno, avec un émetteur de jetons de test et un fournisseur d'identité de développement. Le client
  TypeScript des fronts est généré depuis ce seul fichier.
- **Socles back Go, .NET et Python** (`core/starter-go-api`, `core/starter-dotnet-api`, `core/starter-python-api`) :
  avec `starter_code=true`, `apps/api` reçoit une API qui valide des jetons OpenID Connect, gère les domaines
  d'exemple `users` et `notes`, migre sa base PostgreSQL, se teste et se construit en une commande, et passe la
  suite de conformité. Les briques techniques communes (configuration, base de données, erreurs, journalisation,
  métriques, pagination, validation) sont
  rangées une seule fois par techno et décrites dans un registre (`core/starter-go-platform`,
  `core/starter-dotnet-platform`, `core/starter-python-platform`) pour que les agents les réutilisent.
- **Socles front React/Next et Expo** (`core/starter-react-web`, `core/starter-expo-app`) : avec `starter_code=true`,
  `apps/web` ou `apps/mobile` reçoit une application dont la connexion, la navigation, les écrans de notes, le thème,
  la traduction et les tests fonctionnent déjà contre le back, par le client généré.

### Modifié

- **Copier 9.14.3 minimum** (`_min_copier_version`, était 9.0.0). Copier 9.0.0 ne rend pas le Jinja des règles
  `_exclude`, dont tout le gabarit dépend ; 9.14.3 est la version sur laquelle les tests du gabarit sont prouvés.
  Voir `MIGRATION.md`.
- `tech-dotnet.md` et `tech-react.md` sont réorganisés sur le socle commun. Leurs règles sont conservées ;
  s'y ajoutent réutilisabilité, maintenabilité et performance, ainsi que la sécurité côté React.
- `tech_profile` n'est plus posé aux nouveaux projets. Un projet qui en porte une valeur la garde : elle
  fournit le défaut de `back_tech` et `front_tech` à chaque update.

### Dépréciations

- `tech_profile` : conservé et fonctionnel, retrait prévu en v2. Voir `MIGRATION.md`.

### Changé

- **Réponses plus courtes et balisées, délégation plus sobre** (`workflow/agent-behavior`, `workflow/subagent-contract`) :
  une réponse longue tient en un verdict et cinq constats au plus, sans récit de la démarche ; une table fermée
  d'émojis (états, actions, acteurs) ouvre les lignes d'un bilan, toujours suivie de son mot. Côté délégation, un
  agent charge environ 75 000 jetons avant sa première action (repère de 23 000 périmé) ; au-delà d'environ 250 000
  jetons d'historique, on ouvre une session ou un agent neufs ; le modèle se fixe au lancement et ne change pas en
  cours de session ; un retour de lot recopie ses lignes de verdict. **Action possible** : `copier update` ; aucune
  configuration à changer.

## [1.27.1] — 2026-12-02

> **PATCH.** Valeurs-repères des copies d'une règle métier : la valeur du code, écrite comme la référence la note.
> **Action possible** : une campagne de reprise en cours redéclare ses `copy_values` telles que le code et la
> référence les écrivent, au lieu de les retirer quand les copies varient.

- **Valeurs-repères des copies d'une règle : la valeur du code, écrite comme la référence**
  (`workflow/knowledge-rule-copy-campaign`) : le guide `business-knowledge.md` ne demande plus de retirer une valeur
  `copy_values` que les copies écrivent de plusieurs façons. Une copie qui l'écrit autrement ou la tait sort
  « divergente » de `knowledge copies --check` ; ce verdict demande de comparer le sens, il ne dit pas que la copie est
  fausse. Nouvelle issue de la campagne : même sens, autre écriture, la copie est liée sans retouche. Suite en texte
  de `--check` et gabarit de pilotage alignés ; verdicts et codes de sortie inchangés.

## [1.27.0] — 2026-12-01

> **MINOR.** Les règles métier passent aux fiches de référence : une référence par règle, rangée dans le dépôt dont le
> code porte la règle, retrouvée par `features-search.sh --rules` ; le hub de connaissances ne reçoit plus de règle
> métier. **Action possible** : un projet qui publiait des règles métier dans le hub les crée désormais en fiche
> `reference` ; une règle déjà publiée dans le hub reste lisible et citable.

### Nouveau

- **Retrouver la référence en vigueur d'une règle métier** (`core/rule-reference-search`) :
  `features-search.sh --rules` ne cherche que les fiches `reference` et `contract`, lit leurs sections Règle, Périmètre
  et Exceptions, place les références applicables (`active`, `done`) devant, étiquette les autres comme non
  applicables, et signale l'état de relecture.
- **Une référence par règle métier, créée avant le livrable** (`workflow/knowledge-business-rule-links`) : le guide
  `business-knowledge.md` décrit comment repérer une règle derrière une intention, chercher sa référence, la créer
  d'abord puis lier le livrable ; `aic-frame`, `aic-pilot` et `aic-dev-plan` y renvoient.
- **Le code fait foi pendant la reprise des copies** (`workflow/knowledge-rule-copy-campaign`) :
  `knowledge copies --check` vérifie la référence contre le code avant toute consigne de remplacement (sinon code 3,
  champ `reference_verification`) ; une copie que le code contredit est remplacée par le renvoi, l'ancien texte étant
  consigné au registre.

### Changé

- **Référence rangée dans le dépôt du code, hub fermé aux nouvelles règles métier**
  (`workflow/knowledge-business-rule-links`) : `aic.sh knowledge publish --type business_rule` est refusé. Une règle
  héritée du hub est refusée en campagne par `copies --check` (code 3, motif `hub_rule_to_migrate`) ; sa migration
  n'a pas de procédure : le cadrage s'arrête et demande à l'utilisateur. La sortie JSON le dit désormais aussi :
  `next` vaut `s'arrêter et demander` (au lieu de `migrer la référence`).
- **Empreinte du contenu des fiches dans l'index** (`core/feature-index-cache`) : `.ai/.feature-index.json` gagne la
  clé `mesh_digest` (ajout compatible, `schema_version` inchangé), recalculée à chaque contrôle de fraîcheur. Un index
  remplacé derrière un témoin à jour, par exemple recopié depuis une version plus ancienne, est désormais reconstruit
  au lieu d'être servi : la recherche ne manque plus les fiches ajoutées ou modifiées depuis. Le premier appel après la
  mise à jour reconstruit l'index une fois ; modifier le seul texte d'une fiche réécrit désormais l'index.

### Corrigé

- **Preuve de revue sans espace en fin de ligne** (`core/aic-review-adverse-ai`) : en mode `--staged`, les champs
  vides `base` et `head` s'écrivent `base:` et `head:`, ce qui ne fait plus échouer `git diff --cached --check`.

## [1.26.1] — 2026-11-30

> **PATCH.** Corrections de la revue proportionnée au niveau. **Action facultative** : un projet qui a recopié
> `claude|haiku|low` dans `debate.review_trivial` le remplace par `claude|sonnet|low` pour suivre le plancher Claude.

### Corrigé

- **Options partielles respectées par `adverse-review.sh`** (`core/aic-review-adverse-ai`) : `--author-effort` passé seul ne prive plus l'auteur du modèle prévu pour le niveau ; `--effort=none` explicite n'est plus remplacé par l'effort du niveau. En mode qualifié (`--model` fourni), `--author-effort` sans `--author-model` déclenche désormais l'arrêt nommé `modele-auteur-absent` au lieu d'un repli sur le modèle par défaut de la CLI auteur (`aic-dev` n'est pas concerné : il passe toujours les deux).
- **Revue mineure par Claude au plancher Sonnet** (`workflow/aic-dev-skill`) : le candidat par défaut de `debate.review_trivial` passe de `claude|haiku|low` à `claude|sonnet|low`, conformément au plancher Claude de `.ai/agent/response-style.md`. Un projet qui a recopié `claude|haiku|low` dans sa configuration garde ce choix ; le remplacer par `claude|sonnet|low` pour suivre le plancher.

## [1.26.0] — 2026-11-30

> **MINOR.** La profondeur de revue suit mieux le risque : chaque revue prend le modèle prévu pour son niveau au lieu
> du réglage par défaut, souvent le plus lourd, de la CLI ; une fiche déclarée critique (`doc.level: full`) rend
> « risky » la revue de ses fichiers. **Action possible** : vérifier `doc.level` des fiches (voir `MIGRATION.md`).

### Nouveau

- **Modèle de revue proportionné au niveau** (`core/aic-review-adverse-ai`). Sans `--model`, `adverse-review.sh`
  donne à chaque fournisseur le premier candidat de son agent dans `debate.review_<niveau>` (mêmes candidats
  qu'`aic-dev`). Priorité : `--model`, puis `--author-model` quand le reviewer est l'auteur, puis le candidat du
  niveau, puis le défaut de la CLI ; un `--effort` explicite est conservé. Un candidat refusé relance une fois le même
  fournisseur au défaut de sa CLI avant tout repli. La revue croisée est conservée à tous les niveaux. Opt-out :
  `AI_CONTEXT_ADVERSE_LEVEL_MODELS=0`.
- **Durée et source du modèle dans la preuve de revue** : `duration_s` toujours, `model_source: level` et
  `model_note` selon le cas, pour mesurer le coût réel des revues.
- **Fiche critique ⇒ revue risky** (`quality/review-depth-by-risk`). `review-level.sh` ajoute la raison
  `critical:<scope/id>` quand une fiche couvrante est en `doc.level: full`.

### Changé

- La lecture de `doc.level` devient le helper partagé `feature_doc_level` (`_lib.sh`), utilisé par
  `check-feature-docs.sh` et `review-level.sh` : toute indentation, guillemets et commentaire final ignorés ; une clé
  `level:` en double est signalée (« doc.level en double ») au lieu de garder la première valeur.

### Migration

- Voir `MIGRATION.md`, « v1.25.0 → v1.26.0 » : vérifier `doc.level` des fiches ; aucune nouvelle question Copier.

## [1.25.0] — 2026-11-30

> **MINOR.** Une règle métier peut être déclarée « prévue » (`planned`) : validée par son propriétaire, pas encore
> codée. Chaque référence porte son exactitude (`accuracy`), et la gate empêche de clore un livrable qui applique une
> règle encore prévue. Aucune action requise ; `copier update` suffit. La migration qui pose `accuracy` sur les
> références existantes est recommandée, pas obligatoire.

### Nouveau

- **Statut `planned` et champ `accuracy`** (`core/feature-reference-lifecycle-accuracy`). Réservés aux fiches
  `type: reference` et `type: contract` : `planned` désigne une règle décidée et validée, pas encore codée ;
  `accuracy` déclare l'exactitude de la règle face aux livrables, par ordre de gravité `conflict`, `to_validate`,
  `to_propagate`, `aligned`. `check-features.sh` refuse les valeurs hors énumération, les combinaisons incohérentes
  et ces champs sur une fiche de livrable. L'index enregistre l'exactitude et la recherche affiche statut et exactitude
  en mots ; la reprise traite `planned` comme un état ouvert.
- **Trace de validation d'une règle `planned`** : un fichier sous `<id>/review/`, au format strict (en-tête en liste
  blanche, clés uniques, valeurs simples), signé par un validateur humain, jamais par un modèle.
- **Contrôle du cycle « prévue puis vérifiée »** (`workflow/knowledge-rule-planned-then-verified`).
  `knowledge check-links --reviews` signale une trace de validation invalide (`validation_invalid`), bloque la clôture
  d'un livrable qui applique une règle encore `planned` (`applies_unverified`) et relève les contradictions certaines
  de l'exactitude déclarée (`accuracy_mismatch`). Avec la nouvelle option `--changed`, `validation_invalid` et
  `accuracy_mismatch` ne bloquent que pour une référence modifiée par le changement en cours ; `applies_unverified`
  reste toujours bloquant. Une lecture git en échec rétablit le contrôle complet. `knowledge impacts` affiche statut,
  exactitude et livrables bloqués.
- **Migration `aic migrate reference-accuracy`** : pose `accuracy` sur les références existantes d'après leur état
  lisible (incohérences ouvertes, bandeau « non relue », relecture signée). Elle ne pose jamais `aligned` et signale
  « à décider » une fiche sans état lisible.

### Changé

- Le worklog automatique, la progression, la reprise et l'audit des fiches (`audit-features.sh discover` et la
  procédure `feature-audit`) traitent `planned` comme un état ouvert, au même titre que `draft` et `active`.
- La gate appelle `check-links --changed` : une trace de validation invalide ou une contradiction d'exactitude sur
  une référence hors du changement est signalée sans bloquer ; clore un livrable qui applique une règle `planned`
  reste bloqué. Les procédures `business-knowledge`, `feature-done` et `quality-gate` décrivent le cycle.

### Corrigé

- `audit-features.sh discover` échouait sous bash 3.2 (« unbound variable ») quand aucun fichier du scope n'était
  orphelin.

### Migration

- Aucune action requise. Recommandé : poser `accuracy` sur les références existantes, voir `MIGRATION.md`,
  « v1.24.0 → v1.25.0 ».

## [1.24.0] — 2026-11-29

> **MINOR.** Une référence métier peut être publiée « non relue », vérifiée par un modèle d'un autre fournisseur, avec
> ses incohérences ouvertes. Signatures et relectures croisées ne valent plus que par un rapport de vérification
> scellé. **Action requise** pour toute référence déjà signée : produire un rapport au nouveau format (voir
> `MIGRATION.md`), sinon la gate bloque.

### Nouveau

- **Référence non relue** (`workflow/knowledge-reference-extraction`, lot 3). Une référence peut être publiée sans
  signature du métier, avec le bandeau « non relue » et une section `## Incohérences ouvertes`, si un modèle d'un
  autre fournisseur que l'extracteur l'a vérifiée contre le code (« relecture croisée par »). La recherche
  (`features-search.sh`, `knowledge search`) affiche cet état et les incohérences ouvertes.
- **Rapport de vérification scellé**. Signature (« règle relue par ») et relecture croisée citent un rapport rangé
  sous `<id>/review/`, dont l'en-tête porte `reviewer`, `verdict`, `revision` (égale à la révision du code lue),
  `production` (`identique` ou `différente`, avec l'incohérence ouverte qui la décrit) et `reference_sha256`, et dont
  le corps cite ses sources sous `## Éléments vérifiés`. Le relecteur doit venir d'un autre fournisseur que
  l'extracteur.
- **`aic.sh knowledge fingerprint <chemin de la fiche>`** imprime l'empreinte de la règle et la révision lue, à recopier dans
  l'en-tête du rapport. L'empreinte ignore le frontmatter, le bandeau, l'historique et les incohérences ouvertes.
- **`knowledge check-links --reviews`** signale signatures et relectures invalides, relecture absente, bandeau ou
  section d'incohérences manquants. Dans la gate (`--gate --reviews`), il **bloque par défaut** ;
  `knowledge.reviews_strict: false` le rend informatif. Un lecteur de relecture absent ou en échec est signalé, jamais
  pris pour un succès.

### Changé

- Le guide `.ai/workflows/business-knowledge.md` fusionne extraction et publication : l'étape « Publier » est signée
  ou « non relue » ; une « Référence vérifiée » doit citer son rapport. Le gabarit de pilotage trace les champs du
  rapport. Limite assumée : l'outil contrôle la forme de la preuve, pas la justesse de la relecture.

### Migration

- **Action requise** si un projet a déjà signé une référence : voir `MIGRATION.md`, « v1.23.0 → v1.24.0 ».

## [1.23.0] — 2026-11-29

> **MINOR.** Les copies des règles métier se retrouvent, se contrôlent et se reprennent famille par famille, et le
> guide métier explique comment créer la référence d'un projet. Sans signature déclarée, les sorties restent
> identiques. Aucune action requise ; `copier update` suffit.

### Nouveau

- **Copies des règles métier** (`workflow/knowledge-rule-copy-campaign`). Une référence (fiche `reference`/`contract`
  ou règle du hub) peut déclarer ses signatures : `copy_terms` pour repérer ses copies, `copy_values` pour juger leur
  fidélité. `aic.sh knowledge copies <référence>` liste, passage par passage, les fiches du dépôt courant qui la
  recopient sans lien (lecture seule) ; la référence peut venir du dépôt courant, d'un dépôt voisin indiqué ou du hub.
- **Contrôle de fidélité** : `knowledge copies <référence> --check <fiche>:<début>-<fin>` rend 0 (fidèle), 2
  (divergente) ou 1 (erreur). Les valeurs sont cherchées délimitées ; au moindre doute, la copie est divergente.
  Le guide `.ai/workflows/business-knowledge.md` décrit la campagne de reprise d'une famille : un agent ne remplace
  une copie par un renvoi et un lien qu'après un code 0, et ne tranche jamais une divergence.
- **Copies restantes** : `knowledge check-links --copies` signale chaque copie probable encore sans lien dans le dépôt
  courant ; un dépôt voisin illisible est ignoré par cette recherche. Une fiche
  repérée à tort se déclare dans `external_refs.knowledge_not_copy`. La gate lance `check-links --gate --copies` :
  informatif, bloquant seulement avec `knowledge.copies_strict: true`.
- **Créer la référence d'un projet** (`workflow/knowledge-reference-extraction`). Le guide
  `.ai/workflows/business-knowledge.md` décrit comment extraire une règle du code dans une fiche de référence du
  projet, ou rapatrier une référence hébergée ailleurs, avec nommage et rangement sous `reference/`. Une référence ne
  devient active qu'après une vérification contre le code, à une révision nommée, par un relecteur autre que
  l'extracteur, puis une signature métier qui cite ce rapport ; une référence rapatriée arrive en brouillon et
  l'ancienne n'est retirée qu'une fois ses projets consommateurs recensés. Le gabarit de pilotage
  (`pilots/0000-template-reprise.md`) trace ces étapes.

### Corrigé

- **Gros projets** : `knowledge search`, `knowledge impacts` d'une règle du hub et `knowledge check-links --copies`
  s'arrêtaient en code 126 (« Argument list too long ») quand l'index des fiches dépassait le plafond d'arguments
  d'une commande (constaté sur un projet de 477 fiches, index de 1,4 Mo). Les volumes passent désormais par un flux.
- **Copies restantes plus rapides** : seules les fiches qui portent un morceau de terme sont lues passage par
  passage ; sorties inchangées. Mesure sur 477 fiches : 40 références en 17,8 s au lieu de 35 s.

### Migration

- Aucune action requise : sans signature déclarée, les sorties restent identiques. Reprise facultative, famille par
  famille : voir `MIGRATION.md`.

## [1.22.0] — 2026-11-27

> **MINOR.** Dans l'option de chantier autonome d'`aic-dev`, un lot est désormais livré selon la gravité des constats
> et non plus quand la revue n'a plus rien à ajouter. L'option reste éteinte par défaut ; éteinte, rien ne change.
> Aucune action requise ; `copier update` suffit.

### Modifié

- **Option de chantier autonome : livraison par gravité** (`workflow/aic-dev-chantier-autonome`, lot 9). Un lot est
  livré quand une même ronde, sur le même delta, ne laisse aucun constat bloquant ni majeur dans toutes les revues
  exigées et que la revue adverse n'est pas `blocked`. Les constats mineurs encore ouverts sont listés sous
  `## À vérifier avant fusion`. La non-convergence est comptée sur les bloquants et les majeurs ; un lot non abouti
  reste la décision de l'opérateur.
- **`aic.sh dev round`** reçoit une option `--review=<type>,<empreinte>,<bloquants>,<majeurs>,<mineurs>` par revue
  exigée. L'ancienne option `--open=<n>` est refusée. Les revues exigées sont la clé `required_reviews` du fichier de
  lot (`[adverse]` par défaut), posée par `aic.sh dev plan` depuis la colonne facultative « Revues » du plan. Aucune
  revue n'est relancée sur un delta inchangé.

### Nouveau

- **`aic.sh dev check-lot <fichier-de-lot> --proof=<preuve>`** vérifie, avant la livraison, que la dernière ronde
  autorise à livrer et que la ronde, la preuve et le delta indexé portent la même empreinte.

### Migration

- Aucune action requise : pas de nouvelle question Copier. Un chantier autonome déjà en cours garde ses lignes de
  rondes, relues comme des constats bloquants et majeurs ; tout script personnel qui passait `--open=<n>` doit passer
  à `--review=`.

## [1.21.0] — 2026-11-27

> **MINOR.** Une fiche feature peut désormais déclarer, de façon facultative, la règle métier qu'elle applique ou
> qu'elle propose de changer (règle du hub ou fiche de référence, y compris dans un autre dépôt) ; toutes les
> procédures font utiliser ces liens au lieu de recopier la règle, et des commandes `knowledge` les contrôlent. Le
> hub se lit aussi plus vite. Aucune action requise ; `copier update` suffit.

### Nouveau

- **Liens entre fiches et règles métier** (`workflow/knowledge-business-rule-links`). Une fiche peut porter les
  clés facultatives `external_refs.knowledge_applies` (règle appliquée) et `external_refs.knowledge_proposes`
  (règle qu'elle veut changer). La cible est une règle du hub (`knowledge://`) ou une fiche de référence ou de
  contrat (`feature://<scope>/<id>` ou `feature://<dépôt>/<scope>/<id>`, en minuscules). `aic.sh knowledge search`
  signale l'autorité d'un résultat ; `aic.sh knowledge impacts` liste les fiches touchées par une règle ;
  `aic.sh knowledge check-links [--strict]` contrôle les liens ; `aic.sh knowledge link --relation applies|proposes`
  les écrit ; `aic.sh knowledge publish --evidence` joint la preuve, car une règle métier n'est jamais vérifiée
  sans preuve. Le guide `.ai/workflows/business-knowledge.md` décrit la marche à suivre, et `.ai/index.md` ainsi
  que `README_AI_CONTEXT.md` y renvoient. Une fiche sans lien reste valide.
- **Les procédures font appliquer ces liens** (`workflow/knowledge-business-rule-links`). Le guide
  `.ai/workflows/business-knowledge.md` reste la source unique et gagne six sections : consigne des agents et
  des routines automatiques (chercher la référence avant d'écrire une condition, un seuil ou un délai ; renvoi et
  lien, jamais un résumé ; cette consigne prime sur un prompt de routine ou un gabarit local, jamais sur une
  instruction de l'utilisateur), référence vérifiée, cycle d'une proposition, constats de revue, plusieurs
  dépôts, reprise des fiches existantes (fichier de pilotage des divergences, gabarit
  `.docs/pilots/0000-template-reprise.md`, temps humain consigné). Les procédures `document-feature`,
  `feature-new`, `feature-update`, `feature-done`, `feature-audit`, `dev-plan`, les skills `aic-document-feature`,
  `aic-frame`, `aic-dev`, `aic-pilot`, `aic-status`, `aic-onboard`, le gabarit de fiche, la revue `business` et
  `documentation` et les deux gates y renvoient en une ligne, au moment de l'action. Aucun nouveau skill, aucun
  champ obligatoire.
- **Liens vers un autre dépôt vérifiables** : chaque poste déclare ses chemins dans `.ai/neighbors.local`
  (une ligne `nom=chemin`, non versionné) ou dans `AI_CONTEXT_NEIGHBOR_REPOS`, prioritaire. Les dépôts voisins
  sont lus en lecture seule par `knowledge check-links` (fiche absente, retirée, brouillon appliqué, type) et
  `knowledge impacts` (livrables des deux dépôts). Toute ligne non reconnue est refusée avec une erreur. En mode
  strict, un lien non vérifiable bloque.
- **Mode strict facultatif** : `knowledge check-links --gate`, lancé en Phase 1 de la gate, est informatif, et
  bloquant si le projet pose `knowledge.links_strict: true`.
- **Règles visibles là où l'on cherche** : `features-for-path.sh --with-docs` et `features-search.sh` affichent
  « règle appliquée » et « changement de règle proposé » pour une fiche liée (champ JSON additif `rules` ;
  classement inchangé). `feature.schema.json` décrit les deux clés ; `check-features` avertit, sans bloquer,
  d'une forme de lien invalide. Glossaire et `docs/getting-started.md` complétés.

### Corrigé

- Deux comptes rendus de relecture ne citent plus de chemins personnels (`workflow`) ; le contrôle d'hygiène du
  texte repasse au vert.
- **Valeurs entre guillemets du hub** (`core/knowledge-source-contract`) : une apostrophe doublée
  (`'L''audit #123'`) ou un guillemet échappé n'est plus pris pour le guillemet fermant ; la valeur est lue
  comme le fait `yq`, et une preuve de vérification ne perd plus son identifiant après un `#`.

### Performance

- L'index du hub de connaissance est lu en une seule passe ; la preuve (`freshness.evidence`) et la référence
  canonique (`canonical_ref`) y sont portées. Les listes de liens en bloc se lisent sans `yq`. Nouvelle capacité
  `aic-shell/knowledge-frontmatter-records` (`core`).

### Changé

- La recherche du hub retrouve une entrée quand tous les termes y figurent, et non plus seulement la phrase
  entière : aucun ancien résultat n'est retiré, des résultats peuvent s'ajouter.

### Limites connues, à corriger en 1.21.1

- Dépôts voisins : une clé `neighbor_repos` restée dans la configuration partagée peut ne pas être signalée dans des
  écritures YAML rares (ou être signalée à tort dans une chaîne) ; `AI_CONTEXT_NEIGHBOR_REPOS` ignore les morceaux
  vides ou commençant par `#` ; une liste invalide arrête les commandes même hors mode strict. Aucun de ces cas ne
  fait réussir à tort un contrôle strict.

### Migration

- Aucune action requise : pas de nouvelle question Copier, `copier update` suffit. Voir `MIGRATION.md`.

## [1.20.0] — 2026-11-25

> **MINOR.** L'option de chantier autonome d'`aic-dev` est complète : compte rendu de chantier assemblé et déposé
> sur la branche de suivi, recette rejouée sur un dépôt d'essai, et un geste précis (lien, commande ou phrase à
> écrire à l'agent) pour chaque action laissée à l'opérateur. L'option reste éteinte par défaut. Aucune action
> requise ; `copier update` suffit.

### Nouveau

- **Option de chantier autonome : compte rendu de chantier** (`workflow/aic-dev-chantier-autonome`, lot 7).
  `bash .ai/scripts/aic.sh dev report <dossier-du-chantier>` assemble, sans rien écrire, le compte rendu à partir
  des fichiers de lot : actions de l'opérateur d'abord et numérotées (décisions à valider, vérifications avant
  fusion, ordre de relecture des PR, migrations après fusion, lots à débloquer), trois états de lot, décisions en
  six lignes, vérifié et non vérifié pour chaque lot, lot ajouté signalé avec son demandeur. `aic.sh dev finish`
  le dépose (`report.md`) sur la branche de suivi par un commit qu'il construit sur la tête distante, où seul ce fichier change, puis
  met à jour la description de la PR de suivi (actions et adresses des PR, au plus 4 000 octets) et la sort du
  brouillon par la nouvelle clé facultative `delivery.pr_update_cmd`. Le corps d'un fichier de lot a désormais des
  sections fixées (`dev-chantier.md`, « Corps d'un fichier de lot »). Option éteinte, rien ne change.
- **Option de chantier autonome : recette** (`workflow/aic-dev-chantier-autonome`, lot 8). Les scénarios de la
  fiche sont rejoués sur un dépôt d'essai rendu par Copier (procès-verbal dans le dossier de la fiche). Deux
  corrections en découlent, option allumée seulement : `dev-chantier.md` dit comment le coordinateur commite et
  pousse chaque changement d'état sur la branche de suivi (sans forcer, `git pull --rebase` sur un push refusé) ;
  le compte rendu joint les puces d'une section en une phrase, sans « . ; ». Option éteinte, rien ne change.
- **Option de chantier autonome : un geste précis par action du compte rendu** (`workflow/aic-dev-chantier-autonome`,
  décision 7). `aic.sh dev report` donne pour chaque action le lien ou la commande exacte, ce qu'il faut y faire et
  ce qui se passe ensuite : approuver ou refuser une décision (commentaire à poster, PR à ne pas fusionner, phrase à
  écrire à l'agent), PR à relire et fusionner dans l'ordre avec leurs liens, fiche à compléter et commande de
  relance d'un lot bloqué, lien de la PR de suivi en tête ; les mots du chantier sont expliqués en fin de compte
  rendu. `aic.sh dev plan` inscrit l'adresse de la PR de suivi dans chaque fichier de lot (clé `tracking_pr`).
  `dev-chantier.md` décrit la relance demandée par l'opérateur. Option éteinte, rien ne change.

### Migration

- Aucune action requise : pas de nouvelle question Copier, `copier update` suffit. L'option de chantier autonome
  reste éteinte (`AI_CONTEXT_DEV_UNATTENDED=1` l'allume) ; la clé `delivery.pr_update_cmd` est facultative.

## [1.19.0] — 2026-11-24

> **MINOR.** Les rappels par message sont dédupliqués par défaut (Claude et Codex), la fin de tâche est allégée
> (non-régression réutilisée, états définis une fois, « Modification vérifiée » sans suite complète), le contrat de
> restitution gagne une règle de mise en forme, et `aic-dev` reçoit une option de chantier autonome éteinte par
> défaut. Aucune action requise ; `copier update` suffit.

### Changé

- **Réponses mises en forme visuellement** (`workflow/agent-behavior`). Le contrat de restitution demande des titres
  courts, des tableaux pour comparer ou chiffrer, des listes à mot-clé en gras et des blocs de code dès que la réponse
  dépasse quelques phrases ; une ligne s'ajoute au condensé et le contrat complet gagne la section « Mise en forme ».
  « Langage imposé » ne change pas : les cellules de tableau et les titres sont seulement hors du champ de l'exigence
  de phrases complètes. Effet visible à la prochaine mise à jour des dépôts outillés.
- **Rappel par message dédupliqué par défaut, aussi sous Codex** (`workflow/pre-turn-reminder`).
  `context.reminder_session_dedup` passe à `true` : texte complet au premier message, puis une ligne courte, texte
  complet tous les `context.reminder_full_every` messages (10) ou dès qu'il change. Le hook lit désormais
  l'identité de session dans le JSON reçu sur stdin en `--format=text` comme en `--format=json` : Codex 0.154 la
  fournit (`session_id`, `transcript_path` requis), la dédup fonctionne donc des deux côtés. Pour revenir au texte
  complet à chaque message : `context.reminder_session_dedup: false` dans `.ai/config.yml`.
- **Fin de tâche : la non-régression n'est plus relancée inutilement** (`quality/allegement-regles-fin-de-tache`,
  lot 1). La gate et `feature-done` lancent `check-baseline-regression.sh --reuse`, comme `aic-ship` et `aic-dev` :
  un delta identique rend le résultat déjà obtenu (`reused=`) au lieu de rejouer la suite complète. Limites écrites
  dans la gate : la mémoire ne couvre ni l'environnement ni les versions d'outils, et `inconclusive` / `skipped` ne
  sont jamais mémorisés. Un `inconclusive reason=base-non-creee` (copie de la base impossible à créer) se signale une
  fois et ne se relance pas tant que rien n'a changé ; il reste bloquant. Aucun script modifié.
- **États de fin de tâche définis une seule fois** (`quality/allegement-regles-fin-de-tache`, lot 2). La définition
  complète de « Lecture terminée », « Modification vérifiée » et « Prêt à livrer » est en tête de
  `.ai/workflows/quality-gate.md` ; `.ai/index.md`, `QUALITY_GATE.md` et `evidence-discipline.md` la résument et y
  renvoient. `AGENTS.md`, Copilot et le rappel de tour ne changent pas. Règles inchangées.
- **Le contrat de restitution complet ne se charge plus pour un résultat simple**
  (`quality/allegement-regles-fin-de-tache`, lot 3, porté par `workflow/agent-behavior`). Le condensé ne dit plus
  « charger avant une clôture significative », consigne jamais définie, mais « à charger avant une question, un
  lancement de sous-agent, une décision ou une revue ; pas pour un résultat, une explication ou un avancement sans
  question ». Modifié dans `.ai/agent/response-style.md`, `AGENTS.md`, l'output style Claude et `aic-diagnose`.
  Mesure en lecture seule : sans question, Codex lisait le contrat complet (19 683 octets) dans 2 essais sur 2 avant,
  0 sur 2 après ; avec une question, il le lit toujours et finit par « Modèle conseillé pour la suite ». Le condensé
  grossit de 116 octets. Effet visible à la prochaine mise à jour des dépôts outillés.
- **Expérience : « Modification vérifiée » ne lance plus la suite complète de tests**
  (`quality/allegement-regles-fin-de-tache`, lot 4, accord explicite du mainteneur ; remplace la décision du
  2026-10-17 de `quality/review-evidence-gate`). La non-régression (`check-baseline-regression.sh`, commande
  `quality.full_test_cmd`) est réservée à « Prêt à livrer », qui reste le seul état autorisant commit ou PR et garde
  la validation complète. La gate liste les protections toujours obligatoires dès « Modification vérifiée » : preuve
  de relecture liée au delta exact, contrats de fiche, gabarits et dérive, fraîcheur documentaire, hygiène du texte ;
  les tests du périmètre touché restent exigés. Dans le dépôt source seulement, la gate lance aussi
  `check-dogfood-drift.sh` et `check-text-hygiene.sh`. `AGENTS.md`, Copilot et le rappel de tour le disent.
  Pour revenir à l'ancienne règle : procédure dans la fiche (section Lot 4). Mesure sur le banc d'essai à venir.
- **« Modification vérifiée » : la gate ne demande plus que ce que l'agent fait lui-même**
  (`quality/allegement-regles-fin-de-tache`, lot 4b, décision du mainteneur du 2026-11-24 après la mesure du
  lot 4). Sur le banc d'essai, la liste des cinq protections du lot 4 faisait dérouler à l'agent une passe de
  contrôles à chaque fin de tâche (+30 s et +8,7 commandes par essai). En « Modification vérifiée », l'agent fait
  désormais seulement : tests du périmètre touché (avec build et lint) et décision d'impact doc. Les autres
  protections sont nommées avec ce qui les garantit, sans consigne d'exécution : fraîcheur documentaire par le hook
  de fin de tour (Claude ; Codex quand ses hooks sont actifs) et par `commit-msg` pour tout agent ; preuve de
  relecture, contrats de fiche, gabarits et dérive, hygiène du texte par la validation complète de « Prêt à
  livrer », inchangée. `aic-ship` applique désormais les Phases 1 à 3 de la gate,
  comme `feature-done` (tout contrôle rouge, y compris sans Copier, ⇒ NO-GO). `AGENTS.md`, Copilot, l'index et le rappel de tour le disent.
  Retour en arrière : section Lot 4b de la fiche.

### Performance

- **Fin de tour sous la seconde quand l'index des fiches est périmé** (`core/feature-index-cache`). La
  reconstruction de l'index lit tous les frontmatters en un seul passage (un awk, un yq, deux jq pour tout le
  mesh) au lieu de six programmes par fiche ; le traitement par fiche reste le repli. Fin de tour complète, 95e
  percentile avec index périmé : 2,13 s → 0,66 s sur 86 fiches, 3,90 s → 0,80 s sur 178 fiches. Index produit
  identique. `AI_CONTEXT_INDEX_BATCH=0` force l'ancien traitement.

### Nouveau

- **Option de chantier autonome : activation et affichage** (`workflow/aic-dev-chantier-autonome`, lot 2).
  `AI_CONTEXT_DEV_UNATTENDED=1`, posée par celui qui lance la session, allume l'option ; toute autre valeur et
  l'absence de variable la laissent éteinte, et aucun fichier de configuration ne peut l'allumer.
  `bash .ai/scripts/aic.sh dev` affiche son état. Pour l'instant l'option ne change aucun comportement : les lots
  suivants de la fiche lui donneront ses effets.
- **Option de chantier autonome : lancement d'un chantier** (`workflow/aic-dev-chantier-autonome`, lot 3).
  `bash .ai/scripts/aic.sh dev launch <nom-court> <scope/id>...` annonce d'abord le mode sans validation humaine,
  l'identifiant `<AAAA-MM-JJ>-<nom-court>` et la branche de suivi `aic/batch-<identifiant>`, puis vérifie toutes les
  conditions d'activation : dépôt git, branche d'intégration, non-régression, agent disponible, commande d'ouverture
  de PR et nouvelle clé `delivery.pr_draft`, fiches au contrôle strict sur la branche d'intégration, nom court libre.
  Une condition fausse est nommée et rend le code 4 ; option éteinte, code 3. La commande ne crée rien : la
  planification (lot 4) créera le dossier, la branche de suivi et sa PR en brouillon.
- **Option de chantier autonome : planification** (`workflow/aic-dev-chantier-autonome`, lot 4).
  `bash .ai/scripts/aic.sh dev plan <nom-court> <plan.md>` (nouveau script `dev-batch.sh`) relance `dev launch`,
  valide le plan, puis commite `<docs_root>/batches/<identifiant>/` (un fichier par lot à l'état `planned` et
  `coverage.md`) sur la branche de suivi, la pousse et ouvre sa PR en brouillon (`AIC_PR_DRAFT=1`). Refusés sans
  rien créer : un plan en losange, un élément de fiche sans lot, un périmètre annoncé sans lot. Nouvelle clé de
  fiche `secondary_scopes` (périmètres secondaires annoncés), contrôlée par `dev launch`. Sous-commandes de
  contrôle : `dev check-plan`, `dev elements`, `dev check-lot`, `dev scopes`. Option éteinte, rien ne change.
  **yq v4 devient requis quand l'option est allumée** : `dev launch` le vérifie avec les autres conditions
  (code 4, rien de créé), et `dev check-lot` valide par lui la syntaxe des fichiers de lot, puis exige que chaque
  valeur soit lue de la même façon par yq et par le lecteur commun des fiches ; sans yq v4, il refuse.
- **Option de chantier autonome : boucle de correction et lot non abouti** (`workflow/aic-dev-chantier-autonome`, lot 5).
  Option allumée seulement, la ronde unique de correction devient une boucle sans plafond (`dev-annexe.md`) :
  `bash .ai/scripts/aic.sh dev round <fichier-de-lot> --verdict=<v> --open=<n>` (ou `--blocked=<raison>`) inscrit
  chaque revue dans le fichier de lot et rend la sortie : livraison, ronde suivante, blocage (ni commit, ni push,
  ni PR) ou lot non abouti (aucune baisse des défauts ouverts deux rondes de suite). Nouveau verdict de preuve
  `non abouti`, accepté par `check-review-evidence.sh` seulement option allumée et pour une PR en brouillon
  (`AIC_PR_DRAFT=1`) ; sinon `REVIEW_EVIDENCE: not-converged`. Option éteinte, rien ne change.
  Correctifs de la planification : puces après une tabulation, clé répétée sous un nom échappé.
- **Option de chantier autonome : trancher ou mettre de côté** (`workflow/aic-dev-chantier-autonome`, lot 6).
  Nouvelle procédure `.ai/workflows/dev-chantier.md`, chargée depuis `dev.md` seulement option allumée : le
  lancement du chantier est le dernier accord (branches et PR du chantier, jamais une fusion) ; le classement des
  situations d'arrêt remplace les cas D, le `go` et les passages de relais (choix inscrit en six lignes dans le
  fichier de lot, signalement, lot complémentaire, non abouti ou blocage). Trois aides en lecture seule :
  `aic.sh dev base` (branche de départ d'un lot ; un lot non abouti n'en sert jamais), `aic.sh dev complement`
  (lot complémentaire, une seule relance) et `aic.sh dev relaunch` (reprise du dossier de travail ou départ de
  zéro). Débat sans accord : nouveau débat qui cite l'ancien, jamais d'arbitrage à la place d'un humain. Les
  consignes de `dev.md`, `dev-annexe.md`, `dev-plan.md`, `subagent-contract.md`, `initiative-contract.md` et
  `aic-ship` y renvoient sans rien perdre ; option éteinte, rien ne change. Correctif de `dev round` : raison de
  blocage inscrite telle quelle (antislashs compris) ; après un blocage et une relance, la stagnation ne compte que
  les revues qui suivent.

### Migration

- Aucune action requise : pas de nouvelle question Copier, `copier update` suffit. Seul changement de comportement
  visible : `context.reminder_session_dedup` passe à `true` par défaut ; pour garder le texte complet à chaque
  message, mettre `false` dans `.ai/config.yml`. L'option de chantier autonome reste éteinte (yq v4 et
  `delivery.pr_draft` ne sont requis que si on l'allume).

## [1.18.0] — 2026-11-17

> **MINOR.** La revue adverse lancée par Claude démarre à environ un tiers de son poids (46 749 → 16 106 jetons à la
> première requête, −65,5 %), et le hook de rappel gagne un garde-fou de taille de session. Aucune action requise ;
> `copier update` suffit. La réduction du rappel par message est optionnelle et désactivée par défaut.

### Changé

- **Reviewer Claude allégé** (`core/aic-review-adverse-ai`). `invoke_readonly_agent` lance `claude -p` avec
  `--strict-mcp-config --disable-slash-commands --tools "Read,Grep,Glob,Bash"` : plus de connecteurs, de skills ni
  d'outils hors lecture dans le processus du relecteur. Lecture seule inchangée (`--permission-mode plan`, mêmes
  `--allowedTools`). Aucun module de revue ni niveau de revue touché.

### Nouveau

- **Garde-fou de taille de session** (`workflow/pre-turn-reminder`). Au-delà de `context.session_warn_tokens`
  (250 000 par défaut, 0 = désactivé), le rappel ajoute une ligne demandant de finir la réponse par un prompt de reprise
  autonome dans un bloc à copier (session neuve, jamais ouverte sans accord), puis la renouvelle à chaque palier de 50 000 jetons. Procédure : « Relais de session longue » dans `.ai/workflows/feature-handoff.md`.
- **Rappel par message dédupliqué, optionnel** (`context.reminder_session_dedup`, défaut `false` ;
  `context.reminder_full_every`, 10 ; env `AI_CONTEXT_REMINDER_SESSION_DEDUP`). Texte complet au premier message puis
  tous les 10, ligne courte entre-temps (2 947 → 290 caractères, −81 % sur 140 messages).

### Tests

- `tests/unit/test-pre-turn-reminder-session.sh` ; manifeste de surface : trois clés `context.*` ajoutées.

### Migration

- Aucune action requise. Pour activer la dédup du rappel : `context.reminder_session_dedup: true` dans
  `.ai/config.yml`.

## [1.17.0] — 2026-11-07

> **MINOR.** Les hooks d'injection des fiches (`features-for-path.sh`, `pre-turn-reminder.sh`) ne reconstruisent
> plus l'index eux-mêmes et ne sont plus tués en boucle sur les gros projets ; les contrôles réutilisent un index frais,
> sinon le reconstruisent en synchrone, deux fois plus vite qu'avant. La revue adverse accepte une revue de vérification (`--previous`) et le contrat de
> délégation encadre la reprise d'un agent et les chantiers en plusieurs lots. Aucune action requise.

### Nouveau

- **Revue de vérification dans la revue adverse** (`core/aic-review-adverse-ai`). `adverse-review.sh --previous=<preuve>`
  donne au relecteur la revue du passage précédent : il marque chaque constat précédent levé ou non, classe tout
  nouveau bloquant prouvé (introduit par la correction, révélé par elle, manqué au premier passage) et rattache chaque
  constat à une famille (« famille récurrente : … »). Ce n'est pas une revue allégée : le delta complet est relu,
  l'empreinte et le niveau exigé sont ceux du delta courant. Motif : une migration en plusieurs lots avait enchaîné
  21 revues dont chacune repartait de zéro. Revue précédente plafonnée à 28000 octets. La boucle reste bornée (une revue, une ronde, arrêt humain). Aucune action
  requise ; `copier update` suffit.

### Changé

- **Reprise d'un agent et chantier en plusieurs lots** (`workflow/subagent-contract`). La règle « continuer avant de
  relancer » n'avait aucune limite, alors qu'un agent continué relit tout son historique à chaque appel. Un agent
  n'est plus continué que juste après son retour, pour compléter sa propre mission, et au plus deux fois ; une
  correction de revue ou une longue attente part dans un agent neuf avec un brief court. Nouvelle section
  « Chantier en plusieurs lots » dans `.ai/workflows/subagent-contract.md` : chaque lot porte sa boucle et rend un
  retour court, un lot de tête précède le parallèle quand plusieurs lots partagent un mécanisme, la revue est bornée
  (renvoi aux parcours de revue d'`aic-dev`), une famille de constats récurrente est traitée par sa cause commune et
  le lot lance la suite complète avant de rendre la main. Rappels dans `.ai/rules/workflow.md`,
  `.ai/agent/response-style.md` et l'annexe d'`aic-dev`. Motif : un chantier réel en quatre lots ; l'économie
  estimée n'est pas encore mesurée. Le contrat passe de 9,6 à 15,1 Ko. Aucune action requise.

### Corrigé

- **Contrôle de fraîcheur des fiches sur un gros commit, bash 3.2 de macOS** (`quality/doc-freshness`). Dans une
  fonction, le bash 3.2 de macOS garde ouvert le tube de chaque `done < <(commande)` jusqu'au retour de la fonction ;
  `check-feature-freshness.sh` en ouvrait un par fichier. Constat : un commit d'environ 819 fichiers était tué par
  « Abort trap: 6 » dans le hook `commit-msg`. Sous la limite macOS par défaut (256 descripteurs), le contrôle
  s'arrêtait en silence une fois la limite atteinte et affichait « ✅ OK » : un fichier couvert par une fiche non mise à jour
  pouvait passer. Les boucles par fichier des modes `--staged`, `--worktree` et `--base/--head` lisent maintenant une
  sortie capturée, sans tube ouvert. Aucune action requise ; `copier update` suffit.

- **Hooks tués à leur délai pendant la reconstruction de l'index des fiches** (`core/feature-index-cache`,
  `core/aic-shell-detached-index-refresh`). Une fiche modifiée rend l'index périmé, et les hooks à délai court le
  reconstruisaient eux-mêmes. Mesuré sur une copie d'un projet consommateur d'environ 300 fiches : 6,7 s, au-delà
  des délais de `features-for-path.sh` (3 s), `pre-turn-reminder.sh` (5 s) et `check-commit-features.sh` (5 s, mesuré
  à 6,5–6,8 s). Le hook était tué avant de publier l'index et chaque hook suivant recommençait : aucune fiche n'était
  plus injectée, et le contrôle de commit côté agent sautait sans rien dire (le hook git, s'il est installé, restait
  actif).
  - `features-for-path.sh` et `pre-turn-reminder.sh` ne reconstruisent plus l'index eux-mêmes : la reconstruction
    part en arrière-plan, détachée du hook, derrière un marqueur par dépôt ; le hook attend au plus 1 s, puis sert
    l'ancien index ou annonce « index en cours de construction ».
  - `check-commit-features.sh`, `check-feature-freshness.sh` et `stop-doc-gate.sh` réutilisent désormais un index
    frais sans rien écrire ; sinon ils reconstruisent un index temporaire comme avant. Leur comportement en cas
    d'échec de cette reconstruction est inchangé.
  - Un index illisible ou hors schéma n'est jamais considéré comme frais. La reconstruction elle-même passe de
    6,7 s à 3,3 s sur le même projet. Son contenu est identique à la date de génération près (vérifié sur une
    autre copie, de 190 fiches).

  Aucune action requise ; `copier update` suffit.

### Tests

- `tests/unit/test-hook-index-bounded-refresh.sh` : index frais, périmé, absent, illisible et hors schéma ; arrêt
  brutal du hook ; budget d'attente invalide ; contrôles en lecture seule ; échec de `cksum`.

## [1.16.0] — 2026-10-28

> **MINOR.** Nouveau garde-fou Claude Code : une délégation à un sous-agent lancée sans paramètre `model` est
> refusée, au lieu de laisser le sous-agent hériter du modèle de la session. Aucune action requise ; opt-out par
> `AIC_AGENT_MODEL_GUARD=off`.

### Nouveau

- **Garde-fou du modèle des sous-agents** (`workflow/agent-model-guard`, Claude Code uniquement). Quand l'outil
  `Agent` est appelé sans paramètre `model`, le sous-agent hérite du modèle de la session, souvent le plus cher.
  Mesuré le 2026-10-27 sur un projet consommateur : quatre délégations d'implémentation lancées ainsi par oubli ont
  pesé environ 30 % de la consommation de la journée. Le nouveau hook `PreToolUse` à matcher `Agent`
  (`.ai/scripts/agent-model-guard.sh`) refuse l'appel et demande de le relancer avec un `model` explicite : sonnet par
  défaut (lot cadré, recherche, rédaction), opus seulement sur une raison nommée, modèle et raison annoncés ; règle
  dans `.ai/agent/response-style.md`. Passent sans sortie : un fork (il hérite toujours du modèle parent), un appel
  dont `model` est renseigné, un autre outil, `AIC_AGENT_MODEL_GUARD=off` (ou `0`, `false`, `no`) et l'absence de
  `jq` (le hook ne bloque jamais faute d'outil). Déclaré dans `.claude/settings.json`, donc rendu seulement quand
  Claude est sélectionné. Codex n'a pas d'équivalent de ce hook : la règle reste portée par
  `.ai/agent/response-style.md`. Le test vérifie la forme de la décision de refus ; son effet dans l'interface
  de Claude Code reste à confirmer en session.

### Tests

- `tests/unit/test-agent-model-guard.sh` : sans `model`, `model` vide ou blanc, `model` renseigné, fork, autre outil,
  échappatoire `off`, entrée invalide et `jq` absent.

### Migration

- Aucune action requise. Pour désactiver le garde-fou : `export AIC_AGENT_MODEL_GUARD=off` dans l'environnement qui
  lance Claude Code. Voir `MIGRATION.md`.

## [1.15.0] — 2026-10-18

> **MINOR.** Fin de tâche en trois états (une lecture ne lance plus les contrôles de livraison, les modifications
> gardent la validation complète), ligne « Sources : » dans les réponses fondées sur le projet, écritures automatiques
> signalées en fin de tour et avertissements de revue jamais bloquants. Aucune action requise, **sauf** si vous
> publiez des connaissances avec `knowledge.sh` depuis un hub qui utilise des liens symboliques, des identifiants
> hors kebab-case ou des connaissances retirées : voir MIGRATION.md.

### Modifié

- **Fin de tâche en trois états** (`quality/review-evidence-gate`). La consigne « Avant DONE » est remplacée partout
  (`AGENTS.md`, `.ai/index.md`, rappel, quality gate, discipline de preuve, consignes Copilot) par **Lecture terminée**
  (aucune modification durable du dépôt ; aucune validation de livraison ; en cas de doute, c'est une modification), **Modification
  vérifiée** (validation complète actuelle, même sans commit) et **Prêt à livrer** (même validation, seul état livrable,
  après accord humain). Les modifications gardent exactement la validation d'avant.

### Ajouté

- **Sources de chaque réponse** (`workflow/agent-behavior`). Une réponse fondée sur la connaissance du projet porte
  une ligne « Sources : » qui distingue fiches, code et commandes réellement utilisés, en fin de réponse ou juste
  avant une fin imposée par un format (ligne `VERDICT:` d'une revue). Le développeur voit si la réponse vient de la
  mémoire du projet ou du code. Consigne de rédaction, aucun contrôle ajouté ; le rappel injecté à chaque message
  gagne 182 octets. Vérifiée sur une session réelle Claude (trace des outils) et une session Codex, la même question
  posée aux deux (journal de `workflow/agent-behavior`, 2026-10-18) ; son application systématique reste à confirmer
  à l'usage, rien ne la vérifie automatiquement.
- **État du parc après une publication** (`workflow/aic-release`, dépôt source uniquement, non distribué).
  `aic-fleet-status.sh --root <dossier>` liste, pour chaque projet dont l'installation pointe vers AI Context, la
  version installée sur la branche principale distante, l'écart avec la dernière version publiée, l'état de la copie
  de travail et la commande de mise à jour quand elle est sûre (branche synchronisée, copie lisible). Lecture seule.
  `aic-release.sh` l'appelle en section 8 quand `AIC_FLEET_ROOT` est défini, sans effet sur son code retour.
- **Avertissements de revue, jamais bloquants.** `commit-msg` signale `AIC_REVIEW_WARNING:` quand la preuve de revue
  du changement indexé n'est pas validée, après les refus historiques inchangés. Nouveau workflow
  `.github/workflows/review-evidence.yml`, sans filtre de chemins, qui vérifie la preuve de revue de chaque PR en mode
  intervalle ; généré seulement pour `vcs_provider: git` avec CI active (`enable_ci_guard` ou `adoption_mode: strict`).
- **Écritures automatiques signalées en fin de tour** (`workflow/stop-turn-doc-gate`). Côté Claude Code, le crochet
  de fin de tour émet un message qui liste les fichiers de fiches apparus ou modifiés pendant son archivage
  automatique (journaux, phases), sans attribution certaine : une écriture concurrente serait aussi listée ; rien n'est émis sans écriture, et le contrôle de fin de tour garde son comportement. L'émission du message
  est testée ; son affichage réel dans l'interface de Claude Code reste à confirmer en session.
- **Banc de mesure reproductible** (`product/agent-efficacy-benchmark`, dépôt source uniquement, non distribué).
  Pilote local de 48 cellules à faits égaux, preuves vérifiées : **aucun gain mesuré**, 22 réussites sur 24 avec
  AI Context contre 24 sur 24 sans, pour une durée moyenne 4,29 fois plus élevée ; les deux échecs viennent des
  contrôles de fin de tâche lancés hors livraison. Ce pilote ne mesurait ni la découverte ni la mémoire (rapport
  `docs/benchmarks/reports/2026-10-17-ai-context-hermes-audit.md`).

### Corrigé

- **Preuves de non-régression fiables** (`quality/review-evidence-gate`). Le cache de `check-baseline-regression.sh`
  ne peut plus rendre un faux résultat vert ; les tests s'arrêtent si leur dossier temporaire ne peut pas être créé,
  au lieu d'écrire dans le dossier courant ; le niveau de revue couvre davantage de chemins sensibles.
- **Détection des cycles** (`quality/cycle-detection`) : un `jq` présent qui échoue pendant la détection donne
  désormais un message explicite (le contrôle s'arrêtait déjà, sans dire pourquoi).
- **Fausse dérive après une reconstruction d'index interrompue** (`core/dogfood-runtime-sync`, dépôt source) : les
  points de contrôle temporaires `.ai/.feature-index.checked.XXXXXX` sont ignorés par la vérification de dérive et
  préservés par la synchronisation, qui ne les supprime plus en pleine reconstruction.
- **TFVC sous Windows** (`core/vcs-provider-abstraction`) : les chemins dont la casse diffère de la racine, les racines
  terminées par un séparateur ou réduites à un lecteur, et les chemins réseau (UNC) sont relativisés ; avant, aucun
  `touches:` ne les reconnaissait et le contrôle de fraîcheur ne voyait rien.
- **Recherche par intention** : `features-search.sh -- <mots>` accepte une requête qui commence par `--`.
- **Intégrité de la revue adverse** : relevée après chaque tentative, repli compris ; un état inconnu n'est jamais
  présenté comme intact.
- **Fin de tour sans `jq`** : la liste des fichiers de fiches écrits automatiquement reste affichée ; le message
  est construit sans `jq`.
- **Aide de `review-level.sh`** : `--help` affiche tout l'en-tête, contrat de configuration compris.
- **Déduplication des fiches injectées** (`core/session-injection-dedup`) : fondée sur le contenu et non plus sur la
  date ; une fiche modifiée ou raccourcie dans sa partie déjà injectée est réinjectée, une fiche seulement touchée ne
  l'est plus.

### Sécurité

- **Publication de connaissances confinée** (`workflow/knowledge-publish-search-link`) : identifiants kebab-case exigés,
  liens symboliques refusés pour les destinations d'écriture et `index.json` ; une connaissance retirée n'est plus
  proposée par la recherche, le lien ni l'import (elle reste visible pour `freshness`).

## [1.14.0] — 2026-10-15

> **MINOR.** L'auto-progression ne fait plus passer une fiche de `spec` à `implement` sur un commit de documentation
> seule, quel que soit `docs_root`. Nouvelle option `progress.auto_transitions.docs_count_as_edit` pour revenir à
> l'ancien comportement. Aucune action requise ; voir MIGRATION.md.

### Modifié

- **Auto-progression : la documentation ne fait plus passer une fiche en `implement` par défaut
  (workflow/auto-progress-file-filter).** Dans tous les dépôts, y compris ceux dont la documentation est sous `.docs`,
  modifier un fichier sous `docs_root` ne fait plus passer une fiche de `spec` à `implement`. Pour retrouver l'ancien
  comportement, par exemple quand un document est le livrable de la fiche, ajouter
  `progress.auto_transitions.docs_count_as_edit: true` dans `.ai/config.yml`.

### Corrigé

- **Auto-progression : la documentation seule ne fait plus passer une fiche en `implement`
  (workflow/auto-progress-file-filter).** Dans un dépôt généré avec `docs_root: docs`, le filtre n'écartait que
  `.docs/features/**` : un checkpoint ou une annexe sous `docs/features/<scope>/<id>/` comptait comme du code. Le
  dossier des fiches est désormais lu depuis `docs_root` (`.docs/features/**` reste exclu par compatibilité). Toute
  documentation sous `docs_root` est aussi écartée de la transition `spec → implement`, mais reste tracée dans le
  worklog ; un dépôt dont la documentation est le livrable peut revenir à l'ancien comportement avec
  `progress.auto_transitions.docs_count_as_edit: true` dans `.ai/config.yml`. Effet sur le journal automatique : avec
  `docs_root: docs`, les fichiers du dossier des fiches (checkpoints, annexes) ne sont plus inscrits dans la ligne
  « Fichiers modifiés » du worklog, comme c'était déjà le cas avec `.docs`.

## [1.13.0] — 2026-10-09

> **MINOR.** `aic-dev` refuse dès la précondition une configuration qui ne pose que les anciennes clés
> `debate.codex_args` / `debate.claude_args`, exporte enfin les preuves au format réel et n'appelle plus le modèle
> par défaut d'une CLI en repli. **Action requise** pour ces configurations : voir MIGRATION.md.

### Corrigé

- **aic-dev : reprise, export et replis fiabilisés (PR #17, workflow/aic-dev-skill).** Un cockpit au contrat
  incompatible n'est plus utilisé ; `aic.sh dev` ne refuse plus un run pour un cockpit facultatif mal configuré ;
  `adverse-review.sh` accepte `--author-model` / `--author-effort` pour le repli vers l'auteur ; la boucle de débat
  signale ses erreurs d'écriture d'état et s'arrête sur un tour qui n'avance pas ; l'export de preuve refuse une
  collision de fichier et une destination ignorée par git.
- **aic-dev : export de preuve, anciennes clés, repli auteur (workflow/aic-dev-skill).**
  `aic-dev-export-evidence.sh` accepte l'empreinte réelle `sha256:<hex>` de
  `delta-fingerprint.sh` (hexadécimal nu normalisé) et lit toute la valeur
  `delta:` de la preuve. Les anciennes clés `debate.codex_args/claude_args` sans
  `debate.review_<niveau>` sont refusées dès la sonde (code 40) et signalées par
  `aic.sh dev`, au lieu d'un cas D après l'implémentation ; la boucle de débat
  refuse toute valeur `legacy`. `adverse-review.sh` appelé avec `--model` refuse
  de replier vers l'auteur sans `--author-model` (`reason=modele-auteur-absent`)
  et la preuve porte `model:` et `effort:`. Action requise : voir MIGRATION.md.

## [1.12.1] — 2026-10-06

> **PATCH.** `aic-dev` ne dépend plus du cockpit AI Debate : sans lui, la sonde appelle directement les CLI et la
> revue `risky` passe par la revue adverse. Aucune migration.

### Modifié

- **aic-dev sans cockpit (workflow/aic-dev-skill).** `debate.cockpit_path`
  devient optionnel à tous les niveaux : la sonde appelle directement `codex
  exec` ou `claude -p` quand le cockpit est absent ou introuvable. Une revue
  `risky` utilise alors `adverse-review.sh`, croisée quand l'autre fournisseur
  répond, sinon marquée « revue non croisée ». Aucun candidat disponible reste
  le seul arrêt de disponibilité, en code 40 avec remédiation.

## [1.12.0] — 2026-10-06

> **MINOR.** `aic-dev` ne dépend plus de deux agents : un seul suffit, le modèle est choisi par la difficulté
> parmi des candidats tous fournisseurs confondus, et une relecture par le même agent est acceptée et marquée
> « revue non croisée ». Nouvelles clés optionnelles `debate.review_trivial|standard|risky` ; les anciennes
> restent comprises. Aucune migration de données.

### Modifié

- **aic-dev à un agent (workflow/aic-dev-skill, décision 19).** La sonde choisit
  le premier couple fournisseur/modèle/effort disponible selon le niveau de
  revue. Un seul agent suffit ; le second permet une revue croisée ou un débat
  à deux mais son absence ne bloque plus. Le repli rappelle le même fournisseur
  dans un contexte neuf et marque preuve et PR « revue non croisée ». Seul
  « aucun agent disponible » reste un cas D. Les anciennes clés
  `debate.codex_args` / `debate.claude_args` restent compatibles.

## [1.11.0] — 2026-10-05

> **MINOR.** La règle de fraîcheur cesse d'exiger un worklog de chaque fiche ex æquo sur un fichier partagé
> et signale à la place les fiches non tracées ; le workflow d'`aic-dev` est allégé en scripts testés ; une
> clé optionnelle exige des lignes contractuelles au commit. Aucune migration de données.

### Modifié

- **Fraîcheur des fichiers partagés (PR #13, quality/doc-freshness).** Pour des fiches propriétaires exactes
  ou dossiers ex æquo au rang le plus précis, une seule trace documentaire suffit par fichier ; chaque fiche
  non tracée est signalée (avertissement non bloquant, ligne `CO-OWNER-UNTRACED: <fichier> <scope/id>`),
  reprise par `aic-ship` et la description de PR d'`aic-dev`. Nouvelle clé `freshness.shared_exact_policy` :
  `primary` (défaut) ou `all` (ancien comportement, toutes les fiches ex æquo bloquent). Mesure sur les PR
  #10 à #12 : worklogs exigés 8/12/8 → 5/7/5. Le propriétaire unique, même par glob, bloque toujours.
- **Workflow aic-dev allégé (PR #13, workflow/aic-dev-skill).** `.ai/workflows/dev.md` passe de 341 à 122
  lignes : sonde des agents, boucle de débat tour par tour et export des preuves deviennent
  `aic-dev-probe.sh`, `aic-dev-debate-loop.sh` et `aic-dev-export-evidence.sh`, testés ; reprise et cas
  rares dans `.ai/workflows/dev-annexe.md`, lu seulement quand il sert.

### Ajouté

- **Lignes contractuelles au commit (PR #14).** Clé optionnelle `delivery.required_commit_trailers` : liste
  de préfixes qui doivent chacun commencer une ligne du message, vérifiée par le hook `commit-msg`. Absente
  ou vide : aucun contrôle.

## [1.10.0] — 2026-10-05

> **MINOR.** `aic-dev` gagne un plafond d'itérations par discussion (`debate.max_iterations`), une
> précondition de non-régression et deux cas D ; la suite unitaire du template tourne en parallèle. Un
> `copier update` suffit ; la grille v3 et la ronde de correction exigent un cockpit AI Debate à jour :
> voir MIGRATION.

### Modifié

- **aic-dev, ronde de correction dans la même discussion (workflow/aic-dev-skill, 2026-10-05).** Nouvelle
  clé `debate.max_iterations` (plafond d'itérations par discussion, défaut 8, au moins 5 ; une valeur
  illisible est une erreur, jamais le défaut, et `aic.sh dev` fait proposer la session), passée à
  `ai-debate new --max-iterations`. Le débat se joue tour par tour (`run --max-turns 1`, `status --json`)
  et s'arrête au renvoi du juge ; la ronde de correction redépose alors les sorties de gate rejouées par
  `ai-debate add-context` dans la même discussion au lieu d'en ouvrir une nouvelle. Plafond atteint : cas D
  « budget de tours épuisé ». L'exception « fiches ignorées » de `check-baseline-regression.sh --reuse`
  est nommée dans `dev.md`, le workflow d'`aic-ship` et l'aide du script. Exige le cockpit AI Debate de
  la PR qhuy/ai_debate#7 (`--max-iterations`, `add-context`).
- **aic-dev, révision du 2026-10-04 (workflow/aic-dev-skill).** Sur un dépôt qui contient du code,
  `quality.full_test_cmd` absent fait proposer la session (« commande de suite complète absente ») et un
  `BASELINE: skipped` en cours de run est un cas D, plus une note dans la PR ; un dépôt documentaire garde
  le comportement antérieur. Toute ligne `BASELINE: skipped` de `check-baseline-regression.sh` porte
  désormais `code=present|absent|unknown` (`repo_code_presence` dans `_lib.sh`) ; `aic.sh dev` affiche une
  ligne « non-régression ». Liste D : dépendance ou paquet nouveau non prévu par la fiche, ronde de
  correction épuisée ou échecs répétés. Le plan charge les règles techno du dépôt (`.ai/rules/back.md`,
  `front.md`, `architecture.md`, `security.md`, `tech-*.md`, `stack-*.md`), nommées au débat pour le
  producteur et le juge ; les tests dérivés de la fiche sont écrits avant le code et leur couverture est
  déclarée au débat. `debate.grid_version` vaut 3 par défaut (grille v3 du cockpit : exige la PR ai_debate
  `feat/budget-par-discussion`).
- **Suite unitaire du template en parallèle (quality/gate-rapide).** Nouveau lanceur
  `tests/run-unit-tests.sh` : les `tests/unit/*.sh` tournent en parallèle, un journal par test et une ligne
  finale `UNIT_TESTS:` ; rouge si un seul test échoue ou manque, code 126 si la suite n'a pas démarré (lu
  comme non concluant par la non-régression). `quality.full_test_cmd`, la CI (`ai-context-check`,
  `template-smoke-test`) et `aic-release.sh` passent par ce lanceur ; le smoke ne rejoue plus la suite
  unitaire. Gate complète mesurée de ~690 s à ~138 s. Outillage du dépôt template, non rendu aux
  projets consommateurs.

### Corrigé

- **CI Windows : `yq` installé et vérifié (quality/ci-windows-yq-install).** Les runners Windows ne
  préinstallent pas `yq` (`yq: command not found`) ; il est téléchargé avec un sha256 épinglé, comme sur
  Linux et macOS.
- **Test du signal SIGINT de `check-baseline-regression.sh`.** Le cas était vide (SIGINT ignoré par une
  commande asynchrone, 60 s perdues) ; il est réparé et une assertion est ajoutée.

## [1.9.1] — 2026-10-04

> **PATCH.** L'empreinte du delta et le niveau de revue fonctionnent quand les fiches sont gardées hors
> du suivi git ; la non-régression ne réutilise plus de résultat dans ce mode. Aucune migration : voir
> MIGRATION.

### Corrigé

- **Contrôle de dérive du dépôt template (core/dogfood-runtime-sync).** La mémoire locale
  `.ai/.baseline-results` de `check-baseline-regression.sh --reuse` n'est plus signalée comme fichier en
  trop : le smoke du dépôt template échouait dès qu'une non-régression y avait tourné.
- **Empreinte du delta en mode « fiches hors VCS » (quality/review-evidence-gate).** Quand tout
  `<docs_root>/` est ignoré par git, `delta-fingerprint.sh` rendait `DELTA: error
  reason=git-add-en-echec` sur tout delta non commité : `git add` refuse un motif d'exclusion dont le
  préfixe littéral est un dossier ignoré. Pour un `docs_root` canonique, l'ajout sur l'index temporaire
  écrit désormais le premier caractère du dossier en classe (`[.]docs/…`) : mêmes fichiers exclus, preuves
  et worklogs ne passent toujours pas par les filtres git, et le diff qui calcule l'empreinte est
  inchangé. `review-level.sh` retrouve un niveau au lieu de `error reason=delta-illisible`. Réserve : un
  `docs_root` non canonique (`./docs`, `.docs/`) ou contenant `:` (chemin absolu Windows `C:/…`) et ignoré
  garde l'erreur ; l'écrire sous forme relative canonique.
- **Non-régression : pas de mémorisation quand les fiches sont ignorées.** `check-baseline-regression.sh
  --reuse` rejoue toujours la suite dans ce mode : les fiches sont hors empreinte, une suite qui les lit
  ne serait jamais invalidée.

## [1.9.0] — 2026-10-04

> **MINOR.** La revue devient proportionnée au risque (le débat AI Debate n'est exigé que pour les
> changements risqués) et `aic-dev` intègre les correctifs de son premier run réel. Migration légère :
> voir MIGRATION.

### Ajouté

- **Revue proportionnée au risque (quality/review-depth-by-risk).** `review-level.sh` calcule
  `trivial | standard | risky` depuis le delta, avec ses raisons : `risky` dès qu'un changement touche
  une gate, un hook, l'outillage qui décide d'un `GO` ou d'un push, l'authentification, les droits, le
  chiffrement, les secrets, une migration, un contrat déclaré par une fiche couvrante ou un chemin de
  `review.risky_paths` ; les consignes d'agent sont au moins `standard`. Toute lecture impossible ou
  ambiguë donne `REVIEW_LEVEL: error`, jamais un niveau par défaut. `check-review-evidence.sh` exige une
  preuve du bon niveau (`insufficient` sinon, `--min-level` pour relever) ; `aic-dev`, `aic-ship` et
  `aic-review` choisissent débat (risqué), passe adverse unique (standard) ou relecture en session
  (trivial).
- `check-baseline-regression.sh --reuse` : le résultat de la suite complète est mémorisé par empreinte
  du delta et commande (`.ai/.baseline-results`, ignoré par git) au lieu d'être rejoué à chaque étape.
- `aic-dev` : clés `debate.timeout_seconds` (défaut 900) et `debate.grid_version` (défaut 2).

### Modifié

- **`aic-dev` après son premier run réel (29 écarts relevés).** Arrêt pour décision humaine écrit hors du
  dépôt (`<worktree>.run.d/decision-requise.md`), sans toucher au changement relu : la reprise continue
  le même débat ; reprises par `--next` (agent indisponible) et `arbitrate` (décision humaine) ; gate
  rejouée en `--staged` comme le commit ; sorties de gate et de suite jointes au débat dans un format
  imposé (preuves reconnues par la grille v2 du cockpit) ; ronde de preuve ; scan de secrets hors du
  dépôt avant tout export ; discussion exportée avec la preuve ; URL de la PR consignée après ouverture ;
  réserves du juge en cases à cocher ; branche créée sans suivi d'amont ; extraits à exécuter sous bash.
- `adverse-review.sh` écrit `level:` dans l'en-tête de preuve ; `delta-fingerprint.sh --list`.
- `check-feature-freshness.sh` : le remède demande de tracer **chaque** fiche listée.
- `_lib.sh` : lecteurs YAML qui retirent un commentaire seulement après un espace hors guillemets ;
  formes en ligne de `doc.requires` signalées illisibles ; nouveaux `project_config_list`,
  `_read_yaml_list`, `feature_doc_requires`.

## [1.8.0] — 2026-10-04

> **MINOR.** Développement autonome d'une fiche cadrée jusqu'à la PR (skill `aic-dev`, 11e skill)
> et plancher qualité commun : `aic-ship` refuse `GO` sans preuve de revue rattachée au delta exact.
> Aucune migration obligatoire.

### Ajouté

- **Skill `aic-dev` (workflow/aic-dev-skill).** Un `go` sur une proposition de lot portant
  `Exécution : aic-dev` lance, sans arrêt humain : préconditions (fiche stricte, scope unique,
  cockpit AI Debate au contrat `ai-debate-contract 1`, sonde des deux agents), worktree et branche
  `aic/<scope>-<id>` sur une base figée, `dev-plan`, implémentation, gate et non-régression, revue
  par débat arbitrée par la grille du cockpit, export de la preuve, `aic-ship`, commit, push et PR
  par `delivery.pr_create_cmd`. Jamais de merge. Cas D (issue non `consensus_auto`, secret dans le
  delta, diff trop volumineux, verdict contradictoire) : rien n'est commité ni poussé, dossier
  `decision-requise.md` dans le dossier de la fiche, reprise par `/aic-dev --resume`. Route
  `aic.sh dev`, clés `debate.*` et `delivery.pr_create_cmd`, variables `AI_CONTEXT_DEBATE_*`.
- **Plancher qualité commun (quality/review-evidence-gate).** `delta-fingerprint.sh` (empreinte
  SHA-256 du delta, erreurs propagées), `check-review-evidence.sh` (preuve à six champs dans
  `<docs_root>/features/<scope>/<id>/review/`, verdicts du corps contrôlés, `--require-delta`) et
  `check-baseline-regression.sh` (suite complète `quality.full_test_cmd` sur la branche puis la
  base : `ok | preexisting | regression | inconclusive | skipped`). `aic-ship` vérifie la preuve
  avant et après la suite complète et juste avant le commit ; `feature-done` vérifie le delta
  complet avant de sceller le worklog. Solde le HANDOFF de `core/aic-review-application-skill`.
- **Module de smells agnostique (core).** `.ai/review/smells.md` (12 smells, sévérité plafonnée) ;
  restitution de revue en deux axes, Métier et Standards.
- **`aic-frame`** : challenge lexical contre le glossaire métier, exploration avant question,
  critères d'ADR.
- **Sous-agents** : langage imposé, identité visible (emoji, poste, sujet, modèle), tri des retours
  (verdict en une ligne, continuation plutôt que relance).

### Modifié

- `adverse-review.sh` : champ `delta=` avant `out=`, en-tête de preuve dans le fichier `--out`.
- `aic.sh ship` affiche l'état de la preuve de revue et de la non-régression (rend toujours 0).
- `initiative-contract` : ligne `Exécution : aic-dev | en session` obligatoire dans toute
  proposition de lot ; un `go` dessus vaut commit, push et PR de ce run, jamais merge.
- Reminder : une ligne de rappel quand un cockpit AI Debate est configuré.
- `aic-onboard` réservé à l'invocation explicite ; exception de parité bornée.
- Surface : 11 skills et 11 routes stables.

### Corrigé

- `_read_yaml_scalar` : une valeur entre guillemets est lue jusqu'au guillemet fermant (un `#` cité
  ne tronque plus la valeur).
- Garde de scellement des worklogs `done` dans `auto-worklog-flush.sh` et `auto-progress.sh`.
- Témoins d'index orphelins nettoyés sur signal, statut des dépendances lu par la capacité,
  `aic-undo` borné et vérifié.
- Identité et tri des sous-agents précisés.

## [1.7.0] — 2026-09-22

### Ajouté

- **Mode « fiches hors VCS » (opt-in, project-owned).** Nouvelle clé
  `features.vcs_tracked` (défaut `true`) dans `.ai/project/config.yml`
  (prioritaire) ou `.ai/config.yml`. À `false`, ai_context devient utilisable
  dans un dépôt où `.ai/`, `.docs/`, les shims et les hooks sont exclus par
  `.git/info/exclude` : les gates de fraîcheur cessent de chercher la fiche dans
  le delta git — une fiche exclue n'y est ni « staged » ni « pending » — et
  lisent les fiches sur disque.
  - `check-commit-features.sh` sur un `feat:` exige qu'une fiche **couvre**
    (`touches:`) un fichier non-doc stagé, au lieu d'exiger une fiche stagée.
  - `check-feature-freshness.sh` (`--staged`, `--worktree`, `--base/--head`) et
    donc `stop-doc-gate.sh` remplacent « doc présente dans le delta » par « doc
    dont l'empreinte diffère de `.ai/.docs-baseline.json` ».
  - `doctor.sh` affiche le mode et signale une baseline absente.
  - Clé absente ou `true` : comportement identique, aucun test existant modifié.
- **`.ai/scripts/docs-baseline.sh`** (`--write` / `--changed` / `--status`) et
  hook **`.githooks/post-commit`** qui resynchronise la baseline après chaque
  commit. `.ai/.docs-baseline.json` est local et gitignoré.
- Recette « Installer ai_context dans un dépôt externe sans l'exposer » dans
  `docs/getting-started.md`, et section dédiée dans `docs/variables.md`.

### Corrigé

- **Faux positif `check-shims.sh` sur un dossier de skills tiers.** Un
  `.agents/skills` (ou `.claude/skills`) appartenant au projet hôte alors que
  l'agent n'est pas sélectionné était signalé « résidu de désélection ». Ce
  n'est désormais une erreur que si le dossier contient au moins un skill du
  template (namespace `aic` / `aic-*`) ; sinon PASS avec l'information
  « dossier tiers ignoré ».

- **Portabilité Windows + Git Bash du runtime shell.** `.ai/scripts/_lib.sh` (et
  son miroir template) appelle `jq` avec `-b` quand `$OSTYPE` est `msys`/`cygwin` :
  le jq natif Windows terminait chaque ligne par CRLF et les boucles `read`
  gardaient le retour chariot (plan de matchers vide, chemin jamais couvert).
  Les lectures d'index passent par stdin (`jq … < "$index_file"`) pour qu'une
  substitution de processus reste lisible par un binaire natif. Rien ne change
  sous Linux, macOS ou WSL. `tests/unit/test-compiled-feature-matchers.sh`
  passe désormais ses 565 cas sous Git Bash.
- **`check-dogfood-drift.sh` insensible aux fins de ligne.** Avec
  `core.autocrlf=true`, tout fichier runtime remontait en drift face au rendu
  Copier en LF ; la comparaison ignore maintenant les retours chariot (CR). Outillage source-only,
  sans effet sur les projets consommateurs.
- **`tests/unit/test-features-search.sh` (cas 6)** masque `yq` en surchargeant
  `command -v` (comme `test-utility-capabilities.sh`) au lieu de réduire `PATH`,
  ce qui faisait aussi disparaître `jq` sous Git Bash.
- Doc : limites connues sous Windows + Git Bash (CRLF, `rsync` requis par
  l'outillage dogfood et le smoke test) dans `docs/getting-started.md`.

## [1.6.0] — 2026-09-17

> **MINOR.** Les capacités techniques deviennent recherchables dans le Feature
> Mesh avant d'être réécrites : un champ `capabilities` optionnel sur une fiche
> `type: contract`, une racine canonique par environnement définie localement, et
> une procédure de recherche opposable chargée par Claude comme par Codex.
> Additif de bout en bout : `schema_version` reste à `1`, le champ vaut `[]` par
> défaut, et un projet sans configuration ni capacité déclarée voit le contrôle
> passer en no-op. Aucune migration de fiches, de données ou d'overlay n'est
> requise ; mise à jour via `copier update`. L'adoption est volontaire et
> progressive — voir [MIGRATION.md](MIGRATION.md).

### Ajouté

- **Registre des capacités techniques dans le Feature Mesh**
  (`workflow/utility-capability-reuse`). Une fiche `type: contract` peut déclarer
  `capabilities: [environnement/nom]` — clés en kebab-case, un seul fournisseur
  actif par clé. Aucun catalogue séparé n'est créé : le mesh reste le registre
  unique, et `features-search.sh` indexe ces clés, donc chercher `xlsx-export`
  remonte le fournisseur même quand le titre et les `keywords` de la fiche n'en
  parlent pas, y compris pour une fiche `status: done`.
- **Racine canonique par environnement**, project-owned dans
  `.ai/project/utility-roots.json`. Un environnement est un ensemble pouvant
  partager une dépendance sans cycle ni incompatibilité d'exécution ; il possède
  une seule racine. Le fichier n'est pas livré par le template et est préservé
  par Copier (`_skip_if_exists` sur `.ai/project/**`).
- **Contrat commun `.ai/rules/utility-reuse.md`**, chargé depuis `.ai/index.md`
  et donc partagé Claude / Codex : décrire la capacité, chercher dans le mesh
  puis dans le code, écrire la décision réutiliser / étendre / créer dans la
  section Décisions de la fiche. Une panne d'outil de recherche n'autorise pas
  une création aveugle. Relayé dans `.ai/workflows/dev-plan.md` (planification),
  `.ai/review/common.md` (revue) et `.ai/quality/QUALITY_GATE.md` (gate).
- **`check-utility-capabilities.sh`**, appelé par `check-features.sh --no-write`
  en CI et dans les deux quality gates. Contrôle structurel : fournisseur unique
  par clé, environnement déclaré, `type: contract`, `keywords` et `touches`
  présents, un seul environnement par fiche, implémentation existante et
  contenue dans la racine — vérification lexicale **et** physique, globs et
  liens symboliques refusés.

### Modifié

- `feature.schema.json` : propriété `capabilities` optionnelle, tableau de clés
  `environnement/nom` uniques. L'index JSON gagne la clé `capabilities` (valeur
  `[]` par défaut) ; `schema_version` reste `1`, conformément à la politique
  SemVer du contrat d'index (ajout compatible → MINOR sans bump).
- `build-feature-index.sh` assemble désormais l'enveloppe de l'index en passant
  le tableau des fiches sur stdin plutôt qu'en `--argjson`. Le JSON produit est
  identique ; cela lève la limite de longueur de ligne de commande atteinte sous
  Windows sur un mesh volumineux.
- `features-search.sh` normalise `keywords` avant de le concaténer aux
  `capabilities` : une fiche au `keywords` malformé ne casse plus la recherche.

### Corrigé

- `check-features.sh` : le contrôle des capacités est désormais gardé comme la
  détection de cycles (`-f "$cycle_idx"` et `command -v jq`). Sans ces gardes, un
  index absent — cas toléré par construction en mode write, où l'échec du build
  est absorbé par `|| true` — ou un `jq` manquant faisait sortir le script en
  code 1 **sans** émettre `❌ FAIL`, et sans atteindre le contrôle des index
  progressifs. L'échec réel passe maintenant par `ko` puis `❌ FAIL`, comme tous
  les autres chemins d'échec du script.
- `check-utility-capabilities.sh` : les fournisseurs `archived` / `deprecated`
  sont exclus du décompte comme ils l'étaient déjà de la validation. Un dépôt
  dont seules des fiches retirées déclarent des capacités ne réclame plus de
  configuration de racines et n'est plus sur-compté dans le message de sortie.
- `check-utility-capabilities.sh` : deux capacités d'environnements différents
  sur une même fiche sont refusées par un message dédié. Ce cas était déjà
  impossible — chaque `touches` est confronté à la racine de chaque capacité —
  mais échouait sur un message d'emplacement trompeur.

## [1.5.0] — 2026-09-12

> **MINOR.** Ajout rétrocompatible d'une échelle de niveaux de réflexion à côté
> des barreaux de modèle, d'un bornage des sorties de commande et des
> briefings de sous-agents, d'un registre de reprise et d'une classification
> de la preuve, d'un outillage de mesure du coût de contexte promu hors
> scratchpad (`usage-report.sh`, `codex-usage.sh`), et d'un contrôle du
> périmètre committé au pre-commit avec mode rétrospective. Deux correctifs
> refondent la frontière de délégation livrée en v1.4.0 sur des grandeurs
> mesurées plutôt que sur le type de tâche, et fiabilisent la mesure de coût
> Codex sous bash 3.2. Aucune migration de données, de fiches ou d'overlay
> n'est requise ; mise à jour via `copier update`.

### Ajouté

- **Échelle des niveaux de réflexion, à côté des barreaux de modèle**
  (`workflow/agent-behavior`). Une seconde table s'ajoute à l'échelle de coût
  des modèles : Claude `low/medium/high/xhigh/max`, Codex
  `low/medium/high/xhigh/ultra`. Quatre règles la gouvernent : le niveau le
  plus bas qui tient la tâche ; un agent délégué part un cran sous son
  coordinateur et ne dépasse pas `high` sans raison nommée ; `max`/`ultra`
  restent réservés aux cas où la correction compte plus que le coût. Le
  condensé de restitution passe de « au barreau le moins cher qui tient » à
  « au barreau et au niveau les moins chers qui tiennent », propagé à
  l'identique sur les six rendus (Claude et Codex).

- **Bornage des sorties de commande, briefing de sous-agent par pointeurs,
  réutilisation des preuves** (`workflow/subagent-contract`,
  `workflow/evidence-discipline`, invariant Pack A de `.ai/index.md`). Toute
  sortie de commande doit être bornée avant lecture — l'invariant Pack A
  exclut désormais la sortie non bornée, dans la continuité de la hard rule
  « pas de full diffs, pas de `grep -r` ». Le contrat subagent encadre
  symétriquement l'entrée : un briefing privilégie les pointeurs (fichier,
  ligne, commande) à la matière recopiée, et regroupe les missions voisines
  plutôt que de fragmenter en agents séparés. `evidence-discipline` précise
  quand une preuve produite reste valable : un périmètre nommé, invalidé dès
  qu'un chemin couvert change ; au DONE, les checks déterministes de la
  quality gate se rejouent toujours, une preuve d'exécution antérieure reste
  réutilisable si son périmètre est nommé et non invalidé.

- **Outillage de mesure du coût de contexte, promu hors scratchpad**
  (`product/agent-efficacy-benchmark`, `core/aic-surface-canonical`).
  `usage-report.sh` (transcripts Claude) et `codex-usage.sh` (rollouts Codex)
  deviennent des scripts versionnés du dépôt, exposés par `aic.sh
  usage-claude` / `aic.sh usage-codex` sous le niveau `interne` de la surface
  CLI (ils dépendent d'un format de transcript externe, non contractuel).
  Aucun tarif n'est codé en dur : `--prices` prend un TSV fourni par
  l'appelant. Le manifeste de surface canonique (`core/aic-surface-canonical`,
  gardé par `test-surface-manifest.sh`) est mis à jour pour cet ajout additif
  — pas de bump MAJOR, pas de `MIGRATION.md` requis par sa propre politique.
  Ces scripts implémentent l'indicateur de coût de contexte du benchmark
  d'efficacité produit, mais mesurent une session ou un rollout réel donné —
  pas le protocole comparatif avec/sans `ai_context` de `tests/bench/`, qui
  n'est pas livré ici.

- **Pre-commit borné, contrôle du périmètre committé, mode rétrospective**
  (`workflow/git-hooks`, `workflow/aic-pilot`, `workflow/evidence-discipline`).
  Le hook `pre-commit` re-stage désormais la fiche et le worklog des seules
  features couvertes par un fichier déjà stagé dans le commit en cours (au
  lieu de tout ce qui matche `touches:`), et annonce chaque re-stage sur
  stderr. `.ai/scripts/check-commit-perimeter.sh` compare une liste de
  fichiers prévue au périmètre réellement stagé ou committé (sémantique
  `touches:`) ; câblé en étape 6 d'`aic-ship`. `evidence-discipline` gagne une
  gate déterministe rejouée au passage à DONE, avec preuve d'exécution
  réutilisable si le périmètre est nommé. `aic-pilot` reconnaît désormais un
  signal de rétrospective, classé sur une grille à quatre classes, avec
  télémétrie exigée.

- **Registre de reprise et nature de la preuve** (`workflow/evidence-discipline`).
  Un registre de reprise (`<docs_root>/features/<scope>/<id>/checkpoint.md`,
  dix champs) sépare le repère de la preuve ; une classification en quatre
  sources (interface observée / réponse d'API / état persisté / code lu)
  impose qu'une écriture se prouve par au moins deux sources dont l'état
  persisté. `feature-resume` lit le registre de reprise avant le worklog
  quand il existe.

### Corrigé

- **Frontière de délégation : refondée sur la matière absorbée et le coût de
  coordination, plus sur le type de tâche** (`workflow/agent-behavior`). Le
  critère livré en v1.4.0 (« un fichier est écrit », « plusieurs fichiers
  lus ») ignorait les deux grandeurs qui décident du coût réel d'une
  délégation. La sous-section porte désormais trois grandeurs — matière
  absorbée, appels restants, coût de coordination — puis quatre règles de
  décision, dont « regrouper plutôt que fragmenter » ; écrire un fichier ne
  suffit plus à déclencher une délégation. Conservés du lot précédent : la
  vérification avant toute tâche non triviale et le régime de confirmation
  de l'initiative-contract.

- **`codex-usage.sh --group-by-source` : rendu portable bash 3.2**
  (`product/agent-efficacy-benchmark`). Le regroupement par `thread_source`
  reposait sur `declare -A`, absent du bash par défaut de macOS. Remplacé par
  des paires source/fichier et une boucle par source triée ; couvert par un
  test unitaire dédié sur des rollouts synthétiques.

### Tests

- **`workflow/git-hooks` : preuve live du contrôle de périmètre committé.**
  `check-commit-perimeter.sh` exécuté en worktree isolée détecte un fichier
  entré hors des `touches:` déclarés, cas reproduisant l'incident réel ayant
  motivé le script (deux documents d'une autre feature entrés dans un commit
  de migration `ticketing.apps`). La fiche passe de `review` à `done` ;
  l'incohérence `status`/`phase` relevée en clôturant est corrigée dans la
  foulée.

### Migration

- Mettre à jour via `copier update`. Aucune action requise : tous les ajouts
  sont additifs (nouveaux scripts, nouvelles règles de workflow), sans
  changement de contrat public ni de comportement par défaut pour un
  consommateur existant.

## [1.4.0] — 2026-09-11

> **MINOR.** Ajout rétrocompatible d'une frontière de délégation décorrélée des
> questions, d'une échelle de coût des modèles et des annonces de transparence
> au contrat de restitution partagé par tous les agents. Trois correctifs
> fiabilisent la gate de fraîcheur et le cache de fiches. Aucune migration de
> données, de fiches ou d'overlay n'est requise ; mise à jour via `copier
> update`.

### Ajouté

- **Annonces de transparence du contexte et des délégations**
  (`workflow/agent-behavior`). Le contrat de restitution annonce en une ligne
  le contexte chargé (fiche, règle, overlay, workflow) dès sa première lecture
  dans le tour, y compris le cas négatif (« aucune fiche ne couvre ce
  chemin ») ; le contrat d'initiative arbitre et trace tout conflit entre une
  règle et une instruction ; le contrat subagents annonce le nombre d'agents
  délégués, leur rôle et leur write-set avant lancement ; le reminder par tour
  porte une ligne « Transparence » (FR/EN). Condensé de session inchangé.

- **Échelle de coût des modèles et recommandation au barreau le moins cher**
  (`workflow/agent-behavior`). Le contrat de restitution ordonne les modèles
  disponibles (Claude `Sonnet 5 → Opus 5 → Fable 5.1`, Codex `GPT 5.6 Sol → GPT
  6 Astra`, plancher Claude = Sonnet 5) et recommande par défaut le barreau le
  moins cher qui tient la tâche, escalade seulement sur raison nommée. Une
  session ouverte sur un barreau cher se voit proposer une délégation ou une
  redescente explicite plutôt que d'y traiter tout le travail par défaut.

- **Frontière de délégation, décorrélée des questions**
  (`workflow/agent-behavior`). La vérification du barreau de modèle ne dépend
  plus de la présence d'une question : elle se fait avant toute tâche non
  triviale. Rester en session exige trois conditions cumulatives (aucun
  fichier écrit, résultat lisible en une ou deux commandes, aucun arbitrage) ;
  sinon, délégation par défaut au barreau le moins cher qui tient, y compris
  pour l'exploration multi-fichiers même courte.

### Corrigé

- **Modèle conseillé : formule imposée et clause de non-changement restaurées
  dans le condensé** (`workflow/agent-behavior`). La ligne modèle du condensé,
  réécrite par le lot échelle de coût, ne portait plus la formule « Modèle
  conseillé pour la suite : … » ni la clause « ne change jamais le modèle de
  la conversation en cours » — un mainteneur consommateur a vu l'agent traiter
  la recommandation comme un changement du modèle de session après un « go ».
  Les deux éléments sont restaurés ; une règle explicite impose désormais de
  les conserver mot pour mot dans toute condensation future.

- **Gate de fraîcheur : un fichier sans coverer exact ne bloque plus en
  cascade tous les globs qui le matchent** (`quality/doc-freshness`). Un
  fichier revendiqué par plusieurs `touches:` en glob, sans qu'aucune fiche ne
  le couvre en chemin exact, mettait tous les globs concurrents au même rang
  de spécificité maximal — donc tous bloquants d'un coup. Un commit légitime
  touchant deux agrégats partagés pouvait être refusé avec des fiches sans
  rapport listées. Le cas ex-aequo (plusieurs fiches au même rang, aucun
  coverer plus précis) devient un avis non bloquant ; un glob réellement seul
  à son rang reste bloquant.

- **`.gitignore` : témoins `.feature-index.checked` suffixés désormais
  couverts** (`core/feature-index-cache`). L'écriture atomique du témoin de
  cache (mktemp puis renommage) pouvait laisser un fichier suffixé
  aléatoirement sur disque si le process était interrompu entre les deux
  étapes — jamais ignoré par le nom canonique exact. `.ai/.gitignore` (et son
  miroir template) couvre maintenant `.feature-index.checked*`.

## [1.3.3] — 2026-09-08

> **PATCH.** Robustesse du repli lexical documentaire. Sorties JSON, codes retour
> et configuration inchangés ; aucune migration requise, mise à jour via
> `copier update`.

### Corrigé

- **`docs-search.sh` : racines normalisées** (`core/feature-intent-retrieval`).
  Un `docs_root` écrit `./docs/` laissait le corps des fiches fuir dans le second
  étage `other-docs`, donc doublonner les deux étages et remonter des extraits de
  frontmatter, parce que l'exclusion comparait le chemin brut alors que
  l'enregistrement des racines le normalisait. Les deux racines sont normalisées
  une fois (préfixe `./`, slash final, double slash) et servent à l'enregistrement,
  à l'exclusion et à la détection du frontmatter. `docs_root` reste sans validateur
  Copier : la robustesse est portée par le script.
- **Bornes comptées en caractères, pas en octets.** Quand la locale du shell
  n'est pas UTF-8, cas mesuré des hooks d'agents, la troncature coupait un
  caractère accentué en deux et le budget `max_chars` variait selon
  l'environnement. Longueurs et coupes d'extraits passent par `jq`, en points de
  code, indépendamment de la locale.
- **`--help` complet.** L'aide s'arrêtait avant le stage `other-docs` et les
  codes retour ; elle reproduit désormais tout l'en-tête du script.

### Tests

- `tests/unit/test-docs-search.sh` : `docs_root` préfixé `./` sur les deux
  étages, coupe en locale C sur texte accentué, budget global `max_chars`, aide
  complète. Le test étendu échoue sur le script v1.3.2 et passe sur le correctif,
  sous Bash 3.2.

### Migration

- Mettre à jour via `copier update`. Aucune action.

## [1.3.2] — 2026-09-08

> **PATCH.** Fiabilisation des contrôles documentaires sur les longs contenus.
> Aucune migration de données, de fiche ou de configuration n'est requise.

### Corrigé

- Le contrôle de contenu et la détection de placeholders lisent leur flux
  complet. Sous `pipefail`, une fermeture anticipée de `grep -q` pouvait
  produire un code 141, déclarer vide une section renseignée ou ignorer un
  vrai placeholder dans une longue fiche. Le runtime et son miroir template
  appliquent la même correction, sans modifier les exigences documentaires.
- Le test du repli de `docs-search.sh` masque explicitement `yq` et `rg` au
  lieu de supposer leur absence dans un PATH système. Il vérifie aussi le YAML
  inline valide lorsque `yq` est disponible.

### Tests

- Régression sur une longue section valide et sur un placeholder réel suivi
  d'un long contenu ; reproduction du défaut avant correction.

### Migration

- Mettre à jour via `copier update`. Les règles métier, les overlays et la
  confiance accordée aux hooks sont conservés.

## [1.3.1] — 2026-09-08

> **PATCH.** Correction de performance du matcher `touches:` sur les grands
> dépôts. Les sorties, codes retour et politiques `silent`/`warn`/`strict`
> restent inchangés. Aucune migration de données, de fiche, d'overlay ou de
> configuration n'est requise ; mise à jour via `copier update`.

### Corrigé

- **Gate Stop sous son timeout sur un grand mesh**
  (`quality/features-for-path-ranking-and-matcher-correctness`,
  `workflow/stop-turn-doc-gate`). Le gate construisait deux fois l'index puis
  reconvertissait les mêmes globs pour chaque chemin modifié. Il construit
  désormais un seul index, compile une fois un plan de matchers lié à cet index
  et le réutilise dans la fraîcheur et la détection des orphelins. La compilation
  remplit directement les valeurs dans le processus courant afin d'éviter la
  multiplication des processus sous Bash 3.2.
- **Coverage complet sans recompilation par fichier**
  (`quality/targeted-regression-coverage`). Les motifs sont compilés une fois,
  puis évalués par le matcher Bash canonique. Le parcours conserve
  `find -print0`, les tableaux Bash et le flux `jq -r` historique : les noms de
  fichiers contenant un retour à la ligne et les touches contenant une
  tabulation gardent leur comportement.
- **Nettoyage des temporaires de fraîcheur** (`quality/doc-freshness`). Le trap
  de sortie retourne explicitement 0 et ne transforme plus un contrôle réussi
  en échec lorsque Stop fournit déjà l'index et le plan.

### Tests et mesures

- Nouveau test différentiel de 565 cas sous Bash 3.2 : globs valides et
  invalides, chemins vides, antislashs, tabulations, retours à la ligne,
  politiques et codes retour, liaison plan/index, fixture coverage et plan
  unique de 400 motifs. Le test est branché dans `tests/smoke-test.sh`.
- Sur le working tree réel d'un dépôt consommateur de référence, le gate Stop passe de
  `28,27 s` à `7,96 s`. `stdout`, `stderr`, code retour 0 et décision
  `block` sont identiques avant/après ; les bloqueurs documentaires attendus
  restent signalés.
- Sur les sept racines de code du même dépôt, coverage termine en `62,61 s`
  avec `3 397` fichiers scannés, `1 011` couverts et `2 386` orphelins, soit
  les mêmes compteurs que le diagnostic indépendant. Le runtime 1.3.0 avait
  été interrompu après plus de huit minutes.
- Le smoke complet passe en 179,64 s. Les huit profils Copier critiques se
  rendent sans erreur. Un `copier update` depuis v1.3.0 sur une copie jetable
  compare 380 fichiers suivis, ne modifie que les quatre scripts attendus et
  `.copier-answers.yml`, conserve les personnalisations et ne produit aucun
  `.rej`.

### Migration

- Aucune action spécifique après `copier update`. Les overlays de couverture,
  l'`adoption_mode`, les fiches métier et le trust des hooks restent inchangés.

## [1.3.0] — 2026-09-07

> **MINOR.** Ajout rétrocompatible du repli lexical documentaire et de la clé
> optionnelle `context.retrieval.additional_roots`, vide par défaut. Le contrat
> de restitution évolue et deux correctifs fiabilisent la gate et les
> checkpoints de fraîcheur. Aucune migration de données, de fiches ou d'overlay
> n'est requise ; mise à jour via `copier update` (voir `docs/upgrading.md`).

### Ajouté

- **Repli lexical documentaire borné après le Feature Mesh**
  (`core/feature-intent-retrieval`). `docs-search.sh` cherche d'abord dans le
  corps des fiches, puis dans le reste de `docs_root` et les racines explicites
  de `context.retrieval.additional_roots`, y compris cachées. Il retourne des
  extraits avec lignes, les racines parcourues et des états distincts pour
  résultats, vide complet, erreur et recherche partielle/tronquée. Les
  consignes communes, `feature-new`, `document-feature` et les quatre workflows
  `aic-frame` imposent désormais cette séquence avant une lecture de code ou la
  proposition d'une nouvelle fiche. L'overlay projet peut remplacer la liste
  générique sans être scaffoldé ni écrasé par Copier.

### Modifié

- **Réponses adaptées au besoin et questions expliquées une par une**
  (`workflow/agent-behavior`). Le contrat commun privilégie le vocabulaire
  courant, les informations utiles et la réutilisation du contexte. Chaque
  question précise le modèle conseillé ; un accord valide le travail et les
  réglages annoncés pour la délégation. Les workflows Claude/Codex et les
  templates suivent ces règles tout en conservant les rapports de preuve.

### Corrigé

- **Quality gate : les deux `--strict` repo-wide suivent `adoption_mode`, et la
  complétude bloquante porte sur la fiche fermée** (`quality/gate-strict-perimeter`,
  `.ai/workflows/quality-gate.md`). La Phase 1 de la procédure lançait
  `check-feature-docs.sh --strict` et `check-feature-coverage.sh --strict` en dur,
  repo-wide, alors que le gabarit CI place ces deux mêmes `--strict` dans un bloc
  `adoption_mode == 'strict'` et que `.ai/quality/QUALITY_GATE.md` les rattachait
  déjà à ce mode. Un dépôt en `adoption_mode: standard` héritait donc d'un
  `❌ FAIL` de gate produit par l'état documentaire du dépôt, sans lien avec le
  travail de la session : mesures rapportées le 2026-09-02 depuis un dépôt
  consommateur, non ré-exécutées depuis le repo source — 19 fiches bloquantes — 137 sections manquantes, 3 placeholders, dont 18 fiches en
  `status: draft` — quand le mode par défaut rendait `⚠️ PASS, 0 bloquant` sur
  exactement le même ensemble. Le mode strict ne détectait rien de neuf ; il
  promouvait en bloquant ce que le mode par défaut signale déjà.
  Deux corrections appliquées ensemble : les `--strict` repo-wide de la Phase 1
  sont conditionnés sur `adoption_mode`, et la Phase 3 — celle qui reçoit déjà le
  `<scope/id>` de la gate — prend en première étape `check-feature-docs.sh
  --strict <scope/id>`, bloquant dans tous les modes. Le conditionnement seul
  laissait le symptôme entier en `adoption_mode: strict` ; le ciblage seul
  laissait vivre la contradiction avec la CI.
  `check-feature-docs.sh` n'est pas assoupli : il détecte de vrais défauts, qui
  restent bloquants pour la clôture de leur propre fiche, et une fiche
  `status: done` incomplète reste bloquante même en mode par défaut (contrat
  inchangé du script : une fiche close doit être complète). Rien à faire côté
  consommateur au-delà de `copier update` ; un dépôt en `adoption_mode: strict`
  garde son strict repo-wide, inchangé.

- **Checkpoint du témoin de fraîcheur : balayage des résidus abandonnés**
  (`_lib.sh`, `feature_index_is_fresh`). Le mécanisme introduit en 1.1.3 crée un
  `mktemp` à côté du témoin puis le renomme ou le supprime sur chaque branche de
  sortie. Un processus tué entre les deux laisse pourtant le temporaire en place
  indéfiniment : constaté le 2026-09-01 sur un dépôt consommateur, six résidus
  `.ai/.feature-index.checked.XXXXXX` accumulés en une session, tous identiques
  au témoin, polluant `git status` et exposés à un `git add -A` distrait — le
  motif n'étant couvert par aucun `.gitignore`.
  Le chemin de fuite **n'a pas été reproduit** : six exécutions nominales, une
  mutation concurrente du mesh pendant le scan, un `SIGTERM` et sept `SIGKILL`
  échelonnés dans la fenêtre `mktemp`→`mv` n'en ont produit aucun, et toutes les
  branches de sortie de la fonction nettoient bien. Le correctif est donc un
  filet de sécurité, pas la fermeture d'un chemin identifié : avant de créer un
  checkpoint, les résidus d'au moins une heure sont balayés. Un checkpoint vivant
  ne durant que le temps de deux scans, une session concurrente n'est jamais
  touchée. Pas de `trap` : la fonction est appelée depuis des scripts qui ont le
  leur, et un `trap EXIT` posé dans une bibliothèque écraserait celui de
  l'appelant.
  Les projets déjà à jour peuvent ajouter `.ai/.feature-index.checked.*` à leur
  `.gitignore` sans attendre cette version — le témoin lui-même est déjà couvert
  par `.ai/.gitignore`, ses temporaires ne l'étaient pas.

## [1.2.0] — 2026-09-01

> **MINOR.** Additif : deux clauses contractuelles dans les procédures de
> création de fiche, veille mainteneur recentrée. Aucun champ du contrat public
> `.ai/.feature-index.json` ajouté, retiré ou renommé ; aucune action
> consommateur requise au-delà de `copier update`.

### Ajouté

- **Garde-fou de nommage des ids de fiche** (`workflow/feature-id-naming-guard`) :
  l'id nomme le périmètre engagé — jamais un aspect non couvert, une cause
  racine différée ou une piste future — et tout changement d'un élément
  structurant de la proposition (id, scope, périmètre, touches) après une
  validation la fait tomber : re-présentation courte obligatoire avant
  écriture. Clauses portées par `feature-new`, `document-feature`, le template
  de fiche et les quatre copies du workflow `aic-frame` (Claude + Codex,
  runtime + template). Origine : incident réel d'un projet consommateur, où un
  id « corrigé » après le go avait fini par nommer la cause racine
  explicitement exclue du périmètre.

### Modifié

- **Veille recentrée sur l'écosystème agents** (`workflow/ecosystem-usage-watch`) :
  la piste « usages IA et fonctions de l'entreprise » sort du prompt
  `docs/veille/WATCH_PROMPT.md`, recentré sur trois pistes techniques
  (Claude/Anthropic, Codex/OpenAI, standards transverses). Surface mainteneur
  source-only, sans impact sur la charge utile Copier.
- **`native-context-support.tsv` rafraîchi** (runtime + miroir template) : la
  lecture native d'`AGENTS.md` par Claude Code est fermée sans implémentation
  (issue #6235) et la doc memory officielle documente l'import `@AGENTS.md` —
  le shim du template — comme pattern recommandé. Statut `pending` conservé,
  evidence et note mises à jour ; ligne Cursor re-vérifiée.

### Docs

- Premier rapport de veille réel (`docs/veille/reports/VEILLE-2026-09-01.md`) :
  fenêtre 2026-08-25 → 2026-09-01, 4 items retenus / 11 écartés motivés,
  verdict `OPPORTUNITÉ` mineure.

## [1.1.3] — 2026-08-26

> **PATCH.** Aucun champ du contrat public
> `.ai/.feature-index.json` n'est ajouté, retiré ou renommé ; `schema_version`
> reste `"1"`. La sortie JSON de la route de recherche, interne et
> expérimentale, reçoit seulement des champs explicatifs additionnels.

### Corrigé

- **Intentions composées sans cumul entre keywords** : le scorer conserve les
  bonus exacts de v1.1.2 et évalue, pour chaque keyword séparément, une ancre
  `title` ou `id` avec ce keyword. Chaque partie doit apporter une couverture
  distincte et aucun candidat ne contient deux keywords. Les requêtes
  `suppression taux tva déjà utilisé` et `pays suppression bloquée` retrouvent
  leur cible au rang 1 ; `suppression bloquée`, `droit COMP` et `BIL_SPORT`
  restent des correspondances exactes.
- **Confiance minimale explicable** : une requête mono-terme exige un terme ;
  au-delà, la meilleure formulation doit couvrir au moins `ceil(n/2)` termes.
  Les termes significatifs normalisés sont dédupliqués avant ce calcul :
  répéter un mot ne fabrique pas de couverture et `terms` reflète ce nombre
  distinct.
  La sortie JSON détaille `required_matches`, `coverage`, `candidate_sources`,
  `matched_keyword` et `confidence`, ce qui écarte notamment les résultats à
  `1/4` sans casser les recherches à un terme.
- **Reminder équilibré sous la limite globale** : les 20 fiches sans focus sont
  choisies en round-robin déterministe par scope avant regroupement, au lieu de
  trancher l'ordre global au profit du premier scope.
- **Fraîcheur chaude après fichier non canonique** : après comparaison exacte
  d'un manifeste inchangé, le témoin est checkpointé avec des gardes avant et
  pendant le scan. Un worklog ne force donc plus la même liste de chemins à
  être recalculée à chaque recherche, sans affaiblir ajout, suppression,
  renommage, concurrence ou rebuild fail-closed.
  La suppression stable du dossier `features` complet produit un index vide ;
  un changement de présence pendant le scan reste refusé.

### Tests et mesures

- Les non-régressions couvrent keyword exact, composition titre + keyword,
  absence de cumul entre keywords, couverture insuffisante, formulations
  dupliquées, terme répété, quatre scopes sous une limite globale, ajout,
  suppression de fiche ou du root, renommage et échec de rebuild.
- Sur une copie isolée du HEAD de `ticketing.apps` (`122` fiches, `922`
  keywords), le candidat conserve `916/922` occurrences au rang 1 et `922/922`
  dans le top 5 ; les `910/910` keywords uniques sont au rang 1 et les six
  formulations dupliquées expliquent seules les écarts.
- Sept recherches chaudes sur ce corpus donnent une médiane de `0,31 s` en
  v1.1.2 et `0,32 s` sur le candidat (`+0,01 s`). Après ajout d'un worklog dans
  une fixture de 71 fiches, la médiane de 50 gardes passe de `2,27 s` avant
  correctif à `0,22 s` après checkpoint. Commandes, hashes et sorties brutes :
  `.docs/features/core/feature-intent-retrieval.worklog.md`, annexe reproductible
  du candidat v1.1.3.

### Migration

- Après publication du tag et confirmation explicite dans chaque consommateur :
  `copier update --vcs-ref=v1.1.3 --conflict=rej`, puis
  `bash .ai/scripts/build-feature-index.sh --write`, uniquement dans
  `BOB.Cadrage` et `BOBV2`. `ticketing.apps` reste un corpus d'audit en lecture
  seule. La release elle-même n'exécute aucun `copier update`.

## [1.1.2] — 2026-08-25

> **PATCH.** Aucun élément du contrat public gelé en v1.0 n'est ajouté, retiré
> ou renommé. Cette version corrige un faux PASS du provider TFVC et rend les
> erreurs du client explicitement bloquantes.

### Corrigé

- **Provider TFVC fail-closed sur TEE/macOS** : un overlay projet sans section
  `vcs` ne masque plus le provider global, les chemins locaux préfixés par
  `[nom-machine] ` sont acceptés sous Unix et Windows, et l'absence du client ou
  l'échec de `tf status` bloque désormais la freshness, la review et le rapport
  PR avec un diagnostic actionnable au lieu de simuler zéro pending change.

### Tests

- L'E2E TFVC couvre la précédence des configurations, plusieurs pending changes
  exacts, les préfixes machine Unix/Windows, les rejets serveur/non-chemin/hors
  workspace et les erreurs client/status, avec assertion anti-faux-PASS de la
  freshness stricte et propagation fail-closed dans les rapports de delta/PR.

### Migration

- Mise à jour : `copier update --vcs-ref=v1.1.2 --conflict=rej`. Aucune donnée
  ni configuration n'est à migrer. Dans un workspace TFVC, exposer le wrapper
  `tf` dans le `PATH` des hooks — par exemple
  `export PATH="$HOME/.local/bin:$PATH"` — avant de relancer les contrôles ; un
  client absent ou un `tf status` en échec bloque désormais volontairement.

## [1.1.1] — 2026-08-25

> **PATCH.** Aucun champ public de
> `.ai/.feature-index.json` n'est ajouté, retiré ou renommé ; `schema_version`
> reste `"1"`. Les changements corrigent la fraîcheur, le classement et le
> volume du rappel introduits en v1.1.0.

### Corrigé

- **Index intentionnel strictement frais** : le témoin volatil
  `.ai/.feature-index.checked` contient désormais le jeu exact des chemins
  canoniques. Suppression, renommage et ajout antidaté invalident donc le cache.
  La construction compare en plus un snapshot chemins + checksums avant et
  après le scan, recommence jusqu'à trois fois en cas d'édition concurrente et
  ne publie jamais un mélange. Les quatre consommateurs refusent l'ancien index
  si la reconstruction échoue.
- **Classement par meilleure formulation** : id, alias underscore, titre,
  scope et chaque `keyword` sont scorés séparément. Une formulation exacte
  reçoit une priorité déterministe ; les mots répartis entre plusieurs
  formulations ne se cumulent plus artificiellement. Les requêtes métier
  `droit COMP`, `suppression bloquée` et `BIL_SPORT` retrouvent ainsi leur cible
  dans le top 5 sur le corpus de non-régression.
- **Rappel pre-turn global borné** : sans focus explicite, l'inventaire affiche
  au plus 20 fiches, regroupées par scope et sans titres. Un focus conserve le
  détail utile et signale le nombre d'éléments omis avec la commande de
  recherche intentionnelle.

### Tests

- Corpus golden versionné et métriques bloquantes : chaque keyword déclaré est
  exigé dans le top 5, les requêtes paraphrasées ont une cible admissible en
  top 1/top 5, les ambiguïtés sont déclarées et les ex aequo de score suivis.
- Régressions dédiées pour suppression, renommage, ajout antidaté, édition
  concurrente, échec de rebuild et rappel sur 100 fiches actives ; parcours
  smoke étendu au mode global compact et au focus détaillé.

### Migration

- Mise à jour : `copier update --vcs-ref=v1.1.1 --conflict=rej`, puis
  `bash .ai/scripts/build-feature-index.sh --write`. Aucune fiche métier ni
  configuration n'est à migrer ; l'ancien témoin v1.1.0 est reconnu comme
  invalide et reconstruit automatiquement au premier usage. Voir
  `docs/upgrading.md`.

## [1.1.0] — 2026-08-21

> **MINOR.** Le manifeste de surface (`tests/unit/test-surface-manifest.sh`)
> détecte un écart voulu : le défaut `enable_codex_hooks` passe à `true`. Changement
> rétro-compatible à défaut sûr — opt-out conservé, projets existants intacts (réponses
> copier enregistrées), consentement au trust prompt Codex. Rien de retiré ni renommé.

### Nouveau

- **Récupération des fiches par intention** (`core/feature-intent-retrieval`) : `.ai/index.md` annonçait « l'intent ou les paths », mais seul le chemin était outillé. L'index porte désormais `title` et un `keywords:` optionnel ; `features-search.sh` classe id, titre, keywords et scope sur tous les statuts, replie les diacritiques et traite les acronymes de deux caractères comme des mots entiers. Les valeurs `keywords: billet` et `keywords: [123]` sont bloquées par `check-features`, normalisées avec warning par l'indexeur et ignorées défensivement par le consommateur, y compris dans un index déjà corrompu : une fiche fautive ne neutralise plus la recherche globale. Le starter expose `keywords: []` et le checker avertit jusqu'à ce que l'auteur renseigne le vocabulaire métier ou retire explicitement la clé ; la prescription reste aussi dans le reminder et `.ai/index.md`. La route `aic search` reste **interne et expérimentale** jusqu'à une mesure de rappel indépendante sur dépôt consommateur. Ajout de clés rétro-compatible : `schema_version="1"` inchangé. Mesure de release dans le worktree propre : 71/71 fiches avec titre, 2/71 avec `keywords`; surcharge titres de 195 octets pour les fiches visibles et 3811 octets tous statuts (`jq '[.features[] | select(.status == "active" or .status == "draft") | 5 + (.title | utf8bytelength)] | add // 0' .ai/.feature-index.json`, puis même commande sans `select`). Le reminder passe de 760 à 907 octets (`git show d6820de^:.ai/reminder.md | wc -c`, `wc -c .ai/reminder.md`).

- **Contrat de restitution réactivé** (chantier UX, pilot `2026-08-07-retour-ux-restitution`) : le contrat de style, dormant depuis sa démotion hors Pack A (`ea1adac`, 2026-05-04), redevient opérant en trois étages sans regonfler le contexte — (1) condensé canonique ~10 lignes, source unique balisée `AIC-RESTITUTION-CONDENSE` dans `.ai/agent/response-style.md`, rendu au niveau session via un output style Claude (`.claude/output-styles/aic-restitution.md`, `keep-coding-instructions: true`, activé par `outputStyle` dans `.claude/settings.json`) et via un bloc dans `AGENTS.md` (Codex et tous agents) ; (2) ancre anti-dérive d'une ligne dans le reminder par tour (fr/en) ; (3) contrat complet chargé à la clôture par `aic-ship`/`aic-review` (8 surfaces), enrichi d'un volet précision technique et d'un exemple avant/après. Budget mesuré : ancre +146 caractères/tour (`measure-context-size.sh` sur le repo source : statique 560 → 706 caractères, soit ~37–49 tokens ; recoupé par `wc -c` sur `.ai/reminder.md`, 561 → 707), condensé prompt-caché au niveau session.

- **Discipline de preuve — § « Chiffres publiés »** (diagnostic R3) : `evidence-discipline.md` (+ miroir) exige désormais, pour tout chiffre écrit dans un artefact durable, la **fraîcheur** (re-mesure après la dernière édition — une valeur recalculée de tête n'est pas une mesure), le **contexte** (commande exacte et lieu d'exécution : repo source, scaffold rendu, worktree) et la **provenance** (chiffre hérité d'un autre agent re-exécuté, jamais recopié). Rappel de 50 caractères ajouté à la hard rule du reminder (FR + EN) et volet correspondant dans `response-style.md` § Précision technique. Origine : deux agents ont publié le même jour des chiffres faux sans enfreindre la lettre de la règle d'alors (« mesure reproductible » non reproductible côté Codex ; comptage de lignes périmé côté Claude).

- **Injection de fiches dédupliquée par session** (`core/session-injection-dedup`) : le hook `PreToolUse` n'injecte plus plusieurs fois la même fiche dans une session et isole ses marqueurs par projet. Les composants réservés `.` et `..` sont confinés sous des noms sûrs au lieu de pouvoir viser le dossier parent.

- **Veille technique et usages IA structurée** (`workflow/ecosystem-usage-watch`) : un prompt mainteneur audite simultanément les évolutions techniques, les limites du produit, les usages manquants et les nouveaux usages transverses pour les métiers de l'entreprise ; les rapports restent datés et séparés du runtime consommateur.

### Modifié

- **`.codex/` dogfoodé sur le repo source** : depuis le flip `enable_codex_hooks: true`, le rendu minimal produisait `.codex/hooks.json` alors que le repo source ne l'avait pas — écart invisible, `compare_tree` ne couvrant pas `.codex`. Le fichier est désormais versionné au runtime, `check-dogfood-drift` le compare et `dogfood-update` le synchronise ; `check-agent-config` valide donc réellement une config Codex (il annonçait « aucune config Codex à valider »). Effet concret : sur ce repo, Codex reçoit enfin le reminder par tour et le gate Stop que Claude avait déjà.
- **Hooks Codex générés par défaut** : `enable_codex_hooks` passe à `default: true` — `.codex/hooks.json` (reminder par tour + gate Stop) est rendu dès que `codex` est sélectionné, en symétrie avec `.claude/settings.json` pour Claude. Opt-out conservé (`enable_codex_hooks=false`) ; le consentement reste le trust prompt Codex sur la couche projet au premier lancement. **Projets existants non affectés** (copier réutilise les réponses enregistrées) : activer via `copier update` en répondant `true`, ou `copier update --data enable_codex_hooks=true`. Étape smoke `[28d/28]` inversée en conséquence (défaut ⇒ hooks présents et conformes ; opt-out ⇒ absents).
- **`check-shims` : borne d'`AGENTS.md` 15 → 30** pour porter le bloc condensé (`AGENTS.md` : 15 → 27 lignes mesurées), tandis que `CLAUDE.md`, `GEMINI.md` legacy et le shim Copilot restent bornés à 15 lignes. Le check compare aussi mécaniquement le bloc balisé d'`AGENTS.md` et de l'output style Claude à la source unique `.ai/agent/response-style.md` ; `MAX_PACK_A_WORDS` et le guard anti-bloat du Pack A restent inchangés.

### Corrigé

- **Fraîcheur de l'index sans boucle de reconstruction** : un témoin volatil `.ai/.feature-index.checked` mémorise chaque scan réussi quand la projection JSON ne change pas. Le `mtime` du JSON et `generated_at` restent stables, tandis que `pre-turn-reminder`, `resume-features`, `features-for-path` et `features-search` cessent de reconstruire l'index à chaque appel.
- **Reprise sur index réellement à jour** : `resume-features.sh` rafraîchit l'index avant de calculer les buckets et ne réutilise plus silencieusement une projection périmée.
- **Benchmark reproductible sur clone frais** : `docs/benchmarks/runs/.gitkeep` matérialise le parent attendu par la garde de chemin ; `run-bench.sh --self-check` et le smoke démarrent désormais sans préparation locale préalable.
- **Mise à jour Copier des anciens scaffolds** : la procédure répare d'abord les métadonnées absentes, documente `--trust` pour franchir la migration native v0.14, `--defaults` en non-interactif et le vrai comportement de `--conflict=rej`.
- **Support Copilot Code Review clarifié** : `AGENTS.md` est l'entrée native commune ; `.github/copilot-instructions.md` reste un canal optionnel de consignes propres à Copilot, pas un fallback requis pour la review.
- **Réinjection des fiches modifiées sous Linux** : `features-for-path` choisit désormais la syntaxe GNU de `stat` avant le fallback BSD/macOS. Une fiche éditée change réellement de clé de déduplication et son corps est réinjecté dans la session, au lieu de rester remplacé par un rappel court.
- **Publication knowledge sous Bash 5** : les temporaires de `knowledge publish` sont confinés dans des sous-shells et nettoyés à leur sortie. Le dry-run ne récupère plus un `trap RETURN` interne dont la variable locale a disparu.
- **Portabilité de la CI pré-release** : le test d'idempotence de l'index choisit désormais la syntaxe `stat` GNU/Linux avant le fallback BSD/macOS, le test du parseur awk/sed masque explicitement le `yq` préinstallé au lieu de l'inférer depuis un `PATH` réduit, le smoke multi-OS expose dynamiquement le répertoire utilisateur de l'interpréteur Python qui a réellement installé Copier, et son dépôt d'upgrade jetable configure sa propre identité Git locale.

### Tests

- Smoke complet étendu aux recherches par intention, à la déduplication de session, aux quatre consommateurs de fraîcheur de l'index, au benchmark sur clone frais, à l'upgrade Copier legacy et au rendu Copilot.
- Upgrade jetable v0.13.0 → v1.1.0 validé : réparation des métadonnées puis `copier update --trust --defaults --conflict=rej` sans erreur.

### Migration

- Consommateurs ≤ v0.13 sans `.copier-answers.yml` : lancer `aic repair-copier-metadata --apply`, committer le fichier, puis ajouter `--trust` à la première mise à jour ; ajouter `--defaults` en CI. Voir `docs/upgrading.md`.
- Aucun retrait ni renommage du contrat public v1.0. Les projets existants conservent leurs réponses Copier ; les hooks Codex par défaut concernent les nouveaux scaffolds ou une activation explicite pendant l'update.

## [1.0.1] — 2026-08-06

> **PATCH.** Aucune entrée ci-dessous ne touche le contrat public gelé en v1.0 :
> `tests/unit/test-surface-manifest.sh` passe sans mise à jour du snapshot (0 écart
> sur les 8 dimensions), aucune clé `.ai/config.yml` ni route CLI n'est ajoutée. Le
> resserrement de périmètre de la parité skills est un **relâchement d'enforcement**
> — il ne peut pas casser un consommateur qui passait déjà.
>
> Rien à faire pour mettre à jour : `copier update`. Si tu avais contourné le FAIL
> de la parité skills en dupliquant tes skills projet vers `.agents/skills/`, tu peux
> retirer les copies — voir `docs/upgrading.md` § « Tes propres skills Claude ».

### Corrigé

- **Faux positifs de `check-product-links.sh` par fusion des champs vides** : les trois boucles lisaient les lignes jq en TSV via `IFS=$'\t' read`. Le tab étant un caractère blanc d'IFS, `read` fusionne les délimiteurs consécutifs et rogne ceux de tête et de queue : sur une initiative dont les champs produit sont vides, chaque valeur remontait d'un cran et `linked_count` finissait vide, donc `[[ "" -eq 0 ]]` était vrai et l'initiative était signalée `active/<state> sans feature dev liée via product.initiative` alors qu'elle avait des features rattachées (mesuré chez un consommateur : 9, 1 et 42 features liées, les trois signalées — signal indiscernable du bruit). Effet de second ordre corrigé du même coup : remplir un champ décalait le collapsing d'un cran et faisait disparaître les warnings d'un *autre* champ resté vide, donc une baisse du compteur de warnings ne prouvait rien. Le séparateur est désormais `\x1f` (US), qui n'est pas un blanc : chaque champ garde sa position, vide compris. Les deux autres boucles (`key/field/value` et `feature_key/initiative/initiative_status`) étaient latentes — leurs `select` jq garantissaient des champs non vides — et sont durcies pareillement.
- **`check-skills-parity` et `check-shims [5/5]` rendaient `doctor` rouge sur un repo sain** : les deux checks parcouraient l'intégralité de `.claude/skills` et `.agents/skills` en exigeant de chaque dossier un pair sur l'autre arbre (plus un `workflow.md` pour `check-shims`). Un consommateur ayant ses propres skills Claude — 50 dossiers project-owned sans équivalent Codex voulu — sortait `❌ FAIL — 311 divergences` et `doctor` concluait « corriger les shims ». Le périmètre est resserré au **namespace réservé du template (`aic` / `aic-*`)**, qui est ce que le contrat `workflow/intentional-skills` a toujours visé (« skills publics intentionnels Claude/Codex »). Les dossiers project-owned sont comptés et affichés (`N skill(s) project-owned … hors contrat`), jamais bloquants ; la parité reste **strictement bloquante** sur `aic`/`aic-*`. Aucune liste d'exclusion à maintenir, aucune duplication de skills, aucun agent à désélectionner.

### Tests

- `test-check-product-links-empty-fields.sh` — initiative `active` aux champs produit vides **avec** feature dev liée : aucun warning « sans feature dev liée » ; les warnings des champs réellement vides restent émis ; une seconde initiative de forme identique **sans** lien reste signalée avec son `decision_state` réel. Vérifié discriminant (échoue sur le code v1.0.0).
- `test-check-shims-project-owned-skills.sh` — `check-shims` passe sur un repo dont les skills projet ne sont ni pairés ni porteurs de `workflow.md`, et reste bloquant sur un `aic-*` non pairé ou sans `workflow.md`. Vérifié discriminant.
- `test-check-skills-parity.sh` — fixtures renommées dans le namespace `aic-*` (le périmètre du check) et 3 cas ajoutés : project-owned non pairés → PASS avec décompte, project-owned divergents → PASS, `aic-*` non pairé → toujours FAIL (garde-fou anti-désarmement).
- `test-okf-type.sh` recentré sur le contrat v1.0. Il attendait encore `exit 0` sur une fiche sans `type` — la moitié v0.14 du rollout `warn → fail` — et échouait donc depuis le gel. Verdict : c'était le test qui était périmé, pas le gate (desserrer `check-features` aurait retiré un élément gelé, donc MAJOR). Il garde ce que `test-check-features-type-required.sh` ne couvre pas : absence de court-circuit sur deux fiches à défauts distincts dans une même passe, effectivité bout-en-bout du hint de backfill, idempotence et garde-fou enum de `migrate okf-type`. Reliquats de la même bascule corrigés : commentaire de `check-features.sh` (+ miroir) qui annonçait encore « Phase 0 : optionnel + warn » au-dessus du `✗` bloquant (commentaire seul, aucun changement de comportement) et déclaration mesh manquante de `test-check-features-type-required.sh`. **La suite unitaire repasse à 55/55.**

## [1.0.0] — 2026-07-28

> **Gel du contrat public.** Voir `MIGRATION.md` § « v0.14 → v1.0 » pour la
> migration (rien d'obligatoire sauf le champ `type` des fiches, dont le backfill
> est outillé).

### Contrat public gelé (8 éléments)

- Questions Copier (identifiants, types, `multiselect`, choix, défauts, `when`, validateurs) et leurs effets de rendu ; cycle d'update (`_skip_if_exists`, `_migrations` read-only, `.copier-answers.yml`) ; surface CLI classée en 4 niveaux ; schéma fiche (champs requis, 11 enums, 5 patterns) ; enveloppe typée de `.ai/.feature-index.json` ; clés `.ai/config.yml` réellement lues ; modèle de shims ; matrice de capacités et d'enforcement par profil.
- Règle SemVer : retrait/renommage/resserrement d'un élément gelé = MAJOR ; ajout rétro-compatible à défaut sûr = MINOR.

### Nouveau

- `aic init` — parcours guidé post-scaffold (diagnostic, activation idempotente des git hooks, prochaine étape). Successeur du `first-run` retiré en v0.13 sans remplacement.
- Routes `aic onboard` et `aic dev-plan` (orientation vers les skills correspondants) : les 10 intentions ont désormais toutes une route CLI.
- `aic.sh --help` classe chaque route en `stable` / `stable-maintenance` / `deprecated` / `interne`, avec la garantie SemVer de chaque niveau.
- `check-skills-parity.sh` — parité bloquante entre `.claude/skills` et `.agents/skills`.
- `GLOSSARY.md` livré aux consommateurs (Pack A, shim, mesh, touches, freshness, HANDOFF, frame, OKF, dogfood).
- `aic-release.sh` et `check-release-coherence.sh` (source-only) : checklist de release automatisée et cohérence CHANGELOG↔PROJECT_STATE↔`copier.yml`↔`docs/variables.md`.
- Migration Copier native branchée sur le tag v0.14.0 : `copier update` surface le plan `aic migrate plan` en lecture seule, sans jamais écrire.
- `context.show_statuses` et `context.default_focus` de `.ai/config.yml` sont désormais réellement consommées (précédence : env var > config > défaut).

### Changé — breaking documenté

- **`type` requis** dans le frontmatter des fiches (`feature | contract | workflow | reference`). Rollout annoncé `warn → fail` tenu : warning en v0.14, échec en v1.0. Backfill : `aic migrate okf-type --apply`.
- **`agents: gemini` déprécié** : plus aucun artefact généré (`GEMINI.md` retiré du template), mais la valeur reste acceptée dans `choices` — la retirer ferait réinitialiser la réponse `agents` entière au défaut chez un consommateur existant (vérifié). Retrait en v2.
- **`aic frame-bootstrap` / `frame-context` / `knowledge` dépréciés** : fonctionnent, sortent de la surface recommandée, retrait possible en v2. `knowledge` suit l'arrêt de l'initiative (`decision_state: cut`).
- `PROJECT_STATE.md` dégraissé (146 → 91 lignes) ; enum `status` durci de warning à échec.

### Corrigé

- **Fail-open du gate de fraîcheur en TFVC** : `_vcs_normalize_path` collapsait les slashes répétés via une substitution bash qui insérait un backslash littéral. La relativisation échouait, les pending changes remontaient en chemins absolus, aucun `touches:` ne matchait et `check-feature-freshness --staged --strict` **passait au lieu de bloquer**.
- **Parseur `tf status` dépendant de la locale** : seuls les libellés anglais étaient reconnus, donc zéro pending change détecté sur un client traduit (même fail-open). La détection est désormais structurelle, indépendante de la langue.
- `aic.sh repair-copier-metadata` n'infère plus un agent déprécié depuis un shim résiduel.
- Fiche `core/feature-index-cache` réconciliée avec la sortie réelle (enveloppe et non tableau, champ `title` jamais émis, idempotence bornée au fichier écrit) ; politique de bump du `schema_version` énoncée dans les deux sens.
- `RELEASE.md` §2 : syntaxe `--data 'agents=[codex]'` (un multiselect refuse un scalaire).

### Tests

- `test-tfvc-e2e.sh` — scaffold `vcs_provider=tfvc` réel, `tf` simulé, chaîne d'enforcement complète (absence de `.githooks`, `doctor`, `review`, freshness strict bloquant puis passant). C'est ce test qui a révélé le fail-open ci-dessus.
- `test-vcs-provider.sh` étendu : fixtures EN/FR/faux-positifs et cas de normalisation de chemins, chacun vérifié discriminant (le test échoue bien sur le code buggé).
- `test-check-features-type-required.sh`, `test-context-config-keys.sh`, `test-check-skills-parity.sh`, `test-check-features-status-enum-strict.sh`.
- Profil `tfvc` ajouté à la matrice de rendus de `RELEASE.md` §2.

### Migration

- Voir `MIGRATION.md` § « v0.14 → v1.0 » : `type` requis (backfill outillé), `gemini` déprécié (aucune action requise), commandes dépréciées, clés de config devenues actives, et procédure d'update d'un workspace TFVC (`docs/upgrading.md`).

## [0.14.0] — 2026-07-24

> Cockpit de migrations post-Copier, index Markdown progressifs, overlay registre de
> scopes et skill `aic-onboard`, discipline de preuve transverse, hooks Codex natifs
> opt-in, provider VCS configurable, gate Stop de fraîcheur documentaire, et profil
> strict OKF Phase 0 (`core/okf-strict-profile`) : les fiches feature deviennent des
> concepts Open Knowledge Format valides, sans rien perdre du modèle riche.
> **Non-cassant** : `type` optionnel à l'introduction, requis seulement au release d'enforce suivant.
> Élagage des shims Copilot/Cursor commoditisés par `AGENTS.md` — non-cassant, gouverné
> par un kill criterion vérifiable (voir MIGRATION.md § « Shims Copilot / Cursor »).

### Nouveau
- **Cockpit de migrations post-Copier** (`core/migration-orchestrator`) : `aic migrate plan` inventorie sans écrire les migrations project-owned et les étapes humaines ; `aic migrate all` reste une preview, `--apply` prévalide puis applique `okf-type` et `okf-indexes` dans l'ordre avant les checks. Les fichiers `.rej` et collisions d'index bloquent avant mutation, `.copier-answers.yml` absent produit une remédiation, et `aic-onboard` reste séparé. La migration historique `aic migrate` n'entre pas dans le batch afin d'éviter le churn `schema_version` sur les fiches canoniques.
- **Index Markdown progressifs du feature mesh** (`core/feature-mesh-progressive-indexes`) : génération déterministe et versionnable de `<docs_root>/features/index.md` puis `<scope>/index.md`, liens relatifs et marqueur de propriété. Nouvelle commande `aic migrate okf-indexes` (dry-run) / `--apply`, check read-only warn-only en vN et mode `--strict` disponible pour préparer vN+1. Les `index.md` et `log.md` de scope, auparavant interprétés comme fiches par certains scanners, sont désormais des documents réservés et exclus des scanners, migrateurs et hooks ; `*.worklog.md` utilise la même classification centrale. L'index JSON conserve son contrat.
- **Élagage des shims commoditisés par AGENTS.md** (`core/agents-md-shim-canonical` + `core/agents-md-native-collapse-path`) : le registre natif confirme Copilot (coding agent) et Cursor avec evidence officielle. `.github/copilot-instructions.md` passe opt-in (`enable_copilot_shim`, défaut `false` — compat Copilot Chat/review IDE) ; `.cursor/rules/protocol-reminder.mdc` est retiré (seuls les `.mdc` scopés par globs restent) ; `.cursor/` n'est plus créé sans scope back/front. `check-shims.sh` consulte le registre : shim dédié absent accepté seulement si l'agent est `confirmed` (claude `pending` → `CLAUDE.md`/`GEMINI.md` inchangés). Voir MIGRATION.md § « Shims Copilot / Cursor ».
- **Discipline de preuve** (`workflow/evidence-discipline`) : exigence transverse anti-supposition — toute affirmation de fonctionnement est Prouvée (fichier:ligne, commande exécutée, doc officielle, mesure) ou étiquetée Hypothèse / À vérifier ; l'affirmation nue est interdite. Hard rule injectée à chaque tour (reminder FR/EN — Claude, Codex via `enable_codex_hooks`) et portée par `AGENTS.md` (15 lignes préservées) ; contrat canonique `.ai/workflows/evidence-discipline.md` ; règle non négociable câblée dans `aic-review`/`aic-diagnose`/`aic-pilot`/`aic-frame`. Enforcement comportemental + structurel, assumé non mécanisable.
- **Hooks Codex natifs opt-in** (`workflow/codex-hooks-parity`) : nouvelle question `enable_codex_hooks` (défaut `false`, si `codex` sélectionné) — génère `.codex/hooks.json` avec le reminder borné par tour (`pre-turn-reminder.sh --format=text` sur `UserPromptSubmit`) et le gate de fraîcheur fin de turn (`stop-doc-gate.sh` sur `Stop`, protocole `decision:block` identique à Claude, vérifié sur la doc officielle 2026-07-06). Trust de la couche projet `.codex/` demandé au premier lancement ; fallback = git hooks + CI. `check-agent-config.sh` valide strictement les `.codex/*.json` à objet `hooks` (timeout obligatoire, refs scripts). Étape smoke `[28d/28]`. La table « Honnêteté runtime » du README reflète le nouveau statut (injection par tour et gate : « Opt-in » côté Codex ; auto-worklog reste Claude-only).
- **Provider VCS configurable** (`core/vcs-provider-abstraction`) : nouvelle question `vcs_provider` (`git`, `tfvc`, `auto`, `none`) qui conditionne la génération `.githooks/` et alimente `.ai/config.yml`. Git reste le défaut ; TFVC/auto/none exposent les checks de delta en mode best-effort documenté.
- Overlay projet **registre de scopes** : `.ai/project/<scope>/index.md` (un dossier + index privé par app/couche/préoccupation), avec un contrat de forme documenté (`paths`, `meta`, `conventions`, `derived`) et un stamp global `overlay_contract_version`. Le contrat de chargement descend d'un niveau, sur match de path, par pointeur explicite. Voir `core/project-overlay-scope-registry`.
- Skill **`aic-onboard`** (Claude + Codex) : peuple, maintient ou migre l'overlay projet (modes `init`/`sync`/`migrate` auto-détectés) — détecte les scopes inférables, interroge les conventions tribales, scaffolde après confirmation, écrit uniquement sous `.ai/project/**`. Procédure canonique `.ai/workflows/project-overlay-sync.md`. Voir `workflow/project-overlay-onboarding`.
- **Gate Stop de fraîcheur documentaire** (`workflow/stop-turn-doc-gate`) : un hook `Stop` (Claude) bloque la fin de tour si du code couvert par une feature est modifié dans le working tree sans mettre à jour sa fiche/worklog. Nouveau mode `check-feature-freshness.sh --worktree` (présence-based), orchestré par `stop-sequence.sh` (sérialise gate puis archivage). Échappatoire `AIC_DOC_GATE=off` ; garantie stable cross-agent = `commit-msg`/CI ; parité Codex opt-in documentée (`workflow/codex-hooks-parity`).
- Profil strict OKF (Phase 0) : frontmatter — nouveaux champs optionnels `type` (enum `feature|contract|workflow|reference`) et `description`. `check-features.sh` avertit (warn, jamais `exit 1`) quand `type` est absent ou hors enum. `build-feature-index.sh` expose `type` (défaut `feature`, pas de bump `schema_version`). Nouvelle commande `aic migrate okf-type [--apply] [--type=…]` (backfill idempotent, bash pur). `FEATURE_TEMPLATE` : `type: feature` par défaut.
- **Nudge de consolidation à l'édition d'une fiche** (`workflow/feature-consolidation-nudge`) : un hook `PreToolUse` advisory réinterroge la raison d'être d'une fiche éditée et liste ses sœurs (même scope / famille d'id) pour enrayer le sur-découpage au fil de l'eau. Non bloquant, `Stop`-only côté Claude.
- **Garde-fou anti sur-couverture `touches:`** (`quality/touches-breadth-guard`) : `check-touches-breadth.sh` (advisory) signale les fichiers d'infra partagés en `touches:` direct de trop de features (candidats `touches_shared:`) et les globs catch-all top-level, réduisant la « taxe » du gate freshness `--staged`. 1ʳᵉ vague : `tests/smoke-test.sh` reclassé.

### Corrections
- **auto-worklog** (`workflow/auto-worklog`) : le flush `Stop` ne bumpe plus `progress.updated` à chaque tour — fini les « commits qui ne changent qu'une date » sur des dizaines de fiches. `updated:` n'est désormais stampé que sur transition de phase (`auto-progress`) ou édit manuel.
- **build-feature-index** (`core/feature-index-cache`) : tolère une fiche au frontmatter YAML malformé (validation `yq -e` + warn + skip) au lieu de planter et casser en cascade tous les hooks. `check-features` reste le validateur strict.

### Migration
- Après `copier update`, lancer `bash .ai/scripts/aic.sh migrate plan`, puis `bash .ai/scripts/aic.sh migrate all --apply` si le préflight est vert. Le plan n'écrit rien et signale séparément l'overlay `aic-onboard`.
- Index Markdown : `copier update` livre l'outillage sans modifier `<docs_root>/features/**`; lancer `bash .ai/scripts/aic.sh migrate okf-indexes`, puis `--apply` et committer les index. Absence ou périmé = warning en vN ; rollback par `git revert` du commit généré.
- Migration de l'overlay vers le registre de scopes : deux temps (`copier update` apporte le skill + le contrat ; `aic-onboard` migre l'overlay project-owned). Opt-in, non bloquant, non destructif, idempotent. Voir `docs/upgrading.md` → « Overlay projet : registre de scopes ».
- Profil strict OKF : après `copier update`, si `check-features` signale des `type` manquants → `bash .ai/scripts/aic.sh migrate okf-type --apply`, puis commit. Rollback = `git revert` (fiches project-owned).
- Shims agents : `AGENTS.md` devient auto-suffisant sur les hard rules minimales, les shims dérivés sont vérifiés selon `agents` dans `.copier-answers.yml`, et `docs/upgrading.md` documente la marche à suivre pour les `CLAUDE.md` custom et les agents `gemini`/`copilot`.
- Support AGENTS.md natif : `.ai/native-context-support.tsv` + `check-agent-native-context.sh --require-confirmed <agent>` matérialisent le kill criterion avant de rendre un shim agent optionnel.

## [0.13.0] — 2026-06-01

> Release de l'initiative `ai-context-stability-migration` (contrat read-only des
> checks, index contract v2, fallback parser sans yq). **Breaking** d'usage sur la
> surface CLI publique — voir ci-dessous et `MIGRATION.md`.

- Breaking : la surface CLI publique devient `aic.sh frame/status/diagnose/document-feature/review/ship`, alignée avec les skills `aic-*`. Les anciens verbes publics de cadrage, brief, document delta et ship report sont supprimés au lieu d'être conservés en aliases.
- `aic-document-feature` est intégré explicitement à la surface utilisateur canonique, côté Claude et Codex.
- Installation Codex : quand `codex` est sélectionné dans `agents`, le template génère désormais `.agents/skills/` avec les wrappers `aic-*`, `aic-feature-*` et `aic-quality-gate`. Les wrappers restent minces et délèguent aux workflows canoniques `.ai/workflows/*`.
- Contrat read-only des checks : `check-features.sh --no-write` valide le mesh sans écrire l'index ; `doctor`, `quality-gate`, la CI, `check-feature-freshness`, `check-feature-coverage`, `review-delta`, `pr-report` et les rapports product consomment un index temporaire ou un cache existant avec warning.
- `build-feature-index.sh --write` ne réécrit plus `.ai/.feature-index.json` quand le contrat JSON est inchangé hors `generated_at`; l'ordre des features est stable et le cas "aucune feature" produit un index vide valide.
- Tests ajoutés : `test-build-feature-index-contract.sh`, `test-read-only-checks-contract.sh`, `test-product-reports-read-only.sh`.
- Fallback sans `yq` : `build-feature-index.sh` extrait maintenant `product.portfolio.{appetite,confidence,expected_impact,urgency,strategic_fit}` pour préserver le scoring product sur environnements minimalistes.
- Remédiation audit prod : suite de tests fiabilisée (clones `cp -R .` → `rsync --exclude=.git`, fixture `review-delta` rebasée pour éviter une explosion O(fichiers)), couverture CI complète via boucle `for t in tests/unit/*.sh` (5 tests auparavant orphelins), `_min_copier_version: "9.0.0"`, ownership `copier.yml` restreint au scope `core`, récupération des locks d'index orphelins dans `with_index_lock`, et alignement du smoke `[9/28]` sur l'écriture idempotente de l'index.

### Migration
- Dans les CI, hooks custom et scripts de diagnostic existants, remplacer `check-features.sh` par `check-features.sh --no-write` si l'étape ne doit pas modifier le workspace.
- Garder `build-feature-index.sh --write` pour les rebuilds explicites du cache, notamment avant des hooks qui lisent `.ai/.feature-index.json`.

## v0.12.0 — 2026-05-04 « Agent UX, product traceability & robust updates »

### Nouveau
- `ai-context.sh status` — état terminal actionnable : features, delta, hooks, checks principaux, budget reminder et prochaine action minimale.
- `ai-context.sh brief <path>` — contexte juste-à-temps pour Codex/agents non-hookés avant édition d'un fichier ; route vers `features-for-path --with-docs`.
- `ai-context.sh mission "<objectif>"`, `document-delta`, `repair`, `ship-report` — UX CLI intentionnelle pour cadrer une tâche, relier delta↔docs, réparer le mesh sans action destructive et préparer la sortie commit/PR. Compatible Claude/Codex sans gonfler le reminder.
- `.ai/agent/response-style.md` — contrat de clôture de tâche compact/structuré : résultat observable, vérifications, risques, recommandation assumée et prochaine action utile. Chargé via Pack A, pas injecté dans le reminder.
- Product Traceability Loop V1 — nouveau scope `product`, règle `.ai/rules/product.md`, champs frontmatter optionnels `product.*` et `external_refs`, scripts read-only `check-product-links.sh`, `product-status.sh`, `product-portfolio.sh`, `product-review.sh` et routes `ai-context.sh product-*`. Objectif : relier initiatives produit, artefacts externes, features dev, evidence et décision suivante sans roadmap parallèle.
- `ai-context.sh first-run` — parcours guidé de 10 minutes après scaffold : activer hooks, vérifier le projet, cadrer la première tâche, créer la première fiche feature et préparer le premier commit.
- `ai-context.sh repair-copier-metadata` — recrée en dry-run les métadonnées `.copier-answers.yml` quand un projet déjà scaffoldé les a perdues ou n'a jamais versionné `_src_path` / `_commit`. Écriture uniquement avec `--apply`.
- `ai-context.sh template-diff` — rend le template dans `/tmp` et liste les fichiers à ajouter/modifier sans toucher au worktree courant. Utile pour prévisualiser une update quand le projet est dirty ou fortement customisé.
- `features-for-path.sh --with-docs` — mode CLI utilisable par Codex pour afficher les fiches feature concernées par un path et leurs dépendances `depends_on`, avec budget borné.
- Skills intentionnels Claude : `/aic-frame`, `/aic-status`, `/aic-review`, `/aic-ship`. La surface recommandée devient orientée intention (`frame/status/diagnose/review/ship`) au lieu d'exposer les primitives procédurales `aic-feature-*`.
- Les primitives procédurales sont retirées de `.claude/skills/` et déplacées vers `.ai/workflows/` pour rester utilisables par Claude et Codex sans apparaître comme commandes utilisateur.
- `.ai/scripts/review-delta.sh` — rapport review-friendly du delta courant (`--staged` ou `--base/--head`) listant fichiers, features directes, features liées via `touches_shared`, risques détectés et checks recommandés. Exposé via `ai-context.sh review`.
- `touches_shared` — champ frontmatter optionnel pour les surfaces transverses utiles au reporting/review mais non bloquantes pour la fraîcheur documentaire staged. `build-feature-index.sh`, `_lib.sh`, `check-features.sh` et `pr-report.sh` le consomment.
- **Cursor MDC scopés** — `.cursor/rules/back.mdc` et `.cursor/rules/front.mdc` générés conditionnellement (si `cursor` dans agents + scope présent) avec frontmatter `globs:` Cursor (auto-attached aux fichiers du scope). Première parité partielle Claude/Cursor sur l'injection contextuelle : Cursor charge automatiquement les règles du scope quand un fichier matché est édité. Globs par défaut couvrent les conventions courantes ; à customiser selon la structure du projet.
- **AGENTS.md.jinja assumé comme shim lean** — les hard rules restent inline et le détail opérationnel vit dans `.ai/index.md` / README. Les sections longues type setup/testing/PR ne sont pas dupliquées dans le shim.
- `progress.history_max_entries` dans `.ai/config.yml` — profondeur configurable du FIFO `.progress-history.jsonl` (défaut 50). `auto-progress.sh` lit la valeur via `read_config`. Permet aux projets actifs (>50 transitions/semaine) de remonter plus loin via `/aic undo`.
- `doctor.sh` étendu — ajoute checks `python3` (warn, pour `tiktoken` exact dans `measure-context-size`), `.claude/settings.json` hooks attendus (UserPromptSubmit/PreToolUse/PostToolUse/Stop), exécutabilité `.githooks/*`. Diagnostic plus complet sur l'écosystème Claude.
- `.ai/scripts/aic-undo.sh` — script headless qui annule la dernière transition auto-progressée listée dans `.ai/.progress-history.jsonl` : restaure phase + status du frontmatter, append au worklog, rebuild l'index. Mode `--dry-run` par défaut, `--apply` explicite. Le skill conversationnel `/aic undo` peut s'appuyer dessus pour la partie execution. Référé dans le README §Scripts runtime.
- CI : workflow PR principal `.github/workflows/ai-context-check.yml` étend désormais sa matrix à `windows-latest` (best-effort, `continue-on-error: true`). `shellcheck` reste sur Linux/macOS uniquement. Couverture Windows désormais informative sur le runtime utilisateur quotidien (check-shims, check-features, etc.).
- `.ai/.feature-index.json` expose désormais `schema_version: "1"` et `project_id` (rendu depuis `project_name` Copier, fallback `basename(repo_root)`). Premier pas vers la fédération cross-project — le format est maintenant un contrat versionné.
- Helper `read_config` dans `_lib.sh` — lit `.ai/config.yml` via `yq` v4, fallback silencieux si absent. Réutilisable par tous les scripts.
- Helper `is_path_within_repo` dans `_lib.sh` — rejette les motifs `touches:` absolus (`/etc/...`, `C:\...`, UNC `\\srv`, backslash `\Windows`), à traversée (`..`, `foo/../bar`), expansion home (`~/...`), et caractères de contrôle (newline/tab/NUL).
- Tests unitaires `tests/unit/test-path-matches-touch.sh` — couvre 18 cas (exact, dossier, glob `*` / `?` / `[]` / `**`, edge cases, Windows-friendly). Lancé en tête de smoke-test.
- Tests unitaires `tests/unit/test-is-path-within-repo.sh` — 30 cas couvrant safe (relatifs, globs, espaces) et unsafe (absolus Unix, Windows lettre+drive, UNC, backslash, traversées, home, NUL/tab/newline, vide). Lancé en tête de smoke-test.
- CI : `windows-latest` ajouté à la matrix `template-smoke-test.yml` en `continue-on-error: true` (best-effort, non-bloquant). `shellcheck` reste Linux/macOS.
- Smoke-test : étape bonus « big-mesh » qui génère 60 features (30 back + 30 front avec dépendances), vérifie que `pre-turn-reminder` reste sous 30 000 chars, que `AI_CONTEXT_FOCUS=back` réduit la taille, et que `context.max_tokens_warn` déclenche bien le warning stderr.
- Scripts source-only de dogfooding : `.ai/scripts/dogfood-update.sh` rend le template dans `/tmp` puis synchronise le runtime du repo source ; `.ai/scripts/check-dogfood-drift.sh` compare le runtime dogfoodé à un rendu Copier minimal en ignorant les fichiers mainteneur source-only.

### Sécurité
- `check-features.sh` rejette désormais les motifs `touches:` hors repo (chemin absolu Unix/Windows, UNC, backslash, traversée `..`, expansion `~`, caractères de contrôle). Bloquant en CI. Voir [SECURITY.md — Trust model du feature mesh](SECURITY.md).
- `check-features.sh` impose désormais une regex stricte sur `id` et `scope` (`^[a-z0-9][a-z0-9_-]*$`). Ferme un vecteur de path traversal latent : ces deux champs servent à construire les chemins worklog (`auto-worklog-flush.sh`) et les clés `scope/id` (`auto-progress.sh`). Un `id="../foo"` ou `scope` avec espace/slash sont désormais rejetés au check.
- `check-features.sh` applique aussi `is_path_within_repo` aux entrées `depends_on:` (auparavant seulement aux `touches:`). Une référence `depends_on: ../../other-project/scope/id` ne traverse plus silencieusement.

### Changé
- `features-for-path.sh` injecte désormais, côté hook Claude `PreToolUse Write/Edit`, un contexte juste-à-temps borné : fiches directes touchées + `depends_on` récursifs. Le `pre-turn-reminder` reste inchangé, donc le coût par prompt ne gonfle pas.
- UX skills : `aic-feature-*`, `aic-quality-gate` et `aic-project-guardrails` ne sont plus exposés comme skills Claude. Les procédures équivalentes vivent sous `.ai/workflows/`, partagées par Claude et Codex. `/aic-frame` devient le point d'entrée de cadrage avec plan, spécificités métier/technique et validation.
- **Promesse multi-agents tempérée** — README expose le tableau « Capacités runtime par agent » : Claude bénéficie des hooks live complets ; Codex peut activer les hooks natifs opt-in ; les autres agents ont les shims statiques + git hooks. Pas de tableau dupliqué dans `template/AGENTS.md.jinja`, qui reste un shim lean.
- **`adoption_mode=strict` réellement renforcé** — la CI ajoute `doctor.sh --strict` + `check-feature-coverage.sh --strict` quand le mode est `strict`. Plus seulement `.github/workflows/` forcé. Label `copier.yml` corrigé.
- **Label `adoption_mode=strict` réaligné** — le choix `copier.yml` annonce maintenant explicitement les deux gates CI activés (`doctor --strict` + `coverage --strict`) et le `_message_after_copy` avertit que sur projet jeune la CI sera rouge tant que la couverture n'est pas raisonnable. Plus de drift entre label et réalité post-renforcement.
- **`progress.auto_transitions.spec_to_implement` consommé** — `auto-progress.sh` lit maintenant cette clé de `.ai/config.yml`. Repasser à `false` désactive l'auto-progression (vraie option d'opt-out, plus un placeholder).
- **`context.max_tokens_warn` consommé** — `pre-turn-reminder.sh` émet un warning stderr quand le contexte injecté dépasse le seuil configuré. `0` = désactivé.
- `docs/getting-started.md` documente explicitement les plateformes : Linux/macOS ✅, WSL2 ✅, Git Bash ⚠️ best-effort, PowerShell pur ❌.
- `SECURITY.md` ajoute une section « Trust model du feature mesh » : ce qui est validé, ce qui ne l'est pas, recommandations PR.
- **Placeholders `auto_transitions.implement_to_review` / `review_to_done` retirés** — ces clés étaient scaffoldées dans `.ai/config.yml` sans être lues par aucun script (« informatif ») et créaient de la confusion utilisateur (« j'active à `true`, rien ne se passe »). Décision d'honnêteté : on retire jusqu'à ce qu'une vraie heuristique soit définie. Les transitions `implement → review` et `review → done` restent **manuelles** via `/aic` (Claude) ou édition directe du frontmatter. Pas un breaking change : ces clés n'avaient aucun effet runtime.
- `doctor.sh --strict` ne considère plus `.githooks/README.md` comme un hook à rendre exécutable. Le contrôle cible uniquement `commit-msg`, `pre-commit` et `post-checkout`.
- `check-feature-freshness.sh --staged` valide maintenant la fraîcheur documentaire par feature candidate, pas seulement par fichier touché. Un fichier couvert par plusieurs features exige donc une fiche/worklog staged pour chacune.
- `dogfood-update.sh --apply` synchronise le runtime avec suppression des fichiers obsolètes (`rsync --delete`) tout en préservant les caches et scripts source-only explicitement exclus.
- `pr-report.sh` distingue maintenant les features impactées directement (`touches`) et les features liées (`touches_shared`) ; les fichiers uniquement shared ne sont plus signalés comme non couverts.
- Les fiches dogfoodées trop larges migrent leurs surfaces globales (`tests/smoke-test.sh`, CHANGELOG/PROJECT_STATE, etc.) vers `touches_shared` quand elles ne possèdent pas directement le fichier.

### Tests
- Smoke-test étendu — assertions `repair-copier-metadata` et `template-diff` : la réparation propose `_src_path`, et la preview externe annonce explicitement qu'elle ne modifie pas le repo courant.
- Smoke-test étendu — assertion Cursor MDC scopés après `[28b/28]` : avec `agents=cursor + fullstack` seuls les fichiers `.cursor/rules/{back,front}.mdc` sont rendus avec frontmatter `globs:` ; avec `cursor` absent, pas de `.cursor/` ; avec `cursor + minimal` (sans back/front), pas de `.cursor/`.
- Smoke-test étendu — étape `[28b/28]` couvre 4 combinaisons additionnelles `scope_profile × tech_profile` (minimal × generic, backend × dotnet-clean-cqrs, minimal × react-next, custom × generic). Couverture matrice porte à 8/16 (les 4 autres via `fullstack × *`). Vérifie : présence/absence des règles tech-* selon profil, présence/absence des scopes métier selon scope_profile, sanity check-shims.
- Smoke-test étendu — étape `[28c/28]` couvre `copier update v0.11.0 → HEAD` : un fichier user (`MY_CUSTOM.md`) hors périmètre template doit être préservé après update, check-shims doit passer, et le nouveau script `aic-undo.sh` (introduit en R2) doit être propagé. Le canal de diffusion des fixes vers les projets existants est désormais testé en CI.
- Smoke-test étendu — étape `[9b/28]` lance 5 `build-feature-index.sh --write` en parallèle et vérifie que le JSON reste valide + qu'aucun tmp orphelin (`*.feature-index.json.XXXXXX`) ne traîne. Le lock atomique `mkdir`-based dans `_lib.sh:with_index_lock` est désormais régressable.
- Smoke-test étendu — assertion E2E `/aic undo` après l'étape `[18/28]` : invoque `aic-undo.sh --apply`, vérifie que la phase est restaurée à `spec`, que le worklog reçoit une ligne `## <ts> — /aic undo`, que `.progress-history.jsonl` est vidé, et que `--apply` sur history vide est idempotent (« Rien à annuler »). La logique du skill `/aic undo` est désormais testable headless.
- Tests unitaires ajoutés — `test-check-feature-freshness.sh` couvre la régression multi-feature du staged freshness ; `test-dogfood-drift-extra.sh` couvre les fichiers runtime destination-only. Tous deux sont lancés en tête de `tests/smoke-test.sh`.
- Test unitaire ajouté — `test-review-delta-shared.sh` vérifie que `touches_shared` reste visible dans `review-delta.sh` sans bloquer `check-feature-freshness --staged`.

### Migration
- Pour suivre le HEAD GitHub plutôt que le dernier tag publié, utiliser `copier update --vcs-ref=HEAD --conflict=rej`. Les docs d'upgrade et `README_AI_CONTEXT.md` le documentent explicitement pour éviter les downgrades involontaires quand `main` est en avance sur le tag et les marqueurs de conflit inline dans les scripts.
- Si `.copier-answers.yml` manque dans un projet déjà scaffoldé, lancer `bash .ai/scripts/ai-context.sh repair-copier-metadata` puis relire la proposition avant `--apply`.
- Pour évaluer une update sur worktree sale, lancer `bash .ai/scripts/ai-context.sh template-diff`; le rendu temporaire est hors repo et peut être inspecté avec `diff -u`.
- `copier update` propage les changements automatiquement. Les consommateurs qui parsent `feature-index.json` peuvent désormais s'appuyer sur `schema_version` pour détecter les ruptures futures.
- Si tu choisis `adoption_mode=strict` sur un projet existant, la CI peut commencer à échouer (doctor strict + coverage strict). Lance localement avant le commit : `bash .ai/scripts/doctor.sh --strict && bash .ai/scripts/check-feature-coverage.sh --strict`.
- `progress.auto_transitions.implement_to_review` / `review_to_done` retirés du `.ai/config.yml` scaffoldé. Les projets existants qui les avaient peuvent les laisser (ils n'ont jamais eu d'effet) ou les supprimer pour faire propre.
- `progress.history_max_entries` ajouté à `.ai/config.yml` (défaut 50) — un projet existant sans cette clé garde le comportement actuel (50). Pour un mesh très actif, monter à 100-200 prolonge la profondeur d'undo.

## v0.11.0 — 2026-04-28 « Project guardrails & doctor hotfix »

### Nouveau
- Skill `/aic-project-guardrails` (scope `workflow`) — dialogue conversationnel pour cadrer les **non-goals** (hors-scope explicite, ≥1 item obligatoire) et le **glossaire métier** (optionnel) du projet, produit `.ai/guardrails.md`. Idempotent (ré-invocation = mode update). Catalogue passe de 8 à 9 skills, surface utilisateur de 4 à 5 (`/aic`, `/aic-feature-resume`, `/aic-feature-audit`, `/aic-quality-gate`, `/aic-project-guardrails`).
- `.ai/guardrails.md` ajouté à la séquence Pack A dans `template/.ai/index.md.jinja` (chargé en début de session si présent — coût tokens nul à chaque tour, pas d'injection runtime).
- `_message_after_copy` (copier.yml) et `template/README_AI_CONTEXT.md.jinja` mentionnent `/aic-project-guardrails` comme étape recommandée post-scaffold (avant le 1er `feat:`).
- Smoke-test étendu (assertion 9 skills présents + référence `guardrails.md` dans `.ai/index.md`).

### Corrigé
- `doctor.sh` (template) testait la présence des scripts critiques avec `[[ -x ]]` (executable bit) au lieu de `[[ -f ]]` (fichier existant). Faux positifs « missing » sur `check-shims.sh` et `measure-context-size.sh` quand Copier ne préservait pas le bit +x au rendu. Cosmétique (doctor exit 0 par défaut), mais trompeur. Bug pré-existant depuis v0.9, détecté à la sanity check post-tag v0.10.0.

### Pourquoi (project-guardrails)
Les rules (`<scope>.md`) cadrent le « comment travailler » et le feature mesh cadre le « quoi est en cours ». Aucun mécanisme ne capturait *ce que l'agent ne doit PAS proposer* (non-goals) ni le vocabulaire métier précis. Sans non-goals explicites, un agent peut dériver vers des features non souhaitées. Vision/utilisateurs cibles restent intentionnellement délégués au README pour éviter la duplication — ce skill se concentre sur ce qui n'est *jamais* écrit ailleurs.

### Migration
- Aucun breaking depuis v0.10.0. `copier update` ajoute le nouveau skill et rappelle son existence dans le post-copy. Tu peux invoquer `/aic-project-guardrails` quand tu veux pour matérialiser `.ai/guardrails.md` ; sans cette étape, le comportement reste identique à v0.10.0.

## v0.10.0 — 2026-04-28 « Runtime config, diagnostics & agent-agnostic tooling »

> Cette version regroupe les changements accumulés depuis v0.9.0. Voir [`RELEASE.md`](RELEASE.md) pour la checklist appliquée et [`CONTRIBUTING.md`](CONTRIBUTING.md) pour la règle anti-doc-drift désormais documentée.

### Nouveau
- `.ai/config.yml` scaffoldé avec sections `coverage` / `progress` / `context` / `docs_root`. Tableau « Champs actifs » dans `README.md` : `coverage.*` et `progress.stale_after_days` actifs ; `progress.auto_transitions.*`, `context.*` et `docs_root` placeholders pour v0.10+.
- `.ai/schema/feature.schema.json` — contrat frontmatter (status, progress.phase, etc.). Source de vérité des enums lus par `_lib.sh` (`STATUS_ENUM`, `PHASE_ENUM`).
- `.ai/scripts/doctor.sh` — diagnostic non destructif (dépendances, hooks, index, checks). Mode `--strict` opt-in ; en mode par défaut reste informatif (exit 0) pour ne pas casser le smoke-test sur scaffold sain.
- `.ai/scripts/audit-features.sh` — audit agent-agnostique (`discover <scope>`, dry-run par défaut, `--apply` explicite pour créer des fiches draft minimales). MVP : `discover` only, pas de `refresh` ni de mode interactif (voir feature `workflow/feature-audit`). `--help` annonce explicitement le périmètre MVP.
- `.ai/scripts/migrate-features.sh` — normalise les frontmatters legacy (`schema_version`, `status` legacy → enum, `depends_on`/`touches` manquants). Dry-run par défaut, `--apply` explicite.
- `.ai/scripts/pr-report.sh` — rapport d'impact feature depuis un diff git. Options : `--base`, `--head`, `--format=markdown|json`, `--include-docs`. Exclusions par défaut (README/CHANGELOG/.github/.ai/docs/.docs/features) ; warnings enrichis (feature `done` modifiée, fichier multi-couvert, `depends_on` deprecated/archived, feature stale >14j) ; fallback shallow-clone explicite quand `--base` n'est pas atteignable.
- `.ai/scripts/ai-context.sh` — wrapper CLI MVP routant `doctor` / `resume` / `audit` / `migrate` / `pr-report` / `measure` / `check` / `coverage` / `shims` / `index` / `reminder` vers les scripts dédiés. Aucune logique propre, surface stable.
- `_lib.sh` : ajout `is_valid_phase()` (le commentaire d'en-tête le promettait déjà). Suppression du doublon local dans `check-features.sh`.
- `adoption_mode` dans `copier.yml` (`lite`, `standard`, `strict`) pour moduler l'enforcement (hooks/CI) à l'installation. Voir le tableau « Modes d'adoption » dans `README.md` pour la portée exacte de chaque mode.
- Documentation OSS racine du repo source : `CONTRIBUTING.md` (installation dev, sync template/runtime, anti-doc-drift), `SECURITY.md` (politique de logging des hooks, signalement), `RELEASE.md` (checklist tag).

### Changé
- `check-features.sh` exige maintenant `depends_on` et `touches` comme clés frontmatter obligatoires (`[]` accepté, omission rejetée). Aligne la validation Bash sur `feature.schema.json` (Option A). Concerne le template **et** le runtime dogfoodé.
- `audit-features.sh` : refactor des boucles `for f in ${arr[@]+"${arr[@]}"}` (sujettes à word-splitting) vers `if [[ ${#arr[@]} -gt 0 ]]; then for f in "${arr[@]}"; fi`. Préserve la sécurité `set -u` Bash 3.2 ET la fidélité aux chemins avec espaces.
- Workflow `.github/workflows/template-smoke-test.yml` étendu en matrix `ubuntu-latest` + `macos-latest` (au lieu d'Ubuntu seul). Install copier cross-platform (PEP 668 / `--break-system-packages` côté macOS). Déclencheurs étendus à `.ai/scripts/**` et `.ai/schema/**` pour rattraper les changements dogfoodés. Ajout `workflow_dispatch`.
- Centralisation du matching `touches:` dans `_lib.sh` (`path_matches_touch` + `features_matching_path`) et adoption par `features-for-path`, `auto-worklog-log`, `check-feature-coverage` et le hook git `pre-commit`.
- Les scripts runtime utilisent maintenant `AI_CONTEXT_DOCS_ROOT` / `AI_CONTEXT_FEATURES_DIR` depuis `_lib.sh`, ce qui rend `docs_root=docs` fonctionnel au-delà des fichiers scaffoldés.
- Ajout de `tech_profile` pour générer des règles stack optionnelles : `.NET Clean Architecture + CQRS`, `React/Next`, ou contrat fullstack `.NET + React`.
- Documentation synchronisée : nombre d'étapes du smoke-test, défaut `enable_ci_guard`, description des hooks runtime.
- Synchronisation docs/runtime sur l'UX skills et l'auto-progression : distinction commandes exposées (`/aic`, `/aic undo`, `/aic-feature-resume`, `/aic-feature-audit`, `/aic-quality-gate`) vs skills internes (`new/update/handoff/done`) ; clarification explicite que l'auto-progression couvre uniquement `spec → implement`.
- Correction du chemin d'index dans le workflow `aic-feature-audit` (`.ai/.feature-index.json`).
- `PROJECT_STATE.md` mis à jour : roadmap restructurée (P1 stabilisation v0.10, P2 confort UX, P3 extensions) ; ajout d'une règle anti-doc-drift listant les fichiers à revoir à chaque changement.
- Smoke-test ajusté pour vérifier les 8 skills présents (`aic`, `aic-feature-audit` inclus).
- `resume-features.sh` lit désormais `progress.stale_after_days` depuis `.ai/config.yml` (fallback 14 jours) pour calculer le bucket STALE.
- `check-feature-coverage.sh` lit `coverage.roots` / `coverage.extensions` / `coverage.exclude_dirs` depuis `.ai/config.yml` (fallback defaults intégrés).
- Workflows CI durcis : pin `yq` en `v4.44.3` (plus de `latest`) et ajout `shellcheck .ai/scripts/*.sh`.
- Workflow check étendu en matrix `ubuntu-latest` + `macos-latest` avec install cross-platform de `jq`/`shellcheck` et `yq` pin.
- Compatibilité Bash 3.2 améliorée dans les scripts générés : `pr-report.sh` n'utilise plus `mapfile` ni `declare -A`, et `check-feature-coverage.sh` charge la config sans `mapfile`.
- CI : `shellcheck` passe en mode `-S error` dans les workflows check/smoke pour échouer sur les erreurs critiques sans bloquer sur warnings non bloquants.
- Modes d'adoption clarifiés : la documentation `README.md` + `_message_after_copy` du `copier.yml` distinguent maintenant explicitement les git hooks (`.githooks/`) des hooks Claude (`.claude/settings.json`). En `lite + claude`, les hooks Claude restent disponibles mais optionnels (à activer dans `/hooks`) ; le message ne suggère plus que `/hooks` est inutile.

### Corrigé
- Fix Copier : `_message_after_copy` dans `copier.yml` n'utilise plus de blocs Jinja `{% if %}` non quotés (YAML invalide), remplacés par des expressions inline compatibles parsing.
- Fix Copier/CI template : échappement des expressions GitHub Actions `${{ matrix.os }}` / `${{ runner.os }}` dans `template/.github/workflows/ai-context-check.yml.jinja` pour éviter l'erreur Jinja `matrix is undefined` au rendu.
- Fix Copier/template scripts : échappement des expansions Bash `${#...}` dans les templates `.jinja` pour éviter l'erreur Jinja `Missing end of comment tag` pendant `copier copy`.
- Doctor : l'absence de repo git dans un scaffold frais devient un warning non bloquant (au lieu d'une erreur), avec skip explicite du check hooks hors repo.
- Audit discover : prise en compte des fichiers non trackés (`git ls-files --cached --others --exclude-standard`) et suppression de dépendances Bash 4 (`mapfile`, `declare -A`) dans le template script.

### Tests
- Smoke-test étendu à **28 étapes** avec assertions ciblées sur le matching exact/dossier/glob/`/**`, `docs_root=docs` et les rendus conditionnels `tech_profile`.
- `tests/smoke-test.sh` valide désormais un override simple de `coverage.*` via `.ai/config.yml` (sans casser le comportement par défaut).
- `tests/smoke-test.sh` valide aussi l'override `progress.stale_after_days` via `.ai/config.yml` dans `resume-features.sh`.
- `tests/smoke-test.sh` vérifie que `pr-report.sh` généré reste compatible Bash 3.2 (absence de `mapfile`).
- `tests/smoke-test.sh` valide les rendus `adoption_mode=lite` (`.githooks` et `.github/workflows/` exclus) et `adoption_mode=strict + enable_ci_guard=false` (workflows conservés).
- `tests/smoke-test.sh` valide que `check-features.sh` exige `depends_on` et `touches` (acceptent `[]`).
- `tests/smoke-test.sh` valide `audit-features.sh --help` (annonce périmètre MVP) et la robustesse aux chemins avec espaces (`src/with space/file.ts` orphelin détecté).
- `tests/smoke-test.sh` valide `pr-report.sh --format=json` (sortie JSON parseable via `jq`), exclusion par défaut d'un README modifié, et `--include-docs` qui lève l'exclusion.
- `tests/smoke-test.sh` valide le wrapper `ai-context.sh` (`--help` liste les commandes, alias `shims` route vers `check-shims`, commande inconnue rejetée).

### Migration
- Aucun breaking depuis v0.9.0. `copier update` re-applique les nouveaux fichiers (`.ai/config.yml`, `.ai/schema/feature.schema.json`, `.ai/scripts/{doctor,audit-features,migrate-features,pr-report}.sh`) sans toucher au mesh feature existant.
- Si tu utilisais `AI_CONTEXT_DOCS_ROOT` à la main, rien à changer : ce comportement est conservé. Le champ `docs_root` dans `.ai/config.yml` est aujourd'hui informatif (placeholder), pas une nouvelle source de vérité.

## v0.9.0 — 2026-04-24

Graph-aware injection : scale le reminder aux mesh >100 features.

### Nouveau
- **`AI_CONTEXT_FOCUS=<scope>`** (et `--focus=<scope>` en CLI) : `pre-turn-reminder.sh` restreint l'inventaire au scope demandé + ses voisins **1-hop** (features dont on dépend ou qui dépendent de nous, tous scopes confondus). Les reverse deps sont pareillement filtrées (sources dans le focus uniquement). Gain typique : ~5× moins de tokens sur mesh matures.
- **Header focus explicite** : `── Features actives (focus=back, +3 voisin(s) 1-hop) ──` pour rendre le filtre visible et éviter la surprise.
- **Fallback safe** : focus sur un scope inexistant → warn stderr + fallback inventaire complet (jamais de vide silencieux).

### Changé
- Parsing d'arguments refactoré : `pre-turn-reminder.sh` accepte désormais `--format=X` et `--focus=Y` dans n'importe quel ordre.
- `tests/smoke-test.sh` utilise `copier copy --vcs-ref=HEAD` pour tester le working tree plutôt que le dernier tag (bug rencontré : copier utilisait v0.8.0 au lieu de HEAD).

### Tests
- Smoke-test étendu à **24 étapes** : #23 vérifie focus=back inclut back/api + front/ui (1-hop) mais exclut architecture/unrelated ; env var équivalente ; fallback sur focus inconnu.

### Docs
- README : colonne env var + variable `AI_CONTEXT_FOCUS`.
- MIGRATION : mention comme optimisation pour projets à grand mesh.
- copier.yml `_message_after_copy` : `AI_CONTEXT_FOCUS` ajouté à la liste des env vars utiles.

### Philosophie
v0.6 a réduit le bruit par filtrage status. v0.9 réduit le bruit par **topologie** : un scope ne « voit » que ses voisins immédiats, pas le mesh entier. Le graphe de dépendances devient un outil de sélection, pas juste de validation.

### Breaking
- Aucun. Sans `AI_CONTEXT_FOCUS`, le comportement est strictement identique à v0.8.

## v0.8.0 — 2026-04-23

Cohérence du mesh + i18n reminder.

### Nouveau
- **`check-features.sh` — warn deprecated/archived** : si une feature `active` ou `draft` a une entrée `depends_on` pointant vers une feature `deprecated` ou `archived`, un warn explicite s'affiche (non bloquant). Signal de dette : migrer la dépendance avant que la cible soit archivée.
- **Reminder i18n** : `.ai/reminder.md` est généré en anglais si `commit_language=en`, en français sinon. La version EN miroir la version FR, avec "Conventional Commits (en)" dans la règle DoD.

### Tests
- Smoke-test étendu à **23 étapes** :
  - #21 warn deprecated visible quand une feature active dépend d'une deprecated.
  - #22 `copier copy --data commit_language=en` produit un reminder 100% anglais (pas de résidu FR).

### Philosophie
v0.8 ferme deux angles morts : (a) la dette silencieuse cross-status (une feature active qui s'appuie sur du deprecated sans alerte), (b) la règle projet "Conventional Commits en anglais" qui restait contredite par un reminder francophone. Les deux changements sont additifs — pas de breaking.

### Breaking
- Aucun. Les projets existants en FR gardent leur reminder. Les projets en EN bénéficient de la localisation sans action.

## v0.7.2 — 2026-04-23

Durcissement post-audit : corruption silencieuse fermée, docs synchronisées.

### Corrigé
- **`auto-worklog-log.sh`** — JSON échappé via `jq -nc --arg` au lieu de `printf`. Les chemins contenant quotes/backslashes/unicode ne corrompent plus le JSONL (bug silencieux : le flush ignorait les lignes mal formées sans erreur).

### Nouveau
- **Détection de cycles `depends_on`** — `check-features.sh` exécute un DFS en jq sur l'index après rebuild. Un cycle `A → B → A` fait échouer le check avec message explicite (`cycle détecté : scope/A → scope/B → scope/A`). Évitait auparavant un crash silencieux de `group_by` au rebuild suivant.

### Tests
- Smoke-test étendu à **21 étapes** :
  - #19 `check-feature-coverage.sh --strict` exit 1 quand orphelins présents.
  - #20 cycle `A→B→A` dans `depends_on` rejeté par `check-features.sh`.
  - #21 touches morte (renumérotée).

### Docs
- `PROJECT_STATE.md` rafraîchi (était stale à v0.3.0) — pointe vers CHANGELOG pour l'historique, conserve uniquement l'état courant + roadmap.
- `MIGRATION.md` — section **4.4** ajoutée pour les hooks Claude `PostToolUse` + `Stop` (auto-worklog v0.7.1). Rappel : les deux doivent être activés ensemble.

### Breaking
- Aucun. Les projets avec des cycles latents dans `depends_on` verront `check-features.sh` échouer — c'est le comportement souhaité, résoudre en cassant le cycle.

## v0.7.1 — 2026-04-23

Auto-logging des éditions → worklog sans intervention manuelle.

### Nouveau
- `auto-worklog-log.sh` (hook **PostToolUse** Write/Edit/MultiEdit) — résout le fichier édité vers les features impactées via l'index, append une ligne JSONL à `.ai/.session-edits.log`. Silencieux, best-effort, ne bloque jamais un Write.
- `auto-worklog-flush.sh` (hook **Stop**, fin de tour Claude) — groupe le log par feature, append **une** entrée par feature affectée au worklog (`Fichiers modifiés : ...`), bumpe `progress.updated` à la date du jour, rebuild l'index, clear le log.
- `.ai/.session-edits.log` ajouté au `.gitignore` du template.

### Changé
- `/aic-feature-update` redéfini : ne sert plus qu'aux **changements d'intent** (phase, blockers, resume_hint, step). Le log routinier "j'ai modifié tel fichier" est désormais automatique.
- README + skill description mis à jour pour refléter la séparation auto / intent.

### Tests
- Smoke-test étendu à 19 étapes : +assertion auto-worklog (log PostToolUse, flush Stop, worklog créé, `updated` bumpé à today).

### Philosophie
v0.7 a ouvert la continuité entre sessions via `progress:` manuel. **v0.7.1 retire la friction** : le log factuel est invisible, l'utilisateur n'intervient que pour les décisions qui requièrent du jugement. Les hooks deviennent le système nerveux autonome du feature mesh.

### Breaking
- Aucun. Le nouveau hook Stop est no-op si le log est vide. Les features sans bloc `progress:` ne sont pas touchées.

## v0.7.0 — 2026-04-23

Reprise entre sessions + skills `/aic-*` pour encadrer les travaux récurrents.

### Nouveau
- **Frontmatter feature étendu** avec bloc `progress:` optionnel (`phase`, `step`, `blockers`, `resume_hint`, `updated`). Permet de sauvegarder l'état d'avancement et reprendre sans ambiguïté entre sessions.
- **Worklog append-only par feature** : `<id>.worklog.md` à côté de la feature, créé par `/aic-feature-new`, enrichi à chaque `/aic-feature-update`. Exclu de l'index et de check-features.
- `.ai/scripts/resume-features.sh` — scanne l'index, groupe en 4 buckets : **EN COURS** (phase définie, pas de blocker), **BLOQUÉES** (blockers non vide), **STALE** (>14j sans update), **À FAIRE** (progress non initialisé). Mode `--format=json` pour automation, `--scope=<X>` pour filtrage.
- **6 skills `/aic-*`** dans `template/.claude/skills/` — structure `SKILL.md` (frontmatter minimal) + `workflow.md` (phases détaillées) inspirée des skills bobv3 :
  - `/aic-feature-new` — crée fiche + worklog init, valide avant de rendre la main
  - `/aic-feature-resume` — charge le contexte d'une feature interrompue, demande confirmation
  - `/aic-feature-update` — sauve `progress.*` + append worklog (append-only, jamais destructif)
  - `/aic-feature-handoff` — bloc HANDOFF inter-scope formalisé (what delivered / next needs / blockers / status)
  - `/aic-quality-gate` — rapport go/no-go factuel (check-shims + features + coverage + context-size + progress)
  - `/aic-feature-done` — validations evidence, scellage worklog, commit Conventional suggéré

### Changé
- `build-feature-index.sh` extrait désormais `progress.*` du frontmatter (yq v4 ou fallback awk pour `blockers`).
- `build-feature-index.sh` et `check-features.sh` ignorent les fichiers `*.worklog.md` (pattern `find ! -name '*.worklog.md'`).
- `FEATURE_TEMPLATE.md` documente le bloc `progress:` optionnel et la convention worklog.

### Tests
- Smoke-test étendu à 18 étapes : +progress parsé dans l'index, +resume-features buckets (text + json), +skills `aic-*` présents avec frontmatter valide.

### Philosophie
v0.5 = fiabilité, v0.6 = coût maîtrisé, **v0.7 = continuité**. Le travail n'est plus perdu entre sessions. Les skills encadrent les gestes récurrents (create/resume/update/handoff/done) avec une structure identique partout, exécutée dans un ordre stable. Le contexte de reprise est dans l'index (machine-readable) ET dans le worklog (narrative).

### Breaking
- Aucun. Les features existantes sans bloc `progress:` tombent dans le bucket "À FAIRE" de `resume-features.sh`, comportement non bloquant.

## v0.6.0 — 2026-04-23

Optimisation du coût tokens : filtrage par status + observabilité + reminder compressé.

### Nouveau
- `.ai/scripts/measure-context-size.sh` — mesure la taille du contexte injecté par les hooks, avec breakdown (static / inventory / reverse_deps / path matches). Estimation fourchette `chars/4..chars/3`, comptage exact via `tiktoken` si installé.
- `_lib.sh` : helper `visible_statuses_jq` — renvoie la liste JSON des status visibles dans le reminder.

### Changé
- **`pre-turn-reminder.sh` filtre par status** — par défaut n'affiche que `status ∈ {active, draft, ?}`. Les features `done/deprecated/archived` sont masquées avec hint explicite (`N masquée(s)`). Gain typique : 40-60% de tokens sur projets matures.
- **Reverse deps filtrées et alertées** — ne liste que les paires où source ET dépendants sont visibles. Si une feature a **>20 dépendants actifs**, affiche un warning `⚠️` au lieu de la liste (signal de découpage).
- **Override global** : `AI_CONTEXT_SHOW_ALL_STATUS=1` rétablit le comportement v0.5 (tout visible).

### Breaking-ish
- Si tu as des features en `status: done` référencées comme source de vérité → elles n'apparaissent plus dans le reminder. Utilise `AI_CONTEXT_SHOW_ALL_STATUS=1` dans ton env Claude Code, ou repasse la feature en `active` si elle est toujours canonique.

### Changé (suite)
- **`.ai/reminder.md` compressé** — passé de ~14 lignes (1018 chars) à 6 lignes (~450 chars). Seules les hard rules non-négociables restent ; les détails de séquence vivent dans `.ai/index.md` (chargé à la demande). Gain : ~55% sur chaque prompt.

### Tests
- Smoke-test étendu à 15 étapes : +filtrage status (default + override), +measure-context-size.

### Philosophie
v0.5 = fiabilité. **v0.6 = coût maîtrisé sans sacrifier la fiabilité**. Le signal utile (features actives + leurs dépendances directes) reste toujours injecté ; le bruit (historique archivé) devient on-demand. L'utilisateur décide via env var du trade-off exhaustivité vs coût.

## v0.5.0 — 2026-04-23

Durcissement fiabilité : dépendances vérifiées, parsing robuste, observabilité, détection de dérive.

### Nouveau
- `.ai/scripts/_lib.sh` — helpers partagés : `require_cmd` (die si binaire manquant), `log_debug` (stderr si `AI_CONTEXT_DEBUG=1`), `enable_globstar`, `with_index_lock` (lock atomique via `mkdir`, portable macOS/Linux), `is_valid_status` / `STATUS_ENUM`.
- `.ai/scripts/check-feature-coverage.sh` — détecte le **code orphelin** (fichier sous `src/`, `app/`, `lib/` non couvert par aucun `touches:` de feature). Mode `--warn` (défaut) ou `--strict` (exit 1).
- `.githooks/post-checkout` — rebuild automatique de `.ai/.feature-index.json` au switch de branche (évite l'index stale avec features différentes).

### Changé
- **Dépendances vérifiées** — tous les scripts utilisant `jq` échouent proprement avec message lisible si absent (plus de silent failures).
- **Filenames avec espaces** — toutes les boucles utilisent `find -print0` + `read -r -d ''` (plus de `for f in glob`).
- **Lock sur l'index** — `build-feature-index.sh --write` sérialise les rebuilds concurrents (plus de JSON corrompu).
- **Status enum** — `{draft, active, done, deprecated, archived}` validé : warn stderr si hors enum.
- **Globstar** — `shopt -s globstar` activé pour supporter `**` dans `touches:` (bash ≥4 ; fallback propre sur bash 3.2).
- **Debug** — `AI_CONTEXT_DEBUG=1` active les logs détaillés sur `pre-turn-reminder`, `features-for-path`, `build-feature-index`.
- **Dépendances inverses** — `pre-turn-reminder` liste "X ← Y, Z" : si tu modifies X, les features qui en dépendent sont rappelées.
- **Smoke-test portable** — remplacement de `stat -f/-c` par `touch -r` + `-nt` (marche sur macOS et Linux).
- **CI guard activé par défaut** (`enable_ci_guard: true`) — le workflow inclut désormais `check-features` en plus de `check-shims` et `check-ai-references`, et installe `jq` + `yq` v4.
- **`check-features.sh`** — refactorisé : sourced `_lib.sh`, `find -print0`, warn sur status hors enum, erreurs vers stderr.
- **`check-commit-features.sh`** — `require_cmd jq` différé au mode stdin (pas requis pour git hook).

### Tests
- Smoke-test étendu à 13 étapes : +reverse deps, +status enum warn, +coverage script.

### Philosophie
v0.3 = exploitation du maillage. v0.4 = perf. **v0.5 = fiabilité** : les modes d'échec silencieux sont fermés, le parsing est robuste, la dérive (orphelins, index stale sur branche) est détectée.

## v0.4.0 — 2026-04-23

Perf + robustesse du parsing YAML sur le chemin chaud des hooks.

### Nouveau
- `.ai/scripts/build-feature-index.sh` — compile le maillage features en JSON (`.ai/.feature-index.json`). Parse le frontmatter avec `yq` v4 si présent, sinon fallback awk/sed (zéro dépendance nouvelle). Écriture atomique via `mktemp + mv` (`--write`).
- `.ai/.gitignore` — le cache `.feature-index.json` n'est pas versionné.

### Changé
- `.ai/scripts/features-for-path.sh` — lit l'index JSON au lieu de re-parser les `.md` à chaque hook `PreToolUse` Write. Hot path O(N awk) → O(1) lookup jq. Rebuild auto si index manquant ou si un `.md` est plus récent (find -newer).
- `.ai/scripts/pre-turn-reminder.sh` — même refacto pour l'inventaire scope/status injecté à chaque tour (UserPromptSubmit).
- `.ai/scripts/check-features.sh` — rafraîchit l'index à la fin d'un run réussi (source de vérité).
- `tests/smoke-test.sh` — 2 nouvelles assertions : (1) l'index est créé et contient la feature de test, (2) rebuild sur mtime.

### Philosophie
Le feature mesh n'est plus pénalisé par sa taille. À 500+ features, les hooks restent sous 3 s — le coût du scan est amorti par le cache, pas payé à chaque tour.

## v0.3.0 — 2026-04-23

Garantie d'exploitation du maillage feature (pas seulement de création).

### Nouveau
- `.ai/scripts/features-for-path.sh` — lit le `touches:` des features et retourne celles qui concernent un path donné. Mode CLI + mode hook Claude (stdin JSON).
- Hook Claude `PreToolUse` sur `Write|Edit|MultiEdit` → appelle `features-for-path.sh`, injecte en `additionalContext` les features concernées avant toute écriture.
- `pre-turn-reminder.sh` enrichi — liste dynamique des features actives par scope (avec statut) injectée à chaque tour.

### Changé
- `check-features.sh` — valide désormais que chaque entrée `touches:` résout un chemin réel (fichier, dossier, ou glob). Une référence morte fait échouer le check.
- `check-commit-features.sh` — accepte maintenant du JSON Claude sur stdin (extraction robuste du message depuis `-m "..."`, `-m '...'`, ou heredoc `cat <<'EOF'`). Fix d'un bug v0.2.0 où le hook Claude consommait stdin deux fois avec `jq`.
- `.claude/settings.json` — hook Bash simplifié (délégué à `check-commit-features.sh` au lieu d'un inline `jq`).
- `.ai/index.md` et `.ai/reminder.md` — suppression de la wiggle room : "lister `features/<scope>/`" devient obligatoire à chaque tour (plus de "si applicable").

### Philosophie
v0.2 garantissait la **création** du maillage (hooks bloquants). v0.3 garantit son **exploitation** (context dynamique injecté à chaque tour + avant chaque écriture).

## v0.2.0 — 2026-04-23

Feature mesh enforcement — systématique, organisé par scope, cross-refs imposées.

### Nouveau
- `{{ docs_root }}/FEATURE_TEMPLATE.md` — squelette feature (frontmatter `id/scope/title/status/depends_on/touches`).
- `{{ docs_root }}/features/<scope>/` — organisation par scope métier (back, front, architecture, security).
- `.ai/scripts/check-features.sh` — validation du maillage (frontmatter présent, scope == dossier parent, `depends_on` résout).
- `.ai/scripts/check-commit-features.sh` — validation Conventional Commits + blocage `feat:` sans fichier `features/` touché.
- `.githooks/commit-msg` — délégation du check commit-msg (active via `git config core.hooksPath .githooks`).
- Hook Claude `PreToolUse` sur `Bash(git commit*)` — même check sous Claude Code avant l'exécution.

### Changé
- `.ai/quality/QUALITY_GATE.md` — suppression de l'option "C — Skip" (remplacée par Conventional Commits). Ajout des sections **Feature mesh** et **Commits** bloquantes.
- `.ai/rules/{back,front,architecture,security}.md` — obligation feature systématique documentée.
- `.ai/index.md` — table scope avec colonne Features, section Feature mesh, runtime enforcement étendu.
- `README_AI_CONTEXT.md` — étape d'activation des git hooks.

### Philosophie
Pas de dérogation par "taille de projet". Un maillage complet = agents plus puissants. Aucune wiggle room laissée à l'Agent.

## v0.1.0 — 2026-04-23

Initial release. MVP du template copier.

### Inclus
- 4 shims cross-agent (AGENTS, CLAUDE, GEMINI, Copilot) + Cursor `.mdc` opt-in
- `.ai/index.md` (entrée impérative) + `.ai/rules/<scope>.md` (squelettes par scope)
- `.ai/quality/QUALITY_GATE.md` (DoD + Doc Impact Decision)
- `.ai/reminder.md` (contenu extrait, éditable)
- `.ai/scripts/` : `pre-turn-reminder.sh` (dual text/json), `check-shims.sh`, `check-ai-references.sh`
- Hook Claude `UserPromptSubmit` (`.claude/settings.json`)
- `.copier-answers.yml` pour `copier update`
- Profils scope : `minimal`, `backend`, `fullstack`, `custom`
- CI GitHub Actions opt-in (`enable_ci_guard`)

### Prévu v2 (issues à ouvrir)
- Slash commands Claude (`/handoff`, `/plan-task`)
- Hook `PreToolUse` bloquant sur `git commit` quand `.docs/` non maj
- `check-feature-coverage.sh`, `check-workflow-coherence.sh`
- `check-ai-pack-size.sh` avec tokenizer tiktoken
- Mode low-context (exceptions de chargement)
- Stop hook `.ai/state/last-handoff.md`
- Support legacy `.cursorrules`
- Profil `custom` interactif avec liste de scopes
- Pipelines CI : Azure, GitLab
- i18n reminder (EN)
