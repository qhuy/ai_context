---
id: features-out-of-vcs
scope: core
title: Mode « fiches hors VCS »
status: done
depends_on: []
touches:
  - .ai/scripts/docs-baseline.sh
  - .ai/scripts/check-commit-features.sh
  - .ai/scripts/check-shims.sh
  - .githooks/post-commit
  - template/.ai/scripts/docs-baseline.sh.jinja
  - template/.ai/scripts/check-commit-features.sh.jinja
  - template/.ai/scripts/check-shims.sh.jinja
  - template/.githooks/post-commit.jinja
  - tests/unit/test-features-out-of-vcs.sh
  - tests/unit/test-docs-baseline.sh
touches_shared:
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - .ai/config.yml
  - template/.ai/config.yml.jinja
  - .ai/.gitignore
  - template/.ai/.gitignore
  - .ai/scripts/check-feature-freshness.sh
  - template/.ai/scripts/check-feature-freshness.sh.jinja
  - .ai/scripts/doctor.sh
  - template/.ai/scripts/doctor.sh.jinja
product: {}
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: true
    observability: false
progress:
  phase: done
  step: "livré en v1.7.0"
  blockers: []
  resume_hint: "déploiement sdk : copier update, hook PreToolUse, clé, core.hooksPath — voir worklog"
  updated: 2026-09-23
type: feature
keywords:
  - installer ai_context sans versionner l'outillage
  - dépôt client où .ai et .docs sont exclus
  - fiche feature invisible du delta git
  - freshness staged qui échoue alors que la fiche existe
  - commit feat sans fiche stagée
  - baseline de hachage des docs
  - git info exclude plutôt que gitignore
---

# Mode « fiches hors VCS »

## Résumé

Mode opt-in, project-owned, qui permet d'utiliser ai_context dans un dépôt où
l'outillage (`.ai/`, `.docs/`, `.claude/`, shims) ne doit **jamais** être
versionné — typiquement un dépôt client exclu via `.git/info/exclude`. Les
gates de fraîcheur documentaire cessent alors de lire les fiches par `git` et
les lisent sur disque, avec une baseline de hachage locale pour savoir ce qui a
bougé depuis le dernier commit.

## Objectif

Sans ce mode, trois contrôles échouent systématiquement dans un dépôt où les
fiches sont exclues de git : une fiche exclue n'est ni « staged » ni
« pending », donc invisible des deltas. Constat reproduit le 2026-09-22 sur
`fan-xp/sdk` (ai_context v1.6.0) :

- `check-feature-freshness.sh --worktree --strict` → FAIL alors que fiche et
  worklog viennent d'être écrits ;
- `check-feature-freshness.sh --staged --strict` → FAIL, même cause ;
- `check-commit-features.sh` sur un `feat:` → « sans fichier feature dans le
  delta staged ».

## Périmètre

### Inclus

- Clé project-owned `features.vcs_tracked` (défaut `true`).
- Baseline de hachage `.ai/.docs-baseline.json` + script `docs-baseline.sh`.
- Adaptation de `check-feature-freshness.sh` (`--staged`, `--worktree`,
  `--base/--head`) et de `check-commit-features.sh`.
- Hook `post-commit` de resynchronisation de la baseline.
- Correction du faux positif `check-shims.sh` sur un dossier de skills
  project-owned dont l'agent n'est pas sélectionné.
- Affichage du mode dans `doctor.sh`.

### Hors périmètre

- Provider `tfvc` : le mode n'est pas supporté, mais ne casse rien (la clé est
  simplement sans effet utile, les checks TFVC gardent leur comportement).
- Versionner les fiches ailleurs (dépôt de docs séparé, synchronisation).
- Modification de `.gitignore` du dépôt hôte : le mode suppose
  `.git/info/exclude`, qui ne révèle pas l'outillage.

## Invariants

- Clé absente ou `true` ⇒ comportement identique à l'octet près. Aucun test
  existant n'est modifié.
- Aucun check en lecture ne réécrit la baseline (contrat
  `quality/read-only-checks-contract`).
- Aucun script ne fait `git add` sur une doc exclue.

## Comportement attendu

Quand `features.vcs_tracked: false` :

1. Les fiches et worklogs sont énumérés depuis le disque (déjà le cas :
   `build-feature-index.sh` utilise `find`).
2. `check-commit-features.sh`, sur un `feat:`, exige qu'au moins une fiche de
   l'index **couvre** (`touches:`) un fichier non-doc stagé, au lieu d'exiger
   une fiche stagée.
3. `check-feature-freshness.sh` remplace « doc présente dans le delta git » par
   « doc modifiée depuis le dernier commit », calculé par comparaison de hash
   avec `.ai/.docs-baseline.json`.
4. `doctor.sh` affiche « fiches hors VCS : actif ».

## Contrats

- `features_vcs_tracked()` (dans `_lib.sh`) : code retour `0` si les fiches
  sont versionnées (défaut), `1` sinon. Lit `.ai/project/config.yml` en
  priorité, sinon `.ai/config.yml`, sans dépendance à `yq`.
- `docs-baseline.sh --write` : écrit `.ai/.docs-baseline.json`
  (`{"<path>": "<sha256>"}`).
- `docs-baseline.sh --changed` : émet un chemin par ligne pour chaque doc dont
  le hash diffère de la baseline ou qui en est absent.

## Décisions

- **Critère « modifié » = baseline de hachage, pas mtime.** Voir le worklog
  pour l'arbitrage complet.

## Validation

- `tests/unit/test-features-out-of-vcs.sh` (7 scénarios d'acceptation).
- `tests/unit/test-docs-baseline.sh`.
- `bash tests/smoke-test.sh`.

## Déploiement / rollback

- Feature flag : clé `features.vcs_tracked`, opt-in, défaut `true`. Lue dans
  `.ai/project/config.yml` en priorité, sinon `.ai/config.yml`.
- Migration progressive : livrée en v1.7.0 (commit `8182728`), les projets
  consommateurs la reçoivent par `copier update`. Vérifié v1.6.0 → v1.7.0 sur
  un projet jetable : 0 fichier `.rej`, mode « inactif » par défaut (worklog,
  « Release v1.7.0 » §3). Activation sur un dépôt hôte : poser la clé à
  `false`, `git config core.hooksPath .githooks`, puis
  `bash .ai/scripts/docs-baseline.sh --write`. Profils `lite` et `tfvc` : pas de
  `.githooks/` dans le rendu, donc pas de `post-commit` ; la baseline s'y
  resynchronise à la main avec `docs-baseline.sh --write`.
- Plan de rollback : retirer la clé ou la remettre à `true`. La baseline n'est
  alors plus lue (`check-feature-freshness.sh:146` ne l'interroge que si
  `features_vcs_tracked` échoue) et `post-commit` ne la met plus à jour ; il
  continue d'appeler la barrière de livraison, qui ne dépend pas de ce mode et
  lit alors les blocages dans Git. `.ai/.docs-baseline.json` est gitignoré
  (`.ai/.gitignore:31`) et peut être supprimé sans effet. Retour à une version
  antérieure du template : `copier update --vcs-ref=v1.6.0` — Hypothèse, non
  exécuté.
- Vérifications post-déploiement : `doctor.sh` affiche le mode et signale une
  baseline absente ; `docs-baseline.sh --changed` doit être vide juste après un
  commit (vérifié lors du cycle complet, worklog « Release v1.7.0 »).

## Cross-refs

- `quality/doc-freshness`
- `core/vcs-provider-abstraction`
- `core/agents-md-shim-canonical`

## Historique / décisions

- 2026-09-22 — Cadrage à partir de la sonde `fan-xp/sdk` (v1.6.0) : les trois
  gates échouent parce qu'ils cherchent la doc dans un delta produit par `git`.
- 2026-09-22 — Critère « doc modifiée » : baseline de hachage retenue, mtime
  écarté (le gate deviendrait muet dès le deuxième tour). Baseline absente ⇒
  docs considérées non modifiées, avec un avertissement qui nomme le remède.
- 2026-09-22 — Lecture de la clé par un parseur awk plutôt que
  `read_config`/`yq` : sans `yq`, le repli silencieux sur `true` ignorerait le
  mode sans le dire.
- 2026-09-22 — Limite connue assumée : `review-delta.sh`, `pr-report.sh` et
  `adverse-review.sh` ne listent pas les fiches hors VCS (rapports, pas gates).
- 2026-09-22 — Release v1.7.0 (commit `8182728`, tag `v1.7.0`), puis clôture
  `status: done` (commit `a6bcf09`).
- 2026-09-23 — Ajout des sections « Déploiement / rollback » et « Historique /
  décisions », exigées par `check-feature-docs.sh` pour une fiche `done` avec
  `doc.requires.rollout: true`.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, correctif des hooks qui dépassent leur délai) : `check-commit-features.sh` et `check-feature-freshness.sh` (+ jinja) réutilisent l'index en cache s'il est frais ; le mode « fiches hors VCS » est inchangé. Contrôles : `test-hook-index-bounded-refresh.sh`, mesure avant/après sur copie de bob-cadrage.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : fiches hors gestion de version : `docs_added_since_baseline` (nouvelle) donne les docs absentes de la baseline, et `check-commit-features.sh` lance le contrôle de déclaration des règles métier quand les fiches ne sont pas versionnées ; une fiche nouvelle y est reconnue par la baseline.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, revue du lot) : le contrôle de déclaration lit la version de travail : une fiche indexée dont la version de travail diffère est refusée ; une erreur du contrôle arrête le commit au lieu de l'autoriser en silence.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : le contrôle de déclaration décide sur le code de retour de `knowledge.sh` (0, 10, 11), jamais sur un texte ; au commit il juge l'index git (fiches du lot et références locales) ; une lecture de l'index qui échoue arrête le commit.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, cinquième passe) : `.ai/scripts/check-commit-features.sh` touché pour le contrôle de déclaration des règles métier (au commit, configuration, fiches et hub du dépôt courant lus dans l'index) ; sans changement du comportement de cette fiche.
- 2026-12-20 (traversée par `core/aic-surface-canonical`, contrôles des règles, lot 2) : `check-commit-features.sh` (et miroir) refuse au commit une clé secrète de forme connue dans une ligne ajoutée ; le mode « fiches hors VCS » n'est pas modifié.
- 2026-12-20 (traversée par `core/aic-surface-canonical`, contrôles des règles, lot 2, réserve de la relecture) : une clé secrète qui contient `0000`, `1234` ou `abcd` est refusée ; seuls `xxxx`, `EXAMPLE` et `FAKE` marquent un exemple, comme la documentation le disait déjà. Comportement de cette fiche inchangé.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière au commit) : `check-commit-features.sh` appelle la barrière de livraison en dernier, et `post-commit` l'appelle avant la baseline ; miroirs alignés, comportement de cette fiche inchangé.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière à l'envoi) : `docs-baseline.sh --write` enregistre aussi, dans le dossier Git, les blocages ouverts au dernier commit, pour que la barrière distingue un blocage ancien d'un blocage inscrit par le commit ; format de la baseline inchangé. Retour arrière corrigé : `post-commit` n'arrête que la baseline, pas la barrière.
- 2026-12-20 — surface traversée par le lot « boucles qui écrivent » (porteuse : `core/feature-index-cache`) : `write_baseline` (`docs-baseline.sh`), `docs_changed_since_baseline` (`_lib.sh`) et la boucle des références de `check-shims.sh`, avec leurs miroirs. Chaque boucle concernée lit désormais toute son entrée avant d'écrire : avec Bash 3.2, une boucle nourrie par `< <(…)` qui écrit dans un tube pendant que son processus enfant se termine perdait la ligne (« Interrupted system call »). Sortie, ordre et code de retour inchangés (comparés avant et après), autant de processus qu'avant ; cette fiche n'évolue pas. Détail et preuves : historique de `core/feature-index-cache`.
- 2026-12-22 (traversée par `quality/doctor`, contrôle des hooks Git) : `doctor.sh` contrôle chaque hook livré dans le dossier que Git utilise ; aucun changement de comportement de cette fiche.
- 2026-12-25 (demande de Huy, « réparer les vérifications », porté par `workflow/git-hooks`) : `check-commit-features.sh` rend 2 au lieu de 1 quand Claude l'appelle, seul code qui bloque une commande dans Claude Code ; en hook Git et en appel explicite, le code 1 et les règles de cette fiche ne changent pas.
- 2026-12-28 (traversée par `quality/review-evidence-gate`) : `check-commit-features.sh`, en hook Claude, note quatre gestes qui contournent la supervision au journal de la barrière ; les règles de cette fiche et les codes de retour ne changent pas.
