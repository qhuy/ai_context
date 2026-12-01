---
delta: sha256:ba39fdbdb1e5a44af4f6ac7829506a2b34e59d81219c39dd87c411b0447d7510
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
duration_s: 268
previous_delta: sha256:6cc784010ac28f590b302e55a33ccc6e493573ae43c0f399948fadcf290231de
---
**Verdict : blocked.** Les cinq constats antérieurs sont levés, mais la lecture complète révèle un nouveau bloquant dans le contrôle de fraîcheur de l’index. Niveau conservé : `risky`. Reviewer effectif : Codex, en lecture seule.

## Vérification des constats précédents

| Constat | État | Famille | Preuve |
|---|---|---|---|
| P1 — Index obsolètes acceptés | **Levé** | **famille récurrente : liaison incomplète entre l’index et son témoin** | La construction photographie le contenu des fiches et inscrit son empreinte (`.ai/scripts/build-feature-index.sh:656-660`, `:768-789`). La fraîcheur la recalcule (`.ai/scripts/_lib.sh:329-337`, `:427-469`). Le test restaure un index antérieur après modification des métadonnées (`tests/unit/test-feature-index-freshness.sh:132-144`). |
| P2 — Recherche de réutilisation absente | **Levé** | **famille récurrente : traçabilité de la réutilisation des utilitaires** | Les recherches, candidats et le choix d’étendre la photographie existante sont consignés (`.docs/features/core/feature-index-cache.md:270`). |
| P3 — Ancienne enveloppe JSON documentée | **Levé** | **famille récurrente : cohérence du contrat JSON documenté** | `mesh_digest` figure dans le contrat (`.docs/features/core/feature-index-cache.md:158-160`) et dans le test du format (`tests/unit/test-build-feature-index-contract.sh:108-116`). |
| P4 — Le tableau ordonne une migration sans procédure | **Levé** | **famille récurrente : propagation incomplète du contrat d’arrêt d’une règle héritée du hub** | Le tableau demande désormais l’arrêt et la consultation de l’utilisateur (`.ai/workflows/business-knowledge.md:951`). Le test exige cette formulation et interdit l’ancienne (`tests/unit/test-business-knowledge-pointers.sh:190-195`). |
| P5 — L’aide ordonne encore la migration, anciennement N1 | **Levé** | **famille récurrente : propagation incomplète du contrat d’arrêt d’une règle héritée du hub** | L’aide affiche désormais « s’arrêter et demander » (`.ai/scripts/knowledge.sh:1924-1933`). Le test contrôle la sortie réelle et interdit « migrer la référence » (`tests/unit/test-business-knowledge-pointers.sh:196-204`). |

## Standards

### N1 — Le contrôle annoncé sans écriture dépend d’un fichier temporaire implicite

- **Sévérité :** blocker.
- **Classement :** manqué au premier passage.
- **Famille :** exécution du contrôle de fraîcheur sans stockage temporaire.
- **Preuve :** `feature_mesh_digest_from_witness` alimente sa boucle par une chaîne d’entrée `<<< "$list"` (`.ai/scripts/_lib.sh:457-467`, avec le même code dans le modèle distribué). Bash matérialise cette entrée dans un fichier temporaire. Dans le bac à sable en lecture seule, l’appel direct affiche `cannot create temp file for here document`, mais retourne malgré tout le code 0 avec l’empreinte du maillage vide `3515105045-1`. `features-search.sh` considère alors l’index périmé, tente une reconstruction impossible et termine avec le code 1. Le contrat exige pourtant que les contrôles en mode `readonly` vérifient la fraîcheur sans écriture (`.docs/features/core/feature-index-cache.md:167-175`).
- **Impact :** la recherche de fiches imposée avant investigation devient inutilisable dans un environnement sans stockage temporaire, même lorsque le témoin est lisible. Plus généralement, une panne du stockage temporaire est transformée silencieusement en empreinte vide réussie au lieu d’une erreur explicite.
- **Correction attendue :** remplacer la chaîne d’entrée par une itération qui ne crée pas de fichier temporaire, par exemple une substitution de processus alimentée par `printf`, et propager explicitement toute impossibilité de parcourir le témoin. Appliquer la même correction au modèle distribué.
- **Validation :** ajouter une régression qui calcule l’empreinte avec un répertoire temporaire non accessible et exige la même valeur que dans l’environnement normal. Vérifier également qu’un index frais reste accepté par `features-search.sh`, puis exécuter `test-feature-index-freshness.sh` et les tests des consommateurs de l’index.

## Vérifications

- `git diff --cached --check` est vert.
- La syntaxe Bash de tous les fichiers `.sh` indexés est valide.
- L’aide réelle de `knowledge copies --help` est cohérente avec le contrat corrigé.
- Les suites ciblées, le rapport de delta et le calcul automatique du niveau n’ont pas pu créer leurs fichiers temporaires dans le bac à sable.
- `git status --short` est inchangé. État : **Lecture terminée**.

Contexte chargé : fiches `core/feature-index-cache`, `core/aic-review-adverse-ai`, `workflow/knowledge-business-rule-links` et `workflow/knowledge-rule-copy-campaign` ; contrats métier, documentation, socle commun, smells, réutilisation des utilitaires et gate qualité. Aucun sous-agent lancé.

Sources : delta indexé lu fichier par fichier ; fiches et code cités ci-dessus ; commandes `git diff --cached --check`, `bash -n`, `knowledge copies --help`, appel direct de `feature_mesh_digest_from_witness`, `features-search.sh`, recherches ciblées et `git status --short`.

VERDICT: blocked