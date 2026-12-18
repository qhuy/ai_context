# Worklog — quality/gate-rapide

## 2026-10-05 — création et livraison (branche `perf/gate-rapide`)

Cadrage : décision 18 de `workflow/dev-autonome-revue-par-debat` (bob-cadrage). Branche empilée sur
`feat/aic-dev-preconditions-et-conventions` (PR #10).

### Livré
- `tests/run-unit-tests.sh` : suite `tests/unit/*.sh` en parallèle (`xargs -P`, un processus par
  test), journal par test, ligne finale `UNIT_TESTS:`, test interrompu compté rouge.
- `quality.full_test_cmd: 'bash tests/run-unit-tests.sh'` (l'ancienne boucle jetait toute sortie :
  le journal de branche de `check-baseline-regression.sh` faisait 0 octet, aucune preuve du nombre
  de tests exécutés pour A6.2 ; il liste maintenant 82 `PASS` et la ligne `UNIT_TESTS:`).
- CI : `ai-context-check` lance le lanceur ; `template-smoke-test` lance la suite avant le smoke
  (avec copier) ; `aic-release.sh` lance la suite avant le smoke.
- `tests/smoke-test.sh` : 42 appels `tests/unit/*.sh` retirés (étapes `[0a/28]` à `[0s4/28]`).
- `tests/unit/test-check-baseline-regression.sh` : cas SIGINT vide réparé (60 s perdues, rien prouvé).
- `tests/unit/test-run-unit-tests.sh` : contrat du lanceur et câblage.

### Audit d'indépendance
- Suite parallèle lancée après un fichier témoin : `find . -newer <témoin> -not -path './.git/*'`
  vide, `git status` inchangé ; trois exécutions successives vertes (73 s chacune, avant réparation
  du test SIGINT). `SERIAL_TESTS` vide.

### Mesures (machine 16 cœurs, deux routines voisines à 100 % d'un cœur chacune ; `date +%s`)
| Étape | Avant | Après |
|---|---|---|
| Contrôles déterministes (phases 1 et 2 de `quality-gate.md`) | 14 à 31 s | 27 à 30 s |
| `check-baseline-regression.sh` (suite complète) | 346 s | 44 s |
| `tests/smoke-test.sh` | 310 s | 60 s |
| Gate complète (les trois, enchaînés) | ~690 s (somme) | 133 s |
| Ronde de correction (un script modifié : déterministes + `--reuse` sans mémoire valide) | ~690 s (gate rejouée) | 70 s |
| `--reuse` sur delta inchangé | — | 0 s |

### Décision : pas de mémoire test par test
- A6.2 (grille v2) exige « la commande complète configurée pour le projet (pas une sélection) ».
- Les tests bash n'ont pas de graphe de dépendances : invalider « quand le script testé ou son test
  change » laisserait passer un changement de `_lib.sh` ou d'un script appelé indirectement.
- `--reuse` (empreinte du delta) reste la seule mémoire ; contrat `BASELINE:` inchangé.

## 2026-10-05 — passe adverse (Codex, `gpt-6-astra`) : verdict `blocked`, quatre constats corrigés
- Homonymes : deux tests de même nom partageaient leur `.rc` (le second vert masquait le premier
  rouge). Refus avant lancement (code 2).
- Résultats anciens : un dossier `--logs` réutilisé pouvait relire un `.rc` vert d'une exécution
  antérieure. Dossier neuf ou vide exigé, sonde d'écriture, code 2 sinon.
- Interruption : `xargs` et les tests survivaient au lanceur. Pièges INT/TERM/HUP, arrêt de l'arbre
  des descendants (`pgrep -P`), ligne `UNIT_TESTS: fail reason=interrompu`, code 130/143/129.
- CI : `tests/run-unit-tests.sh` ajouté aux filtres `paths` de `template-smoke-test.yml`.
- Tests ajoutés dans `test-run-unit-tests.sh` pour les trois premiers.

## 2026-10-05 — seconde passe adverse (Codex, `gpt-6-astra`) : `blocked`, trois constats corrigés
- Descendant sourd à SIGTERM survivant à l'interruption : grâce de 2 s puis SIGKILL ; test ajouté.
- Copie locale de `collect_tree` (règle `.ai/rules/utility-reuse.md`, bloquante) : retirée ;
  arrêt par groupe de processus (`set -m`, `kill -- -<pgid>`), recherche de réutilisation
  consignée dans la fiche (Décisions).
- Audit d'indépendance incomplet : `test-context-relevance.sh` écrit dans le dépôt réel (cas 9
  et 10). Inscrit dans `SERIAL_TESTS` ; méthode d'audit et défaut de restauration du journal
  (antérieur, non corrigé) consignés dans la fiche.

## 2026-10-05 — troisième passe adverse : `go avec réserves`
- Réserve : SIGINT reste sans effet quand le lanceur est lancé en arrière-plan par un shell non
  interactif (SIGINT ignoré à l'entrée, non piégeable par bash). Propriété de bash, pas du
  lanceur ; la limite est écrite dans l'en-tête du script et dans l'invariant de la fiche. TERM
  (celui qu'envoie `check-baseline-regression.sh`) et HUP sont couverts ; TERM est testé.

## 2026-10-05 — quatrième passe adverse : `go avec réserves`
- Journaux des tests rouges tronqués à 20 lignes alors que la CI ne publie pas le dossier des
  journaux (régression de diagnostic par rapport à l'ancienne boucle CI) : journal complet affiché.
  Corrigé après la passe : le delta final diffère du delta relu par cette correction et ce worklog.
- Lanceurs imbriqués (groupes de processus distincts) : réserve acceptée et écrite dans la fiche
  (fenêtre d'environ 3 s pendant `test-run-unit-tests.sh`, tests factices seulement).

## 2026-10-05 — rouges intermittents : cause trouvée pour l'un, isolement complété
- `test-project-overlay.sh` rouge deux fois sur huit exécutions parallèles (sortie silencieuse
  après le rendu Copier). Cause prouvée : il recopie le dépôt pendant qu'un autre test reconstruit
  l'index du dépôt réel ; le temporaire `.ai/.feature-index.json.XXXXXX` fait échouer
  `check-dogfood-drift.sh` dans la copie. Reproduit : `touch .ai/.feature-index.json.ABCDEF` puis
  le test seul rend 1.
- Relevé par test lancé seul (index supprimé avant, `git status --ignored` et `find -newer`
  avant/après) : seuls `test-context-relevance.sh` et `test-matcher-multi-level.sh` écrivent
  dans le dépôt. Les deux sont dans `SERIAL_TESTS`.
- `test-adverse-review.sh` (cas TFVC « écriture du reviewer détectée ») rouge une fois, jamais
  reproduit. Cause non établie.
- Verrou d'index global à l'utilisateur (`/tmp/.ai-context-<uid>-index-lock`, délai 3 s), pris par
  43 tests et par les autres dépôts du poste : isolé par test dans le lanceur
  (`AI_CONTEXT_LOCK_DIR=<journaux>/.locks/<test>`), test ajouté. Pas la cause du rouge ci-dessus.

## 2026-10-05 — cinquième passe adverse (delta final) : `go avec réserves`, réserve levée
- `--logs` relatif : le verrou par test était un chemin relatif, faux dès qu'un test change de
  répertoire (`test-features-search.sh`). Le dossier des journaux est rendu absolu ; test ajouté.
- Trouvé en écrivant ce test : `--logs` et les tests relatifs étaient résolus depuis la racine du
  dépôt (le lanceur y fait `cd`), pas depuis le répertoire de l'appelant ; deux dossiers parasites
  créés à la racine du worktree pendant la vérification, supprimés. Résolus désormais depuis
  l'appelant.

## 2026-10-05 — sixième passe adverse : `blocked`, trois constats corrigés
- `abs_path` (fonction générique de chemin, hors racine canonique) : retirée. Le lanceur ne fait
  plus de `cd` avant d'avoir résolu ses arguments ; résolution par l'idiome
  `$(cd "$(dirname "$t")" && pwd)` en ligne, comme le reste du dépôt.
- Erreurs de lancement en code 2 : `check-baseline-regression.sh` les aurait comparées à la base
  comme un rouge (`preexisting` possible sans aucun test exécuté). Code 126 désormais, lu
  `inconclusive` ; test d'intégration ajouté (`AI_CONTEXT_TEST_JOBS=0`).
- Aide illisible depuis `tests/` (lecture de `$0` après `cd`) : corrigée, testée.

## 2026-10-05 — cinquième passe adverse (delta final) : `go avec réserves`, réserve levée
- `--logs` relatif : le verrou par test était un chemin relatif, faux dès qu'un test change de
  répertoire (`test-features-search.sh`). Le dossier des journaux est rendu absolu ; test ajouté.
- Trouvé en écrivant ce test : `--logs` et les tests relatifs étaient résolus depuis la racine du
  dépôt (le lanceur y fait `cd`), pas depuis le répertoire de l'appelant ; deux dossiers parasites
  créés à la racine du worktree pendant la vérification, supprimés. Résolus désormais depuis
  l'appelant.

## 2026-10-05 — sixième passe adverse : `blocked`, trois constats corrigés
- `abs_path` (fonction générique de chemin, hors racine canonique) : retirée. Le lanceur ne fait
  plus de `cd` avant d'avoir résolu ses arguments ; résolution par l'idiome
  `$(cd "$(dirname "$t")" && pwd)` en ligne, comme le reste du dépôt.
- Erreurs de lancement en code 2 : `check-baseline-regression.sh` les aurait comparées à la base
  comme un rouge (`preexisting` possible sans aucun test exécuté). Code 126 désormais, lu
  `inconclusive` ; test d'intégration ajouté (`AI_CONTEXT_TEST_JOBS=0`).
- Aide illisible depuis `tests/` (lecture de `$0` après `cd`) : corrigée, testée.

## 2026-10-05 — septième passe adverse : `blocked`, constat corrigé
- Échec de démarrage de `xargs` (ex. `-P` refusé) masqué : les tests sans code devenaient des
  rouges ordinaires (code 1), comparables à la base. Désormais : `--jobs` borné à 1..256,
  `xargs` exigé, et un `xargs` en échec sans aucun `.rc` produit rend 126
  (`UNIT_TESTS: fail reason=non-lancee`), diagnostic de `xargs` affiché. Tests ajoutés (faux
  `xargs`, `--jobs` hors plage).

## 2026-10-05 — cinquième passe adverse (delta final) : `go avec réserves`, réserve levée
- `--logs` relatif : le verrou par test était un chemin relatif, faux dès qu'un test change de
  répertoire (`test-features-search.sh`). Le dossier des journaux est rendu absolu ; test ajouté.
- Trouvé en écrivant ce test : `--logs` et les tests relatifs étaient résolus depuis la racine du
  dépôt (le lanceur y fait `cd`), pas depuis le répertoire de l'appelant ; deux dossiers parasites
  créés à la racine du worktree pendant la vérification, supprimés. Résolus désormais depuis
  l'appelant.

## 2026-10-05 — sixième passe adverse : `blocked`, trois constats corrigés
- `abs_path` (fonction générique de chemin, hors racine canonique) : retirée. Le lanceur ne fait
  plus de `cd` avant d'avoir résolu ses arguments ; résolution par l'idiome
  `$(cd "$(dirname "$t")" && pwd)` en ligne, comme le reste du dépôt.
- Erreurs de lancement en code 2 : `check-baseline-regression.sh` les aurait comparées à la base
  comme un rouge (`preexisting` possible sans aucun test exécuté). Code 126 désormais, lu
  `inconclusive` ; test d'intégration ajouté (`AI_CONTEXT_TEST_JOBS=0`).
- Aide illisible depuis `tests/` (lecture de `$0` après `cd`) : corrigée, testée.

## 2026-10-05 — cinquième passe adverse (delta final) : `go avec réserves`, réserve levée
- `--logs` relatif : le verrou par test était un chemin relatif, faux dès qu'un test change de
  répertoire (`test-features-search.sh`). Le dossier des journaux est rendu absolu ; test ajouté.
- Trouvé en écrivant ce test : `--logs` et les tests relatifs étaient résolus depuis la racine du
  dépôt (le lanceur y fait `cd`), pas depuis le répertoire de l'appelant ; deux dossiers parasites
  créés à la racine du worktree pendant la vérification, supprimés. Résolus désormais depuis
  l'appelant.

## 2026-10-05 — sixième passe adverse : `blocked`, trois constats corrigés
- `abs_path` (fonction générique de chemin, hors racine canonique) : retirée. Le lanceur ne fait
  plus de `cd` avant d'avoir résolu ses arguments ; résolution par l'idiome
  `$(cd "$(dirname "$t")" && pwd)` en ligne, comme le reste du dépôt.
- Erreurs de lancement en code 2 : `check-baseline-regression.sh` les aurait comparées à la base
  comme un rouge (`preexisting` possible sans aucun test exécuté). Code 126 désormais, lu
  `inconclusive` ; test d'intégration ajouté (`AI_CONTEXT_TEST_JOBS=0`).
- Aide illisible depuis `tests/` (lecture de `$0` après `cd`) : corrigée, testée.

## 2026-10-05 — septième passe adverse : `blocked`, constat corrigé
- Échec de démarrage de `xargs` (ex. `-P` refusé) masqué : les tests sans code devenaient des
  rouges ordinaires (code 1), comparables à la base. Désormais : `--jobs` borné à 1..256,
  `xargs` exigé, et un `xargs` en échec sans aucun `.rc` produit rend 126
  (`UNIT_TESTS: fail reason=non-lancee`), diagnostic de `xargs` affiché. Tests ajoutés (faux
  `xargs`, `--jobs` hors plage).

## 2026-10-05 — mesure finale (code final)
| Étape | Avant | Après |
|---|---|---|
| Contrôles déterministes | 14 à 31 s | 32 s |
| `check-baseline-regression.sh` (suite, 82 tests) | 346 s | 47 s |
| `tests/smoke-test.sh` | 310 s | 61 s |
| Gate complète | ~690 s | 140 s |
| Ronde de correction (script modifié) | ~690 s | 75 s |
| `--reuse` sur delta inchangé | — | 0 s |
Les tableaux intermédiaires datent d'avant les corrections des passes adverses et l'isolement
des tests sériels. Machine chargée (charge moyenne 6 à 9, deux routines voisines).

## 2026-10-05 — mesure finale (code final)
| Étape | Avant | Après |
|---|---|---|
| Contrôles déterministes | 14 à 31 s | 31 s |
| `check-baseline-regression.sh` (suite, 82 tests) | 346 s | 48 s |
| `tests/smoke-test.sh` | 310 s | 62 s |
| Gate complète | ~690 s | 141 s |
| Ronde de correction (script modifié) | ~690 s | 75 s |
| `--reuse` sur delta inchangé | — | 0 s |
Les tableaux intermédiaires datent d'avant les corrections des passes adverses et l'isolement
des tests sériels. Machine chargée (charge moyenne 5 à 9, deux routines voisines).

## 2026-10-05 — mesure finale (code final)
| Étape | Avant | Après |
|---|---|---|
| Contrôles déterministes | 14 à 31 s | 31 s |
| `check-baseline-regression.sh` (suite, 82 tests) | 346 s | 46 s |
| `tests/smoke-test.sh` | 310 s | 61 s |
| Gate complète | ~690 s | 138 s |
| Ronde de correction (script modifié) | ~690 s | 74 s |
| `--reuse` sur delta inchangé | — | 0 s |
Les tableaux intermédiaires datent d'avant les corrections des passes adverses et l'isolement
des tests sériels. Machine chargée (charge moyenne 5 à 9, deux routines voisines).

## 2026-10-05 — huitième passe adverse : `go avec réserves`, réserve levée après la passe
- Un test seul qui tue son lanceur faisait échouer `xargs` sans `.rc` : déclaré « non lancé »
  (126) au lieu d'un rouge (1). Le critère de non-démarrage est désormais l'absence de tout
  journal (créé avant l'exécution du test) ; test ajouté (`killed.sh` seul : code 1, `rc=absent`).
- Correction appliquée après la passe : le delta final diffère du delta relu
  (`sha256:06975bb6…`) par cette correction, son test et ces lignes de fiche et de worklog.

## 2026-12-07 — test rendu robuste

- 2026-12-07 : test `tests/unit/test-run-unit-tests.sh` rendu robuste ; un processus zombie répondait encore à kill -0 quand le PID 1 ne récolte pas ses enfants. Aucun changement de comportement du produit.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/run-unit-tests.sh`, `tests/unit/test-run-unit-tests.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
