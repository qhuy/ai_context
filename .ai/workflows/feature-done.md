# Procédure interne — feature-done

**Goal** : clôturer proprement une feature — evidence vérifiée, status `done`, worklog scellé, commit Conventional suggéré.

**Role** : Clôturant. Valide et scelle, ne refactorise pas.

**Procedure chain** : `.ai/workflows/feature-update.md` (phase=review) → **`.ai/workflows/quality-gate.md`** → **`.ai/workflows/feature-done.md`** → commit.

## INPUT ATTENDU

- `<scope/id>` de la feature à clôturer

## PHASES

### Phase 1 — Pré-requis
1. Vérifier que `progress.phase` ∈ {`review`, `done`}. Sinon → STOP, demander à l'utilisateur de passer par `feature-update` d'abord.
2. Vérifier que `progress.blockers` est vide. Sinon → STOP.
3. Lire la fiche, puis seulement la dernière entrée du worklog ; chercher le reste (`rg`) au besoin.

### Phase 2 — Quality gate
Appliquer `.ai/workflows/quality-gate.md` avec `<scope/id>`, **sauf** le contrôle de la preuve de revue (Phase 3 bis du gate), reporté à la Phase 5 ci-dessous : la Phase 4 change le frontmatter, donc le delta, et périmerait une preuve vérifiée trop tôt. Verdict NO-GO → STOP, transférer les actions à l'utilisateur.

### Phase 3 — Evidence
Demander à l'utilisateur (ou lire depuis le worklog récent) :
- Build : commande + résultat (✅ pass)
- Tests : commande + résultat (✅ pass)
- Doc impact : fiche à jour, sections `Contrats` et `Comportement attendu` remplies
- Déclaration : `bash .ai/scripts/aic.sh knowledge check-links --declaration <scope/id>` → code de retour 0 (fiche de type `feature` : une des trois réponses, liens existants) ; code 10 (non conforme) ou 11 (contrôle impossible) : STOP. Cet appel explicite est le seul qui porte l'exigence de clôture.
- Décisions numérotées : s'il en reste dans la fiche, ajouter au worklog l'entrée « Décisions retirées de la fiche » (numéros repris tels quels), puis réécrire la rubrique Décisions sans numéro ; `.ai/workflows/business-knowledge.md`, « Ranger une fiche ». À faire avant la Phase 6 : le worklog est ensuite scellé.
- Règle métier : fiche qui porte `knowledge_proposes` → étape « Livraison » de `.ai/workflows/business-knowledge.md`, « Cycle d'une proposition », faite ; sinon STOP.
- Règle appliquée encore prévue : `aic.sh knowledge check-links --reviews` signale `applies_unverified` → STOP jusqu'à la vérification de la règle contre le code (`.ai/workflows/business-knowledge.md`, « Cycle de vie et exactitude d'une référence »).
- Non-régression : `bash .ai/scripts/check-baseline-regression.sh --reuse` → `ok`, `preexisting` (rouge hérité, à nommer) ou `skipped` (raison à citer). `regression` ou `inconclusive` → STOP ; pour `inconclusive reason=base-non-creee`, STOP dit une fois : ne pas relancer tant que ni le delta ni l'environnement n'ont changé.

Si une evidence manque → STOP.

### Phase 4 — Mise à jour frontmatter
```yaml
status: done
progress:
  phase: done
  step: ""
  blockers: []
  resume_hint: "feature clôturée le <date>"
  updated: <YYYY-MM-DD>
```

### Phase 5 — Preuve de revue du delta
Après la Phase 4 (le delta contient désormais le frontmatter `done`) et **avant** le scellage :
```bash
bash .ai/scripts/check-review-evidence.sh <scope/id> --require-delta
```
Delta non commité complet (mode par défaut, **sans** `--staged`) : la Phase 4 a modifié la fiche sans l'indexer, et un index vide donnerait un faux `ok`. `--require-delta` transforme un delta vide en `missing reason=delta-vide-interdit`.
`REVIEW_EVIDENCE: ok` (revue déposée pour l'empreinte exacte du delta, verdict `go` ou `go avec réserves`) → continuer. `missing` (dont `delta-vide-interdit`), `stale`, `blocked`, `insufficient` (preuve plus légère que le niveau exigé par `review-level.sh`), `invalid` ou `error` → STOP, action : relancer `aic-review` sur le delta courant, au niveau exigé (frontmatter `done` compris), déposer la preuve, puis relancer ce contrôle. Les worklogs sont exclus de l'empreinte : le scellage de la Phase 6 ne la périme pas, et `aic-ship` reste valide ensuite.

### Phase 6 — Scellage worklog
Ajouter l'entrée **finale** :
```
## <YYYY-MM-DD HH:MM> — DONE

### Evidence
- Build : <command> ✅
- Tests : <command> ✅ (<N> passed)
- Revue du delta : <fichier de preuve cité par check-review-evidence.sh> (<reviewer>, <verdict>)
- Non-régression : <ok | preexisting | skipped + raison>

### Résumé livré
- <2-4 bullets du scope final>

### Commit suggéré
feat(<scope>): <titre court>

(Respecte Conventional Commits — fr.)
```

### Phase 7 — Rebuild + suggestion commit
```bash
bash .ai/scripts/build-feature-index.sh --write
bash .ai/scripts/check-features.sh
bash .ai/scripts/check-feature-docs.sh --strict <scope>/<id>
bash .ai/scripts/aic.sh knowledge check-links --declaration <scope>/<id>
```

Afficher à l'utilisateur la commande `git commit` prête, **sans l'exécuter** (l'utilisateur la lance).

## NON-NEGOTIABLE RULES

- Pas de `status: done` sans evidence build+tests. Jamais.
- Pas de `status: done` sans preuve de revue valide pour le delta courant (`check-review-evidence.sh`). Jamais.
- Pas de `status: done` sans `check-feature-docs.sh --strict <scope>/<id>` vert. Jamais.
- Pas de `status: done` pour une fiche de type `feature` sans réponse sur les règles métier (`knowledge check-links --declaration <scope>/<id>`). Jamais.
- Une feature `done` ne doit plus apparaître dans `.ai/workflows/feature-resume.md` (c'est le but du filtre par status v0.6).
- Le worklog est **scellé** : aucune entrée ultérieure dans ce worklog. Si la feature doit repartir → `.ai/workflows/feature-update.md` la repasse en `status: active` + nouvelle phase (cas rare, à documenter explicitement dans le worklog). Les hooks `auto-worklog` ne journalisent pas une fiche `done` ; procédure de réouverture : `feature-update.md` § Réouverture.
- Commit suggéré, **jamais exécuté** par la procédure lui-même.
