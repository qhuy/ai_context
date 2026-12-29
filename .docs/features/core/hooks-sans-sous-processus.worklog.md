# Worklog — core/hooks-sans-sous-processus

> Journal append-only. Ne jamais réécrire l'historique ; ajouter en bas.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/_vcs.sh`, `.ai/scripts/auto-worklog-flush.sh`, `.ai/scripts/build-feature-index.sh`, `.ai/scripts/features-for-path.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-20 — traversée par le lot « tests intermittents »

- `build-feature-index.sh` (et son miroir) lit toute la liste des fiches avant de l'écrire vers `sort` : sous Bash 3.2, l'écrivain qui avait un enfant en cours de fin voyait son écriture refusée (« Interrupted system call »). Un sous-processus de moins par construction ; les hooks ne sont pas touchés. Preuve et mesures : ligne du 2026-12-20 dans `core/feature-index-cache`.
- `find_feature_docs` (`_lib.sh`) : `find` en amont d'un tube au lieu d'une substitution de processus, même nombre de processus ; aucune fiche perdue sous charge. Durée mesurée 16,6 → 17,4 ms par appel.

## 2026-12-20 — traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC

- `_vcs.sh` : `_vcs_tf_status_output` relit le relevé déjà obtenu (`AI_CONTEXT_TFVC_STATUS_FILE`) et le journal de la barrière est retiré des changements en attente ; aucun sous-processus ajouté aux chemins des hooks rapides.

## 2026-12-20 — boucles qui écrivent pendant que leur enfant se termine (core/feature-index-cache)

- `vcs_pending_paths` (`_vcs.sh` et la copie de secours de `_lib.sh`), `features_matching_shared_path`, `docs_changed_since_baseline`, `feature_index_paths_match` et `neighbor_checkouts` lisent d'abord toute leur entrée, puis écrivent : sous Bash 3.2, plus aucune ligne perdue (« Interrupted system call »). Sortie identique octet pour octet.
- Programmes externes lancés par appel, comptés par des cales sur le même jeu d'essai, avant → après : `vcs_pending_paths` 11 → 11, `features_matching_shared_path` 3 → 3, `docs_changed_since_baseline` 1640 → 1640, `feature_index_paths_match` 4 → 4, `neighbor_checkouts` 2 → 2. Les sous-shells ne sont pas comptés : `feature_index_paths_match` en crée un de moins par construction (plus d'écriture dans la boucle), les autres autant qu'avant.
- Preuves, sites et test de garde : entrée du 2026-12-20 dans `core/feature-index-cache`.

## 2026-12-26 — module_installed

- `_vcs.sh` reçoit `module_installed` (`core/noyau-et-modules`), en Bash pur, sans sous-processus. Aucun hook ne change de coût.

## 2026-12-26 — ordre des essais de `tf status`

- `_vcs.sh` essaie d'abord les options à tiret (`core/vcs-provider-abstraction`). Un seul appel quand il réussit, comme avant.

## 2026-12-27 — grand maillage et lecture de `tf status`

- Constat : essai de mise à jour d'un projet TFVC de 745 fiches vers la 3.0.2, dans une copie jetable. Rappel des fiches 3,8 à 10 s (limite 3 s), lecture de 788 changements TFVC en 26 s.
- `_lib.sh` : tri préalable des motifs dans le `jq` de `features_matching_path`, `features_matching_path_ranked` et `features_matching_shared_path`.
- `features-for-path.sh` : table limitée aux fiches retenues et à leurs dépendances ; parité des blocs de code comptée ligne par ligne ; `tr` pour les fins de ligne Windows avant Bash 4.1.
- `_vcs.sh` : fonctions de chemin `_to` sans sous-processus ; plus de repli sur le relevé bref (`core/vcs-provider-abstraction`).
- Mesures après : rappel 0,3 à 0,8 s, relevé TFVC 1 s. Sorties identiques à celles d'avant sous Bash 3.2 et 5.3. Rien n'est mesuré sous Windows.
- Le plafond de programmes lancés du cas 5 (60 sous Bash 3.2) a été dépassé une fois sur un poste chargé, avec l'ancien code (62) comme avec le nouveau (65) ; il passe au calme. Cause non cherchée.
- Relecture Codex (2026-12-27, bloquante) : le test créait son dossier temporaire par `cd "$(mktemp …)"` ; si `mktemp` échoue, Bash 3.2 reste dans le dépôt et le nettoyage l'effacerait. Défaut antérieur, corrigé ; aucune autre occurrence dans le dépôt. Cas des fins de ligne Windows ajouté au test.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- test adapté à Git Bash, mêmes vérifications ailleurs : `test-hooks-sans-sous-processus.sh`.

## 2026-12-28 — réponse avant le journal

- Constat : test « grand maillage » rouge sous Windows sur GitHub, 6 fois sur 11, avec le même code du hook. Un même contenu a donné un vert puis un rouge.
- `features-for-path.sh` (et modèle) : le journal de pertinence part en arrière-plan après la réponse, aussi quand aucune fiche ne couvre le fichier.
- Tests : réponse rendue pendant que le journal attend (rouge sur l'ancien script) ; durée en millisecondes dès Bash 5 ; les tests qui lisent le journal attendent sa fin ; journal coupé dans les tests `session-dedup` et `hook-output-cap`, dont il croiserait le nettoyage.
- Joué sur macOS : 7 tests concernés, dont celui du hook sous Bash 3.2 et 5.3. Non joué : Windows, Linux, suite complète.

## 2026-12-29 — réserves de la relecture

- Relecture par un second Claude en contexte neuf (Codex refusait le modèle demandé) : accord avec deux réserves mineures.
- Survie du journal dans l'outil réel : essai fait avec Claude Code dans un dépôt jetable, une ligne `inject` pour chacun des deux fichiers modifiés.
- Date de l'index lue après la réponse : limite écrite dans le commentaire voisin, comportement inchangé.
- Relecture par Codex (`gpt-6-astra`) : accord avec une réserve, preuve `review/2026-12-29-d904ef62.md`. Un journal écrit après le bilan de fin de tour est compté au tour suivant : la fiche passe pour rappelée sans avoir servi. Rejoué et confirmé avec `context-relevance-log.sh`.
- Portée mesurée : le classement ne pénalise une fiche qu'après trois cas de ce type sans un seul usage bien noté sur les 50 derniers bilans. Sur les journaux locaux (macOS), 10 tours sur 315 finissent moins de 3 s après le dernier rappel. Limite non corrigée ici ; piste : transmettre au journal l'heure de la réponse.

## 2026-12-29 — premier passage Windows de la demande 118

- Cas « grand maillage » vert. Rouge ailleurs : `test-features-for-path-session-dedup.sh` réussit toutes ses vérifications, puis `rm` échoue (« Device or resource busy »).
- Cause : `AI_CONTEXT_RELEVANCE_DISABLED=1` n'était lu que par `context-relevance-log.sh` ; le rappel lançait quand même son travail en arrière-plan, depuis le dossier du test. Rejoué sur macOS : le script du journal est bien appelé alors qu'il est coupé. Le lien avec le refus de Windows est déduit, à confirmer au prochain passage.
- Correction : journal coupé, rien ne part après la réponse. Nouveau contrôle dans `test-hooks-sans-sous-processus.sh`, rouge avant la correction.
- Cas semblables cherchés dans les tests qui jouent le rappel : les autres attendent la fin du journal, ou jouent encore plusieurs secondes d'étapes avant leur nettoyage (`test-hook-index-bounded-refresh.sh`).
- Relecture par Codex (`gpt-6-astra`) : accord sans défaut trouvé, preuve `review/2026-12-29-c311a235.md`.

## 2026-12-29 — contrôles de livraison sous Git Bash

- Signalement de BOB V2 (v3.1.0, Windows) : `check-features` environ 1,4 s par fiche, `check-links --gate --copies --reviews --changed` non fini après 9 minutes, `aic.sh ship` arrêté à 20 minutes ; index cassé par des appels à des fonctions disparues.
- L'index cassé ne vient pas du modèle : la mise à jour de BOB V2 a fusionné le correctif local de `build-feature-index.sh` au lieu de le remplacer. Le script du modèle n'appelle aucune de ces fonctions.
- Cause des lenteurs : une boucle par fiche ou par règle, avec 46 à 112 programmes par tour. `check-feature-docs.sh` (environ 100 par fiche) et `migrate-okf-indexes.sh` (13 par fiche), non signalés, avaient le même défaut.
- `_lib.sh` : `_aic_jobs_to`, `_aic_parallel_lines`, `_aic_parallel_stop`. `knowledge.sh` : `copies_corpus`, `copies_prefilter`, `reference_review_json`. `check-feature-docs.sh` : `feature_doc_facts`. `migrate-okf-indexes.sh` : `read_feature_header`.
- Mesures et preuves : section Validation de la fiche. `aic.sh ship` entier : 77 s sur la copie de BOB V2. 46 tests du périmètre verts ; suite complète non jouée. Rien n'est mesuré sous Windows.

## 2026-12-29 — second passage Windows, puis intégration de main

- Second passage Windows de la demande 118 (commit `f0cdc0d5`) : suite verte, `test-features-for-path-session-dedup` et `test-hooks-sans-sous-processus` compris. Le refus d'effacer le dossier n'est pas revenu ; un seul passage ne prouve pas que la cause déduite était la bonne.
- Suite macOS du même passage annulée faute de machine chez GitHub, aucun test joué.
- Conflits avec `main` (demande 120, contrôles découpés en parts) dans la fiche, ce journal et le changelog : les deux textes gardés. Aucun conflit dans un script ou un test.
- Relecture de toute la demande par Codex (`gpt-6-astra`) après cette intégration : accord avec la même réserve que le premier commit (journal écrit après le bilan de fin de tour), preuve `review/2026-12-29-bd4c80ce.md`. Aucune réserve nouvelle ; limite toujours non corrigée.

## 2026-12-29 — version 3.2.0 préparée

- `AI_CONTEXT_JOBS` ajouté au tableau des variables du README. MIGRATION : les six scripts se remplacent ensemble.
- Mise à jour essayée sur une copie de projet (230 fiches) : aucun conflit, contrôles et index verts.
- Demande 118 (rappel des fiches) intégrée à cette version ; seul ce journal était en conflit, les deux textes sont gardés.
