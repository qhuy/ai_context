---
id: review-depth-by-risk
scope: quality
title: Revue proportionnée au risque — trois niveaux calculés depuis le delta
status: done
type: feature
description: "La preuve de revue reste exigée à chaque GO, mais sa profondeur suit le risque du delta : trivial (relecture en session), standard (une passe adverse), risqué (débat AI Debate arbitré par grille). Le niveau est calculé, annoncé, relevable, jamais abaissé automatiquement."
depends_on:
  - quality/review-evidence-gate
  - workflow/aic-dev-skill
  - core/aic-review-adverse-ai
touches:
  - .ai/scripts/review-level.sh
  - template/.ai/scripts/review-level.sh.jinja
  - tests/unit/test-review-level.sh
touches_shared:
  - .ai/scripts/check-review-evidence.sh
  - template/.ai/scripts/check-review-evidence.sh.jinja
  - .ai/scripts/delta-fingerprint.sh
  - template/.ai/scripts/delta-fingerprint.sh.jinja
  - .ai/scripts/adverse-review.sh
  - template/.ai/scripts/adverse-review.sh.jinja
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - .ai/scripts/check-feature-docs.sh
  - template/.ai/scripts/check-feature-docs.sh.jinja
  - .ai/workflows/dev.md
  - template/.ai/workflows/dev.md.jinja
  - .ai/workflows/quality-gate.md
  - template/.ai/workflows/quality-gate.md.jinja
  - .ai/workflows/feature-done.md
  - template/.ai/workflows/feature-done.md.jinja
  - .ai/quality/QUALITY_GATE.md
  - template/.ai/quality/QUALITY_GATE.md.jinja
  - .ai/agent/initiative-contract.md
  - template/.ai/agent/initiative-contract.md.jinja
  - .claude/skills/aic-ship/**
  - .agents/skills/aic-ship/**
  - template/.claude/skills/aic-ship/**
  - template/.agents/skills/aic-ship/**
  - .claude/skills/aic-review/**
  - .agents/skills/aic-review/**
  - template/.claude/skills/aic-review/**
  - template/.agents/skills/aic-review/**
  - tests/unit/test-check-review-evidence.sh
  - tests/unit/test-delta-fingerprint.sh
  - tests/unit/test-adverse-review.sh
  - tests/smoke-test.sh
keywords:
  - le débat de revue est trop cher pour un petit correctif
  - quel niveau de revue pour ce changement
  - revue légère pour une doc, revue complète pour la sécurité
  - relever le niveau de revue d'un lot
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
  phase: done
  step: ""
  blockers: []
  resume_hint: "Reprise du 2026-12-21 close (configuration illisible : REVIEW_LEVEL: error, jamais un niveau) ; feature clôturée le 2026-12-21"
  updated: 2026-12-21
---

# Revue proportionnée au risque — trois niveaux calculés depuis le delta

## Résumé

Depuis la v1.8.0, tout `GO` exige une preuve de revue liée au delta (`quality/review-evidence-gate`) et
`aic-dev` fait systématiquement relire par un débat AI Debate. Mesuré sur la session du 2026-10-04 : le
débat a trouvé 21 constats bloquants sur du code sensible (gates, secrets, contrats), dont plusieurs aux
passes 2 et 3 ; sur un petit correctif de CI (dogfood), il a coûté une demi-heure pour presque rien.
Décision du mainteneur : la profondeur de revue suit le risque. Trois niveaux, calculés depuis le delta :

| Niveau | Quand | Revue exigée | Preuve acceptée (`source`) |
|---|---|---|---|
| `trivial` | uniquement docs/commentaires/config non sensible, petit volume, aucun signal de risque | relecture en session | `session`, `adverse-review`, `ai-debate` |
| `standard` | tout le reste sans signal de risque | une passe adverse (`adverse-review.sh`) | `adverse-review`, `ai-debate` |
| `risky` | un signal de risque (voir Contrats) | débat arbitré par la grille | `ai-debate` |

## Objectif

Garder le plancher (aucun `GO` sans preuve liée au delta exact) tout en ne payant le débat que là où il
rapporte, et rendre ce choix calculé, visible et traçable plutôt que laissé au jugement du moment.

## Périmètre

### Inclus

- Script `review-level.sh [--staged | --base=<ref> --head=<ref>]` : niveau et raisons.
- Exigence de niveau dans `check-review-evidence.sh` (la preuve doit avoir une `source` admise pour le
  niveau du delta), option `--min-level` pour relever.
- Configuration project-owned : `review.risky_paths` (globs supplémentaires), `review.trivial_max_lines`,
  `review.min_level` (plancher du projet).
- Lecture du delta partagée : option `--list` de `delta-fingerprint.sh` ; helpers de `_lib.sh`
  (`project_config_list`, `_read_yaml_list`, `feature_doc_requires`) ; `level:` écrit par `adverse-review.sh`.
- Textes : `dev.md` (étape de revue selon le niveau, niveau annoncé dans `Exécution :`), le contrat
  d'initiative (forme de la ligne `Exécution`), `aic-ship`, `aic-review`, `quality-gate.md`, `QUALITY_GATE.md`,
  `feature-done.md` (issue `insufficient`).

### Hors périmètre

- La justesse d'une revue : le niveau dit quelle revue est exigée, pas si elle est bonne.
- Un quatrième niveau ou une note de risque continue.

## Invariants

- Aucun `GO` sans preuve liée à l'empreinte exacte du delta (inchangé).
- Le niveau n'est jamais abaissé par un agent : seul un relèvement (`--min-level`, `review.min_level`) est
  possible ; un abaissement n'existe pas.
- Un seul signal de risque suffit à classer `risky` ; dans le doute, le niveau supérieur.
- Calcul déterministe et en lecture seule ; sortie machine stable.
- **Toute lecture impossible, partielle ou ambiguë donne `REVIEW_LEVEL: error` (bloquant), jamais un niveau par
  défaut** : delta, configuration, maillage des fiches, frontmatter d'une fiche couvrante, booléen non reconnu.

## Décisions

- **Signaux de risque** (un seul suffit pour `risky`) : chemin touchant à l'authentification, aux droits,
  au chiffrement ou aux secrets ; migration ou schéma de données ; scripts de gate et hooks
  (`.ai/scripts/check-*`, `.githooks/**`, `.ai/workflows/quality-gate.md`) ; contrat public déclaré par
  une fiche couvrante (`doc.requires.api_contract`, `auth`, `data` ou `rollout` à `true`, ou `type:
  contract`) ; fiche couvrante déclarée critique (`doc.level: full`, ajouté le 2026-11-30) ; globs
  `review.risky_paths` du projet. Les listes de motifs de chemins sont des constantes du
  script, documentées et testées.
- **Trivial** seulement si **tous** les fichiers sont de la documentation (`*.md` hors procédures
  `.ai/workflows/**` et skills, `.docs/**`) et que le volume reste sous `review.trivial_max_lines` (défaut
  40 lignes ajoutées ou supprimées).
- **Le niveau voyage avec la preuve** : en-tête de preuve enrichi d'un champ `level:` ; une preuve d'un
  niveau inférieur à celui recalculé est refusée (`REVIEW_EVIDENCE: insufficient`).
- **Annonce** : la ligne `Exécution :` d'une proposition de lot porte `revue <niveau> (raisons)`.
  Avant tout delta, le niveau est estimé depuis les `touches` de la fiche ; l'étape de revue de `aic-dev`
  le calcule sur le delta réel, avec pour plancher tout niveau déjà exigé dans le run.

### Corrections après revue croisée (2026-10-04, six constats Codex endossés par le lead)

Principe : toute lecture impossible, partielle ou ambiguë donne `error`, jamais un niveau par défaut.

- **Commentaires YAML** : `_read_yaml_list`, `_read_yaml_scalar`, `_config_file_has_key` et
  `feature_doc_requires` retirent un commentaire seulement après un espace et hors guillemets ; une section ou une
  clé suivie d'un commentaire est reconnue ; un commentaire seul ne termine pas une liste. Un booléen de
  `doc.requires` qui n'est ni `true` ni `false` (valeur absente après la clé comprise) est une erreur
  (`fiche-booleen-invalide:<id>`). `review.risky_paths` en style flux (`[a, b]`) ou avec un glob non supporté :
  erreur (`risky-paths-invalide`).
- **Maillage complet et valide** : index non JSON ou sans `features[]` (`index-invalide`) ; nombre de fiches de
  l'index différent de celui du disque, signe d'une fiche ignorée par la construction (`index-incomplet`, vérifié
  sur l'index construit, pas sur un index fourni) ; matcher qui ne compile pas tous les motifs
  (`matcher-incomplet`) ; motif de `touches` non supporté (`touches-non-supporte`) ; recherche en échec
  (`recherche-en-echec`) ; frontmatter ambigu (`fiche-illisible:<id>`, auparavant `risky`).
- **Métadonnées du périmètre** : les signaux d'une fiche couvrante sont l'union de sa version du périmètre
  (index pour `--staged`, `--head` pour une plage, fichier pour le non commité) et de sa version de base (`HEAD`,
  merge-base ou `--base`) : retirer un indicateur contractuel dans le delta ne baisse jamais le niveau. Limite
  assumée : la couverture (`touches`) vient du maillage du répertoire de travail, pas de celui de l'index ou de la
  plage.
- **Sources de template** : les motifs gate, auth, données, consignes d'agent et `review.risky_paths` sont aussi
  appliqués au chemin rendu (sans `template/` ni `.jinja`) ; la classification « documentation » reste sur le chemin
  brut.
- **Seuil** : `review.trivial_max_lines` doit valoir `^[1-9][0-9]{0,3}$` (1 à 9999, sans zéro initial) ; clé présente
  et vide : erreur ; clé absente : 40.
- **`dev.md`** : la preuve et la discussion s'écrivent et se scannent hors du dépôt (`$TMP/export/`) avant toute
  copie dans le dossier des preuves ; correspondance : rien n'est copié, cas D ; le cas D n'exécute plus aucun
  `git add`.

### Choix d'implémentation (2026-10-04)

- **Réutilisation** (`.ai/rules/utility-reuse.md`) : la lecture du delta est celle de
  `delta-fingerprint.sh`, étendue d'une option `--list` (chemins et volume par fichier, mêmes exclusions,
  mêmes erreurs, même index temporaire) : `review-level.sh` n'a pas de seconde lecture. Fiches couvrantes :
  matcher compilé du mesh (`_compile_feature_matcher_plan`, `features_matching_path`, touches directs) sur un
  index temporaire, sans écriture. `doc.requires.<flag>` : `feature_doc_requires`, extrait de
  `check-feature-docs.sh` vers `_lib.sh` (le script en garde un alias, comportement identique).
  `review.risky_paths` : `project_config_list` (nouveau) sur `_read_yaml_list`, généralisation de
  `_read_coverage_list` qui y délègue ; globs comparés par `path_matches_touch`. Scalaires :
  `project_config_scalar`. Aucun nouvel utilitaire générique créé.
- **Moratoire bash** (`CONTRIBUTING.md`) : le bash est justifié ici parce que le script vit avec les autres
  scripts de gate, partage leurs helpers (mesh, config, lecture du delta) et ne contient qu'une classification
  par motifs constants et un plafond de raisons ; pas de parsing YAML, de graphe ni de score nouveaux.
- **Motifs** (constantes de `review-level.sh`, testées) : gate = outillage qui décide d'un GO ou d'un push
  (arbitrage du lead, 2026-10-04) : `.ai/scripts/check-*`, `delta-fingerprint.sh`, `review-level.sh`,
  `adverse-review.sh`, `.githooks/**`, `.ai/workflows/quality-gate.md` et `dev.md`, skills `aic-ship/**` et
  `aic-dev/**` (Claude et Codex), avec leurs sources sous `template/` (un hook modifié côté template est aussi
  risqué que côté runtime) ; authentification, droits, chiffrement, secrets = mot entier dans le chemin
  (`auth`, `login`, `secret`, `token`, `crypto`, `permission`, `acl`…, jamais `author`) ou extension
  `.pem|.key|.pfx|.p12|.jks`, ou `.env*` ; données = dossiers `migration(s)/`, `schema(s)/`, fichiers
  `.sql|.ddl|.prisma`.
- **Interprétations de la rédaction** : les signaux par nom (auth, données) ne s'appliquent qu'aux fichiers qui
  ne sont pas de la documentation (une doc nommée `auth.md` reste de la doc) ; gate et `review.risky_paths`
  s'appliquent à tout chemin ; les fiches (dossier des fiches) ne déclenchent pas le signal « fiche
  couvrante » (une fiche se couvre elle-même par convention) ; seule la couverture par `touches` compte, pas
  `touches_shared` ; un frontmatter ambigu de fiche couvrante est une erreur (`fiche-illisible:<id>`) ;
  `doc.level: full` n'est pas un signal à lui seul. Est documentation : `*.md` hors `.ai/workflows/**`, chemins
  `skills/` et consignes d'agent, et tout le dossier documentaire. **Consignes d'agent** (arbitrage du lead,
  2026-10-04) : `.ai/rules/**`, `.ai/agent/**`, `.ai/index.md`, `.ai/reminder.md`, `AGENTS.md`, `CLAUDE.md` et
  leurs sources `template/` changent le comportement des agents : jamais de la documentation, niveau
  `standard` au minimum, raison `agent-instructions:<chemin>`.
- **Seuil** : `trivial` jusqu'à `review.trivial_max_lines` lignes incluses (défaut 40) ; un volume illisible
  (binaire, TFVC) n'est jamais trivial.
- **Plancher et erreurs** : `review.min_level` et `--min-level` relèvent, jamais ne descendent ; une valeur de
  configuration illisible est une erreur (`min-level-invalide`, `trivial-max-lines-invalide`), jamais un
  défaut ; un fichier de configuration présent qui ne se lit pas aussi (`configuration-illisible:review.<clé>`) ; un maillage illisible aussi (`index-indisponible`). `review.*` n'est pas scaffoldé dans
  `.ai/config.yml` : une clé que rien ne scaffolde ne rejoint pas le contrat gelé.
- **`check-review-evidence.sh`** : le niveau n'est calculé que lorsqu'une preuve valide, non `blocked`, porte
  l'empreinte courante (`missing`, `stale`, `invalid`, `blocked` gardent leur issue et leur coût). La preuve
  doit à la fois déclarer un `level:` au moins égal au niveau exigé et une `source` (premier mot) admise ;
  une `source` hors table est refusée à tout niveau. `level:` présent mais illisible : `invalid
  reason=level-invalide`. La ligne `ok` ne change pas. `adverse-review.sh` écrit `level:` après `source:` ;
  si le niveau n'a pas pu être calculé la ligne est omise (la preuve vaut alors `trivial`).

## Comportement attendu

`bash .ai/scripts/review-level.sh --staged` rend `REVIEW_LEVEL: standard reasons=…`. Un delta qui touche
`.githooks/pre-commit` rend `risky reasons=gate:.githooks/pre-commit`. `check-review-evidence.sh` refuse
une preuve `source: adverse-review` pour un delta `risky`, sauf si elle porte
`review_note: revue non croisée`, preuve du repli explicite à un seul
fournisseur dans un contexte neuf. `aic-dev` préfère le débat à deux pour
`risky`, mais l'absence du second fournisseur ne bloque jamais.

## Contrats

- `delta-fingerprint.sh --list` : une ligne par fichier `<ajoutées><TAB><supprimées><TAB><chemin>` (`?` si le
  compte est illisible), `DELTA: empty` ou `DELTA: error reason=…` comme sans option ; la sortie par défaut est
  inchangée.
- `review-level.sh` : première ligne `REVIEW_LEVEL: trivial|standard|risky reasons=<r1,r2,…>` ; code 0 ;
  1 si le delta est illisible (`REVIEW_LEVEL: error`), jamais un niveau par défaut sur erreur.
- `review-level.sh` : raisons possibles `gate:<chemin>`, `auth:<chemin>`, `data:<chemin>`, `config:<chemin>`,
  `contract:<scope>/<id>`, `critical:<scope>/<id>`, `fiche-illisible:<scope>/<id>`, `non-doc:<chemin>`, `docs-only`, `lines=<N>`,
  `volume:<N>><max>`, `volume-inconnu`, `delta-vide`, `min-level:<niveau>` ; six raisons au plus, le reste
  compté (`+N`). Erreurs : `delta-illisible`, `index-indisponible`, `jq-absent`, `tmp-indisponible`,
  `min-level-invalide`, `trivial-max-lines-invalide`, `configuration-illisible:review.<clé>`, `fiche-niveau-invalide:<scope>/<id>` (`doc.level` hors `brief|standard|full`).
- `check-review-evidence.sh` : nouvelle issue `insufficient level=<niveau> source=<source>` (code 1), suivie de
  `proof_level=<niveau déclaré> file=<fichier>` ; `--min-level=<niveau>` relève le niveau calculé ;
  `error reason=niveau-indisponible` si le niveau n'a pas pu être calculé ; `invalid reason=level-invalide`.
- En-tête de preuve : champ `level:` ajouté (les preuves v1.8.0 sans `level:` sont lues comme `trivial`,
  donc refusées pour `standard`/`risky`).

## Validation

- Tests unitaires `tests/unit/test-review-level.sh` : chaque signal de risque (dont `doc.level: full`,
  y compris entre guillemets et commenté, et à toute indentation (4 espaces, tabulation) ; `brief` reste
  standard ; valeur inconnue ⇒ error ; clé en double ⇒ error `fiche-illisible`) ; trivial par volume et
  par type, standard par défaut, relèvement, erreur.
- Test `tests/unit/test-feature-docs-placeholder-heuristic.sh` : `doc.level` en double bloquant en
  strict, message nommé.
- Tests de `check-review-evidence.sh` : `insufficient` pour chaque combinaison niveau/source, preuve
  v1.8.0 sans `level:`.
- Smoke, boucle `tests/unit`, shellcheck, drift, parité ; check-features/docs/coverage/freshness.

## Déploiement / rollback

- v1.9.0 (MINOR) avec les correctifs du dogfood d'`aic-dev` ; MIGRATION v1.8 → v1.9 : les preuves déjà
  déposées sans `level:` comptent comme `trivial`.
- Rollback : rester en v1.8.0.
- Prochaine version (signal `critical:`) : dans un projet issu du template, tout delta qui touche les fichiers d'une fiche en `doc.level: full` passe en revue `risky` ; une valeur de `doc.level` hors `brief|standard|full`, ou en double, devient une erreur de `review-level.sh` qui bloque la livraison des fichiers de cette fiche (avant : simple avertissement de `check-feature-docs.sh` sur une fiche non terminée). Action : corriger `doc.level`, ou assumer la revue `risky`. À reporter dans le CHANGELOG et la note de migration de la version.
- Rollback : retirer le bloc `doc.level` d'`eval_fiche` dans `review-level.sh` ; `feature_doc_level` peut rester.

## Historique / décisions

- 2026-12-21 : réouverture courte. Le lecteur commun rend le code 2 quand un fichier de configuration présent ne se lit
  pas ; `review-level.sh` prenait ce code pour « pas de réglage » et abaissait le niveau sans erreur. Chaque lecture
  de `review.*` regarde désormais ce code et sort en `error reason=configuration-illisible:review.<clé>`. Sorties
  normales inchangées. Détail et preuves : worklog, entrées du 2026-12-21.

- 2026-11-30 : réouverture. Une fiche couvrante en `doc.level: full` rend le delta `risky` (raison `critical:<scope/id>`), sans s'ajouter à `contract:`. Union base/périmètre comme pour les contrats : passer une fiche de `full` à `standard` dans le delta ne baisse pas le niveau. Lecture de `doc.level` extraite vers `_lib.sh` (`feature_doc_level`, HANDOFF accepté vers `core/feature-mesh`) au lieu d'une copie locale (`.ai/rules/utility-reuse.md`) : réutiliser l'existant de `check-feature-docs.sh`, étendu au commentaire final ; lecture étendue à toute indentation et clé en double signalée `?` (erreur `fiche-illisible`) après revue ; résultat identique à l'ancienne lecture sur 116 fiches (dépôt et template, hors worklogs et preuves de revue), dont 22 en `full`.

- 2026-10-04 : créée sur décision de Huy après mesure du coût et du rendement du débat systématique
  (cadrage bob-cadrage `workflow/dev-autonome-revue-par-debat`, décision 12).
- 2026-10-17 (lot Q0, porteur `quality/review-evidence-gate`) : `review-level.sh` classe aussi en `gate:` les gates d'arrêt et leur câblage agent (`stop-doc-gate.sh`, `stop-sequence.sh`, `.claude/settings.json`, `.codex/hooks.json`), la configuration (`.ai/config.yml`, `.ai/project/config.yml`), les workflows GitHub, les consignes d'entrée (`AGENTS.md`, `CLAUDE.md`, `.ai/index.md`, `.ai/reminder.md`, consignes Copilot) et `QUALITY_GATE.md` : un changement de ces fichiers modifie ce qui décide d'un GO. Effet : davantage de deltas `risky`, donc des revues plus exigeantes sur ces surfaces.
- 2026-10-17 (lot des résidus de revue, après fusion dans main) : `review-level.sh --help` lit tout l'en-tête commenté au lieu des lignes 2 à 52, qui omettaient la fin du contrat de configuration (constat mineur de la revue Q0) ; test ajouté.
