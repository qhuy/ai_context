---
id: aic-shell-detached-index-refresh
scope: core
title: Reconstruire l'index des fiches hors d'un hook à délai court (capacité aic-shell)
status: done
type: contract
capabilities:
  - aic-shell/detached-background-refresh
description: "Capacité shell canonique pour lancer une tâche détachée de la session d'un hook (survit à son arrêt) et pour rafraîchir l'index des fiches sans jamais dépasser le délai du hook : reconstruction détachée, marqueur par dépôt, attente bornée."
depends_on: []
touches:
  - .ai/scripts/_lib.sh
touches_shared:
  - template/.ai/scripts/_lib.sh.jinja
  - tests/unit/test-hook-index-bounded-refresh.sh
product: {}
keywords:
  - hook qui dépasse son délai
  - reconstruction de l'index en arrière-plan
  - lancer un processus détaché d'un hook
  - plusieurs sessions parallèles reconstruisent l'index
  - index absent premier lancement hook
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
progress:
  phase: done
  step: "capacité déclarée (_detach_background, feature_index_refresh_bounded), consommée par features-for-path.sh et pre-turn-reminder.sh ; test dédié"
  blockers: []
  resume_hint: "aucune action immédiate ; mesurer chez les consommateurs le nombre de délais dépassés après mise à jour du modèle"
  updated: 2026-11-01
---

# Reconstruire l'index des fiches hors d'un hook à délai court (capacité aic-shell)

## Résumé

`_detach_background <commande…>` lance une commande dans sa propre session (elle survit à l'arrêt du groupe de processus du hook) et `feature_index_refresh_bounded` rafraîchit l'index des fiches sans jamais attendre au-delà d'environ une seconde. Les deux vivent dans `.ai/scripts/_lib.sh`.

## Objectif

Un hook court (3 à 5 s) ne doit jamais reconstruire l'index en synchrone : sur un mesh de plusieurs centaines de fiches la reconstruction dure plus que le délai, le hook est tué avant publication, et le suivant recommence.

## Périmètre

### Inclus

- `_detach_background` (repli `setsid`, puis `perl`, sinon retour 1 sans rien lancer).
- `feature_index_refresh_bounded` : reconstruction détachée, marqueur `mkdir` par dépôt, attente bornée par `AI_CONTEXT_INDEX_WAIT_DS`.
- Consommateurs : `features-for-path.sh` (mode hook), `pre-turn-reminder.sh`.

### Hors périmètre

- Les contrôles qui exigent un index exact (`check-feature-freshness.sh`, `stop-doc-gate.sh`, `check-commit-features.sh`) : ils réutilisent un cache frais ou en reconstruisent un temporaire, sans passer par cette capacité.

## Invariants

- Aucune reconstruction synchrone dans un hook court. Index périmé : ancien index servi ; index absent : état explicite « en cours de construction ».
- Un seul constructeur par dépôt à la fois (marqueur `mkdir` repris après 2 minutes s'il est orphelin).
- `AI_CONTEXT_INDEX_WAIT_DS` : entier positif, défaut 10, plafond 10 (1 s) ; toute autre valeur revient au défaut.
- Sans `setsid` ni `perl`, rien n'est lancé (`nohup` n'isole pas du groupe de processus) et l'ancien index reste en service.

## Comportement attendu

Voir `core/feature-index-cache` (§ Contrats) pour le contrat d'index ; ici : le hook rend la main en moins de 3 s même quand la reconstruction en prend 6, et la reconstruction détachée publie seule.

## Contrats

- Fournisseur unique de la capacité `aic-shell/detached-background-refresh` ; racine `aic-shell` = `.ai/scripts`.
- Consommateurs reliés par `depends_on` : `workflow/pre-turn-reminder`, `core/session-injection-dedup` (`features-for-path.sh`).

## Décisions

- 2026-11-01 — **créer** (trace `.ai/rules/utility-reuse.md`) : voir `core/feature-index-cache` § Décisions pour les requêtes et candidats (`with_index_lock` ne détache rien ni ne borne l'attente).

## Validation

- `tests/unit/test-hook-index-bounded-refresh.sh` : index frais, périmé (build lent), absent, valeurs invalides de `AI_CONTEXT_INDEX_WAIT_DS`, groupe du hook tué, contrôles lecture seule.
- `bash .ai/scripts/check-features.sh --no-write` (inclut `check-utility-capabilities.sh`).

## Risques

- Environnement sans `setsid` ni `perl` : pas de reconstruction automatique depuis les hooks ; `features-search.sh` ou un build manuel reste possible.

## Cross-refs

`core/feature-index-cache`, `workflow/pre-turn-reminder`, `.ai/rules/utility-reuse.md`.

## Historique / décisions

- 2026-11-01 : création comme fiche `type: contract` à la demande de la revue adverse Codex (capacité technique distribuée sans fournisseur déclaré).
- 2026-11-01 : `feature_index_is_usable` ajouté (index JSON valide mais hors schéma jamais servi ni jugé frais), suite à la relecture ciblée.
