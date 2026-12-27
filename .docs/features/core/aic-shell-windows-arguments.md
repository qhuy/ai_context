---
id: aic-shell-windows-arguments
scope: core
title: Transmettre des textes intacts à jq et git sous Windows (capacité aic-shell)
status: active
type: contract
capabilities:
  - aic-shell/windows-native-arguments
description: "Sous Git Bash, le shell réécrit les arguments qui ressemblent à un chemin avant de les donner à un programme Windows. `_lib.sh` protège les textes donnés à jq et à git, retire les retours chariot de jq et calcule une empreinte sans `shasum`."
depends_on: []
touches:
  - .ai/scripts/_lib.sh
touches_shared:
  - template/.ai/scripts/_lib.sh.jinja
  - .ai/scripts/knowledge.sh
  - .ai/scripts/check-agent-config.sh
  - .ai/scripts/context-relevance-log.sh
  - .ai/scripts/context-relevance-report.sh
  - .ai/scripts/tfvc-checkin-guard.sh
  - .ai/scripts/adverse-review.sh
  - .ai/scripts/dev-batch.sh
  - .ai/scripts/aic-fleet-status.sh
  - .gitattributes
  - tests/lib/windows.sh
  - tests/unit/test-windows-arguments.sh
product: {}
keywords:
  - Windows Git Bash
  - chemin réécrit par MSYS
  - MSYS2_ARG_CONV_EXCL
  - jq retour chariot CRLF
  - shasum introuvable
  - fiche absente dans origin/main sous Windows
external_refs:
  knowledge_none: "outillage du dépôt, aucune règle métier"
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
  phase: review
  step: "scripts et tests corrigés ; contrôle Windows de GitHub à relire avant livraison"
  blockers: []
  resume_hint: "essai chez un consommateur avec un vrai client TFVC sous Windows, jamais fait ici"
  updated: 2026-12-27
---

# Transmettre des textes intacts à jq et git sous Windows (capacité aic-shell)

## Résumé

`jq`, `git` et `yq` sont, sous Git Bash, des programmes Windows. Le shell réécrit tout argument qui ressemble à un chemin POSIX, et `jq` termine ses lignes par un retour chariot. Les scripts lisaient alors une autre valeur que celle qu'ils avaient donnée, le plus souvent sans message d'erreur.

## Objectif

Les scripts rendent le même résultat sous Git Bash que sous Linux et macOS, sans écriture particulière dans chaque script.

## Périmètre

### Inclus

- `_lib.sh` : fonctions `jq` et `git` posées seulement quand `OSTYPE` vaut `msys*` ou `cygwin*`, et `_stdin_sha256`.
- Scripts qui ne chargent pas `_lib.sh` et lisent `jq` : enveloppe locale `jq -b`.
- `.gitattributes` : fins de ligne LF dans tout clone de ce dépôt.

### Hors périmètre

- `yq` : pas d'enveloppe. `dev-batch.sh`, seul à lui passer des chemins par l'environnement, protège ces variables lui-même.
- Le nombre de programmes lancés sous Git Bash : `core/hooks-sans-sous-processus`.

## Invariants

- Hors Windows, `jq` et `git` ne sont jamais enveloppés.
- Un fichier (`/tmp/x`) garde sa conversion ; un texte (`--arg`, filtre, `révision:chemin`, message) n'est jamais réécrit.
- Un outil manquant garde le diagnostic de `require_cmd`.

## Décisions

- 2026-12-27, **étendre** (trace `.ai/rules/utility-reuse.md`) : recherches « windows git bash », « msys », « retour chariot » dans les fiches et dans `.ai/scripts`. Candidat trouvé, l'enveloppe `jq -b` déjà présente dans `_lib.sh` : elle est étendue. Pour l'empreinte, `_file_sha256` ne lit pas l'entrée standard : `_stdin_sha256` est créée à côté, avec les mêmes replis.
- `MSYS2_ARG_CONV_EXCL='*'` pour tout appel est écarté : les vrais chemins de fichiers ne seraient plus convertis et `jq` ne les ouvrirait plus.
- Les index sont donnés à `jq` par l'entrée standard, et non par `<(…)`, qu'un programme Windows ne peut pas ouvrir.

## Comportement attendu

`git show origin/main:.docs/x.md` lit la fiche au lieu de la croire absente, et `--arg p /c/depot/` donne `/c/depot/` à `jq`.

## Contrats

- Point d'entrée : charger `_lib.sh`, puis appeler `jq` et `git` normalement.
- Ne jamais donner `<(…)` en fichier à `jq` ; le test de garde le refuse.
- `_stdin_sha256` écrit l'empreinte seule et rend 1 si aucun outil n'est disponible.

## Validation

- `tests/unit/test-windows-arguments.sh` : simulation sur toute plateforme, vrais programmes sous Windows, garde sur `<(…)`.
- Contrôle `smoke-test (windows-latest)` de GitHub, lançable seul (`os`, `tests`) depuis le workflow `template-smoke-test`.

## Risques

- Aucun essai avec un vrai client TFVC sous Windows : les tests emploient un faux `tf`.
- `MSYS2_ARG_CONV_EXCL` compare des débuts d'arguments : un fichier commençant comme un texte protégé est converti par `cygpath`, au prix d'un programme lancé.

## Cross-refs

`core/hooks-sans-sous-processus`, `quality/ci-guard`, `quality/ci-windows-yq-install`, `workflow/knowledge-publish-search-link`.

## Historique / décisions

- 2026-12-27 : création.
