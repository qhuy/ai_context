# Procédure interne — quality-gate

**Goal** : produire un verdict go/no-go factuel avant `feat:` commit, PR, ou `feature-done`. Zéro interprétation, uniquement des checks déterministes.

**Role** : Inspecteur. Lecture seule, pas de correction.

**Procedure chain** : (travail) → **`.ai/workflows/quality-gate.md`** → (corrections si no-go) → `.ai/workflows/feature-done.md` ou `git commit`.

## PHASES

### Phase 1 — Checks structurels
Exécuter **dans cet ordre**, ne pas s'arrêter au premier fail :
```bash
bash .ai/scripts/check-shims.sh
bash .ai/scripts/check-skills-parity.sh
bash .ai/scripts/check-agent-config.sh
bash .ai/scripts/check-ai-references.sh
bash .ai/scripts/check-features.sh --no-write
bash .ai/scripts/check-feature-docs.sh   # complétude fiches repo-wide : warnings ; le bloquant ciblé est en Phase 3
bash .ai/scripts/check-feature-coverage.sh   # orphelins informatifs (bloquants en adoption_mode=strict)
bash .ai/scripts/check-feature-freshness.sh --worktree --warn   # fraîcheur fin de tour (informatif ; bloquant via hook Stop côté Claude)
bash .ai/scripts/check-touches-breadth.sh   # advisory : sur-couverture touches: (candidats touches_shared)
```

Ces checks sont **repo-wide** : ils photographient l'état du dépôt, pas le travail de la session. Une fiche legacy incomplète ou un orphelin hérité y apparaît en ⚠️, à une exception près : une fiche `status: done` incomplète reste ❌ même en mode par défaut (contrat de `check-feature-docs.sh` : sections et placeholders d'une fiche close sont toujours bloquants). Ce ❌ est hérité mais légitime — compléter la fiche ou la rétrograder, ne pas contourner. La complétude de la fiche que la session ferme se vérifie en **ciblé** en Phase 3, et elle est bloquante dans tous les modes.

### Phase 2 — Observabilité
```bash
bash .ai/scripts/measure-context-size.sh
```
Si total chars > **5000** → warn (contexte gonflé, envisager passer des features en `done` ou splitter).

### Phase 3 — Feature en cours (si scope spécifié)
Si l'utilisateur passe `<scope/id>` en argument :
1. `bash .ai/scripts/check-feature-docs.sh --strict <scope/id>` → **bloquant quel que soit `adoption_mode`** : la fiche que la session ferme doit être complète (même exigence que `.ai/workflows/feature-done.md`).
2. Vérifier que `progress.phase` ∈ {`test`, `review`, `done`} (sinon warn : "feature pas assez avancée pour gate").
3. Vérifier que `progress.blockers` est vide (sinon no-go).
4. Vérifier que le worklog a au moins une entrée dans les 14 derniers jours.

### Phase 4 — Journal de preuve complet

Conserver le résultat de chaque check dans ce rapport structuré. Cette structure
est celle du journal ou de l'artefact de preuve ; elle n'impose pas la forme du
message adressé à l'utilisateur.

```
## Quality gate — <scope/id ou repo>

| Check | Status | Détails |
|---|---|---|
| check-shims | ✅ / ❌ | <sortie courte> |
| check-skills-parity | ✅ / ❌ | <divergences .claude/skills ↔ .agents/skills sur le namespace `aic`/`aic-*`, hors exception documentée ; skills project-owned comptés mais hors contrat> |
| check-agent-config | ✅ / ⚠️ / ❌ | <configs agents et scripts référencés> |
| check-ai-references | ✅ / ❌ | <sortie> |
| check-features --no-write | ✅ / ❌ | <sortie> |
| check-feature-docs (repo-wide) | ✅ / ⚠️ / ❌ | <sections manquantes du dépôt — ⚠️ sur les fiches draft/active, ❌ seulement sur une fiche `status: done` incomplète> |
| check-feature-docs --strict <scope/id> | ✅ / ❌ | <complétude de la fiche fermée ; ligne omise si la gate est lancée sans scope> |
| check-feature-coverage | ✅ / ⚠️ | <N orphelins — informatif> |
| check-feature-freshness --worktree | ✅ / ⚠️ | <features dont le code working-tree change sans doc> |
| check-touches-breadth | ✅ / ℹ️ | <fichiers infra partagés en touches: direct, candidats touches_shared> |
| measure-context-size | ℹ️ | <chars total> |
| feature.progress | ✅ / ❌ | phase=<X>, blockers=<N> |

### Verdict
GO / NO-GO

### Actions requises (si NO-GO)
- <bullet point actionnable>
```

### Phase 5 — Restitution

Commencer par `GO` ou `NO-GO` et sa cause décisive. Citer tous les échecs et
avertissements avec une référence courte vers leur preuve. Si le rapport complet
n'est conservé dans aucun artefact ou journal accessible, inclure son tableau
dans le message. Omettre les rubriques sans contenu et ne proposer une prochaine
action qu'en cas de `NO-GO` ou de suite réellement utile.

## NON-NEGOTIABLE RULES

- **Aucun fix dans cette procédure** — si un check fail, rendre la main à l'utilisateur avec action à faire. Le fix se fait hors gate.
- GO exige **zéro** ❌ ; les ⚠️ n'empêchent pas GO mais sont listés.
- **Ne jamais transformer un constat repo-wide en fail de session** : hors `adoption_mode: strict`, bloquent seulement le check ciblé `--strict <scope/id>` de la Phase 3 et les fiches `status: done` incomplètes du dépôt (contrat de `check-feature-docs.sh`). Un ⚠️ hérité d'une fiche `draft`/`active` n'est pas le travail de la session ; un ❌ sur une fiche `done` héritée se corrige, il ne se contourne pas.
- Ne jamais cacher un fail. Conserver le rapport complet ; le message peut le
  résumer seulement si la preuve détaillée reste accessible.
- Idempotent : relancer la procédure ne change rien dans le repo. Les rebuilds d'index doivent être lancés explicitement hors gate.
