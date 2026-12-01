---
delta: sha256:4c04645ddc85ab5aeeb4052ce97389fef0d246eb8d45cd8e6b5b3879a32c87c8
base:
head:
reviewer: codex
verdict: go avec réserves
source: adverse-review
level: risky
mode: staged
crossed: yes
model: gpt-5.6-sol
effort: high
duration_s: 169
previous_delta: sha256:ba39fdbdb1e5a44af4f6ac7829506a2b34e59d81219c39dd87c411b0447d7510
---
**Verdict : go avec réserves.**

Les six constats antérieurs sont levés. Aucun nouveau constat prouvé n’a été relevé. Niveau conservé : `risky`. Reviewer effectif : Codex, en lecture seule.

## Vérification des constats précédents

| Constat | État | Famille | Preuve |
|---|---|---|---|
| P1 — Index obsolètes acceptés | **Levé** | **famille récurrente : liaison incomplète entre l’index et son témoin** | L’empreinte du contenu est construite et comparée à l’index (`.ai/scripts/build-feature-index.sh:656-660`, `:768-789` ; `.ai/scripts/_lib.sh:329-337`). La régression restaure un index antérieur après modification des métadonnées (`tests/unit/test-feature-index-freshness.sh:132-144`). |
| P2 — Recherche de réutilisation absente | **Levé** | **famille récurrente : traçabilité de la réutilisation des utilitaires** | Les recherches, candidats et le choix d’étendre la photographie existante sont consignés (`.docs/features/core/feature-index-cache.md:270`). |
| P3 — Ancienne enveloppe JSON documentée | **Levé** | **famille récurrente : cohérence du contrat JSON documenté** | `mesh_digest` figure dans le périmètre et le contrat (`.docs/features/core/feature-index-cache.md:61`, `:158-160`) ainsi que dans le test du format (`tests/unit/test-build-feature-index-contract.sh:108`). |
| P4 — Tableau ordonnant une migration sans procédure | **Levé** | **famille récurrente : propagation incomplète du contrat d’arrêt d’une règle héritée du hub** | Le tableau demande désormais l’arrêt et la consultation de l’utilisateur (`.ai/workflows/business-knowledge.md:951`). Le test exige cette formulation et interdit l’ancienne (`tests/unit/test-business-knowledge-pointers.sh:190-195`). |
| P5 — Aide ordonnant encore la migration | **Levé** | **famille récurrente : propagation incomplète du contrat d’arrêt d’une règle héritée du hub** | L’aide affiche « s’arrêter et demander » (`.ai/scripts/knowledge.sh:1928-1933`). Le test contrôle l’aide réelle et interdit l’ancienne consigne (`tests/unit/test-business-knowledge-pointers.sh:196-204`). |
| P6 — Contrôle de fraîcheur dépendant d’un fichier temporaire implicite | **Levé** | **famille récurrente : exécution du contrôle de fraîcheur sans stockage temporaire** | La chaîne d’entrée est remplacée par une substitution de processus avec contrôle du nombre de chemins (`.ai/scripts/_lib.sh:457-475`). La régression couvre l’empreinte et une recherche sur index frais dans un bac à sable sans écriture (`tests/unit/test-feature-index-freshness.sh:227-254`). L’appel direct donne la même empreinte, `959874595-6191`, normalement et avec `TMPDIR=/nonexistent`, avec un code 0 dans les deux cas. |

## Réserve de validation

`git diff --cached --check`, la syntaxe Bash de tous les fichiers `.sh` indexés, la recherche ciblée de la fiche `feature-index-cache`, le contrôle `feature_index_is_fresh` en mode lecture seule et l’aide réelle de `knowledge copies` sont verts.

Les suites unitaires ciblées, `review-delta.sh` et `review-level.sh` n’ont pas pu créer leurs fichiers temporaires dans le bac à sable. Cette limite d’environnement motive la réserve ; aucun défaut du delta n’a été prouvé par les contrôles exécutables.

Contexte chargé : fiches `core/feature-index-cache`, `core/aic-review-adverse-ai` et `workflow/knowledge-rule-copy-campaign` ; contrats métier, documentation, socle commun, smells, réutilisation des utilitaires et gate qualité. Aucun sous-agent lancé.

Sources : delta indexé lu fichier par fichier ; fiches, scripts, modèles et tests cités ci-dessus ; commandes `git diff --cached --check`, `bash -n`, `features-search.sh`, `feature_index_is_fresh`, `feature_mesh_digest_from_witness`, `knowledge copies --help` et `git status --short`. État : **Lecture terminée**.

VERDICT: go avec réserves