---
delta: sha256:1f57d93cba6f7306f0d16ed3b6c505f78d29526516ad1fa93a0e312c32de5889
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
duration_s: 170
---
⛔ **Bloqué** — Le comportement central reste non vérifiable depuis la doc feature qui porte `check-links`.

### Métier

- **Sévérité : blocker.** **Preuve :** la fiche porteuse décrit seulement `knowledge.links_strict` et affirme que la configuration partagée ne conserve que ce réglage (`.docs/features/workflow/knowledge-business-rule-links.md:352-373`), alors que le code modifie aussi `copies_strict` et `reviews_strict` (`.ai/scripts/knowledge.sh:1416-1434`). La fiche staged mentionne ce comportement uniquement dans son historique (`.docs/features/workflow/knowledge-publish-search-link.md:333-338`), pas dans ses sections Contrats ou Validation (`:135-209`). **Impact :** non vérifiable depuis la doc feature ; le comportement central des trois réglages ne possède pas de contrat cohérent. **Correction attendue :** documenter dans la fiche porteuse les trois réglages, l’arrêt sur configuration illisible, le code de sortie et l’erreur JSON, puis aligner sa validation. **Validation :** relire le delta contre les sections Contrats et Validation mises à jour, puis lancer le contrôle strict de cette fiche.

### Standards

- **Sévérité : minor.** **Preuve :** le worklog promet le code de sortie 1 (`.docs/features/workflow/knowledge-publish-search-link.worklog.md:70-74`), mais les tests vérifient seulement un code non nul pour les trois réglages (`tests/unit/test-knowledge-workflow.sh:463-478`). **Impact :** une régression vers un autre code d’erreur satisferait encore les tests, malgré le contrat public annoncé. **Correction attendue :** vérifier explicitement le code 1 pour chaque réglage illisible. **Validation :** exécuter `bash tests/unit/test-knowledge-workflow.sh` et confirmer les trois codes exacts.

Reviewer effectif : Codex, sans sous-délégation. Syntaxe Bash et `git diff --cached --check` réussis ; le test unitaire n’a pas pu être rejoué, car le bac à sable en lecture seule interdit la création de son dossier temporaire.

Sources : fiches `workflow/knowledge-publish-search-link` et `workflow/knowledge-business-rule-links` ; code et tests staged cités ci-dessus ; commandes `bash -n`, `git diff --cached --check`, recherche ciblée des appelants et des lectures similaires. Lecture terminée, sans modification du dépôt.

VERDICT: blocked
