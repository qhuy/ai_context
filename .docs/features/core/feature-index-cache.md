---
id: feature-index-cache
scope: core
title: Cache JSON déterministe du feature mesh
status: done
depends_on:
  - core/feature-mesh
  - core/aic-shell-detached-index-refresh
touches:
  - .ai/scripts/build-feature-index.sh
  - template/.ai/scripts/build-feature-index.sh.jinja
  - template/.ai/scripts/_lib.sh.jinja
  - .ai/scripts/_lib.sh
  - .ai/.gitignore
  - template/.ai/.gitignore
  - tests/smoke-test.sh
  - tests/unit/test-build-feature-index-robust.sh
  - tests/unit/test-build-feature-index-fallback-frontmatter.sh
  - tests/unit/test-feature-index-freshness.sh
  - tests/unit/test-feature-frontmatter-scalar.sh
  - tests/unit/test-build-feature-index-witness-cleanup.sh
  - tests/unit/test-hook-index-bounded-refresh.sh
  - tests/unit/test-build-feature-index-batch.sh
  - tests/unit/test-loop-write-no-child.sh
  - .docs/features/core/feature-index-cache.md
  - .docs/features/core/feature-index-cache.worklog.md
touches_shared:
  - .ai/scripts/pr-report.sh
  - template/.ai/scripts/pr-report.sh.jinja
progress:
  phase: done
  step: "réouverture ponctuelle 2026-11-26 close : le repli sans yq lit les listes sous external_refs (en bloc ou en ligne) comme des tableaux, comme yq"
  blockers: []
  resume_hint: "feature clôturée ; surveiller les garanties de fraîcheur et, chez les consommateurs, le nombre de délais dépassés des hooks après mise à jour du modèle"
  updated: 2026-11-26
type: feature
keywords:
  - verrou mkdir plutôt que flock
  - témoin .feature-index.checked évite le stale éternel
  - fuite du corps markdown dans le fallback awk
  - yq -e valide avant extraction sans cascade
  - mtime stable malgré generated_at variable
  - aucune clé émise à null
  - échappement JSON sûr pour les paths
  - frontmatter mal formé bloquait toute édition
  - liste en bloc sous external_refs perdue sans yq
---

# Cache JSON du feature mesh

## Résumé

`build-feature-index.sh` agrège les frontmatter de toutes les fiches en un cache `.ai/.feature-index.json` déterministe et gitignoré, pour que les hooks d'injection consomment le mesh sans reparser le markdown à chaque appel.

## Objectif

Éviter de re-parser le markdown à chaque appel de hook : `build-feature-index.sh` agrège tous les frontmatter en un `.ai/.feature-index.json` reconstruit déterministiquement, gitignoré.

## Périmètre

### Inclus

- L'agrégation des frontmatter (`id`, `scope`, `title`, `keywords`, `status`, `type`, `depends_on`, `touches`, `touches_shared`, `product`, `external_refs`, `progress`, `path`) dans une **enveloppe** JSON `{schema_version, project_id, generated_at, mesh_digest, features[]}`. `title` et `keywords` servent au consommateur de récupération par intention.
- Le parsing YAML (`yq v4` si dispo, fallback awk/sed bash 3.2) et l'échappement JSON sûr via `jq -nc --arg`.
- Le verrou atomique `mkdir` autour de l'écriture du cache, le témoin volatil de dernier scan réussi et le rebuild on-demand des consommateurs.
- Les deux variantes maintenues en parallèle : runtime dogfoodé (`.ai/scripts/build-feature-index.sh`) et gabarit Copier (`.jinja`), plus les helpers de matching partagés dans `_lib.sh`.

### Hors périmètre

- La détection de cycles dans `depends_on` (portée par `cycle-detection`, exécutée en validation post-build).
- La sémantique de blocage cross-scope et les checks de cohérence du mesh (portés par `feature-mesh` / `check-features.sh`).
- Le rendu métier du cache par les consommateurs downstream (`pre-turn-reminder`, `features-for-path`, `features-search`, `resume-features`). Leur décision commune de fraîcheur appartient en revanche au présent contrat.

## Comportement attendu

- Trigger : `post-checkout` git hook + `pre-turn-reminder` (rebuild si manquant).
- Lecture YAML via `yq v4` si dispo, sinon fallback awk/sed (bash 3.2 compatible).
- Avec `yq`, lecture groupée : un awk extrait tous les frontmatters, un seul yq les lit, un jq trie
  ce qui peut partir en lot, bash applique défauts, contrôles et avertissements, un dernier jq
  assemble les entrées. Le traitement par fiche (`feature_to_json`) reste le repli : par fiche pour
  un frontmatter sans ligne de contenu, plusieurs documents YAML, ou un champ texte qui n'est pas une
  chaîne ; pour tout le mesh si yq ou jq échoue (un frontmatter illisible suffit).
  `AI_CONTEXT_INDEX_BATCH=0` force le traitement par fiche.
- Une construction ne parcourt le mesh que deux fois (photographies avant et après) : la liste de
  la photographie « avant » sert aussi à la lecture des fiches. `find_feature_docs` écarte dès `find`
  les journaux, `index.md` et `log.md`, que `is_reserved_feature_doc` rejetait ensuite : même liste,
  deux fois moins d'appels de fonction.
- Échappement JSON sûr (paths avec quotes/backslashes via `jq -nc --arg`).
- Lock atomique `mkdir` (pas `flock`, portable macOS).
- Chaque tentative capture chemins et checksums avant lecture, puis les recalcule après. Le résultat
  n'est publiable que si les deux états sont identiques ; le build recommence au plus trois fois.
- `.ai/.feature-index.checked` contient le tableau JSON trié des chemins canoniques capturé avant le
  scan stable. Son mtime précède la lecture : toute édition survenue ensuite reste détectable.
- Si seul le mtime d'un dossier de scope a avancé, le lecteur compare exactement le manifeste. Si
  les chemins canoniques sont inchangés et qu'aucune mutation canonique n'intervient pendant la
  comparaison, il avance atomiquement le témoin ; les recherches chaudes suivantes évitent ce scan.

## Invariants

- Deux builds successifs sans changement de source **ne réécrivent pas le fichier** `.ai/.feature-index.json` (mtime stable) : l'ordre des features est déterministe et le contrat est comparé hors `generated_at`. La sortie **stdout**, elle, diffère d'un run à l'autre par `generated_at` — l'idempotence porte sur le fichier écrit, pas sur le flux.
- Un `--write` réussi publie toujours `.ai/.feature-index.checked`. Le témoin n'est jamais publié
  depuis un scan dont les états avant/après diffèrent. Depuis le 2026-12-01, l'index porte
  l'empreinte du contenu des fiches (`mesh_digest`) : une modification du seul texte d'une fiche
  change cette empreinte et réécrit donc aussi l'index ; seul un build sans aucun changement de
  fiche laisse le fichier intact.
- Ajouts, suppressions et renommages sont détectés par égalité du jeu de chemins, indépendamment des
  mtimes. Une modification pendant le scan force une nouvelle tentative.
- Avancer le témoin après un manifeste inchangé ne peut masquer ni fiche canonique plus récente que
  l'ancien témoin, ni mutation de structure ou de contenu survenue pendant la comparaison.
- Un root `features` absent de façon stable correspond à un manifeste vide valide. Une création ou
  suppression de ce root pendant la comparaison invalide en revanche le checkpoint.
- Une fiche au frontmatter invalide est exclue avec warning mais n'arrête jamais le build (cache toujours produit).
- Lecture groupée et traitement par fiche produisent le même tableau `features` et les mêmes
  avertissements, dans le même ordre ; en cas de repli global, les avertissements déjà calculés par
  la lecture groupée sont jetés, jamais affichés deux fois.
- Un `keywords` bien formé en YAML mais contraire au schéma est normalisé en tableau sûr avec warning ; la fiche reste indexée et les autres consommateurs restent disponibles.
- Les paths contenant quotes/backslashes sont échappés sûrement (`jq -nc --arg`), jamais concaténés à la main.
- Le cache et son témoin restent gitignorés et reconstructibles : aucune source de vérité ne vit dans `.feature-index.json` ni `.feature-index.checked`.
- Les helpers de matching `touches:` sont centralisés dans `_lib.sh` ; runtime et gabarit `.jinja` partagent la même sémantique.

## Décisions

- 2026-11-26 — **étendre** (trace `.ai/rules/utility-reuse.md`) : la lecture des listes sous
  `external_refs` sans yq étend l'awk local existant de `build-feature-index.sh`. Candidats
  examinés : `_lib.sh::feature_frontmatter_scalar` (scalaires seulement, pas de listes) ;
  `extract_list_awk` (clés de premier niveau seulement, pas les clés de `external_refs`) ; la
  lecture dédiée de `knowledge.sh::complete_feature_links_without_yq` (spécifique à trois clés,
  retirée au profit de cette extension). Requêtes : « liste yaml en bloc awk », « frontmatter
  scalaire shell ». Pas de nouvelle capacité.

- Cache pré-agrégé plutôt que reparsing à chaque hook : le coût markdown est payé une fois au `post-checkout`.
- Verrou `mkdir` plutôt que `flock` : portable sur macOS où `flock` est absent.
- `yq v4` privilégié quand présent, fallback awk/sed pour rester exécutable sous bash 3.2 (macOS système).
- 2026-11-22 — lecture groupée (option A) plutôt qu'un cache par fiche (option B) : la reconstruction
  coûtait environ six programmes lancés par fiche ; la lecture groupée en lance un nombre fixe, sans
  nouvel état sur disque à invalider. Option B écartée tant que A tient la cible (fin de tour sous 1 s
  au 95e percentile) ; mesures dans le worklog. Chaque frontmatter est écrit dans son propre fichier
  temporaire, sans retour ligne final (comme `$(...)` côté traitement par fiche), et lu par yq en
  mode fichier : le rattachement passe par `filename`, jamais par l'ordre des documents. Un fichier
  vide se lit différemment en mode fichier (aucun document) et sur l'entrée standard (un document
  vide) : ces fiches partent au traitement par fiche.
- Matching `touches:` direct volontairement séparé de `touches_shared` : `features_matching_path` reste limité aux touches directs pour préserver la sémantique bloquante.
- Objets `product` et `external_refs` optionnels et inertes par défaut : les scripts read-only les exploitent sans imposer de reparsing spécifique.
- Témoin séparé plutôt que `touch` du JSON : le contrat d'idempotence du fichier reste vrai. Le
  témoin porte aussi le manifeste de chemins. Depuis le 2026-12-01, l'index porte l'empreinte du
  contenu des fiches de son scan (`mesh_digest`), recalculée à chaque contrôle de fraîcheur : sans
  elle, un index remplacé derrière un témoin à jour restait « frais ».
- Témoin préparé avant lecture et déplacé après validation plutôt que `touch` final : une fiche
  modifiée après son passage dans le scanner reste plus récente que le témoin publié.
- Checkpoint lecteur plutôt que scan permanent : une copie temporaire du témoin est datée avant les
  validations. Elle remplace le témoin seulement si le manifeste reste identique et si aucun dossier
  ni document canonique n'est plus récent que cette copie. Un échec de création ou de déplacement
  perd uniquement l'optimisation ; il ne rend jamais frais un index non prouvé.

- 2026-11-01 — recherche de réutilisation (`_detach_background`, `feature_index_refresh_bounded`). Requêtes : `features-search.sh` (« processus arrière-plan détaché reconstruction index » : aucun résultat ; « verrou mkdir marqueur lock »), `docs-search.sh --stage other-docs --term setsid` (vide), recherche de code `setsid|nohup|disown` dans `.ai/scripts/`. Candidats examinés : `with_index_lock` (`_lib.sh`, fiche `quality/index-lock-contract`) — verrou court autour de l'écriture, ne détache rien et ne borne pas l'attente ; `check-baseline-regression.sh` — lance des commandes en arrière-plan mais pour sa propre mesure, non réutilisable. Choix : **créer** deux petits helpers dans la racine canonique `_lib.sh` (seul fichier source partagé par tous les hooks), en réutilisant `feature_index_is_fresh` et `build-feature-index.sh --write` ; le marqueur mkdir reprend le patron de `with_index_lock`. Aucun candidat ne détache un processus d'un hook.
- 2026-11-01 — `feature_index_is_fresh` gagne un 5ᵉ argument `readonly` (vérification pure, sans balayage ni checkpoint du témoin), utilisé par `check-feature-freshness.sh`, `stop-doc-gate.sh` et `check-commit-features.sh` pour respecter `quality/read-only-checks-contract`.

## Contrats

- Sortie : enveloppe JSON typée
  - `schema_version` (string), `project_id` (string), `generated_at` (string ISO-8601 UTC), `mesh_digest` (string, empreinte `cksum` « crc-taille » de la photographie du contenu des fiches du scan), `features` (array) ;
  - par feature : `id`, `scope`, `title`, `status`, `type`, `path` (string) ; `keywords`, `touches`, `touches_shared`, `depends_on` (array) ; `product`, `external_refs`, `progress` (object) ;
  - `progress` : `phase`, `step`, `resume_hint`, `updated` (string), `blockers` (array).
  Aucune clé n'est émise à `null` : les champs absents du frontmatter reçoivent leur valeur vide typée (`[]`, `{}`, `""`).
- Idempotent au niveau du fichier : deux `--write` successifs sans changement laissent `.ai/.feature-index.json` intact (comparaison hors `generated_at`). La sortie stdout varie par `generated_at`.
- Fraîcheur : `.ai/.feature-index.checked` est un tableau JSON trié de chemins canoniques, volatil et
  reconstructible. Un témoin v1.1.0 vide ou absent est considéré périmé et remplacé au prochain
  appel interactif.
- Lecture : `feature_index_is_fresh` valide simultanément l'index JSON, le manifeste de chemins et
  l'absence de fiche plus récente que le témoin. Si un rebuild requis échoue, les consommateurs
  interactifs (ligne de commande, `features-search.sh`, `resume-features.sh`) refusent l'ancien index.
  Exception bornée aux seuls hooks à délai court (`features-for-path.sh` en mode hook,
  `pre-turn-reminder.sh`) : si l'index existe mais est périmé, la reconstruction part détachée
  (`feature_index_refresh_bounded`, attente ≤ 1 s) et l'ancien index répond le temps qu'elle aboutisse ;
  si l'index est absent ou vide, même reconstruction détachée, puis un état explicite « index en cours de construction » (jamais une réponse vide muette, jamais de reconstruction synchrone dans un hook court). L'attente repose sur des sondes légères suivies d'une seule vérification complète, donc bornée à ≈ 1 s + une vérification.
  Les contrôles « lecture seule » vérifient la fraîcheur en mode `readonly` (aucune écriture). Un mtime de dossier avancé par un fichier non canonique peut
  publier un checkpoint seulement après double garde avant/pendant la comparaison exacte.
- Tolérance : feature au frontmatter invalide → exclue + warning, pas d'arrêt.
- Tolérance typée : `keywords` invalide → warning + normalisation locale, sans arrêt du build.
- `external_refs` sans yq (repli awk, 2026-11-26) : clés à deux espaces d'indentation. Une liste
  devient un tableau, comme avec yq : en bloc (éléments `- x` sous une clé sans valeur, à toute
  indentation, lignes vides et commentaires admis ; une clé dont la valeur n'est qu'un commentaire,
  `clé: # note`, est vide et ouvre la liste) ou en ligne (`[x, y]`, commentaire final retiré).
  Les éléments perdent espaces, commentaire final et guillemets ; les éléments vides sont omis. Une
  valeur scalaire reste une chaîne telle qu'avant ; une clé sans valeur suivie d'un objet imbriqué,
  ou sans aucun élément, reste absente. Limites connues, inchangées : objets imbriqués ignorés,
  nombres lus comme des chaînes, virgule à l'intérieur d'un élément entre guillemets d'une liste en
  ligne non protégée.

## Validation

- Idempotence : deux `build-feature-index.sh --write` consécutifs laissent le fichier inchangé ; le contrat stdout est stable hors `generated_at` (couvert par `tests/unit/test-build-feature-index-contract.sh`, qui compare aussi le jeu de clés émises à un snapshot couplé à `schema_version`).
- Fraîcheur sans boucle : après une édition du seul corps d'une fiche, le premier des quatre consommateurs reconstruit l'index (son `mesh_digest` change) et avance le témoin ; les trois suivants ne relancent pas le build et ne réécrivent ni l'index ni son `generated_at` (couvert dans le projet généré par `tests/smoke-test.sh`, scénario 9).
- Cohérence : `tests/unit/test-feature-index-freshness.sh` couvre ajout antidaté, suppression,
  renommage, modification concurrente, nouvelle tentative, échec de rebuild avec index antérieur et
  ajout d'un worklog non canonique dont une seule recherche recalcule le manifeste, ainsi que la
  suppression stable du root `features` vers un index vide.
- Échappement : une fiche dont un `touches:` contient quote/backslash produit un JSON valide (`jq .` ne lève pas d'erreur).
- Tolérance : une fiche au frontmatter invalide est exclue avec warning sans faire échouer le build.
- Lecture groupée : `tests/unit/test-build-feature-index-batch.sh` compare les deux modes (features
  hors `generated_at`, avertissements à l'octet) sur un mesh piégé (sans frontmatter, frontmatter vide
  ou commentaire, `---` avant le frontmatter, id numérique, en majuscules ou accentué, keywords
  invalide, status hors enum, titre avec séparateur ou bloc littéral final, nombres dans `product`),
  un YAML illisible, une ligne `--- x`, puis fiche ajoutée, supprimée et renommée.
- `external_refs` sans yq : `tests/unit/test-build-feature-index-fallback-frontmatter.sh` (fiche
  `extrefs`) vérifie les listes en bloc et en ligne, le scalaire, l'objet imbriqué ignoré et
  l'absence de fuite du corps ; `tests/unit/test-knowledge-business-links.sh` compare les résultats
  de `knowledge.sh` avec et sans yq.
- Parité runtime/gabarit : le smoke-test rejoue `copier copy` puis vérifie que le script généré (`.jinja`) produit le même cache que le runtime dogfoodé.
- Validation post-build du mesh déléguée à `cycle-detection`.

## Cross-refs

- Source consommée par tous les hooks d'injection (`pre-turn-reminder`, `features-for-path`, `resume-features`).
- Validation post-build via `cycle-detection`.

## Historique / décisions

- 2026-11-30 : changement collatéral dans `_lib.sh` (`workflow/aic-dev-skill`) : le candidat par défaut `debate.review_trivial` de `debate_review_candidates` passe de `claude|haiku|low` à `claude|sonnet|low` (plancher Claude Sonnet 5). Aucune fonction de cette fiche n'est modifiée.
- 2026-11-30 : changement collatéral dans `_lib.sh` (HANDOFF depuis `quality/review-depth-by-risk`) : ajout du helper `feature_doc_level` (lecture de `doc.level`), extrait de `check-feature-docs.sh` et réutilisé par `review-level.sh`. Aucune fonction de cette fiche n'est modifiée.
- 2026-11-17 : `_lib.sh` gagne `sanitize_state_token` (déplacée depuis `features-for-path.sh`), `session_state_dir` et `session_context_tokens` (état de session du hook de rappel) et un jeu d'options plus strict pour le reviewer `claude -p` ; aucun changement de comportement de cette fiche.
- 2026-11-01 (fix, hooks qui dépassent leur délai ; mesuré sur une copie de bob-cadrage, ~300 fiches) : une fiche modifiée rendait l'index périmé et chaque hook court (`features-for-path.sh` 3 s, `pre-turn-reminder.sh` 5 s) le reconstruisait en ~6,7 s ; tué avant publication, il laissait l'index périmé et le hook suivant recommençait. Correctif : `feature_index_refresh_bounded` (`_lib.sh` + jinja) lance la reconstruction détachée de la session du hook, derrière un marqueur par dépôt (une seule reconstruction pour N sessions parallèles), attend au plus 1 s (`AI_CONTEXT_INDEX_WAIT_DS`) et répond avec l'ancien index. `check-feature-freshness.sh`, `stop-doc-gate.sh` et `check-commit-features.sh` réutilisent le cache frais au lieu de reconstruire un index temporaire à chaque appel. `build-feature-index.sh` passe de 6,7 s à 3,3 s (un seul `cksum` pour tout le mesh, un seul `jq` par fiche au lieu de huit) et balaie les temporaires `.feature-index.json.XXXXXX` orphelins ; `.ai/.gitignore` couvre `.feature-index.json*` (gap noté le 2026-09-11). Délais inchangés. Test : `test-hook-index-bounded-refresh.sh` (échoue sur l'ancien code).
- 2026-10-15 (collatéral, HANDOFF ticketing.apps porté par `workflow/auto-progress-file-filter`) : `.ai/scripts/_lib.sh` (+ jinja, édition identique) — `is_structural_feature_edit` lit le dossier des fiches depuis `AI_CONTEXT_FEATURES_DIR` et nouveau helper `is_implementation_edit` pour la transition `spec → implement`. Aucun changement de l'index ni de son cache. Ligne dans la fiche, worklog scellé.
- 2026-09-23 (fix, suite des revues adverses du lot garde de scellement) : `build-feature-index.sh` (+ jinja) n'abandonne plus de témoin `.ai/.feature-index.checked.XXXXXX` — `trap` de nettoyage sur EXIT et gestionnaires INT/TERM/HUP qui nettoient puis terminent (130/143/129 : bash ne reprend pas le build après le signal, aucune publication tardive) et balayage au démarrage des témoins suffixés de plus de 10 minutes (processus tué par SIGKILL) ; le témoin canonique n'est jamais touché. Cause reproduite : un build interrompu pendant sa fenêtre de stabilisation. Régression : `tests/unit/test-build-feature-index-witness-cleanup.sh` (balayage, SIGTERM, témoin canonique conservé). Ligne dans la fiche, worklog scellé.
- 2026-09-22 (HANDOFF core → workflow au strict nécessaire documentaire, lot workflow/auto-worklog « garde scellement », complément post-revue adverse D-H3) : `.ai/scripts/_lib.sh` (+ `template/.ai/scripts/_lib.sh.jinja`, édition ciblée identique) — nouveau helper `feature_frontmatter_scalar` lisant le statut depuis le frontmatter de la fiche (source de vérité) plutôt que depuis l'index (cache, potentiellement périmé) ; check-dogfood-drift.sh vert. Ligne dans la fiche, worklog scellé. Capacité déclarée par la fiche contrat `core/aic-shell-frontmatter-scalar` (`aic-shell/feature-frontmatter-scalar`), qui la référence sans en dépendre (`depends_on: []`, graphe acyclique : `core/feature-mesh` dépend de la capacité). Le test unitaire du helper, `tests/unit/test-feature-frontmatter-scalar.sh`, est rattaché ici en `touches:` (hors racine canonique de la fiche contrat).
- 2026-08-26 : un worklog ou index de scope avançait le mtime du dossier sans changer le manifeste
  canonique ; chaque recherche chaude recalculait alors la liste complète des chemins. Le lecteur
  checkpoint désormais le témoin après comparaison exacte inchangée, avec une copie datée avant le
  scan et une double garde de mutation. La garantie fail-closed d'ajout, suppression, renommage et
  édition concurrente reste inchangée.
- 2026-08-26 : revue du checkpoint — la sentinelle historique « root absent = mutation possible »
  était réutilisée dans la garde finale et refusait tout index vide après suppression du dossier
  `features`. La présence du root est maintenant capturée avant/après : absence stable acceptée,
  changement concurrent refusé.

- 2026-08-25 : le témoin vide de v1.1.0 corrigeait les boucles body-only mais pas les suppressions,
  renommages ni la fenêtre `scan → touch`. Le témoin devient un manifeste de chemins préparé avant
  lecture ; chemins + checksums sont comparés avant/après et le build est retenté au plus trois fois.
  L'enveloppe JSON publique reste strictement inchangée, donc la correction reste PATCH.
- 2026-08-21 : un changement du corps d'une fiche rendait l'index éternellement « stale » lorsque le frontmatter projeté restait identique : `write_index` préservait correctement le JSON, mais aucun état ne mémorisait le scan réussi. Décision : ajouter le témoin volatil `.ai/.feature-index.checked`, séparé du contrat JSON et consommé par le helper de fraîcheur commun. Le schéma JSON, son mtime idempotent et `generated_at` restent inchangés.
- 2026-08-20 : `core/feature-intent-retrieval` ajoute `title` et `keywords` au contrat d'index afin de permettre la recherche par vocabulaire humain. Cette décision remplace explicitement la conclusion historique du 2026-07-24 selon laquelle `title` n'avait aucun consommateur. Un `keywords` mal typé est normalisé avec warning pour préserver la disponibilité globale.
- 2026-07-24 (v1.0, chantier B7 du gel P16) : **fiche réconciliée avec la sortie réelle**, sur les 4 points relevés par la review Codex round 3. (a) `title` était promis dans Périmètre et Contrats mais n'est **pas** émis par `build-feature-index.sh` — vérifié par `jq keys` sur l'index réel, 11 clés dont aucune `title` ; retiré et justifié (utile à la lecture humaine, inutile aux consommateurs). (b) « tableau JSON » remplacé par l'enveloppe réelle `{schema_version, project_id, generated_at, features[]}`. (c) L'invariant « JSON byte-identique, pas de timestamp » était faux dans les deux moitiés : il Y A un timestamp (`generated_at`) et l'idempotence porte sur le **fichier** (non réécrit quand le contrat est inchangé), pas sur stdout — vérifié empiriquement : deux runs stdout diffèrent d'une seconde sur `generated_at`, deux `--write` laissent le mtime stable. (d) Contrats enrichi des **types et nullabilités** par clé (exigence de l'élément 5 du contrat v1.0), dont le fait qu'aucune clé n'est émise à `null` (valeur vide typée à la place, constaté sur les 67 fiches).
- v0.7.2 : fix bug silencieux d'escaping JSON (paths avec quotes corrompaient le JSONL).
- 2026-04-24 : centralisation du matching `touches:` dans `_lib.sh` (`path_matches_touch` + `features_matching_path`). Les hooks/scripts consommateurs partagent désormais la même sémantique exact/dossier/glob/`/**`.
- 2026-04-24 : `AI_CONTEXT_DOCS_ROOT` et `AI_CONTEXT_FEATURES_DIR` ajoutés dans `_lib.sh` pour que les scripts runtime suivent le `docs_root` rendu par Copier au lieu de réencoder `.docs/features`.
- 2026-04-28 : ajout `is_valid_phase()` dans `.ai/scripts/_lib.sh` (dogfoodé) **et** `template/.ai/scripts/_lib.sh.jinja` (la doc d'en-tête le promettait déjà via `PHASE_ENUM`). Suppression de la définition locale dupliquée dans `template/.ai/scripts/check-features.sh.jinja`. Aucun changement de comportement runtime — la fonction délègue à `PHASE_ENUM` (lui-même dérivé du schema). Smoke-test [11/28] couvre toujours le warning `progress.phase='typo'`.
- 2026-05-03 : index enrichi avec `touches_shared` et helpers `_lib.sh` dédiés (`features_matching_shared_path`, `features_related_to_path`). `features_matching_path` reste volontairement limité aux `touches` directs pour préserver la sémantique bloquante.
- 2026-05-03 : index enrichi avec l'objet optionnel `product` afin que les scripts read-only puissent calculer status, portfolio et review sans reparsing spécifique.
- 2026-05-04 : index enrichi avec l'objet optionnel `external_refs` pour exposer les liens BMAD, Spec Kit, tickets ou docs externes aux rapports et outils downstream.
- 2026-06-26 : **fix robustesse** — l'invariant « fiche invalide exclue + warning, build jamais arrêté » (déjà documenté) n'était PAS implémenté côté `yq` : un frontmatter YAML malformé (ex. titre non quoté finissant par `:`) faisait planter `build-feature-index` et, en cascade, tous les hooks qui l'appellent (`features-for-path`, `pre-turn-reminder`, auto-worklog…), bloquant toute édition. Fix : validation `yq -e` du frontmatter AVANT extraction (warn + `return 1` si illisible) + isolation par fiche dans la boucle (`if entry=$(feature_to_json …)`), sous `set -e`. Le fallback awk était déjà tolérant. Test : `tests/unit/test-build-feature-index-robust.sh`. `check-features` reste le validateur strict (signale + exit 1, sans cascade).
- 2026-06-28 : **fix fallback body-leak** (item A1 du frame `2026-06-28-audit-strategique-remediation`). Le parseur sans `yq` (`extract_scalar_awk` / `extract_list_awk`) scannait le fichier ENTIER, pas le frontmatter : un `status:` / `depends_on:` / `touches:` présent dans le corps markdown injectait de fausses valeurs dans l'index — bien formé, sans signal, sur tout environnement sans yq (CI nue, conteneur), polluant injection contextuelle, détection de cycles et rapports. Les deux extracteurs sont désormais **bornés au 1er bloc `---...---`**, et `extract_list_awk` gère aussi le **flow-style** (`touches: [a, b]`, auparavant vidé en fallback). Parité jinja conservée (aucun hazard `{% raw %}`). Test : `tests/unit/test-build-feature-index-fallback-frontmatter.sh`. Résiduel documenté (risque moindre, champs reports/best-effort) : les awk inline `product` scalaires, `external_refs` et `progress` du fallback restaient à border — clos le 2026-06-29 (entrée suivante).
- 2026-06-29 : **fix résiduel fallback body-leak (clôture A1)** — les awk inline `external_refs`, `product` (scalaires) et `progress` (`phase`/`step`/`resume_hint`/`updated`/`blockers`) scannaient encore le fichier entier ; un `product:`/`external_refs:`/`progress:` en colonne 0 dans le corps injectait des valeurs fantômes en fallback (reproduit empiriquement sur HEAD pré-fix). Même prélude `fence` que A1 appliqué à chaque awk inline → extraction bornée au 1er bloc frontmatter (`extract_product_portfolio_scalar_awk` était déjà fence-aware). Plus aucun champ fallback non borné. Parité jinja conservée (single-brace awk, pas de `{% raw %}`) ; drift + smoke-test ✅. Test étendu : fiche-piège `objleak`. Worklog : voir `.worklog.md`.
- 2026-07-03 : fiche clôturée en `done` après validation du contrat d'index, du fallback frontmatter et de la fraîcheur documentaire. Doc Impact Decision : C — fiche feature et worklog mis à jour pour refléter la livraison effective.
- 2026-09-11 (fix mineur, réouverture ponctuelle) : constat en session — un process d'arrière-plan tué en cours de route a laissé des fichiers `.ai/.feature-index.checked.KnDRJs` / `.U9TDga` dans l'arbre, non ignorés par `.ai/.gitignore` (motif exact `.feature-index.checked`, sans wildcard), et `check-dogfood-drift.sh` les remontait comme « extra-runtime », faisant échouer `tests/unit/test-dogfood-drift-extra.sh` tant qu'ils traînaient. Lu `build-feature-index.sh` (lignes 442-546) : le suffixe aléatoire vient de `witness_tmp=$(mktemp "${checked_file}.XXXXXX")`, un nom de fichier TEMPORAIRE dans le motif écriture-atomique-puis-renommage (`write_index()` fait `mv "$witness_tmp" "$checked_file"` en fin de cycle) — il ne persiste sous ce nom que si le process est interrompu entre les deux, jamais en fonctionnement normal. Motif corrigé en `.feature-index.checked*` (wildcard) dans `.ai/.gitignore` et `template/.ai/.gitignore` (byte-identiques). Vérifié : `.feature-index.checked` et `.feature-index.checked.KnDRJs` tous deux ignorés (`git check-ignore -v`) ; `check-shims.sh` et `check-dogfood-drift.sh` PASS. Gap parallèle noté, non traité (hors périmètre demandé) : `.feature-index.json` (l'index lui-même) a le même motif `mktemp "${index_file}.XXXXXX"` dans `write_index()` sans wildcard correspondant au `.gitignore` — même risque de fuite sous interruption, pas observé mais symétrique.

### 2026-09-17 — Capacités techniques

L’index inclut `capabilities: []` par défaut, en parsing yq et fallback. Le tableau des fiches est transmis à jq via stdin pour respecter la limite Windows des arguments, sans changer l’enveloppe ni schema_version=1.
- 2026-10-04 (traversée par `quality/review-evidence-gate`) : `tests/smoke-test.sh` gagne le bloc [0s4/28] et des assertions sur le rapport `aic.sh ship` ; aucun changement de l'index de features ni de son cache. Ligne dans la fiche, worklog scellé.
- 2026-11-24 (traversée par `workflow/aic-dev-chantier-autonome`, lot 5) : `_lib.sh` et son gabarit reçoivent `_dev_unattended_label` (déplacée depuis `aic.sh`) et `dev_unattended_on`, lecture unique de `AI_CONTEXT_DEV_UNATTENDED` ; aucun changement de l'index de features ni de son cache.
- 2026-11-24 (traversée par `workflow/aic-dev-chantier-autonome`, lot 6) : `_lib.sh` et son gabarit : libellé « allumée » de `_dev_unattended_label` complété (classement des situations d'arrêt) ; aucun changement de l'index de features ni de son cache.
- 2026-11-24 (traversée par `workflow/aic-dev-chantier-autonome`, lot 7) : `_lib.sh` et son gabarit : libellé « allumée » de `_dev_unattended_label` complété (fin de chantier par `aic.sh dev finish`) ; aucun changement de l'index de features ni de son cache.
- 2026-11-26 (réouverture ponctuelle, HANDOFF workflow → core de `workflow/knowledge-business-rule-links`) : le repli sans yq lisait seulement la valeur placée sur la ligne de chaque clé de `external_refs`, si bien qu'une liste en bloc (`knowledge_applies:` suivie de `- …`) sortait absente ; `knowledge.sh` compensait par une lecture dédiée. Le repli lit désormais les listes en bloc et en ligne comme des tableaux (parité yq vérifiée sur le mesh du dépôt et sur des formes piégées) et la lecture dédiée de `knowledge.sh` est retirée. Index identique sans yq avant/après sur le mesh du dépôt (aucune liste en bloc). Fiche re-close : tests ciblés verts ; suite complète 111/111 (`check-baseline-regression` : suite verte) après intégration d'origin/main (eaaf069a).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 2) : miroir `_lib.sh.jinja` aligné sur le runtime (`_read_yaml_map`, `project_config_map`) ; construction de l'index des fiches inchangée.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, correction après relecture Codex de la pile v1.21) : `_read_yaml_map` lit aussi une table YAML en style flux, sur une ou plusieurs lignes (`clé: {a: b}`), via une fonction `entry` commune au style bloc ; un commentaire en fin de ligne y est retiré ; une table en flux jamais fermée rend le code 3 avec un message, et `project_config_map` propage ce code (`knowledge.sh` échoue au lieu de lire une table vide). Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec l'ancien lecteur).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, quatrième ronde ciblée après la relecture Codex de la pile v1.21) : `_read_yaml_map` lit le style flux strictement, guillemets compris (virgule, deux-points et accolade entre guillemets restent dans la valeur ; un guillemet n'ouvre une chaîne qu'en début de nom ou de valeur) et refuse avec le code 3, sans écrire de paire, toute forme non comprise : accolade ou crochet imbriqués, texte après l'accolade fermante ou après une chaîne citée, entrée vide, sans nom, sans « : » ou sans valeur. Style bloc inchangé. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec le lecteur de la troisième ronde).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, cinquième ronde ciblée après la relecture Codex de la pile v1.21) : `_read_yaml_map` décode les chaînes citées des deux styles comme YAML (`\"` et `\\` entre guillemets doubles, guillemet simple doublé entre guillemets simples) et refuse aussi en style bloc, avec le code 3 et sans écrire de paire, toute forme non comprise (échappement inconnu, texte après une chaîne citée, entrée sans « : » ou sans valeur, valeur imbriquée ou commençant par un indicateur YAML, entrée plus indentée que la première, clé qui n'est ni une table en bloc ni une table en flux) ; les paires ne sont écrites qu'en fin de lecture. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec le lecteur de la quatrième ronde).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, sixième ronde, grammaire étroite validée par l'utilisateur) : `_read_yaml_map` ne lit plus que le style bloc, une entrée par ligne, par liste blanche (nom simple éventuellement cité ; chemin non cité commençant par une lettre, un chiffre, `.`, `/`, `~` ou `_`, sans guillemet ni barre oblique inverse ; ou chemin cité sans le même guillemet ni barre oblique inverse) ; seule autre forme admise : `{}`. Style en flux et décodage des échappements retirés ; toute autre ligne, nom en double, indentation incohérente ou tabulation rend le code 3 avec la consigne d'écrire une entrée par ligne, sans écrire de paire. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec le lecteur de la cinquième ronde).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, septième ronde) : `_read_yaml_map` refuse avec le code 3 une clé répétée et une clé en bloc sans entrée (seul `{}` vaut table vide) ; `project_config_map` refuse de même un fichier qui mentionne la clé sous une forme non reconnue, au lieu de la croire absente. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec le lecteur de la sixième ronde).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`) : `_read_yaml_map` et `project_config_map`, ajoutés par ce chantier et jamais publiés, sont supprimés : les chemins des dépôts voisins se lisent désormais dans un fichier local, hors YAML. Les entrées précédentes sur ce lecteur sont de l'historique ; `_lib.sh` et son miroir retrouvent leur contenu d'avant le chantier.
- 2026-11-30 (traversée par `core/feature-reference-lifecycle-accuracy`) : `_lib.sh` expose `ACCURACY_ENUM` et `is_valid_accuracy` (lus dans le schéma, comme `TYPE_ENUM`) ; `build-feature-index.sh` ajoute le champ `accuracy` (chaîne vide si absent) sur les trois chemins de lecture (groupée, par fiche, repli sans yq). Cache et invalidation inchangés.
- 2026-12-01 (finalisation v1.27.0) : l'index porte `mesh_digest`, empreinte `cksum` de la photographie stable du scan (somme `cksum`, taille et chemin de chaque fiche) ; `feature_index_is_fresh` recalcule cette photographie sur les fiches listées par le témoin et exige la même empreinte (comparée dans l'appel jq de `feature_index_is_usable`, second argument facultatif). Constat réel : dans bobv2, un index du 25 novembre recopié le 1er décembre derrière un témoin du 30 novembre n'était jamais reconstruit, et la recherche ignorait les cinq références. Première version (empreinte des seuls chemins) bloquée par les revues `2026-12-01-finalisation-1` et `-2` : un ancien index aux mêmes chemins mais aux informations différentes restait « frais » ; l'empreinte du contenu, choisie par l'utilisateur, ferme ce cas. Réutilisation (`.ai/rules/utility-reuse.md`) : recherche `rg cksum|shasum|sha256sum` dans `_lib.sh`, `build-feature-index.sh` et `delta-fingerprint.sh`, puis `features-search.sh -- empreinte checksum fichier` ; candidats : `mesh_snapshot` (`build-feature-index.sh`, photographie du scan) et `_file_sha256` (`_lib.sh`, un seul fichier) ; choix : étendre, `mesh_snapshot` est extraite telle quelle dans `_lib.sh` (`feature_mesh_snapshot`) pour que construction et fraîcheur calculent la même photographie, avec deux fonctions d'appui (`feature_mesh_snapshot_digest`, `feature_mesh_digest_from_witness`). Effet assumé : modifier le seul texte d'une fiche réécrit l'index. Coût : environ 30 ms par contrôle sur les 440 fiches de bobv2, fichiers en mémoire. Indice sur la cause bobv2 : l'index recopié a les droits 644, alors que `build-feature-index.sh` écrit en 600 (`mktemp`) ; il n'a donc pas été écrit par l'outil. Un index sans la clé (versions antérieures) est reconstruit une fois. Tests : `test-feature-index-freshness.sh`, deux cas (chemin ajouté, mêmes chemins avec en-tête modifié), chacun échouant avec la version précédente. Miroirs jinja alignés.
- 2026-12-01 (finalisation v1.27.0, revue `2026-12-01-finalisation-5`, constat N1) : `feature_mesh_digest_from_witness` lit la liste du témoin par substitution de processus au lieu de `<<<`, qui écrit un fichier temporaire sous Bash 3.2 ; sans dossier inscriptible, elle rendait l'empreinte d'un mesh vide avec le code 0. Liste incomplète : échec explicite ; fiche disparue : échec sans message. Preuve en bac à sable sans écriture (`sandbox-exec`) : avant, empreinte `3515105045-1` (mesh vide) ; après, la même empreinte qu'en temps normal. Cas ajouté à `test-feature-index-freshness.sh` (échoue avec la version précédente, sauté sans `sandbox-exec`). Aucun autre `<<<` ajouté par ce changement. Limite antérieure, hors de ce changement : sans écriture possible, `features-search.sh` échoue encore dans `_knowledge-review.sh` (lignes 474 et 498, entrées en ligne), déjà sur `main` (366c3bf4) dès qu'une fiche reference est présente ; à traiter à part par `core/aic-shell-knowledge-reference-review`.
- 2026-12-01 (préparation v1.27.0) : le scénario 9 de `tests/smoke-test.sh` vérifiait encore l'ancien contrat (index non réécrit après une édition du seul corps d'une fiche) et faisait échouer la checklist de version, arrêtant le test de bout en bout avant les scénarios 10 à 28. Il vérifie désormais l'effet assumé plus haut : le premier consommateur reconstruit l'index (`mesh_digest` change) et avance le témoin ; les trois suivants ne réécrivent ni l'index, ni son `generated_at`, ni le témoin. Le critère « Fraîcheur sans boucle » de la section Validation est aligné. Preuve : `bash tests/smoke-test.sh` PASS en entier (231 vérifications).
- 2026-12-07 : test `tests/unit/test-hook-index-bounded-refresh.sh` rendu robuste ; sous Linux (GNU), `stat -f %m` réussit mais affiche l'état du système de fichiers, dont le nombre de blocs libres, au lieu de la date du fichier ; la valeur changeait donc entre deux lectures. `stat -c %Y` passe en premier, la forme macOS reste en repli. Aucun changement de comportement du produit.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : `_lib.sh` gagne `docs_added_since_baseline` ; l'index n'est ni modifié ni reconstruit autrement : `check-links --declaration` le lit comme les autres commandes `knowledge`.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, quatrième passe) : `.ai/scripts/_lib.sh` touché pour le contrôle de déclaration des règles métier (lectures isolées, commit jugé sur l'index ou sur la baseline) ; sans changement du comportement de cette fiche.
- 2026-12-20 (traversée par `core/aic-review-adverse-ai`, mode contre-avis) : `_lib.sh` gagne `decision_proposal`, `decision_fingerprint` et `decision_review_complete`. Comportement de cette fiche inchangé.
- 2026-12-20 (traversée par le lot « tests intermittents ») : `build-feature-index.sh` (et son miroir) dresse la liste des fiches en deux temps : il lit d'abord toute la sortie de `find_feature_docs`, puis l'écrit vers `sort` depuis un processus qui n'a pas d'enfant. Cause prouvée : avec Bash 3.2, une boucle qui écrit dans un tube pendant que son propre enfant se termine voit son écriture refusée (« printf: write error: Interrupted system call ») ; le message passait dans la sortie de `knowledge.sh check-links` et faisait rougir `test-knowledge-copy-control` au hasard (1 appel sur 1 920 sous forte charge). Index, contrat et fraîcheur inchangés. Cas ajouté à `test-build-feature-index-robust.sh` (250 fiches aux chemins longs, tri retardé) : rouge 3 fois sur 3 avant, vert après. Même défaut corrigé dans `find_feature_docs` (`_lib.sh` et miroir), avec l'accord du pilote du chantier : `find` passe en amont d'un tube au lieu d'une substitution de processus, la boucle qui écrit n'a plus d'enfant. Avant, une fiche disparaissait de la liste sans message (5 constructions sur 3 850 sous charge ; cas de test : 203 fiches sur 250, code 1). Même liste, même ordre et même séparateur sur ce dépôt et pour un nom avec espace ; durée de la fonction 16,6 → 17,4 ms. Défaut prouvé sous Bash 3.2.57 ; absent de Bash 5.3.20 sur les mêmes montages ; correction neutre sous 5.3 (même liste).
- 2026-12-20 (même lot, suites de la relecture croisée `review/2026-12-20-ffaa6dae.md`) : un seul scope, `core` (cette fiche : `build-feature-index.sh`, `find_feature_docs` et leurs miroirs, `test-build-feature-index-robust.sh`) ; aucune traversée. Le correctif du test `test-pr-report-glob-match` part dans un lot séparé du scope `quality`. `find_feature_docs` est modifiée avec l'accord du pilote du chantier « AI Context plus fiable » du 2026-12-20. Réutilisation (`.ai/rules/utility-reuse.md`) : aucun utilitaire créé ni étendu ; deux fonctions existantes gardent leur contrat (même sortie, même code de retour) et seule la forme de leur boucle change. Recherche faite : `rg 'done < <\('` dans `.ai/scripts` (99 lignes dans 37 scripts, re-mesuré le 2026-12-20 au commit 0223ae66 ; la commande compte toutes les boucles nourries par une substitution de processus, qu'elles écrivent ou non : 13 d'entre elles écrivaient elles-mêmes vers la sortie standard, selon la garde de `tests/unit/test-loop-write-no-child.sh` ; le chiffre « 22 » écrit d'abord venait d'un filtre du relevé et ne correspondait à aucune des deux mesures) ; formes sûres examinées : tube `commande | while` (choisi pour `find_feature_docs`, sans processus en plus) et lecture complète dans un tableau avant écriture (choisi pour `build-feature-index.sh`, un processus de moins). Racine canonique inchangée : `.ai/scripts/_lib.sh` et son miroir.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, lot « lecteur de configuration », décision du mainteneur « Oui, le lecteur d'abord ») :
  changement collatéral dans `_lib.sh` et son miroir : `_config_file_has_key`, `project_config_has`,
  `project_config_scalar` et `project_config_list` rendent le code 2 quand un fichier de configuration présent ne se lit
  pas. Les fonctions de l'index des fiches ne changent pas.
- 2026-12-20 (lot « boucles qui écrivent », périmètre core, accord du pilote du chantier « AI Context plus fiable ») : la famille du défaut corrigé par 0223ae66 est traitée dans tout le périmètre core. Treize boucles nourries par `< <(…)` écrivaient elles-mêmes, ou par une fonction, vers la sortie standard ; elles lisent désormais toute leur entrée dans un tableau avant d'écrire : `vcs_pending_paths` (`_vcs.sh` et la copie de secours de `_lib.sh`), `features_matching_shared_path`, `docs_changed_since_baseline`, `feature_index_paths_match` (liste bâtie dans une variable, sans écriture), `neighbor_checkouts` (`_knowledge.sh`), `write_baseline` (`docs-baseline.sh`), `run_structural_checks` et `run_template_diff` (`aic.sh`), `compare_tree` (`check-dogfood-drift.sh`, deux boucles), `check-ai-references.sh` et `check-shims.sh` (ces trois derniers via `ko`/`ok`/`compare_file`, vus à la relecture). Même nombre de processus qu'avant (un de moins pour `feature_index_paths_match`) ; variables de boucle déclarées locales là où la boucle quittait un sous-shell. Le défaut ne touche que les lignes de 512 octets au plus (une ligne plus longue s'écrit en plusieurs morceaux, repris par le shell). Preuves sous Bash 3.2.57 : cas « producteur lent, lecteur lent » rouges 3 fois sur 3 avant (136 chemins sur 250, 158 fiches sur 250, 131 fiches sur 250 pour `docs_changed_since_baseline`, code 1), verts 3 fois sur 3 après ; 24 cas de sortie et de code identiques avant et après pour les fonctions de bibliothèque, sorties identiques pour les trois contrôles et les deux boucles d'`aic.sh` sur des écarts provoqués. Nouveau test `tests/unit/test-loop-write-no-child.sh` : deux cas de comportement et une garde qui refuse, dans `.ai/scripts` et le modèle, une boucle close par `done < <(…)` qui écrit elle-même ; rouge sur le code d'avant (19 boucles signalées), trois exceptions nommées dans `dev-batch.sh` et son miroir (périmètre workflow, lot suivant). Limites : la garde ne voit pas une écriture faite par une fonction appelée ; `aic-fleet-status.sh` (`process_project`) reste exposé hors périmètre.
- 2026-12-21 (passage de relais de `workflow` vers `core` depuis `workflow/aic-dev-chantier-autonome`, lot « boucles qui écrivent » ; confirmé par l'utilisateur le 2026-12-21 (« Oui, je confirme »), accord limité à ce lot ; bloc HANDOFF dans l'Historique de cette fiche workflow) : le test de garde `tests/unit/test-loop-write-no-child.sh` perd quatre exceptions nommées (`batch_load` et `cmd_round` de `dev-batch.sh` et de son miroir, converties) ; restent les deux de `report_build`, dont la sortie va toujours dans un fichier. Aucune autre attente du test ne change.
- 2026-12-21 (traversée par `quality/doc-freshness`, le lot de la règle de fraîcheur, passage de relais confirmé par l'utilisateur) : changement collatéral dans `_lib.sh` et son miroir, fonction `freshness_shared_exact_policy` ; règle dans `quality/doc-freshness`, Contrats. Les fonctions de l'index des fiches ne changent pas.
- 2026-12-22 (lot 1 du registre des relectures, porté par `core/aic-shell-review-evidence-deposit`) : deux fonctions ajoutées à `_lib.sh` et à son miroir, `review_registry_file` et `review_evidence_decisive_fingerprint`. Les fonctions de l'index des fiches ne changent pas.
- 2026-12-27 (traversée par `core/hooks-sans-sous-processus`, grand maillage) : `_lib.sh` : le `jq` qui lit l'index écarte les motifs sans joker qui ne couvrent pas le chemin cherché ; format, fraîcheur et contenu de l'index inchangés.
- 2026-12-29 (traversée par `workflow/aic-dev-skill`, noms de modèle par défaut des relectures) : `_lib.sh` et sa copie du gabarit changent deux noms dans `debate_review_candidates` ; aucun changement de comportement de cette fiche.
