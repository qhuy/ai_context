# Revue croisée Codex — passe 1 — 2026-10-04 (gpt-6-astra, lecture seule)

VERDICT: blocked — plusieurs chemins peuvent autoriser `GO` sans revue valide ou sans tests réellement concluants.

1. **Sévérité : blocker — une erreur Git devient un delta vide.**  
   **Preuve :** `.ai/scripts/delta-fingerprint.sh:94` ignore l’échec du diff, puis retourne `DELTA: empty` ligne 107. **Impact :** une référence inexistante produit `REVIEW_EVIDENCE: ok reason=delta-vide`, code 0. Cas reproduit avec les opérations temporaires neutralisées. **Correction attendue :** vérifier les références et les retours des deux appels à `gd`, y compris ligne 118. **Validation :** référence absente, historique sans ancêtre commun et diff en échec doivent interdire `ok`.

2. **Sévérité : blocker — du code peut être caché dans les dossiers de preuve.**  
   **Preuve :** `.ai/scripts/delta-fingerprint.sh:60` et `:88` excluent tout `features/*/*/review/*`. **Impact :** `review/run.sh` est invisible ; les jokers acceptent aussi des niveaux supplémentaires, confirmé sur `features/a/b/deep/review/nested/run.py`. **Correction attendue :** borner précisément les chemins et les fichiers admissibles ; refuser les fichiers de code dans cet espace réservé. **Validation :** ajouts, modifications, suppressions et changements de mode de fichiers non admissibles doivent modifier l’empreinte ou bloquer.

3. **Sévérité : blocker — le lecteur YAML peut transformer un échec en succès.**  
   **Preuve :** `.ai/scripts/check-baseline-regression.sh:53` utilise `_read_yaml_scalar`, qui supprime tout après `#` dans `.ai/scripts/_lib.sh:1265`, même entre guillemets. **Impact :** reproduction : `full_test_cmd: 'true x#y; false'` devient `true x` ; le retour passe de 1 à 0. **Correction attendue :** décoder correctement la chaîne YAML avant son exécution. **Validation :** couvrir `#`, apostrophes échappées, guillemets doubles et commentaires extérieurs à la chaîne.

4. **Sévérité : major — une suite inexécutable est déclarée préexistante.**  
   **Preuve :** `.ai/scripts/check-baseline-regression.sh:104` puis `:116` classent tout échec de la base en `preexisting` lorsque la branche échoue. **Impact :** une commande absente, un nouveau script de tests absent de la base ou une erreur de préparation permettent de continuer vers `GO`. Cette limite est documentée, mais reste une fausse preuve. **Correction attendue :** distinguer l’impossibilité d’exécuter les tests d’un résultat rouge comparable. **Validation :** branche rouge et base inexécutable ne doivent jamais produire `preexisting`.

5. **Sévérité : major — une preuve incomplète et contradictoire passe.**  
   **Preuve :** `.ai/scripts/check-review-evidence.sh:131` ne contrôle que trois champs et un corps non vide. **Impact :** le lecteur accepte un en-tête sans `base`, `head`, ni `source`, portant `verdict: go`, suivi de `VERDICT: blocked`. Reproduit sur les fonctions et la sélection extraites en mémoire. **Correction attendue :** vérifier les champs obligatoires, leur unicité et la cohérence du verdict explicite. **Validation :** ajouter ces cas aux preuves refusées.

6. **Sévérité : major — la clôture périme elle-même sa preuve.**  
   **Preuve :** `.ai/workflows/feature-done.md:29` vérifie la revue avant de modifier la fiche ligne 34 et le worklog ligne 45. **Impact :** le delta final n’est plus celui validé ; le prochain contrôle devient `stale`, ou la clôture annonce une preuve déjà périmée. **Correction attendue :** préparer les documents finaux avant la revue, puis contrôler le delta final avant clôture. **Validation :** dérouler une clôture complète et vérifier que sa preuve reste valide.

7. **Sévérité : major — l’index temporaire ne neutralise pas les hooks.**  
   **Preuve :** `.ai/scripts/delta-fingerprint.sh:88` lance `git add` avec les hooks actifs ; le manuel Git local, `githooks.5:539`, confirme le déclenchement de `post-index-change` lors de l’écriture de l’index. **Impact :** calculer une empreinte peut exécuter un hook qui modifie le dépôt. **Correction attendue :** neutraliser les hooks pour cette opération interne et préciser les effets des filtres Git. **Validation :** un hook témoin ne doit pas être exécuté par le calcul.

8. **Sévérité : major — une interruption peut laisser le worktree temporaire.**  
   **Preuve :** `.ai/scripts/check-baseline-regression.sh:89` intercepte seulement `EXIT`. Sous Bash 3.2, le test ciblé avec `SIGTERM` n’exécute pas cette fonction de nettoyage. **Impact :** une interruption pendant les tests de base laisse le worktree et son enregistrement Git. **Correction attendue :** gérer les signaux d’arrêt et terminer les processus enfants avant nettoyage. **Validation :** interrompre pendant la suite de base, puis vérifier l’absence de worktree résiduel.

Vérifications réussies : syntaxe Bash 3.2, `shellcheck -S error`, `git diff HEAD --check`, rendu Jinja en mémoire et parité des deltas racine/template et Claude/Codex. Les assertions existantes de `test-adverse-review.sh` sont conservées ; `delta=` précède bien `out=`. Le conditionnement `adoption_mode` reste intact.

Fichiers lus : tous les fichiers du delta recensé par `git status --short`, dont les nouveaux scripts, leurs miroirs, les tests, la fiche et son worklog ; également `AGENTS.md`, `.ai/index.md`, `CONTRIBUTING.md`, les contrats de revue, `_lib.sh` et `_vcs.sh`. Commandes : état Git, statistiques, diffs fichier par fichier, contrôles statiques et reproductions ciblées en mémoire.

Les tests unitaires n’ont pas pu démarrer : le sandbox refuse leur `mktemp`. Aucun fichier du dépôt n’a été modifié.