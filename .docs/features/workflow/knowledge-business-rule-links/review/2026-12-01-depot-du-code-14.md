---
delta: sha256:9c94f2dbb2d4662b2a1bdc28dd0b2316899e9105f6b1a1adf537a54d9c6bed86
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
duration_s: 226
previous_delta: sha256:62dc38c74c7c365eb86f0b0776297cc18df354bb7f27c7e998d165c6085fc1fc
---
**Décision : blocked.** La correction aligne les documents, mais le mécanisme proposé ne garantit toujours pas de retrouver la référence applicable.

Reviewer effectif : Codex, en lecture seule, sans sous-agent.

Contexte chargé : fiche principale et fiches liées du scope `workflow`, contrat de revue, modules métier, documentation, socle commun et défauts de conception.

## Vérification des constats précédents

Le constat B1 de la revue précédente devient P15.

| ID | Statut | Famille | Preuve |
|---|---|---|---|
| P1 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | Le titre, la description et la contribution désignent le dépôt du code : `.docs/features/workflow/knowledge-reference-extraction.md:4`, `:13`, `:34`. |
| P2 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | Le dépôt retenu est celui qui produit le résultat de la règle : `.ai/workflows/business-knowledge.md:381-384`. |
| P3 | **levé** | Famille récurrente : les codes autorisant la campagne doivent rester cohérents. | Les codes 0 et 2 autorisent la suite ; les codes 1 et 3 l’interdisent : `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87-100`. |
| P4 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | Une règle sans code attend la désignation du dépôt qui la codera : `.ai/workflows/business-knowledge.md:478-484`. |
| P5 | **levé** | Famille : hygiène Markdown. | `git diff --cached --check` passe. |
| P6 | **levé** | Famille récurrente : le dépôt canonique doit rester unique. | La migration se fait une fois vers le dépôt du code et les consommateurs changent seulement leur lien : `.ai/workflows/business-knowledge.md:511-539`, `.docs/features/workflow/knowledge-reference-extraction.md:264-268`. |
| P7 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | L’exemple CRM utilise une fiche `reference` du dépôt du code et des liens `feature://` : `.ai/workflows/business-knowledge.md:950-993`. |
| P8 | **levé** | Famille récurrente : le contrôle doit couvrir les variantes normatives. | Le garde couvre les métadonnées et les formulations normatives avant l’historique : `tests/unit/test-business-knowledge-pointers.sh:153-165`. |
| P9 | **levé** | Famille récurrente : plusieurs dépôts codant séparément la règle doivent arrêter le cadrage. | Le cas reste explicitement non couvert et requiert une décision humaine : `.docs/features/workflow/knowledge-business-rule-links.md:264-266`. |
| P10 | **levé** | Famille récurrente : l’autorité de la source doit être vérifiée avant campagne. | Toute règle héritée du hub reçoit `hub_rule_to_migrate`, reste non vérifiée et provoque le code 3 : `.ai/scripts/knowledge.sh:1904-1911`, `:1860-1863`. |
| P11 | **levé** | Famille récurrente : le type canonique d’une nouvelle source doit rester unique. | Les nouvelles règles vont dans `reference`, tandis qu’un `contract` existant reste accepté : `.docs/features/workflow/knowledge-business-rule-links.md:253-261`, `.ai/scripts/knowledge.sh:1984-1986`. |
| P12 | **levé** | Famille récurrente : la récupération d’une règle du hub doit demander sa migration. | Les sorties JSON et texte demandent la migration : `.ai/scripts/knowledge.sh:1833-1855`. Le test couvre les deux formes : `tests/unit/test-knowledge-copy-campaign.sh:117-124`. |
| P13 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | Les métadonnées de la fiche d’extraction désignent désormais le dépôt du code : `.docs/features/workflow/knowledge-reference-extraction.md:4-34`. |
| P14 | **levé** | Famille récurrente : la récupération d’une règle du hub doit demander sa migration. | Le contrat de `next` et le tableau récapitulatif mentionnent cette migration : `.docs/features/workflow/knowledge-rule-copy-campaign.md:232-240`, `.ai/workflows/business-knowledge.md:946`. |
| P15 | **levé** | Famille récurrente : la source canonique et le moyen de la retrouver doivent être cohérents. | L’objectif, les invariants et le tableau décrivent maintenant la recherche en deux temps et distinguent les critères d’applicabilité : `.docs/features/workflow/knowledge-business-rule-links.md:89-97`, `:189-195`, `.ai/workflows/business-knowledge.md:935-940`. Le garde couvre ces passages : `tests/unit/test-business-knowledge-pointers.sh:167-179`. |

## Métier — nouveau constat N1

- **Sévérité :** blocker.
- **Origine :** manqué au premier passage.
- **Famille récurrente :** la source canonique et le moyen de la retrouver ne sont pas décrits et implémentés uniformément.
- **Preuve :** la fiche affirme que `features-search` permet de répondre à « quelle règle s’applique ? » et réserve l’applicabilité aux fiches `active` ou `done` (`.docs/features/workflow/knowledge-business-rule-links.md:89-97`, `:189-191`). Or la commande recherche par défaut tous les statuts (`.ai/scripts/features-search.sh:12-14`), ne propose aucun filtre par type (`.ai/scripts/features-search.sh:47-61`), classe toutes les fiches sans priorité pour `reference` ou `contract` (`.ai/scripts/features-search.sh:204-230`) et tronque le résultat générique aux cinq premières (`.ai/scripts/features-search.sh:35-36`, `:258-259`). Elle ne cherche que dans l’identifiant, le titre, le scope et les mots-clés (`.ai/scripts/features-search.sh:7-10`, `:215-225`), alors que les mots-clés restent optionnels (`.ai/schema/feature.schema.json:47-50`). L’exemple canonique ne déclare aucun mot-clé : une recherche sur son exception « billets nominatifs » ne peut donc pas retrouver la référence, car cette expression apparaît uniquement dans son corps (`.ai/workflows/business-knowledge.md:960-978`).
- **Impact :** une référence active peut être absente des résultats, masquée par cinq fiches de livraison ou concurrencée par une référence en brouillon. L’agent peut alors conclure à tort qu’aucune référence n’existe, en créer une seconde ou retenir une règle non applicable. Le comportement central « retrouver la règle applicable » est **non vérifiable depuis la doc feature**.
- **Correction attendue :** définir et implémenter une recherche propre aux règles métier. Elle doit limiter ou prioriser les types `reference` et `contract`, appliquer les statuts d’applicabilité, et garantir la récupération par le vocabulaire de la règle, soit par des mots-clés obligatoires et contrôlés, soit par l’indexation des sections métier. Le guide et son exemple doivent employer exactement cette commande et déclarer les termes nécessaires.
- **Validation :** ajouter un test avec plus de cinq fiches ordinaires correspondantes, une référence active, une référence en brouillon concurrente et un terme d’exception absent du titre. La recherche documentée doit toujours rendre la référence active avec son état de relecture, puis conserver le repli vers le hub hérité.

## Vérifications

- `git diff --cached --check` passe.
- La syntaxe Bash du runtime, de son miroir et des deux tests modifiés passe.
- Le runtime correspond exactement à son miroir.
- Le guide correspond à son miroir après rendu de `{{ docs_root }}`.
- L’aide réelle de `knowledge copies` annonce le code 3 et la migration des règles héritées du hub.
- Les deux tests ciblés, `review-delta.sh` et le routage automatique des fiches n’ont pas pu créer leurs fichiers temporaires dans le bac à sable en lecture seule. Aucun succès fonctionnel n’est donc revendiqué.
- L’état Git final est inchangé. **Lecture terminée.**

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction`, `workflow/knowledge-rule-copy-campaign` et son plan de validation ; guide métier ; scripts `knowledge.sh` et `features-search.sh` ; schéma des fiches ; tests staged ; rapports de revue staged ; commandes statiques et tests ciblés cités.

VERDICT: blocked