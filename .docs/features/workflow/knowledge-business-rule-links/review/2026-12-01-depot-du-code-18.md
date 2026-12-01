---
delta: sha256:a7a373856b4dd1371769b7c8f1177565c6be305fa1b565d48f9251e4dd442156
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
duration_s: 184
previous_delta: sha256:d2e67224b2af84fd1230d2844f0cf65390377ae524482504425774fa436146cf
---
**Décision : go avec réserves.** Aucun nouveau défaut bloquant n’est prouvé. La sortie JSON reste toutefois contradictoire avec la consigne d’arrêt destinée aux règles héritées du hub.

Reviewer effectif : Codex, reviewer délégué en lecture seule, sans sous-agent. Niveau `risky` maintenu.

## Vérification précédente

### P1 — levé

- **Sévérité initiale :** blocker.
- **Famille récurrente :** la source canonique et le cycle de vie des règles du hub doivent rester cohérents.
- **Preuve :** la publication refuse `business_rule` avant toute écriture (`.ai/scripts/knowledge.sh:1379-1384`). Le test couvre la simulation, `--apply`, l’absence de fichier et les autres types (`tests/unit/test-knowledge-business-links.sh:183-200`). Les deux appels directs ont rendu le code 1.
- **Impact actuel :** aucun nouveau fichier de règle métier ne peut être publié dans le hub.
- **Correction attendue :** aucune.
- **Validation :** refus confirmé dans les deux modes ; runtime et modèle identiques.

### P2 — levé par retrait explicite du comportement

- **Sévérité initiale :** blocker.
- **Famille récurrente :** la migration des règles héritées du hub doit avoir un comportement unique et vérifiable.
- **Preuve :** la migration complète sort désormais explicitement du périmètre : la fiche impose l’arrêt et une décision utilisateur (`.docs/features/workflow/knowledge-business-rule-links.md:458-464`) et consigne cette décision (`:548`). Le guide bloque aussi la livraison d’une proposition concernée (`.ai/workflows/business-knowledge.md:628-637`) et toute campagne (`:808-812`). Le test exige le code 3 et la consigne d’arrêt (`tests/unit/test-knowledge-copy-campaign.sh:117-125`).
- **Impact actuel :** le parcours non testé de migration n’est plus annoncé comme disponible.
- **Correction attendue :** aucune pour l’ancien scénario ; toute réintroduction devra fournir la procédure et son test complet.
- **Validation :** cohérence vérifiée dans la fiche, le guide, le runtime et les assertions du test. Le test fonctionnel n’a pas pu être exécuté dans le bac à sable.

### P3 — levé, ancien N1

- **Sévérité initiale :** minor.
- **Famille récurrente :** le cycle des règles héritées du hub doit être documenté uniformément.
- **Preuve :** l’historique distingue maintenant la recherche et les liens inchangés du refus de publication (`.docs/features/workflow/knowledge-publish-search-link.md:322`). L’en-tête et le scénario du test décrivent bien ce refus (`tests/unit/test-knowledge-business-links.sh:3-6`, `:183-200`).
- **Impact actuel :** la documentation ne présente plus la publication des règles métier comme inchangée.
- **Correction attendue :** aucune.
- **Validation :** recherche ciblée des anciennes formulations et lecture du scénario corrigé.

## Standards

### C1 — la sortie JSON recommande une migration sans procédure

- **Sévérité :** major.
- **Famille récurrente :** la migration des règles héritées du hub doit avoir un comportement unique et vérifiable.
- **Classement :** introduit par la correction qui remplace la migration par un arrêt.
- **Preuve :** le champ JSON consacré à la prochaine action vaut toujours `migrer la référence` (`.ai/scripts/knowledge.sh:1830-1832`), alors que la sortie texte impose de s’arrêter et de demander à l’utilisateur (`:1849-1850`). Le guide confirme qu’aucune procédure n’existe (`.ai/workflows/business-knowledge.md:808-812`, `:839-845`). Le test verrouille actuellement ces deux instructions différentes (`tests/unit/test-knowledge-copy-campaign.sh:103-105`, `:121-125`).
- **Impact :** un consommateur automatique qui suit uniquement le champ `next` reçoit une action non prise en charge, tandis qu’un lecteur humain reçoit la bonne consigne d’arrêt.
- **Correction attendue :** faire porter au champ JSON la même action que la sortie texte, par exemple « arrêter et demander une procédure », puis aligner le guide et le test.
- **Validation :** vérifier, pour une règle du hub publiée et vérifiée ainsi que pour ses états invalides, que le code reste 3 et que les sorties JSON et texte donnent la même prochaine action.

## Vérifications

- `git diff --cached --check`, la syntaxe Bash et ShellCheck passent.
- Le runtime correspond à son modèle ; le guide correspond aussi à son modèle après rendu de `{{ docs_root }}`.
- Les tests fonctionnels, le calcul officiel d’empreinte et le calcul du niveau n’ont pas pu créer leurs fichiers temporaires dans le bac à sable en lecture seule.
- L’état Git final est inchangé. **Lecture terminée.**

Sources : fiches `workflow/knowledge-business-rule-links`, `workflow/knowledge-reference-extraction`, `workflow/knowledge-publish-search-link` et `workflow/knowledge-rule-copy-campaign` ; guide métier ; runtime, modèles, corpus et tests staged ; commandes de syntaxe, ShellCheck, comparaison des modèles, refus directs, contrôle du diff et état Git.

VERDICT: go avec réserves