---
id: doc-freshness
scope: quality
title: Fraicheur documentaire des features
status: done
depends_on: []
touches:
  - .ai/scripts/check-feature-freshness.sh
  - .ai/scripts/check-commit-features.sh
  - tests/unit/test-check-feature-freshness.sh
  - tests/unit/test-freshness-primary-coverer.sh
  - tests/unit/test-freshness-unsupported-pattern-warning.sh
  - tests/unit/test-review-delta-shared.sh
  - .ai/quality/QUALITY_GATE.md
  - .github/workflows/ai-context-check.yml
  - template/.ai/scripts/check-feature-freshness.sh.jinja
  - template/.ai/scripts/check-commit-features.sh.jinja
  - template/.ai/quality/QUALITY_GATE.md.jinja
  - template/.github/workflows/ai-context-check.yml.jinja
progress:
  phase: done
  step: "égalité exacte/dossier : une fiche primaire documentée par fichier suffit ; propriétaire unique et globs inchangés ; diagnostic historique et tests avant/après conservés"
  blockers: []
  resume_hint: "relecture adverse à faire avant merge ; diagnostic et rejeu PR 10 à 12 dans doc-freshness/aic-dev-allege-diagnostic.md"
  updated: 2026-10-05
type: feature
keywords:
  - coverer primaire par spécificité de touches
  - égalité de rang entre plusieurs ex-aequo
  - touches_shared jamais bloquant au commit
  - hook commit-msg après Conventional Commits
  - crash silencieux sur un gros commit dogfood
  - pattern glob non supporté visible sur stderr
  - mode worktree sans écrire l'index
  - sévérité graduée warn puis strict
---

# Fraicheur documentaire des features

## Résumé

Filet de sécurité qui empêche de committer une évolution de comportement couverte par une feature sans toucher sa fiche ou son worklog. Bloque en local au commit et signale en CI les fiches plus anciennes que le code qu'elles couvrent.

## Objectif

Garantir qu'une evolution de comportement couverte par une feature ne puisse pas etre committee sans trace documentaire explicite.

## Périmètre

### Inclus

- Le contrôle staged au commit local (`check-feature-freshness.sh --staged --strict`) appelé par le hook `commit-msg`.
- Le rapport de fraîcheur en CI / quality gate (modes `--warn` et `--strict` sur l'historique Git).
- La résolution des features candidates via `touches:` (bloquant) et `touches_shared:` (reporting/review seulement).
- Le filet sémantique côté fiche via `check-feature-docs.sh` : sections noyau, modules conditionnels `doc.requires.*`, warnings par défaut et strict avant DONE.

### Hors périmètre

- La validation structurelle du mesh (portée par `check-features.sh`) : ici on couvre la maintenance sémantique, pas la cohérence des liens.
- Le contenu rédactionnel des fiches : le check vérifie la présence/fraîcheur, pas la justesse du texte.
- L'enforcement réseau : le contrôle bloquant local repose sur les git hooks (contournables via `--no-verify`), rattrapé par la CI.

## Invariants

- Le contrôle bloquant reste fondé sur `touches:` uniquement ; `touches_shared:` ne déclenche jamais l'obligation de fiche/worklog staged.
- Un fichier couvert par une fiche unique exige sa fiche/worklog, même avec un glob. Sans trace de cette fiche, les modes staged, worktree et diff bloquent.
- Seul le rang direct le plus précis compte. En cas d’égalité exacte ou dossier, une fiche/worklog de ce rang suffit par fichier ; une fiche moins précise ou liée par `touches_shared` ne suffit pas. Sans document primaire, toutes les candidates du rang apparaissent dans le refus.
- Plusieurs globs strictement ex æquo sans propriétaire plus précis restent non bloquants, comme avant ce lot.
- Le hook `commit-msg` appelle le mode staged strict **après** la validation Conventional Commits, jamais avant.
- La quality gate `QUALITY_GATE.md` reste bloquante avant DONE sans imposer son chargement initial (cohérence Pack A lean).

## Comportement attendu

- En commit local, les changements stages sur des fichiers couverts par `touches:` doivent etre accompagnes d'une modification de la fiche feature ou de son worklog.
- En CI / quality gate, un rapport signale les features dont le code couvert est plus recent que la fiche ou le worklog.
- Le controle bloquant reste base sur `touches:`. `touches_shared:` sert au reporting/review et ne déclenche pas l'obligation de fiche/worklog staged.

## Contrats

- Script expose : `.ai/scripts/check-feature-freshness.sh`.
- Modes :
  - `--staged --strict` bloque si un fichier stage matche une feature sans doc/worklog stage.
  - `--warn` rapporte les features potentiellement stale sans bloquer.
  - `--strict` bloque sur les features stale detectees dans l'historique Git.
- Le hook `commit-msg` appelle le mode staged strict apres validation Conventional Commits.

## Décisions

- Contrôle bloquant restreint à `touches:` ; `touches_shared:` n'alimente que reporting/review pour réduire le bruit sur les fichiers transverses (`tests/smoke-test.sh`, CHANGELOG, états projet).
- Pré-calcul des fiches/worklogs stages au lieu de rescanner tous les fichiers stages par feature candidate : évite un crash local silencieux sur les gros commits dogfood.
- `check-feature-docs.sh` complète `check-feature-freshness.sh` : la fraîcheur garantit qu'on touche la doc, le docs check garantit que la fiche reste structurée.
- Sévérité graduée : `--warn` par défaut (ne casse pas le legacy), `--strict` avant DONE et en CI bloquante.
- **Trace par fichier partagé, au rang primaire** : la recherche de précision reste inchangée ; `blocking_coverers` reçoit les documents du delta et cesse de réclamer les autres ex æquo dès qu’un primaire est documenté. Le propriétaire unique reste obligatoire. Les modes staged, worktree, diff et les fiches hors VCS appliquent le même helper.
- Recherche de réutilisation : `features-search.sh freshness`, `features-for-path.sh .ai/scripts/check-feature-freshness.sh`, lecture de `_score_touch_pattern`, `features_matching_path_ranked`, `staged_has_doc_for_feature` et du contrat des capacités. **Étendre** `blocking_coverers` sous la racine canonique `.ai/scripts` ; aucune nouvelle capacité ni nouveau registre. Le miroir distribue la même implémentation.
- Les données seules sont insuffisantes : les capacités `aic-shell/feature-frontmatter-scalar` et `aic-shell/repo-code-presence` sont des propriétaires légitimes de portions de `_lib.sh` ; `check-utility-capabilities.sh` exige leur fichier d’implémentation en `touches`. Les métadonnées ne désignent pas de fonction ou de portion du fichier. Reclasser l’une comme simple consommatrice serait inexact ; extraire les implémentations élargirait le lot. Le diagnostic avant toute édition et le rejeu sont conservés dans [le rapport du lot](doc-freshness/aic-dev-allege-diagnostic.md).

## Validation

- `tests/unit/test-check-feature-freshness.sh` couvre le staged strict, le multi-feature et la non-régression du crash gros commit.
- `tests/unit/test-review-delta-shared.sh` vérifie que `touches_shared:` reste non bloquant pour la fraîcheur staged.
- `tests/unit/test-freshness-primary-coverer.sh` verrouille le contrat (a') : exact-primaire documenté passe, 0 doc bloque, tie exact/dossier 1/N passe, tie 0/N bloque, doc secondaire seule bloque, dispatcher reclassé → owner seul, `--worktree` idem `--staged` sans écrire l'index.
- `tests/unit/test-freshness-unsupported-pattern-warning.sh` verrouille que `blocking_coverers()` ne strippe plus le warning matcher (`2>/dev/null`) : un `touches:` avec pattern non supporté (ex. classe glob contenant `/`) reste visible sur stderr au lieu d'être avalé silencieusement.
- Au commit local : `check-feature-freshness.sh --staged --strict` via le hook `commit-msg` (un fichier couvert sans doc/worklog stage bloque).
- En CI : `check-feature-freshness.sh --warn` puis `--strict` selon le contexte ; `check-feature-docs.sh` en warning sur les projets legacy.
- Clôture 2026-07-03 : `test-check-feature-freshness`, `test-freshness-primary-coverer`, `test-review-delta-shared`, `test-stop-turn-doc-gate` et `test-check-commit-features-relevance` PASS ; `check-feature-freshness.sh --warn` OK avec un warning historique non bloquant sur `workflow/claude-skills`.

## Cross-refs

Aucune dependance de feature declaree.

## Historique / décisions

- 2026-10-05 : lot A1 de la mission aic-dev. Tests rouges avant le changement, puis verts ; une trace parmi les ex æquo exacts ou dossiers suffit par fichier. Propriétaire unique, glob unique, rang secondaire et warnings du matcher inchangés. Rejeu historique : minimum de worklogs exigés 8 → 5 (PR 10), 12 → 7 (PR 11), 8 → 5 (PR 12), sans changer les métadonnées des fiches.

- 2026-09-11 (Réouverture, constat remonté par un mainteneur consommateur `fxp.accesscontrol`, overlay v1.3.3) : un commit `feat:` touchant deux agrégats partagés (`TicketsServiceCollectionExtensions.cs`, `AdminPlatformEndpointExtensions.cs`) a été refusé avec dix-sept fiches sans rapport listées comme non documentées, du seul fait que ces fichiers n'avaient **aucun** coverer exact — le rang de spécificité maximal devenait alors celui des globs larges, rendant tous les globs ex-aequo et bloquants d'un coup. Le commentaire de `blocking_coverers` annonçait ces globs « advisory, NON bloquants » sans cette réserve : corrigé, avec renvoi vers le contournement (revendiquer le fichier en `touches:` exact). Le message d'erreur `--strict` (`run_staged_check`) ne nommait aucun remède : il liste désormais les deux options (documenter une des fiches candidates, ou revendiquer le fichier en `touches:` exact si aucune ne couvre). Constat vérifié : `touches_shared` exempte la fiche qui le déclare mais ne dégrade pas le rang des autres coverers, donc il n'aide pas ce cas. `tests/unit/test-freshness-primary-coverer.sh` et `test-check-feature-freshness.sh` PASS (changement additif, aucune assertion de comportement modifiée). Le comportement en cascade lui-même (faut-il exclure les globs larges seuls du rang bloquant, ou introduire un agrégat partagé projet) reste un arbitrage ouvert, non tranché dans ce lot ; de même pour la portée du `check-feature-freshness.sh --staged --strict` final de `check-commit-features.sh`, inconditionnel pour tous les types de commit alors que le hook pre-commit lui-même est non bloquant.
- 2026-09-11 (arbitrage tranché) : piste A retenue — un glob (tier 1) reste advisory même seul, si aucun coverer tier ≥2 (exact ou dossier) n'existe pour le fichier ; `blocking_coverers` n'émet plus rien quand le rang max atteint est tier 1. Compromis assumé : un fichier significatif couvert seulement par un glob large ne bloque plus jamais rien tant qu'aucune fiche ne le revendique plus précisément — accepté comme prolongement du `--warn` déjà en vigueur pour ces cas. Nouveau scénario de régression dans `test-freshness-primary-coverer.sh` (deux globs sans coverer exact, 0 doc → PASS), vérifié discriminant contre l'ancien comportement (`git show 600a419:...` bloque, le nouveau passe). Piste B (agrégat partagé projet) et C (statu quo) écartées ; `resume_hint` documente le signal de réouverture si A s'avère trop permissif en usage réel.
- 2026-09-11 (correction post-implémentation, même jour) : **la piste A ci-dessus était trop large.** `tests/unit/test-stop-turn-doc-gate.sh` (cas `core/sample`, une seule fiche, `touches: [src/**]`, 0 doc) a viré rouge au smoke test complet — un fichier couvert par UNE SEULE fiche via glob doit bloquer (moat), ce que « rang max = tier 1 → rien ne bloque » désarmait pour tout owner glob unique, pas seulement pour le vrai cas de cascade (plusieurs fiches ex-aequo). Règle corrigée dans `blocking_coverers` : le rang max tier 1 n'est exempté que s'il y a **au moins 2 coverers ex-aequo à ce rang** (même tier, même prefix_len, même wildcards — ex. deux fiches déclarant littéralement le même glob d'infra partagée) ; un glob seul, sans concurrent, reste bloquant comme avant. Le scénario de régression précédent (`broad-a '[src/**]'` / `broad-b '[src/sub/**]'`, préfixes différents) ne testait en réalité PAS un tie — corrigé en deux scénarios distincts : glob seul → BLOCK (nouveau, garde la régression `core/sample`), globs strictement identiques ex-aequo → PASS. Les deux vérifiés discriminants contre l'ancien script. `test-stop-turn-doc-gate.sh` et toute la suite `check-feature-freshness`/`check-commit-features` re-passées PASS.
- 2026-09-11 (arbitrage clos) : option **A retenue — statu quo.** Le `check-feature-freshness.sh --staged --strict` final de `check-commit-features.sh` reste inconditionnel pour tous les types de commit (`feat:`, `fix:`, `chore:`, `docs:`...), pas seulement `feat:`. Décision du mainteneur, sans restriction par type de commit ni passage en `--warn` pour `chore:`/`docs:` (options B et C écartées). Aucun changement de code : `check-commit-features.sh` (+ miroir) inchangés. Ce point clôt les quatre pistes ouvertes par le retour consommateur `fxp.accesscontrol` du 2026-09-10.
- 2026-09-08 : en appel depuis Stop, la fraîcheur réutilise l'index et le plan
  de matchers fournis au lieu de les reconstruire. Le mode standalone conserve
  sa construction temporaire read-only. Le cleanup retourne toujours 0 et les
  sorties/codes `--staged`, `--worktree` et `--strict` restent inchangés.
- 2026-05-03 : correction d'une regression multi-feature : un fichier couvert par plusieurs fiches exige alors une fiche/worklog stage pour chaque feature candidate (règle remplacée le 2026-10-05 par une trace primaire par fichier). Ajout d'un test unitaire dédié.
- 2026-05-03 : introduction de `touches_shared` comme surface non bloquante pour la fraîcheur staged. Objectif : réduire le bruit sur les fichiers transverses (`tests/smoke-test.sh`, CHANGELOG, états projet) sans perdre la visibilité dans les rapports.
- 2026-05-03 : simplification du controle staged. Le script pre-calcule les fiches/worklogs stages au lieu de rescanner tous les fichiers stages pour chaque feature candidate, ce qui evite un crash local silencieux sur gros commits dogfood.
- 2026-04-29 : creation du filet de securite doc/code freshness pour completer `check-features.sh`, qui valide la structure mais pas la maintenance semantique.
- 2026-05-04 : quality gate reformulée pour ne plus impliquer le chargement initial de `QUALITY_GATE.md`; elle reste bloquante avant DONE, en cohérence avec Pack A lean.
- 2026-05-04 : ajout de `check-feature-docs.sh` pour compléter le filet sémantique côté fiche : sections noyau, modules conditionnels via `doc.requires.*`, warnings par défaut et strict avant DONE.
- 2026-07-03 : DONE documentaire. Les contrats staged/worktree/read-only/provider VCS sont livrés ; les warnings historiques restent volontairement en `--warn` et ne bloquent pas la clôture.
- 2026-08-07 : correction documentaire de `QUALITY_GATE.md` (+ miroir) après la bascule des hooks Codex : le gate Stop est désormais décrit comme généré par défaut quand `codex` est sélectionné, avec opt-out `enable_codex_hooks=false`. Le moteur de fraîcheur et la garantie git/CI ne changent pas.
- 2026-10-04 (traversée par `quality/review-evidence-gate`) : `QUALITY_GATE.md` (+ miroir) ajoute deux lignes à la frontière auto/humain (revue du delta exact, non-régression hors cadrage) et deux items d'evidence ; les contrats de fraîcheur du fichier sont inchangés. Ligne dans la fiche, worklog scellé.
