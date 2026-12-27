# Quality Gate — ai_context

Cette validation est **BLOQUANTE** après toute modification. « Modification
vérifiée », y compris sans commit, en exige la gate proportionnée,
sans suite complète : Evidence points 1 à 4 et décision d'impact doc ; le reste
est réservé à « Prêt à livrer ».
« Prêt à livrer » exige la validation complète, suite complète comprise.
« Lecture terminée » (aucune modification durable du dépôt) ne l'exige pas.
Définition des trois états et de la gate proportionnée :
`.ai/workflows/quality-gate.md`. À lire avec `.ai/index.md`.

## Frontière auto / humain

| Critère | Gate automatisé | Décision humaine avant la fin d'une modification |
|---|---|---|
| Structure feature mesh | `check-features.sh --no-write` en CI | Vérifier que le scope/id choisi reste cohérent |
| Complétude fiche | `check-feature-docs.sh --strict <scope/id>` sur la fiche fermée avant DONE (tous modes d'adoption) ; run repo-wide `--strict` en CI source et en `adoption_mode=strict` côté template | Confirmer que la fiche raconte le vrai contrat |
| Couverture code→feature | `check-feature-coverage.sh --strict` en CI source ; `adoption_mode=strict` côté template | Créer/rattacher une fiche si le fichier orphelin est légitime |
| Fraîcheur doc | `check-feature-freshness.sh --staged --strict`, `--worktree --strict`, et `--base/--head --strict` sur PR | Décider si une doc absente est acceptable uniquement avec justification explicite |
| Evidence build/tests | Commandes lancées localement et rapportées | Choisir les checks pertinents au delta |
| Revue du delta exact | « Prêt à livrer » seulement (hors gate proportionnée). `check-review-evidence.sh [<scope/id>] [--staged]` : preuve déposée pour l'empreinte courante (`delta-fingerprint.sh`) ; `aic-ship` refuse `GO` sans elle | Vérifier chaque constat de la revue avant de l'endosser ; le script ne juge pas la justesse |
| Profondeur de la revue | `review-level.sh [--staged]` calcule `trivial`, `standard` ou `risky` ; `risky` admet un débat, une preuve `adverse-review` croisée (`crossed: yes`) ou une preuve portant `review_note: revue non croisée` quand un seul fournisseur répond | Relever le niveau si le risque le justifie ; une sortie vide, tronquée ou en erreur ne vaut jamais `go` |
| Non-régression hors cadrage | « Prêt à livrer » seulement (hors gate proportionnée). `check-baseline-regression.sh` : suite complète (`quality.full_test_cmd`) sur la branche puis, si rouge, sur la base ; `regression` et `inconclusive` (base non rejouable) bloquent, `skipped` est dit, jamais présenté comme vert | Nommer un rouge préexistant dans la PR ; décider quoi faire d'un `skipped` |
| Liens vers les règles métier | `aic.sh knowledge check-links --gate --copies --reviews` en Phase 1 de `.ai/workflows/quality-gate.md` : informatif, liens bloquants si `knowledge.links_strict: true`, copies restantes sans lien bloquantes si `knowledge.copies_strict: true` ; règles publiées sans relecture métier ni relecture croisée valide **bloquantes par défaut**, informatives si `knowledge.reviews_strict: false` ; en mode strict, un lien vers un autre dépôt non vérifiable bloque aussi (chemins du poste dans `.ai/neighbors.local`) | Copie qui diverge de sa référence : `.ai/workflows/business-knowledge.md`, « Reprise des fiches existantes » |
| Risk ledger / doc impact | Non mécanisé | Déclarer les risques et la décision doc impact |

## Utilitaires et capacités techniques

- Appliquer `.ai/rules/utility-reuse.md` : preuve de recherche, décision justifiée,
  emplacement canonique et fiche de capacité ; vérifier aussi les helpers locaux.
- `check-features.sh --no-write` inclut le contrôle structurel des capacités.
- NO-GO de revue si une nouvelle mécanique générique contourne la racine commune
  ou si sa création ne porte aucune recherche documentée. Les doublons de sens
  non déclarés restent à détecter en revue, pas par le seul contrôle du mesh.

## Evidence (obligatoire)

Avant d'annoncer « Prêt à livrer », fournir les six points ; avant « Modification vérifiée », les points 1 à 4 (gate proportionnée) :

1. **Diff ciblé** des fichiers touchés (pas de `git diff` complet).
2. **Build** vert (commande locale + nom).
3. **Tests** passés sur le périmètre touché (commande + résultat).
4. **Lint / format** OK si le projet en a.
5. **Preuve de revue** (« Prêt à livrer » seulement) : une revue déposée dans `.docs/features/<scope>/<id>/review/` avec l'empreinte du delta courant et d'un niveau qui couvre le risque du delta (`review-level.sh` : débat pour `risky` avec cockpit et deux fournisseurs ; sinon passe adverse croisée avec `crossed: yes`, ou même fournisseur en contexte neuf avec `review_note: revue non croisée` ; passe adverse pour `standard`, relecture en session pour `trivial`) ; `check-review-evidence.sh` rend `ok`. Un `missing`, `stale`, `blocked`, `insufficient`, `invalid` ou `error` est un NO-GO.
6. **Non-régression** (« Prêt à livrer » seulement ; pas exigée pour « Modification vérifiée ») : `check-baseline-regression.sh --reuse` rend `ok`, `preexisting` ou `skipped` ; `regression` et `inconclusive` sont des NO-GO. `inconclusive reason=base-non-creee` (copie de la base impossible à créer) reste NO-GO : le dire une fois et ne pas relancer tant que ni le delta ni l'environnement n'ont changé. La commande de suite complète est project-owned (`quality.full_test_cmd` dans `.ai/project/config.yml`).

### Essai réel

Pour tout changement de comportement, dès « Modification vérifiée ». Des tests verts ne prouvent pas que la vraie commande marche.

1. Lancer le produit comme l'utilisateur le fera : `bash .ai/scripts/aic.sh essai <arguments>` si `quality.try_cmd` est déclaré, sinon la commande du projet.
2. Utiliser le changement, puis essayer de le casser : entrée vide, étrange ou énorme, interruption, deux fois la même action, option désactivée. Jamais sur de vraies données ni par une action définitive.
3. Dire ce qui a été lancé et ce que cela a montré. Si rien ne démarre, donner l'erreur et écrire « non essayé » (`aic.sh essai --non "<raison>"`).

## Risk Ledger (par tâche non triviale)

Lister explicitement :

- Changements breaking ?
- Migrations de données / schéma ?
- Impact sur la sécurité / auth / tenancy ?
- Compatibilité arrière cassée ?

Si une case est cochée → confirmation utilisateur avant merge.

## Doc Impact Decision (obligatoire)

Avant d'annoncer « Modification vérifiée » ou « Prêt à livrer », déclarer l'une des décisions suivantes :

- **A — Aucun impact doc** : changement interne sans effet comportemental, justifié en une ligne.
- **B — Worklog seulement** : avancement, fix mineur ou décision locale sans changement de contrat.
- **C — Fiche feature mise à jour** : comportement, contrat, dépendance, scope, permission, API, UX ou règle métier modifiée.

Si la décision est **C**, la fiche feature concernée doit être modifiée dans le même changement. Si un fichier couvert par `touches:` est modifié, le hook `commit-msg` bloque le commit tant que la fiche feature ou son worklog associé n'est pas staged.

## Feature mesh (obligatoire)

**Toute** tâche qui ajoute ou modifie du comportement, même petite, **DOIT** créer / mettre à jour un fichier feature sous `.docs/features/<scope>/<id>.md`. Ce qui bloque par script est décrit plus bas.

- Un fichier par feature, nommé par `id` stable (ex : `authz-tenant-guard.md`).
- Rangé dans le dossier du **scope** qui l'implémente (`back/`, `front/`, `architecture/`, `security/`).
- Frontmatter YAML complet : voir `.docs/FEATURE_TEMPLATE.md`.
- Cross-refs obligatoires si la feature dépend d'une autre (`depends_on: ["back/foo", "security/bar"]`).

## Fraîcheur documentaire (BLOQUANT au commit)

- `bash .ai/scripts/check-feature-freshness.sh --staged --strict` vérifie qu'un changement staged sur du code couvert par `touches:` inclut aussi la fiche feature ou son worklog.
- `bash .ai/scripts/check-feature-freshness.sh --base=<base> --head=<head> --strict` bloque un diff PR qui change du code couvert sans fiche/worklog dans le même diff.
- `bash .ai/scripts/check-feature-freshness.sh --warn` signale les features dont le code couvert est plus récent que la documentation.
- `bash .ai/scripts/check-feature-docs.sh --strict <scope/id>` bloque les sections manquantes ou trop vides **de la fiche fermée** avant DONE. Le run repo-wide `--strict`, lui, n'est appliqué que par la CI source et par `adoption_mode=strict` : ailleurs il reste en warnings — sauf pour les fiches `status: done`, toujours bloquantes par contrat du script — pour qu'une fiche legacy encore ouverte ne fasse pas échouer une session qui ne la touche pas.
- En CI, le mode historique `--warn` reste informatif pour éviter les faux positifs sur l'historique importé ; le diff PR est contrôlé en strict.

## Fraîcheur en fin de tour (gate Stop — Claude)

Ferme la fenêtre « édité → vérifié → *done* annoncé, mais ni commité ni doc à jour » — le moment exact où ni le gate commit (`--staged`) ni le mode historique ne voient l'édit.

- Le hook `Stop` unique `bash .ai/scripts/stop-sequence.sh` lance d'abord le gate read-only `stop-doc-gate.sh` (→ `check-feature-freshness.sh --worktree --strict` sur tout le working tree : staged + non-stagé + untracked) puis l'archivage. Le gate **bloque la fin de tour** si un chemin **substantiel** (périmètre `coverage` : `roots` + `extensions`) couvert par une feature a changé sans que sa fiche ou son worklog soit modifié dans le même working tree.
- Signal **présence-based**, jamais basé sur des timestamps de commit : il vise l'édit non encore commité, pas la « staleness » d'historique (qui reste en `--warn`, cf. ci-dessus).
- **Sévérité différenciée** : fraîcheur = **bloquant** ; orphelin (chemin substantiel couvert par **aucune** feature) = **avertissement** non bloquant (créer/rattacher une fiche est un jugement scope/id non automatisable).
- **Tests rapides** (facultatif) : si `quality.fast_test_cmd` est posée dans `.ai/project/config.yml`, elle tourne en fin de tour quand le contenu hors documentation a changé. Un rouge bloque une fois par contenu, puis il est rejoué et affiché ; un vert est réutilisé. `AIC_TEST_GATE=off` coupe ce contrôle. Elle ne remplace pas la suite complète de « Prêt à livrer ».
- **Essai réel** (facultatif) : si `quality.try_cmd` est posée, un changement que personne n'a essayé est signalé une fois par contenu, sans bloquer. Documentation et tests seuls ne demandent rien ; « non essayé » avec sa raison est accepté. Le contrôle prouve qu'un essai a tourné sur ce code, pas qu'il était bon. `AIC_TRY_GATE=off` le coupe. Git seulement.
- Anti-boucle : `stop_hook_active` relâche le gate ; échappatoire tracée : `AIC_DOC_GATE=off` (WIP multi-tour, refactor pur).
- **Garantie stable = git + CI**, pas le hook agent. Le gate Stop est une couche de forcing branchée par défaut côté Claude et, depuis le 2026-08-07, côté Codex quand cet agent est sélectionné (`.codex/hooks.json`, opt-out `enable_codex_hooks=false`, protocole `decision:block` partagé) ; les agents sans hooks restent couverts par `.githooks/commit-msg` (`--staged --strict`) et la CI. Comme les hooks Stop tournent **en parallèle** (ordre non garanti), l'ordre gate → archivage est assuré en les **sérialisant** dans `stop-sequence.sh` côté Claude (sinon `auto-worklog-flush` auto-toucherait le worklog et neutraliserait le gate).
- Read-only : index temporaire (`mktemp`), aucune écriture de `.ai/.feature-index.json`.

## Commits — Conventional Commits (BLOQUANT)

Tous les commits respectent le format :

```
<type>[(scope)][!]: <description>
```

Types autorisés : `feat`, `fix`, `refactor`, `chore`, `test`, `docs`, `style`, `perf`, `ci`, `build`, `revert`.

Règles :

- **`feat:`** → oblige à toucher un fichier `.docs/features/<scope>/*.md` dans le même commit. Bloqué par `.githooks/commit-msg`.
- **`fix:` / `refactor:`** sur du code de feature → entrée au worklog (fiche `done` : ligne d'Historique).
- Tout autre type (`chore`, `docs`, `test`, ...) → pas d'obligation feature, mais le type doit refléter la nature réelle du commit.

Pas de "skip doc" implicite : si tu hésites entre `feat` et `refactor`, c'est probablement `feat`.

## Scope checklist (par scope)

| Scope | Items bloquants |
|---|---|
| core | Pack A lean lu, HANDOFF clair si cross-scope |
| quality | Evidence + feature mesh + Conventional Commits |
| workflow | Commits fr, pas de full diff |
