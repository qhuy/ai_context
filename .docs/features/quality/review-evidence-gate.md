---
id: review-evidence-gate
scope: quality
title: Plancher qualité commun — revue liée au delta et non-régression hors cadrage
status: done
type: feature
description: "aic-ship refuse GO sans une preuve de revue rattachée à l'empreinte exacte du delta, et la quality gate cherche les régressions hors cadrage (suite complète base/branche, surfaces partagées) ; même plancher en conversation et en développement autonome."
depends_on:
  - core/aic-review-adverse-ai
  - core/aic-review-application-skill
  - workflow/intentional-skills
  - quality/doc-freshness
touches:
  - .ai/scripts/delta-fingerprint.sh
  - template/.ai/scripts/delta-fingerprint.sh.jinja
  - .ai/scripts/check-review-evidence.sh
  - template/.ai/scripts/check-review-evidence.sh.jinja
  - .ai/scripts/check-baseline-regression.sh
  - template/.ai/scripts/check-baseline-regression.sh.jinja
  - tests/unit/test-delta-fingerprint.sh
  - tests/unit/test-check-review-evidence.sh
  - tests/unit/test-check-baseline-regression.sh
  - tests/unit/test-read-yaml-scalar.sh
touches_shared:
  - .ai/scripts/adverse-review.sh
  - template/.ai/scripts/adverse-review.sh.jinja
  - .ai/workflows/quality-gate.md
  - template/.ai/workflows/quality-gate.md.jinja
  - .ai/quality/QUALITY_GATE.md
  - template/.ai/quality/QUALITY_GATE.md.jinja
  - .ai/workflows/feature-done.md
  - template/.ai/workflows/feature-done.md.jinja
  - .claude/skills/aic-ship/**
  - .agents/skills/aic-ship/**
  - template/.claude/skills/aic-ship/**
  - template/.agents/skills/aic-ship/**
  - .ai/scripts/aic.sh
  - template/.ai/scripts/aic.sh.jinja
  - tests/smoke-test.sh
keywords:
  - refuser GO sans revue du delta exact
  - une revue périmée ne vaut plus après un nouveau commit
  - régression hors cadrage cherchée par la gate
  - suite de tests complète sur la base et sur la branche
  - même plancher qualité en conversation et en autonome
external_refs:
  cadrage_reference: "bob-cadrage .docs/features/workflow/dev-autonome-revue-par-debat.md (grille A–D, critère A6)"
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
  resume_hint: "feature clôturée le 2026-10-04, livrée en v1.8.0"
  updated: 2026-10-04
---

# Plancher qualité commun — revue liée au delta et non-régression hors cadrage

## Résumé

Aujourd'hui le plancher garanti d'un développement est documentaire : fiche et fraîcheur sont
forcées, tests, revue et non-régression ne le sont pas. `QUALITY_GATE.md` classe l'evidence
build/tests en « commandes lancées localement et rapportées », `aic-review` est optionnelle, et le
`GO` d'`aic-ship` est rendu par l'agent sur la foi d'un texte. Le HANDOFF de
`core/aic-review-application-skill` (« intégrer l'evidence de revue applicative dans `aic-ship` et
`feature-done` si le déclenchement doit devenir bloquant ») n'a jamais été soldé.

Cette feature le solde par trois mécaniques déterministes : une **empreinte du delta**
(`delta-fingerprint.sh`) ; une **preuve de revue** persistée dans le dossier de support de la fiche
et rattachée à cette empreinte (`check-review-evidence.sh`, alimenté par `adverse-review.sh` ou par un
débat AI Debate) ; un **contrôle de non-régression** qui rejoue la suite complète sur la base et sur
la branche (`check-baseline-regression.sh`). `aic-ship` refuse `GO` sans preuve de revue valide pour
le delta courant. Le plancher est identique en conversation et dans le futur skill `aic-dev`.

## Objectif

Rendre non sautables les trois étapes dont l'absence a causé les incidents réels : la revue
croisée du delta exact, la recherche des régressions hors du périmètre demandé, et la distinction
entre un rouge introduit et un rouge préexistant.

## Périmètre

### Inclus

- `delta-fingerprint.sh [--staged | --base=<ref> --head=<ref>]` (sans option : non commité).
- Champ `delta=` dans la ligne `ADVERSE_REVIEW: ok …` et en-tête de preuve dans le fichier `--out`.
- `check-review-evidence.sh <scope/id> [périmètre] [--warn]`.
- `check-baseline-regression.sh [--base=<ref>]` et la clé project-owned `quality.full_test_cmd`.
- Textes : `aic-ship` (étape bloquante), `feature-done` (evidence), `quality-gate.md` (phase de
  non-régression), `QUALITY_GATE.md` (tableau auto/humain, evidence).
- `aic.sh ship [<scope/id>]` affiche l'état de la preuve de revue et de la non-régression dans son rapport (sans changer son code retour).
- `aic-review` (étape « reviewer adverse », deux miroirs) : indique où déposer la revue (`--out=…/review/…`) ; seule retouche des skills hors liste initiale, nécessaire pour que la preuve existe.

### Hors périmètre

- Le skill `aic-dev` : fiche `workflow/aic-dev-skill`.
- Tout jugement automatique de la qualité d'une revue : le script vérifie l'existence, l'empreinte et
  le verdict, pas la justesse des constats.
- La comparaison test par test : le contrôle de non-régression compare le résultat global de la suite
  (vert/rouge) sur base et branche ; le détail reste au lecteur.

## Invariants

- `aic.sh ship` rend toujours 0 et imprime `## AIC Ship` (contrat du smoke) ; le refus de `GO` passe par
  le texte du workflow qui exige `check-review-evidence.sh` vert.
- Une preuve de revue ne vaut que pour l'empreinte exacte qu'elle porte : tout changement du delta la
  périme.
- Un verdict `blocked`, une sortie vide, tronquée ou de repli ne valent jamais preuve.
- Sans `quality.full_test_cmd`, la non-régression est déclarée `skipped` avec sa raison, jamais
  présentée comme verte.
- Les scripts sont en lecture seule sur le code (hors worktree temporaire de base supprimé en fin).
- Bash 3.2, shellcheck `-S error`, aucun Jinja résiduel.
- Les exclusions des preuves et des worklogs s'appliquent dès l'ajout sur l'index temporaire : ces
  fichiers ne passent jamais par les filtres git, quel que soit le mode (fiches suivies ou hors VCS).
- Quand le dossier des fiches est ignoré par git, `check-baseline-regression.sh` ne construit pas de clé :
  ni mémorisation ni `--reuse`, car une suite qui lit les fiches ne serait jamais invalidée par l'empreinte.

## Décisions

- **Empreinte = SHA-256 de la liste triée des chemins + du diff binaire** du périmètre (`git diff
  --binary` selon le mode, fichiers non suivis inclus en non commité). TFVC : chemins en attente +
  `_file_sha256` de chaque fichier. Préfixe `sha256:`. Réutilise `_vcs.sh` et `_file_sha256`
  (`.ai/rules/utility-reuse.md` : aucune primitive de contenu de diff n'existait ; création justifiée).
- **Preuve dans le dossier de support de la fiche** : `<docs_root>/features/<scope>/<id>/review/` ;
  un fichier par revue, nommé `<AAAA-MM-JJ>-<8 premiers caractères de l'empreinte>.md`, avec un en-tête
  machine (`delta:`, `base:`, `head:`, `reviewer:`, `verdict:`, `source:`). Profondeur 3 : invisible
  des scanners du mesh, versionnée avec la PR. En mode `features.vcs_tracked: false`, la preuve reste
  sur disque et le script l'accepte (elle ne voyage pas dans la PR : limite documentée).
- **Champ `delta=` après `integrite=` et avant `out=`** : `out=` reste le dernier champ, comme le fige
  `test-adverse-review.sh`.
- **Non-régression sur résultat global** : vert sur branche ⇒ `ok` ; rouge sur branche et vert sur base
  ⇒ `regression` (bloquant) ; rouge sur les deux ⇒ `preexisting` (non bloquant, à nommer dans la PR).
  La base est rejouée dans un `git worktree` temporaire, supprimé à la fin.
- **Commande de suite complète project-owned** : `quality.full_test_cmd` dans `.ai/project/config.yml`
  (priorité) ou `.ai/config.yml`, lue par `_read_yaml_scalar` ; surcharge
  `AI_CONTEXT_FULL_TEST_CMD`. Le template ne devine jamais une commande.
- **Recherche de réutilisation** (`.ai/rules/utility-reuse.md`). Requêtes `features-search.sh` « empreinte hash delta sha256 » (aucun candidat) et « baseline régression suite tests worktree » (seule la présente fiche) ; lecture de `_lib.sh` (`_file_sha256`, `_read_yaml_scalar`, `features_*`), `_vcs.sh` (`vcs_provider`, `vcs_pending_paths`, `vcs_staged_paths`, `vcs_diff_paths`), `adverse-review.sh` (`worktree_fingerprint`), `docs-baseline.sh`. Candidats écartés : `worktree_fingerprint` (SHA-1 de tout le worktree pour l'intégrité du dépôt, jamais exposé, ne porte pas sur le périmètre relu) et `docs-baseline.sh` (baseline des seules docs feature). **Réutilisés** : `_file_sha256` (hachage), `_read_yaml_scalar` (clé `quality.full_test_cmd`), `vcs_provider` et `vcs_pending_paths` (TFVC). **Créés** : l'empreinte d'un diff, la lecture d'une preuve et la comparaison base/branche — aucune n'existait. Racine canonique : `.ai/scripts` (environnement `aic-shell`, `utility-roots.json`).
- **Empreinte indépendante du mode.** Chemins et diff viennent du même `git diff --binary --full-index --no-renames` à options figées (l'abréviation des index et les préfixes dépendent de la config locale). Le non commité passe par un **index temporaire** (copie de l'index réel puis `git add -A`, fichiers non suivis compris) : l'index du dépôt n'est jamais touché, mais git écrit les blobs des fichiers non suivis dans sa base d'objets. Conséquence voulue : un delta relu non commité puis stagé en entier garde la même empreinte, et `aic-ship --staged` n'est pas périmé par un simple `git add`. Hors git, la liste des pending changes TFVC et le hash de chaque fichier tiennent lieu de diff.
- **Exclusions de l'empreinte, à profondeur exacte.** Sont exclues les preuves `<docs_root>/features/<scope>/<id>/review/<nom>.md` (les déposer ou les stager ne doit pas périmer la revue qu'elles attestent) et les worklogs `<docs_root>/features/**/*.worklog.md` (journaux append-only, sans effet de comportement ; la clôture `feature-done` les scelle après la preuve sans la périmer). Tout autre fichier, y compris du code ou un `.md` plus profond sous `review/`, compte. Côté git, pathspec `:(exclude,glob)` (le joker ne traverse pas les niveaux) ; côté bash, découpage du chemin en segments. Toute autre modification du delta, fiche comprise, périme la revue : « doc d'abord, revue ensuite ». `adverse-review.sh` n'écrit pas de `.log` à côté d'une preuve `…/review/*.md` (il compterait dans le delta).
- **Une erreur n'est jamais un delta vide.** Référence inexistante, `git diff`, `git add` ou `tf status` en échec, provider sans périmètre : `DELTA: error reason=…`, code 1. `check-review-evidence.sh` répond `error reason=empreinte-indisponible` (code 1, 0 avec `--warn`) ; `adverse-review.sh` replie en `perimetre-indisponible`.
- **`_read_yaml_scalar` corrigé à la racine** (`_lib.sh`, capacité canonique de lecture de scalaires YAML) : une valeur entre guillemets est lue jusqu'au guillemet fermant, le commentaire n'est retiré qu'après un espace hors guillemets. Lecture de `features.vcs_tracked` prouvée identique à l'ancienne implémentation (`tests/unit/test-read-yaml-scalar.sh`). Une commande `quality.full_test_cmd` peut donc contenir `#`.
- **Hooks git neutralisés** : `git -c core.hooksPath=/dev/null` pour le `git add -A` de l'index temporaire (`post-index-change`) et pour le `git worktree add` de la base (`post-checkout`). Git du poste : 2.54 ; un git antérieur à 2.9 ignore la clé et laisserait les hooks s'exécuter (À vérifier hors macOS).
- **Verdict `inconclusive`** (code 1, bloquant) quand la suite n'a pas réellement tourné : code 126/127 ou > 128 (signal) sur la branche ou la base, worktree de base non créé, répertoire temporaire indisponible. `preexisting` exige que les deux côtés aient exécuté et échoué. La commande doit restaurer ses dépendances elle-même.
- **Nettoyage sur signal** : la suite tourne en arrière-plan sous `wait`, avec `trap … INT TERM HUP` qui tue l'arbre de la suite, supprime le worktree de base puis sort (130/143/129) ; en bash 3.2 un piège ne s'exécute pas tant qu'une commande tourne au premier plan. L'arbre de processus est collecté par une courte fonction locale plutôt que par extraction du `kill_tree` d'`adverse-review.sh` (sémantique de délai de grâce propre à cet autre script, déjà couvert par ses tests).
- **Verdicts du corps : chaque déclaration compte.** Toute ligne du corps qui commence par `VERDICT` suivi de `:` (casse et espaces tolérés, `*`, `_` ou `>` devant) est analysée ; le jeton est lu avant ` —`, ` -`, `:` ou `(`, normalisé (`go`, `go avec réserves`, `blocked`). Une déclaration différente de l'en-tête donne `invalid reason=verdict-contradictoire`, une déclaration non reconnaissable (`VERDICT:` vide, `go-ish`, verdict inconnu) `verdict-illisible`. Une ligne comme « Verdict global : … » n'est pas une déclaration.
- **`--require-delta`.** Un delta vide devient `missing reason=delta-vide-interdit` (code 1). `feature-done` l'emploie en mode par défaut (delta non commité complet, **sans** `--staged` : la Phase 4 modifie la fiche sans l'indexer, et un index vide donnerait un faux `ok`) ; `aic-ship` garde `--staged` (le contenu du commit) et ajoute `--require-delta`. Limite assumée : `--staged` ne voit que l'index, donc une modification faite après `git add` n'y apparaît pas ; c'est le mode par défaut qui la voit (`stale`).
- **Clôture sans périmer sa preuve** : `feature-done` met le frontmatter à jour (Phase 4) puis vérifie la preuve (Phase 5, la Phase 3 bis du gate lui est reportée), et scelle le worklog ensuite (Phase 6) en citant le fichier de preuve.
- **Forme de la preuve.** En-tête entre deux lignes `---` portant les six champs `delta`, `base`, `head`, `reviewer`, `verdict`, `source` (`base` et `head` peuvent être vides, mais présents), plus `mode` informatif ; puis le texte de la revue, non vide. `reviewer` ∈ `codex|claude|debate` (un repli `none` n'est jamais une preuve) ; `verdict` ∈ `go|go avec réserves|blocked` ; une ligne `VERDICT:` du corps ne doit pas contredire l'en-tête (`invalid`). La preuve la plus récente (nom de fichier) portant l'empreinte courante décide : si elle est mal formée, c'est `invalid`, sans repli sur une plus ancienne ; une re-revue `go` après un `blocked` est recevable, l'inverse aussi.
- **`check-review-evidence.sh` sans `<scope/id>`** examine toutes les preuves du dépôt (cas d'un delta multi-fiches ou d'une fiche inconnue). Delta vide : `ok reason=delta-vide`. Empreinte impossible à calculer : `error reason=empreinte-indisponible`, jamais `ok`. Une seconde ligne `ACTION:` nomme la suite.
- **`delta-fingerprint.sh`** ajoute un code 1 (périmètre indisponible : provider `none`, `tf status` en échec) au contrat initial ; `adverse-review.sh` le traduit en repli `perimetre-indisponible`, et en repli `delta-vide` si le périmètre ne contient que des preuves de revue.
- **`aic.sh ship` ne rejoue jamais la suite complète** : il appelle `check-baseline-regression.sh --plan` (état de configuration, rien d'exécuté) et `check-review-evidence.sh --warn`. L'exécution réelle de la suite est une étape du workflow `aic-ship`.
- **Base de comparaison** : merge-base de `--base` (défaut `origin/HEAD`, `origin/main`, `main`, `origin/master`, `master`) et de `HEAD`, rejoué dans un `git worktree` détaché. La suite doit se suffire à elle-même (la base est un checkout neuf, sans dépendances) : une base qui ne peut pas l'exécuter donne `inconclusive` quand l'échec est détectable (126/127, signal, worktree non créé) ; un échec de restauration qui sort en code ordinaire reste indiscernable d'un vrai rouge (À vérifier côté consommateur). `quality.full_test_cmd` se met entre guillemets dans le YAML.
- **Moratoire bash** (`CONTRIBUTING.md`) : trois scripts courts, chacun derrière un contrat de sortie
  machine testé ; pas de logique de revue en bash.

## Comportement attendu

Après un `aic-review` croisé, `adverse-review.sh --out=<docs_root>/features/<scope>/<id>/review/…`
écrit la revue avec son en-tête. `aic-ship` lance `check-review-evidence.sh <scope/id> --staged` :
`REVIEW_EVIDENCE: ok …` ⇒ la suite du ship continue ; `missing` ou `stale` ⇒ `NO-GO` avec l'action
« relancer aic-review sur le delta courant ». `check-baseline-regression.sh` rend `ok`, `preexisting`,
`regression` ou `skipped` ; `regression` ⇒ `NO-GO`.

## Contrats

- `delta-fingerprint.sh` : stdout une ligne `sha256:<hex>` ; code 0 ; `DELTA: empty` et code 0 si rien
  à relire ; `DELTA: error reason=…` et code 1 si l'empreinte est impossible (jamais rendue comme un
  delta vide) ; 2 sur usage.
- Ligne adverse : `ADVERSE_REVIEW: ok reviewer=… verdict=… integrite=… delta=sha256:… out=…`
  (`delta=inconnue` si le script d'empreinte est absent).
- En-tête de preuve (en tête du fichier, entre deux lignes `---`, une clé par ligne) :
  `delta: sha256:…`, `base: <ref ou vide>`, `head: <ref ou vide>`, `reviewer: codex|claude|debate`,
  `verdict: go|go avec réserves|blocked`, `source: adverse-review|ai-debate <id>|session`,
  `mode: uncommitted|staged|range` (informatif). Les six premiers champs sont exigés.
- `check-review-evidence.sh [<scope/id>] [--staged | --base=<ref> --head=<ref>] [--require-delta] [--warn]` : première
  ligne `REVIEW_EVIDENCE: ok file=… reviewer=… verdict=…` | `ok reason=delta-vide` |
  `missing reason=aucune-preuve|delta-vide-interdit` | `stale latest=…` | `blocked file=…` |
  `invalid file=… reason=…` (dont `verdict-contradictoire` et `verdict-illisible`) | `error reason=empreinte-indisponible`, suivie d'une ligne `ACTION: …` hors `ok` ;
  code 0 si ok, 1 sinon, toujours 0 avec `--warn`, 2 sur usage.
- `check-baseline-regression.sh [--base=<ref>] [--plan]` : première ligne `BASELINE:
  ok|preexisting|regression|inconclusive|skipped reason=…` (`planned base=…` avec `--plan`), puis les
  chemins des journaux `branch_log=` / `base_log=` ; code 1 pour `regression` et `inconclusive`. Une
  ligne `skipped` se termine par `code=present|absent|unknown` (le dépôt contient-il du code ?
  `repo_code_presence`, ajouté pour `aic-dev`, `workflow/aic-dev-skill`) ; les lecteurs existants qui
  lisent `reason=` par préfixe ne changent pas.
- `quality.full_test_cmd` : clé project-owned (`.ai/project/config.yml` prioritaire, puis
  `.ai/config.yml`), surcharge `AI_CONTEXT_FULL_TEST_CMD`.

## Validation

- Tests unitaires `tests/unit/test-delta-fingerprint.sh`, `test-check-review-evidence.sh`,
  `test-check-baseline-regression.sh` (nommés dans `touches` à leur création) : empreinte stable et
  sensible à un octet, modes staged/plage/non commité ; preuve ok/missing/stale/blocked ; base verte et
  branche rouge ⇒ regression, deux rouges ⇒ preexisting, clé absente ⇒ skipped.
- `test-read-yaml-scalar.sh` : `#` interne aux guillemets, commentaire après espace, lecteurs existants identiques à l'ancienne implémentation.
- `test-adverse-review.sh` étendu au champ `delta=`.
- Smoke : scaffold où `aic.sh ship` affiche la ligne de preuve ; parité et drift ; `for t in
  tests/unit/*.sh` ; shellcheck `-S error`.
- `check-features`, `check-feature-docs --strict`, fraîcheur `--staged --strict` au commit.

## Déploiement / rollback

- Livré en v1.8.0 ; MIGRATION v1.7 → v1.8 : aucune migration de données, nouvelle clé optionnelle
  `quality.full_test_cmd` à poser dans `.ai/project/config.yml` pour activer la non-régression.
- Adoption progressive : sans preuve, `aic-ship` dit `NO-GO` et nomme l'action ; l'opt-out
  `AI_CONTEXT_ADVERSE_REVIEW=0` existant fait tomber la revue en session, dont la preuve se dépose à la
  main avec le même en-tête (`reviewer: claude|codex`, `source: session`).
- Rollback : rester en v1.7.0.

## Historique / décisions

- 2026-10-04 : mode « fiches hors VCS » (constaté au déploiement v1.9.0 sur un dépôt client) : l'ajout
  sur l'index temporaire écrit le premier caractère du dossier en classe (`[.]docs/…`) pour un
  `docs_root` canonique, sinon garde le motif du diff ; mémorisation de la non-régression coupée quand les
  fiches sont ignorées. Réserve : un `docs_root` non canonique (`./docs`, `.docs/`) ou contenant `:` (chemin
  absolu Windows `C:/…`) **et** ignoré reste en `DELTA: error reason=git-add-en-echec`, comme avant ;
  l'écrire sous forme relative canonique. Revu par débats AI Debate
  successifs (0032 à 0035) ; la garde du cache lit la règle d'ignore seule (`git check-ignore --no-index`).
- 2026-10-04 : implémentation en worktree `feat/review-evidence-gate` (non commitée) : trois scripts
  (template + rendu dogfood), champ `delta=` et en-tête de preuve dans `adverse-review.sh`,
  `aic.sh ship`, `aic-ship` et `aic-review` (deux miroirs chacun), `feature-done`, `quality-gate`,
  `QUALITY_GATE`, trois tests unitaires, smoke. Écarts à la fiche initiale consignés en Décisions.
- 2026-10-04 : corrections après revue croisée Codex (verdict `blocked`, huit constats endossés) :
  erreurs d'empreinte rendues `error`, exclusions à profondeur exacte, `_read_yaml_scalar` corrigé,
  verdict `inconclusive`, preuve à six champs sans verdict contradictoire, worklogs exclus de l'empreinte
  et ordre de `feature-done`, hooks git neutralisés, nettoyage sur signal. Détail en Décisions.
- 2026-10-04 : seconde passe de revue croisée (deux blockers) : toutes les déclarations `VERDICT:` du corps analysées ; `--require-delta` et clôture sur le delta non commité complet. Détail en Décisions.
- 2026-10-04 : créée en autopilote (mandat de Huy sur le chantier `aic-dev`) depuis le cadrage
  bob-cadrage `workflow/dev-autonome-revue-par-debat` ; solde le HANDOFF de
  `core/aic-review-application-skill`.
