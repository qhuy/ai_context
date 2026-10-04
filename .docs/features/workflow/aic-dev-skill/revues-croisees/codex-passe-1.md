# Revue croisée Codex — passe 1 — 2026-10-04 (gpt-6-astra, lecture seule)

VERDICT: blocked — le chemin d’arrêt permet de committer et pousser un delta sans revue valide ; la reprise peut ensuite exclure ce code de la preuve finale.

1. **Sévérité : haute — le cas D contourne la revue.**  
   **Preuve :** [dev.md:189](/Users/huy/Documents/Perso/ai_context.worktrees/aic-dev-skill/.ai/workflows/dev.md:189) prescrit commit et push après le seul contrôle de fraîcheur, contrairement à `.agents/skills/aic-ship/workflow.md:17`.  
   **Impact :** une issue `blocked`, une panne d’agent ou une gate rouge peut conduire à pousser du code non validé.  
   **Correction attendue :** conserver localement le travail sans preuve valide, ou définir explicitement une exception de sauvegarde compatible avec le plancher.  
   **Validation :** simuler chaque issue bloquante et vérifier qu’aucun commit/push non autorisé par ce contrat ne survient.

2. **Sévérité : haute — la reprise perd le périmètre initial.**  
   **Preuve :** [dev.md:205](/Users/huy/Documents/Perso/ai_context.worktrees/aic-dev-skill/.ai/workflows/dev.md:205), après le commit de sauvegarde de la ligne 189 ; `delta-fingerprint.sh:119` calcule seulement `--cached`.  
   **Impact :** relancer le même débat retrouve une empreinte différente ou vide ; ouvrir un nouveau débat ne joint que les corrections non commitées, laissant le code sauvegardé hors de la preuve.  
   **Correction attendue :** conserver une base immuable et couvrir tout le changement destiné à la PR lors de chaque reprise.  
   **Validation :** arrêter après implémentation, sauvegarder, reprendre avec une correction et vérifier que la revue couvre aussi le premier commit.

3. **Sévérité : haute — une contradiction de verdict peut être masquée.**  
   **Preuve :** [dev.md:151](/Users/huy/Documents/Perso/ai_context.worktrees/aic-dev-skill/.ai/workflows/dev.md:151) demande de reformuler un `VERDICT:` contradictoire ; `check-review-evidence.sh:206` le rejette précisément pour cette contradiction.  
   **Impact :** l’export peut rendre acceptable une preuve que le contrôle devait refuser.  
   **Correction attendue :** préserver le texte et bloquer toute contradiction jusqu’à résolution par une nouvelle revue.  
   **Validation :** fournir une décision contenant `VERDICT: blocked` avec un en-tête `go` ; l’export doit échouer sans réécriture.

4. **Sévérité : haute — le diff brut peut exporter un secret supprimé.**  
   **Preuve :** [dev.md:91](/Users/huy/Documents/Perso/ai_context.worktrees/aic-dev-skill/.ai/workflows/dev.md:91) joint `git diff --cached` sans étape explicite de filtrage. La neutralisation du cockpit, `lib/ai_debate/creation.py:368`, traite la structure Markdown, pas les secrets.  
   **Impact :** retirer un secret du code le laisse dans les lignes supprimées du diff envoyé au cockpit.  
   **Correction attendue :** contrôler et assainir le contexte avant `new`, ou bloquer sa transmission.  
   **Validation :** supprimer un secret fictif et vérifier son absence dans tous les fichiers transmis.

5. **Sévérité : haute — le dépassement de taille supprime la comparaison.**  
   **Preuve :** [dev.md:91](/Users/huy/Documents/Perso/ai_context.worktrees/aic-dev-skill/.ai/workflows/dev.md:91) remplace tout diff dépassant 120 000 octets par un résumé et la lecture des fichiers courants.  
   **Impact :** les suppressions et l’état antérieur ne sont plus fournis, alors que la procédure précise que les reviewers ne disposent pas de Git. La revue du delta complet n’est plus garantie.  
   **Correction attendue :** fournir des fragments complets ou des instantanés avant/après ; sinon bloquer.  
   **Validation :** dépasser le plafond avec une suppression significative et vérifier qu’elle reste effectivement accessible aux reviewers.

6. **Sévérité : moyenne — l’opt-out vide des arguments n’atteint pas le cockpit.**  
   **Preuve :** [dev.md:38](/Users/huy/Documents/Perso/ai_context.worktrees/aic-dev-skill/.ai/workflows/dev.md:38) interdit de transmettre une option vide, contrairement à l’effet annoncé dans `docs/variables.md:33`. Le cockpit réactive alors `AI_DEBATE_*_ARGS` (`cli.py:58`).  
   **Impact :** un modèle ou des options explicitement désactivés peuvent rester utilisés.  
   **Correction attendue :** distinguer « absent » et « explicitement vide », puis transmettre l’option vide dans ce second cas.  
   **Validation :** test en mémoire confirmé : option absente reprend `-m ancien` ; option vide produit une liste vide.

Syntaxe Bash et miroirs ciblés vérifiés ; 11 skills par arbre. Suites complètes non exécutées : elles nécessitent des écritures interdites par le sandbox. Aucun fichier modifié.