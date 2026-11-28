---
delta: sha256:91a713fd1fa2f2736dcc8a2a1d7b7f487afc54bee6cbbe29af8a911e9ab8684d
base:
head:
reviewer: codex
verdict: go avec réserves
source: adverse-review
level: standard
mode: staged
crossed: yes
model: gpt-5.6-sol
effort: high
previous_delta: sha256:e9545aee09bd38ad916e39fa28bd4143fd744d5e92547999d1270ed2805b292a
---
**Go avec réserves.** Les cinq constats précédents sont levés. La relecture du delta entier révèle toutefois deux nouveaux constats majeurs. Aucun nouveau `blocker` n’est prouvé.

Reviewer effectif : Codex, reviewer délégué, sans délégation. Niveau estimé : `standard`, car le delta documentaire dépasse le seuil de 40 lignes. Le calcul automatique échoue faute de fichiers temporaires.

## Vérification de la revue précédente

- **P1 — levé, major.** V7c fournit désormais les cinq variables nécessaires et le titre préfixé : `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:52`. **famille récurrente : les scénarios d’ouverture de PR doivent décrire toutes leurs entrées.**

- **P2 — levé, major.** Les signatures sont maintenant écrites dans des copies jetables et l’intégrité des projets réels doit être vérifiée : `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:33-38`. **famille récurrente : la frontière de lecture seule doit être explicite et vérifiable.** Le nouveau constat N2 porte sur l’exécutabilité de cette copie, pas sur la frontière restaurée.

- **P3 — levé, major.** Le passage utilisant `--open=` est explicitement historique et indique son remplacement depuis le lot 9 : `.docs/features/workflow/aic-dev-chantier-autonome.md:389-392`. Les autres occurrences normatives annoncent son refus, notamment aux lignes 554 et 774. **famille récurrente : la fiche canonique ne doit pas conserver de procédure contradictoire.**

- **P4 — levé, major.** V5 fixe désormais les tailles, les limites de 5 et 30 secondes et la décision en cas de dépassement : `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:46`. **famille récurrente : un niveau ne peut être déclaré vert sans critère objectif.**

- **P5 — levé, minor.** Les lignes `base:` et `head:` ne contiennent plus d’espace final dans les deux preuves, notamment `.docs/features/workflow/knowledge-rule-copy-campaign/review/2026-11-28-plans-validation.md:3-4`. `git diff --cached --check` est vert. **famille récurrente : les preuves de revue doivent passer le contrôle de formatage.**

## Standards

### N1. La vérification de la preuve « non abouti » peut produire un faux vert

- **Sévérité :** major
- **Preuve :** V7b appelle `check-review-evidence.sh --staged` sans fiche ciblée ni `--require-delta` dans `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:51`. Sur un index vide, le contrôle rend immédiatement `ok reason=delta-vide` sans lire la preuve, selon `.ai/scripts/check-review-evidence.sh:189-193`. Ce faux vert est explicitement reproduit dans `tests/unit/test-check-review-evidence.sh:323-346`. Sans fiche ciblée, le script recherche en outre les preuves dans toutes les features : `.ai/scripts/check-review-evidence.sh:201-204`. La procédure de livraison exige bien `--staged --require-delta` dans `.ai/workflows/dev.md:106`.
- **Impact :** V7b peut être déclaré vert sans vérifier la preuve « non abouti », ou à partir d’une preuve trouvée dans un autre dossier.
- **Correction attendue :** indexer le delta exact, appeler `check-review-evidence.sh workflow/aic-dev-chantier-autonome --staged --require-delta`, puis contrôler que la sortie nomme la preuve et le verdict attendus.
- **Validation :** vérifier qu’un index vide rend `reason=delta-vide-interdit`, qu’une preuve étrangère ne passe pas et que seule la preuve du delta indexé est acceptée avec `AI_CONTEXT_DEV_UNATTENDED=1` et `AIC_PR_DRAFT=1`.
- **famille récurrente : les scénarios de validation doivent décrire toutes les préconditions et options empêchant un faux vert.**

### N2. La copie jetable n’est pas préparée pour permettre `copier update`

- **Sévérité :** major
- **Preuve :** le plan prévoit de copier seulement les fichiers de contexte, de lancer `git init`, puis `copier update` vers `main`, sans commit initial, sans garantir `.copier-answers.yml` et sans recréer `.ai/neighbors.local` : `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:33-38`. Or `copier update` refuse un arbre sale et exige les métadonnées Copier : `docs/upgrading.md:213`, `:225-242`. La procédure jetable vérifiée réalise explicitement `git init`, `git add` et `git commit` avant l’update : `docs/upgrading.md:443-452`. Enfin, un clone neuf ne contient pas `.ai/neighbors.local` selon `.docs/features/workflow/knowledge-business-rule-links.md:300-302`, alors que l’inventaire échoue si le dépôt voisin n’est pas indiqué : `.docs/features/workflow/knowledge-rule-copy-campaign.md:165-170`.
- **Impact :** le niveau 2 peut s’arrêter avant V1, ou V2 peut échouer sans atteindre la mesure recherchée. Le plan corrigé protège les projets réels, mais reste inexécutable tel qu’écrit.
- **Correction attendue :** préciser la copie de `.copier-answers.yml`, créer un commit de référence propre, puis recréer dans la copie consommatrice un `.ai/neighbors.local` pointant vers la copie jetable du dépôt voisin.
- **Validation :** vérifier un état Git propre avant `copier update`, son code de sortie nul, puis l’exécution de `knowledge copies` à travers le voisin jetable. Les empreintes des projets réels doivent rester inchangées.
- **famille récurrente : les scénarios de validation doivent décrire toutes les préconditions et options empêchant un faux vert.**

Les 19 fichiers de tests cités existent. Aucun test dynamique n’a été relancé. `review-delta.sh`, `features-for-path.sh` et `review-level.sh` n’ont pas pu créer leurs fichiers temporaires dans le bac à sable. L’état Git final est identique à l’état initial.

État : **Lecture terminée**.

Sources : les trois fiches workflow et leurs plans staged ; les deux preuves staged ; `.ai/review/application-review.md`, `common.md`, `smells.md`, `business.md`, `documentation.md` ; `.ai/scripts/check-review-evidence.sh`, `.ai/scripts/review-level.sh`, `.ai/workflows/dev.md`, `docs/upgrading.md`, `tests/smoke-test.sh`, `tests/unit/test-check-review-evidence.sh` ; commandes `git status --short`, différences staged ciblées, `git diff --cached --numstat`, `git diff --cached --check`, recherche des tests cités et tentatives des scripts de revue.

VERDICT: go avec réserves