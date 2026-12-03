---
delta: sha256:450d8787cbd6aacc74e4915738f20d8515dee4a6d8052a5478a3a2296a44d8a1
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
duration_s: 197
---
**Décision : blocked.** Le contrat central de rédaction n’est pas vérifiable depuis la fiche feature.

Reviewer effectif : Codex délégué. Niveau de revue : `risky`, car la fiche couvrante déclare un contrat lié aux données (`.docs/features/workflow/knowledge-business-rule-links.md:43`).

### Métier

1. **Sévérité : blocker**
   - **Preuve :** les sections Objectif, Comportement attendu, Contrats et Validation ne décrivent pas la nouvelle règle (`.docs/features/workflow/knowledge-reference-extraction.md:63`, `:256`, `:270`, `:308`). Elle apparaît seulement dans l’historique (`:387`).
   - **Impact :** non vérifiable depuis la doc feature. Aucun critère normatif ne permet de décider si une référence respecte le comportement livré.
   - **Correction attendue :** intégrer les exigences de rédaction dans le périmètre, le contrat et la validation de la fiche.
   - **Validation :** relire ces sections contre le guide, puis exécuter le contrôle strict de la fiche et le test documentaire ciblé.

### Standards

2. **Sévérité : major**
   - **Preuve :** le guide impose de placer plusieurs exceptions dans un tableau (`.ai/workflows/business-knowledge.md:423`), tout en maintenant les titres existants et la section séparée `## Exceptions` (`:452`, `:464`).
   - **Impact :** un auteur ne sait pas si le tableau doit être placé sous `## Règle` ou sous `## Exceptions`, ni si les exceptions doivent être dupliquées.
   - **Correction attendue :** préciser la responsabilité de chaque section et ajouter un exemple comportant plusieurs exceptions.
   - **Validation :** vérifier une référence d’exemple avec deux exceptions et confirmer qu’elle respecte la structure attendue sans duplication.

3. **Sévérité : major**
   - **Preuve :** le test dédié vérifie plusieurs sections du guide et leurs miroirs, mais pas la nouvelle section « Rédaction » (`tests/unit/test-business-knowledge-pointers.sh:22`). La validation de la fiche ne prévoit aucun contrôle de ce nouveau contrat (`.docs/features/workflow/knowledge-reference-extraction.md:308`).
   - **Impact :** la section ou une de ses règles peut disparaître du guide ou de son modèle sans échec automatisé.
   - **Correction attendue :** ajouter des assertions sur la présence de la section, ses règles essentielles et l’identité entre guide et modèle.
   - **Validation :** exécuter `tests/unit/test-business-knowledge-pointers.sh`, avec un cas négatif supprimant une exigence.

4. **Sévérité : minor**
   - **Preuve :** la fiche publie une mesure de 111 fiches, 11 tableaux et 686 lignes dépassant 400 caractères (`.docs/features/workflow/knowledge-reference-extraction.md:387`). Le corpus courant des fiches de premier niveau donne respectivement 112, 11 et 723.
   - **Impact :** le constat de départ n’est ni reproductible ni fidèle au corpus staged.
   - **Correction attendue :** définir précisément le corpus, consigner la commande et remplacer les valeurs par une mesure fraîche.
   - **Validation :** relancer la commande documentée après la dernière modification.

Le contrôle `git diff --staged --check` passe et les blocs ajoutés au guide et à son modèle ont la même empreinte. Les contrôles nécessitant des fichiers temporaires n’ont pas pu s’exécuter dans le bac à sable en lecture seule.

Sources : fiches `workflow/knowledge-reference-extraction` et `workflow/knowledge-business-rule-links` ; règles `.ai/review/application-review.md`, `common.md`, `smells.md`, `business.md` et `documentation.md` ; diffs staged ciblés ; commandes `git diff --staged --check`, mesures `rg` et `awk`, comparaison par empreinte. Aucun sous-agent lancé.

VERDICT: blocked