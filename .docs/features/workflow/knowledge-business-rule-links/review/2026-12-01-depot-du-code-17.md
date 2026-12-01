---
delta: sha256:d2e67224b2af84fd1230d2844f0cf65390377ae524482504425774fa436146cf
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
duration_s: 199
previous_delta: sha256:7c2b5e3cea1ef6df6f0a3a9157e0f07a5de22eca2b477f412671c3b99393a710
---
**Décision : blocked.** La procédure est corrigée, mais la validation exigée au passage précédent manque toujours.

Reviewer effectif : Codex. Niveau de revue : risqué (`risky`). Lecture seule, sans sous-agent.

## Vérification précédente

### P1 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** la source canonique et le cycle de vie des règles du hub doivent rester cohérents.
- **Preuve :** `knowledge publish` refuse `business_rule` avant toute écriture (`.ai/scripts/knowledge.sh:1379-1384`). Le test couvre la simulation, `--apply`, l’absence de fichier et les autres types (`tests/unit/test-knowledge-business-links.sh:182-199`). Les deux appels directs ont rendu le code 1.
- **Impact :** aucune nouvelle règle métier ne peut être créée dans le hub.
- **Correction attendue :** aucune.
- **Validation :** refus direct confirmé dans les deux modes ; runtime et miroir identiques.

### P2 — non levé

- **Sévérité :** blocker.
- **Famille récurrente :** la migration des règles héritées du hub doit être décrite et validée de bout en bout.
- **Preuve :** la procédure remplace désormais explicitement `knowledge://<projet>/<id>` par `feature://reference/<id>`, conserve la relation d’une proposition, met à jour les autres consommateurs et retarde le retrait de l’ancienne entrée (`.ai/workflows/business-knowledge.md:529-546`). Cependant, la fiche reconnaît que le scénario complet demandé n’a pas été ajouté (`.docs/features/workflow/knowledge-business-rule-links.md:539-540`). Les contrôles ajoutés vérifient seulement la présence de formulations documentaires (`tests/unit/test-business-knowledge-pointers.sh:186-192`).
- **Impact :** aucune validation ne protège le parcours central : proposition vers le hub, création de la référence, passage à `knowledge_applies`, remplacement de tous les liens, puis retrait contrôlé de l’entrée historique.
- **Correction attendue :** ajouter ce scénario complet, avec conservation de la relation pendant la migration et interdiction du retrait tant qu’un lien historique subsiste.
- **Validation :** exécuter le scénario sur un corpus jetable et vérifier chaque transition ainsi que l’absence finale de liens `knowledge://` vers l’entrée retirée.

Aucun nouveau constat bloquant distinct n’a été trouvé.

## Standards

### N1 — des descriptions affirment encore que la publication est inchangée

- **Sévérité :** minor.
- **Famille récurrente :** le cycle des règles héritées du hub n’est pas documenté uniformément.
- **Preuve :** l’historique affirme que la publication du hub est inchangée (`.docs/features/workflow/knowledge-publish-search-link.md:322`), alors que le runtime refuse maintenant tout `business_rule` (`.ai/scripts/knowledge.sh:1382-1383`). L’en-tête du test décrit encore une « publication d’une règle sans preuve » (`tests/unit/test-knowledge-business-links.sh:3-5`), tandis que le test vérifie désormais son refus (`:182-199`).
- **Impact :** les mainteneurs peuvent croire que seule la campagne de copies a changé et conserver un modèle de publication supprimé.
- **Correction attendue :** indiquer explicitement que la recherche et les liens restent compatibles, mais que la publication d’une règle métier est désormais refusée ; aligner l’en-tête du test.
- **Validation :** rechercher les descriptions de l’ancien comportement, puis relancer le test des liens métier.

## Vérifications

- `git diff --cached --check` passe.
- La syntaxe Bash du runtime, du miroir, du corpus et des trois tests ciblés passe.
- Le runtime correspond exactement à son miroir. Le guide correspond à son miroir après rendu de `{{ docs_root }}`.
- ShellCheck ne signale aucune erreur, seulement des avis informatifs ou de style.
- Les tests fonctionnels, le calcul officiel d’empreinte et le niveau automatisé n’ont pas pu créer leurs fichiers temporaires dans le bac à sable en lecture seule.
- L’état Git final est inchangé. **Lecture terminée.**

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction`, `workflow/knowledge-publish-search-link` et `workflow/knowledge-rule-copy-campaign` ; guide métier ; runtime et miroirs ; corpus et tests staged ; commandes de syntaxe, comparaison, ShellCheck, refus directs, contrôle du diff et état Git.

VERDICT: blocked