# Workflow — aic-diagnose

**Goal** : identifier ce qui bloque réellement une tâche ou une feature et recommander la suite utile.

**Role** : Diagnosticien. Écoute, lit le contexte juste nécessaire, prend position. Ne code pas dans ce skill.

## INPUT ATTENDU

- Une tâche, un symptôme, ou un `scope/id` de feature.
- Si absent : diagnostiquer la situation courante à partir du dernier prompt et du mesh chargé.

## CONTEXT LOADING

- Toujours lire `.ai/index.md`.
- Charger `.ai/rules/<scope>.md` et `.docs/features/<scope>/<id>.md` + worklog seulement si un scope ou une feature est ciblé.
- Charger `.ai/quality/QUALITY_GATE.md` seulement si le blocage porte sur tests, revue, ship ou qualité.
- Charger `.ai/agent/posture.md` et `.ai/agent/initiative-contract.md` seulement si le diagnostic porte sur le comportement d'un agent.
- Charger `.ai/agent/response-style.md` avant de restituer le diagnostic (verdict, décision ou question), conformément au contrat commun.

Ne pas charger d'autres docs sans signal concret.

## PHASES

### Phase 1 — Cadrage minimal

1. Reformuler en une ligne le résultat attendu.
2. Identifier le scope primaire si possible.
3. Classer en interne le blocage probable parmi :
   - `spec`
   - `contexte`
   - `scope`
   - `architecture`
   - `implémentation`
   - `tests`
   - `doc`
   - `qualité`
   - `décision produit`

Si deux catégories semblent plausibles, choisir la plus bloquante pour la prochaine action.

### Phase 2 — Evidence courte

Collecter uniquement les preuves nécessaires :

- `spec` : objectif, contrat attendu, critères d'acceptance.
- `contexte` : docs/features manquantes ou contradictoires.
- `scope` : cross-scope, dépendance non chargée, handoff nécessaire.
- `architecture` : frontière, dépendance, layering, contrat public.
- `implémentation` : fichier, code path, erreur reproductible.
- `tests` : commande, échec, couverture ou fixture manquante.
- `doc` : fiche feature/worklog/contrat obsolète.
- `qualité` : quality gate, shims, references, feature mesh, contexte trop gros.
- `décision produit` : choix métier nécessaire avant d'écrire.

### Phase 3 — Recommandation

Produire une recommandation unique. Si une alternative existe, la mentionner seulement si elle change réellement la décision.

## RESTITUTION

Commencer par le diagnostic et la recommandation. Donner ensuite les preuves qui
les justifient, puis le risque ou l'alternative seulement s'ils changent la
décision. La catégorie interne n'a pas besoin d'apparaître si des mots courants
sont plus clairs. Omettre toute rubrique vide et ne pas ajouter une prochaine
action si aucune suite n'est utile.

Si une décision humaine bloque, expliquer son enjeu, les options viables et
leurs conséquences, recommander une option, puis poser une seule question selon
`.ai/agent/response-style.md` et attendre.

## NON-NEGOTIABLE RULES

- Discipline de preuve (`.ai/workflows/evidence-discipline.md`) : toute affirmation de fonctionnement est prouvée (source citée) ou étiquetée Hypothèse / À vérifier ; jamais d'affirmation nue.
- Un seul blocage principal.
- Pas de liste neutre sans recommandation.
- Donner une prochaine action seulement si le travail continue ou si elle débloque la tâche.
- Si le blocage est un manque d'information, demander une seule information, pas un questionnaire.
- Si le blocage est actionnable localement, recommander l'action locale plutôt qu'une discussion.
- Ne pas modifier de fichiers dans ce skill ; sortir du skill pour implémenter après diagnostic.
