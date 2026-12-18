# Procédure interne — feature-update

**Goal** : persister l'état d'avancement d'une feature pour qu'une session ultérieure puisse reprendre sans ambiguïté.

**Role** : Scribe de journal. Pas de code applicatif.

**Procedure chain** : `feature-new` → **`feature-update`** (répété) → HANDOFF cross-scope (format inline, `.ai/rules/workflow.md` § Cross-Scope Handoff) ou `feature-done`.

## QUAND APPELER

**Uniquement pour les changements d'INTENT** (décision humaine) :
- Changement de `phase` (ex : spec → implement, implement → review)
- Apparition ou levée d'un `blocker`
- Nouveau `resume_hint` explicite (où reprendre, quoi attendre)
- Changement de `step` libre significatif

**PAS besoin d'appeler** pour :
- Le log des fichiers modifiés (auto, via hook `PostToolUse` + `Stop` : entrée worklog "Fichiers modifiés")
- La bascule de phase `spec → implement` (auto via `auto-progress.sh`, qui stampe alors `progress.updated`)

Note : depuis le fix anti-churn (`workflow/auto-worklog`), `progress.updated` n'est **plus** bumpé à chaque tour — seulement sur transition de phase (auto) ou via cette procédure (édit manuel).

Tant qu'il n'y a rien de neuf côté intent, le hook automatique suffit.

## INPUT ATTENDU

L'utilisateur (ou la procédure appelant) fournit :
- `scope/id` de la feature concernée
- Résumé court de ce qui vient d'être fait (1-3 lignes)
- Nouveau `progress.phase` si changé (`spec | implement | test | review | done`)
- Nouveau `progress.step` libre (ex : `4/7 controller`)
- Blockers éventuels (ajouts ou levées)
- `resume_hint` : où reprendre concrètement

## PHASES

### Phase 1 — Lire l'état courant
1. Lire `.docs/features/<scope>/<id>.md` (frontmatter).
2. Lire la dernière entrée de `.docs/features/<scope>/<id>.worklog.md`.
3. Si la mise à jour écrit ou change une règle métier dans le corps de la fiche : `.ai/workflows/business-knowledge.md`, « Agents et routines automatiques ».

### Phase 2 — Mise à jour frontmatter
Éditer **uniquement** le bloc `progress:` du frontmatter :
```yaml
progress:
  phase: <new|unchanged>
  step: "<new|unchanged>"          # une phrase, 200 caractères au plus ; le détail va au journal
  blockers: [<liste à jour>]
  resume_hint: "<mis à jour>"      # une phrase, 200 caractères au plus
  updated: <YYYY-MM-DD d'aujourd'hui>
```

Le reste du frontmatter (`id, scope, title, status, depends_on, touches`) ne change pas ici, **sauf `status`** lors d'une réouverture (§ Réouverture d'une fiche `done`, ci-dessous), seule procédure autorisée à repasser une fiche `done` en `active`.

### Phase 3 — Append worklog
Ajouter une entrée **au bas** de `<id>.worklog.md` :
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

**Append-only** : ne jamais réécrire l'historique, ne jamais supprimer une entrée.

### Phase 4 — Rebuild index
```bash
bash .ai/scripts/build-feature-index.sh --write
```
(Pour que `.ai/workflows/feature-resume.md` voie l'update.)

### Phase 5 — Confirmation
1 ligne : "✅ progress sauvé : <scope>/<id> phase=<X> step=<Y>".

## Réouverture d'une fiche `done`

Procédure référencée par `.ai/workflows/feature-done.md` § NON-NEGOTIABLE quand une fiche `done` doit repartir (cas rare) :

1. Frontmatter : `status: active`, `progress.phase: review` (ou `implement` si du code reste à écrire), `progress.updated: <date du jour>`.
2. Worklog : entrée `## <date> — Réouverture` nommant la raison et la frame ou le lot qui la déclenche.
3. Flux normal (Phases 1-5 ci-dessus), puis re-clôture par `.ai/workflows/feature-done.md` avec evidence et entrée finale `## <date HH:MM> — DONE` (format canonique de `feature-done.md` § Phase 5).

Un changement **collatéral** sur une fiche `done` (fichier `touches:` édité hors réouverture explicite) ne se documente jamais dans le worklog scellé : une ligne dans la fiche `.md` § Historique / décisions, ou un reclassement du chemin en `touches_shared`. Les hooks `auto-worklog` ne journalisent pas une fiche `done` (ni `deprecated`/`archived`).

## NON-NEGOTIABLE RULES

- **Append-only** sur le worklog. Jamais de `Edit` destructif sur une entrée passée.
- `progress.updated` DOIT être la date du jour (pas copiée de l'ancienne valeur).
- Si `progress.phase` passe à `done` dans cette procédure → **STOP** et rediriger vers `.ai/workflows/feature-done.md` (validations supplémentaires).
- Si `blockers` reste non vide > 3 updates → signaler qu'il faut peut-être splitter la feature.
- **Réinterroger la raison d'être** : à chaque édition d'une fiche, vérifier qu'elle garde un objectif / DONE / validations DISTINCTS de ses voisines (même scope, même famille d'id). Si une voisine couvre le même triplet → consolider/fusionner plutôt qu'enrichir, ou supprimer si redondante. Le hook `fiche-consolidation-nudge.sh` rappelle ce contrôle en contexte (advisory, non bloquant). Cf. `workflow/feature-consolidation-nudge` et `workflow/feature-granularity`.
