# Index de l'agent (version simplifiée du Pack A)

Au démarrage, lis uniquement ceci :

- la demande de l'utilisateur ;
- ce fichier ;
- le résultat de `git status --short` ;
- les fichiers de code les plus proches de la demande, trouvés avec `grep -rn`.

Ne lis rien d'autre par défaut : pas de diff complet, pas de sortie de commande non bornée.

Quand lire une fiche feature :

- avant de modifier un fichier du projet, lance `bash scripts/aic.sh document-feature <chemin>` ;
- si aucune fiche ne couvre le chemin et que tu prépares un `feat:`, crée la fiche d'abord.

Quand lire `.ai/quality-gate.md` : uniquement avant de déclarer la tâche terminée ou de proposer un commit.

Pour savoir où en est le travail : `bash scripts/aic.sh status`.
Scopes de ce kit : `back` (le dossier `app/` et ses tests).
