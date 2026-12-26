# Worklog — core/noyau-et-modules

## 2026-12-26 — création et livraison

- Demande de Huy du 2026-12-25 : « On peut enchaîner. Autant tout faire pour parfaitionner ai_context ».
- Essai préalable : retirer un module par `copier update` supprime ses fichiers sous Git, y compris depuis une version
  sans la question `modules`. Copier rejoue l'ancien gabarit avec les nouvelles exclusions : chacune teste donc
  `modules is defined`.
- Taille d'un rendu : noyau 92 fichiers et 880 Ko sous `.ai/` ; tout, 193 fichiers et 1 565 Ko.
- Copie d'un projet réel en v2.1.1 : tout garder modifie 14 fichiers et en ajoute 3 ; noyau seul en retire 99. Aucun `.rej`,
  contrôles bloquants de `aic.sh ship` réussis.
- HANDOFF du lot, from_scope: core ; to_scope: workflow (`agent-behavior`, `aic-dev-skill`, `intentional-skills`),
  quality (`review-evidence-gate`, `smoke-test`), product (`readme-positioning`) ; status: accepté (même demande) ;
  pending: essai TFVC réel et session d'agent réelle ; risks: consigne utile sortie de la page.

## 2026-12-26 — relecture par un second agent, défauts corrigés

- Relecture du même fournisseur, dans un contexte neuf, sans preuve déposée : `adverse-review.sh` ne peut pas tourner ici
  (`ADVERSE_REVIEW: fallback reason=erreur-appel`, Claude Code non connecté dans le conteneur, Codex absent).
- `regles` sans `procedures` : lien mort dans `quality.md`, donc `aic.sh ship` en échec. Lien conditionnel ; le test lance
  maintenant `ship` sur chaque installation partielle.
- Procédure TFVC : l'extraction des fichiers supprimés empêchait leur retrait. `--diff-filter=d` ajouté et testé.
- `aic-ship`, `quality-gate` et `feature-done` ignoraient `sans-module` et auraient refusé toute livraison sans relectures.
- `modules --prune` vidait un dossier de skill entier : la liste nomme maintenant chaque fichier, un ajout du projet reste.
- Renvois du noyau vers des fichiers absents (`aic.sh status`, `README_AI_CONTEXT.md`) corrigés.
- Suite complète jouée avant ces corrections : 152 fichiers sur 161 réussis. Les 9 autres supposaient tous les modules, ou
  l'ancienne page ; ils ont été adaptés, puis relancés un par un avec succès.
- Un contrôle a été retiré : `test-task-completion-states.sh` ne cherche plus les trois états de fin de tâche dans
  `.ai/index.md`, parce que la nouvelle page ne les porte pas. Il les vérifie toujours dans `AGENTS.md`, le rappel de tour,
  `QUALITY_GATE.md` et les procédures.

## 2026-12-26 — préparation de la 3.0.0, procédure TFVC corrigée

- Huy demande de sortir la 3.0.0 (« Déploie la v3.0 ») avant les essais bobv2, Windows et agent réel, qui restent à faire.
- Défaut trouvé en répétant la mise à jour vers `main` : la liste à extraire (`git diff HEAD`) ignore les fichiers nouveaux et
  la procédure ne citait pas `tf add`. Fichiers oubliés : 3 depuis la v2.1.1, 11 depuis la v1.19.0. `rsync` manque sous Git Bash.
- Correction : deux listes (modifiés, nouveaux), `tf checkout` ou `tf add` fichier par fichier, copie par `cp`. Le test joue
  le bloc de `docs/upgrading.md` lui-même sur des fichiers en lecture seule et compare fichiers changés et changements en attente.
- Hypothèse non corrigée : Git Bash peut transformer `/recursive` en chemin dans `_vcs.sh` (`tf status /recursive`) et rendre
  une liste vide sans erreur. À vérifier sous Windows ; signalé dans `MIGRATION.md`.
