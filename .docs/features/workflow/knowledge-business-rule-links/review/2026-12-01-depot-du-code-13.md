---
delta: sha256:62dc38c74c7c365eb86f0b0776297cc18df354bb7f27c7e998d165c6085fc1fc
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
duration_s: 209
previous_delta: sha256:cbfac7910d0e53cc552283774295d87c9cfe5d7542b5c0f967566afc5a9b934a
---
**Décision : blocked.** Les corrections lèvent les constats précédents, mais la documentation centrale indique encore le hub comme moyen principal de retrouver une règle. Cette règle est incompatible avec le nouveau rangement dans des fiches `reference`.

Reviewer effectif : Codex, en lecture seule, sans sous-agent. Niveau `risky` conservé.

## Vérification des constats précédents

Les douze identifiants déjà présents sont conservés. Les anciens constats B1 et N1 deviennent P13 et P14.

| ID | Statut | Famille | Preuve |
|---|---|---|---|
| P1 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | Le titre, la description et la contribution produit visent maintenant le dépôt du code : `.docs/features/workflow/knowledge-reference-extraction.md:4`, `:13`, `:34`. |
| P2 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | Le dépôt retenu est celui dont le code produit le résultat ; le contrôle redondant est seulement cité : `.ai/workflows/business-knowledge.md:381-384`. |
| P3 | **levé** | Famille récurrente : les codes autorisant la campagne doivent rester cohérents. | Seuls les codes 0 et 2 permettent la poursuite ; les codes 1 et 3 l’interdisent : `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87-100`. |
| P4 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | Une règle sans code attend la désignation du dépôt qui la codera : `.ai/workflows/business-knowledge.md:478-484`. |
| P5 | **levé** | Famille : hygiène Markdown. | `git diff --cached --check` passe. |
| P6 | **levé** | Famille récurrente : le dépôt canonique doit rester unique. | Le rapatriement se fait une fois vers le dépôt du code ; les autres projets changent uniquement leur lien : `.ai/workflows/business-knowledge.md:511-539`, `.docs/features/workflow/knowledge-reference-extraction.md:264-268`. |
| P7 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | L’exemple CRM utilise une fiche `reference` du dépôt du code et des liens `feature://` : `.ai/workflows/business-knowledge.md:950-993`. |
| P8 | **levé** | Famille récurrente : le contrôle du dépôt canonique doit couvrir les variantes normatives. | Le garde couvre désormais les métadonnées et les formulations « propres références » avant l’historique : `tests/unit/test-business-knowledge-pointers.sh:153-165`. |
| P9 | **levé** | Famille récurrente : une règle codée séparément dans plusieurs dépôts doit arrêter le cadrage. | Le cas reste explicitement non couvert et exige une décision humaine : `.docs/features/workflow/knowledge-business-rule-links.md:259-261`. |
| P10 | **levé** | Famille récurrente : l’autorité de la source doit être vérifiée avant campagne. | Toute règle héritée du hub reçoit `hub_rule_to_migrate`, reste non vérifiée et produit le code 3 : `.ai/scripts/knowledge.sh:1899-1911`, `:1860-1864`. |
| P11 | **levé** | Famille récurrente : le type canonique d’une nouvelle source doit rester unique. | Les nouvelles règles vont dans `reference`, tandis qu’une fiche `contract` existante reste acceptée : `.docs/features/workflow/knowledge-business-rule-links.md:248-256`, `.ai/scripts/knowledge.sh:1984-1986`. |
| P12 | **levé** | Famille récurrente : la récupération d’une règle du hub doit demander sa migration. | Le JSON et le texte rendent désormais « migrer la référence » : `.ai/scripts/knowledge.sh:1833-1855`. Le test couvre les deux sorties : `tests/unit/test-knowledge-copy-campaign.sh:117-124`. |
| P13 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | Les métadonnées de la fiche d’extraction utilisent désormais le dépôt du code et le garde couvre ces surfaces : `.docs/features/workflow/knowledge-reference-extraction.md:4-34`, `tests/unit/test-business-knowledge-pointers.sh:153-165`. |
| P14 | **levé** | Famille récurrente : la récupération d’une règle du hub doit demander sa migration. | Le contrat de `next` et le tableau récapitulatif mentionnent la migration : `.docs/features/workflow/knowledge-rule-copy-campaign.md:232-240`, `.ai/workflows/business-knowledge.md:935-946`. |

## Métier — blocker B1

- **Sévérité :** blocker.
- **Origine :** manqué au premier passage.
- **Famille récurrente :** la source canonique et le moyen de la retrouver ne sont pas décrits uniformément.
- **Preuve :** le guide impose de chercher d’abord les fiches `reference` ou `contract`, puis seulement les règles héritées du hub (`.ai/workflows/business-knowledge.md:41-43`). Pourtant, l’objectif de la fiche indique encore que la question « quelle règle s’applique ? » se résout par une recherche dans le hub (`.docs/features/workflow/knowledge-business-rule-links.md:89-95`), et le tableau récapitulatif donne lui aussi uniquement `knowledge search` (`.ai/workflows/business-knowledge.md:935-940`). Les invariants de la fiche définissent en outre l’applicabilité et la vérification uniquement avec les statuts du hub (`.docs/features/workflow/knowledge-business-rule-links.md:187-190`), alors que les nouvelles références utilisent des fiches `active` ou `done`.
- **Impact :** un lecteur suivant l’objectif ou le tableau rapide ne trouve pas les nouvelles références canoniques stockées dans les dépôts du code. Les critères d’applicabilité et de vérification dépendent alors de la section lue. Le comportement central « retrouver la règle applicable » est **non vérifiable depuis la doc feature**.
- **Correction attendue :** aligner l’objectif, les invariants et le tableau « Retrouver » sur une recherche en deux étapes : fiches `reference` ou `contract` d’abord, hub hérité ensuite. Distinguer explicitement les critères des fiches (`active` ou `done`, relecture valide) de ceux du hub hérité (`published`, fraîcheur et preuve).
- **Validation :** ajouter une assertion documentaire couvrant l’objectif, les invariants et le tableau récapitulatif, puis relancer `test-business-knowledge-pointers.sh`.

## Vérifications

- `git diff --cached --check` passe.
- La syntaxe Bash passe pour le runtime, son miroir et les deux tests modifiés.
- Le runtime correspond exactement à son miroir.
- Le guide correspond à son miroir après rendu de `{{ docs_root }}`.
- Les deux tests ciblés n’ont pas pu s’exécuter : `mktemp` est interdit par le bac à sable en lecture seule. Cet échec ne prouve pas une régression fonctionnelle.
- L’état Git final est inchangé. **Lecture terminée.**

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction`, `workflow/knowledge-rule-copy-campaign` et son plan de validation ; guide `.ai/workflows/business-knowledge.md` ; runtime `.ai/scripts/knowledge.sh` ; tests staged ; commandes statiques et tests ciblés cités.

VERDICT: blocked