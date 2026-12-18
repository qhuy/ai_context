---
id: tubes-lecteur-sortie-precoce
scope: core
title: Tubes dont le lecteur sort tôt sous pipefail — fausses clés manquantes et tests instables
status: done
type: feature
description: "Sous `set -o pipefail`, `echo \"$x\" | grep -q …` peut échouer alors que le motif est présent : grep sort avant la fin de l'écriture et l'écrivain reçoit SIGPIPE. Correction de tous les tubes de ce genre du runtime, du modèle et des tests."
depends_on: []
touches:
  - tests/unit/test-pipefail-early-reader.sh
touches_shared:
  - .ai/scripts/check-features.sh
  - template/.ai/scripts/check-features.sh.jinja
  - .ai/scripts/dev-batch.sh
  - template/.ai/scripts/dev-batch.sh.jinja
  - tests/unit/test-surface-manifest.sh
  - tests/unit/test-reference-accuracy-migration.sh
product: {}
keywords:
  - test instable
  - suite unitaire rouge au hasard
  - clé frontmatter manquante alors qu'elle est présente
  - broken pipe
  - pipefail grep -q
  - sigpipe code 141
external_refs:
  knowledge_none: "défaut technique du moteur shell et des tests, sans règle métier"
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
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-12-18"
  updated: 2026-12-18
---

# Tubes dont le lecteur sort tôt sous pipefail

## Résumé

La suite unitaire complète échouait au hasard (un à six tests différents par
passage, tous verts seuls). La cause principale est prouvée : sous
`set -o pipefail`, une commande comme `echo "$fm" | grep -qE "^type:"` devient
fausse quand `grep` trouve le motif et s'arrête avant que `echo` ait fini
d'écrire. `echo` reçoit alors le signal de tube cassé (code 141) ou une erreur
d'écriture, et `pipefail` fait remonter cet échec. `check-features` annonçait
ainsi « clé frontmatter 'type' manquante » sur une fiche qui la contient.

## Objectif

Rendre fiables les vérifications du runtime et la suite unitaire, sans
dérogation à la publication.

## Périmètre

- Runtime (`.ai/scripts/`) et modèle (`template/.ai/scripts/*.jinja`),
  modifiés ensemble par `dogfood-update.sh --apply`.
- Tests (`tests/unit/`, `tests/smoke-test.sh`, `tests/bench/`).
- Hors périmètre : la cause de l'échec « conflict attendu, vu '' » de
  `test-reference-accuracy-migration`, non reproduite (voir Risques).

## Invariants

- Aucun `grep -q`, `grep -m` ni `head` derrière un tube simple dans le runtime
  et le modèle ; verrouillé par `tests/unit/test-pipefail-early-reader.sh`.
- Mêmes résultats qu'avant pour chaque commande corrigée : même code retour,
  même sortie.

## Décisions

- Écrivain `echo` ou `printf` d'une variable : le tube disparaît,
  `grep -q … <<<"$var"`. Le texte lu est identique (le retour à la ligne final
  ajouté par `<<<` est celui qu'ajoutaient `echo` et `printf '%s\n'`).
- Autres écrivains, ou tube à plusieurs étages : le lecteur lit toute son
  entrée. `grep -q …` devient `grep … >/dev/null`, `head -1` devient
  `sed -n 1p`, `head -n N` devient `sed -n '1,Np'` (ou `awk -v n=… 'NR<=n'`
  pour une variable), `awk '{…; exit}'` devient `awk 'NR == 1 {…}'`.
- Les `exit` placés dans le bloc `END` d'un `awk` ne sont pas concernés : toute
  l'entrée est déjà lue.
- Moratoire de `CONTRIBUTING.md` : il gèle la croissance du moteur bash et
  autorise le durcissement d'un défaut ; la correction remplace ligne pour ligne
  (aucune ligne ajoutée au runtime) et ne s'y oppose donc pas.

## Comportement attendu

`check-features` valide une fiche quelle que soit la taille de son en-tête et
la charge de la machine ; la suite unitaire ne produit plus de faux rouges de
cette famille.

## Contrats

Aucun contrat public modifié (questions Copier, routes `aic`, sorties).

## Validation

- `bash tests/unit/test-pipefail-early-reader.sh` : rouge sur `origin/main`
  (sept clés annoncées manquantes, quarante lignes signalées par la garde),
  vert après correction.
- Tests du périmètre, puis suites complètes : 146 tests sur 146 sur la branche
  seule, puis deux fois sur la branche réunie avec la PR 79 ; publié dans
  v1.32.0. Décomptes dans le journal.

## Risques

- `<<<` crée un fichier temporaire sous bash 3.2 ; bash replie sur `/tmp` si
  `TMPDIR` n'est pas inscriptible.
- Échec isolé « conflict attendu, vu '' » (`test-reference-accuracy-migration`)
  : aucun tube sur le chemin de la migration, non reproduit en 416 passes sous
  charge ; cause non prouvée. Le test affiche désormais la sortie de la
  migration en cas d'échec pour la prochaine occurrence.

## Cross-refs

- `quality/gate-rapide` : suite unitaire parallèle qui révélait le défaut.

## Historique / décisions

- 2026-12-18 : cause prouvée, correction de tous les tubes du runtime, du modèle
  et des tests, test de non-régression.
- 2026-12-18 : livré dans v1.32.0 avec la PR 79 (un tube de plus corrigé à
  l'intégration) ; clôture. L'échec isolé de `test-reference-accuracy-migration`
  reste sans cause prouvée (voir Risques).
