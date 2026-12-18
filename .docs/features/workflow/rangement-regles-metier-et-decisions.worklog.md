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

## 2026-12-18 — inventaire des lectures du contrôle, puis correction (quatrième passe)
- Contexte : la troisième revue a bloqué (P4 une lecture encore imbriquée dans une substitution qui masque son code ; N2 le commit juge l'index même quand les fiches ne sont pas suivies par git ; N3 le hub du dépôt courant est lu sur le disque au commit). Décision de Huy : corriger encore au commit. Avant de corriger, inventaire de toutes les lectures du contrôle (`knowledge.sh check-links --declaration`, `stop-doc-gate.sh`, `check-commit-features.sh`). Règle : toute case « disque au commit pour du contenu versionné », « échec non propagé » ou « sans test » est un défaut.
- Légende des colonnes : Commit-s = commit git, fiches suivies par git ; Commit-n = commit git, fiches non suivies (`features.vcs_tracked: false`, empreintes) ; Tour-git = fin de tour sous git ; Tour-autre = fin de tour sous TFVC ou hors gestion de version ; Clôture = appel explicite de `feature-done`. « Échec » = ce qui arrive si la lecture échoue après correction (11 = contrôle impossible, le commit et la fin de tour s'arrêtent).

| # | Lecture | Commit-s | Commit-n | Tour-git | Tour-autre | Clôture | Échec | Test |
|---|---|---|---|---|---|---|---|---|
| 1 | Fichiers modifiés | index (`git diff --cached`) | disque + baseline | `git diff` / état de l'arbre | TFVC : `tf` ; hors VCS : baseline seule (avant : échec 11 à tort) | sans objet (ids explicites) | 11 | principe 2 (git), `nv` (hors VCS) |
| 2 | Fichiers créés | index (`--diff-filter=A`) | disque + baseline | `git status` | TFVC : marqueur seul (limite) ; hors VCS : baseline | sans objet | 11 | principe 2, N2, `nv` |
| 3 | Baseline des empreintes (ajoutés, modifiés) | sans objet | lue sur le disque, lecture de chaque liste isolée (avant : imbriquée dans `printf`, code masqué) ; absente = état connu, rien à comparer | sans objet | idem | sans objet | 11 si le fichier est illisible (avant : prise pour « tout est neuf ») | baseline illisible |
| 4 | En-tête de la fiche (type, statut, liens, `knowledge_none`) | index (copie `git show`) | disque | disque | disque | disque | 11 | critères 1 à 4, principe 1 |
| 5 | Index des fiches (identifiants, chemins) | construit sur les copies de l'index | disque | disque | disque | disque | 11 ; fiche du changement absente de l'index (en-tête illisible) = 11 (avant : ignorée) | fiche illisible |
| 6 | Existence d'une fiche locale citée | index (`git ls-files --cached`) | disque | disque | disque | disque | 11 | revue 1 (lot indexé) |
| 7 | Existence d'une référence dans un dépôt voisin | disque du voisin (limite assumée : le voisin est un autre dépôt, propre au poste) | idem | idem | idem | idem | voisin illisible = information, pas un refus (voulu, testé) | proposition vers un dépôt déclaré |
| 8 | Règle du hub du dépôt courant | index (copie des seules règles citées) si le hub est versionné ; disque sinon (avant : toujours le disque) | disque | disque | disque | disque | 11 | hub : règle sur le disque seulement, règle indexée retirée du disque |
| 9 | Règle d'un hub extérieur (`AI_CONTEXT_KNOWLEDGE_HUB`) | disque (limite assumée : hors dépôt, rien à indexer) | disque | disque | disque | disque | 11 | hub extérieur |
| 10 | `knowledge.rule_declaration` | index si le fichier est suivi, disque sinon (avant : disque) | disque | disque | disque | disque | 11 | config : dispense seulement sur le disque / indexée |
| 11 | `knowledge.reference_repos` | idem 10 | disque | disque | disque | disque | 11 (avant : liste vide, donc refus à tort ou acceptation à tort) | liste mal formée |
| 12 | Clé `neighbor_repos` refusée dans la configuration versionnée | idem 10 | disque | disque | disque | disque | 11 | principe 2 (configuration) |
| 13 | `features.vcs_tracked`, dossier des fiches, gestion de version | disque, à l'entrée du processus (limite assumée : ces valeurs décident de la source de lecture elles-mêmes) | disque | disque | disque | disque | ignorée = défaut historique | N2 |
| 14 | Voisins (`.ai/neighbors.local`, `AI_CONTEXT_NEIGHBOR_REPOS`) | disque (fichier local au poste par construction) | idem | idem | idem | idem | voisin non résolu = information | proposition vers un dépôt déclaré |
| 15 | Exemptions (fusion, cherry-pick, revert, rebase) | `git rev-parse --git-path` | sans objet | sans objet | sans objet | sans objet | chemin illisible = pas d'exemption, le contrôle tourne | exemptions |
| 16 | Candidat au contrôle (le hook décide s'il lance `knowledge.sh`) | `git diff --cached` ; échec = candidat | fiches non suivies = candidat | `git status` ; échec = candidat | toujours candidat (avant : `collect_uncommitted_paths` avalait ses erreurs) | sans objet | lancé | principe 2, N2 |

- Résultat : 16 lectures, 80 cases fiche × moment (16 × 5), toutes remplies. Défauts trouvés au-delà des trois constats de la revue (P4, N2, N3) : huit. (a) deux boucles `done < <(jq …)` masquaient l'échec de `jq` (liste des fiches du contrôle, liste des fiches locales citées) ; (b) `jq -e` servait de booléen (l'erreur se confondait avec « faux ») dans la sélection des fiches à évaluer et dans les tests d'appartenance ; (c) `reference_repos_json` échouait sans être propagé (`|| known_json='[]'`) ; (d) sans gestion de version, la lecture des fichiers du changement échouait toujours (11 à tort) ; (e) une baseline illisible valait « tout est neuf » ; (f) une fiche du changement que l'index ne sait pas lire était ignorée ; (g) en dehors de git, la détection de candidat de la fin de tour avalait ses erreurs ; (h) au commit, la configuration (`rule_declaration`, `reference_repos`, `neighbor_repos`) venait du disque alors qu'elle est versionnée.
- Limites assumées et écrites : le hub extérieur au dépôt, les dépôts voisins et le fichier de voisins du poste sont lus sur le disque ; `features.vcs_tracked` est lu sur le disque ; le hub du dépôt courant dont aucun fichier n'est suivi par git est lu sur le disque (un hub entièrement retiré de l'index mais présent sur le disque n'est pas détecté) ; l'état « créé » sous TFVC se limite au marqueur de baseline ; la fin de tour ne s'exécute pas du tout sans gestion de version (`stop-doc-gate.sh` sort quand le fournisseur est `none`), le contrôle reste alors porté par la clôture explicite.
- Corrections : `knowledge.sh` (chaque lecture isolée et son code vérifié avant assemblage ; commit des fiches non suivies jugé sur les fichiers de travail avec les baselines ; configuration et hub du dépôt courant lus dans l'index ; fournisseur `none` géré ; baseline et fiche illisibles = 11) ; `stop-doc-gate.sh` (hors git, candidat systématique).
- Tests ajoutés dans `tests/unit/test-rule-declaration.sh`, un cas par défaut ; rouges sur `4bfe9cb2` : N2 (vrai hook de commit, fiche neuve ignorée), baseline illisible, hors gestion de version, `reference_repos` mal formée, fiche illisible, configuration indexée contre disque, hub indexé contre disque (deux sens).
- next : revues, mesures, quatrième revue adverse.
