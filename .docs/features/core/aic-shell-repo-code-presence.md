---
id: aic-shell-repo-code-presence
scope: core
title: Dire si un dépôt contient du code (capacité aic-shell)
status: done
type: contract
capabilities:
  - aic-shell/repo-code-presence
description: "Capacité shell `repo_code_presence [racine]` : `present`, `absent` ou `unknown` selon que le dépôt versionne du code ; sert à aic-dev pour refuser l'autonomie sans suite complète sur un dépôt de code."
depends_on:
  - workflow/stop-turn-doc-gate
touches:
  - .ai/scripts/_lib.sh
touches_shared:
  - template/.ai/scripts/_lib.sh.jinja
  - .ai/scripts/check-baseline-regression.sh
  - template/.ai/scripts/check-baseline-regression.sh.jinja
  - tests/unit/test-check-baseline-regression.sh
product: {}
keywords:
  - le dépôt contient-il du code
  - dépôt documentaire ou dépôt de code
  - fichiers de code versionnés
  - non-régression exigée sur un dépôt de code
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: false
    observability: false
progress:
  phase: done
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-12-16"
  updated: 2026-12-16
---

# Dire si un dépôt contient du code (capacité aic-shell)

## Résumé

`repo_code_presence [racine]` (`.ai/scripts/_lib.sh`) écrit `present`, `absent` ou `unknown` sur stdout,
code retour 0. `aic-dev` s'en sert pour distinguer un dépôt documentaire, où une non-régression non
vérifiée reste tolérée, d'un dépôt de code, où elle interdit l'autonomie. Exposée aux procédures par le
champ `code=` de toute ligne `BASELINE: skipped` de `check-baseline-regression.sh`.

## Objectif

Une réponse déterministe, la même pour la précondition de lancement (`--plan`), `aic.sh dev` et
l'étape 4 du run, sans qu'un agent juge « à l'œil » si un dépôt contient du code.

## Périmètre

### Inclus

- La fonction et ses défauts partagés avec `path_in_coverage_scope` (`_COVERAGE_DEFAULT_ROOTS`,
  `_COVERAGE_DEFAULT_EXTENSIONS`, `_COVERAGE_DEFAULT_EXCLUDES`).
- Son exposition par `check-baseline-regression.sh` (champ `code=`).

### Hors périmètre

- La décision qui en découle (précondition 8 et cas D) : `workflow/aic-dev-skill`.
- Les providers autres que git : `unknown`.

## Invariants

- Jamais `absent` par défaut : provider non git, liste illisible, chemin ambigu (saut de ligne) ⇒
  `unknown`, que les appelants traitent comme `present`.
- Même lecture du périmètre `coverage` que `path_in_coverage_scope` (configuration projet prioritaire,
  mêmes défauts).

## Décisions

- **Critère (union)** : `present` si un fichier versionné est dans le périmètre `coverage` (racines,
  extensions, dossiers exclus), ou porte une extension de code de ce périmètre hors dossiers exclus,
  dossiers cachés de premier niveau (`.ai/`, `.claude/`, `.agents/`, `.github/`…) et racine
  documentaire. Mesuré le 2026-10-04 : le périmètre seul classait ticketing.apps sans code (code sous
  `Apps/` et `Services/`, racines par défaut `src/app/lib`) ; l'extension seule classait bob-cadrage
  avec code (scripts `.py` sous `.agents/`, `.claude/`, `.ai/project/` et `.docs/`). Union : bob-cadrage
  `absent` ; ticketing.apps, fxp.accesscontrol, ai_context, ai_debate `present`.
- **Liste en `-z`** : sans lui git échappe les chemins non ASCII (`core.quotePath`) ; awk lit tout, sans
  sortie anticipée, pour ne pas faire échouer git en SIGPIPE sous `pipefail`.
- **Recherche de réutilisation** (`.ai/rules/utility-reuse.md`) : `features-search.sh` « dépôt contient du
  code », « fichiers de code versionnés » (aucun candidat), « périmètre coverage chemin substantiel »
  (`workflow/stop-turn-doc-gate`, `quality/review-delta-uncommitted-coverage`,
  `quality/targeted-regression-coverage`), « lister fichiers suivis git » (`workflow/git-hooks`) ;
  `docs-search.sh --term path_in_coverage_scope` ; `rg "git ls-files" .ai/scripts`
  (`adverse-review.sh`, `audit-features.sh` : listes de fichiers non suivis, sans classification).
  Candidat retenu : `path_in_coverage_scope` (`workflow/stop-turn-doc-gate`). **Étendu** pour ses
  défauts (constantes partagées, valeurs identiques), **pas réutilisé tel quel** : il juge un chemin à
  la fois et relit la configuration trois fois par appel (des minutes sur les 8 360 fichiers de
  ticketing.apps), et il ne connaît que les racines configurées, ce qui manque le code de
  ticketing.apps. **Créé** : `repo_code_presence`, racine canonique `.ai/scripts` (environnement
  `aic-shell`, `.ai/project/utility-roots.json`).

## Comportement attendu

Dans un dépôt dont seuls `README.md` et `docs/guide.md` sont versionnés : `absent`. Avec
`src/app.ts` ou `Apps/Billetterie/Service.cs` : `present`. Avec seulement `.claude/skills/x/outil.py`
et `.docs/notes/mapping.py` : `absent`. Hors git : `unknown`.
`check-baseline-regression.sh` sans `quality.full_test_cmd` rend alors
`BASELINE: skipped reason=quality.full_test_cmd-absent code=<valeur>`.

## Contrats

- Entrée : racine du dépôt (défaut `.`). Sortie : une ligne `present`, `absent` ou `unknown`. Code 0.
- Lit `.ai/project/config.yml` puis `.ai/config.yml` (section `coverage`) et `AI_CONTEXT_DOCS_ROOT`.
- N'écrit rien.

## Validation

- `tests/unit/test-check-baseline-regression.sh` : dépôt documentaire, code sous `src/`, code hors des
  racines par défaut, dossier accentué, guillemet et espace, saut de ligne (`unknown`), outillage d'agent
  et racine documentaire seuls, dossiers exclus, périmètre du projet, provider non git, base introuvable.
- Mesure sur les cinq dépôts (Décisions).

## Historique / décisions

- 2026-11-17 : `_lib.sh` gagne `sanitize_state_token` (déplacée depuis `features-for-path.sh`), `session_state_dir` et `session_context_tokens` (état de session du hook de rappel) et un jeu d'options plus strict pour le reviewer `claude -p` ; aucun changement de comportement de cette fiche.
- 2026-10-04 : créée pour la révision d'`aic-dev` (`workflow/aic-dev-skill`) ; deux passes adverses
  Codex ont fait corriger la lecture des chemins (échappement non ASCII, saut de ligne).
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, correctif des hooks qui dépassent leur délai) : `_lib.sh` (+ jinja) gagne `_detach_background` et `feature_index_refresh_bounded` ; la détection de présence de code n'est pas touchée. Contrôles : `test-hook-index-bounded-refresh.sh`, mesure avant/après sur copie de bob-cadrage.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, relecture ciblée) : `_lib.sh` (+ jinja) gagne `feature_index_is_usable` (validation de l'index) ; cette capacité n'est pas touchée. Contrôles : `test-hook-index-bounded-refresh.sh`.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : `_lib.sh` gagne `docs_added_since_baseline` ; la présence de code du dépôt n'est pas touchée.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, quatrième passe) : `.ai/scripts/_lib.sh` touché pour le contrôle de déclaration des règles métier (lectures isolées, commit jugé sur l'index ou sur la baseline) ; sans changement du comportement de cette fiche.
- 2026-12-20 (traversée par `core/aic-review-adverse-ai`, mode contre-avis) : `_lib.sh` gagne `decision_proposal`, `decision_fingerprint` et `decision_review_complete`. Comportement de cette fiche inchangé.
- 2026-12-20 — surface traversée par le lot « boucles qui écrivent » (porteuse : `core/feature-index-cache`) : `_lib.sh` (fonctions de listes, aucune ne touche la présence du code). Chaque boucle concernée lit désormais toute son entrée avant d'écrire : avec Bash 3.2, une boucle nourrie par `< <(…)` qui écrit dans un tube pendant que son processus enfant se termine perdait la ligne (« Interrupted system call »). Sortie, ordre et code de retour inchangés (comparés avant et après), autant de processus qu'avant ; cette fiche n'évolue pas. Détail et preuves : historique de `core/feature-index-cache`.
