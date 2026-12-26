# Worklog — workflow/required-commit-trailers

## 2026-10-06 — fraîcheur de docs/variables.md

- La documentation des variables reçoit les tables de modèles de revue ; les lignes contractuelles au commit restent inchangées.

## 2026-10-05 — cadrage et test rouge

- Périmètre : contrôle optionnel des préfixes de lignes dans le message complet reçu par `commit-msg`.
- Réutilisation : `project_config_list delivery required_commit_trailers`, déjà fourni par `.ai/scripts/_lib.sh` ; aucun nouveau helper.
- Test ajouté : absence, liste vide, liste satisfaite et préfixe manquant avec message de refus attendu.
- Prochaine étape : constater le rouge du cas manquant, puis implémenter et synchroniser le miroir Jinja.

## 2026-10-05 — implémentation

- Rouge constaté : `test-required-commit-trailers.sh` sortait en code 1 sur « un préfixe requis manquant doit être refusé ».
- Implémentation : lecture de `delivery.required_commit_trailers` par `project_config_list`, comparaison littérale au début de chaque ligne du fichier de message et refus détaillant les préfixes absents.
- Compatibilité : le nouveau contrôle ne s'exécute que lorsque le vrai hook fournit un fichier complet ; les modes agent et variable d'environnement gardent leur comportement.
- Tests ciblés verts : `test-required-commit-trailers.sh`, `test-check-commit-features-relevance.sh`, `test-features-out-of-vcs.sh`, puis `shellcheck -S error` sur le script et son test.

## 2026-10-05 — gate et auto-relecture

- Suite unitaire complète : 83/83 tests verts en 70 s avec 8 tâches (`unit-tests.log`). Un premier run sandboxé avait produit 2 faux rouges parce que le worktree hors racines inscriptibles empêchait la création de `.ai/.feature-index.checked`; le replay avec les droits adaptés est entièrement vert, sans correction hors périmètre.
- Smoke : PASS (`smoke-test.log`). Non-régression : `BASELINE: ok reason=suite-verte` (`baseline-regression.log`), avec `TMPDIR={dépôt}/.worktrees`.
- Contrôles déterministes : `check-skills-parity`, `check-shims`, `check-dogfood-drift`, `check-features --no-write`, `check-feature-docs --strict workflow/required-commit-trailers` et `check-feature-freshness --staged --strict` verts.
- Shellcheck CI : 160 fichiers contrôlés avec `-S error`, aucun constat (`shellcheck.log`).
- Auto-relecture selon `.ai/review/common.md` : aucun constat. Contrat opt-in et rétrocompatible ; refus explicite ; comparaison littérale sans interprétation d'entrée ; coût borné au nombre de préfixes et aux lignes du message ; nominal, vide et erreur couverts.
- Risques : aucun changement cassant, aucune migration, aucun impact sécurité/auth/tenancy, compatibilité arrière préservée par le no-op absent/vide.
- Décision documentation : **C — fiche feature mise à jour**, avec contrat `workflow/git-hooks`, référence de variable et worklogs couvrants.

## 2026-11-22 — rappel dédupliqué par défaut (surface traversée)

- `docs/variables.md` : seules les lignes de la dédup du rappel changent ; aucune variable de trailers touchée. Référence : [workflow/pre-turn-reminder](../workflow/pre-turn-reminder.md) ; cette fiche n'évolue pas.

## 2026-11-22 — lecture groupée de l'index (surface traversée)

- `docs/variables.md` : seule la ligne `AI_CONTEXT_INDEX_BATCH` est ajoutée ; aucune variable de trailers touchée. Référence : [core/feature-index-cache](../core/feature-index-cache.md) ; cette fiche n'évolue pas.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/check-commit-features.sh`, `template/.ai/scripts/check-commit-features.sh.jinja`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-21 — Réouverture

- Raison : constat laissé hors du lot « lecteur de configuration » (`5d8a38ff`). Dans `check-commit-features.sh`, la liste était lue par `done < <(project_config_list delivery required_commit_trailers …)` : le code 2 du lecteur se perdait, aucune mention n'était exigée. Mesuré le 2026-12-21 vers 12 h UTC sur l'ancien script, dépôt d'essai, mode crochet Git, message sans la mention exigée : avec `.ai/config.yml` remplacé par un dossier et `delivery.barrier: signale` dans `.ai/project/config.yml`, code 0 et commit accepté ; avec `.ai/project/config.yml` remplacé par un dossier, code 1, mais par l'étape de la barrière (réglage `delivery.barrier` illisible), pas par ce contrôle.
- Lot : « mentions obligatoires : lecture en échec », passage de relais workflow vers core et quality confirmé par l'utilisateur (bloc dans la fiche, Historique).

## 2026-12-21 12:25 — Clôture

- Correction : la liste est lue dans une variable, le code du lecteur est gardé ; un code non nul refuse le commit, code 1, sur le modèle de la lecture de `delivery.barrier` du même script. Miroir Jinja identique (`check-dogfood-drift.sh` vert).
- Avant et après, même dépôt d'essai : fichier absent, clé absente, liste vide, mention présente (code 0) et mention absente (code 1, préfixe nommé) gardent code et sortie ; les deux cas illisibles rendent le code 1 avec le message qui nomme le réglage.
- Autres boucles du script : la liste des chemins après un refus pour clé secrète (le refus a déjà eu lieu) et `features_matching_path` pour `feat:` (un échec mène au refus) ne laissent rien passer. `check-feature-freshness.sh`, appelé par ce script, affiche aussi la ligne « configuration illisible » et continue : hors de ce lot.
- Appelants : `.githooks/commit-msg` sort avec le code reçu (`|| exit "$?"`) ; le crochet agent de `.claude/settings.json` ne fournit pas de fichier de message, et ce contrôle n'y tourne pas, comme avant.
- Tests : `test-required-commit-trailers.sh` gagne « clé absente d'un fichier présent » et « configuration illisible » (code 1 exact, réglage nommé). Sur l'ancien script le test échoue (« le refus doit nommer le réglage illisible ») ; sur le nouveau il est vert, mesuré le 2026-12-21 vers 12 h 20 UTC sous Bash 3.2.

## 2026-12-21 13:12 — Suite rouge, refus déplacé à la fin

- Suite complète du 2026-12-21 (12:33 à 12:56 UTC, arbre `cc7c3983`) : `BASELINE: regression`, seul `test-check-delivery-barrier.sh` en échec. Avec `.ai/project/config.yml` illisible, le refus de ce contrôle sortait avant l'étape de la barrière, dont le test attend le message propre (« réglage delivery.barrier illisible ; commit refusé ») et le rappel `git commit --no-verify`.
- Correction, décidée par le pilote : le message s'affiche dès la lecture en échec, la boucle des mentions est sautée, l'échec est retenu ; juste avant le `exit 0` final, un échec retenu sort en code 1. Entre le bloc et la fin du script, un seul `exit 0`, le dernier ; les autres sorties sont des `exit 1`. Le script de fraîcheur appelé entre-temps ne sort en code 2 que sur une option inconnue.
- Test : cas ajouté, `.ai/config.yml` illisible et `delivery.barrier: signale` lisible dans `.ai/project/config.yml`. Lancé seul : ancien script, code 0 reçu (rouge) ; nouveau, vert.
- Tests dépendants (scripts qui copient ou appellent ce script, et tests qui rendent une configuration illisible), 13 tests, tous verts le 2026-12-21 entre 12:58 et 13:10 UTC : `test-check-agent-config`, `test-check-commit-features-relevance`, `test-check-delivery-barrier`, `test-delivery-barrier-push`, `test-delivery-barrier-tfvc`, `test-feature-markdown-indexes`, `test-features-out-of-vcs`, `test-knowledge-workflow`, `test-read-yaml-scalar`, `test-required-commit-trailers`, `test-review-level`, `test-rule-declaration`, `test-targeted-regressions`.

## 2026-12-21 13:19 — Preuves de relecture

- Première relecture « go avec réserves » sur l'empreinte `948dcf5e` ; le contenu a ensuite été corrigé après la suite complète rouge. Sa preuve est retirée du lot : son verdict porte sur un contenu qui n'est plus celui du lot.
- Deuxième relecture (`review/2026-12-21-557e1bc4.md`) « blocked » sur ce seul point : la première preuve, restée indexée, portait une empreinte périmée.

## 2026-12-21 13:30 — Troisième relecture et suite complète

- Troisième relecture (`review/2026-12-21-557e1bc4.ronde2.md`) : « go avec réserves ». Sa réserve N2 dit que l'étape « gate complète verte » de la fiche n'est vraie qu'une fois la suite complète relancée sur ce contenu.
- La suite complète est relancée avant le commit, et le commit n'a lieu que si elle est verte ; le verdict est porté par le message de commit et par le journal de la barrière.
- Lot replacé sur `99b426f8` (pointe de `claude/fiabilite-lots-reunis`) par commit de transport puis `cherry-pick -n`, mêmes fichiers indexés.

## 2026-12-26 — surface traversée par `workflow/git-hooks`

- `check-commit-features.sh` distingue un refus d'une panne et lit les guillemets comme le shell quand Claude l'appelle. Les
  contrôles portés par cette fiche et le comportement du hook Git ne changent pas.
