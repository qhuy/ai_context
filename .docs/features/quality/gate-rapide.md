---
id: gate-rapide
scope: quality
title: Gate rapide — suite unitaire parallèle et smoke sans doublon
status: active
type: feature
description: "La suite unitaire complète du template tourne en parallèle avec une sortie par test, le smoke ne rejoue plus les tests unitaires, et les tests longs partent en premier ; la suite entière, rejouée à chaque ronde de correction, dure un peu moins de dix minutes depuis l'ajout des tests du code de départ (deux minutes à l'origine, en octobre 2026)."
depends_on:
  - quality/smoke-test
  - quality/review-evidence-gate
  - quality/ci-guard
touches:
  - tests/run-unit-tests.sh
  - tests/lib/parallele.sh
  - tests/unit/test-parallele.sh
  - tests/unit/test-run-unit-tests.sh
  - tests/test-modules.conf
  - tests/ci-selection.sh
  - tests/unit/test-ci-selection.sh
  - .ai/project/scripts/controles-github.sh
  - tests/unit/test-controles-github.sh
touches_shared:
  - .ai/project/index.md
  - .ai/project/config.yml
  - tests/smoke-test.sh
  - tests/unit/test-check-baseline-regression.sh
  - .github/workflows/ai-context-check.yml
  - .github/workflows/template-smoke-test.yml
  - .ai/scripts/aic-release.sh
  - RELEASE.md
  - CONTRIBUTING.md
keywords:
  - la gate est trop longue
  - les tests prennent trop de temps
  - lancer les tests unitaires en parallèle
  - le smoke rejoue les tests unitaires
  - ronde de correction trop lente
  - mémoire des tests par fichier
  - sauter les tests longs déjà validés
  - registre module tests
  - lancer seulement les tests concernés
  - publier une version plus vite
  - les contrôles GitHub sont trop longs
  - une demande de fusion lance tout deux fois
  - publier seulement si les contrôles sont verts
  - un test Copier échoue au hasard
  - clone local de Copier instable
  - maintenance automatique de git pendant les tests
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
progress:
  phase: implement
  step: "lot 3 : étapes 1 et 2 faites ; registre corrigé le 2026-12-20 (neuf tests sur tout le modèle, Go et Flutter surveillés), limite acceptée sur les autres variables ; aucun test sauté ni choisi ; étape 3 non commencée"
  blockers: []
  resume_hint: "Étape 3 à décider avec le mainteneur (§ Lot 3, « Étape 3 »), après avoir levé la limite « variables non surveillées » ; autres réserves : volets réels, Windows, configuration Git personnelle."
  updated: 2026-12-27
---

# Gate rapide — suite unitaire parallèle et smoke sans doublon

## Résumé

La gate du dépôt template prenait 11 à 13 minutes et se rejouait entière à chaque ronde de
correction d'`aic-dev` (décision 18 du cadrage `workflow/dev-autonome-revue-par-debat`, côté
bob-cadrage). Trois causes : la suite unitaire tournait en séquentiel (81 scripts), le smoke
rejouait 42 de ces scripts, et un test de la suite attendait 60 s pour rien. La suite tourne
désormais en parallèle (`tests/run-unit-tests.sh`), le smoke ne rejoue plus les tests unitaires,
et le test fautif est réparé.

## Objectif

Rejouer toute la suite à chaque ronde de correction sans affaiblir la preuve déposée au
débat : la suite complète configurée reste réellement exécutée.

- **Objectif d'origine (octobre 2026)** : une gate complète (contrôles déterministes, suite,
  smoke) sous 5 minutes et une ronde de correction sous 2 minutes. Il a été tenu à la
  livraison, puis perdu quand les tests du code de départ sont entrés dans la suite (26
  minutes mesurées le 2026-12-10).
- **Cible actuelle (cadrage `.docs/frames/2026-12-10-allegement-suite-complete.md`)** : trois
  suites complètes vertes d'affilée en moins de dix minutes.
- **Mesure du 2026-12-10** : 548 s, 555 s et 593 s. La cible est tenue, de 7 s pour la suite
  la plus lente ; l'objectif d'origine ne l'est plus. Descendre plus bas demanderait l'étape 3 du
  lot 3, non décidée (§ Lot 3).

## Périmètre

### Inclus

- `tests/run-unit-tests.sh` : lanceur parallèle de `tests/unit/*.sh`.
- `quality.full_test_cmd` du dépôt (`.ai/project/config.yml`) : `bash tests/run-unit-tests.sh`.
- Les appelants de la suite : CI `ai-context-check` et `template-smoke-test`, `aic-release.sh`.
- Le retrait des 42 appels unitaires de `tests/smoke-test.sh`.
- La réparation du cas SIGINT de `tests/unit/test-check-baseline-regression.sh`.

### Hors périmètre

- Une mémoire des résultats qui ferait sauter un test (voir Décisions). Le lot 3 mémorise le dernier
  vert des neuf tests longs pour signaler, jamais pour sauter (§ Lot 3).
- Le contrat `BASELINE:` de `check-baseline-regression.sh` et son `--reuse` : inchangés.
- Les projets consommateurs : leur `full_test_cmd` (par exemple `dotnet test`) leur appartient.

## Invariants

- Un seul test rouge rend la suite rouge (code 1) ; un test sans code de retour enregistré
  (tué, interrompu) compte comme rouge, jamais comme vert. Un test arrêté parce qu'il dépasse la
  limite de durée est rouge aussi, même s'il rend 0 : il n'est pas allé au bout.
- Chaque test garde sa sortie complète (stdout et stderr) dans son propre fichier, dans un dossier
  neuf ou vide : aucun résultat d'une exécution antérieure ne peut être relu comme actuel ; deux
  tests homonymes sont refusés avant lancement.
- Interrompu (INT, TERM, HUP), le lanceur arrête tous ses descendants avant de sortir (130 / 143 /
  129), y compris un descendant qui ignore SIGTERM, sans jamais annoncer un vert. Limite : lancé
  en arrière-plan par un shell non interactif, bash démarre avec SIGINT ignoré et ne peut plus le
  piéger ; TERM et HUP restent pris en compte (`check-baseline-regression.sh` arrête la suite par
  TERM).
- Sans argument, le lanceur joue tous les `tests/unit/*.sh` : c'est la suite complète.
- Compatible bash 3.2 (macOS) et Git Bash (Windows) : `xargs -P`, pas de `wait -n`.

## Décisions

- **Parallèle par processus, un test par processus `bash`.** Audit des 82 tests : chacun lancé
  seul, index du dépôt supprimé avant (pour qu'un test qui le reconstruit se voie),
  `git status --porcelain --ignored --untracked-files=all` et `find . -newer <témoin>` comparés
  avant/après. Deux tests écrivent dans le dépôt réel : `test-context-relevance.sh` (déplace, écrit
  puis supprime `.ai/.context-relevance.jsonl`, reconstruit l'index) et
  `test-matcher-multi-level.sh` (reconstruit l'index). Ils sont inscrits dans `SERIAL_TESTS` et
  tournent seuls, après les autres (1 s à eux deux). Le second a été trouvé par un rouge
  intermittent de `test-project-overlay.sh` : celui-ci recopie le dépôt (`rsync`) et
  `check-dogfood-drift.sh` refuse le fichier temporaire `.ai/.feature-index.json.XXXXXX` qu'une
  reconstruction concurrente laisse le temps d'un renommage ; reproduit en posant ce fichier à la
  main (`test-project-overlay.sh` rend 1). Les autres tests travaillent dans leur propre dossier
  temporaire (`mktemp`) ou lisent le dépôt sans l'écrire.
- **Verrou d'index propre à chaque test.** `with_index_lock` (`_lib.sh`) prend par défaut un verrou
  global à l'utilisateur (`/tmp/.ai-context-<uid>-index-lock`, délai de 3 s, puis code 75), partagé
  par tous les tests (43 d'entre eux construisent un index) et par tout autre dépôt du poste. Le
  lanceur passe à chaque test son propre `AI_CONTEXT_LOCK_DIR` (`<journaux>/.locks/<test>`) ; un
  test qui pose le sien le garde. Le runtime n'est pas modifié.
- **Maintenance automatique de git coupée pour toute la suite** (2026-12-19). Un `git commit` peut
  lancer en arrière-plan `git maintenance run --auto --detach`, qui regroupe les objets du dépôt et
  supprime les anciens. Copier clone juste après le dépôt source du test : un fichier disparaît
  pendant la copie et le clone échoue au hasard (« hardlink different from source », « failed to copy
  file »). Le lanceur pose `maintenance.auto=false` par les variables d'environnement
  `GIT_CONFIG_COUNT`, `GIT_CONFIG_KEY_<n>` et `GIT_CONFIG_VALUE_<n>` : tout git lancé par un test en
  hérite, la configuration du poste n'est pas touchée, et les réglages déjà posés par l'appelant sont
  gardés. Posé au lanceur et non test par test : six tests de code de départ l'avaient reçu un à un
  depuis le 2026-12-01, et le même défaut est revenu dans deux autres. Écarté : relancer
  automatiquement un clone en échec (cela cacherait l'erreur).
- **Test lancé seul : couvert là où la source est commitée puis clonée, assumé ailleurs** (même
  date). `test-tech-stack-presets.sh` et `test-starter-engine.sh`, que l'intégration continue lance
  aussi seuls, posent le réglage sur leur dépôt source (`git clone -c maintenance.auto=false`).
  Détail des 18 fichiers : journal du 2026-12-19.
- **Arrêt des descendants par groupe de processus, sans utilitaire nouveau.** Recherche de
  réutilisation (`features-search.sh` « arbre processus kill descendants » : aucune fiche ;
  `docs-search.sh --term kill_tree` ; code `rg collect_tree|pgrep`) : deux fonctions locales,
  `kill_tree` dans `adverse-review.sh` et `collect_tree` dans `check-baseline-regression.sh`,
  aucune exposée par `_lib.sh` ni déclarée comme capacité. Ni copie de l'une d'elles, ni nouvel
  utilitaire : le lanceur active `set -m`, qui donne à la tâche `xargs` son propre groupe de
  processus, et l'arrête par `kill` sur le groupe (SIGTERM, une grâce pour nettoyer, SIGKILL). Les
  deux fonctions existantes restent une dette dispersée, hors de ce lot.
- **Le smoke ne rejoue plus les tests unitaires** plutôt que les rejouer en parallèle : la suite
  complète les joue déjà dans chaque chemin qui lance le smoke (gate locale par
  `check-baseline-regression.sh`, CI `template-smoke-test` qui lance la suite avant le smoke avec
  copier installé, `aic-release.sh`). Les rejouer en parallèle aurait gardé un doublon.
- **Pas de mémoire test par test pour alléger la suite complète.** Ce refus tient toujours : le lot 3 calcule et
  signale pour neuf tests longs, sans rien sauter (§ Lot 3). La grille v2 du cockpit (A6.2) n'accepte comme preuve que
  « la commande complète configurée pour le projet (pas une sélection) », exécutée réellement. Une
  mémoire qui ne rejoue que les tests dont le script a changé produit une sélection. Elle serait en
  outre fausse ici : un test bash appelle plusieurs scripts et `_lib.sh`, sans graphe de dépendances
  connu ; le seul invalidant sûr serait le dépôt entier, ce que fait déjà `--reuse` (empreinte du
  delta). La ronde de correction rejoue donc la suite entière, en parallèle.
- **Test SIGINT réparé, pas contourné.** Le cas SIGINT de `test-check-baseline-regression.sh`
  lançait le script en arrière-plan : bash y ignore SIGINT (et un SIGINT ignoré à l'entrée d'un
  shell ne peut plus être piégé, y compris quand le test tourne sous un lanceur en arrière-plan) ;
  le script finissait seul après le `sleep 60` de la fausse suite, et les assertions passaient
  sans rien prouver. Le script est désormais lancé par `perl`, qui rétablit la disposition par
  défaut de SIGINT et SIGTERM puis l'exécute sous le même PID ; une assertion exige l'arrêt sur le
  signal (143 / 130). Sans perl, le cas SIGINT est sauté avec un avertissement. `set -m` a été
  essayé puis écarté : il suffit en lancement direct, pas sous la suite elle-même lancée en
  arrière-plan par `check-baseline-regression.sh`.
- **Tests longs en tête de file, par une liste tenue dans le lanceur** (2026-12-10, lot 2 du
  cadrage `.docs/frames/2026-12-10-allegement-suite-complete.md`). La file suivait l'ordre
  alphabétique : le test le plus long (`test-starter-engine.sh`, environ 510 s) partait une
  centaine de secondes après le début, et la suite durait sa durée plus ce retard. Les
  quatorze tests de plus de 100 s sont inscrits dans `LONG_TESTS`, du plus long au moins long,
  et placés en tête de la file ; les autres suivent dans l'ordre de la sélection. Une liste
  fixe, comme `SERIAL_TESTS`, et non des durées mémorisées d'une exécution à l'autre : l'ordre
  ne dépend ni du poste ni d'un état caché, et tous les tests restent joués (ce n'est pas une
  sélection). La liste se périme sans rien casser : un nom absent est ignoré, un test devenu
  long et non inscrit part simplement à son rang alphabétique.
- **Deux signaux, jamais des rouges** (même lot). Avant la ligne finale, le lanceur nomme les
  tests plus longs qu'un seuil (`SLOW`, 300 s par défaut) et, sur la suite complète, les objets
  Docker apparus pendant la suite et encore présents à la fin (`DOCKER_LEFTOVERS`). Raison : le
  test du contrat d'API est passé de 40 s à 25 minutes sans que rien le signale, et les tests
  du code de départ ont laissé 25 projets Docker jusqu'à saturer ses plages d'adresses. Ce sont
  des signaux et non des échecs : une durée dépend du poste, et un objet Docker peut venir
  d'une autre session du même poste. Ils s'affichent aussi avec `--quiet`, pour ne pas passer
  inaperçus dans une gate.
- **Les signaux sont relayés par les deux appelants qui cachent la sortie de la suite**
  (2026-12-15, constat bloquant de la relecture croisée). `check-baseline-regression.sh` et
  `aic-release.sh` rangent la sortie de la suite dans un journal et n'affichaient qu'un
  verdict quand elle est verte : les deux signaux y restaient invisibles. Chacun recopie
  désormais les lignes `SLOW` et `DOCKER_LEFTOVERS:` après son verdict, sans changer sa
  première ligne ni son code de retour. Un résultat rendu par `--reuse` ne les rejoue pas : la
  suite n'a pas tourné. Les workflows d'intégration continue appellent le lanceur
  directement, donc affichent déjà les signaux.
- **Limite de durée par test, et vrai délai de nettoyage** (2026-12-19). Docker s'est figé sur une construction
  d'image : `test-starter-api-contract` a attendu jusqu'à 6 779 s avant d'échouer, et la suite avec lui. Le lanceur
  arrête désormais un test après `AI_CONTEXT_TEST_MAX_SECONDS` (1 800 s ; plus long test vert relevé : 1 333 s, poste
  saturé) et le rend rouge, code 124. Un test arrêté, par la limite ou par une interruption, a
  `AI_CONTEXT_TEST_GRACE_SECONDS` (30 s) pour nettoyer, au lieu de 2 s. Preuve du défaut : un nettoyage de 5 s était
  coupé, d'où des projets Docker abandonnés après chaque suite interrompue.
- **Un groupe de processus par test** (2026-12-19), dans la suite du choix ci-dessus pour `xargs`. Le lanceur de chaque
  test place celui-ci dans son propre groupe et l'arrête d'un seul ordre : tout ce que le test lance y reste, même
  pendant son nettoyage ou après la mort d'un parent. Ni surveillant commun, ni parcours d'arbre, ni nouvel utilitaire.
  Écarté après deux relectures bloquantes : un surveillant qui suivait les processus par une liste relevée à l'arrêt ;
  il manquait ceux créés ensuite. Écarté aussi : `timeout`, absent de macOS.

## Lot 4 — contrôles GitHub allégés (2026-12-27)

Demande du mainteneur : moins de contrôles, ou plus rapides, sans perdre la détection. Son accord, le même jour, porte
aussi sur la sélection du code de départ et sur la suite complète jouée par GitHub et non plus par le poste.

**Relevé du 27 décembre** : un envoi lançait 59 tâches, environ 1 260 minutes de machine. L'envoi et la demande de fusion
jouaient chacun tout ; 141 tests sur 163 tournaient deux fois par système ; un envoi remplacé continuait de tourner.

- **Une seule fois par contenu.** `push` ne vaut que pour la branche principale. Un nouvel envoi arrête les contrôles de sa
  propre demande de fusion ; aucun autre passage n'est jamais arrêté.
- **Chaque test une seule fois par système**, avec Copier (`tests/ci-selection.sh`) : les neuf tests longs du registre dans
  `template-smoke-test`, tous les autres dans `ai-context-check`.
- **Les contrôles courts d'abord**, et un rouge n'empêche plus les suivants de se jouer. Un mot refusé dans une fiche ne se
  voyait qu'après 10 à 25 minutes de tests.
- **Code de départ sur une demande de fusion** : ses tests longs et `starters-matrix` ne tournent que si les modules
  `code-de-depart` ou `rendu-et-regles` changent, et trois paires sur quinze (chaque techno une fois). La branche
  principale, le passage du lundi et un lancement à la demande jouent tout.
- **Les vrais `make check` une seule fois.** `copier-floor` rejouait les quinze entrées l'une après l'autre : 166 minutes
  le 27 décembre. Même version de Copier et même étape que la matrice : il garde les services et la mécanique, plus les
  `make check` réels (`AIC_STARTER_LIVE_MATRIX=0`). Un test refuse que les deux versions de Copier divergent.
- **Publication** : `.ai/project/scripts/controles-github.sh` refuse un commit dont un des quatre contrôles est absent,
  partiel, rouge ou en cours. Sur la v3.0.2, il refuse.

**Risque accepté** : `cadre-agents` n'est pas regardé sur une demande de fusion. Une règle peut casser le code de départ
(le registre l'a prouvé avec une variable lue seulement en anglais) ; cela se voit à la fusion, pas avant. Un défaut
intermittent a aussi moins d'occasions de se montrer.

**Ce lot n'est pas l'étape 3 ci-dessous.** Il ne lit aucune mémoire de résultats : il compare des chemins. Le lanceur ne
saute toujours rien. En cas de doute, les tests longs sont joués.

**Laissé tel quel** : `review-evidence.yml`, identique à celui des projets ; la CI livrée aux projets, qui dure une minute
et dont le double lancement protège ceux qui travaillent sans demande de fusion ; `copier-floor.yml`, trois minutes.

**Preuve** : les constats rouges du 27 décembre, repris des journaux GitHub, comparés à la nouvelle sélection : 100 couples
système et test, aucun perdu. C'est une comparaison de listes ; le premier vrai passage est celui de la demande de fusion.

## Lot 3 — registre « module → tests » (étape 1 codée le 2026-12-19)

Seule l'étape 1 (relevé) existe dans le code ; le lanceur rejoue toujours tous les tests. L'étape 2 (preuves) est faite :
le registre a été pris en défaut le 2026-12-19, puis corrigé le 2026-12-20 (« Correction du registre »). L'étape 3 n'est
ni codée ni accordée.

### Décision

Idée du mainteneur, le 2026-12-19 : chaque test est rattaché à un domaine ; si rien n'a changé dans ce domaine,
ses tests ne sont pas lancés ; si plusieurs modules touchent le même test, il n'est lancé qu'une fois. Ce lot vérifie
d'abord que cette idée est sûre : il relève ce qui aurait été sauté, sans rien sauter ni choisir.

Ce registre remplace, le même jour, une première option acceptée puis abandonnée : une mémoire par test avec une
seule empreinte large (`template/` entier). Il se limite aux neuf tests longs : ils travaillent sur un projet rendu depuis
`template/`, donc leurs dépendances se listent.

### Portée décidée

Choix du mainteneur le 2026-12-19 : la fiche décrit **les étapes 1 et 2 seulement**, et elles ne changent aucun test joué.

| Étape | Ce qu'elle fait | Tests joués | Accord pour la réaliser |
|---|---|---|---|
| 1. Relevé | le lanceur note, pour chaque test long joué, s'il aurait pu être sauté | les mêmes qu'avant, partout | donné le 2026-12-19 ; codée |
| 2. Preuves | on cherche à prendre le registre en défaut | les mêmes qu'avant, partout | donné le 2026-12-19 ; faite, corrections faites le 2026-12-20 |
| 3. Choix des tests | travail courant d'abord, livraison ensuite | non décidé | à demander après l'étape 2 |

« Les mêmes qu'avant » veut dire : la suite complète pour une livraison, une publication et le développement autonome ;
les tests du périmètre, choisis comme aujourd'hui, pour le travail courant.

### Règles du relevé

1. **Des scripts décident, jamais une IA.** Pour chaque test long joué, le lanceur compare l'empreinte du moment à
   celle du dernier vert de ce test, pas à celle du dernier commit.
2. **Un module est une liste de fichiers.** Chaque test long déclare les modules qu'il utilise ; le
   registre « module → tests » est calculé, jamais écrit une seconde fois. L'empreinte d'un test réunit :
   - une part propre au test : ses modules, son script et la colonne « En plus » ci-dessous ;
   - une part commune aux neuf tests : le lanceur, les variables `AIC_STARTER_*`, `PERF_*` et `UV_*`, les réglages de Go
     changés sur le poste (`go env -changed`, qui voit aussi `go env -w`), la réponse ou non du service Docker, et les
     outils de la liste commune.

   **Liste commune des outils** : `copier`, `git`, `jq`, `yq`, `make`, `docker`, `go`, `dotnet`, `uv`, `perl`, `dart`,
   `flutter`, `xmllint`, `node`. Ce sont ceux que les neuf tests contrôlent au départ. Pour chacun, l'empreinte garde
   « absent » ou le texte rendu par sa commande de version. Une version illisible annule le relevé et la mémorisation des
   neuf tests. La liste est volontairement commune : mettre à jour un outil concerne les neuf tests, même ceux qui ne s'en
   servent pas. `flutter --version --machine` : la forme courte affiche l'âge de la version (« 4 weeks ago »), qui change
   avec le temps ; la sortie d'erreur n'est lue que si la sortie normale est vide, car Flutter y écrit un message d'attente
   quand une autre commande Flutter tourne.

   **Limite acceptée : les autres variables ne sont pas surveillées** (décision du mainteneur du 2026-12-20, « Accepter la
   limite »). Un réglage inhabituel du poste peut donc rendre un test rouge sans changer l'empreinte : `STARTER_YQ=none`,
   lu par `template/starter.mk`, rend `test-starter-engine` rouge avec un `WOULD_MISS`. C'est sans effet tant que tous les
   tests sont joués. **Cette limite bloque toute décision sur l'étape 3 : elle doit être levée avant.**
   Les valeurs surveillées peuvent porter un secret (`UV_*`, réglages de Go) : elles ne passent que par des commandes
   internes de bash et des tubes, jamais sur le disque ni à l'écran, même avec `bash -x` ; seule l'empreinte est gardée.
3. **Une déclaration ne bloque jamais.** Absente ou invalide, elle est signalée ; le test est joué comme avant.
4. **Un test à plusieurs modules** n'aurait été sauté que si **tous** ses modules sont inchangés :

   | Situation du test, une fois joué | Relevé |
   |---|---|
   | Empreinte identique au dernier vert, test vert | `WOULD_SKIP` |
   | Empreinte identique au dernier vert, test rouge | `WOULD_MISS` |
   | Au moins un module modifié, ou un autre élément de l'empreinte | rien |
   | Empreinte différente avant et après le test (fichier modifié pendant la suite) | rien |
   | Aucun dernier vert, ou test à audit réel dont le dernier vert a plus de 24 heures | rien |
   | Fichier ignoré par Git sous `template/`, que l'empreinte ne voit pas | rien |
   | Version d'un outil de la liste commune illisible | rien |
   | Variable `AIC_STARTER_*`, `PERF_*`, `UV_*` ou réglage de Go ajouté, changé ou retiré | rien |
   | Toute autre variable d'environnement changée | comme si rien n'avait changé (limite acceptée) |
   | Déclaration absente ou invalide | `REGISTRY_INVALID` |

5. **Fichier hors du registre.** Tout fichier de `template/` a un module. Un fichier situé ailleurs, absent des trois
   modules et des autres éléments de l'empreinte (script du test, lanceur, colonne « En plus » ci-dessous), est hors du
   registre : le modifier ne change rien au relevé. C'est sans risque ici, puisque le test est joué : si ce fichier
   comptait, un `WOULD_MISS` le montrerait.
6. **24 heures réglables**, seulement pour un test qui lance un vrai audit de sécurité. C'est un
   compromis, pas un seuil prouvé (ci-dessous).

**Dernier vert.** Pour chaque test long, une seule entrée : l'empreinte et la date de son dernier vert. Elle est gardée
dans le dossier interne de Git de la copie de travail (`git rev-parse --git-path`), donc hors des fichiers du dépôt.

- Seul un test joué et vert, avec la même empreinte avant et après, remplace cette entrée.
- Un test rouge, interrompu ou sauté en entier (`SKIP`) ne l'écrit pas et ne l'efface pas.
- Un volet sauté à l'intérieur d'un test n'empêche pas la mémorisation : l'outil manquant et `AIC_STARTER_LIVE` font
  partie de l'empreinte. Le nombre de volets sautés est affiché.

### Sortie du lanceur

Les lignes `PASS|FAIL`, la ligne finale `UNIT_TESTS:` et les codes de sortie ne changent pas. Trois signaux
s'ajoutent avant la ligne finale, même avec `--quiet`, sans effet sur le code de sortie, comme `SLOW` :

- `WOULD_SKIP <nom> modules=<a,b> last_green=<date> skipped_parts=<n>` : test long vert, qui aurait été sauté ;
- `WOULD_MISS <nom> modules=<a,b> last_green=<date>` : le même cas, mais le test est rouge. Le lien est
  incomplet, ou le test est instable ;
- `REGISTRY_INVALID <nom> : <raison>` : déclaration absente ou invalide.

Une suite interrompue ou non lancée ne donne aucun de ces signaux.

`check-baseline-regression.sh` et `aic-release.sh` ne recopient que `SLOW` et `DOCKER_LEFTOVERS` : ils les
ignorent, et le relevé se lit dans leur journal.

### Mise en œuvre de l'étape 1

- **Liste** : `tests/test-modules.conf` nomme les neuf tests suivis, les fichiers de chaque module et les quatorze outils
  avec leur commande de version. `cadre-agents` y est déclaré comme « le reste de `template/` ».
- **Déclaration** : une ligne par test long, en tête de son script :
  `# registre: modules=<a,b> [plus=<fichier>|plus=tag:<motif>] [audit=toujours|audit=live]`. `plus` porte la colonne
  « En plus » du tableau ci-dessous ; `audit` dit si le test lance un vrai audit de sécurité, toujours ou avec
  `AIC_STARTER_LIVE=1`.
- **Empreinte** : prise deux fois, avant le premier test et après le dernier, sur les fichiers du disque, suivis ou non par
  Git, avec leurs droits. Elle couvre donc toute la suite : un module modifié après la fin d'un test annule aussi son
  relevé. La liste des modules compte avec le lanceur dans la part commune.
- **Durée bornée** : chaque prise d'empreinte tourne dans son propre groupe de processus et s'arrête après 60 s, ou après
  la limite d'un test si elle est plus courte. Un outil ou un Docker figé fait perdre le relevé, jamais la suite.
- **Dernier vert** : un fichier par test dans `git rev-parse --git-path aic-test-registry`, donc propre à chaque copie de
  travail : une copie neuve (un nouveau worktree) part sans aucun relevé. Il est daté du début de la
  suite, pour ne jamais croire un audit plus récent qu'il ne l'est. `AI_CONTEXT_TEST_AUDIT_MAX_HOURS` règle les 24 heures.
  La limite vaut pour `test-starter-api-contract` même sans Docker, par prudence.
- **Coût** : environ une seconde par suite qui joue un test du registre, rien pour les autres.
- **Réutilisation** (recherche : `features-search.sh` « empreinte », « délai arrêt processus » ; code de
  `.ai/scripts`) : `delta-fingerprint.sh` calcule l'empreinte d'une modification, pas celle d'un contenu ; sa méthode,
  un index Git temporaire, est reprise. `run_supervised` (`_lib.sh`) rendrait le lanceur dépendant de `_lib.sh` ;
  le groupe de processus, déjà utilisé par le lanceur, suffit. Les empreintes viennent de `git hash-object` : aucun utilitaire créé.

### Modules de départ pour les neuf tests

Trois modules, choisis par le mainteneur le 2026-12-19, qui couvrent tout `template/`. Conséquence
connue : modifier le code Go relance aussi les tests des autres technos ; le découpage par techno
viendra ensuite, sans changer le mécanisme.

| Module | Fichiers |
|---|---|
| `code-de-depart` | `template/apps`, `template/packages`, `template/infra`, `starter.mk`, `Makefile`, `.env.example`, `.gitignore`, `docs/`, `.github/` et les fiches `starter-*.md` du modèle ; hors modèle : `tests/conformance/`, `.github/workflows/starters-matrix.yml`, `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` |
| `rendu-et-regles` | `copier.yml`, `template/.ai/rules`, le gabarit du fichier de réponses Copier |
| `cadre-agents` | tout le reste de `template/` : scripts, procédures, hooks, skills, gabarits de documents |

| Test | Modules | En plus |
|---|---|---|
| `test-starter-engine` | les trois | dernière étiquette `v[0-9]*` |
| `test-tech-stack-presets` | les trois | étiquette `v1.20.0` |
| `test-starter-dotnet-api`, `test-starter-python-api` | les trois | `tests/unit/test-starter-go-api.sh` |
| `test-starter-api-contract`, `test-starter-go-api`, `test-starter-react-web`, `test-starter-expo-app`, `test-starter-flutter-app` | les trois | — |

Depuis le 2026-12-20, les neuf tests déclarent les trois modules : ils rendent tout `template/` (étape 2). Le choix par
module reste dans le mécanisme et dans ses contrôles, pour un découpage futur.

- `test-starter-engine` et `test-tech-stack-presets` dépendent du modèle entier : ils mettent à jour
  des projets complets et refusent un conflit dans n'importe quel fichier
  (`test-starter-engine.sh:838`, `test-tech-stack-presets.sh:542`). Le premier exécute aussi
  `check-features.sh` dans le projet rendu (ligne 687).
- **Source candidate de ces deux tests** (2026-12-20) : un clone sans fichiers extraits du dépôt, qui ne reçoit que
  `copier.yml` et `template/` du disque ; les étiquettes publiées viennent du clone. Choix : le test cesse de dépendre
  des autres fichiers du dépôt (`.gitattributes`, `MIGRATION.md`, sous-modules…), plutôt que de les déclarer ; Copier
  ne lit rien d'autre (`_subdirectory: template`). Aucun contrôle perdu : mêmes volets sautés et mêmes contrôles verts
  (18 et 18) qu'avant, et un contrôle rapide joue leur vrai extrait sur un dépôt piégé (fichier supprimé, lien cassé,
  dépôt imbriqué, faux sous-module, `.gitattributes`).
- **Pourquoi pas un module par techno** (Go, React, etc.) : 6 commits sur 65 seulement touchent au
  code de départ, et `test-starter-engine`, qui borne la suite, tournerait quand même. Découpage à
  reprendre si ce test est un jour scindé.
- Les `touches:` des fiches ne peuvent pas servir de registre. Pour un fichier du socle Go, elles
  donnent quatre tests et oublient `test-starter-api-contract`, qui lance pourtant le vrai back Go
  (`:560-568`). Pour `_lib.sh`, elles en donnent cinq, alors que 82 fichiers de `tests/unit` le citent.

### Gain estimé, si l'étape 3 est décidée un jour

Aux étapes 1 et 2, aucun gain : les tests joués ne changent pas. Le tableau suppose qu'à l'étape 3 un fichier hors du
registre ne fera jouer aucun test long. Avec la règle inverse, les 26 commits de la première ligne joueraient les neuf.
Depuis la correction du 2026-12-20, toute modification du modèle fait jouer les neuf tests.

Durées mesurées sur le poste du mainteneur, 16 tâches, un passage chacune le 2026-12-19, sauf la
suite complète (trois passages du 2026-12-18).

| Ce qui a changé | Tests longs joués | Suite | Commits depuis le 2026-12-01 |
|---|---|---|---|
| Rien dans le modèle | aucun | 157 s | 26 sur 65 |
| Le modèle (cadre des agents, code de départ, règles), ou un test long lui-même | les neuf | 549 à 622 s | 39 sur 65 |

Estimation pour une suite par commit, hors fusions, chaque commit comparé au précédent, dans la même copie de travail :
10 h 20 sans registre, 7 h 20 avec le registre corrigé, soit **environ 29 % de moins**. L'estimation de l'étape 1
(6 h 02, 42 %) supposait que le cadre des agents ne concernait que deux tests : l'étape 2 l'a démentie. Plafond, pas
promesse : une copie de travail neuve, une mise à jour d'un outil ou d'une variable surveillée fait rejouer les
neuf une fois.

Pour aller plus loin, il faudrait scinder `test-starter-engine` : ses mises à jour de projets prennent
122 s sur 394. Non étudié.

### Limite de 24 heures

Les audits de sécurité dépendent de listes publiques de failles, extérieures au dépôt : aucune
empreinte ne les voit changer. Deux rouges **réels**, et non instables, en sont venus : React et Expo
le 2026-12-08 (`83633e06`), Go le 2026-12-15 (`1cbd141c`).

En suite normale, `test-starter-api-contract` est le seul des neuf à lancer un vrai audit, par le
`make check` d'un projet Go et React, quand Docker est présent. Dans les tests Go, .NET, Python, React,
Expo et Flutter, l'audit vient après la sortie anticipée du volet réel (`AIC_STARTER_LIVE`) ; dans
`test-starter-engine`, des bouchons le remplacent. Avec `AIC_STARTER_LIVE=1`, la limite vaut pour tous
les tests qui lancent un audit.

Piste plus précise, gardée pour plus tard : toujours relancer les audits à part.

Les versions d'outils comptent dans l'empreinte. Go 1.27.5 a été installé sur le poste le 2026-12-18 à
15 h 04, et `test-starter-api-contract` était vert ensuite avec un modèle encore en
`toolchain go1.27.4` (`637b5fec`). Lien de cause très probable, non rejoué.

### Preuves (étape 2)

Accord du mainteneur donné le 2026-12-19, essais faits le même jour (résultat ci-dessous). Condition acceptée : un module est dit « prouvé » si les trois preuves sont réunies ; un seul rouge oublié suffit à le refuser.
Un test n'est prouvé que si tous ses modules le sont.

- **Casse volontaire** : après une suite verte, casser chaque module et relancer la suite complète ; aucun test long
  rouge ne doit donner un `WOULD_MISS`.
- **Vrais rouges passés** : rejouer de vrais rouges venus du modèle, à retrouver dans l'historique. Les deux rouges
  d'audit ne comptent pas, car rien n'avait changé dans le dépôt. `test-aic-fleet-status` (cassé par `29015796`,
  corrigé par `637b5fec`) n'est pas un test long : son rejeu ne prouvera quelque chose que le jour où les scripts
  auront leurs modules.
- **Copie réduite** : jouer chaque test sur les seuls fichiers déclarés, et comparer aussi les volets sautés à ceux
  d'un passage normal. Cette preuve porte aussi la règle des fichiers hors du registre.

Une faute de syntaxe dans n'importe quel gabarit fait rougir les neuf tests, même ceux qui n'utilisent pas ce
module : ce cas se note à part et ne refuse pas le module.

### Résultat de l'étape 2 (2026-12-19, sur `1b8b0ea0`)

**Le registre n'est pas fiable en l'état.** Les listes de fichiers sont justes, mais `cadre-agents` manque à des tests qui en
dépendent : une erreur placée dans ce module a fait rougir six tests longs, tous annoncés « évitables », pendant que les
141 autres tests restaient verts. Avec le saut de l'étape 3, cette panne serait passée inaperçue.

| Module | Verdict | Copie réduite | Casse volontaire | Vrais rouges passés |
|---|---|---|---|---|
| `code-de-depart` | prouvé, hors volets réels | verte | sans valeur propre : les neuf tests le déclarent, aucun signal n'est possible | deux rejoués, rouges, aucun oubli |
| `rendu-et-regles` | prouvé, hors volets réels | verte | même limite | un rejoué, rouge, aucun oubli |
| `cadre-agents` | **refusé** | verte | **six `WOULD_MISS`** | un rejoué : sept tests longs verts, rouge vu par un test court |

Aucun test n'est prouvé. Six sont refusés par `cadre-agents` (`dotnet-api`, `python-api`, `go-api`, `react-web`,
`expo-app`, `flutter-app`) ; `engine` et `tech-stack-presets` le sont par leur dépendance au dépôt entier ; `api-contract`
reste non prouvé : son seul rouge oublié vient d'un réglage du poste, mais il rend lui aussi `cadre-agents`.

| Essai | Attendu | Observé |
|---|---|---|
| Neuf copies réduites, une par test | vert, mêmes volets sautés | vert, mêmes volets sautés (22) et mêmes contrôles verts (102) |
| Hors registre : scripts et configuration de `.ai/`, smoke, un test court, hooks, CI, `.gitignore`, README | neuf verts | neuf `WOULD_SKIP` ; rouge vu par `test-check-features-type-required` |
| `cadre-agents`, comportement : scripts, hooks, réglages, procédures supprimées | sept verts | sept `WOULD_SKIP` ; `engine` et `tech-stack-presets` rouges, sans signal |
| `cadre-agents`, variable inexistante lue seulement en anglais avec code de départ (`template/.ai/config.yml.jinja`) | sept verts | six `WOULD_MISS` ; `engine`, `tech-stack-presets`, `api-contract` et les 138 tests courts verts |
| Fichier quelconque supprimé sans commit (`MIGRATION.md`) | deux verts | `engine` et `tech-stack-presets` : `WOULD_MISS` ; verts une fois la suppression commitée |
| Entrée Git sans fichier (faux sous-module) | deux verts | mêmes deux `WOULD_MISS`, même cause |
| `.gitattributes` ajouté à la racine (fins de ligne Windows) | deux verts | `engine` : `WOULD_MISS` ; `tech-stack-presets` vert |
| Poste : `GOFLAGS=-mod=vendor` | — | `api-contract` et `go-api` : `WOULD_MISS` |
| Poste : autre version de `flutter`, même `dart` | — | `flutter-app` : `WOULD_SKIP`, mais deux volets sautés au lieu d'un |

La variable inexistante n'est pas la faute de syntaxe mise à part plus haut : elle ne casse qu'une combinaison, qu'aucun
test déclarant `cadre-agents` ne rend (`engine` et `tech-stack-presets` ne rendent jamais de projet en anglais).

**Vrais rouges rejoués** : `a3914190` (`starter.mk`, `engine` rouge), `bfd34e64` (référentiel de sécurité, `expo-app` rouge),
`9e583ee3` (règle .NET–React, `tech-stack-presets` rouge), `29015796` (scripts du cadre, un bloc non réappliqué dans
`knowledge.sh`). Écartés : `37c75754`, changement voulu et non une panne ; les deux audits ; `3c35cf76`, `aaaa8754`,
`61818c65` (ménage de Git) et `535e10f9` (différences entre postes), qui ne viennent pas du modèle. Aucun vrai rouge d'un
test long venu de `cadre-agents` n'a été trouvé parmi les corrections relevées.

### Dépendances oubliées et corrections (faites le 2026-12-20)

Les quatre corrections ci-dessous, proposées le 2026-12-19, ont été acceptées et faites « au plus simple » le
2026-12-20 ; résultat au paragraphe suivant. Le texte d'origine est gardé.

1. **`cadre-agents` pour les sept tests qui ne le déclarent pas.** Ils rendent tout `template/`. Proposé : le déclarer
   partout, donc un seul ensemble pour les neuf. Le gain estimé de l'étape 3 tombe alors de 42 % à environ 29 %, soit
   l'empreinte large (7 h 20 au lieu de 6 h 02). Autre voie, à prouver : faire rendre par `engine` toutes les
   combinaisons des sept autres. Avec `AIC_STARTER_LIVE=1`, le contrôle des secrets lit aussi ce module : un secret
   factice dans `.ai/index.md` y est signalé (commande de contrôle jouée seule, volet réel non rejoué).
2. **Dépôt entier pour `engine` et `tech-stack-presets`** (`test-starter-engine.sh:242`, `test-tech-stack-presets.sh:502`) : ils
   recopient tous les fichiers du dépôt et s'arrêtent sans message si l'un d'eux n'est pas un fichier ordinaire (supprimé
   sans commit, lien cassé, dépôt imbriqué). C'est aussi un faux rouge aujourd'hui. Proposé : ne recopier que les
   fichiers des modules.
3. **Étiquette de version** : `engine` lit `v[0-9]*`, sa déclaration dit `v*`. Une étiquette comme `vnext` cacherait une
   nouvelle version (constaté avec les deux commandes Git, sans jouer le test). Proposé : `plus=tag:v[0-9]*`.
4. **Poste** : `flutter` manque à la liste des outils, et les réglages de Go (`GOFLAGS`, `GOTOOLCHAIN`…) aux variables de
   l'empreinte. Proposé : les ajouter.

**Non prouvé** : les volets réels (`AIC_STARTER_LIVE=1`), les autres réglages du poste (configuration Git personnelle,
caches, réseau) et Windows. `engine` s'arrête à la première erreur : chaque casse groupée n'a pas été vue rouge une à une.

**Refaire les essais** (43 min de calcul ; écart assumé à « suite complète » : neuf tests longs, plus les tests courts pour la
seule casse « anglais ») :

```bash
git clone . ../essai && cd ../essai && git checkout 1b8b0ea0
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=maintenance.auto GIT_CONFIG_VALUE_0=false
caffeinate -d bash tests/run-unit-tests.sh tests/unit/test-starter-*.sh tests/unit/test-tech-stack-presets.sh  # vert d'abord
rm MIGRATION.md   # une casse par copie, puis relancer la même commande et lire WOULD_MISS
```

Les copies de chaque casse ont été dupliquées de la copie verte, mémoire du dernier vert comprise ; chaque signal obtenu
prouve que l'empreinte était identique. Copie réduite : un dépôt neuf avec les seuls fichiers que
`git ls-files` rend pour les motifs des modules déclarés, le lanceur, la liste, le script du test et sa colonne « En plus ».

### Correction du registre (2026-12-20)

**Le registre est fiable pour ce qui a été essayé, avec une limite connue et trois réserves.** Limite : les variables
d'environnement non surveillées (`STARTER_YQ`), acceptée le même jour. Réserves : volets réels (`AIC_STARTER_LIVE=1`), Windows, et
configuration Git personnelle (`~/.gitconfig`, que l'empreinte ne lit pas). Aucun autre rouge oublié ; les trois modules
restent dans le mécanisme, mais les neuf tests les déclarent tous. Étape 3 toujours non décidée.

| Panne essayée | Étape 2 (2026-12-19) | Après correction |
|---|---|---|
| Variable inexistante lue seulement en anglais (`cadre-agents`) | six `WOULD_MISS` | six rouges, aucun signal |
| Fichier supprimé sans commit, faux sous-module, lien cassé | `engine`, `tech-stack-presets` : `WOULD_MISS` | deux verts, deux `WOULD_SKIP` |
| `.gitattributes` à la racine (fins de ligne Windows) | `engine` : `WOULD_MISS` | même passage : deux verts, deux `WOULD_SKIP` |
| `GOFLAGS=-mod=vendor` | `api-contract`, `go-api` : `WOULD_MISS` | deux rouges, aucun signal |
| Autre version de `flutter` | `WOULD_SKIP` trompeur | aucun signal |
| Étiquette `vnext` | nouvelle version cachée | vue (contrôle rapide) |
| Modifications sans rapport (README, fiche, script de `.ai`, test court), `copier.yaml` et `.gitmodules` à la racine | neuf `WOULD_SKIP` | neuf verts, neuf `WOULD_SKIP` |
| Étiquettes `v999.*` déjà posées dans le dépôt (`tech-stack-presets`) | non essayé | vert, `WOULD_SKIP` |
| `STARTER_YQ=none`, réglage lu par `template/starter.mk` (`engine`) | non essayé | `WOULD_MISS` : **limite acceptée**, non corrigée |

Les passages après correction sont de vrais tests longs, sauf la ligne notée « contrôle rapide ». Ils viennent de la version
corrigée d'avant « Tout surveiller », dont l'empreinte surveille les mêmes éléments que la version retenue. Deux pannes
(fichier supprimé, `.gitattributes`) ont aussi été rejouées ensuite, avec les mêmes contrôles verts (18 et 18) et les mêmes
volets sautés (16 et 0) que la référence. Le rouge de `STARTER_YQ=none` est compris : sans lecteur YAML, la conformité du
projet rendu échoue.

**Le registre reste utile** : deux passages de suite sur le même contenu donnent encore les neuf `WOULD_SKIP`, lancés
directement ou relancés comme le fait `check-baseline-regression.sh` (un bash qui change de dossier) ; ce script n'exporte
aucune variable. Prouvé par contrôles rapides, pas par deux suites complètes.

**Relevés perdus d'une session à l'autre : constat prouvé, corrigé le 2026-12-20.** « Tout surveiller »
mettait presque tout l'environnement dans l'empreinte : 59 variables comptées sur 71 dans une session. Une seule variable
sans rapport en plus changeait l'empreinte, et `SSH_AUTH_SOCK` change à chaque ouverture de session du poste : les relevés
étaient perdus et le registre n'annonçait presque rien. Non établi : la variable précise qui différait lors du premier
essai entre deux sessions. Décision du mainteneur, le même jour : « Accepter la limite » (règle 2 ci-dessus). Après
correction, deux vrais tests longs rejoués depuis une autre session, avec une variable en plus, gardent leur `WOULD_SKIP` ;
`UV_*`, `GOFLAGS` ou une autre version de `flutter` le font perdre (journal du 2026-12-20). La mémoire
reste propre à chaque copie de travail : une copie neuve part toujours sans relevé.

### Étape 3 — intention, non décidée

Se servir du registre pour choisir les tests longs. Rien ici n'autorise à le coder, et chaque usage demande une décision
du mainteneur. **Préalable : lever la limite des variables non surveillées** (règle 2, exemple `STARTER_YQ`) ; sans cela, un
test sauté pourrait cacher un rouge.

- **travail courant** : une commande qui liste les tests longs concernés, à la place d'un choix de l'agent ;
- **livraison** : sauter les tests longs prouvés et déjà verts sur la même empreinte. Cet usage contredit la règle
  actuelle (`.ai/workflows/quality-gate.md` : suite complète sans allègement). Il faudrait d'abord modifier cette règle,
  `quality/allegement-regles-fin-de-tache`, `quality/review-evidence-gate` (`check-baseline-regression.sh`) et
  `workflow/aic-release`.

Souhaits déjà exprimés par le mainteneur le 2026-12-19, à reprendre alors :

- tout relancer pour une version majeure ou sur demande, sans suite périodique ;
- un fichier sans module connu fait tout lancer. À revoir alors : appliquée à la lettre, cette règle fait jouer les neuf
  tests longs pour une simple modification de documentation (26 commits sur 65 ne touchent pas au modèle) ;
- **fausse alerte : avancer si elle est prouvée.** Un script rejoue trois fois un test court rouge et avance si les
  trois sont verts, si le test ne cite aucun fichier modifié et s'il n'a pas donné de fausse alerte depuis 30 jours.
  Un test long rouge, ou tout autre cas, arrête. Avancer après un rouge change aussi la règle de livraison : d'ici
  là, un rouge reste bloquant ;
- un rouge parmi les tests choisis fait lancer aussitôt les tests longs sautés ;
- sauter reste une option explicite de l'appelant, jamais le comportement par défaut ; le développement autonome
  garde la suite entière.

### Critères d'acceptation (étape 1)

- Le lanceur joue les mêmes tests qu'avant, avec ou sans liste de tests, et rend la même ligne finale et les mêmes codes.
  Aucune option ne permet de sauter ou de choisir un test d'après le registre.
- Deux suites d'affilée sur le même contenu : la seconde joue tout et donne un `WOULD_SKIP` pour chacun des neuf
  tests longs verts et non sautés.
- Chaque ligne du tableau des règles a son cas de test, dont un test à trois modules avec un seul module modifié.
- Changer un octet d'un module retire le `WOULD_SKIP` des tests qui le déclarent, et d'eux seuls.
- Ajouter ou retirer un outil de la liste commune, changer sa version ou la rendre illisible retire le `WOULD_SKIP` des
  neuf tests ; de même pour une variable `AIC_STARTER_*`, `PERF_*` ou `UV_*` et pour un réglage de Go. Une autre variable ne
  le retire pas : une nouvelle session du poste garde les `WOULD_SKIP`.
- Aucune valeur surveillée n'apparaît sur la sortie, dans une trace `bash -x`, dans les journaux ni dans la mémoire.
- Un contrôle compare la liste commune aux outils vérifiés au départ par les neuf scripts, et signale tout oubli.
- Modifier une fiche de documentation, un script de `.ai/scripts` ou un test court garde les `WOULD_SKIP`.
- Un test rouge, interrompu ou sauté en entier n'est jamais mémorisé et n'efface pas le dernier vert.
- Sans dépôt Git, ou si la mémoire est illisible ou non inscriptible, la suite tourne normalement, sans signal du registre.

### Périmètre, limites et points ouverts

- **Périmètre** : AI Context d'abord, les neuf tests longs en premier ; le registre ignore les autres tests.
  Projets utilisateurs : suite possible et optionnelle, après mesure d'un vrai projet ; rien à livrer dans ce lot.
- **Saturation du poste** : non traitée. Dans la suite de 3 806 s du 2026-12-18, les tests les plus
  lents n'étaient pas, pour la plupart, les neuf tests longs.
- **Fichiers touchés par l'étape 1** : `tests/run-unit-tests.sh`, les neuf tests longs (leur déclaration),
  `tests/test-modules.conf` et `tests/unit/test-run-unit-tests.sh`. Aucun fichier livré aux projets.
- **Hors de ce lot** : les journaux de `check-baseline-regression.sh`, laissés dans le dossier temporaire et disparus le
  2026-12-18 (cause non établie), et `--reuse`, sans limite de durée. Ce script relève de
  `quality/review-evidence-gate` et il est livré aux projets.
- **Ordre** : étape 1, puis étape 2, puis étape 3, chacune sur son propre accord (tableau « Portée décidée »).

## Comportement attendu

- `bash tests/run-unit-tests.sh` : une ligne `PASS|FAIL <nom> <durée>s` par test, le journal
  complet de chaque test rouge (la CI ne publie pas le dossier des journaux), puis
  `UNIT_TESTS: <ok|fail> total=<n> passed=<n> failed=<n> jobs=<n> duration=<s>s logs=<dossier>`.
- `--jobs=N` (défaut : `AI_CONTEXT_TEST_JOBS`, sinon le nombre de cœurs), `--logs=<dossier>`
  (neuf ou vide), `--quiet`, et une liste de tests pour un sous-ensemble ; les chemins relatifs
  sont résolus depuis le répertoire de l'appelant, les tests sont lancés depuis la racine du dépôt.
  Code 126 quand la suite n'a pas pu être lancée (argument invalide, `--jobs` hors de 1 à 256,
  test introuvable, tests homonymes, dossier de journaux non vide ou non inscriptible, `xargs`
  absent ou en échec sans qu'aucun test n'ait démarré, `GIT_CONFIG_COUNT` illisible) : `check-baseline-regression.sh`
  le lit comme une suite non exécutée (`inconclusive`), jamais comme un rouge comparable à la base.
- Ordre de départ : les tests de `LONG_TESTS` d'abord, dans l'ordre de la liste, puis les autres
  dans l'ordre de la sélection ; les lignes par test restent dans l'ordre de la sélection.
- Signaux, affichés avant la ligne finale, même avec `--quiet`, sans effet sur le code de sortie :
  `SLOW <nom> <durée>s (seuil <s>s)` pour un test plus long que `AI_CONTEXT_TEST_SLOW_SECONDS`
  (défaut 300 ; valeur non entière : code 126) ;
  `DOCKER_LEFTOVERS: containers=+<n> networks=+<n> volumes=+<n> : <noms>`
  quand des objets Docker apparus pendant la suite sont encore là à la fin, avec leurs cinq
  premiers noms pour reconnaître d'un coup d'œil un projet rendu par un test. Le relevé Docker se
  fait sur la suite complète seulement ; `AI_CONTEXT_TEST_DOCKER_CHECK=1` le force sur un
  sous-ensemble, `=0` le coupe. Sans Docker, aucun relevé ;
  `TIMEOUT <nom> <durée>s (limite <s>s)` pour un test arrêté par la limite de durée, en plus de sa ligne `FAIL` avec
  `rc=124` ; la raison est écrite à la fin de son journal. Un test qui rend lui-même 124 n'a pas ce signal ;
  `WOULD_SKIP`, `WOULD_MISS` et `REGISTRY_INVALID` pour les tests longs du registre (§ Lot 3, « Sortie du lanceur »).
- Arrêt d'un test (limite ou interruption) : SIGTERM à tous ses processus, nettoyage du test joué, puis SIGKILL à ce
  qui reste après la grâce. La grâce vaut aussi pour un descendant qui nettoie encore alors que le test a déjà rendu la
  main : le lanceur l'attend avant de conclure. Il n'attend pas la fin de la grâce quand tout est déjà arrêté.
- `bash tests/smoke-test.sh` n'appelle plus aucun `tests/unit/*.sh`.
- Le journal de branche de `check-baseline-regression.sh` montre désormais les tests exécutés et
  leur nombre (il était vide : l'ancienne commande jetait toute sortie).

## Contrats

- Sortie `UNIT_TESTS:` en dernière ligne, machine-lisible ; codes 0 (vert), 1 (un test rouge),
  126 (suite non lancée), 130 / 143 / 129 (interrompue).
- `AI_CONTEXT_TEST_MAX_SECONDS` (1800) et `AI_CONTEXT_TEST_GRACE_SECONDS` (30) : entiers positifs, sinon code 126 ;
  de même pour `AI_CONTEXT_TEST_AUDIT_MAX_HOURS` (24).
- `quality.full_test_cmd: 'bash tests/run-unit-tests.sh'` dans `.ai/project/config.yml`.

## Validation

- `tests/unit/test-run-unit-tests.sh` : un rouge parmi des verts rend la suite rouge, sorties par
  test conservées (stdout et stderr), test interrompu compté rouge, exécution réellement simultanée
  (deux tests qui s'attendent), suite non lançable en 126 et lue `inconclusive` par
  `check-baseline-regression.sh`, aide depuis un sous-répertoire, homonymes et dossier non vide refusés, arrêt des
  descendants sur SIGTERM (y compris un descendant sourd à SIGTERM), câblage de `full_test_cmd` et absence d'appel unitaire dans le smoke.
- `tests/unit/test-check-baseline-regression.sh` : le cas SIGINT exige l'arrêt sur le signal
  (130) ; avec l'ancien lancement il échoue (code 1 obtenu : le script a fini seul), ce qui prouve
  qu'il était vide ; il passe en 9 s en lancement direct comme sous le lanceur en arrière-plan.
- `tests/unit/test-run-unit-tests.sh`, cas 10 à 12 : avec une seule tâche, les tests nommés dans
  `LONG_TESTS` partent d'abord et dans l'ordre de la liste ; chaque nom de la liste désigne un
  test existant, sans doublon ni recoupement avec `SERIAL_TESTS` ; un test plus long que le
  seuil est signalé (aussi avec `--quiet`) sans rougir la suite, un test rapide ne l'est pas,
  un seuil invalide donne 126 ; avec un faux `docker`, un conteneur et un volume laissés par un
  test sont comptés et nommés, rien n'est signalé sans reste, ni sur un sous-ensemble sans
  réglage ; l'aide recopie l'en-tête jusqu'à sa dernière ligne et décrit tous les signaux.
- `tests/unit/test-run-unit-tests.sh`, cas 8 ter et 11 bis : un nettoyage de 4 s va au bout après une interruption ; un test
  figé est arrêté, rouge, nommé et nettoyé sans toucher les autres ; un descendant sourd à SIGTERM et séparé de son
  parent est tué après la grâce ; un test arrêté qui rend 0 reste rouge ; le nettoyage d'un descendant va au bout après
  la fin du test ; un processus créé pendant ce nettoyage est arrêté après la grâce ; réglages invalides en 126.
- `tests/unit/test-run-unit-tests.sh`, cas 13 et 14 : chaque critère d'acceptation de l'étape 1 du lot 3, sur des dépôts
  jetables avec le vrai lanceur, la vraie liste, les vraies déclarations, de faux tests et de faux outils ; puis la vraie
  liste elle-même (neuf tests, aucun chemin sans fichier, aucun outil oublié).
  Les faux outils sont des liens vers un seul fichier : macOS contrôle chaque programme neuf à son premier lancement, un à
  la fois pour tout le poste, et 180 fichiers faisaient échouer ces cas à côté d'autres tests longs (journal du 2026-12-20).
- `tests/unit/test-run-unit-tests.sh`, cas 4 quater : dans un test lancé par le lanceur, le réglage
  `maintenance.auto` vaut `false`, un commit ne lance aucune maintenance (trace de git), un commit
  témoin qui la rallume en lance bien une, et un réglage posé par l'appelant est gardé. Sans le
  réglage du lanceur, trois de ces vérifications échouent.
- Mesures avant/après chronométrées : worklog.

## Risques

- Un test futur qui écrirait dans le dépôt ou dans un chemin fixe partagé avec un autre test
  casserait la suite de façon intermittente : l'inscrire dans `SERIAL_TESTS` ou l'isoler.
  Deux tests utilisent un chemin `/tmp` fixe qui leur est propre
  (`test-feature-markdown-indexes.sh`, `test-build-feature-index-robust.sh`) : sans collision dans
  une suite, à isoler s'ils sont un jour lancés deux fois en même temps.
- `test-context-relevance.sh` déplace le journal `.ai/.context-relevance.jsonl` du dépôt vers un
  fichier temporaire sans jamais le remettre en place (défaut antérieur, non corrigé ici) : le
  journal local de pertinence est perdu à chaque exécution de la suite.
- Sous Git Bash (Windows), le `kill` sur un groupe de processus n'est pas vérifié ; à défaut le
  lanceur arrête `xargs` seul (À vérifier, la CI Windows est indicative).
- Une exécution parallèle a échoué une fois sur `test-adverse-review.sh` (cas « TFVC : écriture du
  reviewer détectée », `intacte` au lieu de `modifiee`), jamais reproduit ensuite (douze
  exécutions). Cause non établie. Un rouge intermittent reste un rouge : `check-baseline-regression.sh`
  rejoue alors la base, il ne passe jamais pour vert.
- Lanceurs imbriqués (seul cas : `test-run-unit-tests.sh`, qui lance le lanceur sur des tests
  factices pendant environ 3 s) : chacun a son propre groupe de processus ; une interruption de la
  suite pendant cette fenêtre peut laisser un test factice vivre jusqu'à 60 s (réserve de la
  passe adverse, acceptée).
- La limite de durée ne répare pas Docker : elle borne l'attente. Sur un poste très chargé ou avec les volets réels
  (`AIC_STARTER_LIVE=1`), un test sain peut la dépasser : relever `AI_CONTEXT_TEST_MAX_SECONDS`.
- Un processus qu'un test place lui-même dans un autre groupe (`set -m`) n'est pas arrêté par le lanceur : le test doit
  le faire dans son nettoyage. C'était déjà le cas à l'interruption.
- Un arrêt par SIGKILL du lanceur lui-même ne laisse aucun nettoyage : les restes Docker sont alors à retirer à la main.
- Un test qui tue son lanceur peut arrêter `xargs` : les tests non lancés n'ont pas de code et sont
  comptés rouges, jamais verts.
- Tant que la base de comparaison ne contient pas `tests/run-unit-tests.sh`, une branche rouge
  donne `BASELINE: inconclusive reason=commande-introuvable-base` : la commande est lue sur la
  branche et rejouée sur la base (constaté le 2026-10-05 pendant la mise au point). Effet
  transitoire, qui disparaît quand ce lot est dans la base ; une branche verte n'est pas touchée.
- La durée de la suite est bornée par le test le plus long. Ce test et sa durée changent avec
  le dépôt : `test-adverse-review.sh` et environ 40 s à la création (82 tests, 2026-10-05) ;
  `test-starter-engine.sh` et environ 510 s le 2026-12-10 (143 tests, 16 tâches). La ligne
  `SLOW` du lanceur donne la valeur du jour ; la fiche ne promet pas de durée.
- `tests/smoke-test.sh` et `test-upgrade-v014-to-v1.sh`, lancés hors du lanceur, gardent la
  maintenance automatique : Copier y fait un commit dans son propre clone quand le dépôt a un delta,
  puis son nettoyage peut échouer (« Directory not empty »). Les deux tolèrent déjà ce message et
  vérifient ensuite le résultat de la mise à jour. Leur commentaire accuse Python 3.14 ; la mesure du
  2026-12-19 désigne plutôt la maintenance de git (journal).
- Les tests longs partent ensemble et se disputent le processeur et Docker : chacun dure un peu
  plus que lancé seul (mesures au worklog). `LONG_TESTS` est tenue à la main : à relever quand
  la ligne `SLOW` change.
- `DOCKER_LEFTOVERS` compare l'état de Docker avant et après : une autre session du poste qui
  crée ou garde un conteneur pendant la suite produit un signal sans que la suite y soit pour
  rien. Constaté dès la première mesure (2026-12-10) : trois suites sur trois ont signalé un ou
  deux conteneurs `testcontainers` d'un autre projet du poste, alors que le dépôt n'en utilise
  aucun. D'où les noms dans le signal : un reste de la suite porte le nom d'un projet rendu
  (`proj-…`). Le signal ne dit pas quel test a laissé l'objet ; les listes avant et après sont
  conservées dans le dossier des journaux.
- Relevé du registre : un fichier hors des modules dont un test dépendrait n'est vu que par un `WOULD_MISS`. C'est sans
  effet tant que tous les tests sont joués. L'étape 2 en a trouvé plusieurs, corrigés le 2026-12-20 ; restent non prouvés
  les volets réels, Windows et la configuration Git personnelle (§ « Correction du registre »).
- L'empreinte ne suit que les variables `AIC_STARTER_*`, `PERF_*`, `UV_*` et les réglages de Go : un autre réglage
  (`STARTER_YQ`) peut tromper le registre. Limite acceptée, à lever avant toute décision sur l'étape 3.
- Un `.DS_Store` créé par le Finder sous `template/` est ignoré par Git : il suffit à couper le relevé des neuf tests,
  sans message.

## Cross-refs

- `quality/smoke-test` (décision « pas de tests unitaires dans le smoke »).
- `quality/review-evidence-gate` (`check-baseline-regression.sh`, `--reuse`).
- `quality/ci-guard` (workflows).
- Cadrage : décision 18 de `workflow/dev-autonome-revue-par-debat` (dépôt bob-cadrage).

## Historique / décisions

- 2026-10-05 : création et livraison sur `perf/gate-rapide` (PR empilée sur
  `feat/aic-dev-preconditions-et-conventions`).
- 2026-12-10 : lot 2 du cadrage `.docs/frames/2026-12-10-allegement-suite-complete.md` : tests
  longs en tête de file (`LONG_TESTS`), signaux `SLOW` et `DOCKER_LEFTOVERS`, promesse de durée
  (« ~40 s ») retirée des risques.
- 2026-12-19 : lot 3 décidé, non codé (§ Lot 3) : registre « module → tests » pour les neuf tests longs, étapes 1 et 2.
  Il remplace une mémoire à empreinte large, acceptée puis abandonnée le même jour. Après trois relectures croisées
  bloquantes, ces deux étapes ne font que relever et prouver ; choisir ou sauter des tests n'est qu'une intention (étape 3).
- 2026-12-19 : limite de durée par test (`TIMEOUT`, code 124) et 30 s de nettoyage au lieu de 2 s, après un blocage de
  Docker qui a retenu une suite 1 h 53.
- 2026-12-19 : étape 1 du lot 3 codée : relevé du registre (`WOULD_SKIP`, `WOULD_MISS`, `REGISTRY_INVALID`), liste
  `tests/test-modules.conf`, déclaration dans les neuf tests longs. Aucun test sauté ni choisi.
- 2026-12-19 : maintenance automatique de git coupée pour toute la suite ; fin des clones de Copier en
  échec au hasard dans `test-tech-stack-presets.sh` et `test-starter-engine.sh`.
- 2026-12-19 : étape 2 du lot 3 faite : registre pris en défaut, module `cadre-agents` refusé, deux autres modules prouvés hors
  volets réels. Corrections proposées, non décidées ; étape 3 non commencée.
- 2026-12-20 : registre corrigé sur accord du mainteneur : les neuf tests déclarent tout le modèle, `engine` et
  `tech-stack-presets` ne recopient plus que `copier.yml` et `template/`, étiquette `v[0-9]*`, `flutter` et réglages de Go
  surveillés. Un nouveau rouge oublié (`STARTER_YQ=none`) a d'abord conduit à « Tout surveiller » (empreinte sur tout
  l'environnement), retiré le même jour : les relevés se perdaient d'une session à l'autre. Décision du mainteneur :
  « Accepter la limite » (§ Lot 3, règle 2). Étape 3 non commencée, bloquée par cette limite.
- 2026-12-22 (lot 2 du registre des relectures, porteur `quality/review-evidence-gate`) : le lanceur pose pour toute la
  suite un registre des relectures et un `XDG_STATE_HOME` jetables, dans le dossier des journaux, même quand l'appelant en
  a choisi un : aucun test n'écrit ni ne lit le registre du poste. Contrôle ajouté à `test-run-unit-tests.sh`.
- 2026-12-25 : les trois tests les plus longs lancent ensemble leurs parties indépendantes (`tests/lib/parallele.sh`,
  `AI_CONTEXT_TEST_INNER_JOBS`, 4 par défaut) ; aucun contrôle retiré. Mesures : journal.
- 2026-12-27 : lot 4, contrôles GitHub allégés (§ Lot 4). La suite complète passe du poste à GitHub, dans ce dépôt seulement.
