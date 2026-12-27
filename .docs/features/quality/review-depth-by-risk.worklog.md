# Worklog — quality/review-depth-by-risk

## 2026-10-06 — source risky à un fournisseur

- `check-review-evidence.sh` admet désormais `adverse-review` au niveau `risky` uniquement avec `review_note: revue non croisée` ; le niveau calculé reste inchangé et ne descend jamais.
- Motif : décision 19 du cadrage bob-cadrage, un agent suffit ; le débat à deux devient un bonus.
- Tests : cas sans mention toujours `insufficient`, cas marqué `ok` dans `test-check-review-evidence.sh`.

## 2026-10-04 — création
- Fiche créée sur décision de Huy (revue proportionnée au risque), en autopilote.
- Correctifs du dogfood d'aic-dev (v1.8.0) livrés dans la même version v1.9.0, par la fiche `workflow/aic-dev-skill` (worklog) une fois la reprise du dogfood terminée.

## 2026-10-04 — implémentation

### Livré (worktree `ai_context.worktrees/review-depth`, branche `feat/review-depth-by-risk`, rien de commité)
- `review-level.sh` (source `template/.ai/scripts/review-level.sh.jinja`, rendu racine par `dogfood-update.sh --apply`) : niveau `trivial|standard|risky` et raisons, contrat de la fiche ; la lecture du delta est celle de `delta-fingerprint.sh`, étendu d'une option `--list` (chemins et volume par fichier).
- `check-review-evidence.sh` : `level:` lu dans l'en-tête (absent = `trivial`), issue `insufficient level=… source=… proof_level=… file=…`, `--min-level`, table niveau → sources admises (`session` seulement pour `trivial`), `invalid reason=level-invalide`, `error reason=niveau-indisponible`. Les autres issues et la ligne `ok` sont inchangées.
- `adverse-review.sh --out` : écrit `level:` (après `source:`) ; la ligne `ADVERSE_REVIEW:` est inchangée.
- `_lib.sh` : `_read_yaml_list` (généralisation de `_read_coverage_list`, qui y délègue), `project_config_list`, `feature_doc_requires` (extrait de `check-feature-docs.sh`, qui garde un alias).
- Textes : `dev.md` (section « NIVEAU DE REVUE », étape 5 « Niveau puis revue », cas D, règles), `initiative-contract.md` (ligne `Exécution` : `revue <niveau> (raisons)`), `aic-ship`, `aic-review` (Claude et Codex), `quality-gate.md`, `QUALITY_GATE.md`, `feature-done.md`.
- Tests : `tests/unit/test-review-level.sh` (nouveau), `test-check-review-evidence.sh`, `test-delta-fingerprint.sh`, `test-adverse-review.sh` étendus ; `tests/smoke-test.sh` (déclaration du test, présence du script dans le scaffold).

### Décisions et écarts à relire
- Voir « Choix d'implémentation » de la fiche. Écarts à la lettre de la rédaction : miroirs `template/` des motifs de gate ; signaux par nom (auth, données) limités aux fichiers qui ne sont pas de la documentation ; fiches exclues du signal « fiche couvrante » ; `touches` directs seulement.
- Arbitrages du lead appliqués (2026-10-04) : (1) consignes d'agent (`.ai/rules/**`, `.ai/agent/**`, `.ai/index.md`, `.ai/reminder.md`, `AGENTS.md`, `CLAUDE.md`, sources `template/` comprises) : jamais de la documentation, `standard` au minimum, raison `agent-instructions:<chemin>` ; (2) signal `risky` étendu à `delta-fingerprint.sh`, `review-level.sh`, `adverse-review.sh`, `dev.md` et aux skills `aic-ship/**` et `aic-dev/**` (Claude et Codex, sources `template/` comprises), raison `gate:<chemin>`. Tests dans `test-review-level.sh`.
- Coût : le calcul du niveau reconstruit un index temporaire du maillage (environ 3 s sur ce dépôt) ; il n'a lieu que lorsqu'une preuve valide porte l'empreinte courante.

### Evidence
- `bash tests/smoke-test.sh` : PASS.
- `for t in tests/unit/*.sh` : 80 tests, 0 KO ; les trois tests du niveau, de la preuve et de l'empreinte passent aussi sous bash 3.2 (`/bin/bash`).
- `shellcheck -S error` sur `.ai/scripts/*.sh`, hooks exécutables et `tests/**/*.sh` : 156 fichiers, sans sortie.
- Démonstration en scaffold Copier : delta de 5 lignes de doc ⇒ `trivial` ; script ⇒ `standard` (preuve `adverse-review` acceptée) ; `.githooks/pre-commit` ⇒ `risky` ; preuve `adverse-review` refusée (`insufficient level=risky source=adverse-review`), preuve `ai-debate` de niveau `risky` acceptée.

### Lignes proposées pour la release v1.9.0 (non écrites)
- CHANGELOG, `### Ajouté` : **`quality/review-depth-by-risk`** : la profondeur de la revue suit le risque du delta. `review-level.sh` calcule `trivial`, `standard` ou `risky` (gate, hooks, authentification, droits, chiffrement, secrets, migrations, contrat déclaré par une fiche couvrante, `review.risky_paths`) ; `check-review-evidence.sh` refuse (`insufficient`) une preuve dont la `source` ou le `level:` ne couvre pas ce niveau (`--min-level`, `review.min_level`, `review.trivial_max_lines`) ; `adverse-review.sh` écrit `level:` ; `aic-dev`, `aic-ship` et `aic-review` choisissent débat, passe adverse ou relecture en session selon le niveau.
- CHANGELOG, `### Modifié` : **`delta-fingerprint.sh --list`** (volume par fichier, sortie par défaut inchangée) ; `_lib.sh` : `project_config_list`, `_read_yaml_list`, `feature_doc_requires`.
- MIGRATION `## v1.8 → v1.9` : les preuves de revue déjà déposées sans `level:` valent `trivial` : elles restent valables pour un delta de documentation, et sont refusées (`insufficient`) pour un delta `standard` ou `risky` ; une relecture en session (`source: session`) ne vaut plus que pour un delta `trivial`. Aucune action sur les projets scaffoldés : `review.*` est facultatif et absent par défaut.

## 2026-10-04 — corrections après revue croisée

Revue croisée Codex du lot v1.9.0 : `blocked`, six constats vérifiés et endossés, tous du type « niveau de revue trop bas ». Principe ajouté aux Invariants : toute lecture impossible, partielle ou ambiguë donne `REVIEW_LEVEL: error`, jamais un niveau par défaut. Corrigé (détail dans « Corrections après revue croisée » de la fiche) :
1. Commentaires YAML (`_lib.sh` : listes, sections, scalaires, `feature_doc_requires`) et booléens non reconnus ⇒ `error`.
2. Maillage complet et valide exigé (index JSON, fiches ignorées, matcher, motifs non supportés, recherche) ⇒ `error`.
3. Fiches couvrantes lues depuis l'index (`--staged`) ou `--head` (plage), signaux unis avec la version de base.
4. Sources `template/…jinja` jugées aussi sur leur chemin rendu.
5. `review.trivial_max_lines` : `^[1-9][0-9]{0,3}$`, sinon `error`.
6. `dev.md` : preuve et discussion scannées hors du dépôt avant copie ; le cas D n'indexe plus rien.
Tests : `test-review-level.sh` (commentaires, maillage, union base/périmètre, sources de template, seuil) et `test-read-yaml-scalar.sh` étendus.

## 2026-10-04 — seconde passe de revue croisée
- Codex (seconde passe, effort medium) : les six constats de la première passe sont fermés ; un nouveau
  constat élevé — `doc.requires` écrit en ligne (`requires: {api_contract: true}`) ou `doc: {…}` n'était pas
  lu et passait pour une clé absente (niveau `standard` au lieu de `risky`). Corrigé en session dans
  `feature_doc_requires` (`_lib.sh`) : ces formes rendent `?` (illisible), donc `REVIEW_LEVEL: error` ; test
  « requires en ligne » ajouté à `test-review-level.sh`. L'adaptation de `test-adverse-review.sh` conserve
  toutes ses assertions (comparé à HEAD par le reviewer).

## 2026-10-04 — DONE

### Evidence
- Tests : `bash tests/smoke-test.sh` ✅ ; `for t in tests/unit/*.sh` ✅ (80) ; shellcheck `-S error` ✅ (156 fichiers)
- Contrôles : drift, parité, shims, check-features, check-feature-docs `--strict`, coverage `--strict`, fraîcheur ✅
- Revue croisée Codex en deux passes (7 constats, tous du type « niveau trop bas », fermés), archivée sous `review-depth-by-risk/revues-croisees/`
- CI GitHub indisponible ce jour (facturation du compte) : validation locale.

### Livraison
- Livrée en v1.9.0 avec les correctifs du dogfood d'`aic-dev`.

## 2026-11-30 — Réouverture

- Raison : la criticité décidée au cadrage (`doc.level: full`) doit piloter la profondeur de revue, décision utilisateur en session (suite du lot « modèle de revue proportionné au niveau », commit 5017e19).
- HANDOFF accepté vers `core/feature-mesh` pour extraire `feature_doc_level` dans `_lib.sh`.

## 2026-11-30 — Revues du lot `critical:`

- Revue 1 (`review/2026-11-30-42e2847f.md`) : go avec réserves, 3 constats corrigés (indentation et doublon de `doc.level`, section déploiement, chiffre de fiches).
- Revue 2 (`review/2026-11-30-1d7ca678.md`) : go avec réserves, 3 constats corrigés en seconde ronde autorisée par l'utilisateur (tests portables macOS, message de doublon, section Validation).
- Revue 3 (`review/2026-11-30-b31071eb.md`) : go avec réserves ; réserve restante (note) : la puce « Validation » attribue des cas au mauvais test ; remettre « trivial par volume et par type, standard par défaut, relèvement, erreur » sur `test-review-level.sh` et citer le test de `check-feature-docs.sh` à part.

## 2026-12-16 10:45 — DONE

### Evidence
- Build : `bash tests/smoke-test.sh` ✅ (rendus du gabarit)
- Tests : `tests/unit/test-review-level.sh`, rejoué par la suite complète exigée avant le commit de clôture
- Revue du delta : `review-depth-by-risk/review/2026-12-16-268e75af.md` (codex, go avec réserves ; les deux contrôles que son bac à sable n'a pas pu lancer sont verts hors bac à sable)
- Non-régression : la clôture n'est commitée que sur `BASELINE: ok`

### Résumé livré
- Revue risquée pour les fiches en `doc.level: full` (`3810ed5a`, sur `main`).
- Section « Validation » corrigée selon la réserve N4 de `review/2026-11-30-b31071eb.md`.

### Commit suggéré
docs(quality): clôturer la fiche review-depth-by-risk

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/review-level.sh`, `template/.ai/scripts/review-level.sh.jinja`, `tests/unit/test-review-level.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-21 — Réouverture
- Raison : avec `review.min_level: risky` commité et `.ai/project/config.yml` remplacé par un dossier, `review-level.sh --staged` rendait `REVIEW_LEVEL: standard`, code 0 : le lecteur commun signalait la lecture impossible par le code 2 (contrat du commit `5d8a38ff`), que le script prenait pour « pas de réglage ».
- Périmètre : `review-level.sh` et son miroir, `tests/unit/test-review-level.sh`. Le lecteur (`_lib.sh`) n'est pas modifié.

## 2026-12-21 — Clôture
- Correction : les cinq lectures de `review.*` (présence de `trivial_max_lines`, sa valeur, `min_level`, `risky_paths` lu en scalaire puis en liste) regardent le code du lecteur ; le code 2 sort par `err` en `REVIEW_LEVEL: error reason=configuration-illisible:review.<clé>`, code 1. La ligne « configuration illisible » du lecteur reste sur la sortie d'erreur.
- Tests : `test-review-level.sh` rouge avant la correction (26 assertions en échec), vert après. Cas réels : dossier à la place du fichier, fichier sans droit de lecture, `.ai/config.yml` illisible pour une clé que le projet ne déclare pas ; chaque lecture une à une par une copie des scripts qui simule l'échec ; clé absente et fichier absent inchangés.
- Sorties normales identiques à l'octet près (sortie, erreurs, code) avant et après sur huit plages et options de ce dépôt.
- Appelants : `check-review-evidence.sh` rend `error reason=niveau-indisponible` sur un code non nul ; `adverse-review.sh` omet `level:` ; la barrière traite une relecture `error` comme non valide. Aucun ne prend l'erreur pour un niveau bas.
- Hors lot (autres périmètres) : `_lib.sh` (`freshness_shared_exact_policy`, `debate_review_candidates`), `check-commit-features.sh:126`, `knowledge.sh` lignes 1403, 1407 et 1413.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- test adapté à Git Bash, mêmes vérifications ailleurs : `test-review-level.sh`.
