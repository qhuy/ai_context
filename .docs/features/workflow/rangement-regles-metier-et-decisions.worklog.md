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

## 2026-12-18 — cinquième passe : le commit lit tout le dépôt courant dans le contenu préparé
- Contexte : la quatrième revue a bloqué sur deux constats que j'avais rangés en « limites assumées » : N1 (le réglage `features.vcs_tracked`, qui choisit la source des fiches, était lu sur le disque avant de lire la configuration du commit) et P7 (le hub du dépôt courant n'était lu dans l'index que s'il y restait un fichier suivi). Décision de Huy (via la session de pilotage) : une limite qui contredit la garantie publiée est un défaut. Règle de la passe : au commit sous git, tout ce qui appartient au dépôt courant et sert au verdict est lu dans le contenu préparé pour le commit ; seul ce qui est hors du dépôt courant reste lu sur le disque.
- Relecture du tableau de la passe précédente, case par case, pour chaque « limite assumée » :
  - ligne 13 `features.vcs_tracked` : dépôt courant, corrigée (lue dans la configuration indexée avant le choix de la source ; test du vrai hook dans les deux sens) ;
  - ligne 13 dossier des fiches (`docs_root`) : valeur écrite dans les scripts à la génération du runtime, pas lue dans la configuration du dépôt à l'exécution ; c'est l'outil, il reste ;
  - ligne 13 fournisseur de gestion de version : au commit, c'est git, puisque c'est le hook git qui s'exécute ; ce n'est pas un contenu du dépôt ;
  - ligne 8 hub du dépôt courant sans fichier suivi : dépôt courant, corrigée (toujours l'index, même vide ; testée pour un hub entièrement non préparé, pour la suppression préparée de la dernière règle avec fichier gardé en local, et quand les fiches ne sont pas suivies par Git) ;
  - ligne 8 hub du dépôt courant quand les fiches ne sont pas suivies : corrigée avec la précédente (la configuration et le hub du dépôt courant sont lus dans l'index dès qu'on est au commit, que les fiches soient suivies ou non) ;
  - ligne 10 à 12 configuration non suivie par Git (par exemple dossier `.ai/` ignoré) : aucune version indexée n'existe, elle est lue sur le disque ; c'est écrit dans la garantie ;
  - ligne 9 hub extérieur, ligne 7 et 14 dépôts voisins et fichier de voisins du poste : hors du dépôt courant, ils restent lus sur le disque ;
  - ligne 2 créé sous TFVC (marqueur seul) et fin de tour sans gestion de version : sans index ni commit au sens de git, hors de la garantie du commit.
- Défaut supplémentaire trouvé en relisant le code : `load_repos_json` avalait l'échec de `neighbor_checkouts` et de la lecture de sa propre fiche (substitution de processus, redirection sans contrôle) ; chaque lecture est maintenant isolée et son code vérifié.
- Autre changement : au commit, la détection de candidat du hook lance aussi le contrôle quand la configuration diffère entre le disque et l'index (`git status` sur les deux fichiers de configuration), parce qu'une configuration modifiée peut changer la source des fiches sans qu'aucune fiche ne soit préparée.
- Tests ajoutés (rouges sur `b8923fea`, vérifié) : N1 (fiche fautive dans l'index, correction seulement sur le disque, réglage `false` seulement sur le disque) et N1 inverse (index « non suivies », disque « suivies »), P7 deux cas, hub du dépôt courant quand les fiches ne sont pas suivies.
- next : rejouer les tests, cinquième revue adverse.

## 2026-12-18 — sixième passe : balayage des codes de retour non vérifiés, puis trois constats
- Contexte : la cinquième revue a levé les sept constats précédents et en a ouvert trois : N1 (le comptage des fiches du contrôle, `[[ "$(jq 'length' …)" -gt 0 ]]`, masquait son échec et supprimait le contrôle des liens), N2 (l'ancien champ `knowledge` valait réponse), N3 (un nom qui désigne le dépôt courant faisait lire les fiches citées hors de l'index). Décision de Huy (via la session de pilotage) : corriger puis une sixième revue, dernière passe.
- Balayage systématique du code ajouté ou modifié par le lot (`knowledge.sh`, `_lib.sh`, `stop-doc-gate.sh`, `check-commit-features.sh`, modèle et runtime) : extraction de toute substitution `$(...)` et de tout tube des lignes ajoutées, puis `shellcheck 0.11.0` avec les contrôles optionnels `check-extra-masked-returns` et `check-set-e-suppressed`, filtré sur les lignes du lot.
- Décompte : 8 emplacements dont le code de retour n'était pas vérifié, 5 corrigés, 3 laissés. Corrigés : (1) `created_paths_for_check`, `[[ "$(vcs_provider)" == "git" ]] || return 0` (un échec valait « aucun fichier créé ») ; (2) `mkdir -p "$dir/$(dirname "$p")"` ; (3) `for p in $(jq …)` du contrôle de présence dans l'index (un échec supprimait ce contrôle) ; (4) le comptage N1 ; (5) `resolve_hub_root "$(default_hub_root)"`. S'y ajoute un durcissement hors du texte du lot : la lecture du dossier des fiches avant les fonctions de baseline de la bibliothèque, qui avalent les erreurs de `find`. Laissés avec leur raison (3) : `elif [[ "$(vcs_provider)" == "git" ]]` de `stop-doc-gate.sh` (un échec envoie vers la branche « hors git », qui lance le contrôle) ; les deux tests `[[ -e "$(git rev-parse --git-path …)" ]]` de `check-commit-features.sh` (un échec donne un chemin vide, donc aucune exemption, donc le contrôle tourne). Dans les deux cas l'échec va vers plus de contrôle, jamais vers 0.
- `shellcheck` sur le code du lot rapporte, avant correction, 7 avis SC2312 (valeur de retour masquée) puis, après correction, 4 (les 3 emplacements laissés ci-dessus : un dans `stop-doc-gate.sh`, deux lignes de `check-commit-features.sh`) ; il rapporte aussi 22 avis SC2310 (fonction appelée dans une condition `||` : `set -e` y est désactivé) ; relus un par un : les fonctions concernées (`stage_config`, `stage_fiches`, `created_paths_for_check`, `baseline_paths_for_check`, `declaration_mode`, `reference_repos_json`, `load_repos_json`, `load_authority_index_json`) portent chacune leurs `|| return 1` explicites, ou échouent vers plus de refus ; un seul avis SC2031 (variable modifiée dans un sous-shell) sur un code qui n'est pas celui du lot.
- Corrections : N1, comptage récupéré seul puis comparé, échec = 11 ; N2, seules les relations `applies` et `proposes` valent réponse (le champ `knowledge` reste un lien contrôlé, sa simple retouche reste acceptée), ligne ajoutée à la note de migration ; N3, au commit la lecture dans l'index suit la racine réelle de la cible, que le lien soit court ou qualifié par un nom qui résout vers le dépôt courant.
- Jeu historique : aucune fiche existante ne porte l'ancien champ `knowledge` dans l'en-tête, rien n'est bloqué (sorties inchangées).
- Tests ajoutés, rouges sur `ea14f0d9` (vérifié) : N1 par injection de l'échec précis (11 à la commande, blocage du commit et de la fin de tour), N2 (création et clôture avec `knowledge` seul refusées, retouche acceptée, `knowledge` avec `knowledge_none` accepté, lien historique cassé toujours refusé), N3 (les deux formes passent, les deux sont refusées quand la suppression est préparée).
- next : rejeu des tests, sixième revue adverse (dernière).

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `template/.ai/scripts/_lib.sh.jinja`, `template/.ai/scripts/check-commit-features.sh.jinja`, `template/.ai/scripts/knowledge.sh.jinja`, `tests/unit/test-rule-declaration.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

- 2026-12-20 — surface traversée par `core/aic-surface-canonical` : `quality-gate.md` (miroir compris) lance `aic.sh ship` ; déclaration des règles métier inchangée, toujours portée par `feature-done` seul.

- 2026-12-20 — surface traversée par `core/aic-surface-canonical` (code de retour de `aic.sh ship`) : `quality-gate.md` et son miroir ; déclaration des règles métier inchangée.

- 2026-12-20 — surface traversée par `core/aic-surface-canonical` (contrôles des règles, lot 2) : `check-commit-features.sh` (et miroir) refuse au commit une clé secrète de forme connue dans une ligne ajoutée ; la déclaration des règles métier n'est pas modifiée. `business-knowledge.md` : seule la phrase sur la longueur des champs d'en-tête change.

## 2026-12-20 — surface traversée : mode contre-avis

- Porteur `core/aic-review-adverse-ai` : `_lib.sh` gagne trois fonctions `decision_*`, sans lien avec le contrôle de déclaration des règles métier, inchangé.

- 2026-12-20 (surface traversée, contrôles des règles, lot 2, réserve de la relecture) : une clé secrète qui contient `0000`, `1234` ou `abcd` est refusée ; seuls `xxxx`, `EXAMPLE` et `FAKE` marquent un exemple, comme la documentation le disait déjà. Comportement de cette fiche inchangé.

- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière au commit) : `check-commit-features.sh` appelle la barrière de livraison en dernier ; la déclaration des règles métier n'est pas modifiée.

## 2026-12-26 — état sans-module

- `quality-gate` et `feature-done` acceptent `sans-module` dans un projet sans relectures croisées. Le rangement des règles et décisions ne change pas (`core/noyau-et-modules`).

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- `test-rule-declaration.sh` : la cale de `jq` reconnaît aussi l'appel `jq -b length` et vise le vrai programme.

## 2026-12-27 — surface traversée par `core/noyau-et-modules`

- Les renvois à un fichier de module dépendent du module installé, ou le nomment. Texte inchangé quand tous les modules sont installés, sauf la mention du module dans le schéma des fiches. Aucun changement de comportement.

## 2026-12-27 — essai réel signalé en fin de tour

- `stop-doc-gate.sh`, `_lib.sh` et `quality-gate.md` touchés pour l'essai réel ; le contrôle de déclaration des règles métier ne change pas.

## 2026-12-28 — fiches et règles métier plus courtes

- (porteur `workflow/knowledge-business-rule-links`) « Ranger une fiche » et « Déclarer les règles d'une fiche » déplacées mot pour mot dans `business-knowledge-liens.md`. `feature-done` garde le retrait des décisions numérotées et l'exigence de déclaration ; `feature-update` garde le renvoi de fin de cadrage.
