---
delta: sha256:84dc72ffff1991933fbe9cc5bc7d5bc122a8772d884f3c2644282f19b60b0ef5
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
duration_s: 158
previous_delta: sha256:734ceeca8dc3a048455c8b7362a1439537b56f23bbc7fb1d392b56df5bb632e3
---
**Verdict : blocked.** Le risque principal reste inchangé : l’empreinte ne distingue pas deux index construits avec les mêmes chemins mais des métadonnées différentes.

Reviewer effectif : Codex, en lecture seule. Niveau conservé : `risky`.

## Vérification des constats précédents

| Constat | État | Famille | Preuve |
|---|---|---|---|
| P1 — Index obsolètes acceptés | **Non levé** | **famille récurrente : liaison incomplète entre l’index et son témoin** | Le témoin ne contient que les chemins (`.ai/scripts/build-feature-index.sh:717-719`) et son empreinte est recopiée dans l’index (`:784-804`). La fiche reconnaît explicitement que des métadonnées différentes restent indétectables (`.docs/features/core/feature-index-cache.md:267`). |
| P2 — Recherche de réutilisation absente | **Levé** | **famille récurrente : traçabilité de la réutilisation des utilitaires** | La correction réutilise `_file_sha256` (`.ai/scripts/_lib.sh:334-336`, définition `:1925-1939`) et consigne les recherches, candidats et choix dans la fiche (`.docs/features/core/feature-index-cache.md:267`). |
| P3 — Ancienne enveloppe JSON documentée | **Levé** | **famille récurrente : cohérence du contrat JSON documenté** | `paths_digest` figure désormais dans le périmètre et le contrat (`.docs/features/core/feature-index-cache.md:61`, `:155-159`) ainsi que dans le snapshot de test (`tests/unit/test-build-feature-index-contract.sh:105-116`). |

## Métier

### 1. L’empreinte accepte toujours certains index obsolètes

- **Sévérité :** blocker.
- **Famille récurrente :** liaison incomplète entre l’index et son témoin.
- **Preuve :** le témoin est produit uniquement à partir des chemins canoniques (`.ai/scripts/build-feature-index.sh:717-719`). Son SHA-256 devient `paths_digest` (`:784-804`) et la fraîcheur compare seulement cette valeur (`.ai/scripts/_lib.sh:334-336`, `:417-422`). Deux scans ayant les mêmes chemins produisent donc la même empreinte malgré des changements de `status`, `touches`, `keywords` ou `external_refs`. La régression ne restaure qu’un index antérieur à l’ajout d’un chemin (`tests/unit/test-feature-index-freshness.sh:95-123`). La fiche confirme elle-même cette limite (`.docs/features/core/feature-index-cache.md:267`).
- **Impact :** après restauration d’un ancien index derrière un témoin récent, les recherches, rattachements et contrôles de couverture peuvent utiliser silencieusement des métadonnées obsolètes. Le lien annoncé entre l’index et « le même scan » n’est donc pas garanti.
- **Correction attendue :** employer un identifiant unique propre à chaque scan publié, ou une empreinte de la photographie complète ayant servi à produire `features[]`, et vérifier cette valeur entre l’index et le témoin.
- **Validation :** construire un index, modifier uniquement le frontmatter d’une fiche, reconstruire, restaurer l’ancien index derrière le nouveau témoin, puis vérifier qu’une recherche reconstruit l’index et retourne les nouvelles métadonnées.

Aucun nouveau constat bloquant distinct n’a été prouvé : le bloquant courant est le constat P1 toujours ouvert, pas une nouvelle régression à classifier.

## Vérifications

- `git diff --cached --check` est vert.
- La syntaxe Bash des scripts, fixtures et tests Shell staged est valide.
- `review-delta.sh`, `review-level.sh`, `features-for-path.sh` et `check-features.sh --no-write` n’ont pas produit de résultat exploitable, car le bac à sable interdit leurs fichiers temporaires.
- Les tests unitaires n’ont donc pas été exécutés.
- `git status --short` est inchangé après la revue. État : **Lecture terminée**.

Contexte chargé : fiche `core/feature-index-cache`, contrats de revue métier, documentation, socle commun, smells, règle de réutilisation et gate qualité ; aucun sous-agent lancé.

Sources : code et tests staged cités ci-dessus ; fiches `core/feature-index-cache`, `core/aic-review-adverse-ai` et `workflow/knowledge-rule-copy-campaign` ; commandes `git diff --cached --check`, `bash -n`, lectures Git ciblées, `git status --short`.

VERDICT: blocked