---
delta: sha256:6db19409b987e51e83749456c9cf867cff7c26518eebad3d99997d2149e89d98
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
duration_s: 233
previous_delta: sha256:84dc72ffff1991933fbe9cc5bc7d5bc122a8772d884f3c2644282f19b60b0ef5
---
**Verdict : blocked.** Les trois constats précédents sont levés. Un nouveau bloquant subsiste : le guide opérationnel ordonne encore une migration que le contrat actuel interdit faute de procédure.

Reviewer effectif : Codex, reviewer délégué en lecture seule. Niveau conservé : `risky`.

## Vérification des constats précédents

| Constat | État | Famille | Preuve |
|---|---|---|---|
| P1 — Index obsolètes acceptés | **Levé** | **famille récurrente : liaison incomplète entre l’index et son témoin** | La construction photographie désormais le contenu des fiches (`.ai/scripts/build-feature-index.sh:656`, `:769-789`). La fraîcheur recalcule cette photographie et compare son empreinte (`.ai/scripts/_lib.sh:329-337`, `:427-469`). La régression restaure un ancien index après modification d’un en-tête sans changer les chemins (`tests/unit/test-feature-index-freshness.sh:132-144`). |
| P2 — Recherche de réutilisation absente | **Levé** | **famille récurrente : traçabilité de la réutilisation des utilitaires** | La fiche consigne les recherches, les candidats examinés et le choix d’extraire la photographie existante dans la bibliothèque commune (`.docs/features/core/feature-index-cache.md:270`). |
| P3 — Ancienne enveloppe JSON documentée | **Levé** | **famille récurrente : cohérence du contrat JSON documenté** | `mesh_digest` figure dans le périmètre et le contrat (`.docs/features/core/feature-index-cache.md:61`, `:158-160`) ainsi que dans le snapshot de test (`tests/unit/test-build-feature-index-contract.sh:105-116`). |

## Standards

### N1 — Le guide ordonne encore une migration sans procédure

- **Sévérité :** blocker.
- **Classement :** manqué au premier passage.
- **Famille :** propagation incomplète du contrat d’arrêt d’une règle héritée du hub.
- **Preuve :** le code renvoie désormais `s'arrêter et demander` (`.ai/scripts/knowledge.sh:1829-1832`) et le contrat précise que cette migration n’a pas de procédure (`.docs/features/workflow/knowledge-rule-copy-campaign.md:235-240`, `:254-258`). Le guide reprend correctement cet arrêt dans sa procédure (`.ai/workflows/business-knowledge.md:839-856`), mais son tableau récapitulatif ordonne toujours de « migrer en fiche reference » (`.ai/workflows/business-knowledge.md:951`). Le test de contrat exige explicitement cette instruction périmée (`tests/unit/test-business-knowledge-pointers.sh:186-192`). La fiche affirme pourtant que le guide et les tests ont été alignés (`.docs/features/workflow/knowledge-business-rule-links.md:549`).
- **Impact :** un agent qui consulte le tableau synthétique peut entreprendre une migration non définie, alors que le code, la procédure détaillée et la fiche exigent l’arrêt et une décision utilisateur. Le test protège actuellement la mauvaise consigne.
- **Correction attendue :** remplacer la consigne de migration par l’arrêt et la demande à l’utilisateur dans le tableau du guide et son miroir, puis inverser l’assertion du test pour interdire l’ancienne formulation.
- **Validation :** exécuter `test-business-knowledge-pointers.sh` et `test-knowledge-copy-campaign.sh`, puis vérifier qu’aucune section normative du guide ou de son miroir ne recommande encore cette migration.

## Vérifications

- `git diff --cached --check` est vert.
- La syntaxe Bash de tous les fichiers Shell staged est valide.
- Les portions modifiées des quatre scripts et du guide sont identiques à leurs miroirs distribués.
- `review-delta.sh`, `review-level.sh` et les tests ciblés n’ont pas pu créer leurs fichiers temporaires dans le bac à sable. Les tests unitaires n’ont donc pas été exécutés.
- `git status --short` est inchangé. État : **Lecture terminée**.

Contexte chargé : fiches `core/feature-index-cache`, `workflow/knowledge-business-rule-links` et `workflow/knowledge-rule-copy-campaign` ; contrats de revue métier, documentation, socle commun et smells ; règle de réutilisation et gate qualité. Aucun sous-agent lancé.

Sources : code, fiches, guide et tests staged cités ci-dessus ; commandes `git diff --cached --check`, `bash -n`, comparaisons ciblées des miroirs, recherches `rg`, lectures Git ciblées et `git status --short`.

VERDICT: blocked