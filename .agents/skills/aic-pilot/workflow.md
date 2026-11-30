# Workflow — aic-pilot

**Goal** : piloter un ensemble de constats, décisions et actions jusqu'à routage, validation ou abandon, sans transformer l'ensemble en feature fourre-tout.

**Role** : copilote produit/tech. Challenger comme PO, architecte et lead dev ; ne pas se limiter à exécuter. Prendre position, mais laisser les arbitrages business structurants à l'utilisateur.

## INPUT

- Audit général, liste de bugs/corrections/features, suivi de remédiation, backlog de constats, ou demande "ne rien oublier".
- Sortie `route=pilot` depuis `aic-frame`.
- Optionnel : registre existant `.docs/pilots/<id>.md`, deadline, contrainte produit, scope prioritaire.

## CONTEXT LOADING

Mandatory :

1. `.ai/index.md`
2. `.ai/rules/product.md` si la demande porte sur priorité, arbitrage ou roadmap
3. `.ai/rules/workflow.md` si la demande implique plusieurs scopes, HANDOFF, skills ou protocole
4. Registre `.docs/pilots/<id>.md` si fourni ou évident

On-demand seulement :

- `bash .ai/scripts/features-for-path.sh <path> --with-docs` pour un item lié à un path.
- `.docs/features/<scope>/<id>.md` seulement quand un item cible une feature précise.
- `.ai/quality/QUALITY_GATE.md` seulement près de clôture ou si l'utilisateur demande review/ship.

Ne pas charger catalogues, worklogs, indexes ou diffs complets sans signal concret.

## SIGNAUX DE PILOTAGE

Basculer vers `aic-pilot` quand au moins un signal fort est présent :

- audit général, programme de remédiation, backlog, suivi, portefeuille, roadmap ;
- plusieurs constats hétérogènes, plusieurs features potentielles, bugs et docs mélangés ;
- demande cross-scope ou risque de créer une fiche feature globale ;
- besoin explicite de ne rien oublier, de suivre les validations, ou de jouer un rôle chef de projet ;
- `aic-frame` détecte que le cadrage ne peut pas tenir dans une seule intention livrable.
- rétrospective ou post-mortem d'une tâche terminée : reconstruire ce qui s'est passé depuis les preuves (fiche, worklog, commits, rapports de gate, transcripts) et en tirer des améliorations du framework ou du process, sans modifier le produit audité.

## PHASES

### 1. Installer la carte

1. Reformuler l'objectif du pilotage en une phrase.
2. Lister les items connus sous forme courte.
3. Pour chaque item, proposer :
   - statut : `inbox | triage | validated | blocked | handoff | doing | review | done | dropped`
   - scope probable ;
   - route : `feature | fix | docs | refactor | chore | diagnose | handoff | manual | dropped`
   - preuve attendue.
4. Identifier l'item actif recommandé.

### 2. Challenger

Challenger avant d'accepter un item :

- Est-ce un problème prouvé ou une suspicion ?
- Est-ce une vraie feature, un fix, une doc, une décision ou un diagnostic ?
- L'item mélange-t-il plusieurs scopes ou livrables ?
- Quelle preuve permet de dire "fait" ?
- Faut-il refuser, fusionner, reporter ou splitter ?
- Le coût de suivi dépasse-t-il la valeur ?

En rétrospective, chaque constat porte l'une de ces quatre classes, jamais un mélange :

- **règle absente** : aucune règle ni outil ne couvrait le cas ;
- **règle existante non appliquée** : la règle existait au moment des faits (vérifier sa date et la version consommée) et n'a pas été suivie ;
- **règle appliquée mais insuffisante** : suivie, sans empêcher le constat ;
- **incident sans cause démontrée** : écrire « Cause non démontrée » ; une capacité qui *aurait pu* produire l'incident n'est pas sa cause.

Un chiffre de consommation ne se publie qu'avec la télémétrie de la session (`aic usage-claude`, `aic usage-codex`) ; sinon compter des événements (appels, relectures, compactions), pas des tokens.

### 3. Question active unique

Afficher la carte globale seulement si elle aide à comprendre la décision
courante, puis poser une seule question.

Règles :

- Ne pas poser plusieurs questions décisionnelles en même temps.
- Garder les autres décisions pour les tours suivants. Le registre peut noter
  les points à traiter sans les formuler comme questions actives.
- Donner le contexte, l'enjeu, les options viables avec leurs conséquences et
  la recommandation avant la question ; appliquer la ligne de modèle imposée
  par `.ai/agent/response-style.md`.
- Après réponse utilisateur, challenger si elle crée un risque, acter la décision, puis passer à l'item suivant.

### 4. Registre durable

Créer ou mettre à jour un registre sous `.docs/pilots/<YYYY-MM-DD>-<slug>.md` quand :

- plus de trois items doivent être suivis ;
- la reprise dépassera la conversation courante ;
- un audit ou programme de remédiation doit être partagé ;
- l'utilisateur demande explicitement un suivi.

Si le registre n'existe pas, proposer le chemin puis écrire après confirmation ou si l'utilisateur a déjà validé le pilotage durable.

Le registre suit `.docs/pilots/0000-template.md`.

Reprise de règles métier recopiées : gabarit `.docs/pilots/0000-template-reprise.md` ; `.ai/workflows/business-knowledge.md`, « Reprise des fiches existantes ».

Toutes les copies d'une référence signée, en une passe : `.ai/workflows/business-knowledge.md`, « Campagne de reprise d'une famille » (registre tiré du même gabarit).

Items qui appliquent une même règle métier : la référence de la règle devient un item à part, placé avant les livrables qui la lient ; `.ai/workflows/business-knowledge.md`, « Règles métier derrière une intention » (règle introduite par l'item : « Rédiger une règle nouvelle »).

### 5. Routage item

Pour chaque item validé :

- `feature` : proposer `scope/id`, titre, `depends_on`, `touches`, puis attendre confirmation avant création de fiche.
- `fix` : rattacher à une feature couvrante si `touches:` matche ; sinon demander ou créer le minimum documentaire requis.
- `docs` : nommer la doc cible et la preuve de cohérence.
- `diagnose` : basculer vers `aic-diagnose` avec le symptôme et l'item.
- `handoff` : produire le bloc HANDOFF et attendre confirmation avant de changer de scope primaire.
- `manual` : formuler la décision humaine exacte.
- `dropped` : enregistrer la raison d'abandon.

## RESTITUTION ET REGISTRE

Le message commence par l'état du pilotage et l'item actif recommandé. Montrer
la carte, les décisions actées, le registre ou la prochaine action seulement
s'ils servent le tour courant. Omettre toute rubrique vide et ne pas recopier le
registre durable.

Le registre conserve sa structure complète : statut, objectif, carte des sujets
avec `ID`, sujet, statut, scope probable, route et preuve attendue, puis
décisions actées et reprise utile. La sobriété du message ne retire aucun de ces
champs à l'artefact.

## DONE / BLOCKED

`done` si tous les items sont `done`, `dropped`, `handoff` ou explicitement reportés avec une reprise claire.

`blocked` si l'item actif demande une décision humaine, une preuve absente ou un HANDOFF non confirmé.

## NON-NEGOTIABLE RULES

- Discipline de preuve (`.ai/workflows/evidence-discipline.md`) : toute affirmation de fonctionnement est prouvée (source citée) ou étiquetée Hypothèse / À vérifier ; jamais d'affirmation nue.
- Ne pas créer une fiche feature globale pour un audit transverse.
- Un seul item actif à la fois.
- Une seule question décisionnelle à la fois.
- Pas de batch d'implémentation multi-scope.
- Pas de création de feature sans confirmation humaine explicite.
- Chaque item validé doit avoir une route et une preuve attendue.
- Si un item change le scope primaire, produire un HANDOFF avant toute édition.
