# Worklog — workflow/stop-turn-doc-gate

## 2026-06-26 — création + implémentation

- Cadrage `aic-frame` (niveau high). Cause racine corrigée : `check-feature-freshness.sh` sans `--staged` compare des timestamps de commits (mode historique), pas le working tree — aveugle aux édits non commités. Vérifié empiriquement.
- 3 décisions tranchées avec l'utilisateur : (1) nouvelle feature `workflow/stop-turn-doc-gate` cross-scope + HANDOFF `quality` ; (2) blocage jusqu'à résolution ; (3) anti-bruit via `coverage.roots+extensions`.
- Implémenté :
  - `_lib.sh` : `coverage_config_file`, `read_coverage_list`, `path_in_coverage_scope` (+ jinja).
  - `check-feature-freshness.sh` : mode `--worktree` présence-based via `collect_uncommitted_paths`, filtré « substantiel » (+ jinja, copie identique).
  - `stop-doc-gate.sh` : orchestrateur read-only, `decision:block`, `stop_hook_active`, `AIC_DOC_GATE=off`, warn orphelins (+ jinja).
  - `stop-sequence.sh` : hook Stop unique sérialisant gate → archivage (+ jinja).
  - `.claude/settings.json` : Stop ramené à `stop-sequence.sh` (timeout 20) (+ jinja).
  - Docs : `QUALITY_GATE.md` section « Fraîcheur en fin de tour » (+ jinja).
  - Tests : `tests/unit/test-stop-turn-doc-gate.sh` (7 cas) + extension `test-read-only-checks-contract.sh` + enregistrement `tests/smoke-test.sh`.
- Découverte clé : les hooks Stop tournent **en parallèle** (doc officielle). D'où le sequencer : sans lui, `auto-worklog-flush` auto-touche le worklog et neutralise le gate.
- Reste avant DONE : `tests/smoke-test.sh` complet + `check-dogfood-drift.sh` ; traiter les obligations freshness staged multi-features (`_lib.sh` couvert par ~8 fiches).

## 2026-06-26 — couverture incidente (workflow/feature-consolidation-nudge)
- Surface partagée touchée (.claude/settings.json, jinjas template, ou .ai/workflows/feature-update.md) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : `stop-doc-gate.sh` utilise le provider VCS pour lister les changements locaux. Comportement bloquant inchangé.
- Validation portée par `core/vcs-provider-abstraction`.

## 2026-07-03 — done
- Intent : clôturer `workflow/stop-turn-doc-gate` après validation du gate Stop, du mode `--worktree` et du sequencer gate -> archivage.
- Fichiers/surfaces : `.docs/features/workflow/stop-turn-doc-gate.md`, `.docs/features/workflow/stop-turn-doc-gate.worklog.md`.
- Décision : statut `done`; aucune action immédiate, réouverture seulement si le contrat Stop, la fraîcheur `--worktree` ou l'ordre gate -> archivage change.
- Validation : `bash tests/unit/test-stop-turn-doc-gate.sh`; `bash tests/unit/test-read-only-checks-contract.sh`; `bash -n .ai/scripts/stop-doc-gate.sh .ai/scripts/stop-sequence.sh .ai/scripts/check-feature-freshness.sh template/.ai/scripts/stop-doc-gate.sh.jinja template/.ai/scripts/stop-sequence.sh.jinja template/.ai/scripts/check-feature-freshness.sh.jinja`; `bash .ai/scripts/check-dogfood-drift.sh`; `bash tests/smoke-test.sh`.
- Next : aucune action immédiate.

## 2026-07-06 — HANDOFF depuis workflow/codex-hooks-parity
- `stop-doc-gate.sh` (+ miroir jinja) : header seul requalifié — le protocole `stop_hook_active` + `decision:block` est partagé par Claude et Codex (doc officielle vérifiée 2026-07-06) ; le gate est désormais branché opt-in côté Codex via `.codex/hooks.json` généré. Aucun changement de logique.
- Validation portée par `workflow/codex-hooks-parity` (tests stop-hook inchangés dans la boucle unitaire).

## 2026-07-06 — requalification Claude-only → protocole partagé (suite HANDOFF)
- Corps de fiche + `QUALITY_GATE.md` (+ jinja) : le gate Stop n'est plus décrit « Claude-only » — protocole `decision:block` partagé, branché par défaut côté Claude et opt-in côté Codex via `.codex/hooks.json`. Warn orphelins : canal Claude, ignoré par Codex. Aucun changement de logique.
- Validation portée par `workflow/codex-hooks-parity`.

## 2026-08-07 — alignement du défaut hooks Codex
- Intent : corriger les sections courantes restées sur l'ancien opt-in après la décision R5 du chantier restitution.
- Fichiers/surfaces : fiche `workflow/stop-turn-doc-gate`, `QUALITY_GATE.md` runtime/template.
- Décision : protocole partagé inchangé ; Claude et Codex sont hookés par défaut sur les nouveaux scaffolds quand leurs agents sont sélectionnés, avec opt-out Codex explicite et fallback git/CI universel.
- Validation : cohérence croisée avec `workflow/codex-hooks-parity`, quality gate et smoke complet PASS.
- Next : aucune action immédiate.

## 2026-09-08 — HANDOFF quality : Stop sous le timeout

- Intent : fermer le fail-open observé quand Stop dépasse sa borne de 20 s sur
  un grand dépôt.
- Décision : un index et un plan liés sont construits une fois, exportés vers
  freshness et réutilisés pour les orphelins ; protocole Stop inchangé.
- Validation live : 28,27 s avant, 7,96 s après ; `stdout`, `stderr`, rc0 et
  `decision:block` identiques.
- Risque restant : croissance au-delà du corpus mesuré ; fallback git/CI conservé.

## 2026-10-17 — Réouverture : écritures automatiques visibles

- Constat : une entrée « auto » a été ajoutée au journal d'une fiche pendant une session sans que personne ne la voie ; le développeur n'a aucune trace de ce que la fin de tour écrit.
- Changement : marqueur posé avant l'archivage, puis liste des fichiers du dossier des fiches plus récents que lui, affichée dans un `systemMessage` (fusionné avec l'avertissement du gate s'il existe). Miroir du modèle identique.
- Test dédié de cinq cas ; Codex n'archive pas en fin de tour (son crochet Stop ne lance que le gate), rien ne change pour lui.
- Revue croisée 7371183e (bloquée, preuve restée hors dépôt faute de dossier `review/`) traitée : recherche de réutilisation consignée en Décisions ; dossier des fiches lu dans `_lib.sh` (le modèle rend `docs_root`) ; préfixe du dépôt retiré par expansion shell. Test porté à sept cas (dossier `docs`, chemin contenant `#` et `[`).
- Revue b2df049f (go avec réserves, constat majeur) traitée : la détection par horodatage pouvait manquer une écriture faite dans la même unité de temps ou échouer silencieusement sans marqueur ; remplacée par une comparaison d'empreintes `cksum` avant/après (environ 30 ms par empreinte sur 224 fichiers). Test porté à huit cas, dont un changement de phase par fichier temporaire puis `mv`, sans aucune attente.
- Revue d3b81c7a (bloquée) : message reformulé en « fichiers de fiches modifiés pendant l'archivage », sans attribution certaine ; un manifeste écrit par chaque traitement d'archivage serait plus exact mais toucherait trois scripts d'autres fiches, écarté pour ce lot. Constat « preuve du delta courant absente » écarté (circulaire). Espaces terminaux des preuves retirés.
- Revue bf636430 : go avec réserves. Résidu noté, non traité dans ce lot : sans `jq`, le message n'est pas émis ; `jq` est un prérequis d'installation d'AI Context et l'archivage lui-même en dépend.
- Lot des résidus de revue : repli sans `jq` (message JSON construit à la main), test avec un dossier d'outils sans `jq`.

## 2026-10-28 — garde-fou du modèle des sous-agents (surface traversée)

- `.claude/settings.json` et son modèle : nouvelle entrée `PreToolUse(Agent)` ; le hook `Stop` et son ordre ne changent pas. Référence : [workflow/agent-model-guard](../workflow/agent-model-guard.md) ; cette fiche n'évolue pas.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/stop-sequence.sh`, `template/.ai/scripts/stop-sequence.sh.jinja`, `tests/unit/test-stop-turn-doc-gate.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-20 — traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC

- `template/.claude/settings.json.jinja` : entrée `PreToolUse` TFVC ajoutée ; contrôle de fin de tour inchangé (lot suivant).

## 2026-12-25 19:20 — review / tests rapides de fin de tour

- `stop-doc-gate.sh` lance `quality.fast_test_cmd` quand elle est posée ; `stop-sequence.sh` conserve le message du gate à côté de la liste des écritures ; délai du hook `Stop` porté de 20 à 120 s (Claude et Codex).
- Décision : contrôle dans le gate existant plutôt qu'un nouveau script — Claude et Codex l'appellent déjà — à déplacer si le script grossit encore.
- next : essayer en conditions réelles dans TradToHell après publication (`quality.fast_test_cmd: "python -m pytest -q"`).
- Relecture du lot par un second agent (Claude, même famille de modèle ; Codex n'est pas disponible dans cet environnement, donc pas de preuve de relecture croisée déposée) : « go avec réserves », cinq constats. Tous corrigés et testés : refus de commit à tort sur des commandes voisines, rouge jamais rejoué, processus de test survivants, second blocage quand le test écrit un fichier, fausse alerte de hooks inactifs dans une copie de travail liée.

## 2026-12-26 — réglages Claude par module

- `settings.json` ne pose le style de réponse et le garde-fou du modèle des sous-agents qu'avec le module `contrats`. Les hooks de fin de tour restent dans le noyau (`core/noyau-et-modules`).

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- tests adaptés à Git Bash, mêmes vérifications ailleurs : `test-stop-sequence-visible-writes.sh`, `test-stop-turn-doc-gate.sh`.

## 2026-12-27 — essai réel signalé en fin de tour

- `essai.sh` écrit et essayé sur le projet du banc ; `test-essai-reel.sh` et `test-stop-turn-doc-gate.sh` passent. Reste : vrai Codex, Windows, TFVC, puis rejouer les essais du banc.

- 2026-12-28 : un test lisait un tube avec `grep -q` sous `pipefail` : sur une machine chargée, il échouait alors que le motif était présent. Lecture jusqu'au bout.
