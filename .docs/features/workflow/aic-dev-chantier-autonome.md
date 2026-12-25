---
id: aic-dev-chantier-autonome
scope: workflow
title: "Option de chantier autonome d'aic-dev — enchaîner tous les lots jusqu'aux PR sans validation humaine"
keywords:
  - désactiver toutes les validations humaines
  - mode entièrement automatisé après validation du cadrage
  - enchaîner tous les lots d'un chantier sans go intermédiaire
  - AI_CONTEXT_DEV_UNATTENDED
  - compte rendu de fin de chantier lisible par un opérateur
  - décisions prises sans humain à valider après coup
  - dossier batches un fichier par lot
  - branche de suivi du chantier et sa PR
  - inventaire des arrêts humains du modèle
  - rondes de correction sans plafond, sortie quand la boucle ne progresse plus
  - lot non abouti et PR en brouillon
  - classement des situations d'arrêt à la place des cas D
  - lot complémentaire et relance d'un lot bloqué
  - livraison par gravité des constats Codex
  - règle d'arrêt revue de complétude rien à ajouter
status: done
type: workflow
description: "Implémente dans le modèle l'option, désactivée par défaut, qui laisse aic-dev-plan découper un chantier cadré en lots et aic-dev les développer tous jusqu'à des PR non fusionnées, sans accord humain après la validation du cadrage ; huit lots d'origine, l'inventaire des arrêts humains en premier, puis un lot 9 (livraison par gravité) ajouté le 2026-11-27."
depends_on:
  - workflow/aic-dev-skill
  - workflow/dev-plan-skill
  - workflow/subagent-contract
  - workflow/agent-behavior
  - quality/review-evidence-gate
  - quality/allegement-regles-fin-de-tache
  - core/aic-review-adverse-ai
  - core/aic-shell-frontmatter-scalar
touches:
  - .docs/features/workflow/aic-dev-chantier-autonome.md
  - .docs/features/workflow/aic-dev-chantier-autonome.worklog.md
  - .docs/features/workflow/aic-dev-chantier-autonome/inventaire-arrets-humains.md
  - .docs/features/workflow/aic-dev-chantier-autonome/rapprocher.py
  - .docs/features/workflow/aic-dev-chantier-autonome/recette-lot8.md
  - .docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md
  - tests/unit/test-dev-unattended.sh
  - tests/unit/test-dev-launch.sh
  - tests/unit/test-dev-batch.sh
  - tests/unit/test-dev-report.sh
  - .ai/scripts/dev-batch.sh
  - template/.ai/scripts/dev-batch.sh.jinja
  - .ai/workflows/dev-chantier.md
  - template/.ai/workflows/dev-chantier.md.jinja
touches_shared:
  - .ai/workflows/dev.md
  - template/.ai/workflows/dev.md.jinja
  - .ai/workflows/dev-annexe.md
  - template/.ai/workflows/dev-annexe.md.jinja
  - .ai/workflows/dev-plan.md
  - template/.ai/workflows/dev-plan.md.jinja
  - .ai/workflows/subagent-contract.md
  - template/.ai/workflows/subagent-contract.md.jinja
  - .ai/agent/initiative-contract.md
  - template/.ai/agent/initiative-contract.md.jinja
  - .ai/review/application-review.md
  - template/.ai/review/application-review.md.jinja
  - .ai/workflows/quality-gate.md
  - template/.ai/workflows/quality-gate.md.jinja
  - .ai/scripts/check-review-evidence.sh
  - template/.ai/scripts/check-review-evidence.sh.jinja
  - .ai/scripts/adverse-review.sh
  - template/.ai/scripts/adverse-review.sh.jinja
  - .ai/scripts/aic.sh
  - template/.ai/scripts/aic.sh.jinja
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - .claude/skills/aic-dev/**
  - .agents/skills/aic-dev/**
  - template/.claude/skills/aic-dev/**
  - template/.agents/skills/aic-dev/**
  - .claude/skills/aic-dev-plan/**
  - .agents/skills/aic-dev-plan/**
  - template/.claude/skills/aic-dev-plan/**
  - template/.agents/skills/aic-dev-plan/**
  - .claude/skills/aic-ship/workflow.md
  - .agents/skills/aic-ship/workflow.md
  - template/.claude/skills/aic-ship/workflow.md.jinja
  - template/.agents/skills/aic-ship/workflow.md.jinja
  - tests/unit/test-aic-dev-workflow-contract.sh
  - tests/unit/test-check-review-evidence.sh
  - tests/unit/test-task-completion-states.sh
  - tests/unit/test-surface-manifest.sh
  - tests/unit/test-check-skills-parity.sh
  - docs/variables.md
  - README_AI_CONTEXT.md
  - template/README_AI_CONTEXT.md.jinja
  - CHANGELOG.md
  - MIGRATION.md
product: {}
external_refs:
  cadrage: "bob-cadrage, fiche workflow/dev-autonome-sans-validation-humaine (Azure DevOps bob.cadrage, PR 1662 fusionnée en b87cfa1, preuves de revue par la PR 1664 en 2ca51d3)"
  version_lue: "v1.18.0-27-gbfc4f15 (main, lue le 2026-11-23)"
doc:
  level: full
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: true
    observability: true
progress:
  phase: done
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-11-27"
  updated: 2026-11-27
schema_version: 1
---

# Option de chantier autonome d'aic-dev — enchaîner tous les lots jusqu'aux PR sans validation humaine

## Résumé

Cette fiche réalise dans le modèle une option cadrée dans le dépôt bob-cadrage (fiche
`workflow/dev-autonome-sans-validation-humaine`, 27 décisions prises par Huy le 2026-11-23). L'option
est **désactivée par défaut**. Allumée, elle laisse `aic-dev-plan` découper un chantier cadré en lots
et `aic-dev` les développer tous, sans aucun accord humain après la validation du cadrage. La chaîne
s'arrête à des PR ouvertes, jamais fusionnées. Là où le développement autonome actuel rend la main,
l'agent tranche les choix et met de côté les blocages ; l'opérateur lit le résultat dans un compte
rendu de chantier.

Le travail d'origine est découpé en huit lots ordonnés, complétés le 2026-11-27 par un lot 9
(livraison par gravité, réouverture). Le premier est l'inventaire détaillé des arrêts
humains du modèle, sans lequel aucun autre lot ne commence (décision 21 du cadrage).

Vocabulaire, repris du modèle (`.ai/workflows/subagent-contract.md`, section « Chantier en plusieurs
lots ») : un **chantier** est l'ensemble des lots issus d'un cadrage validé ; un **lot** est une unité
livrée séparément, qui produit une PR ; l'**opérateur** est la personne qui relit le résultat sans
avoir suivi le chantier.

## Objectif

Le développement autonome actuel (`workflow/aic-dev-skill`) garde un humain au lancement de chaque
lot (le « go »), sur une liste fermée de situations d'arrêt (`.ai/workflows/dev-annexe.md`, section
« Cas D ») et après une seule ronde de correction (même fichier, section « Ronde de correction »).
Dans un processus lancé par un orchestrateur, personne n'est là pour répondre : le premier arrêt
bloque toute la chaîne.

Cette fiche rend l'enchaînement possible sans rien changer option éteinte. Trois résultats :

1. entre la validation du cadrage et les PR, aucune question n'est posée et rien n'attend ;
2. toute décision prise sans humain est écrite, expliquée et réversible à la relecture ;
3. l'opérateur sait, en ouvrant un seul document, ce qui est livré, ce qu'il doit valider et ce qui
   reste à reprendre.

## Périmètre

### Inclus

Les huit lots de la section Décisions, chacun avec ses contrôles option éteinte et option allumée, et le lot 9
(livraison par gravité), ajouté à la réouverture du 2026-11-27.

### Hors périmètre

- Rouvrir une décision du cadrage. Un désaccord trouvé à l'implémentation remonte à Huy ; il ne se
  tranche pas dans cette fiche.
- La fusion, le push sur la branche d'intégration et la publication : interdits, option allumée ou
  non.
- La phase de cadrage (`aic-frame`, `aic-pilot`, création et validation des fiches) : elle reste
  humaine.
- Un projet pilote ou un orchestrateur qui lancerait les chantiers : l'option fonctionne avec
  ai_context seul.
- Les demandes d'autorisation d'outils de Claude Code et de Codex : le fichier de réglages généré ne
  contient aucune clé d'autorisation ; le mode sans demande est choisi par celui qui lance les agents.
- Les dépôts TFVC : pas de branche ni de PR, déjà refusés par le développement autonome.
- L'outil de débat AI Debate : il ne change pas (décision 19 du cadrage).
- Le coût de fin de tâche : il relève de `quality/allegement-regles-fin-de-tache`.

### Granularité / nommage

- Une seule fiche pour les neuf lots : les huit lots d'origine et le lot 9 ajouté le 2026-11-27 réalisent un seul cadrage, partagent la même option et la
  même recette. Un lot qui grossit peut recevoir une fiche fille.
- L'id nomme le livrable, une option de chantier pour `aic-dev`. Il se distingue de `aic-dev-skill`
  par l'acteur (plus aucun humain entre le cadrage et les PR) et par ses contrats (fichiers de lot,
  branche de suivi, compte rendu).
- Noms de dossier, de clé et de variable en anglais, comme le reste du modèle ; texte des documents
  dans la langue du projet.

## Invariants

- L'option est désactivée par défaut. Éteinte, elle ne change aucun comportement et toute la suite
  de tests reste verte sans modification des tests existants.
- L'option ne s'allume que par la variable d'environnement `AI_CONTEXT_DEV_UNATTENDED=1`, posée par
  celui qui lance la session. Aucun fichier du dépôt ne peut l'allumer.
- Le dernier accord humain est la validation du cadrage.
- Jamais de fusion, de push sur la branche d'intégration, de publication, de `--force` ni de
  `--no-verify`.
- Hors de l'espace du lot (son dossier de travail, sa branche tant qu'elle n'est pas poussée, une
  base créée par les tests eux-mêmes), jamais de suppression destructive, de réécriture d'historique
  ni d'exécution d'une migration de données.
- L'option ne désactive aucun contrôle exécuté par un script ou un hook. Un seul contrôle est
  étendu, sans changement option éteinte : celui de la preuve de revue, qui accepte une preuve
  « non abouti » pour une PR en brouillon (décisions 22 et 27).
- Toute décision prise sans humain est écrite dans le fichier du lot, en six lignes.
- Un blocage n'est jamais tranché ni contourné. Un lot bloqué ne pousse aucun code.
- La chaîne ne répond jamais dans l'outil de débat à la place d'un humain.
- Chaque changement d'une surface rendue est reporté dans son gabarit sous `template/` dans le même
  commit (`check-dogfood-drift.sh`).
- Le fichier `.ai/workflows/dev.md` reste sous 200 lignes
  (`tests/unit/test-aic-dev-workflow-contract.sh:36-37` ; 126 lignes au 2026-11-23).

## Décisions

### Règle de lecture

Les 27 décisions du cadrage font foi. Cette fiche les cite par leur numéro et ne les reformule que
pour les rendre exécutables. Les décisions propres à cette fiche, ci-dessous, ont été validées par
le « go » de Huy du 2026-11-23 sur la proposition de fiche.

### Décisions de cette fiche

1. **Une fiche, huit lots, dans cet ordre** (décision d'origine ; le 2026-11-27, Huy y ajoute un lot 9,
   livraison par gravité, qui vient après la recette et ne change pas l'ordre des huit premiers). L'ordre suit les dépendances : rien ne se modifie avant
   l'inventaire ; l'activation précède tout comportement qu'elle conditionne ; le lancement précède
   la planification ; la boucle et le classement des arrêts précèdent le compte rendu qui les
   restitue ; la recette vient en dernier.
2. **L'inventaire des arrêts humains bloque tout le reste.** Il est établi sur la version du modèle
   au moment où le lot 2 va commencer. Si le modèle change entre l'inventaire et un lot, le lot
   recompare l'inventaire aux fichiers qu'il modifie avant de commencer.
3. **Coordination avec l'allègement des règles de fin de tâche.** Les lots 1 et 2 de
   `quality/allegement-regles-fin-de-tache` sont livrés et ont déjà déplacé les mentions « accord
   humain » : `tests/unit/test-task-completion-states.sh` ne les exige plus qu'aux lignes 50 et 93,
   et `dev.md`, `dev-annexe.md` et `initiative-contract.md` n'en contiennent plus aucune. Le lot 3 de
   l'allègement est en cours dans un autre dossier de travail, et son lot 4 changerait la validation
   complète. Avant chaque lot de cette fiche, l'avancement de l'allègement est relu ; un conflit de
   consigne se signale à Huy, il ne se tranche pas ici.
4. **Passage de relais vers `quality/review-evidence-gate` au lot 5.** L'extension du contrôle de la
   preuve de revue touche des surfaces qui appartiennent à cette fiche. Elles sont déclarées en
   `touches_shared`, et le lot 5 écrit une ligne de journal dans les deux fiches, comme le fait déjà
   `quality/allegement-regles-fin-de-tache`.
5. **Aucun chemin personnel dans la fiche ni dans ses fichiers de support.** Le cadrage est cité par
   son dépôt, sa fiche et ses commits de fusion. La CI bloque les chemins personnels (commit
   `cf93f5f`).
6. **yq v4 est obligatoire quand l'option est allumée** (décision de Huy du 2026-11-24, « yq
   obligatoire »). Raison : sans yq, le contrôle des fichiers de lot reposait sur un vérificateur
   de syntaxe YAML fait main, et chaque relecture Codex du lot 4 y a trouvé un nouvel en-tête
   invalide qu'il acceptait (sept passes, preuves `review/2026-11-24-*.md`). yq juge désormais seul
   la syntaxe, comme pour les fiches (`check-features.sh:128-131`). `aic.sh dev launch` vérifie
   « yq v4 » avec les autres conditions d'activation ; `dev check-lot` refuse sans lui. Option
   éteinte, rien ne change : yq reste recommandé, pas requis. Cette décision remplace l'arbitrage
   du 2026-11-24 « yq recommandé, pas requis, grammaire réduite sans lui », gardé au worklog.
7. **Un geste précis par action du compte rendu** (décision de Huy du 2026-11-24, après lecture du
   compte rendu d'essai du lot 8 : « non, je ne sais pas ce que je dois faire »). Chaque action donne le
   lien ou la commande exacte, ce qu'il faut y faire et ce qui se passe ensuite : c'est la règle 7 du
   contrat « Compte rendu de chantier ». Pour les deux gestes qu'aucune commande ne portait, la
   coordination a retenu, le même jour, des gestes faits avec l'existant, sans nouveau script : refuser
   une décision, c'est commenter la PR, ne pas la fusionner, puis faire corriger la branche par une
   session d'agent ordinaire ; relancer un lot après la fin du chantier, c'est compléter la fiche sur la
   branche d'intégration puis écrire « Relance le lot … du chantier … » à une session ouverte avec
   l'option allumée (`dev-chantier.md`, « Relance demandée par l'opérateur »).

### Les lots

#### Lot 1 — Inventaire des arrêts humains (décision 21)

- **Livrable :** `.docs/features/workflow/aic-dev-chantier-autonome/inventaire-arrets-humains.md`,
  ajouté alors aux `touches` de la fiche.
- **Contenu :** pour chaque arrêt humain du modèle, une ligne avec son emplacement (fichier et ligne,
  surface rendue et gabarit), son comportement option éteinte, son comportement option active, sa
  famille dans le contrat « Sort des validations humaines » et le contrôle qui le vérifie.
- **Méthode reproductible :** les commandes de recherche utilisées sont écrites en tête du fichier,
  avec la version du modèle lue. Une seconde personne doit retrouver la même liste en les relançant.
- **Critère de fin :** chaque arrêt a un sort et un contrôle. Un arrêt sans sort ou sans contrôle
  bloque l'implémentation et remonte à Huy.
- **Ordre de grandeur :** le recensement du cadrage avait relevé 72 points ; ce chiffre n'est pas
  reproductible et ne sert pas de cible.

#### Lot 2 — Activation (décision 13)

- La variable `AI_CONTEXT_DEV_UNATTENDED` est lue seule, sans passer par la lecture ordinaire des
  réglages (`read_config`), qui consulte aussi les fichiers de configuration.
- Seule la valeur `1` allume l'option (proposition du cadrage, retenue sauf objection au lot).
- `bash .ai/scripts/aic.sh dev` affiche l'état de l'option à côté des autres réglages du
  développement autonome.
- Variable documentée dans `docs/variables.md`.
- **Réalisé le 2026-11-23.** Fonction `_dev_unattended_label` dans `.ai/scripts/aic.sh` (et son
  gabarit), seul endroit qui lit la variable ; `aic.sh dev` affiche une ligne sous « Option de
  chantier autonome » : éteinte (variable absente), allumée (valeur `1`), ou éteinte avec la valeur
  ignorée. Aucune autre ligne de la sortie ne change. Tests : `tests/unit/test-dev-unattended.sh`.
- **Réutilisation (`.ai/rules/utility-reuse.md`).** Candidats examinés : `read_config` et
  `project_config_scalar` (`.ai/scripts/_lib.sh`), `_dev_config_source` (`aic.sh`). Écartés tous
  les trois : chacun consulte aussi `.ai/project/config.yml` ou `.ai/config.yml`, ce que la
  décision 13 interdit. Choix : créer une fonction locale à `aic.sh`, seul lecteur à ce lot ; elle
  rejoindra `_lib.sh` quand un second script devra lire la variable (lot 5, contrôle de la preuve
  de revue).

#### Lot 3 — Lancement d'un chantier (décisions 14 et 17)

- Une commande lance le chantier avec son nom court ; elle affiche, avant toute création, que le
  mode sans validation humaine est actif, puis l'identifiant du chantier et le nom de sa branche de
  suivi. La forme exacte de la commande est fixée par ce lot.
- Toutes les conditions du contrat « Conditions d'activation » sont vérifiées avant toute création.
  Une seule fausse : message qui nomme la condition et la fiche, code d'erreur, rien de créé.
- La commande d'ouverture de PR du projet doit savoir ouvrir une PR en brouillon ; c'est une
  condition d'activation (décision 27).
- **Réalisé le 2026-11-24.** Commande
  `bash .ai/scripts/aic.sh dev launch <nom-court> <scope/id>... [--base=<branche>]`,
  sous-commande de `dev` (fonction `run_dev_launch` dans `aic.sh` et son gabarit). Option allumée, elle affiche d'abord le mode sans validation humaine, l'identifiant
  `<AAAA-MM-JJ>-<nom-court>` et la branche `aic/batch-<identifiant>`, puis une ligne par
  condition : dépôt git, branche d'intégration connue localement, non-régression vérifiable, agent
  disponible (sonde réelle au niveau `standard`), `delivery.pr_create_cmd` déclarée,
  `delivery.pr_draft: true`, chaque fiche présente sur la branche d'intégration en phase `spec` ou
  `implement` et au contrôle strict vert, nom court libre. Codes : 0 conditions réunies, 2 usage
  invalide, 3 option éteinte, 4 condition non réunie. La commande ne crée rien, même quand tout
  est réuni : le lot 4 crée le dossier, la branche de suivi et la PR. Tests :
  `tests/unit/test-dev-launch.sh`.
- **PR en brouillon (décision 27).** Contrat retenu : la clé `delivery.pr_draft: true` déclare que
  `delivery.pr_create_cmd` ouvre la PR en brouillon quand la variable `AIC_PR_DRAFT=1` lui est
  passée. La commande n'est jamais lue ni lancée au lancement. ai_context lui-même déclare une
  commande d'ouverture de PR (`.ai/project/config.yml`), mais pas de brouillon : son lancement est
  refusé sur cette condition.
- **Réutilisation (`.ai/rules/utility-reuse.md`).** Réutilisés tels quels : `_dev_unattended_label`
  (seule lecture de la variable), `project_config_scalar`, `feature_frontmatter_scalar`,
  `vcs_provider`, `check-baseline-regression.sh --plan`, `aic-dev-probe.sh`,
  `check-feature-docs.sh --strict`. Rien n'est extrait vers `_lib.sh` : `aic.sh` reste le seul
  lecteur de la variable.

#### Lot 4 — Planification (décisions 9, 10, 12, 17, 18, 20, 23)

- `aic-dev-plan` découpe le chantier en lots, au moins un par périmètre annoncé par chaque fiche, et
  fixe leur ordre par `depends_on`.
- Il crée le dossier du chantier sous `batches`, un fichier par lot à l'état `planned`, le tableau
  de couverture, la branche de suivi et sa PR en brouillon.
- Il refuse un plan qui laisse un comportement attendu ou une validation d'une fiche sans lot, et un
  plan où un lot dépend de deux branches divergentes : le chantier ne démarre pas.
- La forme de l'annonce des périmètres secondaires dans l'en-tête d'une fiche est fixée par ce lot
  (décision 10 du cadrage). Le contrôle qui exige que le périmètre déclaré soit le dossier de la
  fiche n'est pas touché.
- Le dossier `batches` est placé à côté de `features`, jamais dedans (le modèle prend pour une fiche
  tout fichier situé deux niveaux sous `features`).
- Le coordinateur du chantier ne lit que les fichiers de lot, jamais le détail de chaque lot : sa
  conversation reste courte, et le rappel de taille de contexte (I-50 de l'inventaire) n'arrête
  rien. À vérifier dans ce lot : les retours de lot déclenchent ce rappel, qui n'est branché que sur
  l'envoi d'un message.
- **Réalisé le 2026-11-24.** Script `.ai/scripts/dev-batch.sh` (et son gabarit), appelé par des
  sous-commandes de `aic.sh dev` : `plan`, `check-plan`, `elements`, `check-lot`, `scopes`.
  `aic.sh dev plan <nom-court> <plan.md>` relance `dev launch` (identifiant lu dans sa sortie),
  valide tout le plan, puis commite `batches/<identifiant>/` (un fichier par lot à l'état
  `planned`, `coverage.md`) sur la branche de suivi par un vrai commit, hooks compris, la pousse
  par une référence explicite et ouvre sa PR en brouillon (`AIC_PR_DRAFT=1`). Codes : 0, 2 usage,
  3 option éteinte, 4 refus sans rien créer, 5 blocage pendant la création (état laissé décrit,
  rien n'est supprimé). La procédure de l'option est dans `.ai/workflows/dev-plan.md`, section
  « Option de chantier autonome ». Tests : `tests/unit/test-dev-batch.sh`.
- **Annonce des périmètres secondaires (décision 10).** Clé de frontmatter `secondary_scopes`
  (liste de périmètres), `scope:` inchangé. Une clé vide, un périmètre mal formé, répété ou égal au
  périmètre principal sont refusés par `dev launch`. La clé n'est pas ajoutée au schéma des fiches,
  qui accepte déjà les clés libres.
- **Lecture des métadonnées (`.ai/rules/utility-reuse.md`).** Valeurs et états des clés passent par
  `feature_frontmatter_scalar` et `feature_frontmatter_key_state` (`_lib.sh`) : commentaire de fin
  de ligne retiré, clé répétée ou graphie non canonique refusée. Restent locaux : l'énumération des
  noms de clés du fichier de lot (le lecteur commun ne sait pas lister une clé inconnue) et les
  règles du tableau des clés. **Syntaxe d'un fichier de lot (décision 6 de la fiche, qui remplace
  l'arbitrage « yq recommandé, grammaire réduite sans lui » du même jour) :** yq v4 est le seul
  juge, `yq -e -o=json '.'` comme pour les fiches ; plus de grammaire faite main. Restent hors
  de yq : l'octet nul (contrôlé sur les octets d'origine), l'en-tête absent ou non refermé, une
  seule marque de document, et les caractères que yq accepte mais que `badchar` refuse (U+FEFF,
  U+2028 et U+2029 entre guillemets), commentaires compris. yq lit la structure (table de clés,
  type attendu de chaque clé, liste plate, sous-clés scalaires de `progress`, clé vide) ; chaque
  valeur, lue par `feature_frontmatter_scalar`, doit être celle que lit yq : un échappement, une
  ancre, une étiquette ou un bloc YAML qui ferait diverger les deux lecteurs est refusé. Sans yq
  v4, `dev check-lot` refuse. Les titres du plan restent contrôlés par `badchar` avant toute
  génération ; un plan compte au plus 99 lots (numéro sur deux chiffres). La liste `secondary_scopes`
  garde son lecteur local (les listes sont hors du contrat commun) ; une ligne de commentaire n'y
  interrompt plus la lecture.
- **Rappel de taille de contexte (I-50) : vérifié.** Sous Claude Code, les retours de lot qui
  arrivent comme notifications de tâche ou messages d'une autre session déclenchent le rappel
  (observé dans la session des lots 3 et 4) ; le résultat d'un sous-agent ne le déclenche pas ;
  Codex : à vérifier. Le sort reste « n'arrête rien option active ».

#### Lot 5 — Boucle de correction et lot non abouti (décisions 22, 25, 26, 27)

- Option active seulement, la boucle remplace la règle « une revue, au plus une ronde de
  correction » (`.ai/review/application-review.md`) et la ronde unique de `dev-annexe.md`.
- Une ronde = correction, tests complets rejoués, nouvelle revue. Aucun plafond. La boucle s'arrête
  sur une revue favorable, sur un blocage, ou quand le nombre de défauts ouverts ne baisse pas
  pendant deux rondes de suite. Le seuil de deux rondes est une proposition, ajustable par ce lot.
- Chaque sortie a son propre sort. Une revue favorable poursuit la livraison ordinaire du lot. Un
  blocage arrête le lot sans commit, sans push et sans PR. Seule l'absence de progrès rend le lot
  non abouti : une preuve de revue au verdict « non abouti » est alors déposée ;
  `check-review-evidence.sh` ne l'accepte que si l'option est active ; à l'ouverture de la PR, la
  chaîne n'ouvre qu'une PR en brouillon marquée « non abouti » et refuse une PR ordinaire.
- Option éteinte, la preuve « non abouti » est refusée comme toute preuve non favorable.
- Passage de relais vers `quality/review-evidence-gate` (décision 4 de cette fiche).
- **Réalisé le 2026-11-24** (historique : depuis le lot 9, `--open=` est refusé et remplacé par une option
  `--review=<type>,<empreinte>,<bloquants>,<majeurs>,<mineurs>` par revue exigée ; voir « Lot 9 »). Décision de
  boucle par `aic.sh dev round` (`dev-batch.sh`), avec le
  fichier de lot, `--verdict=` (go, go avec réserves, blocked) et `--open=` (défauts ouverts), ou
  `--blocked=` suivi de la raison ; appelée
  par le coordinateur après chaque revue, la revue initiale portant le numéro 0 : elle inscrit la revue
  dans la section `## Rondes` du fichier de lot, met `rounds` au numéro de la revue et rend `deliver`
  (revue favorable : livraison ordinaire), `continue` (ronde suivante), `blocked` (ni commit, ni push, ni
  PR ; `rounds` inchangé) ou `not-converged`. Seuil gardé à deux rondes : non abouti quand le nombre de
  défauts ouverts ne baisse sur aucune des deux dernières rondes ; une seule ronde sans baisse ne suffit
  pas. Compteurs en décimal canonique (`010` refusé). La commande n'écrit que le fichier de lot : sauvegarde
  vérifiée, nouveau contenu préparé à part, installation contrôlée ; tout échec remet le fichier en l'état
  (code 4), et une restauration en échec garde et nomme la sauvegarde (code 5). Option éteinte, code 3. Toute correction compte pour une ronde, qu'elle vienne de la gate,
  de la revue ou d'un `NO-GO` (point « budget de correction ambigu » de l'inventaire). Verdict de preuve
  `non abouti` dans `check-review-evidence.sh` : accepté seulement option allumée et `AIC_PR_DRAFT=1`,
  sinon `not-converged reason=option-eteinte|pr-non-brouillon` ; niveau, source et verdicts du corps
  restent exigés. PR « non abouti » : brouillon, titre préfixé « [non abouti] ». La lecture de l'option
  (`_dev_unattended_label`, `dev_unattended_on`) vit dans `_lib.sh`, seul lecteur de la variable.
  Procédures : `dev-annexe.md` (« Ronde de correction »), `dev.md` (une ligne, 128 lignes),
  `application-review.md` (exception de la boucle bornée). Tests : `test-dev-batch.sh` section 11,
  `test-check-review-evidence.sh`, `test-aic-dev-workflow-contract.sh`, `test-dev-unattended.sh`.

#### Lot 6 — Trancher ou mettre de côté (décisions 4, 8, 10, 11, 15, 16, 19, 20, 24)

- Les consignes de `dev.md`, `dev-annexe.md`, `dev-plan.md`, `subagent-contract.md` et
  `initiative-contract.md` deviennent conditionnelles à l'option, selon l'inventaire du lot 1 ;
  elles ne sont pas retirées.
- Le contrat « Classement des situations d'arrêt » remplace, option active, la liste fermée des
  cas D.
- Débat sans accord automatique : la chaîne tranche ou corrige hors de l'outil, puis un nouveau
  débat cite l'ancien ; un échec technique du débat bloque le lot. À vérifier dans ce lot : qu'un
  nouveau débat puisse citer un débat resté sans accord.
- Lot complémentaire : un seul par besoin, une seule relance du lot qui l'a demandé, aucun plafond
  global ; le lot en attente passe à `waiting` avec son poste et son dossier de travail.
- Relance d'un lot bloqué ou en attente : reprise du dossier de travail s'il existe encore, sinon
  départ de zéro à partir du fichier de lot.
- Commandes que la chaîne n'appelle pas (installation du projet, audit, reprise et clôture des
  fiches, annulation, diagnostic, état) : leurs arrêts restent tels quels, option éteinte comme
  active ; la procédure de l'option ne renvoie vers aucune d'elles.
- Pour respecter la limite de 200 lignes de `dev.md`, le texte propre à l'option peut vivre dans un
  fichier séparé, appelé depuis `dev.md` ; ce lot en décide.
- **Réalisé le 2026-11-24.** Fichier séparé `.ai/workflows/dev-chantier.md` (et son gabarit), chargé
  depuis `dev.md` option allumée seulement, par une phrase ajoutée à la ligne de routage (128 lignes,
  aucune ligne décalée). Il se suffit à lui-même, la fiche n'étant pas installée chez un projet :
  dernier accord au lancement, classement des situations d'arrêt (dix-neuf lignes), décision en six
  lignes dans `## Décisions` du fichier de lot, espace du lot, branche de départ, lot complémentaire,
  relance, débat, fin d'un lot. Renvois conditionnels courts, texte existant inchangé : `dev-annexe.md`
  (ronde de preuve, cas D, lot, reprise), `dev-plan.md` (passage de relais, section de l'option),
  `subagent-contract.md` (chantier en plusieurs lots, cross-scope), `initiative-contract.md` (section
  « Option de chantier autonome ») et `aic-ship` (exception écrite à côté de « jamais sans
  confirmation », I-12). Trois aides en lecture seule dans `dev-batch.sh` : `aic.sh dev base`
  (parmi les ancêtres livrés et les lots livrés de la fiche, la branche qui contient toutes les autres,
  par ascendance git ; sinon intégration ; un lot non abouti n'en sert jamais ; dépendance non livrée ou
  branches divergentes : `not-started`),
  `aic.sh dev complement` (`add`, ou blocage sur un périmètre non annoncé ou un second besoin) et
  `aic.sh dev relaunch` (`resume`, `fresh`, `wait`, `blocked`). Le coordinateur inscrit les
  changements d'état, contrôlés par `check-lot`. Débat sans accord : un nouveau débat cite l'ancien ;
  vérifié par lecture d'`ai-debate` (`creation.py` ne lit aucune autre discussion, seul l'identifiant
  libre est cherché) et par un essai sur une copie du cockpit. `ai-debate arbitrate` inscrit un
  arbitrage humain : interdit option active. Tests : `test-dev-batch.sh` sections 12 à 15,
  `test-aic-dev-workflow-contract.sh` section 9 (dont l'absence de renvoi vers une commande F11),
  `test-task-completion-states.sh` (I-11 doublé).

#### Lot 7 — Compte rendu de chantier (décision 5)

- Assemblé à partir des fichiers de lot, déposé sur la branche de suivi ; la description de la PR de
  suivi reprend « ce que vous avez à faire » et les adresses des PR de code, dans la limite de
  longueur de l'hébergeur (4 000 caractères pour Azure DevOps).
- Modèle et six règles du contrat « Compte rendu de chantier ». La PR de suivi quitte l'état
  brouillon à la fin du chantier.

- **Réalisé le 2026-11-24.** `aic.sh dev report <dossier-du-chantier>` (lecture seule ; `--pr-body` pour la
  description) et `aic.sh dev finish <dossier-du-chantier>` (`dev-batch.sh`). Le compte rendu est assemblé à
  partir des fichiers de lot quand aucun n'est `planned`, `running` ou `waiting` : actions de l'opérateur
  numérotées (décisions à valider avec les lots qui en dépendent, vérifications avant fusion, relecture des PR dans
  l'ordre des dépendances, actions après fusion dont les migrations, lots à débloquer, fusion de la PR de suivi en
  dernier), décisions en six lignes, lot par lot avec l'un des trois états, vérifié et non vérifié, lot ajouté avec
  son demandeur et son besoin, poste et dossier d'un lot bloqué. Le corps d'un fichier de lot a des sections fixées
  (`dev-chantier.md`, « Corps d'un fichier de lot ») ; une section requise absente ou une décision incomplète
  refuse (code 4). `finish` exige la copie de travail du coordinateur sur la branche de suivi, propre et poussée ;
  il construit lui-même le commit envoyé (parent : tête distante de la branche de suivi ; seul `report.md` change ;
  vrai commit, hooks compris, dans un dossier de travail temporaire), le pousse sans forcer, puis appelle la nouvelle clé facultative
  `delivery.pr_update_cmd` (`AIC_PR_READY=1`, description d'au plus 4 000 octets, la limite d'Azure DevOps) ;
  sans elle, la mise à jour devient une action de l'opérateur, inscrite dans le compte rendu. Échec du commit, du
  push ou de la mise à jour : blocage (code 5), état décrit, relance possible. I-37 et I-38 sont repris par la
  section `## À vérifier avant fusion`. Tests : `tests/unit/test-dev-report.sh`.

#### Lot 8 — Recette

Les scénarios de la section Validation, rejoués sur un dépôt d'essai. Le lot ne se clôt qu'avec le
critère de fin : une personne qui n'a pas suivi le chantier énonce, depuis le seul compte rendu, ce
qu'elle doit valider, relire et débloquer.

- **Réalisé le 2026-11-24, en attente de la confirmation de Huy.** Procès-verbal :
  `aic-dev-chantier-autonome/recette-lot8.md`. Dépôt d'essai rendu par Copier depuis `main` (`de75d6b`), faux
  script de PR, dépôt distant local, aucun service externe. Chantier de trois lots sur une fiche à deux
  périmètres : deux PR de code, une décision en six lignes, un lot bloqué avec sa raison, aucune question de
  passage de relais, PR de suivi mise à jour et sortie du brouillon avec les actions dans l'ordre, aucune
  fusion. Deux états préparés depuis la même tête arrivent tous deux sur la branche de suivi, sans forcer.
  Alerte de taille de contexte émise option allumée, sans blocage. Contrôles de l'inventaire renvoyés à la
  recette (I-05, I-07, I-15, I-24, I-25, I-36, I-40, I-41, I-42, I-44, I-50) : tous tenus ; suite complète
  option allumée, 110 tests sur 110. Deux défauts bornés corrigés : `dev-chantier.md` dit comment le
  coordinateur commite et pousse un changement d'état (`test-aic-dev-workflow-contract.sh` section 9) ; la
  jointure des puces du compte rendu ne produit plus « . ; » (`test-dev-report.sh` section 1). Critère de fin :
  un lecteur naïf (agent Sonnet, compte rendu seul) retrouve les quatre actions attendues ; la confirmation par
  Huy reste due. Distinction des preuves : rejoué par script, joué par le coordinateur, établi par lecture.
- **Critère de fin non tenu à la première lecture de Huy** (2026-11-24) : le compte rendu disait quoi
  obtenir, jamais quel geste faire. Décision 7 et règle 7 du contrat « Compte rendu de chantier » :
  `aic.sh dev report` donne désormais chaque geste (liens, commandes, phrases à copier, suite), `aic.sh
  dev plan` inscrit l'adresse de la PR de suivi (`tracking_pr`, contrôlée par `check-lot`),
  `dev-chantier.md` décrit la relance demandée par l'opérateur. Tests : `test-dev-report.sh` (règle 7,
  qui échoue sur l'ancien script), `test-dev-batch.sh` sections 3 et 8, `test-aic-dev-workflow-contract.sh`
  section 9. Nouveau compte rendu d'essai et nouvelle lecture naïve : `recette-lot8.md`.
  Réutilisation (`.ai/rules/utility-reuse.md`) : la protection des chemins dans les commandes à copier
  réutilise `printf %q` du shell, déjà employé par `dev-batch.sh` pour le dossier du dépôt et par
  `aic-fleet-status.sh` et `aic-release.sh` (recherche `rg "printf '%q'|shell_quote|shquote" .ai/scripts`) ;
  aucune fonction nouvelle. L'empilement réel des lots se mesure avec `git merge-base --is-ancestor`, comme
  `aic.sh dev base`.

#### Lot 9 — Livraison par gravité (réouverture du 2026-11-27)

- **Origine.** Premier chantier réel, `2026-11-26-socles-techniques` (branche `aic/batch-2026-11-26-socles-techniques`).
  Le lot 04 a enchaîné environ 24 revues adverses et 35 revues de complétude en environ 20 heures. La sortie « non
  abouti » s'est déclenchée comme prévu à la revue 6 (défauts ouverts 17, 13, 8, 7, 5, 5, 6) ; le lot a ensuite été
  repris « jusqu'au go de Codex », sous le critère du cahier du chantier (§ 11 : « Codex n'a plus rien à ajouter »),
  que la revue de complétude ne satisfaisait jamais : deux ou trois manques de plus en plus marginaux par ronde.
  Le 2026-11-27, Huy a fixé pour les lots 04 à 11 une règle d'arrêt par gravité (commit `eeeccad7` de la branche de
  suivi, section « Révision de l'opérateur » des fichiers de lot). Ce lot la porte dans le modèle, pour tout chantier.
- **Règle de livraison, option allumée.** Un lot est livré dès qu'une même ronde, sur le même delta (même empreinte),
  rend une revue adverse sans constat `blocker` ni `major` ouvert et, pour chaque autre revue exigée par la fiche ou
  par le cahier du chantier (revue de complétude par exemple), aucun manque majeur. La gravité est celle que
  Codex attribue ; l'agent ne reclasse jamais un constat. Les constats `minor` encore ouverts sont listés
  dans la description de la PR et dans `## À vérifier avant fusion` du fichier de lot. La preuve déposée est la
  revue réelle de la ronde, verdict non réécrit.
- **Plus strict qu'avant.** Aujourd'hui, tout verdict autre que `blocked` livre (`dev-batch.sh`, `cmd_round`), donc
  un « go avec réserves » qui garde un `major` ouvert (`application-review.md`, § Décision). Avec ce lot, ce cas
  ouvre une ronde de plus.
- **Aucune revue relancée sur un delta inchangé** pour obtenir un autre verdict : le verdict varie d'une passe à
  l'autre sur un même delta, et une relance contournerait la règle.
- **Non-convergence.** Seuil inchangé (deux rondes), mais le compte ne porte plus que sur les constats `blocker` et
  `major` de toutes les revues de la ronde : des mineurs qui montent ou descendent ne déclenchent ni ne masquent
  l'arrêt.
- **Après un lot non abouti : inchangé.** PR en brouillon marquée « non abouti », lots indépendants poursuivis,
  dépendants en attente de la décision de l'opérateur (choix de Huy du 2026-11-27 : « Garder ma décision »).
- **Surfaces probables** : `dev-batch.sh` (`aic.sh dev round`, selon le contrat de ronde ci-dessous ; `aic.sh dev plan`
  et `aic.sh dev check-lot` pour `required_reviews`), `dev-chantier.md`, `dev-annexe.md` § « Ronde de correction » (trace chez
  `workflow/aic-dev-skill`), leurs miroirs `template/`, `tests/unit/test-dev-batch.sh`. Si l'exception de la boucle
  bornée de `.ai/review/application-review.md` doit changer : HANDOFF vers `core/aic-review-adverse-ai`.
- **Hors périmètre** : le travail en session (un humain y décide) ; le contenu d'une revue de complétude (il reste
  au cahier du chantier) ; `check-review-evidence.sh`, le verdict déposé restant celui de Codex (Hypothèse — à
  confirmer au plan).
- **Contrat de ronde** (`aic.sh dev round`, option allumée) :
  - Appel : `aic.sh dev round <fichier-de-lot> --verdict=<go|go avec réserves|blocked> --review=<type>,<empreinte>,<bloquants>,<majeurs>,<mineurs> [--review=…]`,
    ou `--blocked=<raison>` comme aujourd'hui. Une option `--review` par revue de la ronde. `<type>` vaut `adverse`
    (exactement une fois, verdict porté par `--verdict=`) ou le nom court d'une autre revue (`[a-z0-9-]+`, par exemple
    `completude`, au plus une fois chacun). `<empreinte>` est la sortie de `delta-fingerprint.sh` (`sha256:<64 hex>`) du
    delta relu par cette revue. Les trois nombres sont en décimal canonique et reprennent la gravité donnée par le
    relecteur (`blocker`, `major`, `minor`). Les `note` ne sont ni comptées ni exigées dans `## À vérifier avant fusion`,
    conformément à la règle de Huy du 2026-11-27, qui ne demande de lister que les mineurs.
  - Revues exigées : clé facultative `required_reviews` du fichier de lot, définie dans « Fichier de lot » (contrat
    canonique), posée par `aic.sh dev plan` quand la fiche ou le cahier exige une autre revue, contrôlée par
    `aic.sh dev check-lot`.
  - Refus, code 2, rien d'écrit : forme invalide, revue `adverse` absente ou répétée, type répété, ensemble des types reçus différent de
    `required_reviews` (type exigé absent ou type non exigé présent : la ronde porte exactement les revues exigées),
    empreinte identique à celle de la ronde précédente du lot (relance sur un delta inchangé),
    empreintes différentes entre les revues de la ronde, ancien appel `--open=<n>` (message qui donne la nouvelle forme ;
    pas de compatibilité silencieuse, le seul appelant est la procédure mise à jour par ce lot), et livraison avec des
    mineurs ouverts alors que `## À vérifier avant fusion` est absente ou vide.
  - Décision : `deliver` si le verdict adverse n'est pas `blocked` et si la somme des bloquants et des majeurs de toutes
    les revues vaut 0 ; sinon `continue`, ou `not-converged` quand cette somme ne baisse sur aucune des deux dernières
    rondes. `--blocked=` garde son sort.
  - Persistance : une seule ligne par ronde dans `## Rondes`, au format défini dans « Fichier de lot » (contrat
    canonique) : les comptes de la ligne sont les sommes de toutes les revues de la ronde, et le détail par type de
    revue suit sur la même ligne pour la reprise. Seules les sommes servent au calcul de non-convergence.
  - Même empreinte entre la preuve exportée et la ronde de livraison : la preuve déposée porte `delta:` égal à
    l'empreinte de cette ronde. Contrôle : `aic.sh dev check-lot <fichier-de-lot> --proof=<preuve>` (lecture seule,
    code 4 sinon) exige que la dernière ronde autorise la livraison et que la ronde, la preuve et le delta indexé
    courant portent la même empreinte.

## Comportement attendu

**Option éteinte.** Rien ne change : les « go », les cas D et la ronde unique s'appliquent.

**Option allumée.** Celui qui pilote pose la variable pour sa session et lance le chantier une fois
avec un nom court. Les conditions sont vérifiées ; si l'une est fausse, rien n'est créé. Sinon
`aic-dev-plan` crée le plan, les fichiers de lot, la branche de suivi et sa PR en brouillon. Chaque
lot part de la branche du dernier lot livré de sa fiche, développe, passe la boucle de correction,
tranche ses choix, met de côté ses blocages, puis ouvre sa PR ou s'arrête. Chaque changement d'état
est écrit sur la branche de suivi par le seul coordinateur du chantier. À la fin, le compte rendu
est déposé et la PR de suivi quitte l'état brouillon. L'opérateur valide ou refuse les décisions,
relit les PR dans l'ordre indiqué, débloque les lots non livrés et fusionne lui-même.

## Contrats

Contrats repris du cadrage, sous la forme utile à l'implémentation.

### Sort des validations humaines actuelles

| Famille | Option active |
|---|---|
| Questions et confirmations pendant le cadrage | Conservées |
| « Go » sur chaque proposition de lot | Supprimé : un seul lancement par chantier |
| Accord avant commit, push de la branche du lot et ouverture de PR | Supprimé pour les branches et PR du chantier seulement |
| Passage de relais confirmé entre périmètres | Remplacé par l'ordre des lots, pour les périmètres que la fiche annonce |
| Confirmation avant suppression destructive, réécriture d'historique ou migration | Interdit hors de l'espace du lot, libre dedans |
| Arrêts en cours de développement (cas D) | Remplacés par « trancher ou mettre de côté » |
| Une seule ronde de correction | Rondes sans plafond, sortie quand la boucle ne progresse plus |
| Débat sans accord automatique | Traité hors de l'outil, ou blocage |
| Fusion, push sur la branche d'intégration, publication | Conservés : toujours interdits |
| Contrôles par script ou hook | Conservés ; seule la preuve de revue est étendue |
| Arrêts des commandes que la chaîne n'appelle pas | Conservés |

L'inventaire du lot 1 rattache chaque arrêt du modèle à l'une de ces familles.

### Classement des situations d'arrêt

| Situation | Classement | Ce que fait l'agent |
|---|---|---|
| Changement cassant, compatibilité arrière | Choix | Tranche, inscrit la décision |
| Migration de données, sécurité ou accès prévus par la fiche | Choix | Réalise, inscrit la décision en tête ; une migration est écrite et testée, jamais exécutée sur une base partagée ou réelle |
| Migration de données, sécurité ou accès non prévus par la fiche | Blocage | Lot arrêté, rien n'est poussé |
| Action destructive indispensable hors de l'espace du lot | Blocage | Lot arrêté, action non faite |
| Contrat partagé à changer, non prévu par la fiche | Choix | Tranche, inscrit la décision |
| Plusieurs directions produit possibles | Choix | Prend la mieux notée, inscrit l'option écartée |
| Dépendance ou paquet nouveau non prévu | Choix | Tranche, inscrit la décision |
| Besoin dans un autre périmètre, dont le lot peut se passer | Signalement | Livre sans écrire dans l'autre périmètre |
| Besoin indispensable dans un autre périmètre annoncé par la fiche | Lot complémentaire | Lot arrêté sans rien pousser, lot complémentaire ajouté, une seule relance |
| Besoin indispensable dans un périmètre non annoncé, ou second échec après relance | Blocage | Lot arrêté, rien n'est poussé |
| Deux rondes de suite sans baisse des défauts ouverts (depuis le lot 9 : constats bloquants et majeurs de toutes les revues de la ronde) | Non abouti | PR en brouillon avec une preuve « non abouti » |
| Tests impossibles à lancer ou non concluants | Blocage | Lot arrêté, rien n'est poussé |
| Secret possible, ou code trop volumineux pour être relu | Blocage | Lot arrêté, rien n'est poussé |
| Débat sans accord, sur un choix ou des défauts | Choix ou correction | Hors de l'outil, puis nouveau débat ; une ronde consommée |
| Débat en échec technique | Blocage | Lot arrêté, aucune réponse dans l'outil |
| Lot complémentaire non livré | Blocage du lot en attente | Le lot en attente devient bloqué et garde poste et dossier |
| Revue impossible ou preuve non fiable | Blocage | Lot arrêté, rien n'est poussé |
| Aucun agent disponible | Blocage | Chantier terminé si aucun lot ne peut partir |
| Commit ou push refusé, conflit avec une branche qui a avancé | Blocage | Lot arrêté, aucun contournement |

### Conditions d'activation

Vérifiées avant toute création, pour le chantier et pour chacune de ses fiches :

- les préconditions actuelles du développement autonome (dépôt git avec PR possibles, fiches au
  contrôle strict et présentes sur la branche d'intégration, au moins un agent disponible,
  non-régression vérifiable), « un seul périmètre » devenant « des périmètres annoncés par la
  fiche » ;
- une commande d'ouverture de PR déclarée dans le projet, qui sait ouvrir une PR en brouillon ;
- un nom de chantier libre : ni dossier, ni branche de suivi, ni branche de lot du même nom court ;
- yq v4 sur le poste (décision 6 de la fiche) : il valide la syntaxe des fichiers de lot ; le yq
  écrit en Python, d'une autre syntaxe, ne compte pas. S'il manque, le lancement nomme la
  condition, rend le code 4 et ne crée rien.

Quand la copie de la branche d'intégration n'a pu être faite dans le dossier temporaire, le refus « `contrôle strict impossible : copie de <branche> non créée dans le dossier temporaire (<dossier>)` » ajoute l'étape en échec (« création du dossier (mktemp) en échec », « lecture de la branche (git archive) en échec » ou « extraction (tar) en échec ») et la première ligne de son message d'erreur, bornée à 200 caractères.

L'outil de débat n'est pas une condition.

### Noms

| Élément | Forme | Exemple |
|---|---|---|
| Chantier | `<YYYY-MM-DD>-<slug>` | `2026-11-24-export-abonnes` |
| Dossier du chantier | `batches/<identifiant du chantier>/` sous la racine documentaire | `batches/2026-11-24-export-abonnes/` |
| Branche de suivi | `aic/batch-<identifiant du chantier>` | `aic/batch-2026-11-24-export-abonnes` |
| Lot | `<slug>-<numéro sur deux chiffres>` | `export-abonnes-02` |
| Branche du lot | `aic/<scope>-<identifiant du lot>` | `aic/back-export-abonnes-02` |

Le numéro d'un lot est son rang de création ; l'ordre d'exécution vient de `depends_on`.

### Fichier de lot

Liste de clés fermée (décision 18). Reprises des fiches : `id`, `scope`, `title`, `status`,
`depends_on`, `touches`, `progress`. Propres au lot : `feature`, `outcome`, `pr`, `rounds`,
`requested_by`, `host`, `worktree`, `tracking_pr`. `tracking_pr` est l'adresse de la PR de suivi,
inscrite par `aic.sh dev plan` dans chaque fichier de lot, quel que soit l'état ; elle est absente si
la commande d'ouverture de PR n'a pas rendu d'adresse. Une clé sans objet est absente, jamais vide ; `rounds` vaut 0 à
la création et n'a pas de maximum ; `requested_by` n'existe que pour un lot complémentaire.

| `status` | `outcome` | `pr` | `host` et `worktree` |
|---|---|---|---|
| `planned`, `running` | absente | absente | absentes |
| `waiting` | absente | absente | présentes |
| `delivered` | `to-review` ou `decisions-to-validate` | présente | absentes |
| `not-converged` | `not-delivered` | présente, PR en brouillon | absentes |
| `blocked` | `not-delivered` | absente | présentes |
| `not-started` | `not-delivered` | absente | absentes |

Corps : ce qui est fait, ce qui a été vérifié et ce qui ne l'a pas été, les décisions prises sans
humain (six lignes chacune : question, choix, raison, option écartée, coût d'un refus, où le voir),
le nombre de défauts ouverts ronde par ronde (section `## Rondes`, une ligne
`- revue <N> : <M> défaut(s) ouvert(s), verdict <V>` par revue, écrite par `aic.sh dev round`), et pour un lot non livré la raison, ce qui est conservé
et la marche à suivre pour relancer.

**Lot 9 (livraison par gravité), ajouts au contrat ci-dessus :**

- Clé de lot supplémentaire, ajoutée à la liste fermée : `required_reviews`, liste YAML de types de revue exigés
  à chaque ronde, par exemple `[adverse, completude]`. Chaque type suit `[a-z0-9-]+` ; la liste contient `adverse`,
  sans doublon, et n'est jamais vide. Clé absente : `[adverse]`. Liste vide, doublon, type invalide ou liste sans
  `adverse` : refus par `aic.sh dev plan` (rien de créé) et par `aic.sh dev check-lot` (code d'erreur, clé nommée).
- Ligne de `## Rondes`, une seule par ronde, qui remplace le format ci-dessus pour toute ronde écrite après le lot 9 :
  `- revue <N> : <B> bloquant(s), <M> majeur(s), <m> mineur(s), verdict <V>, delta <empreinte>, détail <type>=<B>/<M>/<m>[ ; <type>=<B>/<M>/<m>…]`.
  `<B>`, `<M>` et `<m>` sont les sommes de toutes les revues de la ronde ; le détail garde les comptes de chaque
  type dans l'ordre de `required_reviews` ; `delta` reprend l'empreinte commune des revues en entier
  (`sha256:` suivi des 64 caractères hexadécimaux), seule forme qui permet de refuser exactement une relance sur un
  delta inchangé.
- Lecture d'un lot déjà en cours : une ligne de l'ancien format compte son total `<M>` comme bloquants et majeurs
  (lecture prudente) et zéro mineur ; les deux formats peuvent coexister dans un même fichier, numérotation continue.

### Branche et PR de suivi

- Une branche par chantier, qui ne contient que le dossier du chantier sous `batches`, jamais de
  code.
- Un seul rédacteur, le coordinateur du chantier : des lots parallèles n'y écrivent jamais en même
  temps.
- PR ouverte en brouillon à la planification, mise à jour à chaque changement d'état, sortie du
  brouillon à la fin. Chaque PR de code porte un extrait de son fichier de lot.

### Compte rendu de chantier

Modèle validé par Huy le 2026-11-23 (cadrage, contrat « Compte rendu de chantier »). Six règles :
actions de l'opérateur en premier et numérotées ; trois états de lot (« livré, à relire »,
« livré avec des décisions à valider », « non livré, à reprendre ») ; chaque décision en six lignes ;
ce qui a été vérifié et ce qui ne l'a pas été ; langage du contrat de restitution ; lot ajouté en
cours de chantier signalé avec le lot qui l'a demandé. Une migration écrite et non exécutée figure
dans les actions de l'opérateur.

Règle 7 (décision 7 de cette fiche) : chaque action donne un geste précis, qui se copie tel quel :
le lien ou la commande exacte, ce qu'il faut y faire, puis ce qui se passe ensuite. En particulier :

- **Valider une décision** : approuver la PR du lot en la relisant. **La refuser** : poster sur la PR
  le commentaire `Décision N refusée : <motif>` ; ne fusionner ni cette PR ni celles des lots qui en
  dépendent ; ouvrir une session d'agent à la racine du dépôt et lui écrire la phrase donnée, construite
  depuis le choix retenu, l'option écartée et la ligne « Si vous refusez », avec la branche du lot et
  celles des lots qui en dépendent.
- **Relire et fusionner** : les PR de lot, avec leurs liens, dans l'ordre des dépendances ; une PR
  partie de la branche d'un autre lot se fusionne après lui.
- **Lot non livré** : pour un lot bloqué, le chemin de la fiche et ce qu'il faut y compléter sur la
  branche d'intégration (section `## Fiche à compléter` du fichier de lot), avec les commandes git,
  sinon la cause à lever ; puis la commande qui ouvre la session avec l'option allumée
  (`AI_CONTEXT_DEV_UNATTENDED=1 claude`, ou `codex`), depuis le dossier du dépôt donné en clair, et la
  phrase `Relance le lot <lot> du chantier <chantier>`. Un lot non abouti se reprend sur sa branche
  par une session ordinaire, puis sa PR sort du brouillon ou est fermée.
- **PR de suivi** : son lien en tête du compte rendu (clé `tracking_pr`) ; elle se fusionne en dernier,
  quand chaque PR de lot est fusionnée ou fermée et chaque lot non livré relancé ou abandonné.
- **Vocabulaire** : les mots du chantier sont expliqués dans une section finale « Mots utilisés ».

## Validation

Par lot :

- **Lot 1 :** l'inventaire existe, ses commandes de recherche le reproduisent, chaque arrêt a un
  sort et un contrôle.
- **Lot 2 :** variable absente, variable posée pour la session, variable héritée d'un terminal
  parent ; une clé de même sens dans un fichier de configuration du dépôt n'allume pas l'option ;
  `aic.sh dev` affiche l'état.
- **Lot 3 :** refus au lancement quand une fiche ne passe pas le contrôle strict, et quand le nom
  court est déjà pris par une branche de lot ; dans les deux cas, aucun fichier ni branche créé, code
  d'erreur, message qui nomme la fiche et la condition. Le message du mode sans validation humaine
  précède toute création.
  Étape [9/10] de `tests/unit/test-dev-launch.sh`, pour le refus de copie de la branche d'intégration : « création du dossier (mktemp) en échec », « lecture de la branche (git archive) en échec » et « extraction (tar) en échec » nommées, première ligne du message d'erreur seulement, bornée à 200 caractères, dossier temporaire supprimé, code 4 ; garde : une branche qui versionne à sa racine les noms de l'archive et du sous-dossier d'extraction est copiée sans refus.
- **Lot 4 :** plan en losange refusé ; plan avec un élément de fiche sans lot refusé ; fiche à deux
  périmètres annoncés qui donne au moins un lot par périmètre ; un exemple complet de fichier de lot
  par état respecte le tableau des clés ; option allumée sans yq v4 : lancement et contrôle d'un
  fichier de lot refusés, rien de créé.
- **Lot 5 :** les trois sorties de la boucle vérifiées séparément (revue favorable : PR ordinaire ;
  blocage : ni commit, ni push, ni PR ; absence de progrès : PR en brouillon) ; boucle longue (le nombre de défauts ouverts baisse pendant huit rondes : aucun arrêt
  avant la revue favorable, `rounds` vaut 8) ; lot non abouti (deux rondes sans baisse : PR en
  brouillon, preuve « non abouti » acceptée) ; la même preuve refusée option éteinte et pour une PR
  qui n'est pas en brouillon ; aucun autre contrôle désactivé.
- **Lot 6 :** lot non livré au milieu d'une fiche (le troisième lot part de la branche du premier,
  la branche en brouillon d'un lot non abouti ne sert jamais de base) ; deux lots d'une même fiche
  (le contrôle de fraîcheur passe sans modification) ; lot complémentaire et ses variantes (chaîne,
  reprise, échec, dossier disparu) ; débat sans accord et débat en échec technique ; relance d'un lot
  bloqué avec et sans dossier de travail ; la procédure de l'option ne cite aucune commande de la
  famille « Arrêts des commandes que la chaîne n'appelle pas ».
- **Lot 7 :** le compte rendu d'un chantier d'essai respecte les six règles ; la description de la
  PR de suivi tient dans la limite de l'hébergeur.
- **Lot 8 :** chantier de trois lots, dont un qui rencontre un choix et un qui rencontre un
  blocage, sur une fiche à deux périmètres : deux PR de code, une décision en six lignes, un lot non
  livré avec sa raison, aucune question de passage de relais, PR de suivi qui liste les actions dans
  l'ordre. Deux lots parallèles qui changent d'état au même moment apparaissent tous deux sur la
  branche de suivi. Un chantier qui franchit le seuil de taille de contexte continue sans question.
  Critère de fin du Résumé.
- **Lot 9 :** livraison quand la revue adverse n'a ni `blocker` ni `major` ouvert et que la revue de complétude
  n'a aucun manque majeur, mineurs listés dans `## À vérifier avant fusion` ; ronde suivante sur un « go avec
  réserves » qui garde un `major` ; ronde suivante sur un manque majeur de complétude malgré un adverse « go » ;
  refus quand les revues d'une ronde ne portent pas sur le même delta ; non abouti calculé sur `blocker` et
  `major` seulement (des mineurs qui montent sans majeur ne l'arrêtent pas, des majeurs qui stagnent deux rondes
  l'arrêtent) ; refus (code 2, fichier intact) d'une ronde dont l'empreinte égale celle de la ronde
  précédente, de l'ancien `--open=`, d'une revue `adverse` absente ou répétée, d'un
  type exigé par `required_reviews` absent, d'un type non exigé présent, et de mineurs ouverts sans `## À vérifier avant fusion` ; livraison d'une ronde où ne restent que des notes, sans
  section exigée ; preuve exportée dont `delta:` diffère de l'empreinte de la ronde livrée : refusée par
  `aic.sh dev check-lot <fichier-de-lot> --proof=<preuve>` (code 4, empreintes nommées, fichier intact) et par
  `check-review-evidence.sh --require-delta` (contrôle existant, qui lie la preuve au delta courant) ; ligne de
  l'ancien format lue comme bloquants et majeurs ; `required_reviews` absente (vaut `[adverse]`), valide, vide,
  avec doublon, avec type invalide et sans `adverse`, dans `aic.sh dev plan` comme dans `aic.sh dev check-lot` ;
  persistance puis reprise d'une ronde à deux types de revue (sommes et détail relus à l'identique) ; option
  éteinte : rien ne change.

Transverse, à chaque lot :

- **Option éteinte :** la suite complète reste verte sans modification des tests existants.
- **Option allumée :** chaque contrôle qui porte sur un accord humain, sur la ronde unique ou sur le
  périmètre unique est doublé. Relevés à relire au lot 1 : `test-aic-dev-workflow-contract.sh` (qui
  impose aussi la limite de 200 lignes de `dev.md`), `test-surface-manifest.sh`,
  `test-check-skills-parity.sh`, `test-task-completion-states.sh` et le contrôle de dérive entre le
  modèle et son propre dépôt.

## Droits / accès

Sans objet pour le modèle : l'option ne crée aucun droit. Celui qui lance un chantier doit pouvoir
pousser les branches du chantier et ouvrir des PR, comme pour le développement autonome actuel. Le
droit de fusionner reste à l'opérateur et n'est jamais utilisé par la chaîne.

## Données

Sans objet : l'option ne crée ni ne migre aucune donnée. Les fichiers de lot sont des documents
versionnés sur la branche de suivi. Conséquence acceptée au cadrage (décision 18) : le nom du poste
et le chemin du dossier de travail d'un lot bloqué entrent dans l'historique du dépôt quand la PR de
suivi est fusionnée.

## UX

Sans objet : aucun écran. La lecture humaine du chantier est le compte rendu (contrat « Compte rendu
de chantier »).

## Observabilité

- `aic.sh dev` montre l'état de l'option ; la commande de lancement l'annonce avant toute création.
- Les fichiers de lot et la PR de suivi sont la trace du chantier ; le compte rendu en est la
  lecture humaine.
- Un lot bloqué ou en attente nomme son poste et son dossier de travail dans `host` et `worktree`.

## Déploiement / rollback

- Livré dans une version mineure du modèle, l'option éteinte par défaut ; `MIGRATION.md` et
  `CHANGELOG.md` décrivent l'option et sa variable.
- Retour arrière : ne plus poser la variable. Option éteinte, le modèle se comporte comme avant ;
  aucune donnée n'est à migrer.
- Chaque lot est livré par sa propre branche et peut être défait sans toucher aux précédents, sauf
  les lots 2 et 3 dont tous les autres dépendent.

## Risques

- **Consignes modifiées par l'allègement en parallèle.** Les mêmes fichiers changent dans
  `quality/allegement-regles-fin-de-tache` ; un lot qui part d'un état périmé produit des conflits ou
  des consignes contradictoires. Parade : décision 3 de cette fiche.
- **Limite de 200 lignes de `dev.md`.** Il reste environ 74 lignes ; l'option risque de la dépasser.
  Parade : fichier séparé, décidé au lot 6.
- **Réserves de relecture acceptées au cadrage.** Aucun plafond sur les lots complémentaires
  (décision 24) : la fin d'un chantier n'est pas bornée par un nombre. L'inventaire des arrêts
  manquait au cadrage (décision 21) : il est le lot 1 ici.
- **Cadrage sans revue favorable.** Ses trois relectures par un second agent étaient bloquantes ; Huy
  a clos le cadrage en acceptant les réserves. Les décisions 26 et 27 n'ont été relues par aucun
  second agent. Un constat de ce genre trouvé à l'implémentation remonte à Huy.
- **Variable restée posée dans un terminal.** Parade : affichage obligatoire au lancement.
- **PR ordinaire ouverte à la main sur la branche d'un lot non abouti.** Limite acceptée au cadrage
  (décision 27) ; la marque « non abouti » reste le signal.

## Cross-refs

- `workflow/aic-dev-skill` : le développement autonome que l'option étend ; ses consignes
  deviennent conditionnelles.
- `workflow/dev-plan-skill` : `aic-dev-plan` produit le plan de découpage du chantier.
- `workflow/subagent-contract` : rôle de coordinateur et vocabulaire « chantier en plusieurs lots ».
- `workflow/agent-behavior` : contrat de restitution appliqué au compte rendu.
- `quality/review-evidence-gate` : propriétaire du contrôle de preuve étendu au lot 5.
- `quality/allegement-regles-fin-de-tache` : chantier parallèle sur les mêmes consignes.
- `core/aic-review-adverse-ai` : revue par un second agent et revue de vérification, utilisées par
  la boucle de correction.

## Historique / décisions

- 2026-12-11 (correctif) : `dev check-lot` refusait tout fichier de lot sain avec yq 4.45.2, 4.45.3 ou 4.45.4 (« l'en-tête n'est pas une table de clés »), alors que `doctor.sh` y voyait un yq v4 valable. Cause prouvée dans le code de yq : de 4.45.2 à 4.45.4, l'opérateur `+` rend l'opérande présent quand l'autre manque (notes de version : « Fixing add when there is no node match #2325 », retiré en 4.46.1, « Fixed 'add' operator when piped in with no data »), donc `select(false) | "N" + …` écrivait « N ». Correction dans `dev-batch.sh` et son gabarit : chaque ligne des deux filtres part d'un texte tiré du nœud et reçoit son préfixe par `sub("^"; …)`, sans `+` sur un opérande absent ; messages et codes de sortie inchangés. Test : motif de `rejet-24` réduit à la partie commune (yq 4.53 et suivants ajoutent « (value: 27) » en fin de message), et contrôle du texte du script qui interdit de nouveau la forme fautive. Preuve : `tests/unit/test-dev-batch.sh` vert (510 contrôles) avec quinze versions de yq, de 4.43.1 à 4.54.3 ; avant correction, rouge avec 4.45.4 (59 échecs) et 4.54.3 (1 échec). `doctor.sh` inchangé : le moteur ne dépend plus de la version.
- 2026-12-09 (traversée par `workflow/agent-behavior`, règle « Corriger un défaut ») : dans `inventaire-arrets-humains.md`, deux numéros de ligne recalés (I-25 `posture.md:31` → `64`, I-28 `aic-review/workflow.md:39-42` → `42-45`) et note de recalage ajoutée en tête. Aucun candidat, sort ni contrôle ne change : le seuil de recul de la nouvelle règle est une étape d'analyse, sans arrêt nouveau.
- 2026-11-23 : cadrage clos dans bob-cadrage (27 décisions), fiche créée ici sur le « go » de Huy,
  sur la version `v1.18.0-27-gbfc4f15` du modèle.
- 2026-11-23 : onzième famille du contrat « Sort des validations humaines » (« Arrêts des commandes
  que la chaîne n'appelle pas : conservés »), ajoutée sur la réponse de Huy « oui, ajoute la onzième
  famille » ; elle range I-45 à I-49 de l'inventaire.
- 2026-11-23 : rappel de taille de contexte rattaché aux contrôles par script ou hook (I-50), sur la
  réponse de Huy « option 1 » : conservé, il n'arrête rien option active ; parade ajoutée au lot 4,
  contrôle au lot 8.
- 2026-11-23 : lot 2 (activation) réalisé : variable lue seule dans l'environnement, valeur `1`
  seule, état affiché par `aic.sh dev`, test dédié. Numéros de ligne de l'inventaire recalés sur
  `24824ca` (lot 4 de l'allègement et `aic.sh`), sans changement de sort.
- 2026-11-24 : lot 3 (lancement) réalisé : `aic.sh dev launch`, clé `delivery.pr_draft`, test
  dédié. Inventaire recalé sur `75054af` ; I-51 (refus du lancement) ajouté aux contrôles par
  script, l'annonce du mode écartée comme annonce sans attente ; échec d'ouverture de PR en cours
  de chantier confirmé comme blocage (I-14).
- 2026-11-24 : lot 4 (planification) réalisé : `aic.sh dev plan` et `dev-batch.sh`, clé
  `secondary_scopes`, test dédié ; un arrêt levé (I-09, plan seul sans commit) ; inventaire recalé
  sur `16b56c6`.
- 2026-11-24 : décision 6 de la fiche, « yq obligatoire » option allumée (Huy) : condition « yq
  v4 » de `dev launch`, syntaxe des fichiers de lot jugée par yq seul. Branche du lot 4 intégrée
  sur `origin/main` (`e8137dd`, lot 4b de l'allègement) ; inventaire recalé, sans changement de
  sort (524 candidats, aucun non couvert).
- 2026-11-24 : lot 5 (boucle de correction et lot non abouti) réalisé : `aic.sh dev round`, verdict de
  preuve « non abouti » (relais vers `quality/review-evidence-gate`), lecture de l'option dans
  `_lib.sh` ; deux arrêts levés option active (ronde unique, second `blocked`). Étape 0 préalable :
  réserves de la passe 9 du lot 4 levées (`d6028d5`).
- 2026-11-24 : lot 6 (trancher ou mettre de côté) réalisé : `dev-chantier.md`, renvois conditionnels,
  `aic.sh dev base`, `complement` et `relaunch` ; arrêts levés option active : cas D, `go` de chaque
  lot, passages de relais, réponse humaine de la reprise ; réserves N1 et N2 du lot 5 levées.
- 2026-11-24 : lot 7 (compte rendu de chantier) réalisé : `aic.sh dev report` et `aic.sh dev finish`, clé
  facultative `delivery.pr_update_cmd`, sections du corps d'un fichier de lot ; arrêt levé option active : la PR
  de suivi sort du brouillon sans accord ; I-37 et I-38 repris dans le compte rendu.
- 2026-11-24 : lot 8 (recette) joué sur un dépôt d'essai rendu par Copier : scénarios de la section
  Validation tenus, deux défauts bornés corrigés, critère de fin passé par un lecteur naïf (agent) ; fiche
  laissée active, en phase `review`, jusqu'à la confirmation du critère par Huy. Inventaire recalé, sans
  changement de sort.
- 2026-11-24 : décision 7 (Huy), un geste précis par action du compte rendu ; gestes de refus et de
  relance retenus par la coordination, sans nouveau script ; clé `tracking_pr` ; relance demandée par
  l'opérateur dans `dev-chantier.md`. Fiche toujours active, en phase `review`.
- 2026-11-25 : critère de fin confirmé par Huy après lecture du nouveau compte rendu d'essai (« Oui, clore
  la fiche ») ; fiche close (`status: done`). Points laissés à son arbitrage, hors de cette fiche : base
  d'une PR de lot parti de la branche d'un autre lot, clé facultative `delivery.pr_update_cmd`.
- 2026-11-27 : réouverture pour le lot 9 (livraison par gravité), sur le « Oui, cadre-la » de Huy puis son
  choix « Garder ma décision » après un lot non abouti. Origine : mesure du chantier
  `2026-11-26-socles-techniques` et règle de l'opérateur du 27/11 (lots 04 à 11) portée dans le modèle.
- 2026-11-27 : lot 9 implémenté par aic-dev. `aic.sh dev round` prend une option `--review=<type>,<empreinte>,<bloquants>,<majeurs>,<mineurs>`
  par revue exigée et livre sur absence de `blocker` et de `major` ; clé `required_reviews` (contrôlée par
  `check-lot`, posée par `dev plan` depuis la colonne facultative « Revues » du plan) ; ligne de `## Rondes` à
  sommes, empreinte entière et détail par type ; ancien `--open=` refusé ; option éteinte : `round` rend 3
  avant toute lecture des arguments ; `check-lot --proof=<preuve>` compare les empreintes de la ronde qui livre,
  de la preuve et du delta indexé (constat bloquant de la première revue Codex). `.ai/review/application-review.md` inchangé : son exception renvoie déjà
  toute la boucle de l'option à `dev-annexe.md`, « Ronde de correction », qui porte la règle.
- 2026-11-27 : lot 9 fusionné (PR #32, `c96b9b09`) ; fiche close de nouveau (`status: done`) sur l'accord de
  Huy (« Oui, clos-la »). Les deux points « À vérifier avant merge » de cette PR restent ouverts, à son
  arbitrage ; ils sont recopiés dans l'entrée finale du journal.
- 2026-11-28 : plan de test, de vérification et de validation ajouté en annexe (`aic-dev-chantier-autonome/plan-de-validation.md`), sans changement de contrat ni de statut : vérification du lot 9 sur un dépôt rendu par Copier et validation par un vrai chantier conduit par des agents, jamais jouée de bout en bout jusqu'ici. Le mineur N1 et le test possiblement instable restent ouverts, à l'arbitrage de Huy.
- 2026-11-28 : mineur N1 de la revue du lot 9 levé sur demande de Huy (« corrige/améliore/fiabilise si besoin ») : la section « Validation » cite `aic.sh dev check-lot --proof` (code 4) pour la preuve d'une autre empreinte, à côté de `check-review-evidence.sh --require-delta` ; le plan de validation sépare la sortie `not-converged` de `dev round`, le dépôt de la preuve et l'ouverture de la PR en brouillon (relecture Codex du plan).
- 2026-11-28 : seconde relecture Codex du plan : le passage « Réalisé le 2026-11-24 » du lot 5 est marqué comme historique (`--open=` refusé depuis le lot 9) ; V7c du plan donne l'invocation complète de `delivery.pr_create_cmd`.
- 2026-11-28 : niveau 2 du plan de validation joué sur un dépôt rendu par Copier depuis la v1.22.0 (dépôt distant local, faux script de PR, aucun service externe) : V1 à V7c verts, 27 contrôles ; V8 renvoie à la suite complète du modèle, le dépôt rendu n'ayant pas de suite propre. `test-freshness-shared-policy.sh` rejoué cinq fois en parallèle : cinq succès.
- 2026-12-07 : test `tests/unit/test-dev-batch.sh` rendu robuste ; le message d'erreur de yq pour un caractère de contrôle varie selon sa version, le motif attendu est commun aux versions, et le refus est affiché quand un cas accepté échoue. Aucun changement de comportement du produit.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `tests/unit/test-dev-batch.sh`. Comportement propre à cette fiche inchangé.
- 2026-12-25 — correctif du 2026-12-11 repris sur la version 2.1.1. Portée constatée en relecture : yq 4.45.2 à 4.45.4 acceptés de nouveau ; les versions 4.18.1 et antérieures restent refusées par `check-lot`, comme avant.
- 2026-12-21 (reprise ponctuelle, lot « boucles qui écrivent », périmètre workflow, pilote du chantier « AI Context plus fiable ») : avec le Bash 3.2 de macOS, une boucle nourrie par `< <(…)` qui écrit sur la sortie standard, elle-même ou par une fonction, pendant que son processus enfant se termine, voit son écriture interrompue (« Interrupted system call ») : message d'erreur parasite, ligne parfois perdue. Cinq boucles par fichier, dix avec le miroir (`dev-batch.sh` et `template/.ai/scripts/dev-batch.sh.jinja`), lisent désormais toute leur entrée avant d'écrire : `batch_load` (liste des lots), `cmd_round` (historique des rondes) et les trois boucles de `check_lot_file` qui refusent par `lot_refuse` ou `lot_key_refuse` (caractères refusés, `required_reviews`, valeurs lues différemment). Rouges avant correction sous Bash 3.2.57, sortie pleine ou lecteur lent : `batch_load` (refus du lot sur deux lignes perdu, 3 sur 3), `cmd_round` (erreur parasite, 3 sur 3), `check-lot` sur 600 caractères refusés (3 sur 3) et sur 600 types de revue refusés (2 sur 4) ; la boucle des valeurs lues différemment n'a pas donné de rouge (0 sur 4) et suit la même cause. Sorties et codes de retour identiques avant et après sur ces cas. Laissés, non exposés : `report_build` (ses deux appelants envoient sa sortie dans un fichier), `write_batch` et la ligne de métadonnées (écritures dans un fichier), `validate_plan` (fichiers et tubes) ; `aic-fleet-status.sh` (`process_project` n'écrit que dans des variables, la restitution vient après les boucles), non modifié. Garde `tests/unit/test-loop-write-no-child.sh` : quatre exceptions retirées, `batch_load` et `cmd_round` dans le script et dans son miroir ; les trois boucles de `check_lot_file` n'y figuraient pas, car la garde ne voit pas une écriture faite par une fonction appelée ; restent les deux exceptions de `report_build`.
  Scénario ajouté à `tests/unit/test-dev-batch.sh` : `check-lot` lancé sous `/bin/bash` 3.2 avec 600 caractères refusés puis 600 types de revue refusés, sortie lue lentement ; il échoue si un refus manque ou si « Interrupted system call » apparaît, et s'annonce sauté sans `/bin/bash` 3.2 ou sans perl. Rouge 10 fois sur 10 sur le `dev-batch.sh` de 3b153383, vert 10 fois sur 10 sur le code corrigé, environ 3,5 secondes.
  Passage de relais (le test de garde appartient à `core/feature-index-cache`) :

  ```
  HANDOFF
    from_scope: workflow
    to_scope: core
    status: prêt (confirmé par l'utilisateur le 2026-12-21 ; question : « Confirmes-tu le passage de relais du périmètre workflow vers core pour ce lot, ou préfères-tu que je sépare ? » ; réponse : « Oui, je confirme » ; accord limité à ce lot : retrait des quatre exceptions du test de garde et ligne de trace dans core/feature-index-cache)
    files_touched: [tests/unit/test-loop-write-no-child.sh, .docs/features/core/feature-index-cache.md]
    pending: [relecture croisée unique sur le contenu final ; suite complète]
    risks: [la garde refuse une exception disparue : la retouche du test ne peut pas partir dans un lot séparé sans laisser un commit rouge ; le test change seulement sa liste d'exceptions et son commentaire, aucune autre attente]
  ```
- 2026-12-21 (reprise ponctuelle, lot « tests instables, premier pas : le refus de lancement dit sa cause », périmètre workflow, pilote du chantier « AI Context plus fiable ») : le refus de `aic.sh dev launch` quand la copie de la branche d'intégration échoue jetait l'erreur de la commande en cause ; il dit maintenant l'étape et l'erreur (contrat : « Conditions d'activation »). Lecture et extraction se font en deux temps au lieu d'un tube, pour que l'erreur gardée soit celle de l'étape en échec : l'archive est écrite dans le dossier temporaire, à côté du sous-dossier d'extraction, jamais dedans, et la sortie de la commande supprime le dossier temporaire entier. Étape [9/10] de `tests/unit/test-dev-launch.sh` étendue : création impossible, lecture de la branche en échec (faux `git` qui n'échoue que sur `archive`), extraction en échec (faux `tar` à message de plus de 200 caractères sur deux lignes) ; quatre contrôles rouges sur le `aic.sh` de 1fcf04f7, test entier vert après correction. Garde ajoutée à la même étape, sur une relecture croisée refusée (preuve `review/2026-12-21-070078e3.md`) : une branche d'intégration qui versionne à sa racine `.aic-dev-launch-base.tar`, `base.tar` et `copie` est copiée sans refus. Laissés tels quels dans la même commande, hors du passage autorisé : l'erreur de `check-baseline-regression.sh --plan`, celle de la lecture de `progress.phase` (refus « phase « illisible » »), et celles des listes de noms pris (`git ls-tree`, `git for-each-ref`).
  Passage de relais (`.ai/scripts/aic.sh` et son miroir appartiennent à `core/aic-surface-canonical`). Échange du 2026-12-21 entre le pilote et l'utilisateur, cité mot pour mot :
  - message du pilote : « Le premier est celui des tests instables. Trois fois aujourd'hui, une suite complète a été rouge puis verte sur le même contenu ; pour un de ces tests, le message de refus jette l'erreur de la commande qui a échoué. Le premier pas est de lui faire dire sa cause : le script est dans le périmètre core, son test dans le périmètre workflow. » ;
  - option proposée : « Confirmer le passage de relais », conséquence annoncée : « Je lance le lot. La prochaine panne dira sa cause, mais il faut attendre qu'elle se reproduise. » ;
  - question : « Confirmes-tu le passage de relais du périmètre workflow vers core pour le lot des tests instables, ou préfères-tu mesurer d'abord ? » ;
  - réponse de l'utilisateur : « Oui, je confirme ».
  L'échange désigne le script et son test par leur périmètre, pas par leur nom de fichier ; les fichiers sont ceux de `files_touched`.

  ```
  HANDOFF
    from_scope: workflow
    to_scope: core
    status: prêt (confirmé par l'utilisateur le 2026-12-21 pour le lot des tests instables, échange cité ci-dessus ; accord limité à ce lot)
    files_touched: [.ai/scripts/aic.sh, template/.ai/scripts/aic.sh.jinja, .docs/features/core/aic-surface-canonical.md]
    pending: [seconde relecture croisée sur le contenu final ; suite complète]
    risks: [le début du refus reste identique, seuls l'étape et le message s'ajoutent à la fin de la ligne ; la copie de la branche est extraite dans un sous-dossier du dossier temporaire, l'archive à côté]
  ```
