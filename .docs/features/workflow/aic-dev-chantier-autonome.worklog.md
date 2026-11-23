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
