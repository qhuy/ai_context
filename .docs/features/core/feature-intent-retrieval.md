---
id: feature-intent-retrieval
scope: core
title: Récupération des fiches par intention
keywords:
  - retrouver une fiche
  - recherche par mots-clés
  - point d'entrée intent
  - fiche introuvable
  - capitalisation de connaissance
status: active
depends_on:
  - core/index-contract-v2
  - core/feature-index-cache
  - workflow/pre-turn-reminder
touches:
  - .ai/scripts/features-search.sh
  - template/.ai/scripts/features-search.sh.jinja
  - .docs/features/core/feature-intent-retrieval.md
  - .docs/features/core/feature-intent-retrieval.worklog.md
  - tests/unit/test-features-search.sh
  - tests/unit/test-features-search-quality.sh
  - tests/fixtures/features-search-golden.json
  - tests/bench-features-search-keywords.sh
touches_shared:
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - .ai/scripts/build-feature-index.sh
  - template/.ai/scripts/build-feature-index.sh.jinja
  - .ai/scripts/features-for-path.sh
  - template/.ai/scripts/features-for-path.sh.jinja
  - .ai/scripts/resume-features.sh
  - template/.ai/scripts/resume-features.sh.jinja
  - .ai/scripts/check-features.sh
  - template/.ai/scripts/check-features.sh.jinja
  - .ai/scripts/pre-turn-reminder.sh
  - template/.ai/scripts/pre-turn-reminder.sh.jinja
  - .ai/schema/feature.schema.json
  - template/.ai/schema/feature.schema.json
  - .ai/index.md
  - template/.ai/index.md.jinja
  - .ai/scripts/aic.sh
  - template/.ai/scripts/aic.sh.jinja
  - tests/unit/test-build-feature-index-contract.sh
  - tests/unit/test-feature-index-freshness.sh
  - tests/unit/test-features-for-path-session-dedup.sh
  - tests/unit/test-pre-turn-reminder-compact.sh
  - tests/unit/test-surface-manifest.sh
  - tests/smoke-test.sh
  - docs/variables.md
  - docs/upgrading.md
  - CHANGELOG.md
  - .docs/FEATURE_TEMPLATE.md
  - template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: true
    observability: false
progress:
  phase: review
  step: "candidat v1.1.3 : quality gate propre, 61/61 unitaires, smoke et benchmark 922 verts"
  blockers: []
  resume_hint: "attendre la confirmation explicite du commit ; publication, tag et updates consommateurs restent séparés"
  updated: 2026-08-26
type: feature
---

# Récupération des fiches par intention

## Résumé

`.ai/index.md` annonce deux déclencheurs de chargement des fiches feature — « l'intent ou les
paths ». Seul le déclencheur `paths` est outillé (`features-for-path.sh`). Cette feature outille le
déclencheur `intent` pour qu'une fiche existante soit retrouvée quand l'utilisateur formule sa
demande en vocabulaire métier, sans connaître ni le chemin ni l'id.

## Objectif

Supprimer le coût de ré-investigation d'un sujet déjà documenté. Une session neuve doit pouvoir
retrouver la fiche pertinente à partir des mots de l'utilisateur, par un mécanisme prescrit, pas par
une déduction d'agent sur la proximité lexicale d'un id.

## Périmètre

### Inclus

- Indexation de `title` (déjà requis par le schema, jusqu'ici jeté à l'indexation) et d'un champ
  optionnel `keywords` dans `.ai/.feature-index.json`.
- `features-search.sh` : recherche par mots sur id, title et keywords, pendant `intent` de
  `features-for-path.sh`.
- Classement par formulation individuelle, égalités complètes prioritaires, alias techniques
  atomiques (`COMP`, `PAN`, `BIL_SPORT`, `TVA1`) et combinaison bornée d'une ancre structurelle
  (`title` ou `id`) avec un seul keyword.
- Seuil de couverture explicite pour les requêtes multi-termes, sans pénaliser les recherches à un
  seul terme.
- Fraîcheur cohérente de l'index : manifeste de chemins dans le témoin volatil, snapshot avant/après
  scan et refus explicite d'un ancien index si une reconstruction requise échoue.
- Inventaire pre-turn compact sans titres, plafonné à 20 fiches et sélectionné en round-robin par
  scope sans focus ; un focus explicite réactive les titres détaillés.
- Prescription explicite du point d'entrée intent dans la section *On Demand* de `.ai/index.md`.
- Nudge de rédaction : le modèle crée `keywords: []` et `check-features.sh` avertit tant que
  l'auteur n'a pas renseigné le vocabulaire métier ou retiré explicitement la clé.
- Parité runtime/template sans changement du snapshot de clés du contrat public d'index.

### Hors périmètre

- Recherche sémantique ou embeddings : le mécanisme reste lexical et déterministe.
- Extension du hook `PreToolUse` aux outils de lecture : ne résout pas le premier message, où aucun
  path n'est encore connu.
- Activation du knowledge hub : hors sujet pour la récupération de fiches feature.
- Rédaction rétroactive de `keywords` sur toutes les fiches existantes : le champ est optionnel et se
  remplit à la touche.

## Comportement attendu

- `bash .ai/scripts/features-search.sh <mots>` évalue séparément l'id, son alias underscore, le
  titre, le scope et chaque keyword. Pour chaque keyword pris isolément, il évalue aussi
  `title + keyword` et `id + keyword` lorsque les deux parties apportent au moins un terme distinct.
  Aucun candidat ne contient deux keywords : des symptômes indépendants ne se cumulent pas.
- Une égalité normalisée avec un keyword complet reçoit 10 000 points, avec un titre 9 500, avec
  un id 9 000 et avec un scope 8 500. Hors égalité complète : terme couvert 100 points, token exact
  20, sous-chaîne 1, couverture complète 200 ; bonus de source 40/30/20/0 pour
  keyword/titre/id/scope. La sous-chaîne reste donc un fallback faible.
- Les égalités sont départagées par score, nombre de termes couverts, nombre de tokens exacts,
  puis `scope` et `id` en ordre lexical. Deux fiches portant explicitement la même formulation
  restent une ambiguïté assumée et déterministe.
- Une fiche est retenue si sa meilleure formulation couvre au moins un terme significatif normalisé
  distinct pour une requête à un terme, sinon `ceil(nombre_de_termes_distincts / 2)`. Ainsi une
  couverture de `1/4` est rejetée, tandis qu'une recherche légitime mono-terme et les requêtes
  courtes à deux termes restent possibles.
- Les termes normalisés sont dédupliqués avant le calcul : répéter un même mot ne peut pas augmenter
  artificiellement `matched`, `terms` ni satisfaire le seuil de couverture.
- Tous les statuts sont cherchés par défaut, `done` compris. `--status active,draft` restreint.
- Les diacritiques latin-1 courants sont repliés : `telechargement` et `téléchargement` matchent
  le même haystack.
- Les termes de deux caractères ou moins matchent un mot entier ; l'underscore est conservé dans
  les tokens, donc `BIL_SPORT` ne se décompose pas en termes génériques. Les tirets et underscores
  sont équivalents pour l'égalité normalisée d'un identifiant complet.
- Avec `yq` + `jq`, une fiche dont `keywords` est mal typé est bloquée par `check-features.sh`.
  Le fallback sans `yq` bloque au moins les scalaires et types non-string inline évidents.
  L'indexeur normalise avec warning et le consommateur ignore défensivement toute valeur résiduelle
  fautive : les autres fiches restent cherchables.
- Un `keywords: []` explicite reste valide et produit un warning de décision ; l'absence de la clé
  reste silencieuse pour préserver les fiches existantes.
- L'inventaire injecté par `pre-turn-reminder.sh` affiche au plus 20 ids sans titre par défaut. Il
  trie scopes et ids, puis prend une fiche par scope et par tour avant de recommencer ; les petits
  scopes restent donc représentés sous une limite globale. Le reminder pointe vers la recherche
  intentionnelle pour le reste. Avec `--focus=<scope>` ou `AI_CONTEXT_FOCUS=<scope>`, les titres
  détaillés sont affichés sur la sélection focalisée.

## Invariants

- L'index reste la seule source : aucune lecture du corps markdown des fiches, aucun listing de
  dossiers, aucun `rg` à l'aveugle.
- L'index est frais seulement si son témoin existe, contient exactement le jeu courant des chemins
  canoniques et si aucune fiche n'est plus récente que le témoin.
- Le témoin est créé avant le scan, enrichi du manifeste de chemins avant lecture, puis publié
  uniquement si les checksums et chemins avant/après sont identiques. Trois changements consécutifs
  font échouer le build sans remplacer l'index ni son témoin précédents.
- Un consommateur qui détecte un rebuild requis n'utilise jamais l'ancien index si le rebuild
  échoue ; `features-search`, `features-for-path`, `resume-features` et `pre-turn-reminder` partagent
  cette décision.
- `keywords` est optionnel : une fiche sans `keywords` reste valide, indexable et trouvable par son
  titre.
- Une violation de type sur `keywords` dégrade uniquement le rappel de la fiche fautive, jamais le
  service de recherche complet.
- La recherche est lexicale et déterministe : deux exécutions sur le même index donnent le même
  classement.
- Une combinaison de signaux contient exactement une ancre `title` ou `id` et un seul keyword ;
  chaque partie doit augmenter la couverture de l'union.
- Le seuil de confiance est dérivé uniquement du nombre de termes significatifs normalisés
  distincts : `1` pour une requête mono-terme, sinon `ceil(n/2)`.
- Tout keyword déclaré doit retrouver sa propre fiche dans le top 5 par défaut. Une égalité exacte
  unique vise le top 1 ; une formulation explicitement partagée expose l'ambiguïté.

## Contrats

- Les champs `title` et `keywords` ont été ajoutés en v1.1.0 comme évolution MINOR. Le correctif
  candidat v1.1.3 n'ajoute aucune clé publique : `schema_version` reste `"1"` et le snapshot de
  `tests/unit/test-build-feature-index-contract.sh` doit rester inchangé.
- `features-search.sh` sort en code 0 si au moins une fiche matche, 1 sinon : utilisable en garde
  dans un script appelant.
- La sortie JSON interne conserve `score`, `matched`, `terms`, `exact_terms` et `match_kind` ;
  `terms` compte les termes significatifs normalisés distincts. Elle expose en plus
  `required_matches`, `coverage`, `candidate_sources`, `matched_keyword` et `confidence` pour
  expliquer le seuil et le signal gagnant. La route restant interne, ces ajouts ne modifient pas la
  surface CLI stable.
- `.ai/.feature-index.checked` reste gitignoré et reconstructible. Son contenu devient un tableau
  JSON trié de chemins canoniques ; ce sidecar interne évite d'ajouter une clé au contrat public
  `.ai/.feature-index.json`, dont `schema_version` reste `"1"`.
- Pour les listes block-style supportées, le fallback sans `yq` doit produire les mêmes
  `title`/`keywords` que le chemin `yq`, apostrophes comprises — d'où
  `extract_text_scalar_awk` / `extract_text_list_awk`, qui ne strippent que les quotes englobantes,
  là où `extract_scalar_awk` reste réservé aux valeurs kebab-case.
- La route `aic search` reste classée `interne` et non contractuelle jusqu'à mesure du rappel sur un
  corpus consommateur. Le point d'entrée prescrit et stable pendant l'expérimentation est le script
  `bash .ai/scripts/features-search.sh <mots>`.

## Décisions

- **Enrichir l'index plutôt qu'étendre le hook `PreToolUse` aux outils de lecture.** Le hook ne se
  déclenche qu'avec un chemin déjà connu ; il ne peut donc pas servir de point d'entrée au premier
  message d'une session.
- **Ne pas passer par le knowledge hub.** `knowledge.sh search` fait un `contains` littéral et exige
  un hub qui n'existe pas dans les dépôts consommateurs ; il vise la connaissance publiée, pas les
  fiches feature.
- **Chercher tous les statuts par défaut.** La connaissance capitalisée vit dans les fiches `done`,
  que l'inventaire pre-turn masque ; les exclure reproduirait le trou que la feature comble.
- **Rester lexical, pas sémantique.** L'éthos du repo est bash/jq/yq sans dépendance ajoutée ; le
  rappel se paie en rédaction de `keywords`, pas en runtime.
- **Composer seulement une ancre et un keyword.** Le titre ou l'id apporte le sujet, un keyword
  apporte le symptôme ; agréger plusieurs keywords recréerait le cumul artificiel corrigé en
  v1.1.1.
- **Exiger la moitié arrondie au supérieur.** Le seuil `ceil(n/2)` coupe les résultats à un seul
  terme sur les requêtes longues tout en conservant le contrat mono-terme et les recherches à deux
  termes déjà utiles.

## Validation

- `bash tests/unit/test-features-search.sh` — recherche métier sur fiche `done`, repli des
  diacritiques, code 1 sans résultat, `--status`/`--limit`/`--json`, `keywords` scalaire et
  `[123]`, index pré-corrompu, nudge `keywords: []`, acronymes courts exacts seuls ou dans une
  requête mixte, et parité du fallback sans `yq`.
- `bash tests/unit/test-features-search-quality.sh` — invariant exhaustif de tous les keywords du
  corpus, corpus golden de paraphrases, intentions transverses à résultats multiples,
  correspondance exacte, composition titre + keyword, absence de cumul entre keywords, seuil de
  couverture, formulations dupliquées et régressions `droit COMP`, `suppression bloquée`,
  `BIL_SPORT`. La sortie sépare rappel top 1/top 5, ambiguïtés, égalités de score et résultats
  interdits absents ; une requête répétant trois fois le même terme verrouille la couverture
  distincte.
- `bash tests/unit/test-feature-index-freshness.sh` — ajout antidaté, suppression, renommage,
  modification concurrente avec nouvelle tentative, échec de rebuild avec index précédent et
  checkpoint après ajout d'un worklog non canonique ; la suppression du répertoire `features`
  complet publie un index vide si cette absence reste stable pendant les contrôles.
- `bash tests/bench-features-search-keywords.sh <corpus-git> <chemin-features>` — archive le `HEAD`
  du corpus dans un répertoire temporaire, exerce chaque keyword avec le vrai CLI candidat et échoue
  si le top 5, le top 1 des formulations uniques ou la présence au rang 1 d'une fiche propriétaire
  pour chaque formulation dupliquée régresse.
- `bash tests/unit/test-pre-turn-reminder-compact.sh` — 100 fiches actives réparties sur quatre
  scopes : limite globale, représentation multi-scope déterministe, inventaire sans titres et
  titres disponibles avec focus explicite.
- `bash .ai/scripts/check-features.sh --no-write` — type de `keywords` validé à l'écriture.
- `bash tests/unit/test-build-feature-index-contract.sh` — snapshot de clés inchangé et
  `schema_version` toujours égal à `"1"`.
- `bash tests/unit/test-build-feature-index-fallback.sh`,
  `bash tests/unit/test-build-feature-index-fallback-frontmatter.sh`,
  `bash tests/unit/test-build-feature-index-robust.sh` — non-régression du parseur après
  l'extraction de `extract_list_awk_raw`.
- `bash .ai/scripts/check-dogfood-drift.sh` — parité runtime/template.

### Mesures post-correctif du 2026-08-25

- Contexte du repo source, `bash .ai/scripts/measure-context-size.sh` : v1.1.0
  `1485` caractères (`371..495` tokens estimés) ; candidat v1.1.1 `1276`
  (`319..425`), soit `-209` caractères. Avec `AI_CONTEXT_SHOW_ALL_STATUS=1`,
  `7194` (`1798..2398`) devient `1765` (`441..588`).
- Fixture de 100 fiches actives, via
  `AI_CONTEXT_TEST_SOURCE_ROOT=/tmp/aic-v110-baseline AI_CONTEXT_MEASURE_ONLY=1 bash tests/unit/test-pre-turn-reminder-compact.sh`,
  puis le même test sur le
  candidat : mode global `9255 → 1563` caractères ; focus explicite inchangé à
  `9337` caractères.
- Recherche chaude sur le repo source, cinq appels chronométrés avec
  `/usr/bin/time -p bash .ai/scripts/features-search.sh --json 'recherche
  intentionnelle'` : médiane `0,06 s` en v1.1.0 et `0,08 s` sur le candidat.
  Le surcoût absolu de `0,02 s` paie le scoring séparé ; le contrôle de fraîcheur
  seul est mesuré à `0,02 s`.
- Copie isolée de `/Users/huy/Documents/dev/ticketing.apps` sous `/tmp`, indexée
  avec les scripts candidats : `122` fiches, `922` keywords ; chaque keyword a
  exercé le vrai CLI, avec `916/922` cibles en top 1 et `922/922` en top 5. Les
  trois régressions nommées retournent leur cible en premier avec
  `match_kind=exact_keyword`.

### Mesures du candidat du 2026-08-26

- Copie isolée du `HEAD` de `/Users/huy/Documents/dev/ticketing.apps`, obtenue par `git archive`
  puis indexée et interrogée avec les scripts candidats :
  `122` fiches et `922` keywords ; `916/922` occurrences au rang 1, `922/922` dans le top 5 et
  `910/910` keywords uniques au rang 1. Les `12` occurrences non uniques représentent exactement
  six formulations partagées par deux fiches. La commande, la provenance, les hashes candidats et
  la sortie brute sont consignés dans
  [l'annexe reproductible](feature-intent-retrieval.worklog.md#2026-08-26--annexe-reproductible-du-candidat-v113).
- Sur cette même copie, `suppression taux tva déjà utilisé` classe
  `back/ticketing-settings-vat-rates-api` au rang 1 avec `match_kind=title_keyword` ;
  `pays suppression bloquée` classe `product/countries` au rang 1. `suppression bloquée`,
  `droit COMP` et `BIL_SPORT` conservent `match_kind=exact_keyword`.
- Recherche chaude sur ce corpus, sept appels du vrai CLI chronométrés avec `/usr/bin/time -p` :
  médiane `0,31 s` sur le tag v1.1.2 et `0,32 s` sur le candidat, soit `+0,01 s` (`+3,2 %`)
  à la résolution de `10 ms`.
- Garde de fraîcheur après ajout d'un worklog non canonique, fixture de `71` fiches et trois lots de
  `50` appels : avant correctif, médiane `2,27 s` par lot (`45,4 ms/appel`) car le manifeste était
  rescanné ; après checkpoint, médiane `0,22 s` (`4,4 ms/appel`). Les séries brutes et la commande
  qui appelle directement `feature_index_is_fresh` sont dans la même annexe.
- Fixture reminder `32 back / 57 front / 4 product / 7 security` : `20` fiches affichées, réparties
  en `6 / 5 / 4 / 5`, pour `1575` caractères en mode global. Le focus détaillé reste séparé.

## Déploiement / rollback

- **Déploiement consommateur** : après publication seulement, appliquer
  `copier update --vcs-ref=v1.1.3 --conflict=rej` à `BOB.Cadrage` et `BOBV2`, puis reconstruire
  l'index
  (`bash .ai/scripts/build-feature-index.sh --write`). Aucun champ obligatoire ajouté, donc aucune
  fiche existante à migrer. `ticketing.apps` reste un corpus d'audit en lecture seule et n'est pas
  un consommateur à mettre à jour.
- **Effet immédiat sans rédaction** : la reconstruction adopte le témoin strict, le classement
  corrigé et l'inventaire compact ; les fiches et leurs `keywords` restent inchangés.
- **Rollback** : revenir au tag v1.1.2 par Git/Copier, puis reconstruire l'index. Les fiches portant
  des `keywords:` restent compatibles dans les deux sens.

## Risques

- Le focus explicite réactive volontairement les titres et peut donc être plus volumineux que
  l'inventaire compact global. C'est un coût local au travail focalisé, pas un coût payé à chaque
  tour sans intention explicite.
- La couverture métier reste dépendante des `keywords` rédigés. Le corpus golden
  verrouille les formulations connues et toutes ses valeurs déclarées, mais ne
  remplace pas l'observation continue des requêtes réelles d'un consommateur.
- La recherche reste lexicale : une fiche sans `keywords` métier et nommée d'après le code reste
  difficile à retrouver. Le champ est le remède, son remplissage est une discipline de rédaction.
- La prescription en prose peut être ignorée : la première fiche retouchée après livraison de la
  recherche n'a pas reçu ses `keywords`. Le modèle et le checker portent désormais un nudge
  mécanique et explicite, sans rendre le champ obligatoire pour les fiches existantes.

## Historique / décisions

- 2026-08-26 — limites restantes de v1.1.2 reproduites : la meilleure formulation isolée perdait
  les intentions titre + symptôme, le filtre `hits > 0` acceptait une couverture `1/4`, la tranche
  globale du reminder pouvait ne montrer que `back`, et un worklog avançait durablement le mtime du
  scope. Décision PATCH v1.1.3 : candidats `title|id + un keyword`, seuil `ceil(n/2)`, round-robin
  par scope et checkpoint sûr du témoin après manifeste canonique inchangé. Le contrat public de
  l'index reste en schema `"1"`.
- 2026-08-26 — revue indépendante : les termes répétés contournaient le seuil de couverture et un
  root `features` supprimé rendait le snapshot vide incohérent. Les termes sont désormais uniques ;
  le checkpoint compare aussi la présence du root avant/après et accepte seulement son absence
  stable. Les deux cas ont une non-régression dédiée.

- 2026-08-25 — audit post-v1.1.0 : le principe des keywords est validé sur un consommateur mais
  quatre défauts sont prouvés puis verrouillés par tests discriminants : index silencieusement
  obsolète, formulations exactes noyées par fusion, absence de corpus versionné et rappel pre-turn
  surdimensionné. Décision PATCH : conserver la recherche lexicale et le contrat JSON public,
  déplacer le manifeste de chemins dans le sidecar ignoré, scorer la meilleure formulation et
  plafonner l'inventaire sans focus.
- 2026-08-25 — gate finale : 61/61 tests unitaires et smoke complet passent dans une copie Git
  propre du candidat ; contrôles structurels, docs strictes, couverture 121/121, fraîcheur staged
  et worktree, dogfood et cohérence release sont verts. La fiche reste en review jusqu'à décision
  de commit/publication du PATCH v1.1.1.

- 2026-08-20 — constat remonté depuis un dépôt consommateur au template `v1.0.1-6-g06bbbbc` :
  `.ai/index.md` annonce « l'intent ou les paths », seul `paths` est outillé. Vérifié sur HEAD
  `06bbbbc`.
- 2026-08-20 — après review contradictoire, la route `aic.sh search` reste disponible mais classée
  `interne`, hors manifeste stable, jusqu'à une mesure de rappel non circulaire sur corpus réel.
- 2026-08-20 — robustesse : `keywords` scalaire reproduit un plantage jq global ; le checker le
  bloque désormais, l'indexeur le normalise avec warning et le consommateur se protège d'un ancien
  index. Les acronymes courts utilisent une égalité de token.
- 2026-08-20 — arbitrage : enrichir l'index (`title` déjà présent dans toutes les fiches mais jeté à
  l'indexation, plus `keywords` optionnel) et prescrire `features-search.sh`, plutôt qu'étendre le
  hook aux outils de lecture ou activer le knowledge hub.
- 2026-08-21 — retour contradictoire : la feature `session-injection-dedup` précédait ce commit dans
  l'historique Git, mais sa première retouche postérieure a bien ignoré la prescription. Décision :
  conserver `keywords` optionnel et ajouter un nudge mécanique (`keywords: []` dans le starter,
  warning tant que la décision n'est pas prise), puis verrouiller les cas scalaire, `[123]` et index
  déjà corrompu dans le test de recherche.
