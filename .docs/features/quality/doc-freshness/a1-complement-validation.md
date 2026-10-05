# Complément A1 — validation du 2026-10-05

## Résultat et limite

Le comportement de fraîcheur demandé est implémenté, ses deux tests ciblés sont
verts, et le hook réel émet les deux co-propriétaires attendus sur la sonde.
**NO-GO de livraison dans ce worktree** : la copie
`.agents/skills/aic-ship/workflow.md` est explicitement protégée en lecture seule
par l'environnement de cette session. Sa tentative d'écriture renvoie
`PermissionError: [Errno 1] Operation not permitted`. Aucun contournement de cette
protection. Trois workflows sur quatre sont modifiés (Claude local et les deux
miroirs template). Le quatrième est fourni dans [le patch exact](aic-ship-agents.patch).

La suite complète présente aussi deux assertions d'arrêt de processus en échec
sur `test-adverse-review.sh`, reproduites sur la base `feed9cd`, sans le complément.
Cette reproduction prouve l'antériorité de cet échec dans cet environnement ;
elle n'en établit pas la cause système.

Branche vérifiée : `refactor/aic-dev-allege`. HEAD reste `feed9cd` ;
`git diff --cached --name-only` est vide. Aucun commit ni push dans le worktree.
Les commits de construction des fixtures sont limités aux dépôts temporaires.
Les nouveaux tests et les fixtures de cette session utilisent le `TMPDIR` fourni.
Les scripts existants conservent leurs propres conventions de dossiers temporaires.

## Contrat et traçabilité

- Scope primaire : `quality/doc-freshness`. HANDOFF vers le helper `_lib.sh` et
  les contrats `aic-ship`/`aic-dev`, explicitement demandés par l'utilisateur.
- `freshness.shared_exact_policy` : absence = `primary`, projet prioritaire sur
  configuration de base ; toute valeur déclarée hors `primary|all`, y compris
  vide, est une erreur explicite. Primitives réutilisées : `project_config_has`
  et `project_config_scalar`. Pas de nouvelle dépendance.
- `primary` conserve une trace suffisante au rang primaire et signale chaque
  autre fiche non tracée sur stderr, par fichier ; `all` rétablit l'obligation
  de toutes les fiches ex æquo exactes ou dossiers. Propriétaire unique,
  `touches_shared`, classement et globs multiples restent régis par le même code.
- L'étape 7 de `.ai/workflows/dev.md` assemble la description de PR ;
  `aic-dev-export-evidence.sh` copie et indexe les preuves, sans assembler cette
  description. Ce script n'a donc pas été modifié.
- Recherche de réutilisation et décisions consignées dans la fiche principale.

## Tests rouges avant, verts après

Les sorties complètes sont conservées dans `/private/tmp/claude-501/-Users-huy-Documents-dev-bob-cadrage/a55668ca-0d8c-4010-82ab-bd82f9671dba/scratchpad/codex-a1-tmp/a1-complement-evidence.OZDEbf`.

| Test et comportement | Avant correction | Après correction |
|---|---|---|
| `test-freshness-primary-coverer.sh` : « une sur deux » bloque avec `all` | Code 1, assertion en échec car le contrôle renvoyait OK | Code 0 |
| `test-freshness-shared-policy.sh` : signal par fiche et par fichier, plusieurs propriétaires, chemin avec espace | Code 1, test global à 91 assertions en échec | Code 0 |
| Même test : signal identique en staged/worktree, strict/warn, base/head et fiches hors VCS | Inclus dans le rouge précédent | Code 0 |
| Même test : tous tracés, exacts hors VCS et dossiers, aucun signal humain ni ligne stable | Assertions de non-régression | Code 0 |
| Même test : `all` rebloque, configuration de base/projet, priorité du projet, guillemets/commentaire | Inclus dans le rouge précédent | Code 0 |
| Même test : valeur inconnue, vide, guillemets vides, null, liste et booléen, erreur même en warn | Inclus dans le rouge précédent | Code 0 |
| Même test : propriétaire unique exact ou glob sans trace, deux politiques et staged/worktree/base-head | Assertions de non-régression | Code 0 |
| `test-aic-dev-workflow-contract.sh` : titre, lignes stables et aucune rubrique vide, PR et quatre workflows | Code 1, 18 assertions en échec | Code 1 dans le worktree : 3 assertions sur la copie protégée ; code 0 dans une copie jetable après application du patch |

Le scénario « deux sur deux » du test primaire contient désormais réellement
un fichier de code modifié et les deux worklogs dans le même index ; il vérifie
également l'absence de `CO-OWNER-UNTRACED:`.

## Sonde demandée : sortie exacte du hook

Dépôt jetable sous le `TMPDIR` fourni, construit à partir de `git archive HEAD`
(`.ai`, `.docs`, `.githooks`), avec les deux scripts modifiés recopiés avant le
commit de base de la fixture. Puis ajout d'un commentaire à `_lib.sh` et d'une
trace au seul worklog `core/feature-index-cache`. La sonde ne modifie pas le
worktree principal ni son index.

Périmètre indexé exact :

```text
.ai/scripts/_lib.sh
.docs/features/core/feature-index-cache.worklog.md
```

Commande : `bash .githooks/commit-msg <fichier-message>`, message
`fix(core): sonder les co-propriétaires non tracés`. Le hook délègue à
`check-commit-features.sh`, qui appelle le contrôle staged strict. Code retour :
**0**. Sortie combinée stdout/stderr, intégrale :

```text
═══ check-feature-freshness (staged) ═══
  ⚠️  .ai/scripts/_lib.sh : fiches co-propriétaires non tracées ; vérifie que ton changement ne touche pas le comportement de ces fiches.
CO-OWNER-UNTRACED: .ai/scripts/_lib.sh core/aic-shell-frontmatter-scalar
CO-OWNER-UNTRACED: .ai/scripts/_lib.sh core/aic-shell-repo-code-presence
  fichiers staged couverts : OK

✅ OK
```

## Gate demandée, exécutée sur le worktree

| Commande | Code | Résultat borné |
|---|---:|---|
| `bash tests/run-unit-tests.sh` | 1 | 86 tests, 82 verts, 4 rouges ; détails ci-dessous |
| `bash tests/smoke-test.sh` | 0 | `✅ smoke-test PASS` |
| `bash .ai/scripts/check-skills-parity.sh` | 1 | Une divergence : `.agents/skills/aic-ship/workflow.md` |
| `bash .ai/scripts/check-shims.sh` | 0 | `✅ PASS` |
| `bash .ai/scripts/check-dogfood-drift.sh` | 1 | Un miroir divergent : `.agents/skills/aic-ship/workflow.md` |
| `bash .ai/scripts/check-features.sh --no-write` | 0 | `✅ PASS`, 2 fournisseurs de capacités contrôlés, 5 index Markdown inchangés |
| `bash .ai/scripts/check-feature-docs.sh --strict quality/doc-freshness` | 0 | `✅ PASS` |
| `shellcheck -S error` sur les deux scripts runtime et les trois tests modifiés | 0 | Aucune erreur |
| `shellcheck -S error` sur les deux miroirs de scripts rendus par Jinja | 0 | Aucune erreur |
| `bash .ai/scripts/check-feature-freshness.sh --worktree --strict` | 0 | `✅ OK`, cinq lignes de co-propriétaires non tracés (ci-dessous) |
| `check-feature-docs.sh --strict` sur chaque fiche de livraison séparément | 0 | `✅ PASS` pour `workflow/aic-dev-skill` et `workflow/intentional-skills` |
| `git diff --check` | 0 | Sortie vide |

ShellCheck a aussi été tenté directement sur les sources Jinja : le bloc
`{% raw %}` de `_lib.sh.jinja` ne se parse pas comme du shell. Le contrôle pertinent
sur les miroirs a ensuite été exécuté après rendu Jinja (`project_name=ai_context`,
`docs_root=.docs`), sans modifier leurs sources pour satisfaire le linter.

Résumé exact de la suite :

```text
UNIT_TESTS: fail total=86 passed=82 failed=4 jobs=16 duration=57s logs=/private/tmp/claude-501/-Users-huy-Documents-dev-bob-cadrage/a55668ca-0d8c-4010-82ab-bd82f9671dba/scratchpad/codex-a1-tmp/unit-tests.TmbViQ
```

Les quatre tests rouges sont :

1. `test-aic-dev-workflow-contract` : trois assertions correspondant aux trois
   consignes absentes de la copie `.agents` protégée.
2. `test-dogfood-drift-extra` : attend un dépôt sans divergence après retrait
   d'un fichier de test ; la copie `.agents` diverge toujours.
3. `test-project-overlay` : contrôle la cohérence des miroirs dans sa copie du
   dépôt ; même divergence. Il n'imprime pas de diagnostic final supplémentaire.
4. `test-adverse-review` : « timeout : enfant du reviewer arrêté » et
   « timeout : enfant sourd à SIGTERM tué ».

Vérifications de causalité, sans modifier les tests pour les faire passer :

- Copie jetable du delta réel, puis application de `aic-ship-agents.patch` :
  les trois premiers tests passent, chacun code 0. Le patch est vérifié avec
  `git apply --check` avant application dans cette copie.
- Copie jetable de `git archive feed9cd` sans aucune modification :
  `bash tests/unit/test-adverse-review.sh` reproduit exactement les deux
  assertions en échec, code 1 (`adverse-base.log`).

La validation de la copie jetable ne remplace pas la gate rouge du worktree réel.
Après obtention d'un accès en écriture, appliquer depuis le worktree :

```bash
git apply .docs/features/quality/doc-freshness/aic-ship-agents.patch
```

Puis rejouer parité, contrôle des miroirs et suite complète. Aucune fusion ni
publication n'a été faite. La relecture du delta et son commit restent au mainteneur.

## Fiches co-propriétaires non tracées, à confirmer

Lignes du contrôle final de fraîcheur du worktree. Vérifie que ton changement
ne touche pas le comportement de ces fiches. Ces avertissements n'expliquent
pas le NO-GO ; leur code de contrôle est 0.

```text
CO-OWNER-UNTRACED: .ai/scripts/_lib.sh core/aic-shell-frontmatter-scalar
CO-OWNER-UNTRACED: .ai/scripts/_lib.sh core/aic-shell-repo-code-presence
CO-OWNER-UNTRACED: .ai/scripts/check-feature-freshness.sh core/features-out-of-vcs
CO-OWNER-UNTRACED: .ai/scripts/check-feature-freshness.sh core/vcs-provider-abstraction
CO-OWNER-UNTRACED: .ai/scripts/check-feature-freshness.sh quality/read-only-checks-contract
```

La réouverture de la fiche principale (`active`, phase `review`) a rendu son
index Markdown périmé. `aic.sh migrate okf-indexes --apply` a régénéré le seul
index du scope qualité ; `check-features.sh --no-write` a ensuite été rejoué.

## Fichiers modifiés ou ajoutés

La copie protégée `.agents/skills/aic-ship/workflow.md` ne figure pas dans cette
liste, puisqu'elle n'a pas pu être modifiée.

- `.ai/scripts/_lib.sh`
- `.ai/scripts/check-feature-freshness.sh`
- `.ai/workflows/dev.md`
- `.claude/skills/aic-ship/workflow.md`
- `.docs/features/core/feature-index-cache.worklog.md`
- `.docs/features/quality/doc-freshness.md`
- `.docs/features/quality/doc-freshness.worklog.md`
- `.docs/features/quality/doc-freshness/a1-complement-validation.md`
- `.docs/features/quality/doc-freshness/aic-ship-agents.patch`
- `.docs/features/quality/index.md`
- `.docs/features/workflow/aic-dev-skill.md`
- `.docs/features/workflow/aic-dev-skill.worklog.md`
- `.docs/features/workflow/intentional-skills.md`
- `.docs/features/workflow/intentional-skills.worklog.md`
- `MIGRATION.md`
- `docs/variables.md`
- `template/.agents/skills/aic-ship/workflow.md.jinja`
- `template/.ai/scripts/_lib.sh.jinja`
- `template/.ai/scripts/check-feature-freshness.sh.jinja`
- `template/.ai/workflows/dev.md.jinja`
- `template/.claude/skills/aic-ship/workflow.md.jinja`
- `tests/unit/test-aic-dev-workflow-contract.sh`
- `tests/unit/test-freshness-primary-coverer.sh`
- `tests/unit/test-freshness-shared-policy.sh`
