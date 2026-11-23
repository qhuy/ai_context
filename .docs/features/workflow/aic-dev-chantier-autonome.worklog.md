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
