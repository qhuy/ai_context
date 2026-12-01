---
delta: sha256:7c2b5e3cea1ef6df6f0a3a9157e0f07a5de22eca2b477f412671c3b99393a710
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
duration_s: 236
previous_delta: sha256:9b02ee57bd6e62c45ce091351135f9e13df2017958f3ffaf6d94d5e26f9d3112
---
**Décision : blocked.** Le refus de créer une règle métier dans le hub est corrigé. En revanche, la migration d’une règle héritée ne traite toujours pas explicitement les liens `knowledge://` existants.

Reviewer effectif : Codex, en lecture seule, sans sous-agent.

## Vérification précédente

### P1 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** la source canonique et le cycle de vie des règles du hub doivent rester cohérents.
- **Preuve :** `knowledge publish` refuse désormais `business_rule` avant toute création, en simulation comme avec `--apply` (`.ai/scripts/knowledge.sh:1379-1384`). Le test vérifie les deux modes, l’absence de fichier et la non-régression des autres types (`tests/unit/test-knowledge-business-links.sh:182-199`).
- **Impact :** la commande ne peut plus créer une nouvelle règle dans le hub.
- **Correction attendue :** aucune pour ce constat.
- **Validation :** les deux appels directs ont rendu le code 1 avec la consigne de créer une fiche `reference`. Le test fonctionnel complet reste indisponible dans le bac à sable.

### P2 — non levé

- **Sévérité :** blocker.
- **Famille récurrente :** la source canonique et le cycle de vie des règles du hub ne sont pas décrits uniformément.
- **Preuve :** le cycle indique maintenant qu’une règle héritée est migrée et que le lien vise la nouvelle fiche (`.ai/workflows/business-knowledge.md:627-638`). Cependant, la procédure appelée pour cette migration cite explicitement le hub comme source possible (`.ai/workflows/business-knowledge.md:510-516`), puis ne prévoit de remplacer localement qu’un ancien lien `feature://<autre-dépôt>/…` (`:518-530`). Elle ne décrit pas le remplacement du lien `knowledge://<projet>/<id>` pourtant utilisé par les propositions héritées (`.docs/features/workflow/knowledge-business-rule-links.md:282-291`).
- **Impact :** une feature portant `knowledge_proposes` vers le hub n’a toujours pas de parcours complet pour remplacer ce lien avant le retrait de l’ancienne entrée. Le comportement central est **non vérifiable depuis la doc feature**.
- **Correction attendue :** préciser que la migration remplace aussi `knowledge://<projet>/<id>` par `feature://reference/<id>` dans le dépôt du code, puis par `feature://<dépôt>/reference/<id>` chez les autres consommateurs. L’ancienne entrée ne doit être retirée qu’après disparition de ces deux formes de liens.
- **Validation :** ajouter le scénario demandé lors de la revue précédente : proposition vers une règle du hub, création de la référence, mise à jour vers `knowledge_applies`, remplacement de tous les liens et retrait contrôlé de l’entrée historique.

Aucun nouveau constat bloquant distinct n’a été trouvé.

## Standards

### N1 — les descriptions de validation protègent encore l’ancien comportement

- **Sévérité :** minor.
- **Famille récurrente :** le cycle des règles héritées du hub n’est pas documenté uniformément.
- **Preuve :** le contrat du corpus affirme encore que la règle du hub vérifiée permet les codes 0 et 2 (`tests/fixtures/knowledge-copies-corpus.sh:90-106`), alors que le runtime lui ajoute toujours `hub_rule_to_migrate` (`.ai/scripts/knowledge.sh:1896-1908`) et que le test courant attend le code 3 (`tests/unit/test-knowledge-copy-campaign.sh:90-124`). La section Validation de la fiche mentionne encore une « publication sans preuve » au lieu du nouveau refus (`.docs/features/workflow/knowledge-business-rule-links.md:385-395`).
- **Impact :** les mainteneurs peuvent interpréter le corpus et le plan de test selon un comportement désormais supprimé.
- **Correction attendue :** aligner le commentaire et le tableau du corpus, puis décrire dans la fiche le refus de `business_rule` et la migration obligatoire.
- **Validation :** rechercher les anciennes attentes, puis relancer les tests métier et de campagne.

## Vérifications

- `git diff --cached --check` passe.
- La syntaxe Bash du runtime, de son miroir et des trois tests ciblés passe.
- Le runtime correspond exactement à son miroir. Le guide correspond aussi à son miroir après rendu de `{{ docs_root }}`.
- Les tests fonctionnels et les outils de revue n’ont pas pu créer leurs fichiers temporaires dans le bac à sable en lecture seule ; aucun succès complet n’est revendiqué.
- L’état Git final est inchangé. **Lecture terminée.**

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction` et `workflow/knowledge-rule-copy-campaign` ; guide métier ; runtime et miroirs ; corpus et tests staged ; commandes de syntaxe, comparaison d’empreintes, refus directs, contrôle du diff et état Git.

VERDICT: blocked