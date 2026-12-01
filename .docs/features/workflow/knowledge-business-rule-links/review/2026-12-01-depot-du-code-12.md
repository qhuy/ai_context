---
delta: sha256:cbfac7910d0e53cc552283774295d87c9cfe5d7542b5c0f967566afc5a9b934a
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
duration_s: 198
previous_delta: sha256:40d291974c8920a2afdee6fd1ae762ecc06d735500ae553e8bdb9640a70f5840
---
**Décision : blocked.** La règle centrale de placement reste contradictoire dans les métadonnées d’une fiche feature. Le comportement est donc **non vérifiable depuis la doc feature**.

Reviewer effectif : Codex, en lecture seule, sans sous-agent.

Contexte chargé : fiche `workflow/knowledge-business-rule-links`, fiches liées d’extraction et de campagne, contrat de revue applicative, modules métier, documentation, socle commun et smells.

## Vérification des constats précédents

Le constat N1 de la revue précédente devient P12.

| ID | Statut | Famille | Preuve |
|---|---|---|---|
| P1 | **non levé** | Famille récurrente : dépôt canonique d’une référence. | La règle correcte figure dans `.ai/workflows/business-knowledge.md:374-390`, mais la fiche d’extraction conserve l’ancien placement dans `.docs/features/workflow/knowledge-reference-extraction.md:13` et `:32-34`. |
| P2 | **levé** | Famille récurrente : dépôt canonique d’une référence. | Le dépôt dont le code produit le résultat est retenu ; le contrôle redondant est seulement cité : `.ai/workflows/business-knowledge.md:381-384`. |
| P3 | **levé** | Famille récurrente : codes autorisant ou interdisant la campagne. | Seuls les codes 0 et 2 permettent la poursuite ; les codes 1 et 3 l’interdisent : `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87-100`. |
| P4 | **levé** | Famille récurrente : dépôt canonique d’une référence. | Une règle nouvelle attend le choix du dépôt qui la codera : `.ai/workflows/business-knowledge.md:478-484`. |
| P5 | **levé** | Famille : hygiène Markdown. | Les champs sont propres et `git diff --cached --check` passe. |
| P6 | **levé** | Famille récurrente : dépôt canonique d’une référence. | Le rapatriement est unique vers le dépôt du code ; les autres projets changent seulement leur lien : `.ai/workflows/business-knowledge.md:509-539`, `.docs/features/workflow/knowledge-reference-extraction.md:256-268`. |
| P7 | **levé** | Famille récurrente : dépôt canonique d’une référence. | L’exemple CRM utilise une fiche `reference` du dépôt du code et des liens `feature://` : `.ai/workflows/business-knowledge.md:948-987`. |
| P8 | **non levé** | Famille récurrente : contrôle du dépôt canonique. | Le test refuse quelques formulations précises à `tests/unit/test-business-knowledge-pointers.sh:153-165`, mais laisse passer les variantes réellement présentes à `.docs/features/workflow/knowledge-reference-extraction.md:13` et `:34`. |
| P9 | **levé** | Famille récurrente : règle codée dans plusieurs dépôts. | Le cas non couvert arrête le cadrage : `.docs/features/workflow/knowledge-business-rule-links.md:259-261`. |
| P10 | **levé** | Famille récurrente : autorité et vérification de la source. | Toute règle du hub reçoit `hub_rule_to_migrate` et rend le code 3 : `.ai/scripts/knowledge.sh:1899-1911`, `:2023-2029`. |
| P11 | **levé** | Famille récurrente : type canonique d’une source. | Les nouvelles règles vont dans `reference`, tandis qu’une fiche `contract` existante reste acceptée : `.docs/features/workflow/knowledge-business-rule-links.md:73-86`, `.ai/scripts/knowledge.sh:1984-1986`. |
| P12 | **levé** | Famille récurrente : autorité et vérification de la source. | Le JSON et le texte demandent désormais la migration : `.ai/scripts/knowledge.sh:1833-1855`. Le test couvre ce résultat : `tests/unit/test-knowledge-copy-campaign.sh:100-124`. |

## Métier — bloquant B1

- **Sévérité :** blocker.
- **Famille récurrente :** le dépôt canonique d’une référence n’est pas décrit uniformément.
- **Origine :** manqué au premier passage.
- **Preuve :** le titre et le corps imposent le dépôt dont le code porte la règle (`.docs/features/workflow/knowledge-reference-extraction.md:4`, `:59-68`). Pourtant, la description indique encore qu’un projet extrait la règle « dans sa propre fiche » (`:13`) et la contribution produit promet « à chaque projet ses propres références » (`:32-34`).
- **Impact :** un projet consommateur peut recréer localement une référence déjà détenue par le dépôt du code. Cela réintroduit plusieurs sources de vérité. Le placement central est non vérifiable depuis la doc feature.
- **Correction attendue :** aligner la description et la contribution produit sur le dépôt qui porte le code. Étendre le garde pour refuser également « sa propre fiche » et « à chaque projet ses propres références » hors historique.
- **Validation :** exécuter `test-business-knowledge-pointers.sh`, puis vérifier qu’aucune formulation normative n’attribue une référence au projet consommateur.

## Standards — constat N1

- **Sévérité :** major.
- **Famille récurrente :** l’action de récupération d’une règle du hub n’est pas expliquée uniformément.
- **Preuve :** le contrat de campagne énumère les valeurs de `next` sans `migrer la référence` (`.docs/features/workflow/knowledge-rule-copy-campaign.md:232-240`). Le tableau récapitulatif demande encore de vérifier toute référence donnant le code 3 (`.ai/workflows/business-knowledge.md:938-946`), alors que la procédure détaillée distingue correctement le hub (`:835-851`).
- **Impact :** un lecteur du contrat ou du tableau peut encore suivre la boucle impossible que la correction voulait supprimer.
- **Correction attendue :** ajouter `migrer la référence` au contrat de `next` et distinguer le hub dans le tableau récapitulatif.
- **Validation :** ajouter une assertion documentaire couvrant ces deux surfaces, puis relancer `test-business-knowledge-pointers.sh`.

## Vérifications

- `git diff --cached --check` passe.
- La syntaxe Bash passe pour le runtime, son miroir et les deux tests modifiés.
- Le runtime et le guide correspondent exactement à leurs miroirs après rendu de `{{ docs_root }}`.
- L’aide réelle indique correctement la migration des règles héritées du hub.
- Les tests fonctionnels, `review-delta.sh` et `features-for-path.sh` n’ont pas pu créer leurs fichiers temporaires dans ce bac à sable en lecture seule.
- L’état Git final est inchangé. **Lecture terminée.**

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction` et `workflow/knowledge-rule-copy-campaign` ; guide métier, runtime, miroirs, tests staged et commandes de contrôle citées.

VERDICT: blocked