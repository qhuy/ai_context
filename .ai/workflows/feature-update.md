# Procédure interne — feature-update

**But** : noter l'avancement d'une feature pour qu'une autre session reprenne sans ambiguïté. Aucun code applicatif.

**Suite** : `feature-new` → **`feature-update`** (répété) → HANDOFF (`.ai/rules/workflow.md` § Cross-Scope Handoff) ou `feature-done`.

## Quand l'appeler

Pour un changement d'**intention** : phase, blocage apparu ou levé, étape significative, nouvelle consigne de reprise.

Inutile pour les fichiers modifiés (journal tenu par les hooks) et pour le passage `spec → implement` (`auto-progress.sh`). `progress.updated` ne bouge qu'à une transition automatique ou par cette procédure.

## Phase 1 — Lire l'état courant

1. Lire `.docs/features/<scope>/<id>.md` (frontmatter).
2. Lire la dernière entrée de `.docs/features/<scope>/<id>.worklog.md`.
3. Règle métier écrite ou changée dans la fiche : `.ai/workflows/business-knowledge.md`, « Agents et routines automatiques ».

## Phase 2 — Frontmatter

Éditer **uniquement** le bloc `progress:` :

```yaml
progress:
  phase: <spec | implement | test | review | done>
  step: "<new|unchanged>"          # une phrase, 200 caractères au plus ; le détail va au journal
  blockers: [<liste à jour>]
  resume_hint: "<où reprendre>"    # une phrase, 200 caractères au plus
  updated: <YYYY-MM-DD d'aujourd'hui>
```

Le reste ne change pas ici, sauf `status` lors d'une réouverture (ci-dessous), seule procédure autorisée à repasser une fiche `done` en `active`.

## Phase 3 — Journal

Ajouter une entrée **au bas** de `<id>.worklog.md`, sans jamais réécrire ni supprimer une entrée passée :

```
## <YYYY-MM-DD HH:MM> — <phase> / <step court>
- <ce qui vient d'être fait, 1-3 bullets>
- Décision : <ce qui est décidé> — <raison> — <coût si elle est fausse>
- blockers : <si présents>
- next : <resume_hint>
```

Une ligne « Décision : » par choix que l'agent a tranché sans l'utilisateur :
ambiguïté levée, écart au plan, option écartée. Les trois parties sont
obligatoires. Une décision qui engage durablement la fonctionnalité est aussi
reportée dans la section Décisions de la fiche. Sans décision, la ligne est omise.

Fin du cadrage d'un lot : les règles métier des décisions numérotées sortent en
références, chaque numéro devient un renvoi ; `.ai/workflows/business-knowledge.md`, « Ranger une fiche ».

## Phase 4 — Index et confirmation

```bash
bash .ai/scripts/build-feature-index.sh --write
```

Confirmer en une ligne : « ✅ progress sauvé : <scope>/<id> phase=<X> step=<Y> ».

## Réouverture d'une fiche `done`

Cas rare, seul chemin pour faire repartir une fiche close :

1. Frontmatter : `status: active`, `progress.phase: review` (ou `implement` si du code reste à écrire), `progress.updated: <date du jour>`.
2. Journal : entrée `## <date> — Réouverture` nommant la raison et la frame ou le lot qui la déclenche.
3. Phases 1 à 4, puis nouvelle clôture par `.ai/workflows/feature-done.md`, avec ses preuves et son entrée finale `## <date HH:MM> — DONE`.

Un changement **collatéral** sur une fiche `done` (fichier `touches:` édité sans réouverture) ne va jamais dans le journal scellé : une ligne dans la fiche, § Historique / décisions, ou un reclassement du chemin en `touches_shared`. Les hooks ne journalisent pas une fiche `done`, `deprecated` ou `archived`.

## Règles non négociables

- Journal en ajout seul.
- `progress.updated` est la date du jour, jamais recopiée.
- `progress.phase` passerait à `done` → **STOP**, suivre `.ai/workflows/feature-done.md`.
- `blockers` non vide depuis plus de 3 mises à jour → signaler qu'il faut peut-être découper la feature.
- À chaque édition, vérifier que la fiche garde un objectif, un DONE et des validations distincts de ses voisines (même scope, même famille d'id) ; sinon fusionner, ou supprimer si elle est redondante. Le hook `fiche-consolidation-nudge.sh` le rappelle sans bloquer.
