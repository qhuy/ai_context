---
delta: sha256:40d291974c8920a2afdee6fd1ae762ecc06d735500ae553e8bdb9640a70f5840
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
duration_s: 201
previous_delta: sha256:7cc8440bc4a6895e0b7ea6d79a4dac81889a8148c72971ce708233d36c5623b1
---
**Décision : go avec réserves.** La campagne refuse désormais les règles héritées du hub. Il reste une consigne de récupération erronée, mais aucun nouveau défaut bloquant n’est prouvé.

Reviewer effectif : Codex, reviewer délégué en lecture seule, sans sous-agent. Niveau `risky` maintenu.

## Vérification des constats précédents

| ID | Statut | Famille | Preuve |
|---|---|---|---|
| P1 | **levé** | Famille récurrente : dépôt canonique d’une référence. | La référence est placée dans le dépôt du code : `.docs/features/workflow/knowledge-business-rule-links.md:238-242`. |
| P2 | **levé** | Famille récurrente : dépôt canonique d’une référence. | Le dépôt produisant le résultat est retenu ; le contrôle redondant est seulement cité : `.docs/features/workflow/knowledge-business-rule-links.md:243-247`. |
| P3 | **levé** | Famille récurrente : codes autorisant ou interdisant la campagne. | Seuls les codes 0 et 2 permettent la poursuite ; les codes 1 et 3 l’interdisent : `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87-100`. |
| P4 | **levé** | Famille récurrente : dépôt canonique d’une référence. | Le dépôt qui codera la règle doit être choisi ; sinon le cadrage s’arrête : `.ai/workflows/business-knowledge.md:478-484`. |
| P5 | **levé** | Famille : hygiène Markdown. | Les champs sont propres : `.docs/features/workflow/knowledge-business-rule-links/review/2026-12-01-depot-du-code-9.md:3-4`. `git diff --cached --check` passe. |
| P6 | **levé** | Famille récurrente : dépôt canonique d’une référence. | Le rapatriement est unique vers le dépôt du code ; les autres projets changent seulement leur lien : `.docs/features/workflow/knowledge-reference-extraction.md:65-83`, `:174-178`. |
| P7 | **levé** | Famille récurrente : dépôt canonique d’une référence. | L’exemple CRM utilise une fiche `reference` du dépôt du code et des liens `feature://` : `.ai/workflows/business-knowledge.md:947-984`. |
| P8 | **levé** | Famille récurrente : contrôle du dépôt canonique. | La règle générale vise le dépôt du code : `.ai/workflows/business-knowledge.md:374-380`. Le test refuse les anciennes formulations : `tests/unit/test-business-knowledge-pointers.sh:167-184`. |
| P9 | **levé** | Famille récurrente : règle codée dans plusieurs dépôts. | Le cas non couvert arrête explicitement le cadrage : `.ai/workflows/business-knowledge.md:131-134`, `.docs/features/workflow/knowledge-business-rule-links.md:259-261`. |
| P10 | **levé** | Famille récurrente : autorité et vérification de la source. | Toute règle du hub reçoit désormais `hub_rule_to_migrate`, reste non vérifiée et rend le code 3 : `.ai/scripts/knowledge.sh:1896-1908`, `:2019-2023`. Le test couvre une règle publiée et vérifiée : `tests/unit/test-knowledge-copy-campaign.sh:93-120`. |
| P11, ancien N1 | **levé** | Famille récurrente : type canonique d’une source. | Le contrat a été précisé : `reference` est obligatoire pour les nouvelles règles, tandis qu’un `contract` existant reste une exception héritée et utilisable : `.ai/workflows/business-knowledge.md:123-132`, `.docs/features/workflow/knowledge-business-rule-links.md:248-256`. Le runtime suit ce choix : `.ai/scripts/knowledge.sh:1980-1983`. |

Aucun nouveau constat bloquant n’est prouvé.

## Standards — nouveau constat

### N1 — la commande prescrit une vérification qui ne peut jamais débloquer une règle du hub

- **Sévérité :** major.
- **Famille récurrente :** l’autorité et la vérification d’une source de vérité ne sont pas expliquées uniformément.
- **Origine :** introduit par la correction.
- **Preuve :** une règle du hub reçoit toujours `hub_rule_to_migrate` et ne peut donc jamais être vérifiée (`.ai/scripts/knowledge.sh:1896-1908`). Pourtant, le résultat JSON conserve `next: "vérifier la référence"` et la sortie texte demande de renseigner `freshness.status: verified` et `freshness.evidence`, puis de relancer (`.ai/scripts/knowledge.sh:1832-1852`). Le test protège encore ce mauvais `next` pour le hub (`tests/unit/test-knowledge-copy-campaign.sh:100-120`).
- **Impact :** l’utilisateur suit une boucle sans issue : même publiée, fraîche et accompagnée d’une preuve, la règle rendra toujours le code 3. La sécurité de la campagne reste assurée, mais la migration demandée par le nouveau contrat n’est pas indiquée par le résultat principal.
- **Correction attendue :** rendre l’action suivante spécifique au motif `hub_rule_to_migrate`, en demandant la migration vers une fiche `reference`. Retirer la fraîcheur du hub comme solution possible dans la sortie texte et aligner le commentaire du runtime.
- **Validation :** pour une règle du hub publiée, fraîche et prouvée, vérifier le code 3, une action suivante demandant la migration et une sortie texte qui ne conseille pas une nouvelle vérification. Vérifier séparément que les références locales non relues conservent l’action « vérifier la référence ».

## Vérifications

- `git diff --cached --check` passe.
- La syntaxe Shell passe pour le runtime, son miroir et les deux tests modifiés.
- Le runtime et le guide correspondent exactement à leurs miroirs après rendu de `{{ docs_root }}`.
- L’aide réelle indique bien que le hub doit être migré.
- `review-delta.sh`, `review-level.sh` et les tests fonctionnels ne peuvent pas créer leurs fichiers temporaires dans ce bac à sable ; ils n’ont donc pas été exécutés.
- L’état Git final est inchangé. **Lecture terminée.**

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction` et `workflow/knowledge-rule-copy-campaign` ; guide métier, runtime, miroirs et tests staged ; commandes Git ciblées, contrôle de syntaxe, comparaison des miroirs et aide réelle.

VERDICT: go avec réserves