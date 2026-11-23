# Procédure interne — quality-gate

**Goal** : verdict factuel de la validation complète, avant `feat:`, commit, PR ou
`feature-done`. Zéro interprétation, uniquement des checks déterministes.

**États de fin de tâche** (définition de référence, résumée ailleurs). **Lecture terminée** : la tâche n'a modifié durablement aucun fichier du dépôt, ni par édition ni par commande (tests compris) ; les fichiers temporaires et caches internes des commandes de lecture ne comptent pas ; en cas de doute, la traiter comme une modification ; aucune validation de livraison. **Modification vérifiée** : après toute modification, même sans commit, cette validation sans suite complète (gate proportionnée, ci-dessous) et les docs impactées. **Prêt à livrer** : la validation complète, suite complète comprise, sans allègement ; seul état qui autorise commit, PR ou `feature-done`, après accord humain.

**Gate proportionnée** (expérience, lot 4 de `quality/allegement-regles-fin-de-tache`). Pour « Modification vérifiée », ne pas lancer `check-baseline-regression.sh` : la suite complète (`quality.full_test_cmd`) est réservée à « Prêt à livrer ». Protections toujours obligatoires dès « Modification vérifiée » :
1. **Preuve de relecture liée au delta exact** : `check-review-evidence.sh` (Phase 3 bis, point 1).
2. **Contrats de fiche** : `check-features.sh --no-write` (Phase 1) et `check-feature-docs.sh --strict <scope/id>` (Phase 3).
3. **Gabarits et dérive** : `check-shims.sh`, `check-skills-parity.sh`, `check-agent-config.sh`, `check-ai-references.sh` ; dans le dépôt source du gabarit, `check-dogfood-drift.sh` (Phase 1).
4. **Fraîcheur documentaire** : `check-feature-freshness.sh --worktree --warn` (Phase 1) et la décision d'impact doc (`.ai/quality/QUALITY_GATE.md`).
5. **Hygiène du texte** : dans le dépôt source du gabarit, `check-text-hygiene.sh` (Phase 1).

Les tests du périmètre touché restent exigés (`.ai/quality/QUALITY_GATE.md`, Evidence). Une suite complète lancée quand même compte : son résultat n'est jamais ignoré.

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
# Dépôt source du gabarit seulement (scripts absents ailleurs) : dérive gabarit/rendu, hygiène du texte.
if [ -f .ai/scripts/check-dogfood-drift.sh ]; then bash .ai/scripts/check-dogfood-drift.sh; fi
if [ -f .ai/scripts/check-text-hygiene.sh ]; then bash .ai/scripts/check-text-hygiene.sh; fi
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

### Phase 3 bis — Revue du delta et non-régression (bloquantes)
```bash
bash .ai/scripts/check-review-evidence.sh [<scope/id>] [--staged]
bash .ai/scripts/check-baseline-regression.sh --reuse   # « Prêt à livrer » seulement (gate proportionnée)
```
1. `REVIEW_EVIDENCE` : `ok` attendu (une revue déposée pour l'empreinte exacte du delta, verdict `go` ou `go avec réserves`, au niveau exigé par `review-level.sh` : `trivial`, `standard` ou `risky`). `missing`, `stale`, `invalid` (preuve hors contrat) ou `error` (empreinte ou niveau impossible) → ❌, action « relancer `aic-review` sur le delta courant » (« corriger puis relancer » pour `blocked` ; `insufficient` : la preuve ne couvre pas le niveau exigé, action « refaire la revue au niveau exigé » : `risky` demande un débat AI Debate avec cockpit et deux fournisseurs, sinon `adverse-review.sh --out` croisé avec `crossed: yes` ou du même fournisseur en contexte neuf avec `review_note: revue non croisée` ; `standard` demande `adverse-review.sh --out` ; `trivial` demande une relecture en session déposée). Le niveau est calculé, jamais abaissé. Ne pas ajouter `--warn` : le mode informatif est réservé au rapport `aic.sh ship`. Sans fichier stagé, ne pas passer `--staged` ; ajouter `--require-delta` quand un changement est attendu (un delta vide ne doit pas passer pour `ok`).
2. `BASELINE`, pour « Prêt à livrer » seulement ; en « Modification vérifiée », ligne `non lancée — réservée à « Prêt à livrer »` (ℹ️, jamais présentée comme verte). `ok` ou `preexisting` (rouge présent sur la base, à nommer) → ✅ ; `skipped` → ⚠️ « non-régression non vérifiée » avec sa raison (`quality.full_test_cmd-absent` : suite non configurée ; `base-introuvable` : aucune base de comparaison, passer `--base=<ref>`) ; `regression` → ❌, action « corriger la régression introduite » ; `inconclusive reason=base-non-creee` → ❌ : la branche est rouge et la copie de travail de la base n'a pas pu être créée ; le dire une fois, avec cette raison et le journal `branch_log=` (comparer ses échecs aux rouges connus), et ne pas relancer tant que ni le delta ni l'environnement n'ont changé ; autre `inconclusive` → ❌, action « rendre la suite exécutable sur la base et sur la branche » (la commande doit restaurer ses dépendances), puis relancer.
3. `--reuse` rend le résultat d'une exécution aboutie quand le contenu, la commande de suite, HEAD et la base sont identiques (ligne `reused=<horodatage>`, à citer telle quelle) ; sinon la suite tourne. Limites : la clé ne couvre ni l'environnement ni les versions d'outils (après un changement d'outil, relancer sans `--reuse`) ; `inconclusive` et `skipped` ne sont jamais mémorisés ; rien n'est réutilisé quand le dossier des fiches est ignoré par Git ou contient un fichier ignoré.

Ces deux contrôles ne sont pas repo-wide : ils portent sur le delta courant et s'appliquent dans tous les modes d'adoption.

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
| check-dogfood-drift | ✅ / ❌ | <dépôt source du gabarit seulement ; ligne omise ailleurs> |
| check-text-hygiene | ✅ / ❌ | <dépôt source du gabarit seulement ; ligne omise ailleurs> |
| measure-context-size | ℹ️ | <chars total> |
| feature.progress | ✅ / ❌ | phase=<X>, blockers=<N> |
| check-review-evidence | ✅ / ❌ | <ok file=… reviewer=… verdict=… ; ou missing / stale / blocked / insufficient level=… / invalid / error> |
| review-level | ℹ️ | <REVIEW_LEVEL: trivial / standard / risky reasons=…> |
| check-baseline-regression | ✅ / ⚠️ / ❌ / ℹ️ | <ok / preexisting / skipped reason=… / regression / inconclusive reason=… ; ℹ️ non lancée en « Modification vérifiée »> |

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
