# Worklog — workflow/aic-autopilote

## 2026-12-11 — création et report
- Feature créée via `.ai/workflows/feature-new.md`, après cadrage (`aic-frame`).
- Scope : workflow
- Intent initial : porter dans le gabarit le skill de pilotage automatique écrit et éprouvé dans un projet consommateur.
- Demande de l'humain : « Ok cadres le report sur ai_context et fais le ».
- Livré : huit fichiers de règles sous `template/.ai/workflows/autopilote/`, les points d'entrée `aic-autopilote` pour Claude et Codex, leur rendu dans ce dépôt (`dogfood-update.sh --apply`), les mentions dans `README.md`, `README_AI_CONTEXT`, `docs/getting-started.md`, `copier.yml`, et l'ajout à la liste du smoke-test.
- Adaptations au report : chemins `.ai/project/skills/autopilote/` → `.ai/workflows/autopilote/` ; nom `autopilote` → `aic-autopilote` ; la liste des hypothèses passe de la fiche du projet à `delegation.md`, § 1.
- Leçons de la première mission réelle (2026-12-10) inscrites dans le texte : phrase d'accord unique prête à copier ; l'orchestrateur ne ratifie jamais sa propre lecture ; revue de cap dès qu'un amendement élargit le mandat ; cinq débats en taille S ; PR en brouillon dans l'ordre de mission initial ; heure lue sur l'horloge ; réveil possiblement en retard ; outil d'une mauvaise version au préflight ; preuve de revue avec ses deux bornes.
- Écart assumé : règle B0 de `.ai/guardrails.md` (fiche à clôturer en même temps), laissé à l'humain.
- Relecture adverse (non croisée, Codex absent de la machine) : go avec réserves, cinq constats (`review/2026-12-11-3f10f036.md`).
- Corrigé après relecture : aucun agent ne pose plus la variable `AI_CONTEXT_DEV_UNATTENDED` ; seul l'humain allume l'option de chantier autonome, et les mots sans la variable n'ouvrent pas le développement (`garde-fous.md` § 3, `entree.md`, `phases.md`, `modeles.md`, `delegation.md` § 1 ; décision 3 de la fiche). Contrat des points d'entrée rectifié. Nom et domaine du projet d'origine retirés de la fiche et de ce journal.
- Laissé à l'humain : règle B0 (fiche à clôturer ou dérogation) ; accord donné avant le cadrage, qui touche un invariant de la fiche close `workflow/aic-dev-chantier-autonome`.
- Dans la preuve `review/2026-12-11-3f10f036.md`, constat 5, le nom du projet d'origine et son domaine sont remplacés par « […] » : ce dépôt est public, et le constat demandait justement de ne pas les y écrire. Verdict et constats inchangés.
- Essai à blanc par un agent neuf, en lecture seule, sur le texte corrigé : jouable ; un constat majeur et cinq mineurs corrigés (l'annonce dit laquelle des trois conditions du développement manque ; le mode à-blanc rend l'annonce ; l'interdit de poser la variable figure aussi au § 2 de `garde-fous.md`, que lisent les exécutants ; la phrase d'accord ne réunit que les accords que la portée du préflight demande).
- Relecture de vérification (non croisée) : go avec réserves (`review/2026-12-11-d7252a2f.md`). Corrigé : la pose puis le retrait de la variable par l'humain sont décrits (`garde-fous.md` § 3, bilan de `modeles.md`, mise en service de la fiche, `MIGRATION.md`). Compte rendu de l'essai à blanc déposé dans le dossier de la fiche.
- Troisième relecture (non croisée) : go avec réserves (`review/2026-12-11-300679bb.md`). Deux mineurs corrigés. Famille récurrente signalée autour de l'option de chantier autonome : retouches arrêtées, décision renvoyée à l'humain (`.ai/agent/posture.md`, seuil de recul).

## 2026-12-11 — développement seulement sur un cadrage fusionné par l'humain
- Question posée à l'humain après le report : garder l'accord avant le cadrage, ou ne développer qu'après sa fusion du cadrage (recommandé). Réponse : « Go autopilot », lue comme l'accord sur la recommandation ; l'autre option, qui assouplit un invariant validé, aurait demandé ses mots exprès.
- Texte aligné : quatrième condition du développement (« Cadrage validé par l'humain », contrôlée par `git diff --quiet origin/<branche par défaut> HEAD -- <fiche>`), arrêt au cadrage dès que la mission crée ou modifie une fiche, deux ordres de gestes au bilan (mission qui a cadré, mission qui a développé).
- Fichiers : `entree.md`, `phases.md`, `garde-fous.md`, `modeles.md`, les deux `SKILL.md`, dans le gabarit puis dans le dépôt ; fiche (décision 1, résumé, comportement attendu, mise en service) ; `CHANGELOG.md`, `MIGRATION.md`, `PROJECT_STATE.md`, `docs/getting-started.md`. `README.md` et `README_AI_CONTEXT` ne changent pas : leur ligne (« confier une mission entière, sans arbitrage en cours de route ») reste exacte.
- Non éprouvé : une mission de développement lancée sur un cadrage fusionné.
- Relecture adverse (non croisée) : la contradiction avec l'option de chantier autonome est levée ; reste la règle B0, à l'humain. Deux écarts mineurs des notes de suivi corrigés (liste des fichiers de cette entrée, phrase d'introduction des décisions).
- Preuves de relecture de cette entrée : `review/2026-12-11-30be8e9e.md` (contradiction levée, deux mineurs) puis `review/2026-12-11-0805ea52.md` (go avec réserves sur la version déposée).
- Réserve connue, laissée telle quelle pour ne pas périmer la preuve : la quatrième condition du développement (« Cadrage validé par l'humain ») n'a été ni rejouée à blanc par un agent neuf, ni éprouvée en mission. À inscrire parmi les hypothèses de la fiche et de `delegation.md`, § 1, à la prochaine modification du skill.

## 2026-12-11 — règle B0 respectée
- Question posée à l'humain : quelle fiche clôturer en contrepartie de la création de celle-ci ; `workflow/feature-id-naming-guard` recommandée, la plus ancienne en phase de revue. Réponse : « go ».
- Fiche `workflow/feature-id-naming-guard` clôturée après vérification (clauses en place, comportement constaté par un essai). Décision 11 réécrite ; la ligne « Non vérifié » de la fiche porte désormais la quatrième condition du développement.
- Non-régression : `BASELINE: ok reason=suite-verte` (143 tests unitaires, yq v4.44.3).
