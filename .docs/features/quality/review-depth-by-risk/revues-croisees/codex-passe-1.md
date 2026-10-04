# Revue croisée Codex — v1.9.0, passe 1 — 2026-10-04 (gpt-6-astra, lecture seule)

VERDICT: blocked — plusieurs chemins permettent d’abaisser la revue exigée malgré un signal de risque.

1. **Sévérité : blocker — signaux YAML ignorés.**  
   **Preuve :** [_lib.sh:671](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/scripts/_lib.sh:671), [_lib.sh:475](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/scripts/_lib.sh:475), [review-level.sh:260](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/scripts/review-level.sh:260).  
   **Impact :** reproduit en mémoire : `api_contract: true # commentaire` devient `true#commentaire`, donc ne déclenche pas `risky`. Une section `review: # politique` est ignorée ; un commentaire après un glob reste incorporé au motif.  
   **Correction attendue :** lire correctement ces formes YAML ou refuser explicitement les formes non prises en charge.  
   **Validation :** couvrir commentaires, booléens, listes et erreurs de lecture ; aucun signal illisible ne doit devenir une absence de risque.

2. **Sévérité : blocker — un maillage incomplet peut passer silencieusement.**  
   **Preuve :** [review-level.sh:233](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/scripts/review-level.sh:233), [build-feature-index.sh:491](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/scripts/build-feature-index.sh:491).  
   **Impact :** le constructeur ignore les fiches illisibles ; le nouveau calcul masque ses avertissements et accepte son index partiel. La compilation d’un index non JSON rend également **0**, vérifié directement. Une fiche contractuelle peut disparaître du calcul.  
   **Correction attendue :** exiger un index complet et valide ; propager les erreurs de construction, compilation et recherche.  
   **Validation :** fiche malformée, index corrompu et erreur du matcher doivent produire `error`, jamais `standard` ou `trivial`.

3. **Sévérité : blocker — les métadonnées ne suivent pas le périmètre relu.**  
   **Preuve :** [review-level.sh:233](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/scripts/review-level.sh:233), [review-level.sh:252](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/scripts/review-level.sh:252).  
   **Impact :** `--staged` et `--base/--head` bornent le delta, mais les fiches sont reconstruites et lues depuis le disque courant. Désactiver un indicateur contractuel sans indexer cette modification peut abaisser le niveau du code indexé.  
   **Correction attendue :** lire les métadonnées correspondant au périmètre et conserver les signaux pertinents de sa base.  
   **Validation :** fiche contractuelle dans l’index, version non indexée sans indicateur : le delta indexé doit rester `risky`.

4. **Sévérité : major — certains fichiers sensibles du template échappent aux motifs.**  
   **Preuve :** [review-level.sh:161](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/scripts/review-level.sh:161).  
   **Impact :** les expressions reconnaissent `db/init.sql` et `deploy/server.pem`, mais pas leurs sources `.sql.jinja` et `.pem.jinja`. Reproduit avec les expressions du script. Sans autre signal, ces sources restent `standard`.  
   **Correction attendue :** appliquer les motifs au chemin rendu des sources Copier.  
   **Validation :** comparer les niveaux des fichiers sensibles et de leurs équivalents sous `template/`.

5. **Sévérité : major — un seuil numérique accepté neutralise le contrôle de volume.**  
   **Preuve :** [review-level.sh:90](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/scripts/review-level.sh:90), [review-level.sh:277](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/scripts/review-level.sh:277).  
   **Impact :** `trivial_max_lines: 08` passe la validation, puis provoque une erreur arithmétique Bash. La condition échoue et une documentation de 41 lignes tombe dans `trivial` ; reproduit sous Bash 3.2.  
   **Correction attendue :** normaliser en décimal et borner la valeur, ou refuser cette représentation.  
   **Validation :** tester `08`, `010` et les dépassements numériques.

6. **Sévérité : major — l’arrêt peut indexer une discussion contenant un secret.**  
   **Preuve :** [dev.md:220](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/workflows/dev.md:220), [dev.md:261](/Users/huy/Documents/Perso/ai_context.worktrees/review-depth/.ai/workflows/dev.md:261).  
   **Impact :** la discussion est copiée avant son scan ; une détection déclenche le cas D, qui exécute ensuite `git add -A`. L’export refusé entre dans l’index tout en étant exclu de l’empreinte. Aucun push automatique n’est démontré.  
   **Correction attendue :** scanner discussion et preuve hors dépôt avant leur copie.  
   **Validation :** après détection d’un secret synthétique, aucun export ne doit apparaître dans le dépôt ou l’index.

Reviewer adverse : Codex. Aucun défaut concret supplémentaire retenu sur `--reuse` ou la table niveau/source. Syntaxe Bash 3.2, syntaxe Jinja et concordance des miroirs vérifiées. Les tests unitaires ne démarrent pas : `mktemp` est interdit par le bac à sable. Aucun fichier modifié.