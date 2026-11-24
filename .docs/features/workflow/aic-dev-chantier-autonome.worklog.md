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
