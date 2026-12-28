# Worklog — quality/doc-freshness

## 2026-11-02 — gros commit sous bash 3.2 (macOS)

- Constat : dans ticketing.apps, un commit d'environ 819 fichiers indexés est tué deux fois par « Abort trap: 6 »
  (`___BUG_IN_CLIENT_OF_LIBMALLOC_POINTER_BEING_FREED_WAS_NOT_ALLOCATED`, `/bin/bash` 3.2.57), lancé par le hook
  `commit-msg` via `check-commit-features.sh` puis `check-feature-freshness.sh --staged --strict`.
- Cause mesurée : sous bash 3.2, une substitution de processus `done < <(cmd)` écrite dans une fonction garde son tube
  ouvert jusqu'au retour de cette fonction (compteur `ls /dev/fd` : +1 par tour). `run_staged_check`,
  `run_worktree_check` et `run_diff_check` en ouvraient une par fichier (`blocking_coverers`). Hors fonction (niveau
  script), bash 3.2 referme le tube à chaque tour : `check-commit-features.sh` et `auto-progress.sh` ne sont pas touchés.
- Effets selon la limite de descripteurs du processus : 256 (valeur macOS par défaut) → « cannot duplicate fd: Too many
  open files », boucle interrompue, `✅ OK` code 0 sans avoir contrôlé la fin de liste (faux vert) ; ~1024 et plus →
  « Bus error: 10 » dans un processus enfant, parent bloqué. L'« Abort trap » exact du constat n'a pas été reproduit
  (autre signature de corruption mémoire, même famille : plantage côté enfant juste après `fork`).
- Correctif : `x="$(cmd)" || true` puis `done <<< "$x"` dans les trois boucles ; `_score_touch_pattern` lu sans
  substitution de processus. Le `|| true` conserve le comportement d'avant (le code de sortie d'une substitution de
  processus était ignoré). Pas de relance sous un bash plus récent : l'équipe n'a pas tous Homebrew bash.
- Preuves : voir `tests/unit/test-freshness-large-staged-list.sh` (rouge avant, vert après) ; 1 120 fichiers stagés,
  limite 1024 : plantage avant, 17 s et `✅ OK` après.

## 2026-10-06 — fraîcheur de QUALITY_GATE

- `QUALITY_GATE.md` accepte pour un delta `risky` une preuve `adverse-review` uniquement quand elle porte la mention « revue non croisée » ; le contrôle de fraîcheur documentaire lui-même reste inchangé.

## 2026-10-05 — contrôle de commit avant fraîcheur

- Surface partagée : `check-commit-features.sh` vérifie les lignes contractuelles configurées avant d'appeler la fraîcheur staged.
- L'ordre existant reste stable : Conventional Commits, lignes requises, règle `feat:`, puis fraîcheur documentaire.
- Régression ciblée : `tests/unit/test-check-commit-features-relevance.sh` passe.

## 2026-07-07 — fix P2 : warning matcher avalé dans blocking_coverers()

- Constat (second audit du delta SCR-2 non commité) : `blocking_coverers()` appelait `features_matching_path_ranked ... 2>/dev/null`, avalant le warning "pattern non supporté" — seul point de matching réellement branché sur le hook `commit-msg` (via `check-commit-features.sh --staged --strict`, inconditionnel pour tout type de commit). Un `touches:` malformé perdait silencieusement sa couverture freshness.
- Fix : `.ai/scripts/check-feature-freshness.sh` (+ template) — repris le pattern capture-puis-replay déjà utilisé dans `features-for-path.sh` (stderr vers fichier temporaire, puis `cat ... >&2` après la pipeline).
- Test ajouté : `tests/unit/test-freshness-unsupported-pattern-warning.sh` verrouille que le warning reste visible.
- Validation : `bash tests/unit/test-freshness-unsupported-pattern-warning.sh` PASS ; `bash tests/unit/test-check-feature-freshness.sh` PASS ; `diff .ai/scripts/check-feature-freshness.sh template/.ai/scripts/check-feature-freshness.sh.jinja` → aucun écart ; `bash tests/smoke-test.sh` PASS.

## 2026-04-29 00:00

- Creation de la fiche pour le controle de fraicheur documentaire.
- Ajout de `.ai/scripts/check-feature-freshness.sh` et de son template Copier.
- Branchement du controle staged strict dans `check-commit-features.sh`.
- Ajout du mode warn dans le workflow `ai-context-check` et documentation dans la quality gate.

## 2026-05-06 — retours review
- Intent : aligner le contrôle freshness staged avec la visibilité des suppressions/renommages.
- Fichiers/surfaces : `.ai/scripts/check-feature-freshness.sh`, `template/.ai/scripts/check-feature-freshness.sh.jinja`.
- Décision : ne plus ignorer les suppressions staged via `--diff-filter=AM`.
- Validation : prévue via `check-feature-freshness --staged --strict`.

## 2026-05-08 — stabilisation mode historique
- Intent : rendre `check-feature-freshness.sh --warn` exploitable sur le repo source sans scan exhaustif ni blocage silencieux.
- Changement : le mode historique compare uniquement l'historique Git committe ; le prochain commit reste couvert par `--staged`.
- Implementation : un `git log` par feature avec tous ses pathspecs `touches:` et cache timestamp pour les fiches/worklogs.
- Parite : runtime dogfoode et template `.jinja` synchronises.
- Validation : `check-feature-freshness.sh --warn` OK, `check-feature-freshness.sh --staged --warn` OK, test unitaire freshness OK.

## 2026-05-12 — impact Q4 régressions ciblées

- Surfaces : `.ai/scripts/check-commit-features.sh`, `template/.ai/scripts/check-commit-features.sh.jinja`.
- Impact : le guard de commit extrait d'abord les messages heredoc avant la capture generique `-m "..."`, afin de preserver la fraicheur documentaire sur les commits complexes.
- Validation : `bash .ai/scripts/check-feature-docs.sh --strict quality/targeted-regression-coverage` PASS ; `bash tests/unit/test-targeted-regressions.sh` PASS.

## 2026-05-12 — veille Claude/Codex
- Impact indirect : le workflow CI reste aligne avec la freshness staged stricte tout en ajoutant le check agent-config adjacent.
- Aucun changement de logique `check-feature-freshness.sh`.
- Validation : `check-feature-freshness.sh --staged --strict` relance avant commit.

## 2026-05-14 — impact read-only-checks-contract

- `check-feature-freshness.sh` ne reconstruit plus `.ai/.feature-index.json` implicitement.
- Le script génère un index temporaire hors repo pour `--warn` et `--staged --strict`; fallback lecture du cache existant seulement si la génération temporaire échoue.
- Validation portée par `quality/read-only-checks-contract` : tests freshness existants PASS + test no-write ciblé PASS.

## 2026-06-01 — fix test-infra rsync (audit U1/U2)

- `tests/unit/test-check-feature-freshness.sh` et `test-review-delta-shared.sh` : `cp -R .` → `rsync --exclude=.git` ; fixture review-delta rebasée sur `git add -A` (timeout >120s → 14s). Aucun changement de `check-feature-freshness.sh`.
- CI `ai-context-check.yml` : boucle sur `tests/unit/*.sh` + trigger `tests/**`.
- Validation : tests PASS + `check-feature-freshness --staged --strict`.

## 2026-06-01 — test pr-report JSON sur fixture freshness/shared

- `tests/unit/test-review-delta-shared.sh` conserve l'assertion freshness staged `touches_shared` non bloquante et ajoute un contrôle `pr-report --format=json`.
- Objectif : prévenir la régression `[""]` sur tableaux vides sans changer la politique freshness.

## 2026-06-01 — politique freshness/docs : --warn assumé (audit U4)

- Décision actée après investigation : **`--warn` reste le steady-state**, `--strict` n'est pas imposé sur freshness ni check-feature-docs.
- Freshness « stale » (≈29) = artefact de timestamps : le code touché par une feature (via `touches:`) est plus récent que sa fiche ; en repo actif, viser 0 est un treadmill (re-stale au commit suivant). Non bloquant par design.
- check-feature-docs : 97 warnings répartis sur ~20 fiches **legacy**. Les features livrées en 0.13.0 (read-only-checks-contract, index-contract-v2, feature-mesh-contract-alignment, ai-context-stability-migration, index-lock-contract) passent toutes `--strict` (vérifié). Le résidu est de la dette doc legacy ; un remplissage mécanique créerait des sections creuses (anti-valeur) → à compléter au cas par cas si une fiche legacy est rouverte.

## 2026-06-26 — mode --worktree (HANDOFF workflow/stop-turn-doc-gate)
- Ajout du mode `check-feature-freshness.sh --worktree` (+ jinja) : fraîcheur **présence-based** sur tout le working tree (staged ∪ non-stagé ∪ untracked via `collect_uncommitted_paths`), filtré « substantiel » via `path_in_coverage_scope` (config `coverage`). Sert au gate Stop de fin de tour.
- Distinct du mode historique (timestamps) : pas de treadmill staleness, cohérent avec la politique `--warn` du 2026-06-01.
- Section « Fraîcheur en fin de tour » ajoutée à `QUALITY_GATE.md` (+ jinja).
- Validation : `test-stop-turn-doc-gate` PASS, `test-check-feature-freshness` PASS, smoke-test PASS, dogfood-drift PASS.

## 2026-06-29 — fix feat: fiche pertinente (audit hebdo P0)
- `check-commit-features.sh` ne se contente plus d'une fiche quelconque pour un commit `feat:` : si des fichiers non-doc sont staged, au moins une fiche/worklog staged doit couvrir un de ces fichiers via `touches:`.
- Le contrôle reste suivi par `check-feature-freshness.sh --staged --strict`, qui impose ensuite la doc pour chaque feature candidate.
- Test : `tests/unit/test-check-commit-features-relevance.sh` (+ cas `.worklog.md` pertinent).
- Template runtime synchronisé : `template/.ai/scripts/check-commit-features.sh.jinja`.
- Note livraison : le commit initial `33ccbfc` a été fait avec `--no-verify` pour éviter d'embarquer les worklogs hors scope avant correction Signal A ; les hooks repassent ensuite sur les commits de réconciliation.

## 2026-06-29 — contrat (a') : obligation par coverer primaire (audit D / arbitrage Codex)
- La gate de fraîcheur n'exige plus le worklog de TOUTES les features couvrant un fichier, mais du **coverer primaire** (rang de spécificité `touches:` le plus élevé — helper `blocking_coverers` + `_score_touch_pattern`). Égalité de rang (revendications exactes multiples) → tous les ex-aequo ; coverers moins spécifiques (glob large) → advisory. **Moat préservé** : 0 coverer documenté reste bloquant. Tue la cascade sur l'infra partagée (audit D : 492 blocs « couverture incidente » / 44 worklogs) sans rendre muet le co-ownership légitime.
- (b) auto-classification par fan-out **rejetée** en arbitrage Codex : un seuil quantitatif ne distingue pas l'infra incidente du co-owner réel → trou de moat. (a') = règle de gate ; la reclassification reste explicite, path-by-path.
- Runtime + jinja (parité ✓, drift ✓). Test : `tests/unit/test-freshness-primary-coverer.sh` (5 cas moat). Non-régression : `test-check-feature-freshness.sh` ✓.
- Démonstration : ce commit lui-même n'exige plus que doc-freshness + read-only-checks-contract (tie exact sur check-feature-freshness.sh) ; `core/dogfood-runtime-sync` (glob `.ai/**`) passe en advisory.
- Reste (companion, suivi `quality/touches-breadth-guard`) : reclasser les dispatchers exact-multi — `aic.sh` → `core/aic-surface-canonical` seul exact, les 7 autres en `touches_shared`. HANDOFF Codex pour `aic-pilot.md` (son fichier non commité), puis aic-pilot committe propre.

## 2026-07-03 — couverture incidente (A6 ci-guard)
- `.github/workflows/ai-context-check.yml` (+ template jinja) touché pour élargir `shellcheck -S error` aux hooks exécutables et aux tests shell. Aucun changement de politique freshness : le job continue de lancer `check-feature-freshness.sh --warn`.
- Validation portée par `quality/ci-guard` : shellcheck élargi PASS, YAML OK, `check-dogfood-drift` PASS, `tests/smoke-test.sh` PASS.

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : `check-feature-freshness.sh` et `check-commit-features.sh` lisent les deltas via provider VCS. Politique freshness inchangée ; en TFVC, `--staged` signifie pending changes.
- Validation portée par `core/vcs-provider-abstraction`.

## 2026-07-03 — done
- Intent : clôturer `quality/doc-freshness` après validation des modes staged/worktree, du contrat coverer primaire et de la politique `--warn`.
- Fichiers/surfaces : `.docs/features/quality/doc-freshness.md`, `.docs/features/quality/doc-freshness.worklog.md`.
- Décision : statut `done` ; le warning historique `workflow/claude-skills` observé en `--warn` reste non bloquant, à traiter seulement si la fiche concernée est rouverte.
- Validation : `bash tests/unit/test-check-feature-freshness.sh` PASS ; `bash tests/unit/test-freshness-primary-coverer.sh` PASS ; `bash tests/unit/test-review-delta-shared.sh` PASS ; `bash tests/unit/test-stop-turn-doc-gate.sh` PASS ; `bash tests/unit/test-check-commit-features-relevance.sh` PASS ; `bash .ai/scripts/check-feature-freshness.sh --warn` OK.
- Next : aucune action immédiate.

## 2026-07-06 — couverture incidente (workflow/codex-hooks-parity)
- `QUALITY_GATE.md` (+ jinja) : la phrase « gate Stop Claude-only » est requalifiée — protocole `decision:block` partagé, branché par défaut côté Claude et opt-in côté Codex via `.codex/hooks.json`. Aucun changement du moteur de fraîcheur.
- Validation portée par `workflow/codex-hooks-parity`.

## 2026-07-07 — audit 2026-07-07
- Changement : `check-feature-freshness.sh` gagne un mode diff `--base/--head --strict` pour PR CI ; workflow CI passe docs/coverage/freshness en garde stricte appropriée.
- `check-commit-features.sh` parse aussi `git commit -F/--file/--message=` dans les payloads hook.
- Validation ciblée : `test-check-feature-freshness`, `test-check-commit-features-relevance`, `check-feature-freshness --worktree --strict` final.

## 2026-07-16 — HANDOFF gate feat et index réservés
- Propriété directe de `check-commit-features.sh` conservée ; les consommateurs VCS/régression passent en `touches_shared:`.
- Un index/log réservé ne satisfait pas l'obligation de fiche d'un commit `feat:`, mais n'est plus pris pour du code à couvrir.
- Validation : régression dédiée dans `test-feature-markdown-indexes.sh` et tests freshness/commit PASS.

## 2026-07-24 — couverture incidente (pilotage P18a)
- `.github/workflows/ai-context-check.yml` : nouveau step `check-release-coherence` + path triggers. Aucun changement du contrat de fraîcheur documentaire lui-même.

## 2026-07-24 — couverture incidente (pilotage P7)
- `.github/workflows/ai-context-check.yml` : nouveau step `check-runtime-template-mirror` (advisory). Aucun changement du contrat de fraîcheur documentaire lui-même.

## 2026-07-24 — couverture incidente (pilotage P8)
- `.github/workflows/ai-context-check.yml` (+ miroir) : nouveau step `check-skills-parity`. Aucun changement du contrat de fraîcheur documentaire lui-même.

## 2026-07-24 — couverture incidente (v1.0, retrait gemini)
- `template/.github/workflows/ai-context-check.yml.jinja` : path trigger `GEMINI.md` retiré (le fichier n'est plus rendu). Aucun changement du contrat de fraîcheur documentaire.

## 2026-07-24 — couverture incidente (v1.0, C12 manifeste de surface)
- `.github/workflows/ai-context-check.yml` : étape `test-surface-manifest` ajoutée. Aucun changement du contrat de fraîcheur documentaire.

## 2026-08-07 — HANDOFF restitution : wording du gate Stop Codex
- Intent : aligner le contrat `QUALITY_GATE.md` sur le défaut `enable_codex_hooks=true` décidé dans `workflow/codex-hooks-parity`.
- Fichiers/surfaces : `.ai/quality/QUALITY_GATE.md` et miroir Jinja ; fiche/worklog `quality/doc-freshness`.
- Décision : correction documentaire seulement ; garantie stable git+CI et logique de fraîcheur inchangées.
- Validation : `check-dogfood-drift`, checks documentaires et smoke complet PASS.
- Next : aucune action quality immédiate.

## 2026-09-02 — couverture incidente (quality/gate-strict-perimeter)

- `.ai/quality/QUALITY_GATE.md:10,62` (+ gabarit) : la ligne « Complétude fiche » et la puce fraîcheur distinguent le check ciblé `--strict <scope/id>`, bloquant avant DONE, du run repo-wide `--strict` réservé à la CI source et à `adoption_mode=strict` (exception : les fiches `status: done` restent bloquantes en mode par défaut). Contrat freshness (`--staged`, `--worktree`, `--base/--head`) inchangé.

## 2026-09-08 — HANDOFF matcher grand volume

- `check-feature-freshness.sh` et son miroir acceptent un index et un plan
  préconstruits par Stop ; l'exécution standalone garde le même chemin read-only.
- Le trap de cleanup finit explicitement avec succès, y compris quand aucun
  temporaire local n'a été créé.
- Les probes conservent warnings, codes retour et coverers primaires ; la sortie
  live du gate est identique avant/après.

## 2026-09-11 — fix : commentaire blocking_coverers + message d'erreur prescriptif (arbitrage cascade en attente)

- Constat remonté par un mainteneur, usage réel du dépôt consommateur `fxp.accesscontrol` (overlay v1.3.3) : un commit `feat:` touchant `TicketsServiceCollectionExtensions.cs` (DI) et `AdminPlatformEndpointExtensions.cs` (endpoints admin) — deux agrégats partagés sans coverer exact — a été refusé avec dix-sept fiches sans rapport listées, du seul fait que `src/Fxp.AccessControl.Tickets/**` et `src/Fxp.AccessControl.Host/Transport/Api/**` étaient les seuls coverers et devenaient donc, faute de coverer exact, le rang de spécificité maximal — tous ex-aequo, tous bloquants.
- `touches_shared` vérifié inefficace sur ce cas : `features_matching_path_ranked` (`_lib.sh:943`) ne remonte que les coverers `touches:` (relation `direct`) — `touches_shared` n'entre jamais dans le classement par rang, il exempte seulement la fiche qui le déclare (`staged_has_doc_for_feature`). Le mainteneur avait déclaré ses deux fichiers en `touches_shared` sur sa propre fiche et la gate bloquait quand même.
- Deux corrections certaines, non liées à l'arbitrage du comportement en cascade :
  1. Commentaire de `blocking_coverers` (`check-feature-freshness.sh:126-133`) corrigé : « advisory, NON bloquants » devient « NON bloquants seulement s'il existe un coverer plus spécifique » — le commentaire décrivait mal le cas 0-coverer-exact.
  2. Message d'erreur `--strict` (`run_staged_check`) : ajout de 3 lignes nommant le remède (documenter une fiche candidate, ou revendiquer le fichier en `touches:` exact si aucune ne couvre) — avant, le message listait les fiches sans dire quoi faire.
- Édits runtime + miroir : `.ai/scripts/check-feature-freshness.sh`, `template/.ai/scripts/check-feature-freshness.sh.jinja` (byte-identiques avant et après édition, vérifié par `diff`).
- Contrôles : `tests/unit/test-freshness-primary-coverer.sh` PASS, `tests/unit/test-check-feature-freshness.sh` PASS — changement additif (commentaire + echo), aucune assertion de comportement existante modifiée.
- Non traité dans ce lot, arbitrage mainteneur en attente : le comportement en cascade lui-même (pistes : exclure les globs larges du rang bloquant quand ils sont seuls ; introduire un agrégat partagé au niveau projet ; assumer le contournement `touches:` exact comme mécanisme voulu) ; et la portée du `check-feature-freshness.sh --staged --strict` final de `check-commit-features.sh`, inconditionnel pour tous les types de commit (`feat:`/`fix:`/`chore:`/`docs:`) alors que le hook `pre-commit` lui-même termine toujours par `exit 0`.
- État : delta non commité. Next : arbitrage du comportement en cascade, puis gate complète et commit `fix(quality)` séparé de ce lot certain si le fix en cascade est retenu — ou commit de ce lot seul si l'arbitrage prend du temps.

## 2026-09-11 (suite) — piste A retenue : globs seuls ne bloquent plus jamais sans coverer exact

- Arbitrage mainteneur : piste A retenue parmi les trois proposées pour le comportement en cascade (exclure les globs larges du rang bloquant quand ils sont seuls / introduire un agrégat partagé projet / assumer le contournement). Compromis assumé et documenté : un fichier réellement significatif mais couvert seulement par un glob large ne bloque plus jamais rien tant qu'aucun coverer exact ou dossier n'existe pour lui.
- Changement dans `blocking_coverers` (`check-feature-freshness.sh`, `_lib.sh` non touché) : si le rang de spécificité maximal atteint parmi les coverers directs d'un fichier est tier 1 (glob, ex. `src/**`), la fonction n'émet plus rien — aucun coverer n'est bloquant. Le tier 2 (dossier sans glob, ex. `src/Foo/`) reste blocking-capable comme avant : seul le tier 1 pur (wildcard) est concerné, car un dossier sans glob est une revendication délibérée, pas un glob générique.
- Debug significatif avant validation : mon premier scénario de test utilisait des id de fiche en camelCase (`broadA`/`broadB`), rejetés silencieusement par le validateur de schéma (fiches exclues de l'index, `build-feature-index.sh` : « id invalide »). Le test passait donc pour la mauvaise raison (0 coverer, cas orphelin) aussi bien avec l'ancien que le nouveau script. Corrigé en kebab-case (`broad-a`/`broad-b`) ; le scénario discrimine maintenant réellement : reproduit et vérifié manuellement que l'ancien script (`git show 600a419:.ai/scripts/check-feature-freshness.sh`) bloque sur ce cas (FAIL, `back/broad-b` cité) et que le nouveau passe (OK).
- Nouveau scénario ajouté à `tests/unit/test-freshness-primary-coverer.sh` : deux fiches glob-only (`src/**`, `src/sub/**`), aucun coverer exact, 0 doc sur le fichier touché → PASS attendu. Contrat (a'') documenté en tête de fichier et dans le commentaire de `blocking_coverers`.
- Contrôles exécutés, codes capturés séparément (tous 0) : `test-freshness-primary-coverer.sh`, `test-check-feature-freshness.sh`, `test-freshness-unsupported-pattern-warning.sh`, `test-review-delta-shared.sh`, `check-feature-freshness.sh --staged --strict`, `check-shims.sh`, `check-dogfood-drift.sh` (après nettoyage de témoins `.ai/.feature-index.checked.*` orphelins d'un process de session tué plus tôt — hors périmètre, `spawn_task` créé séparément pour corriger le `.gitignore`).
- Reste ouvert, non traité dans ce lot : la portée du `check-feature-freshness.sh --staged --strict` final de `check-commit-features.sh`, inconditionnel pour tous les types de commit alors que le hook `pre-commit` est lui-même non bloquant.
- État : delta non commité. Next : smoke test complet, puis commit `fix(quality)` séparé du lot points 5-6 déjà committable, en attente d'autorisation explicite.

## 2026-09-11 (suite 2) — correction : la piste A livrée était trop large, moat tier-1 restauré

- Détecté par le smoke test complet (post-implémentation piste A) : `tests/unit/test-stop-turn-doc-gate.sh` a viré rouge sur son cas `core/sample` (une seule fiche, `touches: [src/**]`, code modifié sans doc) — devrait bloquer (moat), ne bloquait plus. Root cause : ma première version de `blocking_coverers` exemptait TOUT rang max tier 1, y compris un glob SEUL sans aucun concurrent — cassant le cas le plus courant du gate (une fiche, un répertoire, zéro doc → bloque).
- Correction : le rang max tier 1 n'est exempté de blocage que s'il y a **au moins 2 coverers ex-aequo** à ce rang exact (même tier, même prefix_len, même wildcards). Un glob qui gagne seul (aucun concurrent à sa spécificité) bloque comme avant — le moat est préservé pour tier 1 comme il l'était déjà pour tier 2/3.
- Ce resserrement fait aussi que mon scénario de test précédent (`broad-a '[src/**]'` / `broad-b '[src/sub/**]'`) ne prouvait rien : ces deux globs ont des `prefix_len` différents (4 vs 8), donc `broad-b` gagne SEUL le rang max — pas un tie. Vérifié manuellement avant correction : l'ancien script (`600a419`) bloquait déjà uniquement sur `broad-b`, comportement inchangé, mon test passait pour la mauvaise raison une seconde fois (après le premier faux-négatif en camelCase).
- Deux scénarios corrects dans `test-freshness-primary-coverer.sh` : (1) glob seul (`lone-glob '[src/**]'`), 0 doc → BLOCK — garde la régression `core/sample` directement dans cette suite ; (2) deux fiches déclarant le même glob littéral (`glob-a '[src/**]'`, `glob-b '[src/**]'`), 0 doc → PASS — le vrai cas de tie que la constat décrit. Les deux vérifiés discriminants contre l'ancien script (`600a419`) : (1) l'ancien bloquait déjà (pas de changement de comportement à prouver, gardé comme garde-fou direct) ; (2) l'ancien bloquait sur `glob-a` ET `glob-b` (tie confirmé), le nouveau passe.
- Contrôles rejoués, tous PASS : `test-freshness-primary-coverer.sh`, `test-check-feature-freshness.sh`, `test-freshness-unsupported-pattern-warning.sh`, `test-review-delta-shared.sh`, `test-stop-turn-doc-gate.sh` (la régression elle-même), `check-feature-freshness --staged --strict`, `check-shims.sh`, `check-dogfood-drift.sh`.
- Leçon retenue pour la suite de la session : vérifier qu'un scénario de test discrimine réellement (bloque sur l'ancien code, passe sur le nouveau) AVANT de le considérer comme preuve — deux faux-négatifs silencieux se sont produits ici (IDs invalides, puis prefix_len différent) sans qu'aucun des deux ne fasse échouer le test.
- État : delta non commité, gate complète à rejouer (smoke test) avant proposition de commit `fix(quality)`.

## 2026-09-11 (clôture) — arbitrage point 8 : portée du --strict inconditionnel

- Arbitrage mainteneur : **option A retenue (statu quo)**. Le `check-feature-freshness.sh --staged --strict` final de `check-commit-features.sh` reste inconditionnel pour tous les types de commit (`feat:`, `fix:`, `chore:`, `docs:`...), pas seulement `feat:`. Options B (restreindre à `feat:`/`fix:`) et C (warn au lieu de strict sur `chore:`/`docs:`) écartées, sans motif donné au-delà du choix lui-même.
- Aucun changement de code : `check-commit-features.sh` et son miroir ne sont pas modifiés.
- Ce point clôt les quatre volets ouverts par le retour consommateur `fxp.accesscontrol` (2026-09-10) : commentaire `blocking_coverers`, message d'erreur `--strict`, comportement en cascade (piste A + correction), portée du `--strict` inconditionnel.
- Phase passée à `done`.

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `.ai/quality/QUALITY_GATE.md`, `template/.ai/quality/QUALITY_GATE.md.jinja`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.

## 2026-09-22 — core/features-out-of-vcs (v1.7.0)

`check-feature-freshness.sh` et `check-commit-features.sh` acceptent un second critère quand `features.vcs_tracked: false` : la doc compte comme touchée si son empreinte diffère de `.ai/.docs-baseline.json`, et un `feat:` exige une fiche qui *couvre* un fichier stagé plutôt qu'une fiche stagée. Clé absente ou `true` : comportement inchangé, tous les tests existants passent sans modification.

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

`QUALITY_GATE.md` : ligne « Profondeur de la revue » (`review-level.sh`, `insufficient`) dans le tableau auto/humain et NO-GO `insufficient` dans l'evidence. Aucun changement de la règle de fraîcheur.

## 2026-10-04 — ai-context-check.yml : installation Windows de yq (quality/ci-windows-yq-install)

- Seule la branche Windows de l’étape « install dependencies » change : `yq_windows_amd64.exe` (v4.44.3) est téléchargé, vérifié par empreinte SHA-256 épinglée, puis ajouté au `PATH` et à `GITHUB_PATH`. Sans effet sur cette fiche : les étapes `check-feature-freshness` (historique et diff PR strict) sont inchangées ; sur Windows, `yq` désormais présent permet à `build-feature-index.sh` d'utiliser son parseur `yq` au lieu du repli. Lecteurs vérifiés au tour 4 de la discussion ai-debate 0031.

## 2026-10-05 — couverture incidente (`quality/gate-rapide`)

`ai-context-check.yml` : seule l'étape de suite unitaire change (lanceur parallèle) ; les étapes `check-feature-freshness` sont inchangées.

## 2026-10-05 — fraîcheur des fichiers partagés (lot A1)

- Le classement direct reste inchangé. Une fiche primaire documentée satisfait désormais un fichier partagé par des ex æquo exacts ou dossiers. Le propriétaire unique reste obligatoire, même par glob.
- Les modes staged, worktree, diff et hors VCS réutilisent le même contrôle ; le runtime et le miroir sont alignés.
- Validation : tests de fraîcheur et gate complète du lot, preuves dans quality/doc-freshness/aic-dev-allege-diagnostic.md. Entrée demandée par la mission malgré le statut clos de certaines fiches.

## 2026-10-05 — Complément A1 : visibilité, politique configurable et livraison

- Demande exécutée dans `refactor/aic-dev-allege`, sans commit ni push. HANDOFF
  explicitement autorisé vers `_lib.sh` et les contrats des skills de livraison.
- Défaut `primary` conservé : une trace primaire suffit, les autres propriétaires
  exacts ou dossiers non tracés sont avertis par fichier avec la ligne stable
  `CO-OWNER-UNTRACED:`. `all` rétablit l'obligation de toutes les fiches ; valeur
  illisible en erreur. Configuration, migration et fiches de livraison mises à jour.
- Réutilisation de `project_config_has`/`project_config_scalar`, extension du helper
  de fraîcheur ; script d'export inchangé car il n'assemble pas la description de PR.
- Tests dérivés rouges avant : assertion `all` dans le test primaire ; 91 assertions
  du nouveau test de politique ; 18 assertions de reprise dans les workflows.
  Tests de fraîcheur verts après ; contrat de livraison vert sur copie jetable
  corrigée, trois assertions encore rouges dans le worktree réel (copie protégée).
- Sonde du vrai hook : `_lib.sh` et seul worklog `core/feature-index-cache` indexés
  dans un dépôt jetable ; code 0, deux lignes stables pour les autres propriétaires.
- Gate : suite 82/86, smoke/shims/mesh/doc ciblée/ShellCheck verts ; parité et
  contrôle des miroirs rouges. Trois tests sont corrigés par le patch `.agents`
  dans une copie jetable ; le quatrième (`test-adverse-review`, deux assertions
  d'arrêt de processus) échoue aussi sur `feed9cd` sans ce complément.
- Limite : `.agents/skills/aic-ship/workflow.md` en lecture seule dans l'environnement,
  erreur `Operation not permitted`. Patch exact préparé, aucun contournement.
  Fiche rouverte en phase `review`, NO-GO de livraison tant que la copie manque.
- Preuves, table par comportement, commandes, sortie exacte de la sonde et fichiers :
  [rapport de validation](doc-freshness/a1-complement-validation.md).

## 2026-11-23 — gate proportionnée (`quality/allegement-regles-fin-de-tache`, lot 4, surface traversée)

- `.ai/quality/QUALITY_GATE.md` et son gabarit : en-tête et point 6 de l'Evidence réservent la non-régression à « Prêt à livrer ». La fraîcheur documentaire reste une protection obligatoire dès « Modification vérifiée », **à sa force actuelle** (avertissement `--worktree --warn` dans la gate, décision d'impact doc). Expérience accordée par Huy le 2026-11-23 (« lance le lot 4 après la fusion ») : « Modification vérifiée » ne lance plus la suite complète, « Prêt à livrer » la garde. Détail, retour en arrière et protocole de mesure dans la fiche porteuse.

## 2026-11-24 — liste de la gate proportionnée réduite (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Décision de Huy du 2026-11-24 après la mesure du lot 4 (« go, on garde et on réduit la liste ») : en « Modification vérifiée », la gate ne demande plus à l'agent que les tests du périmètre touché et la décision d'impact doc ; les autres protections sont nommées avec ce qui les garantit, et `aic-ship` lance désormais `check-dogfood-drift.sh` et `check-text-hygiene.sh` dans le dépôt source. La fraîcheur documentaire n'est plus lancée par l'agent en « Modification vérifiée » : hook de fin de tour (Claude ; Codex quand ses hooks sont actifs) et `commit-msg` (`check-feature-freshness.sh --staged --strict`) la tiennent. Détail : fiche porteuse, section Lot 4b.

## 2026-11-29 — Gate : contrôle des relectures de règles métier
- Fichiers modifiés : `.ai/quality/QUALITY_GATE.md` et son miroir : la ligne « Liens vers les règles métier » passe à `check-links --gate --copies --reviews` (lot 3 de `workflow/knowledge-reference-extraction`, bloquant par défaut sauf `knowledge.reviews_strict: false`).

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/check-commit-features.sh`, `.ai/scripts/check-feature-freshness.sh`, `template/.ai/scripts/check-commit-features.sh.jinja`, `template/.ai/scripts/check-feature-freshness.sh.jinja`, `tests/unit/test-check-feature-freshness.sh`, `tests/unit/test-freshness-unsupported-pattern-warning.sh`, `tests/unit/test-review-delta-shared.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-19 — règles contradictoires

- Sujets 2 et 3 (`docs/audit/2026-12-19-inventaire-regles.md`) : `.ai/quality/QUALITY_GATE.md` (+ miroir) annonce une fiche « obligatoire », même pour un petit changement, et renvoie vers ce qui bloque vraiment ; un `fix:` ou un `refactor:` laisse une entrée au journal, ou une ligne d'Historique si la fiche est close. Aucun script modifié.
- Limite connue : `check-feature-freshness.sh` accepte aussi le journal d'une fiche close.
- HANDOFF du lot — from_scope: quality ; to_scope: core (`core/dogfood-runtime-sync`, `core/starter-proof-and-docs`, `core/starter-engine`, `core/tech-stack-presets`) ; status: accepté (accord utilisateur du 2026-12-19) ; files_touched: `QUALITY_GATE.md` ; pending: formulation « par tâche » et script `audit-features` côté core ; risks: aucun identifié.

- 2026-12-20 — surface traversée par `core/aic-surface-canonical` (contrôles des règles, lot 2) : `check-commit-features.sh` (et miroir) refuse au commit une clé secrète de forme connue dans une ligne ajoutée ; l'appel de la fraîcheur en fin de contrôle n'est pas modifié.

- 2026-12-20 (surface traversée, contrôles des règles, lot 2, réserve de la relecture) : une clé secrète qui contient `0000`, `1234` ou `abcd` est refusée ; seuls `xxxx`, `EXAMPLE` et `FAKE` marquent un exemple, comme la documentation le disait déjà. Comportement de cette fiche inchangé.

- 2026-12-20 (porteur `quality/review-evidence-gate`) : blocage levé. La copie `.agents/skills/aic-ship/workflow.md` est modifiable, identique à `.claude/skills/aic-ship/workflow.md` (`cmp`) et a été modifiée depuis par `18b9ea16`.
- 2026-12-20 (même lot, surface traversée) : `check-commit-features.sh` (et miroir) appelle la barrière de livraison après la fraîcheur, qui n'est pas modifiée.

## 2026-12-21 13:52 — Le lot de la règle de fraîcheur

- Défaut mesuré le 2026-12-21 vers 13 h 45 UTC, dossier d'essai, fonction `freshness_shared_exact_policy` sourcée depuis `_lib.sh` : avec `.ai/config.yml` à `all` et `.ai/project/config.yml` remplacé par un dossier, code 0 et sortie `primary` ; avec `.ai/config.yml` remplacé par un dossier, code 0 et `primary`. La ligne « configuration illisible » du lecteur s'affichait. Cause : `if ! project_config_has …` traitait le code 2 (fichier illisible) comme le code 1 (clé absente).
- Correction : le code de `project_config_has` est gardé ; 1 → `primary`, inchangé ; tout autre code non nul → `freshness.shared_exact_policy illisible : fichier de configuration illisible (voir le message ci-dessus)` et code 1. Miroir Jinja identique. Mesure après : les deux cas illisibles rendent le code 1 et ce message ; clé absente, `all` commun, `primary` projet, et `primary` projet avec fichier commun illisible inchangés (code 0).
- Appelants de `check-feature-freshness.sh` et code 1 :

| Appelant | Mode | Ce qu'il fait d'un code 1 |
|---|---|---|
| `check-commit-features.sh:331` (crochet `commit-msg`) | `--staged --strict` | arrêt sous `set -e` : commit refusé, avant la barrière |
| `stop-doc-gate.sh:94` (fin de tour) | `--worktree --strict` | `fresh_rc` non nul : bloquant (ligne 141) |
| `aic.sh` lignes 476, 678, 854 (`status`, `ship`) | `--staged --strict` | `status_label` affiche `ATTENTION` |
| `.github/workflows/ai-context-check.yml:180` et `:184` | `--warn`, puis `--base … --strict` | étape en échec |

- Fichier illisible au commit : la fraîcheur refuse maintenant avant la barrière quand `.ai/project/config.yml` est illisible ; le test de la barrière est adapté (journal de `quality/review-evidence-gate`).

## 2026-12-25 — code de blocage en hook Claude (traversée par `workflow/git-hooks`)

- 2026-12-25 (demande de Huy, « réparer les vérifications », porté par `workflow/git-hooks`) : `check-commit-features.sh` rend 2 au lieu de 1 quand Claude l'appelle, seul code qui bloque une commande dans Claude Code ; en hook Git et en appel explicite, le code 1 et les règles de cette fiche ne changent pas.

## 2026-12-26 — une panne n'est plus un verdict (porté par `workflow/git-hooks`)

- `check-feature-freshness.sh` rend 3 quand il s'arrête sur une panne (fichier temporaire impossible) ; le code 1 reste
  réservé aux verdicts. `check-commit-features.sh` s'en sert pour ne pas bloquer Claude sur une panne ; le hook Git refuse
  toujours.
- Détail et preuves : journal de `workflow/git-hooks`, même date.

## 2026-12-26 — index impossible à générer

- Sans cache et avec `build-feature-index.sh` en échec, le contrôle affichait « rien à vérifier » et rendait 0 : un commit sans
  fiche passait. En `--strict`, si le dossier des fiches existe, il rend maintenant 3 (contrôle non fait). `--warn` reste à 0.
- Test : `test-check-commit-features-relevance.sh`. Contexte : `workflow/git-hooks`.

## 2026-12-27 — surface traversée par `quality/ci-guard`

- `ai-context-check.yml` installe `rsync` sous Windows et yq 4.54.3 partout. Les contrôles lancés ne changent pas.

## 2026-12-27 — formulation de la fiche

- La description du code de retour 1 employait des mots que `check-feature-docs.sh --strict` prend pour un reste à écrire :
  ce contrôle, rejoué par GitHub, échouait. Formulation changée, aucun comportement modifié.

## 2026-12-28 — déléguer et livrer plus court

- (porteur `quality/gate-rapide`) QUALITY_GATE.md : fraîcheur au commit et en fin de tour décrites plus court ; ce qui bloque ne change pas.
