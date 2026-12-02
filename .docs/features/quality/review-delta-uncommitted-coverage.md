---
id: review-delta-uncommitted-coverage
scope: quality
title: Couvrir le delta uncommitted dans review-delta.sh
status: done
depends_on: []
touches:
  - .ai/scripts/review-delta.sh
  - template/.ai/scripts/review-delta.sh.jinja
  - tests/unit/test-review-delta-uncommitted.sh
touches_shared:
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - .ai/scripts/aic.sh
  - tests/smoke-test.sh
product: {}
keywords:
  - faux feu vert avant un commit en préparation
  - fichiers staged et untracked invisibles avant ce correctif
  - source de vérité git status --porcelain=v1 -z
  - --committed-only restaure l'ancien comportement byte-identique
  - working tree et index ignorés avant la correction
  - renommage a -> b.txt normalisé vers le chemin nouveau
  - libellé Delta local changes ajouté en suffixe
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
  step: "delta local changes livré : review-delta couvre committed + local changes avec 8 cas tests validés"
  blockers: []
  resume_hint: "aucune action immédiate ; surveiller les consommateurs si un autre VCS ajoute un format de pending changes différent"
  updated: 2026-07-03
type: feature
---

# Couvrir le delta uncommitted dans review-delta.sh

## Résumé

`review-delta.sh` compare aujourd'hui `HEAD~1..HEAD` et ignore le working tree. Sur un commit en préparation, le script peut produire un faux feu vert si le delta réel vit en uncommitted/staged. Cette fiche cadre la correction du script et de la procédure `aic-review` qui s'en sert.

## Objectif

Garantir que toute review pre-commit voit le vrai delta — incluant working tree et index — avant de produire un verdict ou des features impactées. Sécuriser ainsi les commits humainement validés via `aic.sh review`.

## Périmètre

### Inclus

- Reformuler `review-delta.sh` pour couvrir `HEAD..working tree` ou produire les deux deltas (committed + uncommitted) avec sortie distincte.
- Garantir que `aic.sh review` consomme un signal complet.
- Couvrir le cas par un test (smoke-test ou unit-test dédié) qui vérifie que le script détecte les fichiers uncommitted.
- Documenter le comportement attendu dans le workflow consommateur (probablement `.ai/workflows/quality-gate.md`).

### Hors périmètre

- Ranking des features injectées (couvert par `quality/features-for-path-ranking-and-matcher-correctness`).
- Mesure post-hoc de pertinence (`quality/context-relevance-tracker`).
- Filtre auto-progression (`workflow/auto-progress-file-filter`).
- Idempotence du Stop hook (`workflow/stop-hook-idempotence`).

### Granularité / nommage

Cette fiche couvre l'outil de review pre-commit ; pas la pertinence d'injection ni le tracking post-hoc.

## Invariants

- `aic.sh review` ne doit jamais bénir un commit dont le delta réel n'a pas été analysé.
- Le script doit rester agent-agnostic (Bash, pas de dépendance hookée Claude).
- La sortie doit identifier clairement la frontière committed/local changes pour que l'agent et l'humain comprennent ce qui a été couvert.

## Décisions

Tranchées post cross-check Codex 2026-05-07 :

- **Approche A confirmée** : étendre `review-delta.sh` pour couvrir committed + uncommitted par défaut. Flag `--committed-only` préserve l'ancien comportement. Approche B (script séparé) rejetée : un seul outil cohérent, blast radius limité.
- **Compat parsabilité stricte** : la portion committed conserve **exactement** son format original (titres `### Fichiers`, `### Features directes`, etc.). La nouvelle section `### Delta uncommitted` est ajoutée **après** `### Checks recommandés` (suffixe). Avec `--committed-only`, le rapport est byte-identique à l'ancien (modulo ligne metadata d'introduction). Un consommateur qui parsait l'ancien format continue de fonctionner.
- **Source de vérité uncommitted** = `git status --porcelain=v1 -z --untracked-files=all`. Format -z (NUL-terminé) robuste sur paths quotés (espaces, caractères spéciaux, fichiers nommés `a -> b.txt`). Pas `git diff HEAD` qui rate les untracked, ni `--short` non-zéro qui casse sur paths tricky.
- **Libellé section committed** : « Delta committed reference » (pas « Delta committed (HEAD~1..HEAD) »). Ne pas figer la base de comparaison comme contrat.
- **Features impactées** : garder `features_matching_path` direct (déjà utilisé par `review-delta.sh`). **Ne pas migrer** vers `features-for-path.sh` — évite mélange avec Phase 2 #2. Mode best-effort (`2>/dev/null || true` neutralise les erreurs). **Pas de warning émis** par le matcher tant que Phase 2 #2 n'est pas livrée — la fiche ne le promet pas dans #1.
- **Tests** : unit-test dédié `tests/unit/test-review-delta-uncommitted.sh`, 5 cas. Pas de gonflement de `smoke-test.sh`.
- **Évolution provider VCS 2026-07-03** : la section suffixe s'appelle désormais « Delta local changes » et la source passe par le provider VCS. En backend Git, elle reste alimentée par `collect_uncommitted_paths` et `git status --porcelain=v1 -z --untracked-files=all`.

## Comportement attendu

`bash .ai/scripts/review-delta.sh` sans argument doit :

1. Lister le delta committed via la logique existante (préserver le contrat actuel).
2. Lister les changements locaux via le provider VCS ; en Git, `collect_uncommitted_paths` s'appuie sur `git status --porcelain=v1 -z --untracked-files=all` (NUL-terminé, robuste sur paths quotés/espaces/`a -> b.txt`), normalise les paths (deletions visibles ; pour renames/copies, retourne le path nouveau).
3. Croiser chaque liste avec les features via `features_matching_path` ([_lib.sh:130](.ai/scripts/_lib.sh:130)) en mode best-effort. Aucun fail hard sur matcher dans ce scope.
4. Sortir un rapport markdown avec deux sections explicites : « Delta committed reference » (logique existante préservée) et « Delta local changes (...) » (nouvelle).
5. Avec `--committed-only`, n'afficher que la première section (compat ascendante stricte).
6. Code retour 0 si le script s'exécute sans erreur catastrophique (jq absent, repo non-git). Pattern matcher cassé → warning stderr, pas d'échec.

## Contrats

- Sortie markdown stable consommable par `aic.sh review` et lisible humainement.
- **Compat ascendante stricte** : la portion « committed reference » conserve le format actuel. La section local changes s'ajoute en suffixe. Un consommateur qui parsait l'ancienne sortie continue de fonctionner.
- Flag `--committed-only` restaure l'ancien comportement strict (uniquement committed).
- Code retour 0 sur exécution normale (présence ou absence de delta n'est pas un échec). Code retour ≠ 0 uniquement sur erreur catastrophique (jq absent, repo non-git, index manquant).
- Variables d'environnement : `AI_CONTEXT_REVIEW_DELTA_BASE` pour override la base de comparaison committed (utile en CI). Pas d'env var pour local changes : la source vient du provider VCS.

## Validation

Test unit-test dédié `tests/unit/test-review-delta-uncommitted.sh` couvrant 5 cas minimum :

1. Fichier tracked modifié non commité → visible dans section uncommitted.
2. Fichier staged (index) → visible dans section uncommitted.
3. Fichier untracked → visible dans section uncommitted.
4. Fichier supprimé (deletion) → visible avec son chemin.
5. Flag `--committed-only` → section uncommitted absente, format committed inchangé.

Plus :
- `bash tests/smoke-test.sh` PASS après intégration (smoke peut invoquer le test unit s'il suit le pattern local, sinon test unit autonome).
- Validation manuelle Git : `bash .ai/scripts/aic.sh review` produit un rapport dont la liste local changes matche `git status --porcelain=v1 -z --untracked-files=all` (au path près, normalisation des renames acceptée).
- Clôture 2026-07-03 : `bash tests/unit/test-review-delta-uncommitted.sh` PASS (8 cas).

## Risques

- Modifier le contrat de `review-delta.sh` peut casser des consommateurs si `aic.sh review` ou un autre script attend l'ancien format. **Atténué** : compat ascendante stricte (section uncommitted ajoutée en suffixe, format committed inchangé) + flag `--committed-only` pour restaurer l'ancien comportement.
- Le bug bash 3.2 sur le matcher `features_matching_path` (couvert par `quality/features-for-path-ranking-and-matcher-correctness`) peut polluer la portion « features impactées » du rapport. **Atténué** : mode best-effort, warning stderr sans bloquer. Décision : ne pas migrer vers `features-for-path.sh` dans ce scope pour éviter de mélanger avec Phase 2 #2.
- `git status --porcelain=v1 -z --untracked-files=all` peut être lent sur très gros repo. **Atténué** : pas un risque pour ce repo (taille modeste). À surveiller si extension multi-repo.

## Cross-refs

- `quality/features-for-path-ranking-and-matcher-correctness` : matcher correct nécessaire pour que la portion « features impactées » du rapport soit fiable.
- `workflow/intentional-skills` : l'ordre Phase 2 a été décidé dans cette fiche après cross-check Claude/Codex (egress > injection sur faux feu vert).

## Historique / décisions

- 2026-05-06 : création en draft suite au cross-check Claude/Codex (4 rounds) sur `workflow/intentional-skills`. Bug confirmé en local (`bash .ai/scripts/review-delta.sh` sort 1 fichier `HEAD~1..HEAD` alors que `git status --short` montre 30+ uncommitted). Ordre Phase 2 fixé : cette fiche en #1, avant `quality/features-for-path-ranking-and-matcher-correctness` (#2).
- 2026-05-07 : cross-check Codex pre-implémentation. 4 corrections actées : (1) Approche A confirmée + compat parsabilité stricte ; (2) source de vérité uncommitted = `git status --porcelain=v1 -z --untracked-files=all` (durci post-review au commit `ce3a558`), pas `git diff HEAD` qui rate les untracked ; (3) libellé section « Delta committed reference », ne pas figer `HEAD~1..HEAD` comme contrat ; (4) garder `features_matching_path` direct, ne pas migrer vers `features-for-path.sh` (évite mélange avec Phase 2 #2). Tests : unit-test dédié `tests/unit/test-review-delta-uncommitted.sh`, 5 cas. Phase bumpée spec → implement.
- 2026-05-07 : **implémentation livrée**. `collect_uncommitted_paths` extrait dans `_lib.sh` (réutilisable, testable). `review-delta.sh` étendu : flag `--committed-only`, section « Delta committed reference » + nouvelle section « Delta uncommitted (working tree + index + untracked) », sous-titres `####` pour la portion committed afin de structurer sans casser le format. Parité template appliquée (`_lib.sh.jinja` + `review-delta.sh.jinja`). Test unit `tests/unit/test-review-delta-uncommitted.sh` couvre 6 cas (les 5 demandés + rename). Validation : check-shims, check-features, check-dogfood-drift, smoke-test, test-unit PASS. Phase bumpée implement → review.
- 2026-07-03 : DONE documentaire. Le contrat est généralisé via provider VCS sous le libellé « Delta local changes » ; le backend Git conserve la robustesse `porcelain=v1 -z`. Test ciblé PASS (8 cas).
- 2026-10-17 (lot Q0, porteur `quality/review-evidence-gate`) : tests de cette fiche rendus sûrs — arrêt immédiat si le dossier temporaire ne peut pas être créé, aucune écriture dans le dossier courant ; comportement testé inchangé.
- 2026-12-02 : **correction du test, cas 6 et 7**. `printf … | grep -q` sous `pipefail` échouait (code 141, SIGPIPE) quand le rapport de `review-delta.sh --committed-only` était volumineux (134 Ko après la fusion des socles techniques, PR #66) : le cas 7 rendait faux alors que le titre était présent. Les recherches lisent désormais la sortie par `grep … <<< "$output"`, sans tuyau ; aucune assertion retirée. Comportement de `review-delta.sh` inchangé.
