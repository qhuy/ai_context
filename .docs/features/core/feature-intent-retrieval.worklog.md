# Worklog — core/feature-intent-retrieval

## 2026-08-20 — création

- Constat remonté depuis un dépôt consommateur (template `v1.0.1-6-g06bbbbc`) : `.ai/index.md:59`
  annonce « si l'intent ou les paths matchent une feature », mais aucun outil ne couvre `intent`.
- Vérifié sur HEAD `06bbbbc` : inventaire pre-turn limité à id+status
  (`pre-turn-reminder.sh:107-109`), index sans champ de texte libre
  (`build-feature-index.sh:168`), hook `features-for-path.sh` borné à `Write|Edit|MultiEdit`
  (`.claude/settings.json:28`), `knowledge.sh search` en `contains` littéral sur un hub absent
  (`knowledge.sh:152`).
- Fait décisif : `title` est déjà requis par `.ai/schema/feature.schema.json` et présent dans toutes
  les fiches du corpus initial — il est simplement jeté à l'indexation.
- Arbitrage retenu : enrichir l'index (title + keywords) et prescrire un `features-search.sh`,
  plutôt qu'étendre le hook aux outils de lecture ou activer le knowledge hub.
- next : implémenter l'indexation, le script de recherche, la prescription contrat et la parité template.

## 2026-08-20 — implement / index enrichi, recherche par intention, contrat aligné

- `build-feature-index.sh` (+ template) indexe `title` et `keywords`. Le chemin `yq` lit 9 scalaires
  au lieu de 8 ; le fallback awk passe par deux extracteurs dédiés au texte libre,
  `extract_text_scalar_awk` et `extract_text_list_awk`, parce que `extract_scalar_awk` strippe
  toutes les quotes — il transformait « Conditions d'exposition » en « Conditions dexposition » et
  faisait perdre le mot à la recherche. `extract_list_awk` a été scindé en `extract_list_awk_raw`
  (parsing) + variante historique (strip agressif) pour ne rien changer aux valeurs techniques.
- `keywords` ajouté au schema (`additionalProperties: true` déjà en place, donc rollback sans casse).
- `features-search.sh` (+ template) : recherche lexicale sur id/title/keywords/scope, tous statuts
  par défaut, repli des diacritiques, `--json`/`--status`/`--limit`, code 1 sans résultat.
  Bug corrigé en cours de route : `contains(.)` en jq réévalue `.` sur l'input du pipe, donc chaque
  terme matchait toujours — capture explicite `. as $t` requise.
- `pre-turn-reminder.sh` (+ template) affiche le titre par feature et pointe vers la recherche pour
  les fiches masquées ; `.ai/reminder.md` (fr + en) porte la prescription à chaque tour ;
  `.ai/index.md` (+ template) documente les deux points d'entrée et l'usage de `keywords`.
- `aic.sh search` exposé ; alias `features-search` retiré pour garder une route publique unique.
- Contrats gelés mis à jour : snapshot de clés (`test-build-feature-index-contract.sh`) et manifeste
  de surface (`test-surface-manifest.sh`), routes + clés + types. MINOR sans bump de
  `schema_version`, conformément à la politique du script.
- Validation : `tests/unit/*.sh` 56/56 PASS ; `tests/smoke-test.sh` PASS (3 assertions d'inventaire
  réalignées sur le nouveau format `id (status)`) ; quality gate phase 1 verte
  (shims, skills-parity, agent-config, ai-references, features --no-write, feature-docs --strict,
  coverage --strict 116/116, dogfood-drift) ; `measure-context-size` 1368 chars.
- next : mesure de reprise côté dépôt consommateur après `copier update` — vérifier que la fiche
  cible ressort sur une requête métier, puis renseigner `keywords:` sur les fiches à fort rappel.

## 2026-08-20 — corrections après review contradictoire

- Intent : préserver la recherche globale face à une fiche `keywords` mal typée, éliminer les faux
  positifs sur acronymes courts et éviter de figer une route publique avant preuve terrain.
- Fichiers/surfaces : `features-search.sh`, `build-feature-index.sh`, `check-features.sh`, leurs
  miroirs template, `test-features-search.sh`, `aic.sh` et le manifeste de surface.
- Décision : défense en profondeur (`check-features` bloque, builder normalise avec warning,
  consommateur ignore une valeur résiduelle) ; égalité de token pour les termes de deux caractères
  ou moins ; `aic search` reclassé `interne` jusqu'au benchmark consommateur.
- Validation ciblée : test recherche et manifeste de surface PASS ; gates complètes à relancer
  après réconciliation documentaire.
- Mesure fraîche dans `/private/tmp/ai-context-feature-intent-hardening` après les dernières éditions :
  68 fiches avec titre, 1 avec `keywords` non vides ; surcharge des titres 86 octets pour les 2
  fiches visibles et 3651 octets tous statuts ; sorties pre-turn complètes 1370/7175 octets. Commandes
  reproductibles consignées dans la section Risques de la fiche.
- Next : mesurer le rappel top-1/top-3 sur des requêtes figées avant rédaction des `keywords`.

## 2026-08-20 — handoff product réconcilié, entrée en review

- Intent : fermer le faux blocage de freshness sur les schémas génériques avant la gate finale.
- Fichiers/surfaces : frontmatter de `product/product-portfolio-loop`, ses deux schémas partagés et worklog associé.
- Décision : le scope product reste `done` ; les schémas passent de `touches` à `touches_shared`, car l'ajout générique de `keywords` ne change aucun contrat de portfolio.
- Validation : `check-feature-freshness.sh --staged --strict` PASS ; wrapper `check-commit-features.sh` avec message `feat(core)` PASS.
- Next : quality gate complète et review finale du delta ; mesure de rappel consommateur maintenue comme risque de rollout.

## 2026-08-20 — corrections de review finale

- Finding usage : une requête mixte comme « problème UI » supprimait `UI` dès qu'un terme de plus
  de deux caractères existait. La tokenisation garde désormais tous les termes utiles, avec les
  mêmes mots vides et l'égalité de token pour les acronymes courts.
- Risque performance : la validation de `keywords` avait ajouté un fork `jq` par fiche. Sa
  projection validée/normalisée rejoint le `jq` existant des scalaires, sans nouveau fork par fiche.
  Trois runs après la dernière correction mesurent 2,52 s, 2,54 s et 2,48 s (`/usr/bin/time -p`) : le temps
  historique de juillet n'est pas un baseline causal comparable, donc aucun gain temporel revendiqué.
- Robustesse de l'optimisation : le flux des scalaires passe d'un découpage par ligne à un Record
  Separator non-blanc. Une fixture `title` avec saut de ligne prouve que la projection `keywords`
  ne décale pas les champs et que la fiche reste indexée/retrouvable sous Bash 3.2.
- Validation : test discriminant requête mixte, contrats index, fallback, robustesse et dogfood drift
  PASS ; freshness et smoke final à relancer après staging.

## 2026-08-20 — gate finale verte, feature maintenue en review

- Validation complète sur l'état stagé : `tests/smoke-test.sh` PASS ; `git diff --cached --check`
  PASS ; freshness `--staged --strict` et `--worktree --strict` PASS ; `check-features.sh
  --no-write` PASS ; `check-feature-docs.sh --strict core/feature-intent-retrieval` PASS ; couverture
  stricte 116/116, 0 orphelin ; dogfood drift et miroir runtime/template PASS.
- Le garde-fou de commit accepte `feat(core): retrouve les fiches par intention`. La mesure finale
  du contexte pre-turn est de 1304 caractères, soit environ 326 à 434 tokens sans `tiktoken`.
- Le smoke d'un worktree propre nécessite actuellement la présence du dossier ignoré
  `docs/benchmarks/runs` pour le self-check benchmark. Le dossier a été créé localement avant le run ;
  l'hypothèse implicite du harness est préexistante et reste hors du scope primaire de cette feature.
- Décision : GO technique pour commit, sans passage à `done`. La route `aic search` reste interne et
  le rappel top-1/top-3 doit encore être mesuré sur des requêtes consommateur figées avant enrichissement
  des `keywords`.
- Next : exécuter ce benchmark consommateur, puis décider de stabiliser ou d'ajuster le point d'entrée.

## 2026-08-21 — challenge Claude : adoption et preuve de robustesse

- Intent : traiter les signaux valides du retour sans accepter sa prémisse chronologique erronée.
- Preuve de séquence : `6e814c0` (`session-injection-dedup`) est parent de `d6820de`; la feature
  n'a donc pas été créée après. En revanche, `2caf478` l'a retouchée après sans `keywords`, et la
  requête `coût contexte doublon budget tokens` ne la retrouvait pas.
- Décision adoption : conserver le champ optionnel, ajouter `keywords: []` dans le starter et un
  warning de décision dans `check-features`; enrichir immédiatement la fiche témoin avec son
  vocabulaire métier. Pas de heuristique fragile visant à deviner un « id code-name ».
- Décision contrat : ajouter `keywords` à l'énumération du frontmatter optionnel dans les deux
  templates, qui pointent déjà vers le schéma formel.
- Décision preuve : étendre `test-features-search.sh` aux fixtures `keywords: billet` et
  `keywords: [123]`, puis injecter ces deux formes dans un index déjà construit pour exercer la
  défense du consommateur. Le fallback sans `yq` signale aussi ces deux formes évidentes ; le
  contrat documente désormais sa portée au lieu de promettre un parseur YAML complet.
- Validation ciblée : `bash tests/unit/test-features-search.sh` PASS après implémentation.
- Next : lancer les checks core, dogfood et la quality gate avant proposition de commit.

## HANDOFF — core -> product/workflow (2026-08-21)

- Feature source : `core/feature-intent-retrieval`.
- Status : accepté dans le cadre du « go » utilisateur ; traçabilité documentaire uniquement.
- Contexte : `.docs/FEATURE_TEMPLATE.md` est couvert directement par plusieurs features historiques,
  et la freshness stricte exige leurs worklogs même quand leur comportement ne change pas.
- Fichiers touchés : worklogs `product/product-portfolio-loop` et
  `workflow/feature-granularity`.
- Travail restant : aucun dans ces scopes ; constater que `keywords` n'altère ni la boucle produit
  ni la règle de granularité.
- Contrats / décisions : aucun contrat product ou workflow modifié ; le comportement appartient au
  scope `core` et à `core/feature-mesh`.
- Risques : taxe de sur-couverture persistante sur le starter, déjà visible dans
  `check-touches-breadth.sh`.
- Validation attendue : `check-feature-freshness.sh --staged --strict` puis retour au scope `core`.
- Resume hint : poursuivre la gate et ne pas ouvrir de chantier product/workflow dans ce lot.

## 2026-08-21 — gate finale verte après handoff

- Fait : validation complète du durcissement `keywords`, du cas d'usage
  `session-injection-dedup` et du comportement défensif du consommateur face à un index déjà
  corrompu.
- Vérifié : `tests/unit/test-features-search.sh` passe ; les 57 scripts unitaires passent ;
  `tests/smoke-test.sh` passe après création du répertoire ignoré attendu
  `docs/benchmarks/runs` ; contrôles structurels, fraîcheur staged stricte, dérive dogfood et
  couverture documentaire passent (`117/117`, aucun orphelin).
- Vérifié : la requête `coût contexte doublon budget tokens` classe désormais
  `core/session-injection-dedup` en tête avec `5/5` termes reconnus.
- Vérifié : aucun nouveau diagnostic ShellCheck ; le seul `SC2034` sur `start_ts` dans
  `build-feature-index.sh` est déjà présent dans la révision de base.
- Décision : GO technique pour proposer le commit. La fiche reste en `review` tant que le
  benchmark d'usage du consommateur n'est pas consolidé.
- Risque restant : `keywords` reste volontairement optionnel et non bloquant ; son adoption doit
  être suivie par la mesure plutôt que forcée sur toutes les fiches.
- Next : obtenir la confirmation explicite du commit, puis intégrer le lot avec les commits de
  veille déjà préparés.

## 2026-08-25 — audit post-v1.1.0 et tests discriminants

- Base corrigée : tag publié `v1.1.0` (`a78fead`). Le checkout pré-release local a été avancé en
  fast-forward avant intégration des correctifs ; les trois modifications utilisateur préexistantes
  sont restées hors du lot.
- Tests rouges prouvés avant correction : absence de manifeste/snapshot cohérent ; `BIL_SPORT` hors
  top 5 dans le corpus synthétique à égalités artificielles ; rappel de 100 fiches actives à 9 255
  caractères sans borne.
- Décision ranking : scorer chaque id/titre/scope/keyword isolément, bonus massif aux égalités
  normalisées, conserver `_` dans les tokens techniques et n'utiliser la sous-chaîne qu'à poids 1.
- Décision fraîcheur : ne pas ajouter de clé à l'index public. Le sidecar
  `.feature-index.checked` porte le manifeste des chemins ; `cksum` avant/après verrouille un
  snapshot cohérent et le rebuild est retenté au plus trois fois.
- Décision contexte : sans focus, 20 ids maximum et aucun titre ; un focus explicite rend les titres
  détaillés disponibles.

## HANDOFF — core -> workflow/quality (2026-08-25)

- Statut : accepté par la demande utilisateur, qui inclut explicitement le rappel pre-turn, les
  consommateurs de fraîcheur et les gardes de pertinence.
- Fichiers partagés : `pre-turn-reminder.sh`, `resume-features.sh`, `features-for-path.sh`,
  `tests/smoke-test.sh` et leurs miroirs/tests associés.
- Contrat : aucun changement de scope primaire ; le comportement de recherche reste porté par
  `core/feature-intent-retrieval`. Les worklogs propriétaires reçoivent uniquement la trace de
  l'impact partagé.
- Risques : le focus détaillé peut être plus volumineux que le rappel global compact ; choix voulu,
  local à une intention explicite.

## 2026-08-25 — mesures finales avant quality gate

- Provenance baseline : archive locale du tag publié `v1.1.0` (`git archive v1.1.0`) extraite sous
  `/tmp`, jamais le checkout de travail. `measure-context-size.sh` donne `1485` caractères par
  défaut et `7194` avec `AI_CONTEXT_SHOW_ALL_STATUS=1` ; la fixture 100 actives donne `9255` sans
  focus et `9337` avec focus.
- Mesure candidate ré-exécutée après la dernière édition runtime : `1276` caractères par défaut,
  `1765` tous statuts ; fixture 100 actives `1563` sans focus et `9337` avec focus. Les bornes
  tokens restent des estimations caractères/4..caractères/3 car `tiktoken` n'est pas installé.
- Latence chaude source, cinq appels `/usr/bin/time -p bash .ai/scripts/features-search.sh --json
  'recherche intentionnelle'` : v1.1.0 `0.06, 0.06, 0.07, 0.07, 0.06 s` ; candidat après
  factorisation des normalisations `0.08, 0.08, 0.09, 0.09, 0.08 s`. La garde de fraîcheur seule
  coûte `0.02 s` sur trois répétitions.
- Preuve consommateur en lecture seule : copie de `ticketing.apps/docs/features` sous `/tmp`, puis
  build et recherche avec les scripts candidats. Corpus : `122` fiches, `922` keywords, aucune
  formulation exacte portée par plus de cinq fiches. Résultat exhaustif : top 1 `916/922`, top 5
  `922/922`. `droit COMP`, `suppression bloquée` et `BIL_SPORT` classent respectivement
  `ticketing-settings-competitions`, `countries` et `ticketing-settings-sports` en premier avec
  `match_kind=exact_keyword`.
- Compatibilité locale observée : `/bin/bash` = GNU Bash `3.2.57(1)-release`, `jq` =
  `jq-1.7.1-apple`; les tests ciblés exercent aussi le fallback sans `yq`.

## 2026-08-25 — quality gate finale

- Première inspection : NO-GO documentaire sur un faux placeholder de commande, deux nouveaux
  tests orphelins et deux propriétaires historiques non tracés. Corrections limitées aux fiches,
  `touches:` et worklogs ; aucun changement runtime après ce verdict intermédiaire.
- Deuxième inspection complète : `check-shims`, parité skills, config agents, références,
  `check-features --no-write`, docs strictes, couverture, fraîcheur worktree/staged,
  `check-touches-breadth`, dogfood et `git diff --cached --check` passent ; couverture
  `121/121`, zéro orphelin. L'advisory historique sur les globs partagés reste non bloquant.
- Suite propre : clone local jetable du HEAD, application du delta staged, commit uniquement dans
  `/tmp`, puis `tests/unit/*.sh` donne `UNIT_SUMMARY total=61 failed=0` et
  `tests/smoke-test.sh` termine par `smoke-test PASS`.
- Upgrade Copier : le checkout réel échoue avant update car le dossier utilisateur ignoré
  `.claude/worktrees/xenodochial-wilbur-4db4ce` est interprété comme un submodule sans
  `.gitmodules`. Le même test dans le candidat propre passe les scénarios git par défaut et gemini
  legacy ; aucun fichier du worktree préexistant n'a été déplacé ou supprimé.
- Cohérence release : `check-release-coherence.sh` confirme v1.1.0 comme dernière version publiée ;
  `[Unreleased]`, `PROJECT_STATE.md` et `docs/upgrading.md` recommandent v1.1.1 comme PATCH.
- Verdict : GO technique sans commit, conformément à la demande utilisateur. Message proposé :
  `fix(core): fiabiliser la recherche intentionnelle`.

## 2026-08-26 — limites v1.1.2 corrigées

- Fait : le scorer conserve les bonus exacts et ajoute, pour chaque keyword pris séparément, des
  candidats `title + keyword` et `id + keyword`. Une union n'est admissible que si l'ancre et le
  keyword augmentent chacun la couverture ; aucun candidat ne contient deux keywords.
- Fait : une requête mono-terme exige une correspondance ; une requête de `n > 1` termes exige
  `ceil(n/2)`. La sortie JSON expose `required_matches`, `coverage`, `candidate_sources`,
  `matched_keyword` et `confidence`.
- Fait : le reminder sans focus sélectionne ses 20 fiches en round-robin par scope ; le témoin de
  fraîcheur est checkpointé après une mutation non canonique seulement si le manifeste exact et les
  gardes de concurrence restent inchangés.
- Vérifié : tests ciblés recherche, qualité, reminder, fraîcheur, contrat d'index et dérive dogfood
  passent. Les tests rouges pré-correctif reproduisaient respectivement l'absence d'explication JSON,
  l'absence du scope `front` et le scan de manifeste répété après worklog.
- Vérifié : copie isolée en lecture seule du HEAD de `ticketing.apps` — `122` fiches, `922`
  keywords, `916/922` au rang 1, `922/922` dans le top 5 et `910/910` formulations uniques au rang
  1. `suppression taux tva déjà utilisé` et `pays suppression bloquée` classent leur cible au rang 1.
- Vérifié : les termes de requête sont dédupliqués avant scoring et calcul du seuil ; le test
  `terme terme terme` interdit de contourner la couverture et verrouille la sémantique distincte de
  `terms`.
- Vérifié : sept recherches chaudes sur ce corpus donnent une médiane de `0,31 s` en v1.1.2 et
  `0,32 s` sur le candidat. Après un worklog non canonique, trois lots de 50 gardes passent d'une
  médiane pré-correctif de `2,27 s` à `0,22 s` sur le candidat.
- HANDOFF accepté `core -> workflow/pre-turn-reminder` : la limite et le format restent propriétaires
  du scope workflow ; seul l'algorithme de sélection équilibrée est modifié.
- Risque restant : le seuil de moitié arrondie est volontairement lexical ; des synonymes absents des
  fiches nécessitent toujours un keyword métier. Le surcoût médian mesuré est de `0,01 s` et le
  nombre de candidats croît avec le nombre de keywords de chaque fiche.
- Next : exécuter le quality gate dans une copie Git propre, puis proposer le commit et la
  publication v1.1.3 sans créer de tag ni mettre à jour de consommateur.

## 2026-08-26 — annexe reproductible du candidat v1.1.3

### Provenance

- Repo source et lieu d'exécution : `{dépôt}/`.
- Baseline publiée : commit/tag v1.1.2
  `7200c8238074c5e44e3279ac5d640a3c0ed94f9c`.
- Corpus d'audit, lu exclusivement par `git archive HEAD` :
  `{dépôt consommateur}/` au commit
  `501a972033bb7065e5e1a5367ec088adc36b083e`. Aucun fichier de ce dépôt n'a été écrit.
- Hashes SHA-256 du runtime candidat mesuré : `_lib.sh`
  `a799345b0eeea10ad23d1703cf72a20f062013d7f9130794c35db72a2b1153f9`,
  `features-search.sh`
  `dd2483f07c26a6dd18501dd8cb0d2095215217619eabf3ef661a4867b3b4aaa1`,
  `pre-turn-reminder.sh`
  `6b0a84bf4f03c4b66be860e8bf93ffd74ead22c776ea04eae88785075025c2f2`.
- Hash SHA-256 du benchmark versionné :
  `ba7c69ed88ffd8962562e27109ebd74a8f9f4c8d3270627097fa925ff29217c8`.

### Benchmark exhaustif des keywords

Commande exacte depuis le repo source :

```bash
bash tests/bench-features-search-keywords.sh \
  {dépôt consommateur}/ docs/features
```

Le script archive le commit du corpus dans un `mktemp`, copie le runtime candidat, construit
l'index puis appelle le vrai CLI avec `--limit 5` pour chacune des 922 occurrences. Sortie brute :

```text
INTENT_KEYWORDS_BENCH corpus_commit=501a972033bb7065e5e1a5367ec088adc36b083e features=122 total=922 top1=916/916 top5=922 unique_top1=910/910 duplicate_queries=6 duplicate_occurrences=12 search_failures=0
```

Le dénominateur top 1 vaut `910` formulations uniques + `6` formulations dupliquées : chaque
formulation partagée conserve ainsi une de ses fiches propriétaires au rang 1, et ses deux
propriétaires restent dans le top 5.

### Coût chaud du vrai CLI

Les deux copies temporaires contiennent le même `git archive` du corpus au commit ci-dessus. La
baseline reçoit les scripts du commit v1.1.2 ; le candidat reçoit les hashes listés plus haut. Dans
chaque copie, après `build-feature-index.sh --write`, la commande exacte est :

```bash
AI_CONTEXT_DOCS_ROOT=docs \
  bash .ai/scripts/features-search.sh --json 'suppression bloquée' >/dev/null
for run in 1 2 3 4 5 6 7; do
  /usr/bin/time -p env AI_CONTEXT_DOCS_ROOT=docs \
    bash .ai/scripts/features-search.sh --json 'suppression bloquée' >/dev/null
done
```

Sorties brutes `real`, dans l'ordre :

```text
v1.1.2    0.31 0.31 0.31 0.31 0.30 0.31 0.31
candidat  0.33 0.32 0.31 0.32 0.31 0.32 0.33
```

Médianes : `0,31 s` et `0,32 s`, soit `+0,01 s` (`+3,2 %`) à la résolution de 10 ms.

### Coût de la garde de fraîcheur après un worklog

Deux fixtures séparées sont créées par `git archive 7200c823...` avec `.docs/features`, la
config, le schéma, `_lib.sh` et `build-feature-index.sh`. Le candidat remplace ensuite ces deux
scripts par les versions courantes. Dans chaque fixture : build initial, copie d'une fiche vers un
nouveau nom `*.worklog.md`, puis trois exécutions exactes de :

```bash
/usr/bin/time -p bash -c '
  . .ai/scripts/_lib.sh
  n=0
  while [ "$n" -lt 50 ]; do
    feature_index_is_fresh \
      "$PWD/.docs/features" \
      "$PWD/.ai/.feature-index.json" \
      "$PWD/.ai/.feature-index.checked" \
      "$PWD" || exit 1
    n=$((n + 1))
  done
'
```

Sorties brutes :

```text
v1.1.2    real 2.14   real 2.48   real 2.27
candidat  real 0.26   real 0.21   real 0.22
```

Les deux index contiennent `71` fiches. Après la mesure, le répertoire de scope reste plus récent
que le témoin en v1.1.2, mais plus sur le candidat : le checkpoint a donc supprimé les rescans
répétés sans modifier le manifeste. Médianes : `2,27 s` et `0,22 s` par lot de 50.

### Reminder équilibré

Commande et sortie brutes depuis le repo source :

```text
$ bash tests/unit/test-pre-turn-reminder-compact.sh
default_chars=1575 focused_chars=5998
✅ test-pre-turn-reminder-compact PASS
```

La fixture impose `32 back / 57 front / 4 product / 7 security` ; les 20 ids globaux se répartissent
en `6 / 5 / 4 / 5` par sélection round-robin déterministe.

## 2026-08-26 — quality gate final du candidat v1.1.3

- Fait : le delta propre a été appliqué et stagé sous
  `/tmp/aic-release-final.58DH39/repo`, clone local du HEAD. Les trois changements utilisateur
  préexistants (`README.md`, `docs/veille/WATCH_PROMPT.md`,
  `product/readme-positioning.worklog.md`) en sont exclus.
- Vérifié : fraîcheur staged stricte, shims, parité skills, configurations agents, références,
  structure et docs strictes, fraîcheur worktree, dogfood, cohérence release et
  `git diff --cached --check` passent. Couverture : `122/122`, zéro orphelin ; contexte pre-turn
  du repo source : `1276` caractères.
- Vérifié : boucle `tests/unit/*.sh` terminée par
  `UNIT_SUMMARY total=61 failed=0`, dont l'upgrade Copier v0.14 ; `bash tests/smoke-test.sh`
  termine par `smoke-test PASS`.
- Vérifié : benchmark exhaustif final `top1=916/916`, `top5=922`,
  `unique_top1=910/910`, six formulations dupliquées et zéro échec de recherche.
- Revue indépendante : revue code et revue documentation concluent toutes deux sans constat
  restant. L'advisory historique `check-touches-breadth` sur les globs partagés reste non
  bloquant et extérieur à ce lot.
- Verdict : **GO pour commit du patch candidat**, message proposé
  `fix(core): fiabiliser la recherche intentionnelle`. Aucun commit, tag, push ou
  `copier update` n'a été exécuté.
- Risque restant : le seuil demeure lexical et dépend de keywords métier correctement rédigés ; la
  latence médiane du vrai CLI augmente de `0,01 s` sur le corpus d'audit.
- Next : attendre l'autorisation explicite de commit. La publication v1.1.3 puis les updates de
  `BOB.Cadrage` et `BOBV2` requièrent des confirmations séparées.

## 2026-08-26 — autorisation de release v1.1.3

- L'utilisateur a donné le « go » pour le commit et la création d'un nouveau tag, tout en laissant
  la possibilité de corriger un dernier écart avant release.
- Deux audits indépendants n'ont identifié aucun correctif fonctionnel supplémentaire. Le seul
  écart technique préalable était l'identité Git locale `test <test@example.com>` ; elle est
  réalignée sur l'identité globale `qhuy <q-huy@hotmail.fr>` avant commit.
- Le correctif validé est figé par le commit `c8f8e2a` (`fix(core): fiabiliser la recherche
  intentionnelle`) avec exactement les 22 fichiers du clone de validation. Les modifications
  utilisateur de `README.md`, `docs/veille/WATCH_PROMPT.md` et
  `product/readme-positioning.worklog.md` restent hors commit.
- HANDOFF release : `PROJECT_STATE.md` est confié à `core/aic-surface-canonical`, le parcours
  downstream à `product/ai-context-stability-migration` et la trace du pilot à
  `workflow/aic-pilot`.
- Décision de périmètre : le tag local `v1.1.3` est autorisé ; aucun push et aucun `copier update`
  dans `BOB.Cadrage`, `BOBV2` ou `ticketing.apps` ne le sont par cette décision.

## 2026-09-07 — spec / cadrage du repli documentaire après review

- Intent : corriger les faux constats d'absence de documentation après recherche de métadonnées,
  à partir de l'incident BOB.Cadrage fourni par l'utilisateur. Reprendre cette feature ; conserver
  son id, son titre et ses dépendances, avec retour de `progress.phase` à `spec`.
- Décision humaine : « ok, go » après la review, pour intégrer les corrections au cadrage.
  Cette étape est documentaire ; aucun outil de repli, consigne runtime ou template n'est modifié.
- Fichiers modifiés : fiche `core/feature-intent-retrieval` et ce worklog. Le cadrage canonique est
  dans [Reprise 2026-09-07](feature-intent-retrieval.md#reprise-2026-09-07).
- Corrections intégrées : override de racines project-owned avec priorité par clé et `[]`
  explicite ; absence de `yq`/erreur YAML visible ; qualification erreur/vide dès le passage Mesh ;
  scénarios de résultat positif insuffisant, règle tardive et ancienne version ; remplacement
  prévu de la lecture obligatoire du dossier dans `feature-new`.
- Les choix locaux de racines appartiennent à `.ai/project/config.yml`, jamais au template.
  La racine principale reste celle que `_lib.sh` dérive de `AI_CONTEXT_DOCS_ROOT` avec défaut
  rendu par Copier. Le repli ne doit pas relire un autre `docs_root` dans le YAML.
- Les preuves consommateur citées restent attribuées à la demande utilisateur ; aucune nouvelle
  inspection de BOB.Cadrage n'est revendiquée. Les résultats historiques de tests restent dans
  leurs entrées datées et ne valent pas validation de la future implémentation.
- Validation prévue de cette écriture : index reconstruit, structure Feature Mesh, complétude
  stricte de la fiche, fraîcheur worktree et whitespace. Tests du futur comportement non exécutés.
- Doc Impact Decision : **C**. Contrat cible documenté, comportement livré identifié séparément.
- Next : préparer le plan d'implémentation, fixer les bornes et le protocole de validation,
  puis reprendre le HANDOFF ci-dessous. Aucun commit ni déploiement dans cette étape.

## HANDOFF — core -> workflow (2026-09-07)

- Feature source : `core/feature-intent-retrieval`.
- Status : **PENDING** — passation documentée, procédures du scope cible non modifiées.
- Cibles : `workflow/feature-granularity` et `workflow/aic-frame-external-reference` ;
  vérifier `workflow/intentional-skills` pour le raccourci de création dans `document-feature`
  et préserver `workflow/feature-new-approval-step`, qui couvre aussi le template de création.
- What delivered : cadrage corrigé, séquence Mesh → corps des fiches → autres documents,
  qualification des résultats, contrat des racines, matrice de validation.
- Fichiers touchés côté source : fiche et worklog uniquement.
- What next needs : adapter `feature-new`, les workflows `aic-frame` Claude/Codex et leurs
  templates pour chercher une fiche existante avant toute proposition de création. Remplacer
  le mandatory read du dossier par la recherche progressive et conserver le contrôle exact
  d'existence du chemin pour éviter une collision d'id. Vérifier et aligner le raccourci
  « aucun path ne matche ⇒ proposer une fiche » de `document-feature` et son template.
- Contrats / décisions : pas de duplication du moteur dans les skills, pas d'élargissement du
  Pack A, pas de listing ; score lexical distinct de suffisance ; rattachement documentaire
  dans les fiches propriétaires du scope `workflow` lors de leurs modifications.
- Risques : une consigne de création résiduelle peut court-circuiter la recherche commune ;
  une parité textuelle seule ne prouve pas le comportement agentique.
- Validation attendue : scénarios de fiche existante sous un autre id, collision exacte,
  résultat positif insuffisant, documentation suffisante sans lecture du code et ancienne
  version nécessitant une vérification ; parité skills, shims et rendu template.
- Blockers : aucun pour la passation documentaire. L'implémentation du contrat partagé et le
  protocole de rejeu restent à préparer côté `core` avant validation de bout en bout.
- Resume hint : lire la section Reprise 2026-09-07 de la fiche source ; préparer le plan
  d'implémentation et prendre en charge le HANDOFF explicitement, sans annoncer sa clôture.

## 2026-09-07 — validation du cadrage enregistré

- Relecture indépendante du delta : les quatre corrections sont présentes et le contrat cible
  est distinct du livré. La priorité a été précisée : clé projet, sinon clé générique, sinon `[]`.
- `bash .ai/scripts/check-features.sh --no-write` : PASS.
- `bash .ai/scripts/check-feature-docs.sh --strict core/feature-intent-retrieval` : PASS après
  reformulation de « fiche existante à compléter », détecté comme placeholder par le checker.
- `bash .ai/scripts/check-feature-freshness.sh --worktree --strict` : OK.
- `git diff --check -- .docs/features/core/feature-intent-retrieval.md .docs/features/core/feature-intent-retrieval.worklog.md` : OK.
- L'index est reconstruit avec `bash .ai/scripts/build-feature-index.sh --write` pour rendre la
  reprise `spec` et ses keywords retrouvables. Aucun test du repli non implémenté n'est revendiqué.
- Risque restant : jugement agentique de suffisance ; les traces prévues devront le vérifier.
  Next : plan d'implémentation, puis prise en charge explicite du HANDOFF `workflow`.

## 2026-09-07 — implémentation du repli lexical documentaire

- Autorisation : le `go` utilisateur qui suit le plan d'implémentation prend en charge le HANDOFF `core -> workflow` documenté ci-dessus.
- Runtime : ajout de `.ai/scripts/docs-search.sh` et de son template. Deux étages explicites (`features`, `other-docs`), recherche littérale OR, extraits avec lignes, ordre déterministe et bornes configurables.
- Résultats techniques : `matches`/0, `empty`/1, `error`/2 et `partial`/3. Les racines parcourues, problèmes et causes de troncature sont inclus dans le JSON ; la suffisance documentaire reste un jugement de l'agent.
- Configuration : `context.retrieval.additional_roots` vaut `[]` par défaut. La clé project-owned remplace la clé générique lorsqu'elle existe ; absence de clé projet, liste vide, forme invalide et absence de `yq` sont distinguées.
- Bornes retenues : 10 documents, 20 correspondances, 1 000 caractères par extrait, 12 000 caractères au total et deux lignes de contexte.
- HANDOFF workflow exécuté : `feature-new` ne lit plus le dossier des fiches et recherche avant de proposer ; `document-feature` ne court-circuite plus cette recherche ; les quatre copies `aic-frame` délèguent au contrat commun.
- Documentation : `.ai/index.md`, configurations, ownership, exemple d'overlay et `docs/variables.md` documentent les racines, les qualifications et la lecture progressive. Le Pack A reste inchangé.
- Tests ciblés PASS : `test-docs-search.sh`, `test-context-retrieval-guidance.sh`, `test-features-search.sh`, `test-surface-manifest.sh`, `test-template-jinja-raw-braces.sh`, `bash -n`, `shellcheck -S error` et `git diff --check`.
- Doc Impact Decision : **C**. Fiche core et worklogs propriétaires workflow actualisés. Le smoke complet, les checks de distribution et la quality gate restent à exécuter avant review/DONE.
- Next : compléter les notes de distribution, lancer smoke + quality gate, traiter toute régression et passer en review si tout est vert. Aucun commit ni update consommateur autorisé.

## 2026-09-07 — review et quality gate

- Revue applicative : **go avec réserves**, puis réserves corrigées. Une coupe d'extrait rend maintenant toute la recherche `partial` avec `max_excerpt_chars`; un document devenu illisible pendant l'extraction produit un diagnostic au lieu d'un extrait vide. Les dépendances CLI manquantes retournent le code fatal `2` annoncé.
- Relecture finale du contrat « corps des fiches » : les lignes du frontmatter des fiches canoniques sont filtrées et les extraits sont bornés au début du corps. Les worklogs et notes non canoniques sous `features` restent recherchables.
- `bash tests/unit/test-docs-search.sh`, `test-context-retrieval-guidance.sh` et `test-features-search.sh` : PASS après corrections.
- `bash tests/smoke-test.sh` : PASS. Le premier run avait échoué dans l'upgrade v0.14.0 à cause de `.claude/worktrees/` ignoré seulement localement ; `.gitignore` rend l'exclusion portable et le test ciblé puis le smoke complet passent sans override.
- Quality gate : `check-shims`, `check-skills-parity`, `check-agent-config`, `check-ai-references`, `check-features --no-write`, `check-feature-docs`, `check-feature-coverage` (126/126), freshness worktree, touches breadth et mesure du contexte passent. Advisory historique inchangé sur les touches partagées ; rappel mesuré à 1 356 caractères.
- `check-feature-docs.sh --strict core/feature-intent-retrieval`, `check-release-coherence.sh`, `check-dogfood-drift.sh`, `shellcheck -S error`, `bash -n` et `git diff --check` : PASS.
- Rerun final de `bash tests/smoke-test.sh` après le filtrage du frontmatter : PASS. Cette preuve couvre donc bien la version finale du moteur, y compris le contrat « terme présent uniquement dans le corps ».
- Décision : `progress.phase` passe à `review`, sans blocker. Doc Impact Decision **C** satisfaite. Aucun commit, tag, push ou update consommateur exécuté.
- Next : relire le delta final puis proposer le commit français si l'utilisateur souhaite livrer.

## 2026-09-07 — préparation de livraison

- Autorisation explicite reçue : « commit et push ».
- La relecture `aic-ship` a détecté des formulations de cadrage restées au futur dans la fiche alors que le frontmatter était déjà en `review`. Le résumé, la séquence, les surfaces et la prochaine action ont été réalignés sur l'implémentation réellement validée.
- Le commit et le push restent conditionnés à la gate finale sur le staging exact.
- HANDOFF `core -> product` exécuté dans `product/ai-context-stability-migration` pour la note d'upgrade ; les owners core des surfaces d'overlay, de configuration et de template ont reçu leur entrée de couverture.

## 2026-09-08 — fiabilisation du test sans dépendances optionnelles

- Les jobs Ubuntu de qualification v1.3.1 échouaient dans `test-docs-search.sh` avec « config invalide : code 0 attendu à 3 » : [check](https://github.com/qhuy/ai_context/actions/runs/34219482826/job/102038963551), [smoke](https://github.com/qhuy/ai_context/actions/runs/34219482823/job/102038963716). Les 565 cas du matcher compilé avaient passé dans ces mêmes jobs.
- Antériorité vérifiée : le commit `2dbb6db879115f37f5a2fe3209dc60223ba87574` échouait déjà au même endroit le 7 septembre : [check précédent](https://github.com/qhuy/ai_context/actions/runs/34122224928/job/101742656799), [smoke précédent](https://github.com/qhuy/ai_context/actions/runs/34122225133/job/101742657670).
- Cause : le test utilisait `PATH=/usr/bin:/bin` pour simuler l'absence de `yq`. Or l'image Ubuntu employée [installe `yq` dans `/usr/bin/yq`](https://github.com/actions/runner-images/blob/ubuntu24/20260831.293/images/ubuntu/scripts/build/install-yq.sh). La liste inline fournie est valide avec `yq` ; le retour `0` du runtime était correct, contrairement à l'attente du test censé exercer le fallback.
- Correction limitée au test : un sous-shell masque explicitement la détection de `yq` et `rg`, sans supposer leur emplacement. Le même YAML inline est aussi vérifié comme accepté lorsque `yq` est disponible, puis comme partiel lorsque le fallback est imposé. Le runtime, le template, les versions et les politiques de recherche restent inchangés.
- Reproduction locale : rendre un vrai `yq` visible par une fonction exportée malgré le PATH restreint reproduit l'échec initial. Après correction, `test-docs-search.sh` passe normalement et avec cette fonction exportée sous Bash 3.2.57 ; `bash -n`, `shellcheck -S error` et `git diff --check` passent.
- Constat distinct pour `quality/ci-guard`, sans modification dans ce delta : les jobs Windows échouent avant les tests (`yq: command not found`, code `127`), déjà sur le commit précédent. Les deux workflows déclarent Windows en `continue-on-error` ; cette dette de setup best-effort reste à traiter séparément. Aucune panne de facturation n'explique ces runs.

## 2026-09-08 — correctif des racines préfixées, des bornes en caractères et de l'aide

- Origine : audit du delta v1.3.0 → v1.3.2 en session Claude. `docs-search.sh` était identique à
  v1.3.0 ; trois défauts confirmés sur une fixture jetable, aucun sur le cas nominal.
- Défaut 1 : avec `AI_CONTEXT_DOCS_ROOT=./.docs`, le stage `other-docs` renvoyait la fiche
  `.docs/features/core/fiche.md` en plus de la note attendue ; sans `./`, seule la note. Cause :
  `register_root` normalisait le préfixe mais l'exclusion des fiches comparait le chemin brut
  `$AI_CONTEXT_FEATURES_DIR/*`. Vecteur réel : `docs_root` n'a pas de validateur dans `copier.yml`
  (question `docs_root`, type `str`) et alimente directement `_lib.sh`.
- Défaut 2 : en locale C (`LANG` vide, cas mesuré du shell d'agent), `${excerpt:0:12}` sur
  « Éléphant éméché… » rendait 10 caractères terminés par U+FFFD ; en UTF-8, 12 caractères. Le
  budget `max_chars` comptait donc des octets ou des caractères selon l'environnement. Le test
  existant ne le voyait pas : son préfixe tronqué est ASCII.
- Défaut 3 : `--help` s'arrêtait à la ligne « features » (`sed -n '2,19p'`), sans `other-docs` ni
  codes retour.
- Correction runtime : `normalize_rel_dir` (double slash, préfixe `./`, slash final) appliquée une
  fois aux deux racines et utilisée pour l'enregistrement, l'exclusion et la détection du
  frontmatter ; `char_length`/`char_prefix` via `jq` (`length`, `.[:$n]`) pour toutes les longueurs
  et coupes d'extraits ; `usage()` imprime tout le bloc d'en-tête. L'idiome `${p//\/\//\/}` a été
  écarté : sous Bash 3.2 il insère un antislash littéral. Miroir template régénéré, seules les
  balises `raw` diffèrent.
- Validation : `tests/unit/test-docs-search.sh` ajoute `docs_root` préfixé `./` sur les deux étages,
  coupe en locale C sur texte accentué (12 caractères exacts, sans U+FFFD), budget `max_chars`
  (un seul extrait de 30 caractères, raison unique) et aide complète. PASS sous Bash 3.2.57 ; le
  même test échoue sur le script v1.3.2 (« other-docs code 0 attendu à 1 »). `bash -n`,
  `shellcheck -S error` et `check-dogfood-drift` passent.

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `.ai/scripts/features-search.sh`, `template/.ai/scripts/features-search.sh.jinja`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.

## 2026-09-17 — Cas 6 du test : masquer yq sans réduire le PATH

`tests/unit/test-features-search.sh` simulait l'absence de `yq` en forçant
`PATH="/usr/bin:/bin:/usr/sbin:/sbin"`. Sous Git Bash, `/usr/bin` est
l'arborescence de Git for Windows : `yq` disparaissait mais `jq` aussi, et le
cas échouait pour une mauvaise raison. Le test surcharge désormais la fonction
`command` (retour 1 sur `-v yq`, délégation à `builtin command` sinon) puis
`export -f command`, technique déjà employée par
`tests/unit/test-utility-capabilities.sh`, et la retire (`unset -f`) à la fin
du cas. Le fallback awk est exercé de la même façon ; le test passe sur
Windows + Git Bash comme en CI. Aucun changement du script `features-search.sh`.

## 2026-09-23 15:02 — DONE

### Evidence
- Tests : `bash tests/unit/test-features-search.sh` ✅ ; `bash tests/unit/test-docs-search.sh` ✅ ; `bash tests/unit/test-context-retrieval-guidance.sh` ✅ ; `bash tests/unit/test-features-search-quality.sh` ✅ (rejoués le 2026-09-23)
- Usage réel observé les 2026-09-22/23 : `features-search.sh` a retrouvé par intention la fiche `core/aic-shell-frontmatter-scalar` (4/4 termes) juste après sa création, et neuf recherches mesh ont cadré le lot revue/smells sans listing de dossiers.
- Structure : `bash .ai/scripts/check-feature-docs.sh --strict core/feature-intent-retrieval` ✅

### Résumé livré
- Récupération de contexte par intention (`features-search.sh`, `docs-search.sh` à deux étages, qualification de la preuve documentaire) livrée, correctif 1.3.3 de `docs-search.sh` inclus (racines normalisées, bornes en caractères, aide complète).

### Commit suggéré
`docs(core): clore la fiche feature-intent-retrieval`

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/docs-search.sh`, `template/.ai/scripts/docs-search.sh.jinja`, `tests/unit/test-docs-search.sh`, `tests/unit/test-features-search.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-26 — détail de la recherche déplacé

- La page garde la recherche par fiches et le repli ; le détail passe dans `.ai/workflows/recherche-documentaire.md`. `test-context-retrieval-guidance.sh` vérifie les deux (`core/noyau-et-modules`).

## 2026-12-26 — surface traversée par `core/feature-mesh`

- `docs-search.sh` traite un autre yq que la v4 comme absent : plus de « YAML illisible » à tort. Détail et preuves : journal de `core/feature-mesh`, même date.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- tests adaptés à Git Bash, mêmes vérifications ailleurs : `test-features-near.sh`, `test-features-search-quality.sh`.
