# Worklog — workflow/aic-dev-chantier-autonome

## 2026-11-23 — création

- Feature créée via `.ai/workflows/feature-new.md`
- Scope : workflow
- Intent initial : Option de chantier autonome d'aic-dev — enchaîner tous les lots jusqu'aux PR sans
  validation humaine
- Déclencheur : demande de Huy du 2026-11-23, après la clôture du cadrage dans bob-cadrage (fiche
  `workflow/dev-autonome-sans-validation-humaine`, PR 1662 et 1664 fusionnées). Proposition de fiche
  validée par un « go » : id, périmètre, huit lots et leur ordre, coordination avec l'allègement,
  passage de relais au lot 5, aucun chemin personnel.
- Recherche préalable : `features-search.sh` (« chantier autonome sans validation humaine »,
  « unattended lots batches compte rendu ») et `docs-search.sh --stage features` (termes `UNATTENDED`
  et `batches`) reviennent vides ; aucune fiche ne couvre le sujet.
- Faits relevés sur `v1.18.0-27-gbfc4f15` :
  - `tests/unit/test-task-completion-states.sh` n'exige plus « accord humain » qu'aux lignes 50 et
    93 ; `dev.md.jinja`, `dev-annexe.md.jinja` et `initiative-contract.md.jinja` n'en contiennent
    plus aucune (`grep -c`) : effet du lot 2 de `quality/allegement-regles-fin-de-tache` ;
  - `.ai/workflows/dev.md` compte 126 lignes pour une limite de 200
    (`tests/unit/test-aic-dev-workflow-contract.sh:36-37`) ;
  - le lot 3 de l'allègement est en cours dans un autre dossier de travail
    (branche `refactor/restitution-chargement-allege`).
- Aucun lot démarré.

## 2026-11-23 — relecture croisée

- Codex (`gpt-6-astra`, relecture croisée) : « go avec réserves », un constat majeur : le lot 5
  rendait « non abouti » toute sortie de la boucle, blocage compris, contre l'invariant « un lot
  bloqué ne pousse aucun code ».
- Corrigé : chaque sortie a son sort (revue favorable : livraison ordinaire ; blocage : ni commit,
  ni push, ni PR ; absence de progrès : non abouti), et la validation du lot 5 les vérifie
  séparément.

## 2026-11-23 — lot 1, inventaire des arrêts humains

- Inventaire écrit dans `aic-dev-chantier-autonome/inventaire-arrets-humains.md`, sur
  `v1.18.0-31-ge3587a6`, et ajouté aux `touches`. Méthode en trois étages, commandes en tête du
  fichier : lecture intégrale des consignes du développement autonome, motifs sur le reste du
  modèle (516 lignes candidates rendues, 541 dans le gabarit), recherche des scripts qui attendent
  une saisie (aucun).
- Extraction confiée à deux sous-agents en lecture seule (Sonnet) ; classement par famille, sort et
  contrôle fait en session, citations décisives vérifiées sur le dépôt.
- 97 consignes regroupées en 49 lignes. Chaque ligne a un sort et un contrôle (test existant option
  éteinte, ou lot qui le crée ; lot de validation option active).
- Remontés à Huy : les arrêts des commandes que la chaîne n'appelle pas n'ont pas de famille dans le
  contrat ; le seuil de taille de contexte n'a ni famille ni sort sûr.
- Points pour les lots 3, 5, 6 et 8 notés dans l'inventaire (budget de correction ambigu, exception
  d'`aic-ship`, échappatoires des hooks, code de sortie du hook de commit).

## 2026-11-23 — lot 1, rapprochement des candidats

- Script `aic-dev-chantier-autonome/rapprocher.py` ajouté aux `touches` : il lit les candidats de
  l'étage 2 sur son entrée et les compare aux zones de l'inventaire (retenus, contrôles, arrêts
  remontés à Huy, écartés). Résultat : 516 candidats, 250 retenus, 28 contrôles, 2 remontés à Huy,
  236 écartés, aucun non couvert, aucune ligne à la fois retenue et écartée.
- 65 candidats rangés, plages de l'annexe resserrées ; deux références fausses retirées
  (`dev.md:9` dans I-20, `dev.md:11` dans I-06), trouvées avec l'option `--relire`.
- I-25 : `check-shims.sh` ne vérifie que la parité des copies du condensé, pas la présence de
  « Une question à la fois » ; contrôle ramené à « aucun test dédié ».
- Seuil de contexte : branchement du rappel vérifié (événement d'envoi de message seulement, Claude
  et Codex) ; sort proposé pour le coordinateur du chantier, en attente de Huy.
- Coordination : le lot 4 de l'allègement a 29 fichiers modifiés et indexés sans commit, dont des
  surfaces de I-11, I-26, I-33, I-43 et I-44.
- Relecture Codex (`gpt-6-astra`, `high`, niveau `standard`) : « go avec réserves », deux constats
  majeurs, corrigés. I-21 mêlait le changement cassant (toujours un choix) et la migration, la
  sécurité ou l'accès (choix seulement si la fiche le prévoit) : séparés. WC:105 ne vérifie que la
  mention « Liste fermée » : I-16, I-21 et I-22 passent à « aucun test dédié ».
- Seconde relecture Codex : les deux constats levés, un nouveau (même famille : un test cité ne
  vérifie pas la consigne). Corrigé : I-23 cite WC:57 (dépendance non prévue) ; I-32 et I-33 citent
  WC:58 (« seconde correction ») ; DL ne couvre que le renvoi du juge pour I-34 et rien pour I-35
  (« aucun test dédié »). Ces dernières corrections n'ont pas encore été relues ; une passe finale
  suivra les réponses de Huy, qui modifieront de toute façon l'inventaire.
- Chaque test cité relu par son contenu : couverture partielle désormais écrite pour I-08 (seul
  « aucun agent »), I-19 (renvoi et mention de la liste, pas l'arrêt), I-28 (seul le repli sans
  modèle) et I-38 (seules les fiches co-propriétaires) ; I-45 passe à « aucun test dédié », SP:39-52
  ne testant que la tolérance du contrôle de parité sur des fichiers d'essai.

## 2026-11-23 — lot 1, onzième famille

- Réponse de Huy, transmise par la session de coordination : « oui, ajoute la onzième famille ».
- Contrat « Sort des validations humaines » : ligne « Arrêts des commandes que la chaîne n'appelle
  pas : conservés » ajoutée ; lot 6 et sa validation vérifient que la procédure de l'option ne
  renvoie vers aucune de ces commandes.
- Inventaire : I-45 à I-49 rangés en F11 ; premier point bloquant de la fiche retiré. Reste en
  attente de Huy : le sort du seuil de taille de contexte.

## 2026-11-23 — lot 1, seuil de taille de contexte

- Réponse de Huy, transmise par la session de coordination : « option 1 », avec une parade : le
  coordinateur ne lit que les fichiers de lot, jamais le détail de chaque lot.
- Inventaire : ligne I-50 dans F10 (rappel conservé, n'arrête rien option active ; la chaîne ne met
  jamais `session_warn_tokens` à 0) ; contrôle option éteinte : `test-pre-turn-reminder-session.sh`
  lignes 86-94 ; option active : lot 8.
- Fiche : parade et hypothèse « les retours de lot déclenchent le rappel » au lot 4, scénario au
  lot 8, dernier point bloquant retiré. L'inventaire compte 50 lignes.
- Relecture Codex finale (`gpt-6-astra`, `high`, delta `sha256:92f8c499…`) : « go avec réserves » ;
  les trois constats précédents levés, un nouveau de la même famille : CCF ne teste pas le refus de
  fraîcheur. I-42 déclare désormais cette couverture partielle. Règle d'arrêt tenue (trois passes) :
  cette dernière précision n'a pas été relue.
- Passe Codex courte avant commit (accord de Huy « oui, passe courte puis commit ») : « go avec
  réserves », la précision I-42 levée ; un constat mineur : I-18 et I-22 inversaient
  `initiative-contract.md:24` (choix produit) et `:25` (suppression). Corrigé, preuve refaite.

## 2026-11-23 — lot 2, activation

- Exécution en session (accord de Huy transmis par la session de coordination), dans le dossier de
  travail `wt/aic-lot2-activation`, branche `feat/chantier-autonome-activation` partie de `24824ca`.
- Décision 3 : `quality/allegement-regles-fin-de-tache` n'a rien de nouveau depuis son lot 4
  (`80d03ea`, fusion `9d3c31c`) ; `git log` sur sa fiche et son worklog s'arrête là. Aucun conflit de
  consigne.
- Décision 2 : rapprochement relancé sur `24824ca` avant toute modification :
  `non_couverts=15`, tous dans `.ai/quality/QUALITY_GATE.md` (+2 lignes après la ligne 6) et
  `.ai/workflows/quality-gate.md` (+9 après la ligne 6, +3 après la 25, +2 après la 74), décalés
  par le lot 4 de l'allègement. Références recalées une par une, sans changement de famille, de sort
  ni de contrôle ; aucun nouveau candidat. Après la modification d'`aic.sh` (+15 lignes après la 819,
  +3 après la 966), `non_couverts=5` : références d'I-05, I-14, I-29 et I-46, et une ligne de l'annexe des écartés, recalées.
  Résultat final : `candidats=516 retenus=250 controles=30 huy=0 ecartes=236 non_couverts=0
  doubles=0`, et 541 candidats côté gabarit, comme au lot 1. La nouvelle ligne d'état ne contient
  aucun mot du motif de recherche.
- Implémentation : `_dev_unattended_label` dans `aic.sh` et son gabarit (copie identique,
  `check-dogfood-drift.sh` vert). La variable n'est lue que là, par `${AI_CONTEXT_DEV_UNATTENDED+x}` ;
  seule la valeur exacte `1` allume. Sortie d'`aic.sh dev` inchangée hors de la nouvelle ligne.
- Tests : `tests/unit/test-dev-unattended.sh` (24 vérifications) : absente, posée pour la commande,
  héritée d'un parent qui l'exporte (et non héritée sans export), neuf autres valeurs, clés de même
  sens dans `.ai/project/config.yml`, `.ai/config.yml` et un fichier forcé par
  `AI_CONTEXT_CONFIG_FILE`, sortie identique hors ligne d'état, lecture limitée à la fonction.
  Vérifié contre deux copies faussées du script : accepter « true » (1 échec) et lire la clé
  `dev.unattended` dans les fichiers (3 échecs).
- Documentation : `docs/variables.md` (ligne `AI_CONTEXT_DEV_UNATTENDED`), `CHANGELOG.md`
  (section « Nouveau » sous [Unreleased]). `MIGRATION.md` inchangé : rien à faire pour un projet.
- Fait relevé : ce dépôt déclare une commande d'ouverture de PR (`.ai/project/config.yml:38`,
  `delivery.pr_create_cmd`) ; l'exécution en session reste le choix de Huy.
- Relecture Codex croisée (`gpt-6-astra`, `high`, niveau `risky` calculé par `review-level.sh`,
  delta `sha256:94048fb8…`) : « go avec réserves », aucun défaut. Réserve unique : le bac à sable du
  relecteur interdisait le dossier temporaire, il n'a donc pas exécuté le test. Levée par la suite
  complète lancée en session : `UNIT_TESTS: ok total=106 passed=106 failed=0`, dont
  `PASS test-dev-unattended`, et `BASELINE: ok reason=suite-verte`. Chemins absolus retirés des
  liens de la preuve (hygiène du texte).

## 2026-11-24 — lot 3, lancement d'un chantier

- Exécution en session (mandat d'autopilote de Huy, relayé par la session de coordination), dans le
  dossier de travail `wt/aic-lot3-lancement`, branche `feat/chantier-autonome-lancement` partie de
  `75054af`.
- Décision 3 : `quality/allegement-regles-fin-de-tache` n'a rien de nouveau depuis son lot 4
  (`80d03ea`, fusion `9d3c31c`) ; aucun conflit de consigne.
- Décision 2 : rapprochement relancé sur `75054af` avant toute modification : `candidats=516
  retenus=250 controles=30 huy=0 ecartes=236 non_couverts=0 doubles=0`, 541 côté gabarit. Après
  modification, 29 non couverts : décalages de `dev.md` (+1 après la ligne 32) et d'`aic.sh` (+2
  après la 64, +235 après la 989, +1 après l'ancienne 1190, correction de revue comprise), recalés (36 références,
  sans changement de famille, de sort ni de contrôle), plus quatre nouveaux candidats d'`aic.sh` :
  l'annonce du mode (1073-1074, annexe « annonce sans attente ») et le refus du lancement (1141,
  1147, nouvelle ligne I-51 en F10). Résultat final : `candidats=520 retenus=250 controles=32 huy=0
  ecartes=238 non_couverts=0 doubles=0`, 545 côté gabarit. I-14 : l'échec d'ouverture de PR en
  cours de chantier est confirmé comme blocage (câblé au lot 6).
- Choix tranchés (mandat : la fiche laisse la forme au lot) :
  1. **Forme** : `aic.sh dev launch <nom-court> <scope/id>... [--base=<branche>]`, sous-commande de
     `dev`. Raison : même patron que `migrate plan|all` ; aucune nouvelle route au contrat public
     (`test-surface-manifest.sh` inchangé) ; `aic.sh dev` sans argument ne change pas. Écarté : une
     route `dev-batch` (nouvelle route publique à geler) et un drapeau `--batch` (mêle l'affichage
     toujours à 0 et un refus en code 4). Les fiches sont des arguments : sans elles, les conditions
     « pour chacune de ses fiches » ne sont pas vérifiables.
  2. **Rien n'est créé, même en succès.** Raison : la fiche confie au lot 4 la création du dossier,
     de la branche de suivi et de sa PR. Coût d'un refus : `aic-dev-plan` devra appeler la commande
     avant de créer.
  3. **Codes** : 0 réunies, 2 usage invalide, 3 option éteinte, 4 condition non réunie. Toutes les
     conditions sont vérifiées et listées, pas seulement la première fausse, pour corriger en une fois.
  4. **PR en brouillon** : clé `delivery.pr_draft: true` + variable `AIC_PR_DRAFT=1` passée à
     `delivery.pr_create_cmd`. Raison : déclaration explicite, vérifiable sans lancer ni lire la
     commande (ai_context appelle un script) ; une seule commande d'ouverture. Écarté : une clé
     `delivery.pr_create_draft_cmd` séparée (configuration en double). Les deux clés sont exigées :
     dans un chantier, aucune PR ne s'ouvre à la main.
  5. **Base** : `--base`, défaut `origin/HEAD`, sinon `main`. Aucun `git fetch` : la commande ne
     touche pas au dépôt ; les branches distantes vues sont celles déjà connues. Un nom pris
     seulement sur le serveur et pas encore récupéré passe le lancement ; le push de la branche de
     suivi échouera alors (blocage « push refusé »).
  6. **Fiches vérifiées sur une copie extraite de la base** (`git archive` vers un dossier
     temporaire hors du dépôt, supprimé en sortie) plutôt qu'un worktree jetable : ni dossier de
     travail, ni entrée sous `.git/worktrees`. Le contrôle strict utilisé est celui de la base.
  7. **Agent disponible** : sonde réelle `aic-dev-probe.sh --level=standard`, sans auteur (inconnu
     au lancement). Chaque lot sonde ensuite à son propre niveau.
  8. **Nom libre** : comparé par nom court, quelle que soit la date (« du même nom court ») ;
     dossiers dans la copie de travail et sur la base, branches locales et distantes connues. Le
     motif des branches de lot `aic/*-<nom-court>-NN` ne distingue pas un scope à tiret : il refuse
     large (`abonnes` est pris par `aic/back-export-abonnes-02`). Un faux refus est sans danger ; un
     faux accord ne l'est pas.
  9. **Périmètres** : seule l'exigence « un seul scope » est retirée ; la forme de l'annonce des
     périmètres secondaires reste au lot 4 (décision 10), qui ajoutera son contrôle au lancement.
  10. **Ligne d'état d'`aic.sh dev`** inchangée (« aucun arrêt n'est encore levé ») : le lot 3 ne
     lève aucun arrêt de la chaîne ; `docs/variables.md` dit désormais que l'option autorise
     `dev launch`. La variable reste lue par la seule `_dev_unattended_label` : le lancement
     interprète son étiquette (contrôle du lot 2 dans `test-dev-unattended.sh`).
- Fait relevé, contraire au brief : ai_context déclare `delivery.pr_create_cmd`
  (`.ai/project/config.yml:38`) ; son lancement est refusé sur `delivery.pr_draft`, son script
  `github-pr-create.sh` ne gérant pas le brouillon. Script non modifié (hors du lot).
- Tests : `tests/unit/test-dev-launch.sh` (dépôt d'essai avec dépôt distant nu et faux cockpit),
  67 vérifications : option éteinte (3 valeurs), succès, contrôle strict en échec, fiche absente de
  la base, phase `done`, branche de lot locale et distante, branche de suivi et dossier d'une autre
  date, commande de PR et brouillon absents, usage invalide, dossier temporaire impossible à créer
  et extraction de la base en échec ; état du dépôt (références, worktrees,
  fichiers, dépôt distant) et dossier temporaire identiques avant et après chaque refus et succès.
  Vérifié contre huit copies faussées de la commande : chacune fait échouer le test.
- Documentation : aide d'`aic.sh`, `dev.md` (ligne `delivery.pr_draft`, 127 lignes),
  `README_AI_CONTEXT.md`, `docs/variables.md`, `CHANGELOG.md` ; gabarits miroirs
  (`check-dogfood-drift.sh` vert).
- Suite complète avant revue : `UNIT_TESTS: ok total=107 passed=107 failed=0`.
- Relecture Codex croisée (`gpt-6-astra`, `high`, niveau `risky` calculé par `review-level.sh`,
  delta `sha256:c4c18cb0…`) : « go avec réserves », deux défauts mineurs, corrigés. (1) Une
  extraction de la base en échec vidait le chemin du dossier temporaire avant son nettoyage : le
  dossier restait sur disque. (2) Un échec de `mktemp` arrêtait la commande en code 1 sans nommer
  la condition. Désormais l'échec de création ou d'extraction devient un refus nommé en code 4, les
  autres conditions sont examinées et le dossier est toujours supprimé. Deux cas ajoutés au test
  ([9/9]), qui échouent sur l'ancien code (5 vérifications en échec).
- Suite complète après correction : `UNIT_TESTS: ok total=107 passed=107 failed=0`.
- Passe de vérification Codex (`--previous`, même modèle, delta `sha256:cb5d6692…`) : « go avec
  réserves » ; les deux constats levés, aucun nouveau. Réserve unique : le bac à sable du relecteur
  interdisait les fichiers temporaires, il n'a pas exécuté le test ; levée par la suite complète
  lancée en session. Preuve `review/2026-11-24-cb5d6692.md` (chemins absolus retirés des liens).

## 2026-11-24 — lot 4, planification (conception, avant code)

- Exécution en session, à la suite du lot 3 (demande de la session de coordination, même mandat),
  dossier de travail `wt/aic-lot4-planification`, branche `feat/chantier-autonome-planification`
  partie de `16b56c6`.
- Décision 3 : `quality/allegement-regles-fin-de-tache` sans nouveau commit depuis `80d03ea`.
- Décision 2 : rapprochement à relancer après modification (dev-plan.md, aic.sh, dev.md éventuel).
- Choix de conception tranchés (raisons détaillées en fin de lot) :
  1. Logique déterministe dans un nouveau script `.ai/scripts/dev-batch.sh`, appelé par des
     sous-commandes de `aic.sh dev` (`plan`, `check-plan`, `elements`, `check-lot`, `scopes`) :
     aucune route publique ajoutée, comme au lot 3. Codes : 0, 2 usage, 3 option éteinte, 4 refus
     (condition ou plan), 5 blocage pendant la création.
  2. Ordre strict : `dev launch` (identifiant lu dans sa sortie), validation complète du plan, puis
     création. Un refus ne crée rien.
  3. Annonce des périmètres secondaires (décision 10) : clé de frontmatter `secondary_scopes`
     (liste), `scope:` inchangé ; vérifiée par `dev launch` sur la copie de la base.
  4. Plan écrit par l'agent : fichier Markdown à deux tableaux, « Lots » (Lot, Périmètre, Fiche,
     Dépend de, Titre) et « Couverture » (Élément, Lots).
  5. Éléments d'une fiche : puces de premier niveau des sections « Comportement attendu » et
     « Validation » ; sans puce, chaque paragraphe. Identifiant `<scope>/<id>#attendu-N` ou
     `#validation-N`, lus sur la branche d'intégration.
  6. Losange : refus d'un lot dont deux dépendances ne sont pas l'une ancêtre de l'autre ; refus
     aussi des cycles, dépendances inconnues et auto-dépendances.
  7. Création par un vrai `git commit` dans un dossier de travail temporaire (hooks exécutés), branche
     sans suivi de la base ; avant le push, le diff avec la base ne doit contenir que le dossier du
     chantier ; push par refspec explicite ; PR par `delivery.pr_create_cmd` avec `AIC_PR_DRAFT=1`.
     Jamais `--force` ni `--no-verify`.
  8. Validateur de fichier de lot qui encode le tableau des clés (liste fermée, clé vide interdite,
     `depends_on` absente sans dépendance, `rounds` entier ≥ 0).

## 2026-11-24 — lot 4, planification (réalisation)

- Implémentation : `.ai/scripts/dev-batch.sh` et son gabarit (copie identique, sans `{{`, `{%` ni
  `{#`, compatible bash 3.2 : aucun tableau associatif, graphe des dépendances calculé en awk) ;
  `aic.sh dev` route `plan`, `check-plan`, `elements`, `check-lot` et `scopes` vers ce script ;
  `dev launch` contrôle `secondary_scopes` sur la copie de la base et affiche les périmètres
  annoncés.
- Choix complémentaires :
  1. **Fichier de lot créé** : `id`, `scope`, `title`, `status: planned`, `depends_on` (absente
     sans dépendance), `feature`, `rounds: 0` ; `touches` et `progress` absentes (sans objet à la
     planification). Le corps cite la branche de lot `aic/<scope>-<nom-court>-NN` et les éléments
     couverts. Chaque fichier passe `check-lot` avant le commit.
  2. **Validateur** : liste fermée des 14 clés, clé vide interdite (`[]`, `{}`, valeur absente),
     `id` égal au nom du fichier et de forme `<nom-court>-NN`, `rounds` entier ≥ 0 sans maximum,
     `outcome`, `pr`, `host`, `worktree` selon l'état, à la lettre du tableau de la fiche.
  3. **Commit de la branche de suivi** : `docs(batch): planifier le chantier <identifiant>`
     (type accepté sans fiche par `check-commit-features.sh`). Échec d'une étape de création :
     code 5, état laissé décrit, aucune suppression (une branche locale reste et rend le nom pris).
  4. **Arrêt levé** : I-09 (plan seul, aucun commit) pour la branche de suivi seulement. Ligne
     d'état d'`aic.sh dev` mise à jour ; seule la constante « allumée » de
     `test-dev-unattended.sh` change (l'invariant ne protège que l'option éteinte, constantes
     « éteinte » intactes). Exception écrite dans `dev-plan.md` ; la passe générale des consignes
     conditionnelles reste au lot 6.
- I-50 vérifié par observation (voir fiche, section Lot 4) : notifications de tâche et messages
  d'une autre session déclenchent le rappel sous Claude Code ; sous-agent non ; Codex à vérifier.
- Rapprochement : `candidats=521 retenus=250 controles=32 huy=0 ecartes=239 non_couverts=0
  doubles=0`, 546 côté gabarit ; 13 références recalées (`dev-plan.md`, `aic.sh`) ; I-09 et I-15
  citent le test.
- Tests : `tests/unit/test-dev-batch.sh` (86 vérifications au premier passage), avec les hooks git du modèle actifs
  dans le dépôt d'essai : annonce des périmètres (bloc, flux, refus), éléments (prose et puces),
  un fichier de lot par état et dix refus du validateur, losange, chaîne redondante, cycle,
  auto-dépendance, dépendance inconnue, numérotation, élément sans lot, élément inconnu, lot d'une
  autre fiche, périmètre annoncé sans lot, périmètre non annoncé, refus et option éteinte sans
  rien créer, création nominale (branche locale et poussée, sans suivi, un commit, seulement le
  dossier du chantier, fichiers conformes, une PR en brouillon), échec de la PR (code 5). Vérifié
  contre huit copies faussées du script : chacune fait échouer le test. `test-dev-launch.sh` et
  `test-dev-unattended.sh` verts.
- Suite complète avant revue : `UNIT_TESTS: ok total=108 passed=108 failed=0`.
- Relecture Codex croisée (`gpt-6-astra`, `high`, niveau `risky`, delta `sha256:e15e0eb9…`) :
  « blocked », quatre constats, tous reproduits et corrigés.
  1. (majeur) Après un blocage, le nettoyage ignorait le refus de `git worktree remove` puis
     supprimait le dossier parent : les fichiers préparés disparaissaient. Désormais un blocage ne
     nettoie rien et nomme le dossier de travail et les diagnostics conservés ; un dossier que git
     refuse de retirer n'est jamais supprimé.
  2. (bloquant) `fm_value` réécrivait la lecture d'un scalaire de frontmatter : remplacée par
     `feature_frontmatter_scalar` (contrat `core/aic-shell-frontmatter-scalar`, ajouté aux
     `depends_on`) ; la présence et le doublon de `secondary_scopes` passent par
     `feature_frontmatter_key_state` ; commentaires de fin de ligne retirés.
  3. (majeur) Un titre avec antislash produisait un YAML invalide : refusé par `check-plan` et par
     `check-lot` (antislash dans une valeur entre guillemets doubles).
  4. (majeur) `$(ls …)` coupait un chemin temporaire contenant des espaces : motif protégé.
- Cause trouvée en corrigeant : avec les hooks du modèle, le dossier de travail temporaire reçoit
  des caches d'index ; ils sont ignorés par `.ai/.gitignore` du modèle, désormais copié dans le
  dépôt d'essai comme dans un projet, et `git worktree remove` réussit sans `--force`.
- Tests ajoutés : commentaires de fin de ligne, clé répétée, titre avec antislash (plan et
  fichier de lot), commit refusé par un hook (code 5, fichiers préparés conservés, rien de
  poussé, aucune PR), dossier temporaire avec espaces ; 98 vérifications. Quatre copies faussées
  reproduisant l'ancien comportement font échouer le test.
- Suite complète après corrections : `UNIT_TESTS: ok total=108 passed=108 failed=0`.
- Passe de vérification Codex (`--previous`, delta `sha256:dd1c3883…`) : « blocked ». Les quatre
  constats sont levés ; deux nouveaux, de la même famille (lecteurs locaux de métadonnées) :
  - N1 (bloquant, manqué au premier passage) : le validateur `check-lot` lit encore lui-même les
    valeurs du frontmatter au lieu de `feature_frontmatter_scalar` ; `status: planned # commentaire`
    est refusé à tort et `title: "Essai` (guillemet non fermé) est accepté ;
  - N2 (majeur) : `fm_list` s'arrête sur une ligne de commentaire dans une liste en bloc
    `secondary_scopes` ; un périmètre placé après le commentaire échappe aux contrôles.
- **Arrêt (mandat : contrôle encore rouge après une ronde de correction).** Rien n'est commité ;
  tout reste indexé dans `wt/aic-lot4-planification`. Preuves rangées :
  `review/2026-11-24-e15e0eb9.md` (passe 1) et `review/2026-11-24-dd1c3883.md` (passe 2).
- Ronde de correction supplémentaire (décidée par la session de coordination, 2026-11-24) :
  - N1 : `check_lot_file` lit valeurs et états par `feature_frontmatter_scalar` (code retour du
    lecteur commun : 3 répétée, 2 illisible) ; seule l'énumération des noms de clés reste locale.
    Commentaires de fin de ligne et lignes de commentaire acceptés ; guillemet non fermé ou suivi
    d'un texte, valeur nue ambiguë, graphie non canonique et frontmatter non refermé refusés ; une
    clé refusée n'est plus signalée aussi « requise absente ».
  - N2 : `fm_list` saute les lignes de commentaire d'une liste en bloc.
  - Test : 129 vérifications ; deux copies faussées (ancienne lecture locale, saut des
    commentaires retiré) font échouer 14 et 5 vérifications. Contrôle « fichiers préparés
    conservés » rendu stable : il choisissait le dernier dossier de travail listé par git, trié
    par chemin aléatoire (2 échecs sur 5 lancements) ; il le choisit désormais par sa branche
    (6 lancements verts sur 6).
  - Gate verte, fraîcheur `--staged --strict` OK, hygiène et dérive OK, rapprochement
    521/250/32/0/239, 0 non couvert, 0 doublon. Suite complète :
    `UNIT_TESTS: ok total=108 passed=108 failed=0`.
  - Passe 3 Codex (`--previous` dd1c3883, delta `sha256:e7ee4bc6…`) : « blocked ». P1 à P5 levés
    (N2 compris) ; P6 (ancien N1) non levé : la lecture commune est rétablie, mais la validité YAML
    reste partielle : `title: 1: suite`, `depends_on: [essai-00, [x]` et un bloc `progress`
    contenant `phase: [` sont acceptés alors que PyYAML les refuse. Nouveau N1 (mineur, introduit
    par la correction) : `title: '''Essai'` (YAML valide) est refusé comme guillemet non fermé.
  - **Arrêt (mandat : Codex encore bloquant après cette ronde).** Rien n'est commité ; tout reste
    indexé. Preuve : `review/2026-11-24-e7ee4bc6.md`.
- Arbitrage de la session de coordination (2026-11-24) sur P6 : grammaire réduite et stricte,
  plus une vérification par yq quand il est présent ; aucune dépendance nouvelle. Raison : le
  modèle a déjà ce précédent (`check-features.sh:128-131` valide l'en-tête des fiches par
  `yq -e` si yq est présent ; yq est « recommandé », pas requis, `docs/getting-started.md:10`) ;
  les fichiers de lot sont écrits par l'outil, une grammaire étroite ne gêne aucun usage légitime.
- Ronde 2 de correction :
  - `check_lot_file` : la passe de syntaxe applique la grammaire (scalaires nus sans caractère
    réservé ni « : » suivi d'un espace, guillemets fermés dont `'''Essai'`, listes plates en flux
    ou en bloc, sous-clés de `progress` une à une) ; si yq est présent, `yq -e -o=json '.'` doit
    accepter l'en-tête. Les valeurs restent lues par `feature_frontmatter_scalar`.
  - Test : 188 vérifications ; les quatre cas de la preuve e7ee4bc6 et un élément de liste en
    bloc imbriqué, exercés avec yq et sans yq (PATH réduit qui le masque) ; un faux yq qui refuse
    tout prouve que le contrôle yq est appelé. Copies faussées : version de la ronde précédente
    (20 échecs), contrôle yq retiré (2 échecs).
  - Gate verte, fraîcheur `--staged --strict` OK, hygiène et dérive OK, rapprochement
    521/250/32/0/239, 0 non couvert, 0 doublon.
  - Suite complète : `UNIT_TESTS: ok total=108 passed=108 failed=0`.
  - Passe 4 Codex (`--previous` e7ee4bc6, delta `sha256:664d0a46…`) : « blocked ». P1 à P5 et P7
    (`'''Essai'`) levés ; P6 non levé : sans yq, un caractère de contrôle (`ESC`) entre guillemets
    passe. Deux nouveaux : N1 (majeur) le centième lot recevait le numéro `100` et échappait au
    contrôle avant commit (sélection `*-[0-9][0-9].md`) ; N2 (mineur) `progress: # suivi` suivi
    de ses sous-clés était refusé. Bornés, même famille : corrigés dans la ronde 3.
- Ronde 3 de correction :
  - `AWK_BADCHAR` (fonction awk partagée, sous `LC_ALL=C`) refuse dans tout l'en-tête, commentaires
    compris, et dans les titres du plan avant génération : contrôles C0 hors tabulation, DEL,
    contrôles C1, U+FFFE, U+FFFF, texte non UTF-8.
  - Un commentaire seul après une clé vaut valeur absente : bloc ou liste commentés acceptés avec
    leur contenu, clé réellement vide refusée.
  - Plan de plus de 99 lots refusé avant toute création ; le contrôle avant commit vérifie tous
    les fichiers écrits sauf `coverage.md`, quel que soit leur nom.
  - Test : 209 vérifications (nouveaux cas avec et sans yq, titre du plan avec `ESC`, 99 et 100
    lots). Copies faussées : version de la ronde 2 (14 échecs), plafond retiré (1 échec).
  - Suite complète : `UNIT_TESTS: ok total=108 passed=108 failed=0`.
  - Passe 5 Codex (`--previous` 664d0a46, delta `sha256:7e165c49…`) : « blocked ». P1 à P5 et P7 à
    P9 levés ; P6 non levé : un octet nul (`0x00`) dans un commentaire passait, avec et sans yq,
    car awk et les variables bash ne transportent pas cet octet. Borné, même famille : ronde 4.
- Ronde 4 de correction : `has_nul` contrôle les octets d'origine (`tr -d '\000'` comparé à la
  taille) avant toute transformation, pour chaque fichier de lot et pour le plan (titres) ; l'en-tête
  est transmis à yq par un tube, sans variable. Test : 220 vérifications (octet nul réel dans un
  commentaire, dans une valeur et dans un titre du plan, avec et sans yq ; présence réelle de
  l'octet vérifiée). Copie faussée (version de la ronde 3) : 8 échecs.
  - Suite complète : `UNIT_TESTS: ok total=108 passed=108 failed=0`.
  - Passe 6 Codex (`--previous` 7e165c49, delta `sha256:50887423…`) : « blocked ». Octet nul levé ;
    P6 encore ouvert : la vérification UTF-8 retirait les séquences valides en plusieurs passes et
    recomposait `E2 C2 A0 82 AC` en faux `E2 82 AC`. N1 (majeur) : une tabulation dans un titre
    du plan décalait les colonnes du tableau intermédiaire et bloquait après création de la
    branche. Bornés, même famille : ronde 5.
- Ronde 5 de correction : vérification UTF-8 en une seule passe, de gauche à droite, chaque
  séquence valide remplacée par un caractère ASCII ; tabulation dans une cellule du plan refusée
  avant toute création ; lecture du plan par octets (`LC_ALL=C`), car l'awk de macOS s'arrête sur
  un texte non UTF-8 en locale UTF-8. Test : 236 vérifications (séquence de la preuve dans un
  commentaire, une valeur et un titre du plan, avec et sans yq, et sous `LC_ALL=C` ; témoin UTF-8
  valide ; titre avec tabulation réelle). Copie faussée (version de la ronde 4) : 11 échecs.
  - Suite complète : `UNIT_TESTS: ok total=108 passed=108 failed=0`.
  - Passe 7 Codex (`--previous` 50887423, delta `sha256:f9bddc05…`) : « blocked ». Faux assemblage
    UTF-8 et tabulation levés ; P6 encore ouvert : U+2028 et U+2029 (séparateurs Unicode) passaient
    sans yq. N1 (majeur) : les puces `+ ` et `1) ` n'étaient pas reconnues, un second
    comportement disparaissait de la couverture. Bornés : ronde 6.
- Ronde 6 de correction : U+2028, U+2029 et U+FEFF refusés par `badchar` ; puces `-`, `*`, `+`,
  `N.` et `N)` reconnues. Test : 247 vérifications ; copie faussée (version de la ronde 5) :
  8 échecs. Suite complète et passe 8 Codex non lancées dans cette session (contexte saturé) :
  reprise dans une session neuve.

## 2026-11-24 — lot 4, yq obligatoire (ronde 7)

- **Décision de Huy du 2026-11-24 : « yq obligatoire » quand l'option est allumée** (décision 6 de
  la fiche, inscrite aussi au contrat « Conditions d'activation »). Raison : sans yq, le
  vérificateur de syntaxe fait main laissait passer, à chaque passe Codex, un nouvel en-tête YAML
  invalide (passes 3 à 7 : `1: suite`, `ESC`, octet nul, faux assemblage UTF-8, U+2028). Elle
  remplace l'arbitrage de la session de coordination noté plus haut (« yq recommandé, pas requis,
  grammaire réduite sans lui »), qui reste ici pour l'historique.
- Intégration de `origin/main` (`e8137dd`, 9 commits : lot 4b de `quality/allegement-regles-fin-de-tache`)
  dans la branche, avant toute modification : index sauvegardé, `git stash`, avance rapide, puis
  réapplication ; deux conflits d'ajout dans les journaux `core/aic-surface-canonical` et
  `workflow/aic-dev-skill`, résolus en gardant les deux entrées. Avancement de l'allègement relu
  (décision 3) : le lot 4b change ce que la gate et `aic-ship` exécutent (Phases 1 à 3 de la gate
  dans `aic-ship`, liste réduite en « Modification vérifiée »), pas leurs demandes d'accord ;
  aucun sort de l'inventaire n'est contredit. `rapprocher.py` relancé : 33 lignes non couvertes
  (numéros décalés dans `aic-ship/workflow.md`, `QUALITY_GATE.md`, `quality-gate.md`,
  `evidence-discipline.md`) ; correspondance calculée par `difflib` entre `16b56c6` et l'état
  intégré, références recalées ; deux nouveaux candidats, tous deux des contrôles conservés
  (`quality-gate.md:14` dans I-43, `ship:8` dans I-44). Résultat :
  `candidats=524 retenus=250 controles=35 huy=0 ecartes=239 non_couverts=0 doubles=0` ;
  gabarit : 549 candidats.
- `aic.sh dev launch` (et son gabarit) : condition « yq v4 », vérifiée avec les autres, refus nommé
  (absent du PATH, ou autre version : le yq écrit en Python a une autre syntaxe), code 4, rien de
  créé. Test de version : `(^| )v?4\.` sur `yq --version` ; celui de `build-feature-index.sh:36`
  (`v?4\.`) accepterait « yq 3.4.3 ». Option éteinte : code 3 avant toute condition, inchangé.
- `check_lot_file` (`dev-batch.sh` et son gabarit) réécrit : yq juge seul la syntaxe
  (`yq -e -o=json '.'`, comme `check-features.sh:128-131`) ; la grammaire faite main est retirée.
  Gardés hors de yq : octet nul (yq ne le voit pas dans un commentaire transmis par awk), en-tête
  absent ou non refermé, marque de document `---`/`...` (sinon yq lirait deux documents),
  `badchar` sur tout l'en-tête (yq accepte U+FEFF, et U+2028 entre guillemets : mesuré). La
  structure est lue par yq (types, listes plates, sous-clés scalaires, clé vide, `~` compris).
  Nouveau : chaque valeur lue par `feature_frontmatter_scalar` doit être égale à celle de yq
  (`.<clé> == strenv(...)`) ; cette seule règle refuse échappement (`"C:\\projet"`), ancre,
  étiquette et bloc `|`. Clé répétée : yq l'accepte (mesuré), le lecteur commun la refuse (code 3).
  Sans yq v4 : refus « yq v4 requis ».
- Petits choix tranchés : (1) détection de yq v4 posée dans `dev-batch.sh` (`yq_v4`) et dans
  `aic.sh`, sans fonction commune dans `_lib.sh` : celle-ci appartient au scope `core` (passage de
  relais évité pour deux lignes ; deux copies existent déjà, `build-feature-index.sh` et
  `doctor.sh`). (2) Opérateurs yq anciens seulement (`tag`, `has`, `keys`, `select`, `strenv`,
  `sub`), la CI installant yq 4.44.3 ; ni `kind` ni `tostring`. (3) yq affiche un texte littéral
  même après un `select` vide (`select(false) | "N"` affiche N, mesuré) : chaque ligne émise reçoit
  un terme vide qui dépend du nœud (`YQ_CTX`). (4) Pas de tableau associatif : bash 3.2 de macOS.
  (5) `test-dev-batch.sh` sauté et annoncé sans yq v4 (usage de `test-context-config-keys.sh:17`) ;
  `test-dev-launch.sh` garde ses refus et annonce le saut de ses deux cas de succès.
- Tests : `test-dev-batch.sh` 266 vérifications (cas des preuves désormais refusés par yq ; 18 cas
  propres au contrôle par yq ; refus sans yq par PATH réduit et avec un faux yq 3 ; faux yq v4 qui
  refuse tout) ; `test-dev-launch.sh` étape 10 (yq absent, autre version, option éteinte sans yq).
  Copies faussées : ancien code (38 et 7 échecs), comparaison des deux lecteurs retirée (4 échecs).
- Gate verte (phases 1 et 3), fraîcheur `--staged --strict` OK, hygiène et dérive OK. Suite
  complète : `UNIT_TESTS: ok total=109 passed=109 failed=0`, `BASELINE: ok reason=suite-verte`.
- Passe 8 Codex (`--previous` f9bddc05, delta `sha256:aaf71f28…`) : « go avec réserves ». P1 à P10
  levés, P6 compris (yq obligatoire). Deux majeurs bornés : P11 (ancien N1) des puces indentées
  d'un espace ou suivies d'une tabulation échappaient encore à la couverture ; N1 (introduit par
  la ronde 7) un nom de clé contenant un retour à la ligne (`"title\nunknown"`) se découpait au
  transport et échappait à la liste fermée. Preuve : `review/2026-11-24-aaf71f28.md`.
- Ronde 8 de correction (la ronde permise par le mandat) :
  - P11 : puce de premier niveau au sens de CommonMark, marqueur précédé de zéro à trois espaces
    et suivi d'un espace ou d'une tabulation ; une puce qui commence au niveau du texte de la puce
    courante, ou plus loin, lui est imbriquée et ne compte pas.
  - N1 : yq filtre lui-même les noms avant tout transport en lignes (`test("^[a-z_]+$")` pour les
    clés, `^[a-z_][a-z0-9_]*$` pour les sous-clés de `progress`) ; un nom hors forme est refusé
    sans être transporté ; toute ligne inattendue de yq est refusée.
  - Test : 281 vérifications (fiche à puces indentées et à tabulation, omission refusée ; quatre
    noms de clé ou de sous-clé hors forme) ; copie faussée (version de la ronde 7) : 9 échecs.
  - Gate verte, fraîcheur `--staged --strict` OK, hygiène, dérive et shellcheck OK. Suite
    complète : `UNIT_TESTS: ok total=109 passed=109 failed=0`, `BASELINE: ok reason=suite-verte`.
- Passe 9 Codex (`--previous` aaf71f28, delta `sha256:10da44cb…`) : « go avec réserves », verdict
  favorable : livraison. P12 (nom de clé avec retour à la ligne) levé ; P11 levé pour les cas
  signalés. Preuve : `review/2026-11-24-10da44cb.md` (liens absolus retirés). Deux réserves
  majeures, non corrigées (ronde de correction du mandat déjà consommée), à traiter en suite :
  - P11 : une tabulation après le marqueur compte pour un caractère, pas jusqu'au multiple de
    quatre colonnes (CommonMark) ; `+<TAB>Premier` suivi de `  + Second` donne un seul élément ;
    correction : colonnes calculées avec les tabulations, ou refus explicite d'une tabulation
    dans une puce ;
  - N1 : un doublon dont le nom est échappé (`"depends_on"`) n'est vu ni par yq (qui garde la
    dernière valeur) ni par le lecteur commun (qui ne décode pas) ; correction : refuser un nom
    déjà vu dans les noms décodés par yq, sous-clés de `progress` comprises.

## 2026-11-24 — lot 5, étape 0 : réserves de la passe 9 du lot 4

Demandée par la session de coordination avant le lot 5, en commit séparé.
- Puces : colonnes comptées comme en CommonMark (une tabulation avance jusqu'au multiple de quatre
  suivant ; plus de quatre colonnes blanches après le marqueur, le texte commence une colonne après
  lui). `+<TAB>Premier` suivi de `  + Second` donne deux éléments ; une puce à quatre espaces reste
  imbriquée.
- Clés répétées : repérées sur les noms décodés par yq, avant tout autre contrôle, sous-clés de
  `progress` comprises ; `"depends_on"` après `depends_on` est refusé (valeurs différentes ou
  identiques). Une sous-clé répétée donne désormais un seul motif, « sous-clé « phase » répétée ».
- Test : 293 vérifications ; copie faussée (code du lot 4) : 11 échecs.
- Gate verte, fraîcheur `--staged --strict` OK, hygiène, dérive et shellcheck OK. Suite
  complète : `UNIT_TESTS: ok total=109 passed=109 failed=0`, `BASELINE: ok reason=suite-verte`.
- Relecture Codex de l'étape 0 (`--previous` 10da44cb, delta `sha256:97ff7276…`) : « go », les
  deux réserves de la passe 9 levées. Preuve : `review/2026-11-24-97ff7276.md`.

## 2026-11-24 — lot 5, boucle de correction et lot non abouti

Conception validée par la session de coordination (note de reprise), sans rouvrir de décision du
cadrage. Avancement de l'allègement relu (décision 3) : aucun commit sur ses fiches depuis `e8137dd`.
- **Décision de boucle** : `aic.sh dev round <fichier-de-lot> --verdict=<go|go avec réserves|blocked>
  --open=<n>` ou `--blocked=<raison>` (`dev-batch.sh`). Revue initiale numérotée 0 ; chaque revue inscrite
  dans `## Rondes` du fichier de lot (format `- revue N : M défaut(s) ouvert(s), verdict V`) ; `rounds` =
  numéro de la dernière revue. Sorties `deliver`, `continue`, `blocked` (`rounds` inchangé),
  `not-converged`. La commande n'écrit que le fichier de lot, le revérifie et le remet en l'état s'il ne
  serait plus conforme ; elle ne commite, ne pousse et n'ouvre rien.
- Petits choix tranchés : (1) seuil gardé à deux rondes (proposition de la fiche) ; une baisse entre deux
  stagnations remet le compte à zéro. (2) Toute correction compte pour une ronde, quelle qu'en soit la cause
  (point « budget de correction ambigu » de l'inventaire). (3) `--verdict=blocked --open=0` refusé
  (usage) : une revue bloquante a un défaut ouvert. (4) Historique numéroté sans trou et cohérent avec
  `rounds`, sinon refus (code 4). (5) Lot qui n'est pas `running` : refus. (6) Le changement d'état du lot
  (`delivered`, `blocked`, `not-converged`) reste au coordinateur, à l'ouverture de la PR ou à l'arrêt :
  la commande ne connaît ni la PR ni le poste. (7) PR « non abouti » : brouillon, titre préfixé
  « [non abouti] ».
- **Preuve « non abouti »** : `check-review-evidence.sh` admet `verdict: non abouti` (en-tête et corps).
  Option allumée et `AIC_PR_DRAFT=1` : `ok … verdict=non abouti` ; sinon `not-converged
  reason=option-eteinte|pr-non-brouillon`, code 1 (refus comme toute preuve non favorable). Niveau,
  source et verdicts du corps restent exigés (tests). Nouvel état nommé avec un tiret, comme les états
  du fichier de lot. HANDOFF vers `quality/review-evidence-gate` (décision 4) : contrat, historique et
  worklog de la fiche cible mis à jour.
- **Lecture de l'option** : `_dev_unattended_label` déplacée de `aic.sh` vers `_lib.sh` (et son gabarit),
  avec `dev_unattended_on` ; seule lecture de la variable, désormais vérifiée sur tous les scripts par
  `test-dev-unattended.sh`. Libellé « allumée » complété (arrêts levés), constante ON mise à jour.
  `_lib.sh` ajouté aux `touches_shared` ; traces chez les propriétaires (`core/aic-shell-repo-code-presence`
  au worklog, `core/feature-index-cache` en fiche, fiche terminée).
- **Procédures** (et gabarits) : `dev-annexe.md` « Ronde de correction » (paragraphe de l'option),
  `dev.md` (une ligne, 128 lignes), `application-review.md` (exception de la boucle bornée, trace en fiche
  de `core/aic-review-application-skill`). Option éteinte, texte inchangé ; verrou dans
  `test-aic-dev-workflow-contract.sh`.
- **Inventaire** recalé sur `d6028d5` : écart hérité du lot 4 corrigé (les douze lignes de la condition
  « yq v4 » de `aic.sh` avaient été ajoutées après le recalage du lot 4) ; dix nouveaux candidats rangés
  avec I-32 et I-33 ; ligne d'état déplacée en `_lib.sh:1935`. Résultat :
  `candidats=533 retenus=259 controles=35 huy=0 ecartes=239 non_couverts=0 doubles=0` ; gabarit 558.
- Tests : `test-dev-batch.sh` section 11 (trois sorties séparées, boucle longue `rounds=8`, une stagnation
  seule ne suffit pas, aucune référence git ni PR, refus et usage) : 324 vérifications ; copie faussée
  (seuil 1) : 1 échec ; `test-check-review-evidence.sh` : 12 cas « non abouti ».
- Gate verte (phases 1 et 3, contrôle strict de la fiche et de `quality/review-evidence-gate`), fraîcheur
  `--staged --strict` OK, hygiène, dérive et shellcheck OK, huit tests du périmètre verts. Suite complète :
  `UNIT_TESTS: ok total=109 passed=109 failed=0`, `BASELINE: ok reason=suite-verte`.
- Passe Codex du lot 5 (`--previous` 97ff7276, delta `sha256:a96ae1d4…`) : « go avec réserves », treize
  constats précédents levés ; deux majeurs bornés dans `dev round` : N1 `--open=010` lu en base huit par
  bash (`010, 9, 9` donnait `not-converged`) ; N2 écriture et restauration du fichier de lot non
  contrôlées (sauvegarde supprimée même si la restauration échoue). Preuve : `review/2026-11-24-a96ae1d4.md`.
- Ronde de correction (celle du mandat) : compteurs en décimal canonique (`--open` et historique, sinon
  refus) ; écriture sûre (sauvegarde vérifiée, contenu préparé à part, installation et contrôle vérifiés ;
  échec : fichier remis en l'état, code 4 ; restauration en échec : sauvegarde conservée et nommée,
  code 5). Tests : faux `cp` qui échoue à l'installation, puis à l'installation et à la restauration ;
  334 vérifications ; copie faussée (version d'avant la ronde) : 9 échecs.
  - Gate verte, fraîcheur `--staged --strict` OK, hygiène et dérive OK. Suite complète :
    `UNIT_TESTS: ok total=109 passed=109 failed=0`, `BASELINE: ok reason=suite-verte`.
- Passe de vérification Codex (`--previous` a96ae1d4, delta `sha256:1497c08d…`) : « go avec réserves »,
  verdict favorable : livraison. Les quinze constats précédents levés. Preuve :
  `review/2026-11-24-1497c08d.md` (liens absolus retirés). Deux réserves mineures, non corrigées (ronde du
  mandat consommée ; une correction périmerait la preuve), à traiter au début du lot 6 :
  - N1 : `dev round --blocked=<raison>` passe la raison par `awk -v`, qui interprète les antislashs
    (`C:\temp\new` devient tabulation et retour à la ligne) ; correction : passer le texte par
    `ENVIRON`, avec une régression sur la raison exacte ;
  - N2 : la ronde de correction a décalé cinq lignes de `dev-batch.sh` citées par I-32 dans l'inventaire
    (rapprochement : `non_couverts=5`) ; correction : recaler sur 776, 781, 806, 812 et 883 et republier
    le résultat de `rapprocher.py`.

## 2026-11-24 — lot 6, trancher ou mettre de côté

Avancement de l'allègement relu (décision 3) : aucun commit sur ses fiches depuis `97671ff` (déjà sur `main`) ;
aucun conflit de consigne. Inventaire relu ; `rapprocher.py` relancé avant de commencer : `non_couverts=5`, les
cinq lignes de `dev-batch.sh` décalées par la ronde du lot 5 (réserve N2).
- **Étape 0, réserves du lot 5.** N1 : `dev round --blocked=<raison>` passe la ligne à awk par `ENVIRON`, plus par
  `awk -v` (régression : `C:\temp\new` inscrit tel quel). N2 : recalage de I-32 avec le reste de l'inventaire.
- **Fichier séparé** `.ai/workflows/dev-chantier.md` (et son gabarit), autosuffisant : la fiche n'est pas installée
  chez un projet, le classement, la décision en six lignes et les règles de relance doivent vivre dans le fichier
  rendu. `dev.md` le charge par une phrase ajoutée à sa ligne de routage : 128 lignes, aucune ligne décalée.
- **Renvois conditionnels** en fin de section, texte existant inchangé à l'octet près (les contrôles WC et TCS
  existants restent verts sans modification) : `dev-annexe.md` (4), `dev-plan.md` (2), `subagent-contract.md` (2),
  `initiative-contract.md` (1 section), `aic-ship` (4 copies du `workflow.md`).
- **Aides en lecture seule** dans `dev-batch.sh` (conseil de relecture : limiter le code qui écrit, après l'historique
  Codex de `dev-batch.sh`) : `aic.sh dev base`, `complement`, `relaunch`. Le coordinateur inscrit les changements
  d'état ; `check-lot` les contrôle.
- Petits choix tranchés :
  1. Base d'un lot : lot livré de plus grand numéro parmi ses ancêtres (`depends_on`, transitif) et les autres lots
     livrés de sa fiche, sinon la branche d'intégration lue dans `coverage.md` (« Base : … ») ; seul `delivered`
     compte, un lot non abouti n'est jamais une base ; une dépendance directe non livrée donne `not-started`.
  2. Lot complémentaire : il reprend les `depends_on` du demandeur ; son identifiant s'ajoute aux `depends_on` du
     demandeur, ce qui fait de sa branche la base de la relance. Numéro = plus grand numéro du dossier + 1 (au plus
     99, sinon blocage). Un lot complémentaire en cours pour le même demandeur : refus (code 4) ; un lot
     complémentaire déjà terminé : second besoin, blocage.
  3. Relance : `resume` seulement sur le même poste (`--host`, défaut `hostname`) et si le dossier existe ; sinon
     `fresh`. Un dossier sur un autre poste ou une branche déjà poussée ne sont jamais touchés.
  4. Fenêtre de stagnation de `dev round` : après une ligne « - blocage » dans `## Rondes`, seules les revues
     suivantes comptent (sinon une relance hériterait des stagnations d'avant le blocage). Numérotation continue.
  5. `aic-ship/SKILL.md` (description, texte de déclenchement) inchangé ; l'exception I-12 est écrite dans
     `workflow.md`, à côté de « jamais sans confirmation explicite ».
  6. I-11 : `AGENTS.md`, `.ai/index.md`, `.ai/reminder.md` et `quality-gate.md` inchangés (décision 3) ;
     l'accord donné au lancement est écrit dans `dev-chantier.md` et `initiative-contract.md`, contrôlé par TCS.
  7. Ouverture de PR en échec après le push : blocage ; la branche poussée, hors de l'espace du lot, est nommée dans
     le corps du fichier de lot, jamais supprimée.
  8. Un lot en attente n'appelle pas `dev round` : seul un blocage interrompt la fenêtre de stagnation.
- **Débat sans accord, vérifié.** `ai-debate` (cockpit `3e05010`) : `creation.py` ne lit aucune autre discussion,
  il cherche seulement un identifiant libre (`directory.glob(f"{discussion_id}-*.md")`, ligne 251) ; la question
  est un texte libre. Essai sur une copie du cockpit, hors dépôt : une discussion `0045` ouverte et sans accord
  (état « En débat »), puis `0046` dont la question la cite, créée (code 0) avec la citation. L'essai n'a pas mis la
  première en `human_required` : la preuve est la lecture du code, valable quel que soit l'état. `ai-debate
  arbitrate` inscrit un arbitrage humain (`arbitration.py:39`, aide de `cli.py`) : interdit option active ; la
  « Ronde de preuve » et l'arbitrage de la « Reprise » de l'annexe sont remplacés par un nouveau débat.
- Ligne d'état d'`aic.sh dev` complétée (classement des situations d'arrêt), constante ON mise à jour.
- Tests : `test-dev-batch.sh` sections 12 à 15 (sections renumérotées sur 15) ; `test-aic-dev-workflow-contract.sh`
  section 9 (renumérotée sur 9 ; dix-neuf situations, renvois, aucune commande F11 dans la procédure de l'option) ;
  `test-task-completion-states.sh` (I-11 doublé). Copies faussées : un renvoi `/aic undo` dans la section de
  l'option de `dev-plan.md` fait échouer WC ; texte « ne sert jamais de base » retiré : WC échoue.
- **Inventaire** recalé sur `b682a3a` d'après les blocs du diff du lot (script de recalage hors dépôt, aucune ligne
  dans un bloc modifié) ; N2 levée ; dix-sept nouveaux candidats rangés avec leur arrêt ; colonne « Contrôle » des
  lignes « lot 6 » remplacée par les tests. Résultat :
  `candidats=550 retenus=276 controles=35 huy=0 ecartes=239 non_couverts=0 doubles=0` ; gabarit 575.
- Gate verte (phases 1 et 3, contrôle strict de la fiche), fraîcheur `--staged --strict` OK, hygiène et dérive OK ;
  shellcheck : huit avertissements, identiques sur `main` (aucun nouveau). Neuf tests du périmètre verts. Suite
  complète : `BASELINE: ok reason=suite-verte`.
- Note de reprise (contexte de session au-delà de 300 000 jetons) : tout le lot est indexé dans
  `wt/aic-lot6-trancher` ; relecture Codex lancée (`--previous` 1497c08d, sortie `review/passe-lot6.md`). Reste :
  lire le verdict, renommer la preuve d'après l'empreinte en retirant les chemins absolus, une ronde de correction
  au plus, commit, fusion locale « chore(merge): fusionner feat/chantier-autonome-trancher dans main ».
- Passe Codex du lot 6 (`--previous` 1497c08d, delta `sha256:32ea78e9…`) : **blocked**, les dix-sept constats
  précédents levés (N1 et N2 du lot 5 compris), deux nouveaux dans les aides du lot 6. « Intégrité modifiée » : mon
  ajout au worklog pendant la revue (hors empreinte). Preuve : `review/2026-11-24-32ea78e9.md`.
  - N1 (dépendances) : `fm_list` lisait vide une liste `depends_on` non indentée, que le validateur accepte ; un lot
    partait malgré une dépendance bloquée. Correction : dépendances lues par yq sur l'en-tête, le lecteur qui valide,
    échec de lecture refusé. Régressions : liste non indentée (dépendance bloquée : `not-started`), liste en flux.
  - N2 (base) : le plus grand numéro pouvait désigner un lot complémentaire au lieu du demandeur livré après sa
    reprise. Correction : la base est la branche, parmi les candidats, qui contient toutes les autres (`git
    merge-base --is-ancestor`) ; aucune : `not-started reason=branches-divergentes` ; branche introuvable : code 4.
    Remplace le petit choix 1 ci-dessus. Régressions : scénario « complément livré, demandeur repris et livré, lot
    suivant » (part du demandeur), branches divergentes, branche absente ; les lots livrés des tests ont désormais
    des branches de suivi réelles dans le dépôt d'essai.
  - Copie faussée (ancienne lecture par `fm_list`) : le test de la liste non indentée échoue.
- Suite complète après la ronde : `BASELINE: ok reason=suite-verte`.
- Passe de vérification Codex (`--previous` 32ea78e9, delta `sha256:b08f380f…`) : **go avec réserves**, intégrité
  intacte, les dix-neuf constats précédents levés (dont N1 et N2 de la passe du lot 6). Preuve :
  `review/2026-11-24-b08f380f.md` (liens absolus retirés). Livraison. Réserve mineure, non corrigée (la ronde du
  mandat est consommée et une retouche de la preuve précédente périmerait celle-ci) : les en-têtes `base:` et
  `head:` vides de `review/2026-11-24-32ea78e9.md` portent un espace final (`git diff --cached --check`), famille
  connue produite par `adverse-review.sh` (scope `core`), déjà notée par `workflow/subagent-contract`.
- Commits : `dfc6c05` « fix(workflow) » (réserve N1 du lot 5 et sa régression, demandé par la coordination), puis le
  lot 6. Le hook de pré-commit a réintégré la fiche et ce journal complets dans `dfc6c05` (re-stage des fiches
  couvertes, comportement connu) ; sans `--no-verify`, le découpage reste celui-là. L'arbre final est celui relu.

## 2026-11-24 — lot 7, compte rendu de chantier

Avancement de l'allègement relu (décision 3) : `quality/allegement-regles-fin-de-tache` en phase `review`, aucun
commit sur ses fiches depuis `97671ff` ; aucun conflit de consigne. `rapprocher.py` relancé sur `b62fdc3` avant de
commencer : `non_couverts=0`. Modèle et six règles relus dans le cadrage (bob-cadrage, contrat « Compte rendu de
chantier », exemple de quatre lots) ; aucun mécanisme n'y est fixé pour mettre à jour la PR de suivi ni la sortir du
brouillon (points ouverts tous tranchés, contrat de la PR de `dev-autonome-revue-par-debat` : plafond de 4 000
caractères seulement).
- **Deux commandes** dans `dev-batch.sh` : `aic.sh dev report <dossier>` (lecture seule ; `--pr-body` pour la
  description) et `aic.sh dev finish <dossier>` (dépôt et PR). Le contrôle du dossier réutilise `batch_load` et
  `check_lot_file` (lot 6), la lecture des valeurs `feature_frontmatter_scalar`.
- Petits choix tranchés :
  1. **Mise à jour de la PR de suivi** : nouvelle clé facultative `delivery.pr_update_cmd` (comme `pr_create_cmd`,
     avec `AIC_PR_READY=1`, `AIC_PR_BRANCH`, `AIC_PR_BASE`, `AIC_PR_TITLE`, `AIC_PR_BODY_FILE`), appelée une fois par
     `finish`. Pas une condition de lancement : en faire une aurait changé le contrat « Conditions d'activation »
     issu du cadrage (décision 27). Sans la clé, la mise à jour devient une action de l'opérateur, inscrite dans le
     compte rendu avant la fusion de la PR de suivi ; échec de la commande : blocage (code 5). **Réserve** : sans la
     clé, la PR de suivi ne quitte pas l'état brouillon d'elle-même ; à revoir avec Huy au lot 8 si la clé doit
     devenir une condition.
  2. **`finish` travaille dans la copie de travail du coordinateur**, plutôt que dans un dossier temporaire : elle
     doit être sur la branche de suivi, propre, et ses fichiers de lot égaux à ceux de la branche poussée (`git diff`
     contre `origin/aic/batch-<id>`, `report.md` exclu). Le commit ne contient que `report.md` (vérifié) ; la branche
     locale reste à jour ; un compte rendu identique n'est pas recommité (relance après un échec de push ou de PR).
     Commit refusé : `report.md` retiré ou rétabli, rien ne change.
  3. **Corps d'un fichier de lot** : sections `##` fixées dans `dev-chantier.md` (Fait, Vérifié, Non vérifié,
     Décisions, À vérifier avant fusion, Après la fusion, Signalements, Besoin, Raison, Conservé, Pour relancer) ;
     les six intitulés d'une décision sont ceux du modèle (« La question », « Le choix retenu », « Pourquoi »,
     « L'option écartée », « Si vous refusez », « Où le voir »), recopiés tels quels. La phrase « question, choix,
     raison, option écartée, coût d'un refus, où le voir » du lot 6 est gardée (contrôle WC section 9 inchangé).
  4. **Limite** : 4 000 octets pour tout hébergeur (la plus courte connue ; un caractère compte au moins un octet,
     `wc -c` ne dépend pas de la locale). Au-delà, les adresses des PR puis les dernières actions sont remplacées par
     un renvoi vers le compte rendu, sans jamais couper une ligne.
  5. **Date de fin** : celle du dernier commit qui touche un fichier de lot (stable d'une relance à l'autre), sinon
     l'heure courante.
  6. **Ordre** : relecture des PR et « Lot par lot » dans l'ordre des dépendances, à égalité le numéro (empilement
     des branches, décision 20 du cadrage). Un lot repose sur une décision quand il en descend par `depends_on`.
  7. Vérifié et non vérifié **requis** pour `delivered` et `not-converged` ; pour `blocked` et `not-started`,
     texte par défaut (« rien, le lot n'est pas livré »), le modèle du cadrage n'en montrant pas pour un lot non livré.
  8. Langage : minuscule initiale après « : » comme dans le modèle (un sigle reste tel quel), case « [ ] » d'une
     réserve retirée ; aucune valeur brute du fichier de lot (`delivered`, `outcome`…) ; les rondes restent dans le
     fichier de lot, nommé dans chaque lot (règle 5 : résultats bruts accessibles par un lien).
  9. La description n'est mise à jour qu'en fin de chantier : la mise à jour à chaque changement d'état n'est pas
     dans le lot 7.
  10. Test dans un fichier séparé, `tests/unit/test-dev-report.sh` (`test-dev-batch.sh` compte près de 1 000 lignes).
- Ligne d'état d'`aic.sh dev` complétée (fin de chantier sans accord), constante ON mise à jour.
- Tests : `test-dev-report.sh`, six sections (six règles sur un chantier de sept lots, description sous la limite
  dont un grand chantier de quarante lots, sept refus, fin nominale et relance, refus et blocages, sans commande de
  mise à jour). Copies faussées : limite levée (2 échecs), décision incomplète acceptée (1), migration oubliée (4).
- **Inventaire** recalé sur `b62fdc3` par correspondance des lignes inchangées ; deux nouveaux candidats rangés
  (I-24, I-38) ; colonne « Contrôle » d'I-37 et d'I-38. Résultat :
  `candidats=552 retenus=278 controles=35 huy=0 ecartes=239 non_couverts=0 doubles=0` ; gabarit 577.
- Gate verte (phases 1 et 3, contrôle strict de la fiche), fraîcheur `--staged --strict` OK (avertissements de
  fiches co-propriétaires seulement : `required-commit-trailers`, `vcs-provider-abstraction`, comportements non
  touchés), hygiène et dérive OK ; `dev.md` 128 lignes ; shellcheck : aucun avertissement nouveau (le programme
  awk du compte rendu porte une exception SC2016 commentée). Traces propriétaires : `aic-surface-canonical` et
  `aic-dev-skill` (journal), `feature-index-cache` (fiche, `done`). Suite complète : `BASELINE: ok reason=suite-verte`.
- Passe Codex du lot 7 (`--previous` b08f380f, delta `sha256:2dde611d…`) : **blocked**, intégrité intacte ; les
  constats précédents levés sauf deux mineurs. Preuve : `review/2026-11-24-2dde611d.md` (chemins absolus retirés,
  espaces finaux des en-têtes vides retirés).
  - N1 (bloquant, périmètre de publication) : `finish` ne comparait que le dossier du chantier et le dernier commit,
    puis poussait toute la branche ; un commit local non poussé qui touchait du code ailleurs partait avec le compte
    rendu. Correction : avant d'écrire puis avant le push, chaque commit non poussé ne doit toucher que `report.md`,
    et toute la branche, depuis la branche d'intégration (`coverage.md`), ne doit toucher que le dossier du chantier ;
    sinon refus (code 4, rien d'écrit ni de poussé) ou blocage (code 5). Régressions dans `test-dev-report.sh` [5/6] :
    commit local hors du dossier, compte rendu commité avec un autre fichier, branche de suivi déjà poussée avec du
    code (montages sans hooks, la commande testée garde les siens). Copie faussée sans ce contrôle : huit échecs.
  - P17 (mineur) : les deux commentaires de comptage de l'inventaire (550, 575) recalés à 552 et 577.
  - P20 (mineur, hors delta) : espaces finaux des en-têtes de `review/2026-11-24-32ea78e9.md` (lot 6) ; non corrigé,
    une retouche d'une preuve déjà consommée est hors du mandat ; famille `adverse-review.sh` (scope `core`).
- Suite complète après la ronde : `BASELINE: ok reason=suite-verte`.
- Passe de vérification Codex (`--previous` 2dde611d, delta `sha256:d15ec99c…`) : **blocked**, intégrité intacte.
  Preuve : `review/2026-11-24-d15ec99c.md`. N1 devient P21, prolongé par la correction : le contrôle global compare
  le dossier par une expression régulière (`grep -v "^$rel/"` : le point de `.docs` accepte `xdocs/…`), et ignore
  l'échec de `git diff` et de `git diff-tree` (une comparaison impossible passe pour conforme). P20 inchangé (hors
  delta). La ronde de correction du mandat est consommée : **arrêt sans commit**, question posée à Huy (seconde
  ronde ou arrêt du lot). Correction prévue si accord : préfixe littéral, échec de chaque commande git refusé, deux
  régressions (chemin `xdocs/…` déjà poussé, comparaison impossible faute d'ancêtre commun).
- **Seconde ronde accordée** par la session de coordination, dans le cadre du mandat d'autopilote de Huy
  (« autonome pour terminer jusqu'au lot 8 ») : option 1 de la question ci-dessus. Correction de P21 :
  - appartenance au dossier du chantier par un préfixe de chemin exact (comparaison de chaînes, aucun motif ; un nom
    que git rend entre guillemets ne commence pas par le dossier et est refusé) ;
  - chaque commande git du contrôle (`rev-list`, `diff-tree`, `diff`) est vérifiée : un échec refuse l'envoi avec un
    message « contrôle du périmètre impossible » (code 4 avant écriture, code 5 avant le push) ; `diff-tree` prend
    `--root` (un commit sans parent n'est plus vu vide).
  - Régressions dans `test-dev-report.sh` [5/6] : fichier `xdocs/batches/<id>/code.sh` déjà poussé sur la branche
    de suivi, branche de suivi sans ancêtre commun avec la branche d'intégration ; dans les deux cas, ni push, ni
    compte rendu écrit, ni PR touchée. Copie faussée (motif `=~ ^$rel/` et échec de `git diff` ignoré) : sept échecs.
  - P20 (espaces finaux de la preuve du lot 6) reste hors périmètre, sur décision de la coordination.
- Suite complète après la seconde ronde : `BASELINE: ok reason=suite-verte`.
- Troisième passe Codex (`--previous` d15ec99c, delta `sha256:14728337…`) : **blocked**, intégrité intacte ; les deux
  contournements de la passe précédente sont levés. Preuve : `review/2026-11-24-14728337.md`. P21 prolongé (même
  famille, borné) : `git diff --name-only` détecte les renommages et ne rend que le chemin d'arrivée ; un fichier
  déplacé depuis l'extérieur vers le dossier du chantier passait. Correction, dans la consigne de la coordination
  (« corrige si borné et refais une passe ») : `--no-renames` sur `git diff` et `git diff-tree`, le chemin d'origine
  est contrôlé. Régression [5/6] : `.ai/config.yml` déplacé dans le dossier du chantier et déjà poussé ; refus, ni
  push, ni compte rendu, ni PR. Copie faussée (renommages détectés) : quatre échecs.
- Contournement de la même famille trouvé à la relecture, avant la passe suivante : la référence de comparaison
  vient de la ligne « Base » de `coverage.md`, un fichier du dossier autorisé ; la pointer vers la branche de suivi
  vidait la comparaison. Correction : la référence doit être `origin/<branche>` hors `aic/`, et égale à celle que
  la planification a écrite (premier commit qui ajoute `coverage.md`) ; sinon refus. Régressions [5/6] : base
  détournée vers la branche de suivi, base changée depuis la planification. Copie faussée : cinq échecs.
- Suite complète après cette correction : `BASELINE: ok reason=suite-verte`.
- Quatrième passe Codex (`--previous` 14728337, delta `sha256:7f8a3623…`) : **blocked**, intégrité intacte ; le
  renommage est levé. Preuve : `review/2026-11-24-7f8a3623.md`. Nouveau constat N1 (famille « destination
  d'écriture non contrôlée ») : `report.md` déjà poussé en lien symbolique vers un fichier extérieur ; `cp` suivait
  le lien et écrasait ce fichier, sans restauration possible. P20 inchangé (hors périmètre, décision de la
  coordination).
- **Changement de conception, sur consigne de la coordination** (mandat d'autopilote de Huy ; consigne donnée pour
  le cas d'un nouveau blocage de la famille du périmètre, appliquée ici parce qu'elle lève aussi ce constat) :
  `finish` ne vérifie plus un historique local quelconque, il **construit lui-même le commit envoyé**. Parent : la
  tête distante de la branche de suivi, lue par `git ls-remote` et égale à la référence locale (sinon refus : la
  branche a avancé, `git fetch`). Arbre : celui du parent, dans un index temporaire (`GIT_INDEX_FILE` : `read-tree`,
  `update-index --cacheinfo` du seul `report.md`, `write-tree`, `commit-tree`) ; contrôle que le commit ne change que
  `report.md` ; `git push origin <commit>:refs/heads/<suivi>`, sans forcer. La copie de travail du coordinateur n'est
  jamais écrite (le lien symbolique n'est plus suivi) ; elle se met à jour par `git pull --ff-only`. Un `report.md`
  distant qui n'est pas un fichier ordinaire (lien, sous-module) est refusé.
  - Gardés : refus d'un commit non poussé (le compte rendu décrit l'état poussé, message « pousser ou retirer ce
    commit d'abord ») ; contrôle du contenu de la PR, appliqué à la tête distante (préfixe exact, `--no-renames`,
    échecs git refusés, référence « Base » verrouillée) : il ne garde plus l'envoi, devenu sûr par construction, mais
    refuse de sortir du brouillon une PR qui contient déjà autre chose que le dossier du chantier.
  - Tests : tous les cas des failles précédentes passent (deux messages attendus adaptés : un commit local étranger
    est désormais refusé comme commit non poussé) ; ajoutés : `report.md` en lien symbolique (refus, fichier visé
    intact, rien de poussé), commit construit (parent = ancienne tête distante, seul `report.md` change, copie de
    travail non écrite). Copie faussée (mode de `report.md` non contrôlé) : quatre échecs.
  - Réserve : `commit-tree` ne déclenche pas les hooks git ; le commit ne contient qu'un compte rendu généré (le
    contrôle « vrai commit, hooks compris » de la planification ne s'applique pas à ce commit).
- Suite complète avec la nouvelle conception : `BASELINE: ok reason=suite-verte`.
- Cinquième passe Codex (`--previous` 7f8a3623, delta `sha256:078ca7d1…`) : **blocked**, intégrité intacte ; P21
  (périmètre) et P22 (lien symbolique) **levés**. Preuve : `review/2026-11-24-078ca7d1.md`. Nouveau constat N1
  (famille « contournement des contrôles de commit », introduit par le changement de conception) : `commit-tree`
  ne déclenche ni `pre-commit` ni `commit-msg` ; la réserve consignée plus haut contredisait l'invariant « l'option
  ne désactive aucun contrôle exécuté par un script ou un hook ». Correction bornée, qui garde la conception de la
  coordination (le commit envoyé part de la tête distante et ne change que `report.md`) : le commit est fait dans un
  dossier de travail temporaire détaché sur la tête distante, par un vrai `git commit`, hooks compris ; parent et
  périmètre contrôlés avant le push ; chaque dossier du chemin doit être un vrai dossier dans l'arbre distant
  (l'écriture ne suit aucun lien). Index temporaire et `commit-tree` retirés ; la réserve « hooks » est levée.
  Régressions [5/6] : `pre-commit` puis `commit-msg` qui refusent (blocage code 5, rien de poussé, aucune PR touchée,
  copie de travail du coordinateur intacte), puis commit accepté par les hooks du modèle. Copie faussée (commit sans
  hooks) : échecs sur les deux hooks (code, blocage nommé, rien de poussé, aucune PR touchée).
- Suite complète après cette correction : `BASELINE: ok reason=suite-verte`.
- Sixième passe Codex (`--previous` 078ca7d1, delta `sha256:f7d691a9…`) : **blocked**, intégrité intacte ; P21 et P22
  restent levés. Preuve : `review/2026-11-24-f7d691a9.md`. Trois constats bornés, introduits par la correction
  précédente, corrigés :
  - P23 (contrôles de commit) : un `core.hooksPath` relatif (dossier local, éventuellement ignoré) était cherché dans
    le dossier temporaire, où il n'existe pas. Correction : le dossier des hooks actif chez le coordinateur
    (`git rev-parse --git-path hooks`, rendu absolu) est imposé au dossier temporaire (`-c core.hooksPath=`), pour
    sa création et pour le commit. Régression : `.hooks-local` relatif et ignoré, `pre-commit` puis `commit-msg` qui
    refusent ; blocage, rien de poussé, aucune PR touchée.
  - N1 (nettoyage) : un blocage après commit (push refusé) laissait le nettoyage retirer le dossier temporaire et
    perdre la référence du commit. Correction : le blocage annule aussi le retrait du dossier de travail et nomme le
    dossier et son `HEAD`. Régression : push refusé par le serveur (`pre-receive` du dépôt d'essai) ; dossier toujours
    enregistré, `HEAD` dont le parent est la tête distante.
  - N2 (chemin) : découpage du dossier sur les espaces. Correction : découpage sur « / » seulement
    (`IFS=/ read -a`). Régression : `AI_CONTEXT_DOCS_ROOT="docs metier"`, seul le compte rendu change.
  - Copies faussées, une par correction annulée : hooks relatifs (échecs sur les deux hooks), nettoyage (2 échecs),
    découpage (2 échecs).
- Suite complète après cette ronde : `BASELINE: ok reason=suite-verte`.
- Septième passe Codex (`--previous` f7d691a9, delta `sha256:3a93234f…`) : **blocked**, intégrité intacte ; P21 à P25
  levés. Preuve : `review/2026-11-24-3a93234f.md`. N3 (même famille que P23 : une opération git du dossier
  temporaire perd un contrôle du projet) : le push n'imposait pas le dossier des hooks du coordinateur, un `pre-push`
  relatif et ignoré ne s'exécutait pas. Correction : toute commande git du dossier temporaire passe par une seule
  fonction (`gwt`) qui impose ce dossier ; plus aucune commande ne peut l'oublier. Même défaut corrigé dans la
  planification du lot 4 (`cmd_plan`, fonction `gpl`), avec son contrôle de périmètre passé au préfixe exact,
  `--no-renames` et échec de `git diff` refusé (même famille que P21). Régressions : `pre-push` relatif et ignoré qui
  refuse dans `test-dev-report.sh` [5/6] (blocage, rien de poussé, aucune PR, commit préparé conservé) ; `pre-commit`
  relatif et ignoré pendant la planification dans `test-dev-batch.sh` [10/15]. Copies faussées : push sans le
  dossier des hooks (4 échecs), planification sans le dossier des hooks (échecs sur le code, le blocage et le push).
- Inventaire recalé après cette ronde (I-32 : +10 lignes dans `dev-batch.sh` après la planification) : `non_couverts=0`.
- Suite complète après cette ronde : `BASELINE: ok reason=suite-verte`.
- Huitième passe Codex (`--previous` 3a93234f, delta `sha256:4218ebec…`) : **go avec réserves**, intégrité intacte ;
  P21, P23 et P26 (ancien N3) levés, aucun nouveau bloquant. Preuve : `review/2026-11-24-4218ebec.md`. Livraison.
  Réserves consignées : (1) Codex a inspecté les tests de publication sans les rejouer (environnement en lecture
  seule) ; ils sont rejoués ici : `test-dev-report.sh`, `test-dev-batch.sh` verts, suite complète
  `BASELINE: ok reason=suite-verte` ; (2) P20, espaces finaux des en-têtes `base:` et `head:` de
  `review/2026-11-24-32ea78e9.md` (lot 6), hors périmètre sur décision de la coordination ; (3) sans
  `delivery.pr_update_cmd`, la PR de suivi ne sort pas seule du brouillon (action de l'opérateur, inscrite dans le
  compte rendu) ; à revoir avec Huy au lot 8.

## 2026-11-24 — lot 8 (recette)

- Partie de `main` = `de75d6b` (fusion du lot 7). Allègement relu (décision 3) : phase `review`, lots 1 à 4b
  livrés, rien de nouveau depuis le lot 7 ; aucun conflit de consigne.
- `rapprocher.py` relancé : 13 lignes non couvertes, toutes décalées par `4006b49` (règle de mise en forme du
  contrat de restitution, fusionnée après le recalage du lot 7) dans `AGENTS.md`, `response-style.md` et
  `aic-restitution.md` ; citations de I-25 et de l'annexe recalées. Après la nouvelle consigne de
  `dev-chantier.md` (+2 lignes), deux citations recalées. Résultat : 552/278/35/0/239, aucun non couvert ;
  gabarit 577.
- Dépôt d'essai rendu par `copier copy --vcs-ref=HEAD` depuis `main` (sinon Copier prend la dernière étiquette,
  `v1.19.0`, sans le lot 7). La variable `AI_CONTEXT_DEBATE_COCKPIT` de la session prime sur la configuration du
  dépôt d'essai : la première planification a sondé le vrai Codex (refusé, modèle fictif) ; variable retirée
  ensuite, faux outil de débat seul.
- Scénarios, contrôles de l'inventaire, lots 2 à 7, lecteur naïf : `aic-dev-chantier-autonome/recette-lot8.md`.
- Défauts bornés corrigés : consigne d'écriture des états par le coordinateur (`dev-chantier.md`, « Fin d'un
  lot ») ; jointure des puces du compte rendu (`dev-batch.sh`, `addsec`). Tests ajoutés ; la copie faussée
  (ancien `dev-batch.sh`) fait échouer les deux nouvelles vérifications de `test-dev-report.sh`.
- Suite complète option allumée : 110 sur 110 (I-44).
- Observations laissées à Huy, sans changement : adresse de la PR de suivi absente du compte rendu ; base d'une
  PR de lot parti de la branche d'un autre lot non fixée (`dev.md:109`) ; reprise du lot non livré avant la
  fusion de la PR de suivi non dite ; alerte de taille de contexte qui demande un prompt de reprise même option
  allumée (I-50 maintenu, comportement d'un vrai agent non observé) ; blocage sûr du commit = hook git
  `commit-msg`, actif seulement si `core.hooksPath` est posé.
- Relecture Codex (`gpt-6-astra`, `high`, `--previous` 4218ebec, delta `sha256:52cdb856…`) : **go avec réserves**,
  intégrité intacte, aucun nouveau constat bloquant ; P1 à P26 levés sauf P20 (espaces finaux de
  `review/2026-11-24-32ea78e9.md`, preuve du lot 6, hors du delta, laissé tel quel comme au lot 7). Codex n'a pas
  pu rejouer les tests à dépôts temporaires (environnement en lecture seule) : ils sont rejoués ici
  (`test-dev-report.sh`, `test-aic-dev-workflow-contract.sh` verts, suite `BASELINE: ok reason=suite-verte`).
  Preuve : `review/2026-11-24-52cdb856.md`. Aucune ronde de correction.

## 2026-11-24 — lot 8 bis, gestes de l'opérateur (décision 7)

- Constat : Huy a lu le compte rendu d'essai du lot 8 et a répondu « non, je ne sais pas ce que je dois faire ».
  Le compte rendu disait quoi obtenir, jamais quel geste faire : lieu de la réponse à une décision absent, liens
  des PR hors de la liste d'actions, ordre de fusion non dit, fiche et commande de relance absentes, adresse de la
  PR de suivi inconnue, mots internes non expliqués.
- **Décision de Huy, 2026-11-24** : septième règle du contrat « Compte rendu de chantier », un geste précis par
  action (lien ou commande exacte, quoi y faire, ce qui se passe ensuite). Décision 7 de la fiche.
- Vérification préalable : `aic.sh dev relaunch` ne relance rien, il décide seulement, et refuse tout lot autre
  que `blocked` ou `waiting` (`dev-batch.sh`, `cmd_relaunch`) ; aucune commande ne porte le refus d'une décision ;
  aucune procédure ne disait comment l'opérateur déclenche une relance après `finish`. Question remontée à la
  coordination avec trois options.
- **Décision de la coordination, 2026-11-24** : option 1, sans nouveau script. Refuser = commentaire exact sur la
  PR, aucune fusion de cette PR ni de celles qui en dépendent, phrase à écrire à une session d'agent ordinaire ;
  relancer = fiche complétée sur la branche d'intégration, `AI_CONTEXT_DEV_UNATTENDED=1 claude` (ou `codex`)
  depuis le dossier du dépôt, phrase « Relance le lot <lot> du chantier <chantier> » ; section « Relance demandée
  par l'opérateur » de `dev-chantier.md` (`dev relaunch`, rejeu, état, puis `report` et `finish`) ; clé
  `tracking_pr` ; ordre de fusion = ordre des dépendances. Chaque geste doit se copier tel quel.
- Réalisé : `dev-batch.sh` (programme du compte rendu lu par un document intégré ; actions en titres avec lien et
  gestes ; « Mots utilisés » ; agents détectés par leur compétence `aic-dev`, sinon Claude Code et Codex cités ;
  `check-lot` accepte `tracking_pr` ; `dev plan` l'inscrit par un second commit poussé), `dev-chantier.md`,
  `dev-plan.md`, gabarits miroirs. Section facultative `## Fiche à compléter` du corps d'un lot non livré.
- Tests : `test-dev-report.sh` vert (209 contrôles) ; rejoué sur l'ancien script (dépôt principal, sans
  `tracking_pr`), 33 échecs dont 23 de la règle 7 ; avec `tracking_pr`, l'ancien `check-lot` refuse la clé.
  `test-aic-dev-workflow-contract.sh` section 9 (huit contrôles). `test-dev-batch.sh` sections 3 et 8.
- Lectures naïves (agents Sonnet, niveau moyen, compte rendu seul) : la première retrouve chaque geste mot pour
  mot mais doute sur de petits points (session du refus, mode de fusion, éditeur et emplacement dans la fiche,
  envoi refusé, dossier de la relance, poste, abandon) ; tous corrigés. La seconde conclut « Je sais quoi faire
  sans rien deviner : oui ». Détail : `recette-lot8.md`. Geste « compléter la fiche sur `main` » joué dans le
  dépôt d'essai (commit avec les hooks du modèle, push) : il passe.
- Relecture Codex, passe 1 (`gpt-6-astra`, `high`, `--previous` 52cdb856, delta `sha256:460b7a15…`) : **blocked**,
  cinq nouveaux constats et un ancien non levé. N1 : le second commit de `dev plan` (adresse de la PR de suivi)
  était poussé sans contrôle après les hooks ; contrôlé désormais (parent, fichiers de lot seuls), test d'un hook
  qui glisse un fichier extérieur. N2 : un lot non abouti repris et gardé restait non livré, ses dépendants
  bloqués ; le compte rendu donne la phrase qui l'inscrit livré, la procédure le prévoit. N3 : une décision d'un
  lot sans PR produisait « sur la PR , » et un push ; le refus se dit désormais à la relance. N4 : `git pull
  --ff-only` sans branche suivie ; remplacé par `git fetch` et `git merge --ff-only origin/…` dans la procédure et
  les gestes. N5 : chemins non protégés dans les commandes à copier ; protégés (racine documentaire avec
  espace testée). P17 : comptes de l'inventaire périmés ; recalés. P20 reste hors du delta. Preuve :
  `review/2026-11-24-460b7a15.md`.
- Relecture Codex, passe 2 (`--previous` 460b7a15, delta `sha256:c9d06e82…`) : **blocked**, cinq défauts ouverts
  au lieu de sept. N1 : un lot non abouti gardé qui conserve une décision doit passer `decisions-to-validate`,
  pas `to-review` ; la procédure choisit l'issue selon les décisions, la phrase de l'opérateur ne l'impose plus.
  N2 : la fiche complétée sur la branche d'intégration n'atteignait pas la base de reprise (branche du lot parent) ;
  la relance fusionne désormais la branche d'intégration à jour dans la branche de départ (conflit = blocage).
  N3 (bloquant, introduit par la passe 1) : `git worktree add -B` pouvait effacer un commit local non poussé de la
  branche de suivi ; remplacé par la réutilisation de la branche existante, jamais `-B` ni `reset`, commit non poussé
  poussé sans forcer, divergence = blocage. P30 (ancien N4) : les derniers `git pull --ff-only` (fin du chantier,
  procédure et message) deviennent `git fetch` puis `git merge --ff-only origin/<branche>`. P20 : espaces finaux
  retirés des preuves de ce lot ; l'ancienne preuve `32ea78e9`, hors du delta, reste telle quelle. Preuve :
  `review/2026-11-24-c9d06e82.md`.
- Relecture Codex, passe 3 (`--previous` c9d06e82, delta `sha256:d1465203…`) : **blocked**, trois défauts ouverts
  dans le delta au lieu de cinq (P20 sort du delta). N1 (bloquant, introduit par la passe 2) : la relance poussait
  tel quel un commit local non poussé, y compris celui que `dev plan` avait refusé pour un fichier extérieur ;
  désormais un commit qui touche autre chose que le dossier du chantier est un blocage, conservé et nommé, et les
  autres sont contrôlés par `check-lot` avant le push. N2 : le refus d'une décision ignorait un lot de la même fiche
  empilé sur la branche du lot sans `depends_on` ; `report` mesure cet empilement sur les branches distantes
  (ascendance stricte) et le traite comme une dépendance (refus, ordre de fusion), test `test-dev-report.sh`
  section 7. P30 : le dernier `git pull --rebase` de « Fin d'un lot » devient `git fetch origin` puis `git rebase
  origin/aic/batch-<chantier>`. Inventaire : quatre citations recalées (+4 lignes), toujours aucun non couvert.
  Preuve : `review/2026-11-24-d1465203.md`.
- Relecture Codex, passe 4 (`--previous` d1465203, delta `sha256:96338d82…`) : **blocked**, deux défauts au lieu de
  trois, tous deux introduits par la passe 3. N1 (bloquant) : le contrôle de la relance par `git diff --name-only`
  masquait le chemin d'origine d'un renommage extérieur vers le chantier ; il passe à `--no-renames`, comme le
  contrôle de `dev plan`. N2 : l'empilement mesuré sur les branches était ajouté après le calcul de l'ordre de
  fusion ; il l'est désormais avant (titre et détail concordent), test d'un lot 1 repris depuis le lot 2.
  Inventaire : deux citations recalées (+1 ligne). Preuve : `review/2026-11-24-96338d82.md`.
- Relecture Codex, passe 5 (`--previous` 96338d82, delta `sha256:ca7ecadf…`) : **blocked**, les deux défauts de la
  passe 4 levés, deux autres relevés, manqués aux passes précédentes : le nombre ne baisse plus (2 puis 2). N1
  (bloquant, conformité) : la fonction awk `sq` créée pour protéger les chemins n'avait pas de recherche de
  réutilisation consignée ; elle est retirée au profit de `printf %q`, déjà employé dans le modèle (recherche et
  choix consignés dans la fiche, lot 8 bis). N2 : la promesse « la PR dépendante se met à jour d'elle-même » est
  fausse avec une fusion « squash » ; le geste demande désormais le mode « merge », qui garde les commits.
  Preuve : `review/2026-11-24-ca7ecadf.md`. Corrections appliquées, suite de la relecture soumise à la coordination.
- **Décision de la coordination, 2026-11-24** : sixième passe Codex accordée. Raison : chaque passe a levé les
  défauts de la précédente (7, 5, 3, 2, 2) ; la passe 5 marque un premier palier, ses deux constats sont étroits et
  déjà corrigés. Sur « go » ou « go avec réserves » étroites : commit et fusion locale ; sur un nouveau « bloqué » :
  arrêt sans commit.
- Relecture Codex, passe 6 (`--previous` ca7ecadf, delta `sha256:7776e249…`) : **go avec réserves**, intégrité
  intacte, les deux défauts de la passe 5 levés, aucun nouveau constat bloquant. Réserves consignées : Codex n'a pas
  pu rejouer les essais d'intégration (environnement en lecture seule) ; ils sont rejoués ici (`test-dev-report.sh`,
  `test-dev-batch.sh`, `test-aic-dev-workflow-contract.sh` verts ; suite complète 110 sur 110) ; P20 (espaces
  finaux de l'ancienne preuve `32ea78e9`, hors du delta) reste tel quel, comme aux lots 7 et 8. Preuve :
  `review/2026-11-24-7776e249.md`.

## 2026-11-25 — DONE

### Evidence
- Critère de fin : confirmé par Huy le 2026-11-25, après lecture du nouveau compte rendu d'essai (fin de
  `recette-lot8.md`) ; sa réponse, relayée par la session de coordination : « Oui, clore la fiche ».
- Recette du lot 8 bis : compte rendu régénéré sans aucun appel externe sur le dépôt d'essai ; second lecteur
  naïf (agent neuf) : « Je sais quoi faire sans rien deviner : oui », refus et relance retrouvés geste par geste ;
  geste « compléter la fiche sur `main` » joué tel quel dans le dépôt d'essai, hooks compris.
- Tests : `bash tests/run-unit-tests.sh` ✅ (110 passed), au commit `49527c2` puis rejoué pour cette clôture.
- Revue du delta de clôture : `review/2026-11-25-ebebb12a.md` (claude, relecture en session, niveau trivial,
  go) ; dernière revue du code : `review/2026-11-24-7776e249.md` (codex, go avec réserves).
- Non-régression : `bash .ai/scripts/check-baseline-regression.sh --reuse` → ok (suite-verte).
- Structure : `bash .ai/scripts/check-feature-docs.sh --strict workflow/aic-dev-chantier-autonome` ✅ (deux
  phrases modèles de la règle 7 passées en code en ligne pour ne plus être lues comme des trous).

### Résumé livré
- Option `AI_CONTEXT_DEV_UNATTENDED=1`, désactivée par défaut : `aic-dev-plan` découpe un chantier cadré en lots,
  `aic-dev` les développe tous jusqu'à des PR non fusionnées, sans accord humain après le cadrage.
- Inventaire des arrêts humains du modèle, fichiers de lot sous `.docs/batches/`, branche et PR de suivi,
  rondes de correction sans plafond avec sortie « non abouti », classement des situations d'arrêt.
- Compte rendu de fin de chantier (`dev-batch.sh report`) : un geste précis par action (règle 7), refus d'une
  décision et relance d'un lot copiables tels quels, lexique final.
- Restent à l'arbitrage de Huy, hors de cette fiche : base d'une PR de lot parti de la branche d'un autre lot,
  clé facultative `delivery.pr_update_cmd`.

### Commit suggéré
docs(workflow): clore la fiche aic-dev-chantier-autonome

- 2026-11-25 — surface traversée : release v1.20.0 (CHANGELOG, MIGRATION, PROJECT_STATE) ; la fiche, close, n'évolue pas.

## 2026-11-27 — Réouverture

- Raison : premier chantier réel `2026-11-26-socles-techniques` ; le lot 04 a enchaîné environ 24 revues adverses et 35 revues de complétude en environ 20 h. La sortie « non abouti » a fonctionné (revue 6 : 17, 13, 8, 7, 5, 5, 6) ; la durée vient de la reprise « jusqu'au go de Codex » sous le critère du cahier « rien à ajouter ». Mesures : journaux de sessions Codex des 26 et 27 novembre (stockage local de l'outil, hors dépôt), transcript de coordination `234070ee`, fichiers de lot de la branche de suivi.
- Déclencheur : règle d'arrêt par gravité fixée par Huy le 2026-11-27 pour les lots 04 à 11 (`eeeccad7` sur la branche de suivi) ; cadrage en session, « Oui, cadre-la » puis « Garder ma décision » (un lot non abouti reste une décision de l'opérateur).
- Décision : lot 9 ajouté à la fiche (section Décisions, Validation, Historique) ; livraison sur absence de `blocker`/`major` dans toutes les revues d'une même ronde et d'un même delta, gravité de Codex jamais reclassée, non-convergence comptée sur `blocker`+`major`.
- next : plan d'exécution du lot 9 (forme des comptes par gravité dans `aic.sh dev round`, sort de l'ancien `--open=`), puis implémentation et tests.
- 2026-11-27 — revue adverse Codex (gpt-5.6-sol, medium, croisée) du commit de réouverture : `blocked` (preuve `review/2026-11-27-5582ba83.md`). Constat 1 (bloquant) : contrat de ronde renvoyé au plan ⇒ fixé dans la fiche (appel `--review=<type>,<empreinte>,<b>,<m>,<n>`, clé `required_reviews`, refus code 2 dont l'ancien `--open=`, persistance, lecture prudente de l'ancien format). Constat 2 (majeur) : « huit lots » contradictoire ⇒ description, résumé, granularité et décision 1 précisent le lot 9 ajouté le 2026-11-27.
- 2026-11-27 — 3e ronde accordée par Huy (« Oui, troisième ronde ») après la revue de vérification Codex `blocked` (preuve `review/2026-11-27-d7af1611.md`, famille récurrente : contrat de ronde réparti entre sections non réconciliées). « Fichier de lot » devient le contrat canonique : clé `required_reviews` ajoutée à la liste fermée (format, défaut `[adverse]`, refus par `dev plan` et `check-lot`), ligne de `## Rondes` unique par ronde avec sommes et détail par type, lecture prudente de l'ancien format ; le lot 9 y renvoie ; renvoi « forme fixée au plan » retiré. Remplace le « next » de l'entrée Réouverture : la forme d'appel et le sort de `--open=` sont désormais fixés dans la fiche ; next = PR de réouverture, puis aic-dev sur le lot 9.
- 2026-11-27 — Écart annoncé et tracé : la règle de revue rend la main après un second `blocked` (`.ai/review/application-review.md`, boucle bornée) ; Huy a demandé « avance avec aic dev en toute autonomie ». Arbitrage : rondes poursuivies sans question, avec la règle du lot 9 appliquée à elle-même (livraison dès qu'aucun constat bloquant ni majeur ne reste ; arrêt si leur nombre ne baisse pas deux rondes de suite ; jamais de fusion). 4e ronde, réponse à la preuve `review/2026-11-27-2fa4714c.md` : chemins personnels et espaces finaux retirés des preuves ; types de revue reçus = exactement `required_reviews` ; seuls les mineurs sont listés avant fusion (règle de Huy), les notes ne le sont pas.
- 2026-11-27 — 5e ronde, réponse à la preuve `review/2026-11-27-d4ca4df2.md` (1 bloquant, 1 majeur, contre 2 et 1 à la ronde précédente : la boucle progresse). Écart tracé : l'entrée « Réouverture » du jour, non encore publiée, est corrigée en place pour retirer un chemin du dossier personnel (décision 5 de la fiche, qui prime ici sur l'ajout seul) ; aucune autre entrée touchée. Validation du lot 9 complétée : refus d'une ronde sur un delta inchangé (contrat de ronde) et refus d'une preuve dont `delta:` diffère de la ronde livrée (`check-review-evidence.sh --require-delta`).
- 2026-11-27 — 6e ronde, réponse à la preuve `review/2026-11-27-4493c40f.md` (2 bloquants ; 1 bloquant + 1 majeur à la ronde précédente : pas de baisse, première ronde sans progrès, la boucle continue une fois selon sa propre règle). La ligne de `## Rondes` garde l'empreinte entière (`sha256:` et 64 caractères), seule forme qui détecte exactement un delta inchangé ; les preuves du jour ne citent plus aucun chemin du dossier personnel.
- 2026-11-27 — PR de réouverture ouverte : https://github.com/qhuy/ai_context/pull/31 (revue Codex go, preuve `review/2026-11-27-6fbfc577.md`, suite 111/111). next : après fusion par Huy, lancer aic-dev sur le lot 9 depuis main.

## 2026-11-27 — aic-dev, lot 9 « Livraison par gravité » : plan

- Lancement : go de Huy pour aic-dev sur le lot 9 (plan, implémentation, gate, revue adverse, commit, push, PR ; jamais de fusion), relayé par la session de coordination. Préconditions vérifiées après `git fetch origin` : `origin/main` = `6c3b1e82` (PR #31 fusionnée), fiche `active`, phase `implement`, `check-feature-docs --strict` vert, fiche présente dans `origin/main`, sonde `risky` : relecteur `codex:gpt-6-astra:high`, revue croisée ; cockpit absent (`debate.cockpit_path` vide) : revue adverse, pas de débat ; `BASELINE: planned`.
- Écart tracé : la branche `aic/workflow-aic-dev-chantier-autonome` est créée par `git switch --no-track -c … origin/main` dans le dossier de travail de la session (déjà un worktree propre à `origin/main`), au lieu d'un `git worktree add` séparé ; même effet (branche sans suivi, partie de la base), aucun autre dossier créé. `BASE_SHA` = `6c3b1e829eda75e741d74047336fcdf9ed6a2b35`.
- Conventions lues : aucune (`.ai/rules/` ne contient ni `back.md`, `front.md`, `architecture.md`, `security.md`, `tech-*.md`, `stack-*.md`) ; `conventions=` vide.
- Surfaces, dans l'ordre :
  1. `tests/unit/test-dev-batch.sh` d'abord (rouge attendu) : scénarios « Lot 9 » de la Validation ; migration des appels `--open=` des sections lots 5 et 6 vers la nouvelle forme (le contrat refuse l'ancien appel) ; le test « option éteinte » reste inchangé.
  2. `.ai/scripts/dev-batch.sh` : clé de liste `required_reviews` (liste fermée, contrôles format/doublon/`adverse` dans `check-lot`) ; colonne facultative `Revues` du tableau `## Lots` du plan (`[adverse, completude]` ; vide ou `—` : clé absente) contrôlée par `check-plan`/`plan` et écrite dans le fichier de lot ; `cmd_round` au contrat de ronde (option éteinte vérifiée en premier : code 3 quels que soient les arguments, comme le test existant l'attend ; refus code 2 ; ligne de `## Rondes` canonique ; lecture prudente de l'ancien format) ; usage.
  3. `.ai/scripts/aic.sh` : ligne d'aide de `dev round`.
  4. Procédures : `dev-annexe.md` § « Ronde de correction » (paragraphe de l'option), `dev-chantier.md` (débat sans accord, boucle, `## À vérifier avant fusion`, classement « non abouti »), `dev-plan.md` § « Option de chantier autonome » (colonne `Revues`).
  5. Miroirs `template/*.jinja` identiques (aucun `${#…}` introduit, sinon `{% raw %}`).
  6. Fiche (Historique, phase `review`) ; traces d'une ligne chez `workflow/aic-dev-skill` (`dev-annexe.md`) et `workflow/dev-plan-skill` (`dev-plan.md`).
- Contrats : `aic.sh dev round` (seul appelant : la procédure mise à jour ici), clé `required_reviews`, ligne de `## Rondes` ; `check-review-evidence.sh` inchangé (le scénario « preuve dont `delta:` diffère » rejoue le contrôle existant `--require-delta`).
- `.ai/review/application-review.md` : inchangé. Son exception « option de chantier autonome » renvoie déjà toute la boucle à `dev-annexe.md`, « Ronde de correction », qui porte la règle de livraison ; aucun passage de relais vers `core/aic-review-adverse-ai`.
- Checks : `bash tests/unit/test-dev-batch.sh`, tests de contrat (`test-aic-dev-workflow-contract.sh`, `test-check-skills-parity.sh`, `test-surface-manifest.sh`), `check-dogfood-drift`, `check-feature-docs --strict`, `check-feature-freshness --worktree --strict`, puis suite complète.

## 2026-11-27 — aic-dev, lot 9 : implémentation

- Rouge constaté avant le code : `test-dev-batch.sh` s'arrêtait dès la première ronde (`--review` inconnu de l'ancien `round`, code 2). Vert ensuite : 495 contrôles.
- Couverture des scénarios « Lot 9 » de la Validation (`tests/unit/test-dev-batch.sh`, section 16 sauf mention) :

| Scénario | Test |
|---|---|
| Livraison sans `blocker`/`major` dans l'adverse et la complétude, mineurs listés | « sans bloquant ni majeur, mineurs listés : deliver » ; « ligne canonique : sommes, verdict, empreinte entière, détail… » |
| « go avec réserves » qui garde un `major` : ronde suivante | « go avec réserves avec un majeur : continue » |
| Manque majeur de complétude malgré un adverse « go » | « complétude avec un majeur, adverse go : continue » |
| Revues d'une ronde sur des deltas différents | « empreintes différentes dans une ronde : code 2 / nommé / fichier intact » |
| Non abouti sur `blocker`+`major` seulement | « mineurs qui montent, majeurs qui baissent : jamais not-converged » ; « majeurs qui stagnent deux rondes, mineurs qui baissent : not-converged » |
| Refus code 2, fichier intact : empreinte de la ronde précédente, `--open=`, adverse absente ou répétée, type exigé absent, type non exigé présent, mineurs sans section | « relance sur un delta inchangé », « ancien --open= », « revue adverse absente », « revue adverse répétée », « type répété », « type exigé absent », « type non exigé présent », « mineurs ouverts sans section… », « mineurs ouverts, section vide » |
| Livraison d'une ronde où ne restent que des notes, sans section | « seules des notes : deliver sans section » |
| Preuve dont `delta:` diffère de la ronde livrée, refusée par `check-review-evidence.sh --require-delta` | « preuve d'une autre empreinte : refusée (code 1) / jamais ok » ; témoin « preuve de l'empreinte de la ronde livrée : acceptée » |
| Ligne de l'ancien format lue comme bloquants et majeurs | « ancien format lu comme bloquants et majeurs : baisse, on continue » ; « ancien format puis une stagnation : on continue » |
| `required_reviews` absente, valide, vide, doublon, type invalide, sans `adverse` : `check-lot` | « required_reviews absente ou valide : check-lot ok » ; boucle « required_reviews <cas> : code 4 / clé nommée / motif / seul motif » |
| Mêmes cas dans `dev plan` (rien de créé) | boucle « plan, revues <cas> : code 4 / nommé / motif / rien de créé » ; « plan, revues absentes : check-plan ok » ; « plan : required_reviews écrite dans le fichier de lot » |
| Persistance puis reprise d'une ronde à deux types | « ronde à deux types : sommes et détail inscrits » ; « reprise : ronde suivante en baisse, livraison » ; « reprise : ligne de la ronde 0 inchangée » ; détail incohérent refusé (code 4) |
| Option éteinte : rien ne change | « option éteinte : code 3 » (section 11, test existant inchangé) ; « option éteinte, nouvelle forme : code 3 / fichier inchangé » |

- Tests des lots 5 et 6 (sections 11 et 12) migrés vers `--review` : le contrat refuse l'ancien appel. Changement de sens assumé : « go avec réserves » avec un défaut ouvert livrait, il faut désormais zéro bloquant et zéro majeur ; le refus de `--verdict=blocked --open=0` disparaît (la décision ne livre pas un `blocked`, quels que soient les comptes).
- Contrôles : `check-feature-docs --strict` ✅, `check-feature-freshness --worktree --strict` ✅ (trace ajoutée au journal de `core/aic-surface-canonical` pour l'aide d'`aic.sh`, comme aux lots 3 à 7), `check-dogfood-drift` ✅, `test-aic-dev-workflow-contract`, `test-check-skills-parity`, `test-surface-manifest`, `test-task-completion-states` ✅, `check-text-hygiene` ✅, `git diff --check` ✅.
- Gate (phases 1 à 3 de `quality-gate.md`) : 12 contrôles structurels verts, `check-feature-freshness --staged --strict` ✅, fiche en phase `review`, aucun bloqueur.
- Non-régression : premier passage `BASELINE: regression reason=vert-sur-base-rouge-sur-branche` (113/114 ; seul rouge `test-freshness-shared-policy`, scénario « dossiers », sur un dépôt d'essai synthétique sans lien avec les surfaces du lot ; vert en le rejouant seul). Rejeu de `check-baseline-regression.sh --base=origin/main` : `BASELINE: ok reason=suite-verte` (114/114). Hypothèse — à vérifier hors de ce lot : instabilité de ce test sous seize tâches parallèles.
- Ronde 0 (revue adverse Codex gpt-6-astra, effort élevé, croisée, empreinte `sha256:a4b7de1c1e8ec94046264a62a020a4a710dda20da314072258ee1547bde005cc`) : `blocked`, 1 bloquant, 0 majeur, 1 mineur. Bloquant : aucun contrôle ne liait la ronde qui livre, la preuve déposée et le delta courant (`check-review-evidence.sh` ne compare la preuve qu'au delta courant) ⇒ option `--proof=<preuve>` de `aic.sh dev check-lot` (lecture seule) qui exige que la dernière ronde livre et que les trois empreintes soient égales ; procédures (`dev-chantier.md`, `dev-annexe.md`) et contrat de la fiche mis à jour ; tests « ronde A, preuve et delta B » refusé, cas positif, preuve d'une autre empreinte, dernière ronde qui ne livre pas, deux fichiers. Mineur : `round` lisait les arguments avant le contrôle d'option éteinte ⇒ contrôle déplacé en tête ; tests avec option inconnue, deux chemins et `--open=` (code 3, fichier inchangé). Boucle : la ronde suivante continue tant que bloquants et majeurs baissent (règle du lot 9 appliquée à elle-même).
- Ronde 1 (revue de vérification Codex gpt-6-astra, effort élevé, croisée, `--previous` = ronde 0, empreinte `sha256:83fa88a5c9cbd9fd65e70a0ba8f91a602ea66ab84f93fe84185cead2832dea58`) : `go`, 0 bloquant, 0 majeur, 1 mineur ; les deux constats de la ronde 0 sont levés. Bloquants et majeurs : 1 puis 0, la boucle converge ; livraison selon la règle du lot 9, sans nouvelle revue sur ce delta.

## 2026-11-27 — aic-dev : PR ouverte

- Étape : livraison. Niveau `risky` (raisons : contrat de `workflow/aic-dev-chantier-autonome`, `workflow/aic-dev-skill`, `workflow/dev-plan-skill`) ; cockpit absent, donc revue adverse croisée et non débat.
- Revues : ronde 0 `blocked` (1 bloquant, 1 mineur), ronde 1 `go` (1 mineur). Preuve déposée : `review/2026-11-27-83fa88a5.md` (revue réelle de la ronde 1, verdict non réécrit).
- Gate : phases 1 à 3 vertes ; `BASELINE: ok reason=suite-verte` sur l'empreinte livrée (114/114) ; `test-dev-batch.sh` 509 contrôles verts.

### À vérifier avant merge
- [ ] Mineur N1 de la revue Codex (ronde 1) : la section « Validation » de la fiche, scénario « preuve exportée dont `delta:` diffère de l'empreinte de la ronde livrée », cite encore `check-review-evidence.sh --require-delta` ; le contrôle qui compare la ronde, la preuve et le delta est désormais `aic.sh dev check-lot <fichier-de-lot> --proof=<preuve>` (procédures et contrat de ronde déjà à jour). À aligner dans une prochaine modification de la fiche.
- [ ] `test-freshness-shared-policy` (scénario « dossiers ») a échoué une fois sous seize tâches parallèles puis passé au rejeu et seul ; sans lien avec ce lot (Hypothèse : instabilité du test).
- 2026-11-27 — PR du lot 9 ouverte : https://github.com/qhuy/ai_context/pull/32 (non fusionnée ; la fusion reste à Huy).

## 2026-11-27 14:18 — DONE

### Evidence
- Accord : Huy, « Oui, clos-la » (relayé par la session de coordination) ; il vaut pour la clôture, son commit, le
  push de la branche et l'ouverture de la PR, jamais pour une fusion.
- Code livré : lot 9 fusionné dans `main` (PR https://github.com/qhuy/ai_context/pull/32, commit `c96b9b09`), revue
  croisée Codex au niveau `risky`, verdict `go` (`review/2026-11-27-83fa88a5.md`).
- Build : sans objet (modèle shell, aucune étape de build).
- Tests : `bash tests/run-unit-tests.sh` ✅ (114 passed, 0 failed).
- Revue du delta : `review/2026-11-27-f9e94ada.md` (codex, go avec réserves). La preuve est celle rendue par la revue ;
  seuls les chemins absolus du dossier de travail y ont été retirés des liens.
- Non-régression : ok (`bash .ai/scripts/check-baseline-regression.sh --reuse`, suite-verte).
- Structure : contrôles des phases 1 à 3 de `quality-gate.md` ✅, `check-feature-docs --strict` ✅.

### Points ouverts, laissés à Huy (recopiés de « À vérifier avant merge » de la PR du lot 9)
- [ ] Mineur N1 de la revue Codex (ronde 1) : la section « Validation » de la fiche, scénario « preuve exportée dont `delta:` diffère de l'empreinte de la ronde livrée », cite encore `check-review-evidence.sh --require-delta` ; le contrôle qui compare la ronde, la preuve et le delta est désormais `aic.sh dev check-lot <fichier-de-lot> --proof=<preuve>` (procédures et contrat de ronde déjà à jour). À aligner dans une prochaine modification de la fiche.
- [ ] `test-freshness-shared-policy` (scénario « dossiers ») a échoué une fois sous seize tâches parallèles puis passé au rejeu et seul ; sans lien avec ce lot (Hypothèse : instabilité du test).
- La réserve de la revue de clôture (mineur) est le même point que N1.

### Résumé livré
- Lot 9 « Livraison par gravité » : un lot est livré quand aucun constat bloquant ni majeur ne reste dans toutes les
  revues exigées ; seuls les mineurs sont listés avant fusion.
- Non-convergence comptée sur les bloquants et les majeurs ; un lot non abouti reste la décision de l'opérateur.
- `aic.sh dev round --review=…`, clé `required_reviews`, contrôle `aic.sh dev check-lot --proof=<preuve>`.

### Commit suggéré
docs(workflow): clore de nouveau la fiche aic-dev-chantier-autonome (lot 9)

## 2026-12-10 — compte rendu de chantier deux fois plus rapide (sans changement de comportement)

- Déclencheur : demande de Huy du 2026-12-09, « les tests en fin de ronde prennent beaucoup de
  temps ». Mesure de la suite complète sur une machine à 4 cœurs : 143 tests, 274 s ;
  `tests/unit/test-dev-report.sh` est le plus long (105 à 114 s, dont 98 s dans 47 appels à
  `aic.sh dev report` et `aic.sh dev finish`).
- Cause prouvée par une trace horodatée de `aic.sh dev report` sur le chantier d'essai de 40 lots
  (18,4 s) : 10,1 s dans la mesure de l'empilement réel de `report_build`. Pour chaque couple de
  lots d'une même fiche, la boucle lançait deux `awk` (relire le périmètre déjà présent sur la
  ligne du lot) et deux `git rev-parse`, soit plus de 6 000 processus pour 40 lots d'une même fiche.
- Correction (`.ai/scripts/dev-batch.sh` et son miroir `template/.ai/scripts/dev-batch.sh.jinja`,
  identiques une fois rendu ; `${#…}` y est protégé par `{% raw %}`, sans quoi Copier y lit un
  début de commentaire, faute relevée par `check-dogfood-drift.sh`) : la branche distante de chaque lot est vérifiée une seule fois, le périmètre et la
  fiche sont lus sur la ligne du lot, et l'ascendance (`git merge-base --is-ancestor`) n'est mesurée
  qu'entre deux lots dont les deux branches existent. Même ordre de parcours, mêmes couples
  « lot=lot de départ » transmis au gabarit du compte rendu.
- Défauts semblables cherchés : aucune autre boucle en couples de lots dans `dev-batch.sh`
  (`base_candidates` et l'ordre de fusion tournent déjà dans un seul `awk`).
- Test (`tests/unit/test-dev-report.sh`) : le contrôle « le compte rendu garde les 40 lots » relit
  le compte rendu déjà produit quelques lignes plus haut au lieu de relancer la même commande sur
  le même dossier.
- Preuves : compte rendu des 40 lots identique avant et après, à la ligne d'horodatage près
  (`diff`) ; `aic.sh dev report` 18,4 s → 9,6 s ; `test-dev-report.sh` 222 contrôles verts, 86 s et
  92 s sur deux essais (105 s avant, lancé seul) ; `test-dev-batch.sh`, `test-dev-unattended.sh`,
  `test-dev-launch.sh` et `test-aic-dev-workflow-contract.sh` verts.
- Reste, non traité (autre périmètre) : 65 s sur les 100 s du test partent dans la vérification de
  chaque fichier de lot à chaque commande (`check_lot_file`, 338 appels) et dans le lecteur commun
  d'en-tête `feature_frontmatter_scalar` de `_lib.sh` (6 364 lectures, deux `awk` chacune), qui
  relève de `core/aic-shell-frontmatter-scalar`.
- Observation : `tests/unit/test-dev-batch.sh` calcule la date du jour une fois (ligne 618) puis
  cherche un dossier daté créé plus tard par `dev plan` ; un passage à minuit pendant le test rend
  un contrôle rouge (constaté une fois le 2026-12-10 à 00 h 00 UTC, vert au rejeu). Non corrigé.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/dev-batch.sh`, `template/.ai/scripts/dev-batch.sh.jinja`, `tests/unit/test-dev-batch.sh`, `tests/unit/test-dev-launch.sh`, `tests/unit/test-dev-report.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-21 — Réouverture ponctuelle : boucles qui écrivent sous Bash 3.2

- Origine : lot « boucles qui écrivent », périmètre workflow, suite de 3b153383 (périmètre core) qui laissait six exceptions nommées dans `dev-batch.sh` et son miroir.
- Réalisé : cinq boucles par fichier, dix avec le miroir (`batch_load`, `cmd_round` et trois boucles de `check_lot_file`), lisent toute leur entrée dans un tableau avant d'écrire, dans `.ai/scripts/dev-batch.sh` et `template/.ai/scripts/dev-batch.sh.jinja` ; garde `tests/unit/test-loop-write-no-child.sh` : quatre exceptions retirées (`batch_load` et `cmd_round`, script et miroir), deux restent (`report_build`, non exposé).
- Scénario Bash 3.2 ajouté à `tests/unit/test-dev-batch.sh` (sorties volumineuses de `check-lot`) ; passage de relais vers `core` pour le test de garde, confirmé par l'utilisateur le 2026-12-21.
- Preuves, sites laissés et limites : rubrique Historique de la fiche (entrée du 2026-12-21).

## 2026-12-21 — Clôture

- Clôture : tests ciblés verts sous Bash 3.2.57 (test-loop-write-no-child, test-dev-batch, test-dev-report, test-dev-launch, test-dev-unattended) ; check-dogfood-drift, check-feature-freshness --staged --strict, check-feature-docs --strict et `git diff --cached --check` passés avant la relecture croisée ; fiche laissée `done`.
- Scénario `check-lot` sous Bash 3.2 dans `tests/unit/test-dev-batch.sh` (600 caractères refusés, 600 types de revue refusés, sortie lue lentement) : rouge 10 fois sur 10 sur le `dev-batch.sh` de 3b153383, vert 10 fois sur 10 sur le code corrigé, environ 3,5 secondes ; `test-dev-batch.sh` complet vert.

## 2026-12-21 — Réouverture ponctuelle : tests instables, premier pas

- Origine : lot « tests instables, premier pas : le refus de lancement dit sa cause », périmètre workflow, pilote du chantier « AI Context plus fiable » ; un refus de `aic.sh dev launch` vu dans une suite complète rouge puis verte ne disait pas pourquoi la copie de la branche d'intégration avait échoué.
- Réalisé : refus complété (contrat : fiche, « Conditions d'activation »), dans `.ai/scripts/aic.sh` et `template/.ai/scripts/aic.sh.jinja` ; étape [9/10] de `tests/unit/test-dev-launch.sh` étendue ; passage de relais vers `core`, confirmé par l'utilisateur le 2026-12-21.
- Preuves, sites laissés et limites : rubrique Historique de la fiche (entrée du 2026-12-21, lot « tests instables, premier pas : le refus de lancement dit sa cause »).

## 2026-12-21 — Clôture

- Clôture : `tests/unit/test-dev-launch.sh` rouge sur le `aic.sh` de 1fcf04f7 (quatre contrôles nouveaux), vert après correction ; garde des noms de l'archive ajoutée après une relecture croisée refusée ; check-dogfood-drift passé ; fiche laissée `done`.

## 2026-12-26 — surface traversée par `core/feature-mesh`

- `yq_v4` passe de `dev-batch.sh` à `_lib.sh` et essaie l'outil : le yq en Python, qui s'annonce aussi en 4.x, était accepté. Refus et codes inchangés. Détail et preuves : journal de `core/feature-mesh`, même date.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- `dev-batch.sh` transmet ses chemins à `yq` sans réécriture.
- tests adaptés à Git Bash, mêmes vérifications ailleurs : `test-dev-batch.sh`, `test-dev-launch.sh`.
