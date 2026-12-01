---
delta: sha256:6cc784010ac28f590b302e55a33ccc6e493573ae43c0f399948fadcf290231de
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
duration_s: 167
previous_delta: sha256:6db19409b987e51e83749456c9cf867cff7c26518eebad3d99997d2149e89d98
---
**Verdict : blocked.** Le tableau est corrigé, mais l’aide de la commande donne encore l’ancienne consigne de migration. Niveau conservé : `risky`. Reviewer effectif : Codex, en lecture seule.

## Vérification des constats précédents

| Constat | État | Famille | Preuve |
|---|---|---|---|
| P1 — Index obsolètes acceptés | **Levé** | **famille récurrente : liaison incomplète entre l’index et son témoin** | La construction photographie le contenu des fiches (`.ai/scripts/build-feature-index.sh:656-660`, `:769-789`). La fraîcheur recalcule et compare cette empreinte (`.ai/scripts/_lib.sh:329-337`, `:427-469`). La régression couvre des métadonnées modifiées sans changement de chemin (`tests/unit/test-feature-index-freshness.sh:132-144`). |
| P2 — Recherche de réutilisation absente | **Levé** | **famille récurrente : traçabilité de la réutilisation des utilitaires** | Les recherches, candidats et le choix d’étendre la photographie existante sont consignés (`.docs/features/core/feature-index-cache.md:270`). |
| P3 — Ancienne enveloppe JSON documentée | **Levé** | **famille récurrente : cohérence du contrat JSON documenté** | `mesh_digest` figure dans le périmètre et le contrat (`.docs/features/core/feature-index-cache.md:61`, `:158-160`) ainsi que dans le test du format (`tests/unit/test-build-feature-index-contract.sh:108-116`). |
| P4 — Le tableau ordonne une migration sans procédure | **Levé** | **famille récurrente : propagation incomplète du contrat d’arrêt d’une règle héritée du hub** | Le tableau demande désormais de s’arrêter et d’interroger l’utilisateur (`.ai/workflows/business-knowledge.md:951`). Le test exige cette formulation et interdit l’ancienne (`tests/unit/test-business-knowledge-pointers.sh:186-195`). |

## Standards

### N1 — L’aide de la commande ordonne encore la migration

- **Sévérité :** blocker.
- **Classement :** manqué au premier passage.
- **Famille récurrente :** propagation incomplète du contrat d’arrêt d’une règle héritée du hub.
- **Preuve :** l’aide de `knowledge copies --help` indique encore « migrer la référence » (`.ai/scripts/knowledge.sh:1928-1929`), puis affirme immédiatement que cette migration n’a pas de procédure et qu’il faut s’arrêter (`:1932-1933`). Le modèle distribué contient la même contradiction (`template/.ai/scripts/knowledge.sh.jinja:1928-1933`). Le contrat impose pourtant `s'arrêter et demander` (`.docs/features/workflow/knowledge-rule-copy-campaign.md:235`, `:254-258`). La commande `bash .ai/scripts/knowledge.sh copies --help` reproduit effectivement ces deux instructions contradictoires. Ces lignes existaient déjà avant la correction, comme le confirme `git show HEAD:.ai/scripts/knowledge.sh`.
- **Impact :** un agent ou un utilisateur suivant l’aide intégrée peut entreprendre une migration non définie. La surface opérationnelle reste contradictoire malgré l’alignement du JSON, du guide et du tableau.
- **Correction attendue :** remplacer dans le script et son modèle la consigne « migrer la référence » par « s’arrêter et demander à l’utilisateur ». Ajouter un test de l’aide qui exige la nouvelle formulation et interdit explicitement l’ancienne.
- **Validation :** exécuter `knowledge copies --help`, `tests/unit/test-knowledge-copy-campaign.sh` et `tests/unit/test-business-knowledge-pointers.sh`, puis rechercher l’ancienne consigne dans les surfaces normatives et leurs modèles.

## Vérifications

- `git diff --cached --check` est vert.
- La syntaxe Bash de tous les scripts, tests et fixtures staged est valide.
- Les tests unitaires, `review-delta.sh`, la recherche de fiches et le calcul automatique du niveau n’ont pas pu créer leurs fichiers temporaires dans le bac à sable en lecture seule.
- `git status --short` est inchangé. État : **Lecture terminée**.

Contexte chargé : fiches `core/feature-index-cache`, `workflow/knowledge-business-rule-links` et `workflow/knowledge-rule-copy-campaign` ; contrats métier, documentation, socle commun, smells, réutilisation des utilitaires et gate qualité. Aucun sous-agent lancé.

Sources : delta staged lu fichier par fichier, fiches et code cités ci-dessus ; commandes `git diff --cached --check`, `bash -n`, `knowledge copies --help`, recherches `rg`, lectures Git ciblées et `git status --short`.

VERDICT: blocked