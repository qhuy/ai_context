---
delta: sha256:734ceeca8dc3a048455c8b7362a1439537b56f23bbc7fb1d392b56df5bb632e3
base:
head:
reviewer: codex
verdict: blocked
source: adverse-review
level: risky
mode: staged
crossed: yes
model: gpt-5.6-sol
effort: high
duration_s: 189
---
**Verdict : blocked.** Le risque principal est que l’empreinte ajoutée ne garantit pas que l’index et son témoin proviennent du même scan.

Reviewer effectif : Codex, reviewer délégué en lecture seule.

## Métier

### 1. L’empreinte accepte encore certains index obsolètes

- **Sévérité :** blocker
- **Preuve :** `.ai/scripts/_lib.sh:423-427` calcule l’empreinte uniquement sur le manifeste des chemins. `.ai/scripts/build-feature-index.sh:787-804` recopie cette valeur dans l’index. Deux scans ayant les mêmes chemins, mais des métadonnées différentes, produisent donc la même empreinte. Le test ajouté ne couvre qu’un ajout de chemin (`tests/unit/test-feature-index-freshness.sh:116-123`).
- **Impact :** restaurer un ancien index après une modification de `touches`, `status`, `keywords` ou `external_refs`, sans ajout ni suppression de fiche, peut laisser cet index déclaré frais. Les recherches, rattachements et contrôles de couverture peuvent alors exploiter silencieusement des données obsolètes, contrairement au contrat de `.docs/features/core/feature-index-cache.md:141-142`.
- **Correction attendue :** lier l’index et le témoin par un identifiant propre au scan ou par une empreinte couvrant la photographie complète utilisée pour construire l’index, pas seulement la liste des chemins.
- **Validation :** ajouter une régression qui construit un index, modifie le frontmatter d’une fiche sans changer son chemin, reconstruit, restaure l’ancien index derrière le nouveau témoin, puis vérifie qu’une recherche force la reconstruction et observe les nouvelles métadonnées.

## Standards

### 2. Le nouveau helper partagé n’a pas de recherche de réutilisation documentée

- **Sévérité :** blocker
- **Preuve :** le delta crée le helper générique `feature_index_paths_digest` dans la bibliothèque partagée (`.ai/scripts/_lib.sh:423-427`). La règle exige de documenter les recherches, candidats et choix de réutilisation ou création (`.ai/rules/utility-reuse.md:14-24`) et qualifie leur absence de non-go (`.ai/rules/utility-reuse.md:101-105`). La section Décisions de la fiche ne contient que des recherches antérieures portant sur d’autres mécanismes (`.docs/features/core/feature-index-cache.md:119-125` et `:150-151`).
- **Impact :** la revue ne peut pas établir que cette mécanique ne duplique pas une capacité existante ni que son découpage est le bon.
- **Correction attendue :** effectuer la recherche prescrite et consigner dans la fiche les requêtes, candidats examinés, choix retenu et justification.
- **Validation :** relire la trace ajoutée, puis exécuter `bash .ai/scripts/check-features.sh --no-write`.

### 3. La fiche décrit encore l’ancienne enveloppe JSON

- **Sévérité :** minor
- **Preuve :** `.docs/features/core/feature-index-cache.md:61` décrit toujours l’enveloppe sans `paths_digest`, tandis que le contrat de la même fiche l’inclut à la ligne 156.
- **Impact :** la documentation publique donne deux formes incompatibles du même format.
- **Correction attendue :** ajouter `paths_digest` à l’enveloppe décrite dans le périmètre.
- **Validation :** vérifier que toutes les descriptions de l’enveloppe correspondent au snapshot de `tests/unit/test-build-feature-index-contract.sh`.

## Checks

- `git diff --cached --check` est vert.
- La syntaxe Bash du contenu staged des scripts et tests shell modifiés est valide.
- `review-delta.sh` et `check-dogfood-drift.sh` n’ont pas pu créer leurs répertoires temporaires dans le bac à sable en lecture seule. Les tests unitaires n’ont donc pas été exécutés.
- `git status --short` est inchangé après la revue. État : **Lecture terminée**.

Sources : fiches `core/feature-index-cache`, `core/aic-review-adverse-ai` et `workflow/knowledge-rule-copy-campaign` ; code et tests staged cités ci-dessus ; commandes `git diff --cached --check`, lectures Git ciblées, `bash -n`, `git status --short`.

VERDICT: blocked