# Worklog — workflow/rangement-regles-metier-et-decisions

## 2026-12-18 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : workflow
- Intent initial : Déclarer les règles métier d'une fiche de fonction et ranger chaque contenu à sa place
- Validation de la proposition : accord de Huy (« écrire la fiche »), valable pour cette seule fiche de cadrage.

## 2026-12-18 — cadrage rédigé
- Fiche en brouillon, aucun code, script, gabarit ni procédure modifié. Onze décisions de Huy consignées telles quelles ; dix points ouverts listés dans « Risques » (les sept du brief, trois ajoutés : choix du contrôle du lien cassé, fiche ancienne qu'on clôt, fiches d'un dépôt qui outille un autre sujet que le métier).
- Faits relus : lignes citées de `check-features.sh.jinja`, du gabarit, de `feature-new`, `feature-resume`, `reminder`, `features-for-path`, `check-feature-docs`, de trois tests, de `CONTRIBUTING.md` ; mesures de `bob-cadrage` (221 fiches, 6 de plus de 1000 lignes, maximum 3994 ; 64 fiches de ticket sans lien ; 101 décisions numérotées ; en-tête d'environ 22 900 caractères).
- Non relu : mesures de BOB V2 et BOB V3, part de 70 % de décisions numérotées, coût de lecture en jetons, part de 78 % de texte de ticket.
- Écarts avec le brief : la ligne 89 de `knowledge-business-rule-links.md` dit « aucun champ obligatoire », la formule « aucun contrôle n'en exige » est à la ligne 182 ; le commentaire du gabarit est aux lignes 28-29 et non 22-26 ; le lien inexistant n'est bloquant que sous `knowledge.links_strict` (défaut informatif) et le lien mal formé est un avertissement de `check-features` ; `ai_context` compte 116 fiches et non 115.
- next : relecture par Huy, arbitrage des points ouverts.

## 2026-12-18 — développement du lot
- Branche `feat/rangement-regles-metier-et-decisions` (worktree dédié), depuis `origin/main` au commit 278f26bb. Ni étiquette, ni diffusion, ni fusion.
- Décisions de mise en œuvre prises par la session de pilotage, à confirmer par Huy : voir la rubrique du même nom de la fiche. Elles remplacent les points ouverts de l'ancienne rubrique Risques.
- Réalisé : `knowledge check-links --declaration [--created] [--changed] [--staged] [<scope/id>]` ; interrupteur `knowledge.rule_declaration` ; `docs_added_since_baseline` dans `_lib.sh` ; appel depuis la fin de tour (`stop-doc-gate.sh`) et le commit (`check-commit-features.sh`) ; clé `knowledge_none` dans le schéma et le gabarit ; procédures `feature-new`, `feature-update`, `feature-done`, `feature-resume`, `quality-gate`, `document-feature`, `dev-plan`, guide `business-knowledge` (sections « Déclarer les règles d'une fiche » et « Ranger une fiche »), cadrage `aic-frame` ; test `tests/unit/test-rule-declaration.sh`.
- Écart avec le plan : aucune fonction ajoutée à `_vcs.sh` ; la lecture des fichiers ajoutés est dans `knowledge.sh`, limitée à git (TFVC : marqueur du gabarit).
- Correction du cadrage : `knowledge_not_copy` est une liste de liens ; `knowledge_none` est une chaîne.
- next : revue, confirmation par Huy, décision de version.

## 2026-12-18 — revue adverse du lot (codex, verdict blocked, première passe)
- Quatre constats, tous retenus après vérification dans le code : (1) le contrôle de commit lisait la version de travail, pas l'index : une fiche indexée dont la version de travail diffère est maintenant refusée ; (2) la gate exigeait la déclaration sur une simple retouche : elle ne l'exige plus que pour une fiche close ou qu'on clôt ; (3) un lien `knowledge://` vers une règle absente du hub passait : l'existence est contrôlée ; (4) une erreur du contrôle autorisait en silence le commit et la fin de tour : les deux s'arrêtent désormais.
- Reste connu : au commit, une fiche locale citée par un lien mais non indexée n'est pas vue comme absente.
- next : seconde passe de revue sur le correctif, puis relecture par Huy.

## 2026-12-18 — reprise de la conception du verdict (deuxième revue bloquante)
- La deuxième passe de revue a bloqué sur quatre constats d'une même famille : le contrôle rendait un verdict que l'appelant ne pouvait pas croire. Décision de la session de pilotage : repartir du problème de départ, non corriger point par point.
- Nouveau verdict : code de retour seul (0 conforme, 10 non conforme, 11 impossible) ; lectures en échec = 11 ; au commit, fiches du lot et références locales lues dans l'index git ; clôture demandée seulement par l'appel explicite de `feature-done` (la gate et `aic-ship` ne la portent plus).
- Tests ajoutés, un cas par principe, chacun rouge sur `d678b2d9` (lien contenant le marqueur de succès, échecs simulés de `git status` et `git diff`, fiche conforme dans l'index et non sur le disque et l'inverse, référence sur le disque absente de l'index, retouche d'une fiche close) ; exemptions fusion, cherry-pick, revert et rebase testées une à une.
- next : troisième revue sur le delta complet, mesures des trois tests instables.
