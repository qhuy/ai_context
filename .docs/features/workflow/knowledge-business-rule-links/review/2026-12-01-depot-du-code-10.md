---
delta: sha256:7cc8440bc4a6895e0b7ea6d79a4dac81889a8148c72971ce708233d36c5623b1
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
duration_s: 192
previous_delta: sha256:0a453ca60e4f252e81817c0c50faf49dacd03900f483502c0b86c031a342fd2f
---
**Décision : blocked.** Le contrôle de campagne accepte toujours les règles héritées du hub, contrairement au nouveau contrat. Une seconde contradiction laisse aussi les fiches `contract` porter des règles alors que `reference` est déclarée seule source canonique.

Reviewer effectif : Codex, reviewer délégué en lecture seule, sans sous-agent. Niveau `risky` maintenu ; son recalcul a échoué faute de fichiers temporaires.

## Vérification des constats précédents

| ID | Statut | Famille | Preuve |
|---|---|---|---|
| P1 | **levé** | Famille récurrente : le dépôt canonique d’une référence n’est pas défini uniformément. | La description et la décision placent la référence dans le dépôt du code : `.docs/features/workflow/knowledge-business-rule-links.md:7`, `:238-242`. |
| P2 | **levé** | Famille récurrente : le dépôt canonique d’une référence n’est pas défini uniformément. | Le dépôt produisant le résultat observable est désigné, le contrôle redondant est seulement cité : `.docs/features/workflow/knowledge-business-rule-links.md:243-247`. |
| P3 | **levé** | Famille récurrente : les codes du contrôle doivent décider explicitement de la poursuite ou de l’arrêt. | Seuls les codes 0 et 2 autorisent la campagne ; 1 et 3 l’interdisent : `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:87-100`. |
| P4 | **levé** | Famille récurrente : le dépôt canonique d’une référence n’est pas défini uniformément. | Le dépôt qui codera la règle doit être décidé ; sinon le cadrage s’arrête : `.ai/workflows/business-knowledge.md:477-483`. |
| P5 | **levé** | Famille : hygiène Markdown. | Les champs sont sans espace final : `.docs/features/workflow/knowledge-business-rule-links/review/2026-12-01-depot-du-code-9.md:3-4`. `git diff --cached --check` passe. |
| P6 | **levé** | Famille récurrente : le dépôt canonique d’une référence n’est pas défini uniformément. | Le rapatriement est unique vers le dépôt du code ; les autres projets changent seulement leur lien : `.docs/features/workflow/knowledge-reference-extraction.md:65-68`, `:174-178`. |
| P7 | **levé** | Famille récurrente : le dépôt canonique d’une référence n’est pas défini uniformément. | L’exemple place désormais la règle dans une fiche `reference` du dépôt CRM et utilise des liens `feature://` : `.ai/workflows/business-knowledge.md:944-983`. |
| P8 | **levé** | Famille récurrente : le dépôt canonique d’une référence n’est pas contrôlé uniformément. | La consigne générale vise maintenant le dépôt du code : `.ai/workflows/business-knowledge.md:373-380`. Le test refuse les anciennes formulations : `tests/unit/test-business-knowledge-pointers.sh:159-184`. |
| P9 | **levé** | Famille récurrente : une source de vérité n’est pas vérifiée uniformément lorsque plusieurs dépôts portent la règle. | Le scénario multi-implémentations non couvert arrête désormais le cadrage : `.ai/workflows/business-knowledge.md:131-133`, `.docs/features/workflow/knowledge-business-rule-links.md:257-259`. |
| P10, ancien N1 | **non levé** | Famille récurrente : l’autorité et la vérification d’une source de vérité ne sont pas définies uniformément. | Voir le constat métier ci-dessous. |

## Métier — P10 non levé

- **Sévérité :** blocker.
- **Famille récurrente :** l’autorité et la vérification d’une source de vérité ne sont pas définies uniformément.
- **Preuve :** le guide interdit toute campagne depuis une règle héritée du hub et exige sa migration préalable (`.ai/workflows/business-knowledge.md:793-807`). Pourtant, la commande accepte encore explicitement une règle du hub et la considère vérifiée avec `published`, `freshness.status: verified` et une preuve non vide (`.ai/scripts/knowledge.sh:1896-1905`, `:1918-1929`, `:1990-2004`). Le test fonctionnel exige toujours les codes 0 et 2 pour ce parcours (`tests/unit/test-knowledge-copy-campaign.sh:68-115`).
- **Impact :** un appel direct au contrôle peut autoriser le remplacement de copies à partir d’une règle que le contrat interdit comme point de départ. La campagne peut donc encore corriger une règle ou une copie d’après le code sans migration vers la source canonique.
- **Correction attendue :** faire refuser une règle du hub par `copies --check`, avec un code bloquant et une consigne de migration. Aligner l’aide, le champ `reference_verification`, le miroir du script et le test fonctionnel.
- **Validation :** une règle du hub pourtant `published` et `verified` doit être refusée avant tout verdict de fidélité ; seules les fiches canoniques locales ou voisines doivent pouvoir rendre 0 ou 2.

## Standards — nouveau bloquant

### N1 — les fiches `contract` restent une seconde maison des règles

- **Classement :** introduit par la correction.
- **Sévérité :** blocker.
- **Famille récurrente :** le type canonique d’une source de vérité n’est pas défini uniformément.
- **Preuve :** le nouveau contrat affirme que `reference` est la seule maison des règles et impose la migration des règles héritées (`.ai/workflows/business-knowledge.md:123-130`). Quelques lignes plus loin, il autorise encore une fiche `reference` **ou `contract`** à porter directement la règle (`:183-189`). La fiche feature reproduit cette double autorité (`.docs/features/workflow/knowledge-business-rule-links.md:72-87`) et le runtime accepte les deux types (`.ai/scripts/knowledge.sh:1973-1979`).
- **Impact :** une règle peut rester ou être liée dans une fiche `contract` sans suivre le placement, la migration et le cycle de vie désormais imposés aux fiches `reference`. La promesse d’une source canonique unique est donc fausse.
- **Correction attendue :** réserver les règles métier aux fiches `reference`. Traiter les règles portées par `contract` comme héritées à migrer, puis faire refuser leur emploi comme référence de campagne ou nouveau lien.
- **Validation :** tester une fiche `contract` contenant une règle métier : le lien ou la campagne doit être refusé avec une consigne de migration vers `reference`.

## Vérifications

- `git diff --cached --check` passe.
- `bash -n tests/unit/test-business-knowledge-pointers.sh` passe.
- Le guide et son miroir ont la même empreinte après substitution de `{{ docs_root }}`.
- Le test documentaire franchit les assertions modifiées, puis échoue à `tests/unit/test-business-knowledge-pointers.sh:243` parce que le bac à sable interdit `mktemp`.
- `review-level.sh --staged` échoue pour la même limite environnementale.
- `knowledge copies --help` confirme que les règles du hub restent acceptées et déclarées vérifiables.
- L’état Git final est inchangé. **Lecture terminée**, sans modification durable.

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction` et `workflow/knowledge-rule-copy-campaign` ; guide métier et miroir ; contrôle `.ai/scripts/knowledge.sh` ; tests Shell ; rapports de revue indexés ; commandes Git ciblées, contrôle de syntaxe, contrôle de format, comparaison d’empreintes et aide réelle de `knowledge copies`.

VERDICT: blocked