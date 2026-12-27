# Procédure interne — quality-gate

**Goal** : verdict factuel de la validation complète, avant `feat:`, commit, PR ou
`feature-done`. Zéro interprétation, uniquement des checks déterministes.

**États de fin de tâche** (définition de référence, résumée ailleurs). **Lecture terminée** : la tâche n'a modifié durablement aucun fichier du dépôt, ni par édition ni par commande (tests compris) ; les fichiers temporaires et caches internes des commandes de lecture ne comptent pas ; en cas de doute, la traiter comme une modification ; aucune validation de livraison. **Modification vérifiée** : après toute modification, même sans commit, la gate proportionnée ci-dessous, sans suite complète, avec les docs impactées. **Prêt à livrer** : la validation complète, suite complète comprise, sans allègement ; seul état qui autorise commit, PR ou `feature-done`, après accord humain.

**Gate proportionnée** (expérience, lots 4 et 4b de `quality/allegement-regles-fin-de-tache`). Pour « Modification vérifiée », sans suite complète : ne lancer ni `check-baseline-regression.sh` ni les Phases 1 à 3 bis, réservées à « Prêt à livrer ». À faire par l'agent lui-même :
1. **Tests du périmètre touché** : commande et résultat, avec build et lint s'il y en a (`.ai/quality/QUALITY_GATE.md`, Evidence, points 1 à 4).
2. **Essai réel** si le comportement change (`.ai/quality/QUALITY_GATE.md`, Essai réel).
3. **Décision d'impact doc** : fiche ou worklog à jour (`.ai/quality/QUALITY_GATE.md`, Doc Impact Decision).

Protections garanties ailleurs, à ne pas lancer en « Modification vérifiée » :
- **Fraîcheur documentaire** (`check-feature-freshness.sh`) : hook de fin de tour (Claude ; Codex quand ses hooks sont actifs) et, pour tout agent, hook `commit-msg` (`--staged --strict`).
- **Preuve de relecture liée au delta exact** (`check-review-evidence.sh`), **contrats de fiche** (`check-features.sh --no-write`, `check-feature-docs.sh --strict <scope/id>`), **gabarits et dérive** (`check-shims.sh`, `check-skills-parity.sh`, `check-agent-config.sh`, `check-ai-references.sh`, `check-dogfood-drift.sh` dans le dépôt source), **hygiène du texte** (`check-text-hygiene.sh`, dépôt source) : la validation complète de « Prêt à livrer » les exige (Phases 1 à 3 bis, `feature-done`) ; `aic-ship` applique ces mêmes Phases 1 à 3 et refuse le GO sans preuve de relecture.

Une suite complète lancée quand même compte : son résultat n'est jamais ignoré.

**Role** : Inspecteur. Lecture seule, pas de correction.

**Procedure chain** : (travail) → **`.ai/workflows/quality-gate.md`** → (corrections si no-go) → `.ai/workflows/feature-done.md` ou `git commit`.

## PHASES

Les Phases 1 à 3 bis forment la validation complète de « Prêt à livrer » (et de `feature-done`). En « Modification vérifiée », appliquer seulement la gate proportionnée, en tête de cette procédure.

### Phase 1 — Checks structurels
```bash
bash .ai/scripts/aic.sh ship
```
Cette commande lance tous les contrôles structurels dans l'ordre, sans s'arrêter au premier échec, et imprime leur tableau (contrôle, nature, état, détail), puis un extrait des sorties ❌ et ⚠️. La liste et ses options vivent à un seul endroit, `structural_checks` dans `.ai/scripts/aic.sh` : ne pas la recopier ici ni lancer les contrôles un par un. Prévoir un délai d'au moins cinq minutes.

- **Code de retour non nul ⇒ NO-GO** : un contrôle bloquant a échoué (❌). Un avertissement seul rend 0. Ne pas masquer ce code par un tube.
- Liens métier : informatifs, sauf si `knowledge.links_strict` ou `knowledge.copies_strict` vaut `true` ; règles non relues ou prévues bloquantes sauf `knowledge.reviews_strict: false` (`.ai/workflows/business-knowledge.md`).
- Les autres lignes du rapport (preuve de revue, non-régression) donnent un état : elles ne remplacent pas les Phases 3 et 3 bis.

Ces checks sont **repo-wide** : ils photographient l'état du dépôt, pas le travail de la session. Une fiche legacy incomplète ou un orphelin hérité y apparaît en ⚠️, à une exception près : une fiche `status: done` incomplète reste ❌ même en mode par défaut (contrat de `check-feature-docs.sh` : sections et placeholders d'une fiche close sont toujours bloquants). Ce ❌ est hérité mais légitime — compléter la fiche ou la rétrograder, ne pas contourner. La complétude de la fiche que la session ferme se vérifie en **ciblé** en Phase 3, et elle est bloquante dans tous les modes.

### Phase 2 — Observabilité
```bash
bash .ai/scripts/measure-context-size.sh
```
Si total chars > **5000** → warn (contexte gonflé, envisager passer des features en `done` ou splitter).

### Phase 3 — Feature en cours (si scope spécifié)
Si l'utilisateur passe `<scope/id>` en argument :
1. `bash .ai/scripts/check-feature-docs.sh --strict <scope/id>` → **bloquant quel que soit `adoption_mode`** : la fiche que la session ferme doit être complète (même exigence que `.ai/workflows/feature-done.md`).
2. `bash .ai/scripts/aic.sh ship <scope/id>`, à la place de la commande de la Phase 1 : **no-go** si blocage ouvert ; avertit si phase hors `test`, `review`, `done` ou journal sans entrée des 14 derniers jours.

### Phase 3 bis — Revue du delta et non-régression (bloquantes)
```bash
bash .ai/scripts/check-review-evidence.sh [<scope/id>] [--staged]   # « Prêt à livrer » seulement (hors gate proportionnée)
bash .ai/scripts/check-baseline-regression.sh --reuse   # « Prêt à livrer » seulement (hors gate proportionnée)
```
1. `REVIEW_EVIDENCE` : `ok` attendu (une revue déposée pour l'empreinte exacte du delta, verdict `go` ou `go avec réserves`, au niveau exigé par `review-level.sh` : `trivial`, `standard` ou `risky`). `missing`, `stale`, `invalid` (preuve hors contrat) ou `error` (empreinte ou niveau impossible) → ❌, action « relancer `aic-review` sur le delta courant » (« corriger puis relancer » pour `blocked` ; `insufficient` : la preuve ne couvre pas le niveau exigé, action « refaire la revue au niveau exigé » : `risky` demande un débat AI Debate avec cockpit et deux fournisseurs, sinon `adverse-review.sh --out` croisé avec `crossed: yes` ou du même fournisseur en contexte neuf avec `review_note: revue non croisée` ; `standard` demande `adverse-review.sh --out` ; `trivial` demande une relecture en session déposée). Le niveau est calculé, jamais abaissé. Ne pas ajouter `--warn` : le mode informatif est réservé au rapport `aic.sh ship`. Sans fichier stagé, ne pas passer `--staged` ; ajouter `--require-delta` quand un changement est attendu (un delta vide ne doit pas passer pour `ok`).
2. `BASELINE`, pour « Prêt à livrer » seulement ; en « Modification vérifiée », ligne `non lancée — réservée à « Prêt à livrer »` (ℹ️, jamais présentée comme verte). `ok` ou `preexisting` (rouge présent sur la base, à nommer) → ✅ ; `skipped` → ⚠️ « non-régression non vérifiée » avec sa raison (`quality.full_test_cmd-absent` : suite non configurée ; `base-introuvable` : aucune base de comparaison, passer `--base=<ref>`) ; `regression` → ❌, action « corriger la régression introduite » ; `inconclusive reason=base-non-creee` → ❌ : la branche est rouge et la copie de travail de la base n'a pas pu être créée ; le dire une fois, avec cette raison et le journal `branch_log=` (comparer ses échecs aux rouges connus), et ne pas relancer tant que ni le delta ni l'environnement n'ont changé ; autre `inconclusive` → ❌, action « rendre la suite exécutable sur la base et sur la branche » (la commande doit restaurer ses dépendances), puis relancer.
3. `--reuse` rend le résultat d'une exécution aboutie quand le contenu, la commande de suite, HEAD et la base sont identiques (ligne `reused=<horodatage>`, à citer telle quelle) ; sinon la suite tourne. Limites : la clé ne couvre ni l'environnement ni les versions d'outils (après un changement d'outil, relancer sans `--reuse`) ; `inconclusive` et `skipped` ne sont jamais mémorisés ; rien n'est réutilisé quand le dossier des fiches est ignoré par Git ou contient un fichier ignoré.

Ces deux contrôles ne sont pas repo-wide : ils portent sur le delta courant et s'appliquent dans tous les modes d'adoption.

### Phase 4 — Journal de preuve complet

Conserver le résultat de chaque check dans ce rapport structuré. Cette structure
est celle du journal ou de l'artefact de preuve ; elle n'impose pas la forme du
message adressé à l'utilisateur. En « Modification vérifiée », le rapport se limite
aux lignes de la gate proportionnée (tests du périmètre, décision d'impact doc) et
à une ligne `validation complète — réservée à « Prêt à livrer »` (ℹ️, jamais présentée comme verte).

```
## Quality gate — <scope/id ou repo>

| Contrôle | Nature | État | Détail |
|---|---|---|---|
<lignes de la Phase 1 : reprendre telles quelles celles qu'imprime `aic.sh ship`>
| check-feature-docs --strict <scope/id> | bloquant | ✅ / ❌ | <complétude de la fiche fermée ; ligne omise si la gate est lancée sans scope> |
| measure-context-size | informatif | ℹ️ | <chars total> |
| feature.progress | bloquant | ✅ / ❌ | phase=<X>, blockers=<N> |
| check-review-evidence | bloquant | ✅ / ❌ | <ok file=… reviewer=… verdict=… ; ou missing / stale / blocked / insufficient level=… / invalid / error> |
| review-level | informatif | ℹ️ | <REVIEW_LEVEL: trivial / standard / risky reasons=…> |
| check-baseline-regression | bloquant | ✅ / ⚠️ / ❌ / ℹ️ | <ok / preexisting / skipped reason=… / regression / inconclusive reason=… ; ℹ️ non lancée en « Modification vérifiée »> |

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
