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

## 2026-12-10 — tests longs en tête de file, signaux des tests lents et des restes Docker

- Origine : lot 2 du cadrage `.docs/frames/2026-12-10-allegement-suite-complete.md` (option « cause d'abord », changement de périmètre de `core` vers `quality` confirmé par le mainteneur). Le lot 1 (`core/starter-api-contract`, commit `074302be`) avait ramené la suite de 1 573 s à 623, 639 et 605 s ; elle restait bornée par `test-starter-engine.sh` (500 à 534 s), parti environ 100 s après le début parce que la file suivait l'ordre alphabétique.
- `tests/run-unit-tests.sh` : liste `LONG_TESTS` (les quatorze tests de plus de 100 s en moyenne sur les trois suites du lot 1, du plus long au moins long) placée en tête de la file des tests parallèles ; signal `SLOW <nom> <durée>s (seuil <s>s)` pour tout test plus long que `AI_CONTEXT_TEST_SLOW_SECONDS` (défaut 300, valeur non entière : 126) ; signal `DOCKER_LEFTOVERS` qui compte et nomme les conteneurs, réseaux et volumes apparus pendant la suite et encore présents à la fin (suite complète seulement, `AI_CONTEXT_TEST_DOCKER_CHECK=1|0` pour forcer ou couper). Les deux signaux s'affichent avant la ligne finale, aussi avec `--quiet`, et ne changent pas le code de sortie. La ligne finale reste la dernière (`aic-release.sh` la lit par `tail -n 1`).
- `tests/unit/test-run-unit-tests.sh` : 23 vérifications ajoutées (ordre de départ avec une seule tâche, validité de `LONG_TESTS`, test lent, seuil invalide, restes Docker avec un faux `docker`, aide complète). Vert.
- Mesure, trois suites complètes d'affilée (`bash tests/run-unit-tests.sh --quiet`, 16 tâches, poste du mainteneur avec d'autres sessions actives) : 143 tests verts en 548 s, 555 s et 593 s. Le critère du cadrage (trois suites vertes sous dix minutes) est tenu, la dernière à 7 s du seuil. Le gain est de 12 à 84 s et non de 100 s : partis ensemble, les tests longs se disputent le processeur et Docker, et `test-starter-engine.sh` dure 545 à 590 s au lieu de 500 à 534 s. La suite finit trois secondes après lui : aller plus bas demande de travailler sur ce test (option 3 du cadrage, non décidée).
- Signal `SLOW` observé à chaque suite : `test-starter-engine` (545 à 590 s), `test-starter-dotnet-api` (419 à 435 s), `test-starter-api-contract` (413 à 417 s), `test-tech-stack-presets` (399 à 417 s), `test-dogfood-drift-extra` (322 à 333 s).
- Signal `DOCKER_LEFTOVERS` observé trois fois sur trois, à tort : un ou deux conteneurs `testcontainers` (SQL Server) d'un autre projet du poste ; aucun fichier de `tests/` ni de `template/` ne mentionne `mssql` ou `testcontainers`. Le signal comparait des identifiants ; il compare et affiche désormais des noms, pour qu'un conteneur étranger se distingue d'un projet rendu par un test (`proj-…`). Essai réel : un volume créé par un test factice est signalé par son nom.
- Suite de contrôle sur la version finale (après le passage aux noms) : 143 tests verts. Sa durée (3 955 s) n'est pas une mesure : le poste a été mis en veille de 18:05:25 à 18:58:21 (`pmset -g log` : « Clamshell Sleep »), ce que les quatre tests encore en cours montrent (fin entre 18:58 et 19:04). Le signal `SLOW` l'a d'ailleurs rendu visible aussitôt.
- Écarté : mémoriser les durées d'une exécution à l'autre pour ordonner la file (état caché, dépend du poste ; refus déjà inscrit § Décisions) ; rendre un des deux signaux bloquant (une durée dépend du poste, un objet Docker peut venir d'une autre session).

## 2026-12-15 — relecture croisée du lot 2 : signaux relayés, objectif de durée remis à jour

- Relecture croisée Codex (`quality/gate-rapide/review/2026-12-15-946eb1f9.md`, niveau risky) : `blocked`, trois constats, tous vérifiés contre le code et retenus.
- Constat 1 (bloquant) : `check-baseline-regression.sh` et `aic-release.sh` rangent la sortie de la suite dans un journal et n'affichent qu'un verdict quand elle est verte ; les signaux `SLOW` et `DOCKER_LEFTOVERS` y étaient invisibles. Les deux recopient maintenant ces lignes après leur verdict (première ligne et code de retour inchangés). Autres appelants cherchés (`rg 'run-unit-tests\.sh|full_test_cmd' .ai/scripts .github`) : les deux workflows d'intégration continue appellent le lanceur directement, `aic.sh` ne lit que le motif `skipped`. `--reuse` ne rejoue pas les signaux, c'est écrit dans l'en-tête du script.
- Changement de périmètre annoncé : `aic-release.sh` appartient à `workflow/aic-release` (fiche `done`, ligne ajoutée à son historique) et `check-baseline-regression.sh` à `quality/review-evidence-gate` (entrée au journal). Arbitrage : le mainteneur a lancé le pilote automatique le 2026-12-15 (« terminer tous les points en cours ») ; le relais est une ligne par script, exigée par la relecture pour que le lot tienne sa promesse.
- Tests : `test-check-baseline-regression.sh` (5 vérifications ajoutées : verdict inchangé, deux lignes recopiées, reste du journal non recopié, rien avec `--reuse`) et `test-aic-release-tmp.sh` (cas « suite verte avec signaux ») verts ; `check-dogfood-drift.sh` vert (gabarit du script recopié à l'identique).
- Constat 2 (majeur) : la description et l'objectif de la fiche promettaient encore « moins de deux minutes ». L'objectif distingue maintenant l'objectif d'origine, la cible du cadrage (dix minutes) et la mesure du 2026-12-10.
- Constat 3 (mineur) : ligne vide en trop en fin de ce journal, retirée (`git diff --cached --check`).

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/run-unit-tests.sh`, `tests/unit/test-run-unit-tests.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-19 — spec / lot 3 cadré : mémoire des tests longs déjà validés

- Demande du mainteneur du 2026-12-18 : ne plus rejouer les tests longs déjà verts sur le même contenu. Cadrage et mesures faits en session, sans code ; § Lot 3 ajouté à la fiche. Le lot 2 est publié dans la v1.32.0 (`702c8f3c`).
- Mesures du jour sur `54f933fe` : 137 tests sans les neuf longs, verts, 157 s (cumul 1 732 s) ; 138 tests sans les huit `test-starter-*`, 240 s, un rouge instable (`test-pr-report-glob-match` : « 'src/*' devrait couvrir l'enfant direct src/a.txt », liste vide), vert au passage précédent. Cause non établie.
- Suites du 2026-12-18 après le dernier changement du modèle (arbre `cd141c5ab2`) : 622, 549, 1 146 (branche rouge puis rejeu de la base), 572 et 567 s, soit 3 456 s.
- `--reuse` n'a pas servi ce jour-là parce que sa clé couvre tout le delta et `HEAD`, et que ni la suite lancée directement ni `aic-release.sh` ne l'alimentent. Le rejeu de la base (`849ad83e`) portait sur le contenu déjà validé par `aic-release.sh` (arbre `063e577f58`).
- `check-baseline-regression.sh` garde ses journaux : essai sur un dépôt jetable, verdict `regression`, `branch.log` et `base.log` présents. Leur absence le 2026-12-18 à 21 h 36 reste inexpliquée. La mention « journaux effacés » du journal de `core/tubes-lecteur-sortie-precoce` ne vient donc pas de ce script.
- Décision : empreinte large plutôt qu'étendre `--reuse` ou exclure `template/.ai` — seule option qui sert pendant une publication sans faux vert connu — si elle est fausse, un faux vert dure 24 heures au plus.
- Décision : limite de 24 heures réglable — compromis et non seuil prouvé, à cause des listes publiques de failles (`83633e06`, `1cbd141c`, deux rouges réels) — si elle est trop longue, une faille publiée est vue avec un jour de retard.
- Reste : accord d'implémentation, puis les deux choix non tranchés (rejeu d'un test rouge, rangement des journaux).

## 2026-12-19 — spec / lot 3 réécrit : registre « module → tests »

- Le mainteneur remplace l'option acceptée plus tôt dans la journée (empreinte large, 24 heures pour les neuf tests) par un registre « module → tests ». § Lot 3 réécrit, sans code. Le codage demandera un accord séparé.
- Mesure ajoutée sur `54f933fe` : 139 tests, avec `test-starter-engine` (394 s) et `test-tech-stack-presets` (256 s) mais sans les sept autres tests longs, verts, 399 s.
- Historique depuis le 2026-12-01, hors fusions : 65 commits ; 26 ne touchent ni le modèle ni les tests longs, 27 touchent seulement le cadre des agents, 6 le code de départ, 6 un test long. Le relevé transmis (5 commits sur 32) est corrigé : 6 sur 34 commits touchant le modèle ou `copier.yml`.
- Confirmé : pour un fichier du socle Go, les `touches:` donnent quatre tests sans `test-starter-api-contract` ; pour `_lib.sh`, cinq tests contre 82 fichiers qui le citent. Confirmé aussi : `test-starter-api-contract` est le seul test long à lancer un vrai audit en suite normale.
- Décision : trois modules proposés plutôt qu'un par techno — `test-starter-engine` borne la suite et dépend du modèle entier, donc un découpage plus fin ne réduit pas la durée mesurée — si c'est faux, on ajoute des modules sans changer le mécanisme.
- Objections consignées dans la fiche : une erreur de rendu fait rougir des tests non choisis ; trois rejeux d'un test long prennent 20 à 30 minutes ; `test-aic-fleet-status` ne prouve rien pour les neuf tests.
- Reste : nombre de modules de départ, suite complète chaque semaine, critères de fausse alerte, rangement des journaux.

## 2026-12-19 — trois modules au départ (choix du mainteneur)

- Question posée : trois modules, ou un par techno ? Réponse du mainteneur : « Trois modules ».
- Reste à trancher, un point à la fois : suite complète chaque semaine, critères de fausse alerte (et les deux
  précisions de la condition d'activation), rangement des journaux de `check-baseline-regression.sh`.
- Rien de codé, rien de commité.

## 2026-12-19 — tout relancer : versions majeures seulement (choix du mainteneur)

- Options présentées : après 7 jours sans suite complète (recommandée), à jour fixe, ou seulement pour une version
  majeure. Réponse du mainteneur : « Versions majeures ». La demande explicite reste possible.
- Reste à trancher : critères de fausse alerte et les deux précisions de la condition d'activation, puis rangement des
  journaux de `check-baseline-regression.sh`.

## 2026-12-19 — fausse alerte : avancer si elle est prouvée (choix du mainteneur)

- Réponse du mainteneur : « Avancer si prouvée ». Règle corrigée avant la question : les anciens critères (aucun lien
  avec la modification, vérifiable pour les seuls tests longs ; arrêt au premier rouge pour un test long) se
  contredisaient et n'auraient jamais laissé avancer.
- Journaux de `check-baseline-regression.sh` : choix technique de l'agent, annoncé au mainteneur.
- Reste : l'accord de codage, étape par étape, et la confirmation des changements de périmètre.

## 2026-12-19 — accord de codage de l'étape 1

- Réponse du mainteneur : « Oui, lance », pour le mode à l'essai seulement (le script calcule et note, aucun test
  sauté). Étapes 2 (preuves) et 3 (activation) : accord séparé. Ni push ni fusion sans nouvel accord.

## 2026-12-19 — relecture croisée de la fiche : trois constats bloquants, corrigés

- Relecture Codex (`gpt-5.6-sol`, niveau standard) : `blocked`. Constats retenus tous les trois : essai et « deux
  moments » contradictoires ; livraison allégée contraire à la règle de référence ; sortie d'un test sauté non définie.
- Corrections : tableau des tests joués par appelant ; par défaut, le lanceur ne saute jamais rien ; la règle de
  livraison ne change pas avant l'étape 3 ; sorties `WOULD_SKIP`, `WOULD_MISS`, `SKIP` et `skipped=` définies.

## 2026-12-19 — portée limitée aux étapes 1 et 2 (choix du mainteneur)

- Deuxième relecture Codex : `blocked`. Deux constats retenus : la livraison allégée contredit la règle de référence ; un
  test à plusieurs modules n'avait pas de règle. Arrêt et question au mainteneur, sans nouvelle correction d'office.
- Réponse du mainteneur : « Oui, limite-la ». La suite complète reste jouée avant chaque livraison ; l'étape 3 devient une
  intention ; tableau ajouté pour les tests à plusieurs modules. Les choix déjà faits (versions majeures, fausse alerte)
  sont gardés comme souhaits pour cette étape ; d'ici là, un rouge reste bloquant.

## 2026-12-19 — étape 1 réduite à un relevé (choix du mainteneur)

- Troisième relecture Codex : `blocked`. Deux constats retenus : l'étape 1 choisissait déjà les tests du travail courant,
  avant les preuves ; un fichier hors des modules donnait neuf tests selon la règle et aucun selon le tableau des gains.
- Cause commune aux trois relectures : la fiche décidait quels tests jouer avant d'avoir les preuves. Plutôt qu'une nouvelle
  retouche, ce choix sort des étapes 1 et 2.
- Réponse du mainteneur : « Oui, simplifie ». L'étape 1 ne fait plus que relever ; la liste des tests concernés passe à
  l'étape 3, non décidée. Conséquence acceptée : aucun gain de temps aux étapes 1 et 2.

## 2026-12-19 — deux derniers constats corrigés, sur accord du mainteneur

- Quatrième relecture Codex : `blocked`. Les constats précédents sont levés ; deux nouveaux sont retenus : l'étape 2 semblait
  déjà autorisée ; le signal des fichiers hors du registre n'avait pas d'état de référence.
- Corrections : une colonne « Accord » dans le tableau des étapes (seule l'étape 1 est autorisée) ; signal retiré, car
  `WOULD_MISS` couvre déjà le risque et l'historique Git donne déjà la part des commits hors du modèle.
- Réponse du mainteneur : « Oui, corrige », avec une dernière relecture. Si elle bloque, il tranche ; pas de sixième passage.

## 2026-12-19 — liste commune des outils ; commit sans sixième relecture (écart accepté)

- Cinquième relecture Codex : `blocked`. Les sept constats précédents sont levés ; un seul est retenu : les outils de
  l'empreinte n'étaient pas nommés.
- Correction : une liste commune de treize outils, relevée dans les contrôles de départ des neuf tests ; version illisible,
  aucun relevé. Règle préférée à une liste par test : plus simple, et toujours du côté prudent.
- **Écart à `.ai/workflows/quality-gate.md`** : cette dernière correction n'a pas été relue, donc aucune preuve de relecture
  valide pour ce texte. Choix du mainteneur : « Oui, sans relecture ». Motif : fiche sans code, sur une branche non
  poussée. La suite complète reste exigée, et le code de l'étape 1 aura sa propre relecture croisée avant `main`.

## 2026-12-19 — limite de durée par test et nettoyage après interruption

- Demande du mainteneur : « fais le ménage, fixe ce qui fonctionne pas, commit ».
- Constat : Docker Desktop 4.55 se fige par moments sur la lecture d'une image déjà présente (`lease does not exist`).
  Les journaux de Docker montrent une réponse du registre en 30 s, puis plus rien pendant 1 h 47 : ni réseau, ni projet.
  Cause interne à Docker non établie ; constructions du même projet en moins de 16 s jusqu'à la veille.
- Défauts du lanceur, prouvés par un essai : aucune limite de durée ; nettoyage d'un test coupé 2 s après l'arrêt. Le
  second explique les projets `proj-…` laissés sur le poste (13 relevés, du 2026-12-15 au 2026-12-18).
- Troisième défaut, dans le test du contrat d'API : `check-baseline-regression.sh` et le lanceur envoient chacun un ordre
  d'arrêt, et le second coupait le nettoyage en cours. Le test l'ignore désormais pendant qu'il range
  (`core/starter-api-contract`). Sept autres tests ont le même nettoyage, mais n'utilisent Docker qu'avec
  `AIC_STARTER_LIVE=1` : non modifiés.
- Relecture croisée Codex (première passe) : bloquante, deux constats exacts. Un test arrêté qui rendait 0 restait vert ;
  un descendant encore en train de nettoyer était tué dès que le test rendait la main. Trois contrôles ajoutés, rouges
  avant correction, verts après.
- Deuxième passe : bloquante. Les deux constats sont levés, mais un processus créé pendant le nettoyage échappait encore
  au suivi, et deux fonctions génériques étaient ajoutées hors de `.ai/scripts`. Deuxième défaut de la même famille :
  reprise du problème au départ plutôt qu'un ajout. Le surveillant et le suivi par liste sont retirés, remplacés par un
  groupe de processus par test. Essai comparé : processus laissé vivant par la version précédente, arrêté par celle-ci.
- Vérifié : 82 contrôles du lanceur verts. Le lot 3 n'est toujours pas codé.

## 2026-12-19 20:26 — auto-progress
- Bascule phase : spec → implement (édits réels détectés sur 2 fichier(s))
- Annulable via /aic undo (snapshot dans .ai/.progress-history.jsonl)

## 2026-12-19 — étape 1 du lot 3 codée : le relevé

- Livré : relevé dans `tests/run-unit-tests.sh`, liste `tests/test-modules.conf`, une ligne de déclaration dans chacun des
  neuf tests longs, cas 13 et 14 de `tests/unit/test-run-unit-tests.sh`. Contrôles écrits d'abord : rouges sur l'ancien
  lanceur, verts ensuite (169 contrôles, 117 s contre environ 40 s avant ; douze dépôts jetables joués en même temps, 221 s
  l'un après l'autre à dix).
- Choix d'exécution : empreinte prise autour de la suite et non autour de chaque test — plus simple et toujours du côté
  prudent — si c'est trop large, un module modifié pendant une suite fait perdre un relevé, jamais un faux `WOULD_SKIP`.
- Piège rencontré : bash 3.2 refuse un `case` dans une substitution de commande ; l'erreur était muette et aucun signal ne
  sortait. Le code passe par une fonction.
- Relecture croisée Codex (`gpt-6-astra`, niveau risky) : « go avec réserves », un constat exact. Les commandes de version
  n'avaient aucune limite : un outil figé retenait la suite avant le premier test (reproduit : encore bloquée après 90 s).
  Cause élargie à toutes les commandes externes du relevé, Docker compris : le relevé entier tourne désormais à part et
  s'arrête après 60 s. Le cas particulier de Docker est retiré. Cinq contrôles ajoutés, rouges avant, verts après.
- Même défaut ailleurs dans le lanceur, antérieur à ce lot et non corrigé ici : le relevé `DOCKER_LEFTOVERS` lance
  `docker ps` sans limite, avant et après la suite complète.
- Exemple réel, `test-starter-go-api` et `test-starter-react-web`, deux passages d'affilée : aucun signal au premier
  (66 s), un `WOULD_SKIP` pour chacun au second (60 s), avec `skipped_parts=1` (volet réel non demandé).
- Reste : étape 2 (preuves) et étape 3 (choix des tests), non accordées.

## 2026-12-19 — maintenance automatique de git coupée dans les tests

- Symptôme : la suite complète a échoué deux fois au hasard sur `test-tech-stack-presets` et `test-starter-engine`, pendant un lot qui ne modifiait que des textes. Message : « fatal: hardlink different from source at …/objects/pack/tmp_pack_… ».
- **Cause** : après un `git commit`, git 2.54 lance en arrière-plan `git maintenance run --auto --quiet --detach`, qui regroupe les objets et supprime les anciens environ une seconde plus tard. Ces tests font un commit dans `$tmp/tpl`, puis Copier clone aussitôt ce dépôt : un fichier disparaît pendant la copie. Mesure de la session d'origine, sur 120 clones à chaque fois : 6 échecs avec un delta non commité, 0 avec `maintenance.auto=false`, 0 sans delta.
- La même cause avait déjà été établie le 2026-12-01 (`core/starter-react-web.worklog.md`, « cause des clones instables établie »), puis corrigée test par test dans six tests de code de départ. Les entrées plus anciennes de ce journal, qui disent « cause non établie », sont donc dépassées. Le défaut est revenu parce que la correction ne couvrait pas les autres tests.
- `tests/run-unit-tests.sh` : `maintenance.auto=false` exporté par `GIT_CONFIG_COUNT` pour tous les tests, à la suite des réglages de l'appelant ; `GIT_CONFIG_COUNT` illisible : 126, suite non lancée. Les six tests qui posent leur propre réglage restent inchangés.
- `test-tech-stack-presets.sh` et `test-starter-engine.sh` : `git clone -c maintenance.auto=false` pour leur dépôt source, car l'intégration continue les lance aussi seuls (`copier-floor.yml`, `starters-matrix.yml`). Vérifié : le réglage reste dans le dépôt cloné et un commit n'y lance aucune maintenance.
- Même lot : ces deux tests affichaient les 30 ou 40 premières lignes du journal de Copier, ce qui coupait l'erreur finale ; ils affichent maintenant les dernières.
- Test lancé seul, relevé des 18 fichiers de `tests/` qui nomment `copier copy` ou `copier update` :

| Fichiers | Situation hors du lanceur |
|---|---|
| six `test-starter-*` (go, dotnet, python, react, expo, flutter) | déjà couverts par leur propre réglage |
| `test-tech-stack-presets`, `test-starter-engine` | couverts par ce lot |
| `smoke-test.sh`, `test-upgrade-v014-to-v1` | assumé : aucun commit dans le dépôt cloné ; seul le nettoyage de Copier peut échouer, message déjà toléré |
| `test-quality-gate-adoption-mode`, `test-project-overlay`, `test-starter-api-contract`, `test-template-jinja-raw-braces`, `test-tfvc-e2e`, `test-targeted-regressions` | non exposés : source copiée sans dépôt git, donc aucun clone |
| `test-aic-fleet-status`, `test-check-shims-dynamic-agents` | non exposés : la commande n'y est que citée |

- Second effet mesuré : 60 clones par réglage, lancés en même temps sur la même source (1 203 objets non regroupés, delta non commité), par la fonction de clonage de Copier 9.14.3 suivie de son nettoyage. Par défaut : 60 maintenances lancées, 2 nettoyages en échec (« Directory not empty »). Avec `maintenance.auto=false` : 0 et 0. Les tolérances « Copier 9.x + py3.14 » de quatre fichiers (`smoke-test.sh`, `test-upgrade-v014-to-v1`, `test-tech-stack-presets`, `test-starter-engine`) visent donc très probablement ce même défaut ; deux cas sur 60 restent un petit nombre. Elles ne sont pas modifiées ici.
- Contre-épreuve : réglage retiré du lanceur dans une copie jetable, `test-run-unit-tests.sh` échoue sur les trois vérifications attendues.
- Changement de périmètre annoncé : les deux tests appartiennent à `core` (`starter-engine`, `tech-stack-presets`, `tech-flutter-preset`, `tech-python-preset`) ; la demande du 2026-12-19 les nomme explicitement. Une trace est posée chez chacun.

## 2026-12-20 — correctif reporté sur la version 1.33.0

- Le correctif de l'entrée précédente avait été écrit et prouvé sur `54f933fe`, sans être commité. Il est reporté ici sur `640d50d3` (v1.33.0), dix-huit commits plus loin, sans changement de contenu.
- Conflits : dans `tests/run-unit-tests.sh`, le réglage de git est posé juste avant le lanceur d'un test ; la limite de durée (`f970e75c`) et le relevé du registre (`bdcdc63c`) restent tels quels. Dans les fiches et les journaux, les deux textes sont gardés. Aucun test retiré ni affaibli.
- Le relevé des 18 fichiers qui nomment `copier copy` ou `copier update` donne la même liste sur la nouvelle base.
- Preuves sur cette base : `test-starter-engine` vert (518 s) et `test-tech-stack-presets` vert (312 s), joués en même temps ; `test-run-unit-tests` vert joué seul (174 contrôles, contre 169 sur la base). Contre-épreuve : réglage retiré du lanceur dans une copie jetable, les trois vérifications attendues échouent.
- Constat hors de ce lot : joué deux fois en même temps, à côté des deux tests Copier et de la relecture, `test-run-unit-tests` a eu 18 échecs dans les cas du registre (cas 13), avec et sans le réglage de git ; seul, il est vert sur la base et ici. Ces cas sont donc sensibles à la concurrence ; cause exacte non établie, rien de corrigé ici.
- Relecture croisée Codex (`gpt-5.6-sol`, niveau risky) : « go avec réserves », un constat mineur. Le lanceur refuse `GIT_CONFIG_COUNT=01`, que git accepte. Non corrigé : la forme est inhabituelle, et le refus est explicite (126, suite non lancée), donc il ne peut pas cacher un rouge.

## 2026-12-19 — étape 2 du lot 3 : le registre pris en défaut

- Accord du mainteneur pour l'étape 2 seule. Essais sur `1b8b0ea0`, dans des copies jetables retirées ensuite ; 43 min de
  calcul en sept lots, une seule suite à la fois. Aucun changement du lanceur, des tests ni de la liste des modules.
- Référence : neuf tests verts en 407 s. Copies réduites : vertes, mêmes volets sautés, mêmes contrôles verts.
- Rouge oublié décisif : une variable inexistante dans `template/.ai/config.yml.jinja`, lue seulement en anglais avec code de
  départ. Six `WOULD_MISS` ; `engine`, `tech-stack-presets`, `api-contract` et les 138 tests courts verts.
- Autres rouges oubliés : suppression non commitée et faux sous-module (`engine`, `tech-stack-presets`), `.gitattributes`
  (`engine`), `GOFLAGS` (`api-contract`, `go-api`). Un test par cause rejoué seul (faux sous-module excepté, même cause que la
  suppression) : même rouge, ni instabilité ni blocage de Docker.
- Piège rencontré : la première casse de `cadre-agents` supprimait des fichiers sans commit ; `engine` et `tech-stack-presets`
  rougissaient pour cette raison, pas pour la casse. Rejoués après commit : rouges sur `check-features` et sur un fichier
  du projet perdu à la mise à jour, donc la casse agit bien.
- Reste : décision du mainteneur sur les corrections proposées (fiche, « Dépendances oubliées ») et sur l'étape 3.

## 2026-12-20 — registre corrigé, environnement entier surveillé

- Accord du mainteneur (« Oui, corrige ») pour les quatre corrections, puis décision « Tout surveiller » après un nouveau
  rouge oublié. Fichiers : lanceur, liste des modules, neuf tests longs (déclaration ; source candidate de `engine` et
  `tech-stack-presets`), `tests/unit/test-run-unit-tests.sh`, fiches.
- Corrections : les neuf tests déclarent les trois modules ; `engine` et `tech-stack-presets` ne recopient plus que
  `copier.yml` et `template/` ; étiquette `v[0-9]*` ; `flutter --version --machine` et `go env -changed` dans l'empreinte.
- Nouveau rouge oublié pendant les essais : `STARTER_YQ=none` (réglage lu par `template/starter.mk`) rendait
  `test-starter-engine` rouge avec un `WOULD_MISS`. Arrêt, question au mainteneur, puis empreinte sur tout l'environnement
  sauf quatorze variables de terminal ou de session (plus `_`, `SHLVL`, `OLDPWD`).
- Piège déjà noté le 2026-12-19, refait : un `case` dans une substitution de commande, que bash 3.2 refuse sans message
  visible ; aucun relevé ne sortait. Repris dans une fonction (`registry_env_lines`).
- Piège de mesure : une limite de 12 s posée pour un groupe entier bornait aussi le relevé ; sous une charge de 39 (suite
  complète d'une autre session), il la dépassait. Limite portée à 40 s dans ces deux groupes.
- Contrôles rapides : sur l'ancien lanceur, les cinq contrôles d'environnement neufs sont rouges ; sur le nouveau,
  199 verts, code 0 (186 s).
- Tests longs, rejoués sur la version finale dans une même copie jetable (10 min) : référence verte (`engine` 289 s,
  `tech-stack-presets` 166 s) ; `STARTER_YQ=none` : `engine` rouge en 9 s (conformité sans lecteur YAML), aucun signal ;
  fichier supprimé, faux sous-module, lien cassé et `.gitattributes` ensemble : deux verts, deux `WOULD_SKIP`, 18 contrôles
  verts chacun et mêmes volets sautés (16 et 0).
- Relecture croisée Codex (`gpt-6-astra`, niveau risky) : « go avec réserves », un constat exact. Quand la commande de version
  n'écrit rien sur la sortie normale, le second appel, qui lit la sortie d'erreur, n'était pas contrôlé : un échec y était
  pris pour une version. Cause lue dans le lanceur ; seul appel de ce genre dans le relevé. Corrigé, avec un contrôle rouge
  sur l'ancien lanceur et vert ensuite (201 contrôles, 152 s). Une seule ronde de correction.

## 2026-12-20 — étape 2 reprise sur la v1.33.0, « Accepter la limite »

- L'étape 2, jamais commitée, est reprise sur `11e136e8` (base commune `615a22d9`). Cinq conflits avec la coupure de la
  maintenance automatique de git, résolus en gardant les deux : le clone de `engine` et de `tech-stack-presets` porte
  `maintenance.auto=false` et n'extrait aucun fichier.
- **Constat** : « Tout surveiller » comptait 59 variables sur 71, dont `SSH_AUTH_SOCK`, qui change à chaque ouverture de
  session du poste. Les relevés étaient perdus d'une session à l'autre.
- **Décision du mainteneur** : « Accepter la limite ». Retirés : l'empreinte de tout l'environnement, la liste des
  exclusions et leurs contrôles. L'empreinte reprend `AIC_STARTER_*`, `PERF_*` et `UV_*`, comme la branche principale, et
  garde Go et Flutter. `STARTER_YQ=none` peut de nouveau tromper le registre : à lever avant toute décision sur l'étape 3.
- Gardé de l'étape 2 : `set +x` pendant le relevé, car `UV_*` et les réglages de Go peuvent porter un secret ; le contrôle
  du secret porte maintenant sur une variable `UV_*`.
- **Contrôles du registre rouges à côté d'autres tests : cause établie.** macOS contrôle chaque programme neuf à son
  premier lancement, un à la fois pour tout le poste : 15 fichiers neufs, 3,1 s lancés un par un comme ensemble ; 0,04 s
  la seconde fois. Le test en créait 180 (15 faux outils, 12 groupes). Le premier relevé durait donc 33 s, et jusqu'à 63 s
  avec deux exemplaires du test et huit boucles de calcul : au-delà de sa limite, il est abandonné, aucun vert n'est
  mémorisé et les contrôles suivants échouent (8 rouges reproduits, groupes `rouges` et `sauts`).
- Correction, dans le test seul : un seul faux outil, appelé par des liens. Aucune limite relevée. Premier relevé : 2 s
  seul, 4 s avec trois exemplaires et huit boucles de calcul, les deux exemplaires corrigés verts. Les vrais outils du
  poste ne sont pas concernés : ils ont déjà été lancés.
- Preuves avec deux vrais tests longs, `go-api` et `flutter-app`, sept passages de suite dans une copie jetable (7 min) ;
  les deux tests sont joués à chaque passage :

| Passage | Résultat | Annonce |
|---|---|---|
| Première session | deux verts | aucune (premier vert) |
| Autre session : autre `SSH_AUTH_SOCK`, autres numéros de session, une variable sans rapport en plus | deux verts | deux `WOULD_SKIP` |
| `UV_ESSAI=1` | deux verts | aucune |
| Retour à l'état normal | deux verts | aucune (le dernier vert était celui de `UV_ESSAI=1`) |
| `GOFLAGS=-mod=vendor` | `go-api` rouge, `flutter-app` vert | aucune, donc aucun rouge oublié |
| Retour à l'état normal, autre `SSH_AUTH_SOCK` | deux verts | `go-api` : `WOULD_SKIP` ; son dernier vert est resté |
| Autre version annoncée par `flutter` | deux verts | aucune |

- Relecture croisée Codex (`gpt-5.6-sol`, niveau risky) : « go avec réserves », aucun défaut de comportement. Ses deux
  constats visaient une ancienne preuve de relecture de l'étape 2. Les deux anciennes preuves (`d68b0dbe`, `20499f0f`) ne
  sont pas reprises : elles décrivent un état jamais commité et en partie retiré. Code et fiches relus inchangés.

## 2026-12-22 — registre des relectures jetable pour toute la suite

- Demande du pilote, lot 2 du registre des relectures (porteur `quality/review-evidence-gate`). `adverse-review.sh --out`
  écrit une ligne au registre du poste à chaque passage ; des tests le lancent sans l'isoler
  (`test-aic-dev-export-evidence.sh`, périmètre workflow, non touché), et la barrière lit désormais ce registre.
- `tests/run-unit-tests.sh` exporte `AI_CONTEXT_REVIEW_REGISTRY=<journaux>/.registre/relectures.registre` et
  `XDG_STATE_HOME=<journaux>/.etat`, toujours, après la coupure de la maintenance de git. Ces variables n'entrent pas dans
  l'empreinte du registre des tests (seules `AIC_STARTER_*`, `PERF_*` et `UV_*` y entrent) : aucun relevé perdu.
- `test-run-unit-tests.sh`, groupe « 4 quinquies » : deux contrôles rouges sur l'ancien lanceur, verts sur le nouveau.

## 2026-12-25 — parties indépendantes des tests longs lancées ensemble

- Demande du mainteneur du 2026-12-25 (« Ok, on attaque tes préconisations »), lot « allègement rapide ». `test-starter-engine.sh`, `test-tech-stack-presets.sh` et `check-dogfood-drift.sh`
  (lu par `test-dogfood-drift-extra.sh`) faisaient l'un après l'autre des rendus Copier indépendants. Les deux
  tests passent par `par_run` et `par_wait`, le contrôle de dérive a sa propre attente ; la sortie d'une partie en échec est rendue entière et le test échoue.
- Mesure, Linux, 4 cœurs, chaque test seul, yq 4.55.1, avant (`8181e6f0`) puis après, tous verts : `starter-engine`
  510 → 289 s, `tech-stack-presets` 325 → 198 s, `dogfood-drift-extra` 93 → 11 s, soit 928 → 498 s. Dans la suite complète
  à 4 tâches, le gain est plus faible, car les quatre cœurs étaient déjà pris : la limite est le calcul (un rendu Copier
  coûte environ 2,4 s de processeur). Une première comparaison de suites entières (1 311 et 1 152 s) est écartée : yq avait
  changé entre les deux et la seconde sautait les `make check`. Avec yq 4.44.3, `test-starter-engine.sh` les saute en effet.
- `test-run-unit-tests.sh` : ses dépôts jetables reçoivent `tests/lib/parallele.sh`, que deux tests déclarent au registre.
- Défaut trouvé par la suite complète : `starter-engine` rouge avec « pid … is not a child of this shell », vert seul. Cause
  prouvée en forçant le numéro de processus suivant (`ns_last_pid`) : Bash oublie le code d'un processus terminé dès que son
  numéro est redonné, et `wait` rend alors 127, ou 0 pour un volet en échec. Chaque volet écrit désormais son code dans un
  fichier ; un fichier absent est un échec. `test-parallele.sh` couvre les deux sens. `check-dogfood-drift.sh` ne crée aucun
  autre processus entre ses six lancements et son attente : risque négligeable.
- Relecture de ce correctif : « go avec réserves ». Un volet tué par SIGTERM passait pour réussi ; corrigé et testé.

## 2026-12-27 — contrôles GitHub allégés

- Décision du mainteneur sur le plan 3.1. Relevé sur 2 541 tâches GitHub du 22 au 27 décembre, dont 1 968 jamais lancées
  (facturation) : la 3.0.2 est sortie sans contrôle GitHub complet.
- Relecture par un agent neuf avant d'écrire : dérive du gabarit oubliée de la liste, annulation sur la branche principale
  écartée (elle fausserait la comparaison de démarrage des back), défauts intermittents moins vus. Corrections reprises.
- Partage par le registre des tests longs, et non par la présence du mot « copier » : une seule liste, et le complément est
  calculé. `ai-context-check` installe donc Copier : 13 tests courts en ont besoin.
- Vérifié : `test-ci-selection.sh`, `test-controles-github.sh`, actionlint sans nouvel avis, constats du 27 rejoués.
- Non vérifié ici : le passage réel sur GitHub, Windows compris.

## 2026-12-28 — registre lu avec des fins de ligne Windows

- `test-ci-selection` était rouge sous Windows : Git y réécrit `tests/test-modules.conf` en CRLF, le chemin lu gardait un retour chariot et le retrait d'un fichier du code de départ passait inaperçu. `tests/ci-selection.sh` retire ces retours chariot ; un cas de test le garde, rouge sans la correction.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- `run-unit-tests.sh` demande de vrais liens symboliques sous Windows.

## 2026-12-28 — verrou par fichier (`quality/index-lock-contract`)

- Nom du verrou de l'index mis à jour dans le commentaire de `run-unit-tests.sh` et dans la fiche.

## 2026-12-28 — fusion avec les corrections Windows de la PR 110

- Les deux contrôles gardent la limite de 90 minutes par test. Le lancement à la main de `template-smoke-test` sur un seul système et quelques tests reste possible : avec `tests`, seuls ces tests sont joués.

## 2026-12-28 — tests chronométrés joués seuls

- `test-hook-index-bounded-refresh` rouge sur Mac (PR 111, 2,9 s dépassées), vert au passage précédent. Cause : il mesure un temps réel pendant que d'autres tests occupent la machine. Reproduit : vert seul (101 s), rouge avec 40 boucles actives sur 4 cœurs.
- Avec `test-hooks-sans-sous-processus`, même mesure et rouge sous Windows (relevé de la PR 110), il rejoint `SERIAL_TESTS`. Limites inchangées ; coût : environ deux minutes de plus par suite.

## 2026-12-28 — contrôle qualité dit une seule fois

- Plan 3.1, module 5 : QUALITY_GATE.md et quality-gate.md passent de 3 199 à 2 412 mots (cible 2 000 non atteinte : le détail des preuves et de la non-régression, exigé par les tests, reste). La table auto/humain devient la liste des jugements humains ; le modèle de rapport devient celui qu’imprime `aic.sh ship`. Aucun contrôle bloquant retiré.
- Index : « Livrer » nomme le skill `aic-ship`.

- 2026-12-28 : un test lisait un tube avec `grep -q` sous `pipefail` : sur une machine chargée, il échouait alors que le motif était présent (77 fois sur 300, reproduit). Lecture jusqu'au bout.
