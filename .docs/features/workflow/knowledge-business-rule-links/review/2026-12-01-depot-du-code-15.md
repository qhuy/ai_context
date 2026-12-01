---
delta: sha256:9b02ee57bd6e62c45ce091351135f9e13df2017958f3ffaf6d94d5e26f9d3112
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
duration_s: 238
previous_delta: sha256:9c94f2dbb2d4662b2a1bdc28dd0b2316899e9105f6b1a1adf537a54d9c6bed86
---
**Décision : blocked.** La recherche dédiée corrige le précédent blocage, mais le cycle des règles du hub reste contradictoire : le runtime autorise encore leur création, tandis que le guide prescrit une republication impossible.

Reviewer effectif : Codex, en lecture seule, sans sous-agent.

Contexte chargé : fiche principale `workflow/knowledge-business-rule-links`, dépendance `core/rule-reference-search`, fiches liées staged, contrat de revue, modules métier et documentation.

## Vérification des constats précédents

Le constat N1 de la revue précédente devient P16.

| ID | Statut | Famille | Preuve |
|---|---|---|---|
| P1 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | Le titre, la description et la contribution désignent le dépôt qui code la règle : `.docs/features/workflow/knowledge-reference-extraction.md:4`, `:13`, `:34`. |
| P2 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | Le dépôt retenu est celui dont le code produit le résultat : `.ai/workflows/business-knowledge.md:377-385`. |
| P3 | **levé** | Famille récurrente : les codes autorisant la campagne doivent rester cohérents. | Les codes 0 et 2 autorisent la suite ; les codes 1 et 3 l’interdisent : `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87-100`. |
| P4 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | Une règle sans code attend la désignation du dépôt qui la codera : `.ai/workflows/business-knowledge.md:479-485`. |
| P5 | **levé** | Famille : hygiène Markdown. | `git diff --cached --check` passe. |
| P6 | **levé** | Famille récurrente : le dépôt canonique doit rester unique. | La migration se fait une fois vers le dépôt du code ; les autres projets changent seulement leur lien : `.ai/workflows/business-knowledge.md:512-539`, `.docs/features/workflow/knowledge-reference-extraction.md:263-268`. |
| P7 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | L’exemple CRM utilise une fiche `reference` du dépôt du code et des liens `feature://` : `.ai/workflows/business-knowledge.md:949-997`. |
| P8 | **levé** | Famille récurrente : le contrôle doit couvrir les variantes normatives. | Le garde couvre les formulations de placement, les sections normatives et la recherche dédiée : `tests/unit/test-business-knowledge-pointers.sh:153-185`, `:194-238`. |
| P9 | **levé** | Famille récurrente : plusieurs dépôts codant séparément la règle doivent arrêter le cadrage. | Le cas reste explicitement non couvert et demande une décision humaine : `.docs/features/workflow/knowledge-business-rule-links.md:265-270`. |
| P10 | **levé** | Famille récurrente : l’autorité de la source doit être vérifiée avant campagne. | Toute règle du hub reçoit `hub_rule_to_migrate`, reste non vérifiée et provoque le code 3 : `.ai/scripts/knowledge.sh:1899-1911`, `:2023-2029`. |
| P11 | **levé** | Famille récurrente : le type canonique d’une nouvelle source doit rester unique. | Les nouvelles règles vont dans `reference`, tandis qu’un `contract` existant reste accepté : `.docs/features/workflow/knowledge-business-rule-links.md:254-262`, `.ai/scripts/knowledge.sh:1984-1986`. |
| P12 | **levé** | Famille récurrente : la récupération d’une règle du hub doit demander sa migration. | Les sorties JSON et texte demandent la migration : `.ai/scripts/knowledge.sh:1833-1855`. Le test couvre les deux formes : `tests/unit/test-knowledge-copy-campaign.sh:106-132`. |
| P13 | **levé** | Famille récurrente : le dépôt canonique doit être décrit uniformément. | Les métadonnées de la fiche d’extraction désignent désormais le dépôt du code : `.docs/features/workflow/knowledge-reference-extraction.md:4-34`. |
| P14 | **levé** | Famille récurrente : la récupération d’une règle du hub doit demander sa migration. | Le contrat de campagne et le tableau récapitulatif mentionnent cette migration : `.docs/features/workflow/knowledge-rule-copy-campaign.md:232-256`, `.ai/workflows/business-knowledge.md:947`. |
| P15 | **levé** | Famille récurrente : la source canonique et le moyen de la retrouver doivent être cohérents. | L’objectif, les invariants et le guide décrivent la recherche en deux temps : `.docs/features/workflow/knowledge-business-rule-links.md:90-98`, `:190-196`, `.ai/workflows/business-knowledge.md:936-947`. |
| P16 | **levé** | Famille récurrente : la source canonique et le moyen de la retrouver doivent être cohérents. | `--rules` limite les résultats aux types `reference` et `contract`, indexe leurs sections métier, classe les statuts applicables en premier et conserve l’état de relecture : `.ai/scripts/features-search.sh:261-264`, `:284-314`, `:327-364`. Le scénario avec plus de cinq fiches ordinaires et un brouillon concurrent existe dans `tests/unit/test-features-search-rule-references.sh:129-180`. |

## Métier — nouveaux constats bloquants

### N1 — La commande de publication crée encore les nouvelles règles interdites dans le hub

- **Sévérité :** blocker.
- **Origine :** manqué au premier passage.
- **Famille récurrente :** la source canonique et le cycle de vie des règles du hub ne sont pas décrits et implémentés uniformément.
- **Preuve :** le contrat impose qu’une nouvelle règle aille dans une fiche `reference` et que le hub n’en reçoive plus (`.docs/features/workflow/knowledge-business-rule-links.md:73-77`, `:254-260`). Pourtant, `knowledge publish` accepte toujours `--type business_rule`, ne fait qu’ajuster son état de fraîcheur, puis crée le fichier dans `knowledge/<projet>/<id>.md` (`.ai/scripts/knowledge.sh:1342-1370`, `:1397-1418`, `:1429-1435`). La fiche présente encore ce parcours comme inclus (`.docs/features/workflow/knowledge-business-rule-links.md:121-122`).
- **Impact :** un agent ou un utilisateur peut créer exactement la seconde source canonique que le changement prétend supprimer. La recherche la présentera ensuite comme une règle héritée, sans permettre de distinguer une vraie entrée historique d’une création postérieure à la migration.
- **Correction attendue :** refuser explicitement la création d’un `business_rule` par `knowledge publish` et orienter vers une fiche `reference`. Si une compatibilité temporaire doit subsister pour les entrées historiques, elle doit disposer d’un parcours distinct qui ne permet pas de créer un nouvel identifiant.
- **Validation :** tester les modes simulation et écriture : une nouvelle entrée `business_rule` doit être refusée avec la consigne de créer une fiche `reference`, tandis que les autres types de connaissance doivent conserver leur comportement.

### N2 — Le guide demande de republier une règle héritée, mais la commande refuse toute mise à jour

- **Sévérité :** blocker.
- **Origine :** manqué au premier passage.
- **Famille récurrente :** la source canonique et le cycle de vie des règles du hub ne sont pas décrits et implémentés uniformément.
- **Preuve :** le cycle de livraison demande encore qu’« une règle héritée du hub [soit] republiée » (`.ai/workflows/business-knowledge.md:628-636`). Or la commande de publication refuse une destination existante (`.ai/scripts/knowledge.sh:129-133`) avant son écriture (`.ai/scripts/knowledge.sh:1429-1435`). Cette consigne contredit aussi la migration exigée par la fiche (`.docs/features/workflow/knowledge-business-rule-links.md:73-77`, `:257-260`).
- **Impact :** une livraison qui propose de modifier une règle historique arrive dans une impasse : elle ne peut ni republier l’entrée existante ni suivre un cycle de migration clairement défini. Le comportement central est **non vérifiable depuis la doc feature**, car les deux parcours normatifs se contredisent.
- **Correction attendue :** remplacer la republication par un parcours de migration vers une fiche `reference`, avec mise à jour des liens et retrait de l’ancienne entrée. Si la republication doit réellement rester possible, il faut définir et implémenter une commande de mise à jour sûre, puis borner explicitement sa durée et son usage.
- **Validation :** ajouter un scénario complet partant d’un lien `knowledge_proposes` vers une règle historique : la livraison doit produire un résultat exécutable et unique, mettre à jour les liens, puis retirer ou conserver l’ancienne entrée selon le contrat choisi.

## Vérifications

- `git diff --cached --check` passe.
- La syntaxe Bash du runtime, du miroir et des tests ciblés passe.
- Le runtime correspond exactement à son miroir.
- Le guide correspond à son miroir après rendu de `{{ docs_root }}`.
- Les trois tests fonctionnels ciblés n’ont pas pu créer leurs fichiers temporaires dans le bac à sable en lecture seule ; aucun succès fonctionnel n’est revendiqué.
- `review-delta.sh --staged` et `features-for-path.sh --with-docs` ont rencontré la même limitation.
- L’état Git final est inchangé. **Lecture terminée.**

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction`, `workflow/knowledge-rule-copy-campaign`, son plan de validation et `core/rule-reference-search` ; guide métier ; scripts `knowledge.sh` et `features-search.sh` ; tests staged et test de recherche des références ; commandes statiques et tests ciblés cités.

VERDICT: blocked