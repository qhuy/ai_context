---
id: template-engine
scope: core
title: Moteur de template copier (profils + scopes conditionnels)
status: done
depends_on: []
touches:
  - copier.yml
  - docs/variables.md
  - tests/unit/test-upgrade-v014-to-v1.sh
touches_shared:
  - docs/upgrading.md
  - README.md
  - README_AI_CONTEXT.md
  - .ai/scripts/aic.sh
  - template/**
progress:
  phase: done
  step: "commandes de maintenance Copier et smoke complet validés"
  blockers: []
  resume_hint: "aucune action immédiate ; rouvrir si une nouvelle variable Copier, un nouveau rendu conditionnel ou un contrat install/update change"
  updated: 2026-08-07
type: feature
keywords:
  - quatre profils du minimal au fullstack custom
  - gemini déprécié sans artefact rendu
  - adoption_mode découple les hooks du contexte
  - prévisualiser une mise à jour avec template-diff
  - changer l'emplacement par défaut des fiches
  - update réapplique les diffs sans écraser mes ajouts
  - un routeur unique vers chaque script dédié
  - bloque une version de Copier trop ancienne
---

# Moteur de template copier

## Résumé

`copier.yml` + `template/` génèrent le contexte AI dans un projet cible : profils de scope, presets tech optionnels, shims conditionnels par agent, hooks/CI selon le mode d'adoption, et cycle `install → update` non destructif. C'est la surface d'industrialisation du framework.

## Objectif

Industrialiser la génération du contexte AI dans n'importe quel projet via `copier copy gh:huyqdt/ai_context .`. Quatre profils (`minimal`, `backend`, `fullstack`, `custom`) déterminent les scopes générés.

## Périmètre

### Inclus

- Questions et variables calculées de `copier.yml` (profils, agents, `tech_profile`, `adoption_mode`, `docs_root`).
- Rendu de `template/**`, `_exclude` conditionnels (shims/règles/CI selon agents/scopes/mode), `_skip_if_exists` (`.ai/project/**`).
- Messages `_message_after_copy` / `_message_after_update` et le cycle `copier update`.

### Hors périmètre

- La logique runtime des scripts rendus (portée par leurs features : `feature-mesh`, `feature-index-cache`, `ci-guard`…).
- Les conventions métier des presets tech (génériques, non spécifiques à un projet).
- La synchronisation dogfood du repo source (portée par `core/dogfood-runtime-sync`).

## Invariants

- `project_name` requis ; `_min_copier_version` impose Copier ≥ 9.
- Le rendu est reproductible (`_envops.keep_trailing_newline`) et compatible Bash 3.2.
- `scope_profile` dérive `scopes` de façon déterministe ; un agent/scope non sélectionné n'émet pas son shim/règle.
- Le runtime généré reste aligné avec le repo source (garanti par `check-dogfood-drift`).

## Comportement attendu

- `copier copy` rend les fichiers `.jinja` et exclut conditionnellement les shims/règles selon `agents` et `scopes`.
- `_message_after_copy` guide les prochaines étapes (activation hooks, scripts à lancer).
- `_message_after_update` s'affiche à la fin de chaque `copier update` ; depuis la 2.0.0, il commence par un avertissement sur les contrôles qui peuvent refuser et par l'adresse de `MIGRATION.md` ; il informe, il ne bloque rien.
- `copier update` re-applique les diffs sans casser les ajouts utilisateur.

## Contrats

- `project_name` requis ; validateur bloque si vide.
- `scope_profile` ∈ {minimal, backend, fullstack, custom} → dérive `scopes` (variable calculée).
- `agents` multiselect ∈ {claude, codex, cursor, copilot, gemini} → conditionne shims. `gemini` est **déprécié** en v1.0 (aucun artefact rendu) mais reste dans `choices` : le retirer réinitialiserait la réponse `agents` entière au défaut chez un consommateur existant. Retrait dans une version majeure ultérieure.
- `docs_root` (default `.docs`) configure le dossier feature mesh.
- `tech_profile` ∈ {generic, dotnet-clean-cqrs, react-next, fullstack-dotnet-react} → génère des règles stack optionnelles sans modifier les scopes métier.
- `.ai/context-ignore.md` est rendu systématiquement pour guider la récupération de contexte Codex/on-demand.

## Décisions

- Quatre profils de scope + `agents` en multiselect plutôt qu'une matrice figée : couvre minimal→fullstack sans dupliquer les templates.
- Presets `tech_profile` **optionnels** et additifs : ils ajoutent des règles stack sans modifier les scopes métier dérivés.
- `adoption_mode` (`lite`/`standard`/`strict`) découple l'enforcement (hooks/CI) de la génération de contexte.
- La CLI `aic.sh` est rendue sans logique métier propre (façade) pour garder une surface stable.

## Validation

- `tests/smoke-test.sh` : rendu Copier complet, profils, `tech_profile`, modes d'adoption, `docs_root=docs`.
- `check-dogfood-drift.sh` : le repo source reste aligné sur le rendu minimal.
- `copier copy` / `copier update --vcs-ref` validés (install + upgrade non destructif), `template-diff` pour prévisualiser.

## Cross-refs

Ce moteur produit le squelette consommé par `feature-mesh`, `feature-index-cache`, `claude-skills`, `git-hooks`. Toute évolution structurelle (nouveau scope, nouveau hook) passe par `copier.yml` + `template/`.

## Historique / décisions

- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC) : `copier.yml` : nouvelle exclusion conditionnelle `.ai/.tfignore` et message TFVC ; `settings.json.jinja` rend le hook `tfvc-checkin-guard.sh` pour `tfvc`/`auto`.
- 2026-11-17 : `docs/variables.md` documente `AI_CONTEXT_REMINDER_SESSION_DEDUP` et les clés `context.*` de coût de session ; moteur de rendu inchangé.
- 2026-07-24 (v1.0, pilotage P16 Bloc A) : choix `agents` réduit à {claude, codex, cursor, copilot} — `gemini` retiré (aucun usage constaté). Breaking-MINOR assumé en 0.x conformément au précédent v0.13 : le faire avant le gel v1.0 évite un MAJOR ultérieur. Migration documentée pour les consommateurs ayant `gemini` dans leurs answers.
- v0.1 : profil unique fullstack.
- v0.4 : introduction des 4 profils + agents multiselect.
- v0.7.2 : `_envops.keep_trailing_newline` pour préserver les `\n` finaux après rendu jinja.
- 2026-04-24 : ajout du script `template/.ai/scripts/auto-progress.sh.jinja` + entrée Stop dans `template/.claude/settings.json.jinja` + entrées `.session-edits.flushed` / `.progress-history.jsonl` dans `template/.ai/.gitignore`. Édité dans le cadre du HANDOFF workflow → core émis pendant l'implémentation de `workflow/conversational-skills` (v3, auto-progression invisible). Aucune dérive de profil ni de variable copier ; uniquement enrichissement de la moisson de fichiers rendus.
- 2026-04-24 : ajout de `template/.githooks/pre-commit.jinja` (hook universel d'auto-progression) + update `template/.githooks/README.md.jinja` pour le documenter. Édition cross-scope mineure depuis `workflow/git-hooks` (mini-chantier 1.5, parité agent-agnostic pour Codex/Cursor/Gemini/Copilot). Le template utilise la variable `{{ agents }}` pour lister les bénéficiaires dans le commentaire. Pas d'impact sur `copier.yml` ni sur la dérivation des scopes — simple fichier supplémentaire moissonné systématiquement (pas de condition jinja).
- 2026-04-24 : update `_message_after_copy` dans `copier.yml` + réécriture de `template/AGENTS.md.jinja` pour acter l'UX « 0 skill par défaut » (auto-progression invisible via hooks Stop + pre-commit, skills `/aic` et `/aic-feature-resume` en override/lecture seulement). HANDOFF reçu depuis `workflow/conversational-skills` (chantier 3). Aucune variable copier nouvelle, aucune dérive de profil — modification éditoriale des messages/docs.
- 2026-04-24 : patch `template/.ai/scripts/auto-progress.sh.jinja` — le script crée désormais le worklog s'il n'existe pas (au lieu de skipper). Bug révélé par le smoke-test [18/27] : pour les agents non-Claude (pre-commit sans hook Stop préalable), le worklog n'avait jamais été créé par `auto-worklog-flush.sh`, donc l'auto-progression ne laissait aucune trace lisible. Correctif miroir sur `.ai/scripts/auto-progress.sh`. Ajout section `## Auto-progression` dans `template/.ai/index.md.jinja`.
- 2026-04-24 : ajout des helpers de matching `touches:` dans `template/.ai/scripts/_lib.sh.jinja`. Objectif : éviter les divergences entre hook `PreToolUse`, auto-worklog, pre-commit et coverage.
- 2026-07-24 (release v0.14.0) : `docs/variables.md` — la note sur `.copier-answers.yml` ne mentionne plus `--vcs-ref=HEAD` spécifiquement (reco générale déplacée vers `docs/upgrading.md`). Aucun changement de `copier.yml` ni des variables elles-mêmes.
- 2026-04-24 : les scripts template consomment désormais `AI_CONTEXT_DOCS_ROOT={{ docs_root }}` depuis `_lib.sh.jinja` pour supporter `docs_root=docs` sur les chemins runtime (`check-features`, index, reminder, commit guard).
- 2026-04-24 : README racine synchronisé avec le runtime actuel (`docs_root` configurable, matching `touches:` centralisé, pre-commit/auto-progress dans l'arbre généré).
- 2026-04-24 : ajout du preset `tech_profile` dans `copier.yml` + règles conditionnelles `tech-dotnet`, `tech-react`, `stack-fullstack-dotnet-react`. Les règles reprennent des patterns génériques observés sur `ticketing.apps` (Clean Architecture/CQRS, feature-sliced React, contrat back/front), sans copier les conventions métier/projet.
- 2026-04-24 : README enrichi avec une procédure de migration pour projet existant déjà équipé d'un contexte AI : preview hors repo, inventaire des fichiers à copier vs fusionner, migration progressive des features à plat vers `.docs/features/<scope>/`.
- 2026-04-24 : retour d'installation sur projet réel — correction du newline littéral dans `pre-turn-reminder.sh` et exclusion des dossiers générés (`node_modules`, `bin`, `obj`, `dist`, `wwwroot`, etc.) dans `check-feature-coverage.sh`, avec extension du coverage aux fichiers C#.
- 2026-04-24 : ajout de 2 squelettes conditionnels `template/docs/design-system-registry.md.jinja` et `template/docs/atomic-design-map.md.jinja` + 2 entrées `_exclude` dans `copier.yml` (rendus uniquement si `tech_profile ∈ {react-next, fullstack-dotnet-react}`). Travail porté par la fiche [core/preset-ds-skeletons](core/preset-ds-skeletons.md). Aucune nouvelle variable copier ; les squelettes sont moissonnés dans `docs/` (racine), pas `{{ docs_root }}/` (convention front).
- 2026-04-24 : enrichissement V1 du preset `stack-fullstack-dotnet-react` (24 → ~100 lignes). Structure 5 blocs : `Stack déclarée` / `Contrat API` / `Séquencement & handoff` / `Interdits explicites` / `Validation croisée`. Ajouts clés : source de vérité du contrat tranchée (OpenAPI généré recommandé, ou DTO partagés), changement de contrat = acte gouverné (endpoint/DTO/auth/droits/erreurs), nommage cohérent DTO↔client↔schéma Zod↔UI, hiérarchie d'URL miroir UI/menu, client HTTP centralisé obligatoire côté front, mapping droits↔endpoint documenté, 6 interdits explicites (deviner un DTO non documenté, `fetch` brut dispersé, renommer sans propager, endpoints hors hiérarchie, changements silencieux de droits/nullabilité, adapters de noms entre back et front). Validation croisée : diff OpenAPI si contrat change, régénération client front + typecheck, vérification guards front si droits modifiés.
- 2026-04-24 : enrichissement V1 du preset `tech-react` (41 → ~165 lignes). Structure 7 blocs : `Stack déclarée` / `Architecture & nommage` / `Design System & composants partagés` / `Data, formulaires, état` / `UX, accessibilité, i18n` / `Interdits explicites` / `Validation`. Ajouts clés inspirés de `ticketing.apps` : arborescence hiérarchisée (`ui/primitives` → `ui/common` → `ui/partials`), **registry obligatoire** (`docs/design-system-registry.md` tenu à jour dans le même commit que l'ajout de composant), **atomic map obligatoire dès 30 composants**, isolation stricte des libs tierces lourdes via `ui/adapters/<lib>/`, Storybook recommandé dès 10 composants, TanStack Query v5 cookbook (`queryKey`, invalidation via `queryClient`, pas de bus d'événement), RHF + Zod (schéma = source unique de validation, messages = clés i18n), 10 interdits explicites (duplication sans scan, imports directs libs tierces, `dispatchEvent` pour invalidation, callbacks `refreshXxx`, regex hors schéma…). États UI minimums imposés (loading/empty/error/success).
- 2026-04-24 : enrichissement V1 du preset `tech-dotnet` (40 → 92 lignes). Passage à une structure en 5 blocs standardisés : `Stack déclarée` / `Architecture & nommage` / `Erreurs, données & sécurité` / `Interdits explicites` / `Validation`. Ajouts clés inspirés de `ticketing.apps/.ai/workflow/backend/L1_BACKEND_CSHARP.md` : suffixes de nommage obligatoires (`UseCaseCommand`/`Request`), visibilité `internal` par défaut, `Result<T>` + failures typés au niveau des ports, contraintes domain non-anémique, SQL safety précise (`QUOTENAME()`/allowlist), check DI wiring, seuil de tests chiffré (1 happy + 1 error par handler). **3 points d'entrée documentés** (HTTP contrôleur / `Applications/Workers` / `Applications/MessageHandlers`) avec un interdit explicite « worker ou message handler sans use case ». `tech-react` et `stack-fullstack-dotnet-react` restent en attente d'un tour dédié.
- 2026-04-27 : ajout de `adoption_mode` dans `copier.yml` (`lite`, `standard`, `strict`). `lite` exclut `.githooks` et workflows CI ; `strict` conserve les workflows même avec `enable_ci_guard=false`. Smoke-test enrichi pour valider ces rendus.
- 2026-04-27 : correction UX du message post-scaffold en `adoption_mode=lite` : suppression de l'instruction trompeuse d'activation `.githooks` quand ce dossier n'est pas généré ; message guidant explicitement vers `standard`/`strict` pour activer l'enforcement local.
- 2026-04-27 : correction UX complémentaire du message post-scaffold en `adoption_mode=lite` : l'étape `/hooks` est désormais explicitement marquée inutile en mode lite (évite une action sans effet).
- 2026-04-27 : README aligné sur ce comportement `lite` avec une note explicite : activation hooks locaux et `/hooks` côté Claude sans effet tant que `.githooks` n'est pas scaffoldé.
- 2026-04-27 : correction de la syntaxe `_message_after_copy` dans `copier.yml` : suppression des blocs Jinja `{% if %}` bruts dans le YAML (source de `yaml.scanner.ScannerError` au parsing Copier), remplacés par des expressions inline `{{ ... if ... else ... }}`.
- 2026-04-28 : réécriture du `_message_after_copy` (PR1 v0.10) — ajout d'un bloc « Mode d'adoption choisi » qui distingue **explicitement** : git hooks (`.githooks/*`, présents en `standard`/`strict`, absents en `lite`) ↔ hooks Claude (`.claude/settings.json`, présents si `claude in agents` quel que soit le mode mais **optionnels**, à activer dans `/hooks`). Le message ne dit plus « `/hooks` inutile en lite » (faux quand Claude est sélectionné). Étape 9 réécrite avec un bloc `{% if 'claude' in agents %}` qui adapte la consigne au choix d'agents.
- 2026-04-28 : ajout du wrapper CLI `template/.ai/scripts/aic.sh.jinja` qui route 11 sous-commandes (`doctor`, `resume`, `audit`, `migrate`, `pr-report`, `measure`, `check`, `coverage`, `shims`, `index`, `reminder`) vers les scripts dédiés via `exec`. Aucune logique propre — sécurité de surface stable sans dupliquer. Smoke-test enrichi avec assertions `--help`, alias `shims`, rejet d'une commande inconnue.
- 2026-04-28 : enrichissement v0.10 de `template/.ai/scripts/pr-report.sh.jinja` (voir `quality/pr-report` pour le détail) — exclusions par défaut, `--format=json`, warnings stale/done/multi/deprecated, fallback shallow-clone. Aucune nouvelle variable copier ; le rendu reste un script Bash unique, sans dépendance nouvelle.
- 2026-04-28 : ajout `is_valid_phase()` dans `template/.ai/scripts/_lib.sh.jinja` (le commentaire d'en-tête le promettait déjà) ; suppression du doublon local dans `template/.ai/scripts/check-features.sh.jinja`. Synchronisation côté dogfooding (`.ai/scripts/_lib.sh`). Aucune dérive runtime — `PHASE_ENUM` était déjà dérivé du schema, c'est juste l'API publique qui devient cohérente avec la doc.
- 2026-04-28 : `check-features.sh` (template + dogfooding) exige maintenant `depends_on` et `touches` comme clés frontmatter obligatoires (Option A). `[]` reste accepté ; alignement avec `feature.schema.json` qui les a toujours dans `required`.
- 2026-04-28 : ajout de fichiers OSS `CONTRIBUTING.md`, `SECURITY.md`, `RELEASE.md` à la racine du repo source (non scaffoldés par Copier vers le projet cible — ils restent spécifiques au mainteneur du template). README pointé vers ces 3 fichiers.
- 2026-04-28 (impl) : commit dédié de l'implémentation `template/.ai/scripts/aic.sh.jinja` après que la documentation des entries ci-dessus soit déjà landée (PR1 docs précédait PR5 impl). Le script est rendu sous `.ai/scripts/aic.sh` dans tout scaffold, sans logique métier.
- 2026-05-03 : correction anti-régression du rendu `template/AGENTS.md.jinja` — retour à un shim mince conforme à `check-shims.sh` (≤15 lignes). Les détails agent-runtime restent dans `.ai/index.md` / README, pas dans le shim.
- 2026-05-03 : correction du rendu `template/.ai/scripts/check-feature-freshness.sh.jinja` pour contrôler la documentation staged par feature candidate, et non par fichier global. Préserve le contrat Copier en miroir du runtime dogfoodé.
- 2026-05-03 : `_message_after_copy` réoriente les commandes exposées vers une surface intentionnelle (`frame/status/diagnose/review/ship`) et recommande `/aic-frame` au bootstrap plutôt que `/aic-project-guardrails`.
- 2026-05-03 : les workflows procéduraux sont rendus sous `template/.ai/workflows/` et les skills Claude procéduraux sont supprimés du template. Le rendu Copier conserve 6 skills publics et partage les procédures internes avec Codex.
- 2026-05-03 : `template/.ai/scripts/features-for-path.sh.jinja` enrichi : hook Claude injecte les fiches feature directes + `depends_on` récursifs avec budget borné ; CLI `--with-docs` disponible pour Codex et autres agents non-hookés.
- 2026-05-03 : `template/.ai/scripts/aic.sh.jinja` passe d'un pur routeur à une CLI UX légère : `status` compose les checks existants et affiche une prochaine action minimale ; `brief <path>` donne le contexte JIT pour Codex. `template/README_AI_CONTEXT.md.jinja` documente le workflow quotidien.
- 2026-05-03 : `template/.ai/scripts/aic.sh.jinja` expose aussi `mission`, `document-delta`, `repair` et `ship-report` pour couvrir le cycle complet cadrage → édition JIT → doc delta → sortie, sans nouvelle injection reminder ni hook.
- 2026-05-03 : le template rend désormais le scope `product`, ses scripts read-only et son dossier features ; les profils Copier conservent core/quality/workflow/product comme socle.
- 2026-05-04 : `template/.ai/scripts/aic.sh.jinja` expose `first-run`, un parcours read-only post-scaffold. `template/README_AI_CONTEXT.md.jinja` et le README racine pointent vers cette première action.
- 2026-05-04 : retour projet post-upgrade intégré — documentation de `copier update --vcs-ref=HEAD`, ajout des commandes CLI non destructives `repair-copier-metadata` (recréation contrôlée de `.copier-answers.yml`) et `template-diff` (rendu `/tmp` pour prévisualiser l'update sur worktree sale). `.copier-answers.yml` est explicitement traité comme metadata à versionner.
- 2026-05-04 : le template rend un Pack A lean pour Codex, ajoute `.ai/context-ignore.md` et met `check-shims.sh` en garde anti-bloat (taille Pack A + interdiction quality gate/agent docs/skills/listings en chargement obligatoire).
- 2026-05-04 : le template rend `check-feature-docs.sh`, expose `ai-context.sh check-docs`, enrichit le schema `doc.*` et met à jour le template de fiche feature. Le mode strict est ciblable par `scope/id` pour préserver les projets legacy.
- 2026-07-03 : clôture DONE après validation non destructive de `repair-copier-metadata`, `template-diff --src-path . --vcs-ref HEAD` et `tests/smoke-test.sh`.
- 2026-08-07 (chantier restitution, R5) : `enable_codex_hooks` passe à `default: true` (copier.yml, question conservée pour l'opt-out ; help réécrit). Décision et motif portés par `workflow/codex-hooks-parity` ; `docs/variables.md` et `examples/fullstack-fr.yml` alignés. Le template rend aussi le nouvel output style `.claude/output-styles/aic-restitution.md` (contrat `workflow/agent-behavior`) et la clé `outputStyle` dans `.claude/settings.json`.
- 2026-08-07 (remédiation quality gate) : `tests/unit/test-upgrade-v014-to-v1.sh`, déjà identifié par son en-tête comme test du moteur de template, entre dans `touches:` afin de fermer son statut d'orphelin sans changer son comportement.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `copier.yml` : nouvelle exclusion qui ne génère `.github/workflows/review-evidence.yml` que pour `vcs_provider: git` (en plus des conditions CI existantes) ; contrat de rendu inchangé.
- 2026-12-22 — version 2.0.0 : message de fin de `copier update` modifié (avertissement et adresse de `MIGRATION.md`), retrait de `gemini` reporté à une version majeure ultérieure ; message vérifié par une mise à jour réelle depuis la v1.33.0.
- 2026-12-25 (traversée par `core/feature-intent-retrieval`, fiches proches) : `docs/variables.md` décrit `context.prompt_candidates` ; rien d'autre ne change ici.
- 2026-12-25 (traversée par `workflow/agent-behavior`) : `docs/variables.md` dit que `quality.fast_test_cmd` ne se lance jamais sous TFVC.
- 2026-12-28 (traversée par `workflow/knowledge-business-rule-links`) : copier.yml exclut les cinq annexes `business-knowledge-*.md` hors module `inter-depots` (133 règles).
