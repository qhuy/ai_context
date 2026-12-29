---
id: review-evidence-gate
scope: quality
title: Plancher qualité commun — revue liée au delta et non-régression hors cadrage
status: active
type: feature
description: "aic-ship refuse GO sans une preuve de revue rattachée à l'empreinte exacte du delta, et la quality gate cherche les régressions hors cadrage (suite complète base/branche, surfaces partagées) ; même plancher en conversation et en développement autonome."
depends_on:
  - core/aic-review-adverse-ai
  - core/aic-shell-review-evidence-deposit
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
  - .ai/scripts/check-delivery-barrier.sh
  - template/.ai/scripts/check-delivery-barrier.sh.jinja
  - tests/unit/test-check-delivery-barrier.sh
  - tests/unit/test-delivery-barrier-push.sh
  - .ai/scripts/tfvc-checkin-guard.sh
  - template/.ai/scripts/tfvc-checkin-guard.sh.jinja
  - template/.ai/.tfignore
  - tests/unit/test-delivery-barrier-tfvc.sh
  - tests/unit/test-delta-fingerprint.sh
  - tests/unit/test-check-review-evidence.sh
  - tests/unit/test-check-baseline-regression.sh
  - tests/unit/test-read-yaml-scalar.sh
  - .github/workflows/review-evidence.yml
  - template/.github/workflows/review-evidence.yml.jinja
  - tests/unit/test-review-evidence-ci.sh
  - tests/unit/test-commit-review-warning.sh
  - tests/unit/test-task-completion-states.sh
  - tests/unit/test-temp-fixtures-fail-closed.sh
  - .ai/project/scripts/alleger-journaux.py
  - tests/unit/test-alleger-journaux.sh
touches_shared:
  - .ai/scripts/check-commit-features.sh
  - template/.ai/scripts/check-commit-features.sh.jinja
  - .githooks/post-commit
  - template/.githooks/post-commit.jinja
  - .githooks/pre-push
  - template/.githooks/pre-push.jinja
  - .ai/scripts/docs-baseline.sh
  - template/.ai/scripts/docs-baseline.sh.jinja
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
  - barrière au commit qui signale et tient un journal
  - commit fait sans les contrôles rendu visible
  - barrière à l'envoi, plage ajoutée au serveur
  - verdict de la suite retrouvé après le commit
  - barrière avant tf checkin sous TFVC
  - preuve de relecture inconnue du registre des relectures
  - preuve de relecture retouchée à la main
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
  phase: review
  step: "quatre gestes notés avant une commande de Claude (2026-12-28, livré dans main, demande de fusion 116) ; barrière livrée au commit, à l'envoi, avant un archivage TFVC lancé par Claude et dans aic.sh ship, mode « signale », avec son journal ; un réglage illisible la met en panne et refuse ; attestation de la preuve par le registre des relectures du poste (lot 2), signalée sans refus"
  blockers: []
  resume_hint: "Lire au journal les lignes etape=geste avant tout refus ; reprendre le lecteur de gestes (sous-shells) avant ce refus. Après 50 commits et 20 envois au journal (check-delivery-barrier.sh report), trancher D1 à D3 du cadrage du 2026-12-20."
  updated: 2026-12-29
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

Phase A (2026-10-17) : réserver ces étapes aux tâches qui modifient ou livrent, en distinguant
trois états de fin de tâche, et signaler sans bloquer un commit ou une PR sans preuve de revue.

## Périmètre

### Inclus

- `delta-fingerprint.sh [--staged | --base=<ref> --head=<ref>]` (sans option : non commité).
- Champ `delta=` dans la ligne `ADVERSE_REVIEW: ok …` et en-tête de preuve dans le fichier `--out`.
- `check-review-evidence.sh <scope/id> [périmètre] [--warn]`.
- `check-baseline-regression.sh [--base=<ref>]` et la clé project-owned `quality.full_test_cmd`.
- Textes : `aic-ship` (étape bloquante), `feature-done` (evidence), `quality-gate.md` (phase de
  non-régression), `QUALITY_GATE.md` (tableau auto/humain, evidence).
- `aic.sh ship [<scope/id>]` affiche l'état de la preuve de revue et de la non-régression dans son rapport (ces deux lignes ne changent pas son code retour).
- `aic-review` (étape « reviewer adverse », deux miroirs) : indique où déposer la revue (`--out=…/review/…`) ; seule retouche des skills hors liste initiale, nécessaire pour que la preuve existe.
- Phase A : les trois états de fin de tâche dans `AGENTS.md`, `.ai/index.md`, le rappel, la quality
  gate, la discipline de preuve et les consignes Copilot (avec miroirs) ; l'avertissement de
  `commit-msg` ; le workflow `review-evidence.yml` ; leurs tests.
- Barrière au commit (2026-12-20) : `check-delivery-barrier.sh`, appelée par `check-commit-features.sh` et par le hook
  `post-commit` ; elle réunit relecture et blocages ouverts des fiches liées, signale, et tient un journal.
- La même barrière à l'envoi (`pre-push`) et dans `aic.sh ship`, sur les commits que l'envoi ajoute au serveur, avec le
  verdict de la suite lu sans la lancer (`check-baseline-regression.sh --lookup`).
- La même barrière sous TFVC (2026-12-20) : sur les changements en attente, dans `aic.sh ship` et par le hook Claude
  `tfvc-checkin-guard.sh` avant `tf checkin` ; journal `.ai/.barriere.journal`, ignoré par `.ai/.tfignore`.
- Gestes notés avant une commande de Claude (2026-12-28) : `check-commit-features.sh`, déjà lancé avant chaque commande
  shell, note au même journal quatre gestes qui contournent ou modifient la supervision, sans jamais refuser.

### Hors périmètre

- Le skill `aic-dev` : fiche `workflow/aic-dev-skill`.
- Tout jugement automatique de la qualité d'une revue : le script vérifie l'existence, l'empreinte et
  le verdict, pas la justesse des constats.
- La comparaison test par test : le contrôle de non-régression compare le résultat global de la suite
  (vert/rouge) sur base et branche ; le détail reste au lecteur.
- Phase B : alléger la validation des modifications. Condition du 2026-10-17 (décision humaine
  distincte et vérification bloquante sur toute PR) **remplacée le 2026-11-23** : l'allègement est
  porté par `quality/allegement-regles-fin-de-tache` (lot 4, expérience accordée par Huy), protégé par
  « Prêt à livrer », qui exige la suite complète avant tout commit ou PR (voir Historique).
- Rendre la vérification de revue bloquante en CI ou configurer la protection de branche.
- Refuser l'un des quatre gestes : lot ultérieur, à décider geste par geste sur le journal. Règle de périmètre,
  accord lisible par un script et détection d'un test affaibli : écartés ou en attente
  (`.docs/frames/2026-12-28-supervision-des-actions-agents.md`).

## Invariants

- `aic.sh ship` imprime `## AIC Ship` (contrat du smoke) et ne rend un code non nul que pour un contrôle
  structurel bloquant, jamais pour l'état de la preuve de revue ; sur ce point, le refus de `GO` passe par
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
- L'attestation par le registre des relectures ne refuse jamais, sous aucun réglage, et la barrière n'écrit jamais dans
  le registre ; `check-review-evidence.sh` et sa ligne `REVIEW_EVIDENCE:` ne la connaissent pas.
- La note d'un geste ne refuse rien, n'affiche rien et ne change aucun code de retour, sous « signale » comme sous
  « refuse » ; en panne, la commande suit son cours. Un dépôt jetable, un autre dépôt, un dossier que le shell calcule
  ou un texte cité ne sont pas notés, hors limites connues (Décisions). Ce n'est pas une protection de sécurité :
  `MIGRATION.md` liste ce qui n'est pas vu et ce qui peut être noté à tort, et aucun texte ne doit présenter ce contrôle
  comme une garantie.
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
- **Verdicts du corps : chaque déclaration compte.** Toute ligne du corps qui commence par `VERDICT` suivi de `:` (casse et espaces tolérés, `*`, `_` ou `>` devant) est analysée ; le jeton est lu avant ` —`, ` -`, `:` ou `(`, normalisé (`go`, `go avec réserves`, `blocked`). Une déclaration mise en emphase (`**…**`, `*…*`, `__…__`, `_…_` collé devant `VERDICT`) : l'emphase seule ne termine jamais le verdict, c'est le point qui le fait. Liste fermée des formes où la fermeture de l'emphase termine la déclaration : point juste avant la fermeture puis espace (`**Verdict : go avec réserves.** phrase`), point juste après la fermeture puis espace ou fin de ligne (`**Verdict : go**. phrase`), ou fin de ligne (`**Verdict : go**`) ; la partie lue ne contient ni `*` ni `_` et ne finit pas par une espace ; les caractères sont listés un à un, sans classe dépendante de la langue du poste. La phrase qui suit le point n'est pas lue. Toute autre forme reste au découpage ordinaire : `**Verdict : go** — raison` vaut `go` comme avant, et `**Verdict : go** avec réserves`, `go**blocked`, `go**-ish`, `go **`, un gras jamais fermé ou deux jetons dans l'emphase restent illisibles. Une déclaration différente de l'en-tête donne `invalid reason=verdict-contradictoire`, une déclaration non reconnaissable (`VERDICT:` vide, `go-ish`, verdict inconnu) `verdict-illisible`. Une ligne comme « Verdict global : … » n'est pas une déclaration.
- **`--require-delta`.** Un delta vide devient `missing reason=delta-vide-interdit` (code 1). `feature-done` l'emploie en mode par défaut (delta non commité complet, **sans** `--staged` : la Phase 4 modifie la fiche sans l'indexer, et un index vide donnerait un faux `ok`) ; `aic-ship` garde `--staged` (le contenu du commit) et ajoute `--require-delta`. Limite assumée : `--staged` ne voit que l'index, donc une modification faite après `git add` n'y apparaît pas ; c'est le mode par défaut qui la voit (`stale`).
- **Clôture sans périmer sa preuve** : `feature-done` met le frontmatter à jour (Phase 4) puis vérifie la preuve (Phase 5, la Phase 3 bis du gate lui est reportée), et scelle le worklog ensuite (Phase 6) en citant le fichier de preuve.
- **Forme de la preuve.** En-tête entre deux lignes `---` portant les six champs `delta`, `base`, `head`, `reviewer`, `verdict`, `source`, plus `level`, `mode` et éventuellement `review_note: revue non croisée`. Le corps est non vide et son `VERDICT:` ne contredit jamais l'en-tête. Au niveau `risky`, `adverse-review` n'est admise que si cette mention prouve le repli explicite à un fournisseur dans un contexte neuf ; une sortie vide, tronquée ou en erreur reste invalide.
- **`check-review-evidence.sh` sans `<scope/id>`** examine toutes les preuves du dépôt (cas d'un delta multi-fiches ou d'une fiche inconnue). Delta vide : `ok reason=delta-vide`. Empreinte impossible à calculer : `error reason=empreinte-indisponible`, jamais `ok`. Une seconde ligne `ACTION:` nomme la suite.
- **`delta-fingerprint.sh`** ajoute un code 1 (périmètre indisponible : provider `none`, `tf status` en échec) au contrat initial ; `adverse-review.sh` le traduit en repli `perimetre-indisponible`, et en repli `delta-vide` si le périmètre ne contient que des preuves de revue.
- **`aic.sh ship` ne rejoue jamais la suite complète** : il appelle `check-baseline-regression.sh --plan` (état de configuration, rien d'exécuté) et `check-review-evidence.sh --warn`. L'exécution réelle de la suite est une étape du workflow `aic-ship`.
- **Base de comparaison** : merge-base de `--base` (défaut `origin/HEAD`, `origin/main`, `main`, `origin/master`, `master`) et de `HEAD`, rejoué dans un `git worktree` détaché. La suite doit se suffire à elle-même (la base est un checkout neuf, sans dépendances) : une base qui ne peut pas l'exécuter donne `inconclusive` quand l'échec est détectable (126/127, signal, worktree non créé) ; un échec de restauration qui sort en code ordinaire reste indiscernable d'un vrai rouge (À vérifier côté consommateur). `quality.full_test_cmd` se met entre guillemets dans le YAML.
- **Moratoire bash** (`CONTRIBUTING.md`) : trois scripts courts, chacun derrière un contrat de sortie
  machine testé ; pas de logique de revue en bash.
- **Barrière au commit : signaler d'abord** (mainteneur, 2026-12-20 ; cadrage
  `.docs/frames/2026-12-20-barriere-obligatoire-au-commit.md`). Rejouée sur deux mois, la barrière à la lettre aurait
  refusé 136 commits sur 216, presque tous à tort. Elle signale donc sans bloquer un commit, comme la phase A, et note
  de quoi compter chaque règle candidate. Le choix du refus (D1 à D3) est reporté à la lecture du journal.
- **Contrôle dans un script, pas dans le hook** : une copie de travail peut pointer vers les hooks d'une autre copie ;
  ces hooks appellent `.ai/scripts/…` en relatif, donc la barrière de la copie courante tourne. Exception : la trace
  après commit a besoin d'un `post-commit` qui appelle le script ; un ancien hook ne la fait pas.
- **Journal dans le dossier Git commun** (`git rev-parse --git-common-dir`) : partagé par toutes les copies de travail,
  jamais versionné, relevé en une commande. Écartés : `.ai/` de chaque copie (une vingtaine de journaux à réunir, perdus
  avec la copie) et un dossier du poste (chemin personnel, mélange des dépôts).
- **Blocages comptés s'ils existent avant (HEAD) et après (index)**, au texte près : inscrire, lever ou reformuler un
  blocage ne signale pas le commit lui-même. Le champ reste une aide à la reprise ; la barrière ne change pas son sens.
- **Base d'une plage envoyée = un commit que le serveur possède déjà**, jamais une branche cible devinée. Ce que le serveur
  possède : ses références suivies par le poste, la version de la référence annoncée par Git au hook, et les références
  précédentes du même envoi. Branche nouvelle : le dernier commit publié ; branche déjà envoyée : sa tête publiée ; envoi
  forcé : le dernier commit commun ; étiquette : comme une branche si elle publie des commits ; suppression : rien. Répond à
  l'objection du contre-avis D2. Écarté : toujours comparer à la branche par défaut, ce qui rejuge les commits déjà publiés
  d'une branche de version ou de regroupement. Rien de connu du serveur, ou aucun ancêtre publié : « base inconnue », dite et
  notée, jamais refusée, sinon le premier envoi d'un dépôt serait impossible.
- **Plusieurs bases peuvent servir une même relecture** : une preuve qui part de n'importe quel commit publié couvre au
  moins tout ce que l'envoi ajoute ; l'embranchement de la branche par défaut est donc essayé aussi. Une fusion automatique
  (même arbre que `git merge-tree`) est couverte par ses commits ; une résolution de conflit demande sa relecture.
- **Verdict de suite rangé par arbre, à part de `.ai/.baseline-results`** : fichier `aic-suite.verdicts` du dossier Git
  commun. La mémoire de `--reuse`, sa clé et ses dix entrées ne changent pas, donc une ancienne version du script lit encore
  ce que celle-ci écrit. L'arbre couvre journaux et preuves (lot Q0) : une ligne de journal ajoutée après la suite la périme.
  Un fichier testé qui change pendant la suite interdit la mémorisation par arbre.
- **Refus historique du `pre-push` gardé dans le hook**, pas déplacé dans un script : il tient si la barrière manque.
- **Trace après commit dans les copies aux hooks anciens : laissée de côté.** Leur `post-commit` n'appelle aucun script
  quand les fiches sont versionnées, il charge seulement `_lib.sh` ; faire écrire une bibliothèque à son chargement ne serait
  ni simple ni sûr. L'envoi et `aic.sh ship` voient ces commits.
- **Reçu lié à la commande Git** : numéro et heure de départ du processus `git`. Un hook `prepare-commit-msg` ferait pareil,
  mais entrerait en conflit avec celui d'un projet. Sans `ps` (bac à sable, Git pour
  Windows) : horodatage du fichier de message, que chaque `git commit` réécrit.
- **Fiches hors VCS : blocages enregistrés par `docs-baseline.sh --write`**, que tous les `post-commit` livrés appellent déjà
  dans ce mode. État absent : contrôle impossible, jamais « aucun blocage ». À l'envoi, un blocage est signalé sans refus.
- **Réglage « refuse » : la lettre de la décision** (relecture, et blocage d'une fiche liée autrement que par un chemin
  partagé), faute de choix sur D1. Écrit et testé, activé nulle part ; à resserrer selon le journal.
- **Réglage illisible : le doute refuse** (2026-12-20, réponse du mainteneur : « Oui, le lecteur d'abord »). Le lecteur
  commun dit quand il n'a pas pu lire (code 2) au lieu de rendre une valeur vide avec succès. La barrière ne devine plus
  « signale » : elle tombe en panne. Une barrière en panne dont le réglage ne se lit pas refuse l'envoi, pour tout projet,
  y compris quand `_lib.sh` ne se charge pas ; le message dit quoi réparer et que `--no-verify` passe. Même règle au
  commit : choix du pilote, réversible, par cohérence avec l'envoi. Aucune seconde lecture du réglage ni fonction recopiée
  dans un hook (deux tentatives refusées en relecture) : le hook appelle le lecteur commun et traite son code. Une valeur
  inconnue (faute de frappe) ne change pas : lue comme « signale », dite à chaque commit contrôlé et à chaque envoi.
- 2026-12-22 — **Attestation : une seule lecture de l'en-tête, celle de l'empreinte** (trace `.ai/rules/utility-reuse.md`).
  Défaut : un second champ `source` faisait répondre « passe », car la barrière et `check-review-evidence.sh` lisaient
  l'en-tête chacune à sa façon. Voies examinées : (1) mettre `header_field` en commun dans `_lib.sh` (périmètre core, un
  script de plus) ; (2) garder une copie locale du lecteur, refusée en relecture (`2026-12-22-29b99c74.md`) car elle peut
  diverger à nouveau ; (3) retenue, décision du pilote : ne plus lire l'en-tête pour décider. L'empreinte des lignes qui
  décident couvre déjà chaque ligne de l'en-tête : un champ ajouté, retiré ou doublé n'est plus trouvé au registre. Seule
  exemption, lue par le `sed` déjà présent : une unique ligne `source:` `ai-debate` ou `session`. Recherche par `preuve=`
  seul, le `delta:` étant dans l'empreinte. Aucun utilitaire créé ni recopié.
- 2026-12-25 — **Une preuve de relecture sort du dépôt après quatorze jours.** Elle ne vaut que pour le contenu exact relu ;
  ce contenu fusionné, plus aucun contrôle ne la lit et Git la garde. `.ai/project/scripts/alleger-journaux.py` retire les
  preuves anciennes, sauf celles qu'un autre fichier qu'un journal ou une preuve cite et celles qui valident une règle
  métier (`kind:`), ainsi que les entrées « — auto » des journaux. Il est lancé avant chaque version (`RELEASE.md`), dans
  ce dépôt seulement : rien n'est livré aux projets. Un journal peut donc citer une preuve absente :
  `git log --diff-filter=D -- <chemin>` la retrouve. Les journaux des fiches closes restent entiers tant que la mesure de
  l'utilité de la mémoire n'est pas faite.

- **Gestes notés avant la commande** (2026-12-28, choix du mainteneur « Signaler d'abord ») : `git commit` ou
  `git push` sans les hooks (`--no-verify`, ou `-n` pour un commit) ; envoi forcé ou suppression sur la branche par
  défaut ; changement de `core.hooksPath`, y compris par `git -c` ; écriture par commande shell dans les réglages des
  hooks, le journal de la barrière ou le registre des relectures. `.githooks/` et `.ai/scripts/` sont exclus : ici, ce
  sont le produit. Le lecteur de commandes existant est étendu (mode « gestes »), son mode « commit » rend le même
  résultat ; pas de nouveau hook, lecteur, fichier d'état ni appel à un modèle. Le « projet » est le dépôt Git des
  scripts, copies de travail comprises. Branche par défaut : `refs/remotes/<dépôt distant>/HEAD`, sinon `main` ou
  `master`, sans interroger le serveur. Une branche changée par la commande (`git switch`, `git checkout`) sert à juger
  l'envoi forcé sans nom de branche qui la suit ; une restauration de fichiers ne change rien. Un environnement détourné
  (`HOME`, `XDG_CONFIG_HOME`, `GIT_CONFIG_GLOBAL`, et `GIT_DIR`) vaut pour sa commande, ou, exporté, pour la suite du
  même shell. Un réglage illisible n'entraîne aucune note et aucun refus à ce stade (écart au
  tableau du cadrage, qui annonçait un refus : le commit et l'envoi refusent déjà dans ce cas).

- **Limites du lecteur de gestes** (2026-12-28, choix du mainteneur, mot pour mot : « Nommer les limites — Les quatre cas
  sont écrits comme limites ; lecteur inchangé ; une dernière relecture »). Décision : les quatre défauts restants sont écrits comme limites, le lecteur reste inchangé — en mode « signale » ils
  faussent une mesure et ne bloquent personne — des gestes manquent au journal ou y sont notés à tort, et la mesure qui
  déciderait d'un refus serait faussée.
  Peuvent manquer : un envoi forcé après un changement de branche fait dans un sous-shell ; `touch` sur un fichier de
  réglages ; `git push --prune`. Peuvent être notés à tort : un geste après une variable posée hors d'un sous-shell puis
  exportée dedans ; le texte d'un heredoc dont le mot de fin commence par un chiffre. La liste n'est pas close. Le lecteur
  doit être repris avant tout passage au refus, en commençant par le suivi des sous-shells.
- **Deux formes de plus** (2026-12-28, choix du mainteneur, mot pour mot : « Corriger d'abord — Corriger le cadrage et
  nommer les deux formes ; une relecture de plus »). Décision : elles rejoignent les limites, lecteur inchangé — le
  contrôle ne refuse rien — la mesure au journal reste incomplète ou gonflée. `git commit -n` n'est pas vu
  quand aucune option n'y est précédée d'une espace (`-n` après une tabulation ou après une fin de ligne échappée). Peut être noté à
  tort : un envoi forcé vers un dépôt local écrit `file://…`. Le cadrage dit désormais que le lot 1 ne refuse jamais,
  sous aucun réglage.
- **Trois formes de plus** (2026-12-29, choix du mainteneur, mot pour mot : « Préparer le lot 0 — Documentation seule :
  trois phrases périmées sur Codex et trois formes à nommer »). Décision : elles rejoignent les limites, lecteur
  inchangé — le contrôle ne refuse rien — la mesure au journal reste incomplète. Trouvées par la quatrième relecture
  croisée (`review-evidence-gate/review/2026-12-28-5962b74c.md`), rejouées le 2026-12-29 dans un dépôt jetable, chacune à
  côté d'une forme témoin qui, elle, est notée. Ne sont pas vus : `command -p git commit --no-verify` (ou `push`) ;
  `git --config-env=core.hooksPath=<variable> …` ; un envoi forcé après `git switch --conflict <style> <branche>` ou
  `git checkout --conflict <style> <branche>`, le style séparé par une espace. Restent vus : `command git …` sans `-p`,
  `git -c core.hooksPath=…`, `--conflict=<style>` pour les deux commandes. La première rédaction donnait
  `git checkout --conflict <style>` pour vu : l'essai partait de `main`, où l'envoi forcé est noté de toute façon ;
  relevé par la relecture croisée du 2026-12-29 (`review-evidence-gate/review/2026-12-29-73613a07.md`), rejoué depuis
  une autre branche.
- **Phrases sur Codex** (2026-12-29, même choix du mainteneur, puis, mot pour mot : « Essai Codex d'abord — Un lancement de Codex en dossier jetable, confiance des hooks levée ; puis j'ajuste »).
  Décision : écrire ce que le dépôt branche — l'essai réel montre que Codex sait lancer un hook avant une commande shell
  et le laisser la refuser (Codex 0.154.0, `codex exec`, cadrage du 2026-12-28, « Essai réel de Codex ») — la phrase
  d'avant était vraie du réglage du dépôt et fausse de l'outil. « Codex n'a pas de hook avant commande » devient
  « ai_context ne branche aucun hook Codex avant commande » dans `tfvc-checkin-guard.sh` et sa copie du gabarit, la fiche
  `workflow/agent-behavior`, `README_AI_CONTEXT.md` et sa copie du gabarit, `MIGRATION.md`. Laissés tels quels, parce
  que datés : le cadrage du 2026-12-20 et deux notes de version passées (« Codex n'a pas d'équivalent de ce hook »).

## Comportement attendu

Après un `aic-review` croisé, `adverse-review.sh --out=<docs_root>/features/<scope>/<id>/review/…`
écrit la revue avec son en-tête. `aic-ship` lance `check-review-evidence.sh <scope/id> --staged` :
`REVIEW_EVIDENCE: ok …` ⇒ la suite du ship continue ; `missing` ou `stale` ⇒ `NO-GO` avec l'action
« relancer aic-review sur le delta courant ». `check-baseline-regression.sh` rend `ok`, `preexisting`,
`regression` ou `skipped` ; `regression` ⇒ `NO-GO`.

Fin de tâche (phase A). **Lecture terminée** : aucune modification durable du dépôt, par édition
ou commande (tests compris) ; caches et temporaires internes des commandes de lecture exclus ;
aucune validation de livraison ; en cas de doute, la tâche est une modification. **Modification
vérifiée** : validation complète actuelle, inchangée, même sans commit. **Prêt à livrer** : même
validation ; seul état qui autorise commit, PR ou `feature-done`, après accord humain.
**Remplacée le 2026-11-23 par la gate proportionnée** (expérience, lot 4 de
[quality/allegement-regles-fin-de-tache](allegement-regles-fin-de-tache.md), accord explicite de Huy :
« lance le lot 4 après la fusion ») : « Modification vérifiée » ne lance plus la suite complète
(`check-baseline-regression.sh`) mais garde cinq protections listées dans `.ai/workflows/quality-gate.md`
(relecture du delta exact, contrats de fiche, gabarits et dérive, fraîcheur documentaire, hygiène du texte) ;
« Prêt à livrer » garde la validation complète, suite comprise. Le texte ci-dessus reste la règle
applicable si le lot 4 est défait.

Avertissements (phase A, jamais bloquants). Au commit, après les refus historiques de
`check-commit-features.sh`, `commit-msg` lance `check-review-evidence.sh --staged --warn` et écrit
`AIC_REVIEW_WARNING:` sur stderr si la preuve n'est pas `ok`, puis rend 0. Sur chaque PR d'un dépôt
git avec CI, `review-evidence.yml` lance la vérification en mode intervalle avec `--warn`
(base et tête de la PR) et émet une annotation `::warning::` si la preuve manque ; le job ne peut pas échouer.

## Contrats

- `delta-fingerprint.sh` : stdout une ligne `sha256:<hex>` ; code 0 ; `DELTA: empty` et code 0 si rien
  à relire ; `DELTA: error reason=…` et code 1 si l'empreinte est impossible (jamais rendue comme un
  delta vide) ; 2 sur usage.
- Ligne adverse : `ADVERSE_REVIEW: ok reviewer=… verdict=… integrite=… delta=sha256:… out=…`
  (`delta=inconnue` si le script d'empreinte est absent).
- En-tête de preuve (en tête du fichier, entre deux lignes `---`, une clé par ligne) :
  `delta: sha256:…`, `base: <ref ou vide>`, `head: <ref ou vide>`, `reviewer: codex|claude|debate`,
  `verdict: go|go avec réserves|blocked|non abouti`, `source: adverse-review|ai-debate <id>|session`,
  `mode: uncommitted|staged|range` (informatif). Les six premiers champs sont exigés. `crossed:`, `model:` et
  `effort:` (écrits par `adverse-review.sh`, les deux derniers depuis le 2026-10-09) sont informatifs et tolérés.
- `check-review-evidence.sh [<scope/id>] [--staged | --base=<ref> --head=<ref>] [--require-delta] [--warn]` : première
  ligne `REVIEW_EVIDENCE: ok file=… reviewer=… verdict=…` | `ok reason=delta-vide` |
  `missing reason=aucune-preuve|delta-vide-interdit` | `stale latest=…` | `blocked file=…` |
  `not-converged file=… reason=option-eteinte|pr-non-brouillon` |
  `invalid file=… reason=…` (dont `verdict-contradictoire` et `verdict-illisible`) | `error reason=empreinte-indisponible`, suivie d'une ligne `ACTION: …` hors `ok` ;
  code 0 si ok, 1 sinon, toujours 0 avec `--warn`, 2 sur usage.
- Verdict `non abouti` (porteur `workflow/aic-dev-chantier-autonome`, lot 5) : preuve déposée quand la boucle
  de correction d'un chantier autonome ne progresse plus. Acceptée (`ok … verdict=non abouti`) seulement si
  l'option est allumée (`AI_CONTEXT_DEV_UNATTENDED=1`, lue par `_dev_unattended_label` de `_lib.sh`) et pour
  une PR en brouillon (`AIC_PR_DRAFT=1`) ; sinon `not-converged`, code 1, comme toute preuve non favorable.
  Niveau, source et verdicts du corps restent exigés.
- `check-baseline-regression.sh [--base=<ref>] [--plan]` : première ligne `BASELINE:
  ok|preexisting|regression|inconclusive|skipped reason=…` (`planned base=…` avec `--plan`), puis les
  chemins des journaux `branch_log=` / `base_log=` ; code 1 pour `regression` et `inconclusive`. Une
  ligne `skipped` se termine par `code=present|absent|unknown` (le dépôt contient-il du code ?
  `repo_code_presence`, ajouté pour `aic-dev`, `workflow/aic-dev-skill`) ; les lecteurs existants qui
  lisent `reason=` par préfixe ne changent pas.
- `delta-fingerprint.sh --include-review-artifacts` (lot Q0) : réintègre preuves de revue et journaux ;
  mode interne de la clé de non-régression, le périmètre de revue par défaut est inchangé.
- Cache de `check-baseline-regression.sh --reuse` (lot Q0) : clé `baseline-cache-v2-review-artifacts`
  qui couvre preuves et journaux ; aucune clé, donc aucun réemploi, si le dossier des fiches est ignoré,
  contient un fichier ignoré ou ne peut pas être inspecté (motif sur stderr).
- `quality.full_test_cmd` : clé project-owned (`.ai/project/config.yml` prioritaire, puis
  `.ai/config.yml`), surcharge `AI_CONTEXT_FULL_TEST_CMD`.
- `commit-msg` (phase A) : code de `check-commit-features.sh` inchangé en cas de refus ; sinon 0,
  avec `AIC_REVIEW_WARNING:` sur stderr quand la preuve du changement indexé n'est pas `ok`.
- `check-delivery-barrier.sh check --staged [--hook]` : première ligne
  `BARRIERE: passe|signale|refuse relecture=… blocages=<n> suite=…`, puis une ligne par contrôle ; code 0, ou 10 sous
  le réglage « refuse » ; 2 sur usage. Au commit (`--hook`), silence si rien ne manque et `suite=non-mesuree`.
- `check --base=<ref> --head=<ref>`, `check --envoi` et `pre-push <dépôt distant> <adresse>` : même ligne, suivie de
  `plage=<base>..<tête> commits=<n>`. `suite=verte|rouge|heritee|non-memorisee|non-configuree|non-mesurable|sans-objet|indisponible`.
  Seul `pre-push` écrit au journal, et se tait si rien ne manque. Plus de 50 commits : seule la plage entière est cherchée.
- `check-baseline-regression.sh --lookup[=<commit>]` : rend le verdict mémorisé pour ce contenu, avec son code et
  `reused=…`, sans lancer la suite ; `BASELINE: unmeasured reason=…`, code 3, si rien n'est mémorisé.
- `check-review-evidence.sh --evidence-root=<dossier>` : cherche les preuves ailleurs que dans le dossier des fiches.
- `check-delivery-barrier.sh` sans gestionnaire, et sous TFVC pour plage, envoi, `post-commit` et `snapshot` :
  `BARRIERE: skipped reason=provider-non-git`, code 0. `post-commit` : toujours 0.
- Sous TFVC, `check --staged` et `pre-checkin` jugent tous les changements en attente (un seul `tf status`) : même ligne
  `BARRIERE:`, `suite=non-mesuree`. Blocage d'une fiche dans les changements : nature `non-date`, signalé, jamais refusé.
  Refusé sous « refuse » : relecture non valide, blocage antérieur d'une fiche liée (hors `partage`), `tf status` en échec,
  aucun changement vu sous le dossier au moment d'un archivage. `pre-checkin` écrit au journal et se tait si rien ne
  manque ; sous Git il se tait sans rien écrire ; sans gestionnaire, code 3 (panne).
- `tfvc-checkin-guard.sh` (hook Claude `PreToolUse` `Bash|PowerShell`, délai 120 s, rendu pour `tfvc` et `auto`) : sur
  `tf checkin` reconnu, sous « signale » `systemMessage` et `additionalContext`, jamais de refus ; sous « refuse » sur le
  code 10, `permissionDecision: deny`. Panne, barrière absente ou au-delà de 90 s : signalée, refusée sous « refuse ».
  En panne, le réglage est lu comme dans `pre-push` (`_lib.sh`, puis `project_config_scalar`, code regardé) ; s'il ne se
  lit pas (fichier de configuration illisible, `_lib.sh` absent ou cassé, y compris avec l'analyse de la commande en
  panne), l'archivage est refusé quel que soit le réglage, et la raison nomme ce qui n'a pas pu être lu.
- `report` sous TFVC : `BARRIERE_ARCHIVAGES: demandes=… objectif=50 atteint=… refuses=…`, une demande par empreinte, dernier
  état ; règles A1 (relecture) et A2 (blocage antérieur). Journal `.ai/.barriere.journal`, ignoré par `.ai/.tfignore`.
- `check-delivery-barrier.sh report [--seuil=50] [--detail]` : `BARRIERE_JOURNAL: commits=… objectif=… atteint=oui|non …`,
  puis le nombre de commits que chaque règle candidate aurait refusés ; puis `BARRIERE_ENVOIS: envois=… objectif=20 …`
  (`--seuil-envois`), les règles candidates à l'envoi et les trois moments du contre-avis D2.
- `delivery.barrier` : `signale` (défaut), `refuse`, `eteinte` ; `.ai/project/config.yml`, puis `.ai/config.yml`. Une valeur
  inconnue vaut `signale` et se dit. Réglage illisible : `BARRIERE: réglage illisible`, code 1 (panne) ; `post-commit` garde
  son code 0. Barrière absente ou en panne : le commit et l'envoi passent sous « signale », sont refusés sous « refuse » et
  quand le réglage ne se lit pas (à l'envoi, aussi quand `_lib.sh` ne se charge pas).
- Lecteur de configuration `project_config_scalar`, `project_config_list`, `project_config_has` (`_lib.sh`) — **dette** :
  utilitaire historique sans fiche de contrat (`.ai/rules/utility-reuse.md`), décrit ici parce que la barrière en dépend.
  Précédence : variable d'environnement nommée et définie, puis `.ai/project/config.yml`, puis `.ai/config.yml` ; le premier
  fichier qui déclare la clé l'emporte. Trois issues : valeur trouvée (code 0) ; clé ou fichiers absents (code 0, vide ;
  `project_config_has` : code 1) ; lecture en échec (code 2, rien sur la sortie standard, une ligne
  `configuration illisible : <fichier> (réglage non lu)` sur la sortie d'erreur). Échec : fichier présent mais pas un
  fichier ordinaire, sans droit de lecture, ou `awk` en échec ; jamais de repli sur le fichier suivant. Limites : scalaires
  et listes en style bloc sous une section de premier niveau, pas de YAML complet ; un lien symbolique cassé compte comme
  absent ; `local x="$(…)"`, un `$(…)` dans une condition ou un script sans `set -e` masquent l'échec et retombent sur le
  vide (38 des 49 appels relevés le 2026-12-20, voir le journal).
- Attestation (commit, envoi, archivage TFVC) : pour chaque preuve acceptée, `source: adverse-review` cherchée au registre
  (`review_registry_file`, `_lib.sh`) : une ligne `v1` dont `preuve=` vaut `review_evidence_decisive_fingerprint`
  (`_lib.sh`) de la preuve. États : `attestee` (ligne
  `- attestation : en-tête et verdict connus du registre des relectures de ce poste, tels que déposés ; le texte des
  constats n'est pas vérifié` : le texte des constats et les chemins n'entrent pas dans l'empreinte), `non-attestee` (⚠️,
  signalée : déposée sur un autre poste, ou en-tête ou verdict modifié depuis), `indisponible` (⚠️, signalée : registre absent ou illisible,
  emplacement inconnu, empreinte impossible), `declarative` (`ai-debate`, `session` : dite, jamais signalée),
  `sans-objet` (aucune preuve acceptée). Seule exemption du registre : une unique ligne `source:` valant `ai-debate`
  ou `session`, suivie au plus d'un mot ; toute autre source, ou un champ en double, est cherchée au registre, par `preuve=`
  seul (l'en-tête entier, `delta:` compris, est dans l'empreinte). `level` : première ligne seulement. À l'envoi commit par commit, l'état le plus faible l'emporte. `non-attestee` et
  `indisponible` passent l'issue à `signale`, jamais à `refuse`. Journal : `attestation=<état>` en dernier champ ;
  `report` ajoute par section une ligne `Attestation des relectures valides (registre de ce poste) : …`, hors de toute
  règle, sur les seules lignes `relecture=ok` ; une telle ligne sans ce champ compte comme « plus ancienne ». Les preuves recopiées avant contrôle à l'envoi gardent
  leur empreinte (contenu, pas chemin).
- Journal `aic-barriere.journal` : une ligne par commit (`etape=commit`) ou par référence envoyée (`etape=envoi`), champs `clé=valeur` ; identifiants de fiches et empreintes Git
  seulement, aucun chemin, message, nom ni texte.
- `review-evidence.yml` (phase A) : déclencheur `pull_request` sans filtre de chemins, droits en
  lecture, `continue-on-error`, généré seulement pour `vcs_provider: git` avec CI active ; surveillé
  par les filtres de `ai-context-check.yml` et `template-smoke-test.yml`.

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
- Phase A : `test-task-completion-states.sh` (trois états présents partout, plus de « Avant DONE »
  ambigu ; « validation complète des modifications conservée » **remplacé le 2026-11-23** par la gate
  proportionnée : le test exige désormais « sans suite complète » pour « Modification vérifiée », « suite
  complète comprise » pour « Prêt à livrer » et la liste des cinq protections dans la gate),
  `test-commit-review-warning.sh`
  (avertissement sans refus, refus historiques intacts), `test-review-evidence-ci.sh` (rendu git,
  strict, lite, TFVC ; absence de filtre de chemins ; surveillance par les CI), `test-surface-manifest.sh`.
  Non vérifié en conditions réelles : comportement d'un agent sur une question en lecture et
  exécution du workflow sur une vraie PR GitHub.
- Barrière : `test-check-delivery-barrier.sh` (vrais commits dans des dépôts jetables : signalé, silencieux, refusé, commit
  non contrôlé, hooks d'une autre copie, barrière absente ou cassée, relevé, hors Git). Durée ajoutée mesurée le
  2026-12-20 sur un clone de ce dépôt : 1,2 s par commit (1,7 s avant, 3,0 s après, cinq essais chacun).
- Barrière à l'envoi : `test-delivery-barrier-push.sh` (vrais envois vers un dépôt distant local : chaque cas de base, commits
  hors contrôle, suite retrouvée après le commit, refus et passage, script absent ou cassé, reçu abandonné, fiches hors Git).
  Durées mesurées le 2026-12-20 sur un clone de ce dépôt : 1,5 s pour un commit relu (0,05 s avant), 12 s pour dix commits
  relus un par un, 2,9 s pour 18 commits dont un sans preuve ; `aic.sh ship` : 1,2 à 1,7 s de plus, sur 39 s.

- Attestation (2026-12-22) : `test-check-delivery-barrier.sh` (attestée, verdict retouché sur les deux lignes, inventée
  sous sa fiche et sous une autre, chemin retiré du corps, constat entier remplacé et fichier renommé (libellé limité à
  l'en-tête et au verdict), registre absent puis illisible, débat,
  session, aucun refus sous « refuse », registre jamais écrit, relevé avec et sans le champ), `test-delivery-barrier-push.sh`
  (plage attestée malgré la recopie, preuve inconnue signalée et envoyée sous « refuse », relevé des envois),
  `test-delivery-barrier-tfvc.sh` (archivage attesté, preuve inconnue non refusée sous « refuse », anciennes lignes). Rouges
  sur la barrière d'avant, verts après. Coût mesuré : 23 ms par attestation (registre de 301 lignes). Les fixtures
  inscrivent leurs preuves dans un registre jetable ; `tests/run-unit-tests.sh` en pose un pour toute la suite.
- Barrière sous TFVC : `test-delivery-barrier-tfvc.sh` (faux `tf` : trois contrôles, un seul `tf status`, reconnaissance
  de 21 formes d'archivage et refus de 16 autres commandes, Bash et PowerShell, sans `jq`, « refuse », pannes et
  lenteur, `aic.sh ship`, relevé, projet Git, fournisseur introuvable, `_lib.sh` en panne, rendu Copier). Essai réel avec Claude Code 2.1.332 le 2026-12-20. Durées : 3,0 ms par
  commande ordinaire, 7,6 ms pour une commande proche.

- Gestes (2026-12-28) : `check-delivery-barrier.sh geste <nom>…`, appelée par `check-commit-features.sh` en hook
  Claude, écrit `etape=geste  etat=vu  geste=<nom>  reglage=<réglage>` (tabulations), sans chemin ni commande. Noms :
  `no-verify-commit`, `no-verify-push`, `envoi-force`, `hooks-path`, `ecriture-reglages`, `ecriture-journal`,
  `ecriture-registre` ; tout autre nom est une erreur d'usage (code 2). La ligne dit que la commande a été demandée,
  pas qu'elle a réussi. `report` ne la compte pas. Rien sous « eteinte ».
- Essais (2026-12-28) : `test-check-delivery-barrier.sh` (quatre gestes, travail ordinaire, texte cité, dépôt jetable,
  branche par défaut annoncée, copie de travail, réglages, pannes ; rouge sur l'ancien code),
  `test-delivery-barrier-tfvc.sh` (journal TFVC). Lecture des commits comparée avant et après sur 6 004 textes : aucune
  différence. Rejeu sans exécution des commandes passées du poste du mainteneur : aucune note sur les trente derniers
  jours (12 951 commandes) ; trois notes plus anciennes (deux `git commit --no-verify`, une copie voulue de
  `.codex/hooks.json`, qu'un futur refus bloquerait). Durée médiane du hook : 29 ms avant et 31 ms après pour une
  commande ordinaire, 44 ms pour un geste hors projet, 0,8 s pour un argument de 200 ko. Windows non essayé. Le rejeu,
  la comparaison et les durées datent d'avant la correction du même jour et n'ont pas été refaits.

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
- 2026-10-17 (réouverture, phase A, Claude reprend le lot A0 de Codex) : trois états de fin de tâche — **Lecture terminée** (aucune modification durable du dépôt, par édition ou commande ; caches et temporaires des lectures exclus ; en cas de doute, modification), **Modification vérifiée** (validation complète actuelle, même sans commit), **Prêt à livrer** (même validation, seul état livrable, après accord humain). La définition de Codex (comparer le contenu au début et à la fin) est remplacée par l'absence de modification durable du dépôt (caches et temporaires des lectures exclus), moins coûteuse, le doute renvoyant à la validation complète. Avertissements non bloquants : `commit-msg` après les refus historiques, workflow `review-evidence.yml` sans filtre de chemins sur chaque PR, généré seulement pour git avec CI. Aucune protection retirée ; aucun allègement des modifications (phase B hors lot). **Remplacée le 2026-11-23** pour « Modification vérifiée » par la gate proportionnée (entrée du 2026-11-23 ci-dessous).
- 2026-10-17 (lot Q0, reprise par Claude du travail Codex) : preuves de non-régression fiables. Le cache `--reuse` ignorait les preuves de revue et les journaux, et pouvait rendre un vert mémorisé alors qu'une suite les lit : la clé les inclut désormais (`--include-review-artifacts`) et le cache se désactive en présence de fichiers ignorés sous les fiches. Les tests qui créent un dossier temporaire s'arrêtent si sa création échoue, au lieu d'écrire dans le dossier courant (cause du premier échec du pilote d'octobre) ; `test-temp-fixtures-fail-closed.sh` le vérifie sur six suites.
- 2026-10-17 (lot documentation, porteur `quality/review-evidence-gate`) : guides propagés (`README_AI_CONTEXT.md`, `docs/upgrading.md`, `docs/audit/REVIEW_PROMPT.md`) et registre de reprise `.docs/pilots/2026-10-17-reprise-excellence.md`.
- 2026-11-23 (porteur `quality/allegement-regles-fin-de-tache`, lot 4, accord explicite de Huy du même jour : « lance le lot 4 après la fusion ») : la décision du 2026-10-17 (validation complète après toute modification, même sans commit) est **remplacée, à titre d'expérience**, par la gate proportionnée. « Modification vérifiée » ne lance plus `check-baseline-regression.sh` ; la gate liste les protections toujours obligatoires et lance elle-même, dans le dépôt source, `check-dogfood-drift.sh` et `check-text-hygiene.sh`. « Prêt à livrer » garde la validation complète, suite comprise, et reste le seul état qui autorise commit ou PR. Écart à la condition de phase B de cette fiche (vérification bloquante sur toute PR) : le lot ne s'appuie pas sur elle, mais sur « Prêt à livrer », qui précède tout commit ou PR. Retour en arrière : section Lot 4 de la fiche porteuse.
- 2026-11-24 (porteur `quality/allegement-regles-fin-de-tache`, lot 4b, décision de Huy du même jour : « go, on garde et on réduit la liste ») : en « Modification vérifiée », la gate ne demande plus à l'agent que les tests du périmètre touché et la décision d'impact doc. La preuve de relecture, les contrats de fiche, les gabarits et la dérive, et l'hygiène du texte restent exigés par « Prêt à livrer » (`aic-ship` lance désormais la dérive et l'hygiène dans le dépôt source) ; la fraîcheur est tenue par les hooks de fin de tour et `commit-msg`. Garants prouvés et risque accepté : section Lot 4b de la fiche porteuse.
- 2026-11-24 (porteur `workflow/aic-dev-chantier-autonome`, lot 5, décision 4 de cette fiche porteuse : passage
  de relais) : nouveau verdict `non abouti`, accepté seulement option de chantier autonome allumée et PR en
  brouillon (`AIC_PR_DRAFT=1`) ; état `not-converged` sinon. Aucun autre contrôle n'est relâché.
- 2026-12-09 : une déclaration du corps en gras suivie d'une phrase (`**Verdict : go avec réserves.** …`) était rendue `verdict-illisible`, car le jeton n'était coupé ni au point ni au gras fermant ; le lecteur termine désormais la déclaration à la fermeture de l'emphase collée devant `VERDICT`, seulement dans trois formes : point juste avant la fermeture, point juste après, ou fin de ligne. Aucune forme ambiguë n'est admise en plus : l'emphase seule ne termine pas un verdict (`**Verdict : go** avec réserves` reste illisible), ni un autre signe, ni un marqueur dépareillé ou parasite ; vérifié par un balayage de 28 314 lignes comparant l'ancien et le nouveau lecteur. Révélé par les preuves de `workflow/knowledge-reference-repo-routing`.
- 2026-12-20 (décision du mainteneur « Oui, le lecteur d'abord », lot à part, traversée `core`, `quality`, `workflow`
  confirmée par lui) : le lecteur de configuration dit quand il n'a pas pu lire ; un réglage illisible met la barrière en
  panne, et le commit comme l'envoi refusent alors. Détail en Décisions et au journal.
- 2026-12-20 (décisions du mainteneur « Oui, la barrière », puis « Signaler d'abord ») : partie « au commit » du lot 1 du
  cadrage `2026-12-20-barriere-obligatoire-au-commit`. Les deux contre-avis défavorables (D1, D2) sont retenus : le
  journal mesure les variantes au lieu d'en choisir une. Détail en Décisions.
- 2026-12-22 (décision du mainteneur « arrêter les raccourcis », lot 2 et dernier du registre des relectures ; HANDOFF de
  `core/aic-shell-review-evidence-deposit`) : la barrière atteste la preuve qui décide par le registre du poste, signale
  sans jamais refuser, note `attestation=` au journal et le relevé la compte à part. `check-review-evidence.sh` reste
  intact : la barrière seule connaît le fichier de la preuve aux trois passages. Limite acceptée : un faux programme de
  relecture ou une ligne ajoutée à la main passent ; Codex dans son bac à sable d'écriture n'écrit pas hors du dossier de
  travail (mesuré), ses preuves y seront non attestées. Détail au journal.
- 2026-12-22 (réserves 1 et 2 de la relecture `2026-12-22-afeb5e51.md`, demande du pilote) : un second champ `source` dans
  l'en-tête faisait répondre « passe » ; la barrière lit désormais ses champs d'en-tête comme `check-review-evidence.sh`.
  Le relevé ne compte l'attestation que sur les relectures valides. Détail au journal.
- 2026-12-28 (réouverture, choix du mainteneur « Signaler d'abord », cadrage
  `2026-12-28-supervision-des-actions-agents`, lot 1) : quatre gestes notés au journal avant une commande shell de
  Claude, jamais refusés. Deux messages de refus indiquent toujours `--no-verify` à l'humain
  (`check-commit-features.sh`, `.githooks/pre-push`) : laissés en place, signalés au mainteneur.
- 2026-12-28 (relecture croisée du lot, deux défauts majeurs corrigés) : un `git checkout` ou `switch` empêchait de noter
  l'envoi forcé qui le suivait, et un environnement détourné pour une seule commande valait pour toute la ligne. Détail au
  journal.
- 2026-12-28 (relectures suivantes) : les formes restantes sont nommées comme limites, sans toucher au lecteur (deux
  choix du mainteneur, Décisions).
