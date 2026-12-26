# Worklog — workflow/git-hooks

## 2026-10-05 — lignes contractuelles optionnelles au commit

- `commit-msg` peut désormais exiger les préfixes listés dans `delivery.required_commit_trailers`.
- Le contrôle lit seulement le fichier complet fourni par Git, sans extrapoler depuis l'extraction best-effort d'une commande agent.
- Couverture : `tests/unit/test-required-commit-trailers.sh` vérifie clé absente, liste vide, satisfaction et refus explicite.


## 2026-05-12 — impact Q4 régressions ciblées

- Surface : `template/.ai/scripts/check-commit-features.sh.jinja`.
- Impact : le hook commit-msg rendu par Copier herite de la correction heredoc du guard commit.
- Validation : `bash tests/unit/test-targeted-regressions.sh` PASS.

## 2026-06-28 — dogfooding de l'enforcement (Phase 0 / A2)
- Réactivation du moat sur le clone source : `git config core.hooksPath .githooks` (était `/dev/null`). commit-msg + pre-commit + post-checkout désormais actifs chez le mainteneur.
- Décision tracée : `doctor` warn (pas hard-fail) car les clones CI n'ont pas `core.hooksPath` → faux positif ; garantie CI portée par `ci-guard`.
- Evidence : `doctor` « git hooks path configured (.githooks) » + commit-msg rejette un `feat:` sans fiche.
- Fichiers : .docs/features/workflow/git-hooks.md (+ worklog)

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : `template/.ai/scripts/check-commit-features.sh.jinja` lit le delta via provider VCS. En Git, le hook commit-msg garde la même sémantique staged.
- En TFVC, `.githooks` n'est pas scaffoldé ; les checks sont exposés en commandes manuelles/CI.
- Validation portée par `core/vcs-provider-abstraction`.

## 2026-07-07 — fix P0 : re-stage worklog jamais déclenché (AGT-8 cassé)

- Constat (second audit du delta AGT-8 non commité) : la condition `staged_before` était capturée avant l'appel à `auto-progress.sh`, donc jamais vraie pour le cas nominal (worklog créé/complété PAR le hook) — les worklogs n'étaient plus jamais re-stagés automatiquement, casse silencieuse de la garantie "auto-worklog universel".
- Fix : `.githooks/pre-commit` + `template/.githooks/pre-commit.jinja` — remplacer `staged_before` par `current_features` (clés de features dérivées des fichiers RÉELLEMENT stagés dans ce commit, calculées dans la même boucle que l'écriture du trace). Le worklog est re-stagé si sa feature est dans `current_features` ; sinon (trace résiduelle d'une session interrompue), il ne l'est pas — préserve l'intention réelle d'AGT-8 sans casser le cas nominal.
- Doc alignée : `.githooks/README.md` + `template/.githooks/README.md.jinja`, en-tête du hook (étape 4), section "Comportement attendu"/"Validation" de cette fiche.
- Test réécrit : `tests/unit/test-pre-commit-worklog-stage.sh` couvre désormais les deux cas (nominal → re-stage ; résiduel → pas de re-stage), alors que l'ancienne version verrouillait le comportement cassé.
- Validation : `bash tests/unit/test-pre-commit-worklog-stage.sh` PASS ; `bash tests/smoke-test.sh` PASS ; `diff .githooks/pre-commit template/.githooks/pre-commit.jinja` ne montre plus d'écart que la ligne Jinja `{{ agents | join(', ') }}`.

## 2026-07-07 — fix P1/P3 : ordre -m/--message= et forme -F collée (AGT-7)

- Constat (second audit du delta AGT-7 non commité) : les branches `--message=...` étaient testées avant les branches `-m "..."` préexistantes ; un commit `-m "..."` valide contenant littéralement `--message=` était mal-extrait et rejeté à tort. Repro : `git commit -m "fix: gérer --message=... et -F dans check-commit-features"` → refusé avant fix.
- Fix P1 : `.ai/scripts/check-commit-features.sh` (+ template) — réordonné pour tester `-m` avant `--message=`.
- Fix P3 : ajout de la forme collée `-Fmsg.txt` (sans espace, valide en git) via une branche `-F([^[:space:]\;\&\|]+)` après les formes avec espace.
- Test étendu : `tests/unit/test-check-commit-features-relevance.sh` couvre désormais -F quoté (simple/double/chemin absolu), -F collé, les 6 variantes --file/--file=, --message=' '/--message=sansespace, et verrouille la régression P1 (`-m` contenant `--message=`).
- Validation : `bash tests/unit/test-check-commit-features-relevance.sh` PASS ; `diff .ai/scripts/check-commit-features.sh template/.ai/scripts/check-commit-features.sh.jinja` → aucun écart ; `bash tests/smoke-test.sh` PASS.

## 2026-07-03 — done
- Intent : clôturer `git-hooks` après vérification que l'assertion pre-commit demandée existe déjà dans le smoke.
- Fichiers/surfaces : `.docs/features/workflow/git-hooks.md`, `.docs/features/workflow/git-hooks.worklog.md`.
- Décision : statut `done`; hooks Git restent le point de convergence universel, activation locale documentée.
- Validation : relecture `tests/smoke-test.sh` bloc `[18/28]`; `bash .ai/scripts/check-feature-docs.sh --strict workflow/git-hooks`; `bash .ai/scripts/check-features.sh --no-write`; `bash .ai/scripts/check-feature-freshness.sh --worktree --strict`; `bash tests/smoke-test.sh`.
- Next : aucune action immédiate.

## 2026-07-16 — HANDOFF gate commit
- Le template `check-commit-features.sh.jinja` devient une dépendance partagée ; son propriétaire direct reste `quality/doc-freshness`.
- Le contrat des hooks Git reste inchangé : le commit-msg exécute toujours le même checker et la freshness stricte.

## 2026-09-12 — réouverture : re-stage borné et annoncé, contrôle du périmètre commité

- Origine : rétrospective de la migration Stade (ticketing.apps). Le commit initial `140bb779c` embarquait `docs/features/back/webhook-ticket-food-beverage-mirror-reception.{md,worklog.md}` (2 fichiers, 318 insertions, hors périmètre) ; réécrit en `969cce35c` trois minutes plus tard. Cause non démontrée : la trace `.ai/.session-edits.flushed` est vidée par `auto-progress.sh` (ligne 167), il ne reste aucune preuve de ce que le hook a re-stagé.
- Lecture du hook avant correctif : `git add -- "$fiche_path"` s'appliquait à toute feature de la trace (résiduelle comprise), sans annonce ; seul le worklog était borné à `current_features`. Le hook seul n'explique pas l'entrée du worklog webhook (aucun fichier stagé ne matchait ses `touches:`).
- Édits : `.githooks/pre-commit` + `template/.githooks/pre-commit.jinja` — fonction `restage` : re-stage fiche et worklog des seules features de `current_features`, annonce `ai_context pre-commit : re-stage <chemin> (<scope/id>)` sur stderr quand le worktree diffère de l'index.
- Nouveau `.ai/scripts/check-commit-perimeter.sh` (+ miroir `.sh.jinja` identique, aucun `${#`) : `--expected FILE|-` (chemins/globs, sémantique `path_matches_touch`), `--staged` ou `--commit REV` ; hors liste → exit 1.
- Tests : `tests/unit/test-pre-commit-worklog-stage.sh` étendu (fiche résiduelle non re-stagée, annonces stderr) ; `tests/unit/test-check-commit-perimeter.sh` créé. Les deux PASS.
- Câblage : étape 6 d'`aic-ship` (4 copies) — capturer `git diff --cached --name-only` avant le commit, lancer le contrôle après.
- Next : preuve live sur un commit réel ; retour à `done` après `aic-ship`.

## 2026-09-12 13:15 — preuve live + DONE

- Preuve live exécutée en worktree isolée (branch test/git-hooks-proof, commit 66a912a).
- Scénario : fichier `scripts/proof/test-perimeter-extra.sh` entrant dans un commit sans être déclaré en `touches:` de sa fiche (`touches_shared:` seulement).
- Résultat :
  - Commit réussi (hook pre-commit ne bloque jamais, exit 0 garanti).
  - `check-commit-perimeter.sh --expected <liste-strict> --commit HEAD` détecte et signale exactement le fichier out-of-scope avec `❌ hors périmètre prévu (1)`.
  - Similaire au cas réel Stade 140bb779c (webhook-ticket-*.json scope:back entrés dans un commit scope:front).
- Usage : `aic-ship` étape 6 capture le périmètre avant commit, lance le contrôle après. Non bloquant (exit 1 = fichier trouvé, exit 0 = OK).
- Statut : **fiche passée à DONE**. Preuve live suffisante ; règle appliquée et insuffisance documentée (détecteur checkout-partagé reste À-faire, hors périmètre).

## 2026-09-22 — core/features-out-of-vcs (v1.7.0)

Nouveau hook `.githooks/post-commit` : resynchronise `.ai/.docs-baseline.json` après chaque commit quand `features.vcs_tracked: false`. No-op immédiat sinon, non bloquant par construction (toute erreur → exit 0). Absent des profils `lite` et `tfvc`, qui ne rendent pas `.githooks/`.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-check-commit-features-relevance.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-26 — état sans-module

- `commit-msg` reconnaît la réponse `sans-module` du contrôle de relecture. Aucun refus ajouté ni retiré quand le module est installé (`core/noyau-et-modules`).

## 2026-12-26 — deux blocages à tort du contrôle de commit

- Reproduits sur la 3.0.1 : avec `TMPDIR` vers un dossier absent, `git commit -m "fix: x"` est refusé (code 2) avec une seule
  erreur de `mktemp` ; `rg -n "x\"y; git commit -m wip" .` est refusé comme un message invalide.
- **Cause 1** : `finish` changeait tout code non nul en 2 sans distinguer un refus d'une panne. Correction : `refuse` marque
  chaque refus décidé ; sans cette marque, la sortie est une panne annoncée, code 1. `check-feature-freshness.sh` rendait 1
  pour un manque comme pour une panne : il rend maintenant 3 pour une panne (`quality/doc-freshness`).
- **Cause 2** : la parité des guillemets était comptée caractère par caractère. Correction : `runs_as_command` lit le texte
  comme le shell, en un seul passage d'`awk`, et dit si une commande placée après serait exécutée.
- **Première version refaite après relecture.** Elle classait le texte avant le dernier séparateur, par morceaux d'expressions
  régulières. Hypothèse démentie : le séparateur trouvé n'est pas toujours celui qui sépare. Après `\;` ou un commentaire en
  `;`, puis un retour à la ligne, un vrai commit n'était plus jugé ; 25 Ko de guillemets dépassaient les 5 s du hook. Plutôt
  que d'ajouter des cas, la lecture suit maintenant la position de commande jusqu'au mot `git` : 20 Ko en 0,2 s.
- **Semblables corrigés dans le même script** : `$'…\'…'`, commentaire (`ls # voir ; git commit …`), séparateur échappé
  (`\;`), fin de ligne échappée dans un argument. À l'inverse, `echo "l'idée" && git commit -m wip` échappait au contrôle :
  il est maintenant jugé. Le refus du contrôle des fiches s'écrivait sur stdout, que Claude Code ne lit pas quand un hook
  bloque : sa raison part sur stderr.
- **Semblables cherchés ailleurs** (`grep -l tool_input.command .ai/scripts/*`) : `tfvc-checkin-guard.sh` a déjà son analyseur
  de mots et traite une panne à part.
- **Dépendants** : `.githooks/commit-msg` refuse tout code non nul ; `stop-doc-gate.sh` et `aic.sh` ne testent que « nul ou
  non » ; rien ne change pour eux.
- **Reste** : `stop-doc-gate.sh` présente encore une panne du contrôle des fiches comme une fiche à compléter, une fois par
  tour. Les accents graves ne sont pas suivis.
- Relecture par un agent en contexte neuf, même fournisseur (`claude -p` et `codex` indisponibles sur la machine) : go avec
  réserves ; la réserve importante est corrigée ci-dessus. Bash 3.2 non essayé, faute de binaire.
- Test : `test-check-commit-features-relevance.sh`, rouge sur les scripts de la 3.0.1, vert après.
- Comparaison avec le vrai Bash, faux `git` à l'appui, sur 5 800 commandes valides tirées au hasard : seuls écarts, des
  expressions arithmétiques sur plusieurs lignes (`$((` … `)`).

## 2026-12-26 — seconde relecture du contrôle de commit

- La réécriture `runs_as_command` a été relue par un agent en contexte neuf, même fournisseur : go avec réserves, huit constats.
- **Constats corrigés** :
  - après une affectation, une redirection ou `env` suivis d'une fin de ligne échappée, un vrai commit n'était plus jugé,
    alors que la 3.0.1 le jugeait ; il l'est de nouveau ;
  - un `git commit` cité arrêtait la lecture : un vrai commit placé après passait. `after_executed_commit` remplace
    `runs_as_command` et continue jusqu'au premier `git commit` qui serait exécuté ;
  - ` #` dans `${…}` était lu comme un commentaire, et `$$'` comme `$'` ;
  - une panne de `jq` ou de `grep` sortant en 2 bloquait encore Claude ;
  - index des fiches impossible à générer et sans cache : le contrôle des fiches acceptait le commit
    (`quality/doc-freshness`), alors que la fiche promet un refus du hook Git ;
  - temps quadratique avec l'`awk` de Kernighan : 14 s pour 60 Ko. La lecture se fait ligne par ligne : 0,3 s au plus pour
    64 Ko avec `gawk`, `mawk`, `busybox` et l'`awk` de Kernighan.
- **Laissés au hook Git** : `sudo -u`, `timeout 60` et autres commandes à arguments placées devant une fin de ligne échappée,
  commit exécuté dans `${x:-…}` ou dans `[[ … ]]` avec un `#`, accents graves. `stop-doc-gate.sh` présente toujours une panne
  comme une fiche à compléter.
- Preuves : nouveaux cas dans `test-check-commit-features-relevance.sh`, verts avec les quatre `awk`. Comparaison avec le vrai
  Bash : 2 848 commandes, aucun écart ; avec des formes plus rares, 4 398 commandes et 24 écarts. Les écarts affichés sont des
  `${x:-…}` ou des commandes que Bash saute parce que la précédente échoue. Bash 3.2 et macOS non essayés.
- Cette correction n'a pas eu de troisième relecture.
