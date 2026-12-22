# Worklog — quality/agent-config-validation

## 2026-10-06 — fraîcheur du workflow de gate

- Le workflow de gate décrit la preuve risquée non croisée quand un seul fournisseur répond ; la validation des configurations d'agent reste inchangée.

## 2026-05-12 — création
- Feature créée via `.ai/workflows/document-feature.md`.
- Scope : quality.
- Intent initial : ajouter un check non destructif des configurations agent.
- HANDOFF reçu : `workflow -> quality`, validé dans le plan utilisateur.

## 2026-05-12 10:22 — implémentation
- Intent : ajout du check non destructif des configs agents et de son test unitaire.
- Fichiers/surfaces : `.ai/scripts/check-agent-config.sh`, `tests/unit/test-check-agent-config.sh`, quality gate, doctor, CI.
- Décision : absence de config agent = OK ; config présente = scripts référencés existants et timeouts Claude valides.
- Validation : tests ciblés et quality checks à lancer en fin de chantier.
- Next : corriger tout retour shellcheck/test.

## 2026-05-12 10:23 — HANDOFF → core

### What delivered
- Script quality et branchements runtime ajoutés.
- Besoin de miroir template identifié pour éviter `check-dogfood-drift`.

### What next needs
- Propager `check-agent-config.sh`, quality gate, doctor, README_AI_CONTEXT et CI dans `template/`.
- Vérifier le rendu Copier via dogfood drift.

### Blockers
- aucun

### Status
DONE
Source session : automation veille-techno

## 2026-05-12 10:35 — validation
- Validation : `check-agent-config` PASS, `tests/unit/test-check-agent-config.sh` PASS, `doctor.sh` PASS, `check-feature-docs --strict quality/agent-config-validation` PASS, `check-dogfood-drift` PASS, `tests/smoke-test.sh` PASS.
- Note : `shellcheck` non lancé car binaire absent localement.
- Décision : feature en `review`, aucun blocker.

## 2026-05-12 10:36 — smoke
- Intent : intégrer `tests/unit/test-check-agent-config.sh` dans le smoke-test pour éviter que le check agent-config reste hors parcours end-to-end.
- Fichiers/surfaces : `tests/smoke-test.sh`.
- Décision : `tests/smoke-test.sh` reste en `touches_shared` pour cette feature ; la couverture directe du script de smoke reste portée par `quality/smoke-test`.
- Validation : `tests/smoke-test.sh` PASS.

## 2026-06-01 — couvert par la boucle tests unitaires CI (audit U2)

- `ai-context-check.yml` passe à une boucle `for t in tests/unit/*.sh` : `test-check-agent-config.sh` (possédé par cette feature) reste exécuté en CI, sans étape dédiée à maintenir. Aucun changement de `check-agent-config.sh`.
- Validation : `test-check-agent-config.sh` couvert par la boucle ; YAML valide.

## 2026-06-01 12:33 — auto
- Fichiers modifiés :
  - .github/workflows/ai-context-check.yml

## 2026-06-26 11:43 — auto
- Fichiers modifiés :
  - .ai/workflows/quality-gate.md

## 2026-06-26 — couverture incidente (quality/touches-breadth-guard)
- `.ai/workflows/quality-gate.md` (+ jinja) touché (ajout du check check-touches-breadth en Phase 1), couvert par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-28 20:34 — auto
- Fichiers modifiés :
  - .ai/workflows/quality-gate.md

## 2026-07-03 — couverture incidente (A6 ci-guard)
- `.github/workflows/ai-context-check.yml` (+ template jinja) touché pour élargir `shellcheck -S error` aux hooks exécutables et aux tests shell. Aucun changement du contrat `check-agent-config` propre ; l'étape CI qui lance `check-agent-config.sh` reste inchangée.
- Validation portée par `quality/ci-guard` : shellcheck élargi PASS, YAML OK, `check-dogfood-drift` PASS, `tests/smoke-test.sh` PASS.

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : `doctor.sh` diagnostique désormais le provider VCS. Aucun changement du contrat `check-agent-config`.
- Validation portée par `core/vcs-provider-abstraction`.

## 2026-07-03 — done
- Intent : clôturer `quality/agent-config-validation` et lever l'ancien gap shellcheck local.
- Fichiers/surfaces : `.docs/features/quality/agent-config-validation.md`, `.docs/features/quality/agent-config-validation.worklog.md`.
- Décision : statut `done` ; le check non destructif reste limité aux configs présentes et n'installe aucun hook.
- Validation : `bash .ai/scripts/check-agent-config.sh` PASS ; `bash tests/unit/test-check-agent-config.sh` PASS ; `bash .ai/scripts/doctor.sh` PASS ; `shellcheck -S error .ai/scripts/check-agent-config.sh tests/unit/test-check-agent-config.sh` PASS.
- Next : aucune action immédiate.

## 2026-07-06 — durcissement bloc .codex (P1 hooks Codex natifs, commit ①)
- Intent : valider strictement les configs hooks Codex natives avant leur génération opt-in par le template (chantier P1 issu d'ANALYSE.md).
- Fichiers/surfaces : `.ai/scripts/check-agent-config.sh` (+ miroir `template/.ai/scripts/check-agent-config.sh.jinja`, byte-identique), `tests/unit/test-check-agent-config.sh`.
- Décision : un `.codex/*.json` portant un objet `hooks` est validé en parité avec le bloc Claude (command non vide, timeout entier positif OBLIGATOIRE — le défaut Codex 600 s est trop laxiste —, refs scripts existantes, hooks non vide) ; les autres `.codex/*` gardent la validation lenient historique (fichiers user-authored). Doc officielle Codex hooks vérifiée le 2026-07-06 (repo-level `<repo>/.codex/hooks.json` supporté, trust model).
- Validation : `bash tests/unit/test-check-agent-config.sh` PASS (4 nouveaux cas : hooks.json valide accepté, timeout manquant refusé, script absent refusé, hooks vide refusé) ; `shellcheck -S error` PASS sur les deux fichiers modifiés.
- Next : commit ② — génération opt-in `.codex/hooks.json` via copier.yml (`workflow/codex-hooks-parity`).

## 2026-07-06 — durcissement post-review (P1, finding mineur confirmé)
- Intent : fermer les faux négatifs du bloc strict hooks.json détectés en review adversariale — une config morte côté Codex passait le check (garantie fantôme).
- Fichiers/surfaces : `.ai/scripts/check-agent-config.sh` (+ miroir jinja), `tests/unit/test-check-agent-config.sh`.
- Nouvelles règles : ko si un événement mappe sur un tableau vide, si un groupe n'a aucune entrée exécutable, ou si une entrée de hook n'a pas `type:"command"` ; warn (non bloquant, API mouvante) si un nom d'événement sort de la surface Codex documentée 2026-07.
- Validation : `bash tests/unit/test-check-agent-config.sh` PASS (3 nouveaux cas ko + 1 cas warn-only) ; `shellcheck -S error` PASS ; auto-exécution sur le repo PASS.

## 2026-07-06 14:33 — auto
- Fichiers modifiés :
  - .ai/scripts/check-agent-config.sh
  - tests/unit/test-check-agent-config.sh

## 2026-07-07 — audit 2026-07-07
- Changement : les événements Codex inconnus passent de warning non bloquant à erreur, pour éviter qu'un hook mal nommé donne une garantie fantôme.
- Test : `test-check-agent-config` attend désormais l'échec sur `UserPromptSubmitted`.
- Validation prévue : `bash tests/unit/test-check-agent-config.sh`, `bash .ai/scripts/check-agent-config.sh`.

## 2026-07-07 18:51 — auto
- Fichiers modifiés :
  - template/.github/workflows/ai-context-check.yml.jinja

## 2026-07-24 — couverture incidente (pilotage P18a)
- `.github/workflows/ai-context-check.yml` : nouveau step `check-release-coherence` (source-only, non mirroré dans le template) + nouveaux path triggers. Aucun changement de la validation des configs agent.

## 2026-07-24 — couverture incidente (pilotage P7)
- `.github/workflows/ai-context-check.yml` : nouveau step `check-runtime-template-mirror` (advisory, diff PR). Aucun changement de la validation des configs agent.

## 2026-07-24 — couverture incidente (pilotage P8)
- `.ai/workflows/quality-gate.md` (+ miroir) et `.github/workflows/ai-context-check.yml` (+ miroir template) : nouveau check `check-skills-parity`. Aucun changement de la validation des configs agent.

## 2026-07-24 — couverture incidente (v1.0, retrait gemini)
- `template/.github/workflows/ai-context-check.yml.jinja` : path trigger `GEMINI.md` retiré. Aucun changement de la validation de config agent.

## 2026-07-24 — couverture incidente (v1.0, C12 manifeste de surface)
- `.github/workflows/ai-context-check.yml` : étape `test-surface-manifest` ajoutée. Aucun changement de la validation de config agent.

## 2026-08-06 — couverture incidente
- `.ai/workflows/quality-gate.md` (+ miroir template) : la ligne de rapport de `check-skills-parity` précise son périmètre (namespace `aic`/`aic-*`, skills project-owned hors contrat). Aucun changement du contrat de validation des configs agents.

## 2026-08-06 19:05 — auto
- Fichiers modifiés :
  - .ai/workflows/quality-gate.md

## 2026-08-25 — HANDOFF depuis core/vcs-provider-abstraction

- `doctor.sh` précise comment exposer un wrapper `tf` absent du `PATH` des
  hooks/CI. Aucun format ni contrôle de configuration agent n'est modifié.
- Validation portée par `core/vcs-provider-abstraction` : E2E TFVC et
  `check-agent-config` PASS.

## 2026-09-02 — couverture incidente (quality/gate-strict-perimeter)

- `.ai/workflows/quality-gate.md` (+ gabarit) : Phase 1 — `check-feature-docs.sh` et `check-feature-coverage.sh` ne portent `--strict` qu'en `adoption_mode: strict` ; Phase 3 — check ciblé `--strict <scope/id>` en première étape. `check-agent-config.sh` et sa ligne de rapport inchangés.

## 2026-09-07 — couverture incidente (workflow/agent-behavior)

- La gate et son template séparent désormais le rapport complet du message utilisateur synthétique.
- `check-agent-config.sh`, sa ligne de rapport et ses critères restent inchangés. Validation du lot suivie dans `workflow/agent-behavior`.

## 2026-09-22 — core/features-out-of-vcs (v1.7.0)

`doctor.sh` source désormais `_lib.sh` en plus de `_vcs.sh` (nécessaire à `features_vcs_tracked`). Aucun changement sur la validation de configuration agent.

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

`quality-gate.md` : la Phase 3 bis décrit le niveau de revue exigé et l'issue `insufficient` ; le tableau de preuve gagne la ligne `review-level`. Aucune référence de script cassée (`check-agent-config.sh` inchangé).

## 2026-10-04 — ai-context-check.yml : installation Windows de yq (quality/ci-windows-yq-install)

- Seule la branche Windows de l’étape « install dependencies » change : `yq_windows_amd64.exe` (v4.44.3) est téléchargé, vérifié par empreinte SHA-256 épinglée, puis ajouté au `PATH` et à `GITHUB_PATH`. Sans effet sur cette fiche : l'étape `check-agent-config` et ses entrées sont inchangées (le script valide avec `jq`, sans dépendance à `yq`). Lecteurs vérifiés au tour 4 de la discussion ai-debate 0031.

## 2026-10-05 — couverture incidente (`quality/gate-rapide`)

`.github/workflows/ai-context-check.yml` : seule l'étape « tests unitaires (suite complète) » change (lanceur parallèle `tests/run-unit-tests.sh` à la place de la boucle) ; l'étape `check-agent-config` est inchangée.

## 2026-11-23 — gate proportionnée (`quality/allegement-regles-fin-de-tache`, lot 4, surface traversée)

- `.ai/workflows/quality-gate.md` et son gabarit : nouveau paragraphe « Gate proportionnée » et deux contrôles du dépôt source en Phase 1 (`check-dogfood-drift.sh`, `check-text-hygiene.sh`, gardés par l'existence du script). `check-agent-config.sh` reste en Phase 1 et fait partie des protections « gabarits et dérive ». Expérience accordée par Huy le 2026-11-23 (« lance le lot 4 après la fusion ») : « Modification vérifiée » ne lance plus la suite complète, « Prêt à livrer » la garde. Détail, retour en arrière et protocole de mesure dans la fiche porteuse.

## 2026-11-24 — liste de la gate proportionnée réduite (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Décision de Huy du 2026-11-24 après la mesure du lot 4 (« go, on garde et on réduit la liste ») : en « Modification vérifiée », la gate ne demande plus à l'agent que les tests du périmètre touché et la décision d'impact doc ; les autres protections sont nommées avec ce qui les garantit, et `aic-ship` lance désormais `check-dogfood-drift.sh` et `check-text-hygiene.sh` dans le dépôt source. `check-agent-config.sh` passe à « Prêt à livrer » seulement ; script inchangé. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — gate : garant `aic-ship` reformulé (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

La gate (et son gabarit) dit désormais que `aic-ship` applique les mêmes Phases 1 à 3 qu'elle ; CHANGELOG du lot 4b mis à jour en conséquence. Aucun script modifié. Détail : fiche porteuse, section Lot 4b.

## 2026-11-29 — Gate : contrôle des relectures de règles métier
- Fichiers modifiés : `.ai/workflows/quality-gate.md` et son miroir, Phase 1 : `check-links --gate --copies --reviews` (lot 3 de `workflow/knowledge-reference-extraction`).

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/doctor.sh`, `template/.ai/scripts/doctor.sh.jinja`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-21 — Réouverture
- Raison : sous le Bash 3.2 de macOS (`/bin/bash` 3.2.57), une boucle `while read … done < <(commande)` qui écrit
  pendant que la commande tourne encore voit son écriture interrompue (« Interrupted system call ») dès que le tube
  de sortie est plein ; `check-agent-config.sh` s'arrête alors en code 1 et perd des lignes, même sur une
  configuration valide. Même défaut que les lots livrés `3b153383` (périmètre core) et `ceb374b0` (périmètre
  workflow), repéré dans ce script par le second.
- Périmètre : `check-agent-config.sh` et son miroir, `tests/unit/test-check-agent-config.sh`. Le test de garde
  `tests/unit/test-loop-write-no-child.sh` (périmètre core) n'est pas modifié.

## 2026-12-21 — Clôture
- Cause prouvée boucle par boucle avant correction (numéros de ligne à `ceb374b0`), dépôts jetables de 400
  entrées (1 500 pour la ligne 62), cale qui fait attendre jq ou awk après son travail, lecteur qui attend avant
  de lire. Rouge = ligne manquante ou « Interrupted system call ».

  | Boucle (ligne) | Écrit pendant la lecture | Rouge, ancien code | Rouge, code corrigé |
  |---|---|---|---|
  | 62, hooks Stop | `ko` (erreurs) | 10/10 | 0/10 |
  | 98, hooks Claude | `ok`, `ko`, `warn` (deux flux) | 10/10 sortie, 10/10 erreurs | 0/10, 0/10 |
  | 109, liste des fichiers `.codex` | rien (remplit une variable) | sans objet | inchangée |
  | 140, événements vides | `ko` (erreurs) | 10/10 | 0/10 |
  | 156, événements hors surface | `ko` (erreurs) | 10/10 | 0/10 |
  | 165, hooks Codex | `ok`, `ko`, `warn` (deux flux) | 10/10 | 0/10 |
  | 170, `.codex/*.json` sans hooks | `ok`, `ko`, `warn` par `check_command_refs` | 10/10 | 0/10 |
  | 175, `.codex` TOML ou YAML | `ok`, `ko`, `warn` par `check_command_refs` | 10/10 | 0/10 |

  Pour 165, 170 et 175, le rouge demande une attente de 3 s de la commande : à 1,5 s, 7/10, 0/10 et 3/10, car
  la boucle lance des commandes à chaque ligne et remplit le tube plus lentement. Dans chaque essai rouge, le
  script sort en code 1 (y compris sur une configuration valide, attendue en 0).
- Correction : les sept boucles qui écrivent lisent d'abord toute leur entrée dans un tableau, puis parcourent ce
  tableau ; corps des boucles inchangés. Le remède est écrit en ligne dans chaque boucle, comme dans `3b153383` et
  `ceb374b0` : une première version passait par une fonction nouvelle (`read_all_lines`), refusée par la relecture
  croisée (preuve `review/2026-12-21-boucles-bash32.md`, trace de réutilisation absente) ; décision du pilote de
  rester en ligne, trace dans la fiche, section Décisions. La boucle de la ligne 109 et les boucles nourries par
  `<<<` restent telles quelles : elles n'écrivent pas pendant qu'un processus enfant tourne.
- Sorties, erreurs et codes de retour identiques à l'octet avant et après, sous Bash 3.2.57 et 5.3.20, sur dix
  dépôts : les huit dépôts de mesure, un dépôt de cas limites (command vide, timeout nul ou textuel, tabulation,
  barre oblique inverse, TOML entre apostrophes) et la configuration de ce dépôt.
- Test : scénario sous `/bin/bash` 3.2 dans `test-check-agent-config.sh` (400 événements vides lus lentement
  sur la sortie d'erreur, 400 hooks valides lus lentement sur la sortie standard). Ancien code : rouge 10/10, les
  deux moitiés à chaque essai sur la série finale (une série précédente, poste chargé : sortie standard 9/10,
  erreurs 6/10) ; code final : vert 10/10. Le fichier de test passe d'environ 1 s à 7 s environ. Le tableau
  ci-dessus est remesuré sur le code final (remède en ligne) : 0/10 partout. Scénario annoncé « sauté » sans `/bin/bash` 3.2, perl ou jq.
- Même relecture : l'assertion « Interrupted system call » passait par `cat … | grep -q` sous `pipefail` ; un
  `grep -q` qui sort tôt pouvait rendre 141 et un faux vert. Elle lit désormais les deux fichiers directement.
  Message placé en tête d'une sortie de 1,2 Mo : l'ancienne forme ne le voit pas (10/10), la nouvelle le voit (10/10).
  Aucune autre ligne ajoutée par le lot ne fait lire un tube par un lecteur qui sort tôt.
- `tests/unit/test-loop-write-no-child.sh` reste vert sans modification ; `shellcheck` sans remarque.
