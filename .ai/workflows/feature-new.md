# Procédure interne — feature-new

**But** : créer une fiche complète et son journal dans `.docs/features/<scope>/<id>.md`. Documentation seulement, aucun code applicatif.

**Suite** : travail, `.ai/workflows/feature-update.md` au fil du développement, puis `.ai/workflows/feature-done.md`.

Avant de commencer : `.ai/index.md` et `.docs/FEATURE_TEMPLATE.md` lus, un scope unique connu (ambigu → demander), un `id` kebab-case candidat (absent → le proposer depuis le titre).

## Phase 1 — Cadrage

1. Établir `scope`, `id`, `title`, `depends_on` et `touches` (listes vides et globs acceptés).
2. **Une fiche = une intention livrable**, pas un domaine métier.
   - Réutiliser une fiche seulement si l'objectif, le DONE et les validations restent les mêmes ; en créer une nouvelle si le flux, l'acteur, l'API, le contrat, le modèle de données, le risque ou la validation diffère. Plusieurs livrables → conseiller plusieurs fiches.
   - L'id nomme le périmètre engagé, jamais un aspect non couvert, une cause différée ou une piste future : l'exclu va en « Hors périmètre », et en `keywords:` s'il doit être retrouvé.
   - Pas d'id générique : `check-features.sh` signale `passage`, `global`, `misc`, `common`. Une vue globale va dans une doc d'architecture hors `.docs/features/<scope>/`.
   - Exemple OK : `passage-partner-polling`, `passage-client-grpc-retrieval`, `passage-webhook-restitution`, `partner-passage-storage-slimming`, `platform-passage-event-detail`.
3. **Chercher avant de créer** :
   - `features-search.sh --json <mots d'intention>` ; candidats absents ou insuffisants → `docs-search.sh --json --stage features` avec les termes précis, puis `--stage other-docs` ;
   - lire les extraits, puis les fiches utiles ; une erreur ou une sortie partielle ne vaut jamais « aucune fiche » ;
   - une fiche existante couvre le même objectif → proposer de la compléter par `.ai/workflows/feature-update.md` ;
   - vérifier enfin le chemin exact `.docs/features/<scope>/<id>.md` sans lister le dossier. S'il existe → STOP, demander s'il faut l'éditer.
4. **Règles métier** : repérer les règles touchées, retrouver leur référence et choisir la réponse de la fiche (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`). `.ai/workflows/business-knowledge.md`, « Règles métier derrière une intention » puis « Déclarer les règles d'une fiche ». Une fiche qui pose elle-même un seuil, une remise, un délai ou une condition n'est jamais « sans règle métier » : sa référence est à créer d'abord.

## Phase 2 — Proposition avant écriture

**La demande dit de créer la fiche** (« crée la fiche », « écris la fiche ») : elle vaut accord. Passer à la phase 3, en brouillon, sans attendre ; le compte rendu donne l'id, le périmètre retenu et ce qui reste ouvert.

Présenter la synthèse ci-dessous et attendre une validation explicite dans les autres cas, et **toujours** quand une règle métier est nouvelle, modifiée ou ambiguë : une seule question couvre alors la règle et les deux fiches. Une règle déjà écrite dans une référence ou une fiche, et inchangée, s'applique sans question.

```md
Proposition feature :
- Cible : <scope>/<id> — <title>
- Intention livrable : <objectif en 1 phrase>
- Tâches à réaliser :
  1. <tâche logique>
  2. <tâche logique>
- Règles métier : <référence appliquée ou changée ; à créer d'abord : id, dépôt et règle en une phrase ; ou "aucune" et pourquoi>
- Impacts probables : <fichiers/surfaces/docs/checks concernés>
- Risques / points d'attention : <risques ou "aucun identifié">
- Validations prévues : <checks/tests/docs>
- Conseils : <optionnel ; arbitrage ou découpage recommandé>

Réponds `go` / `ok` / `oui` pour créer la fiche, ou corrige le cadrage.
```

- Quand elle est requise, avant cette validation : ni fiche, ni journal, ni développement.
- L'utilisateur corrige le cadrage → reprendre la phase 1, puis reproposer.
- Un élément structurant (id, scope, périmètre, touches) change après la validation, même par une correction de l'agent ou livrée avec un `go` → la validation tombe : montrer en une ligne l'ancien, le nouveau et la raison, puis attendre un nouveau `go`. Un réexamen qui conserve la proposition telle quelle se dit en une ligne et garde le `go` reçu.

## Phase 3 — Écrire la fiche et le journal

Copier `.docs/FEATURE_TEMPLATE.md` vers `.docs/features/<scope>/<id>.md` et remplir :

- `id`, `scope`, `title`, `depends_on`, `touches` ;
- `status: draft` (`active` si le travail a commencé) ;
- `progress.phase: spec`, `progress.updated: <YYYY-MM-DD>`, autres champs vides ;
- `external_refs` : remplacer `knowledge_none: ""` du gabarit par la réponse choisie en phase 1 ;
- règle métier (condition, seuil, délai, exception) : `.ai/workflows/business-knowledge.md`, « Agents et routines automatiques ».

Créer `.docs/features/<scope>/<id>.worklog.md` :

```
# Worklog — <scope>/<id>

## <YYYY-MM-DD> — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : <scope>
- Intent initial : <titre>
```

## Phase 4 — Validation et restitution

```bash
bash .ai/scripts/build-feature-index.sh --write
bash .ai/scripts/check-features.sh
bash .ai/scripts/check-feature-docs.sh <scope>/<id>
bash .ai/scripts/aic.sh knowledge check-links --declaration --created --changed
```

Rouge → corriger avant de rendre la main. Donner ensuite le chemin créé et la suite proposée. Le développement attend une demande explicite.

## Règles non négociables

- Pas de fiche sans accord : la demande explicite de la créer, ou une proposition validée. Pas de page de règle métier nouvelle ou modifiée sans validation explicite de la proposition.
- Pas de commit `feat:` avant que la fiche existe et que `check-features.sh` et `check-feature-docs.sh <scope>/<id>` passent.
- Pas de fiche de type `feature` sans réponse sur les règles métier : le contrôle de la phase 4 la refuse.
- `id` unique dans le scope ; `scope` égal au dossier parent.
- Jamais de journal sans fiche, jamais de fiche sans journal.
