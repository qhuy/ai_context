# AI Context — ai_context

Ce projet a été scaffoldé depuis le template [`ai_context`](https://github.com/qhuy/ai_context). Le setup cross-agent (Claude / Codex / Cursor / Copilot) est industrialisé.

Vocabulaire maison (Pack A, shim, touches, HANDOFF, frame, OKF...) : voir [`GLOSSARY.md`](GLOSSARY.md).

## Premier pas

1. **Lire [`AGENTS.md`](AGENTS.md)** puis **[`.ai/index.md`](.ai/index.md)**.
2. **Activer les git hooks** (une fois par clone) :
   ```bash
   git config core.hooksPath .githooks
   chmod +x .githooks/*
   ```

3. Si le projet a des règles locales durables, lancer `aic-onboard` ou créer `.ai/project/index.md` puis y référencer uniquement les fichiers projet utiles. Garder `.ai/rules/<scope>.md` pour les règles génériques de scope.
4. **Cadrer avant d'implémenter** (recommandé) : dans Claude Code, lancer `/aic-frame` pour produire objectif, plan, spécificités métier/technique, validation et non-goals éventuels. Peut créer `.ai/guardrails.md` si le cadrage projet le justifie.
5. Vérifier l'intégrité :
   ```bash
   bash .ai/scripts/check-shims.sh
   bash .ai/scripts/check-features.sh --no-write
   bash .ai/scripts/check-feature-docs.sh
   ```
6. Lancer le parcours de démarrage :
   ```bash
   bash .ai/scripts/aic.sh frame "première tâche"
   ```
   Cette commande donne un bootstrap de contexte. Pour un cadrage critique ou durable, utiliser le skill `/aic-frame`. Pour un audit général ou un suivi transverse, utiliser `/aic-pilot`.

## Agents activés

- claude
- codex

## Scopes

- `core` → `.ai/rules/core.md`
- `quality` → `.ai/rules/quality.md`
- `workflow` → `.ai/rules/workflow.md`
- `product` → `.ai/rules/product.md` + features `.docs/features/product/`




## Feature mesh (systématique)

Toute feature ajoute ou met à jour un fichier `.docs/features/<scope>/<id>.md` basé sur `.docs/FEATURE_TEMPLATE.md`.

- Organisation par scope (`product/`, `back/`, `front/`, `architecture/`, `security/`).
- Le scope `product` trace les initiatives et décisions ; les features dev les relient via `product.initiative`, et les specs/stories/tickets externes via `external_refs`.
- Cross-refs via `depends_on` (ex : une feature front liste les features back consommées).
- Enforcement : `.githooks/commit-msg` bloque tout commit `feat:` sans fichier feature.

## Mettre à jour depuis le template

Quand le template évolue sur GitHub :

```bash
copier update --conflict=rej
```

Les réponses déjà données sont relues depuis `.copier-answers.yml`. Tu contrôles le diff appliqué. Par défaut, Copier cible le dernier tag publié (cadence régulière, voir `RELEASE.md`) ; `--vcs-ref=HEAD` reste disponible pour suivre `main` sans attendre le prochain tag, au risque d'appliquer des changements pas encore stabilisés — voir `docs/upgrading.md`.

`.ai/project/**` est réservé au projet : `copier update` ne doit ni supprimer ni écraser ce dossier. Voir `.ai/OWNERSHIP.md` et l'exemple `.ai/templates/project-overlay/README.md`.

`--conflict=rej` évite les marqueurs de conflit inline dans les scripts ; inspecte les `.rej` avant commit.

Si `.copier-answers.yml` manque ou ne contient pas `_src_path` / `_commit` :

```bash
bash .ai/scripts/aic.sh repair-copier-metadata
# relire la proposition, puis :
bash .ai/scripts/aic.sh repair-copier-metadata --apply
```

Pour prévisualiser une update sans toucher au repo courant, même si le worktree est sale :

```bash
bash .ai/scripts/aic.sh template-diff
```

## Runtime

- Provider VCS : `git`. Résolution, dans l'ordre : `AI_CONTEXT_VCS_PROVIDER`, `vcs.provider` réellement défini dans `.ai/project/config.yml`, fallback `.ai/config.yml`, puis auto-détection.
- TFVC : les modes `--staged` utilisent les pending changes, avec détection indépendante de la locale et du préfixe machine TEE. Client ou `tf status` indisponible : les checks échouent explicitement. Si un wrapper comme `~/.local/bin/tf` est absent du `PATH` des hooks/CI, l'exposer dans leur environnement avec `export PATH="$HOME/.local/bin:$PATH"`, puis vérifier `command -v tf`. Couvert end-to-end en test ; pour `copier update`, voir la procédure workspace TFVC dans la doc d'upgrade.
- TFVC, barrière avant archivage : aucun hook ne tourne à l'archivage. Quand Claude lance `tf checkin` (ou `tf vc checkin`, `ci`, `commit`, `submit`), le hook `tfvc-checkin-guard.sh` juge tous les changements en attente et signale une relecture absente ou une fiche liée bloquée ; il ne refuse que sous `delivery.barrier: refuse`. Sous Codex, dans Visual Studio et dans un terminal, ai_context ne branche aucun hook avant la commande : ils ne sont couverts que si l'on lance `bash .ai/scripts/aic.sh ship` avant d'archiver ; le contrôle de fin de tour ne lance pas la barrière. Échappent aussi : un script, un alias ou une variable qui cache la commande. Un archivage partiel est jugé sur l'ensemble des changements en attente, et la suite de tests n'est pas mesurée.
- Claude Code : hooks `UserPromptSubmit` (reminder) + `PreToolUse` sur `git commit` (feature mesh guard) configurés dans `.claude/settings.json` — activer avec `/hooks` au premier démarrage.
- Codex : hooks natifs `.codex/hooks.json` (reminder par tour + gate de fraîcheur fin de turn), générés par défaut quand `codex` est sélectionné (opt-out `enable_codex_hooks=false`) — Codex demande de truster la couche projet `.codex/` au premier lancement ; fallback = git hooks + CI.
- Git : hook `commit-msg` sous `.githooks/` (active via `git config core.hooksPath .githooks`). Bloque les `feat:` sans feature doc, même hors Claude.

- Contenu du reminder : `.ai/reminder.md` (éditable librement).

- Revue par l'IA adverse : `aic-review` demande la revue à l'autre CLI (depuis Claude → `codex`, depuis Codex → `claude`), puis vérifie chaque constat avant de rendre son verdict. Si la seconde CLI est absente, non authentifiée, en échec ou trop lente, la revue se fait en session et le repli est annoncé avec sa raison. Désactiver avec `AI_CONTEXT_ADVERSE_REVIEW=0` ; borne de temps via `AI_CONTEXT_ADVERSE_TIMEOUT` (secondes, défaut 420). Le modèle et le niveau de réflexion de chaque fournisseur suivent le niveau de revue calculé (premier candidat de `debate.review_<niveau>` pour cet agent) ; un `--model` explicite reste prioritaire ; désactiver ce choix avec `AI_CONTEXT_ADVERSE_LEVEL_MODELS=0`. Chaque preuve porte sa durée (`duration_s`). Le delta relu est envoyé au second fournisseur : c'est le motif principal d'opt-out.

## Noyau et modules

Modules installés ici : regles, contrats, procedures, relectures, inter-depots, lots.
Le noyau porte les fiches, leur recherche, leur rappel au moment de modifier, les règles propres au projet et les
contrôles. `bash .ai/scripts/aic.sh modules` donne l'état de chaque module ; en ajouter ou en retirer se fait par
`copier update --conflict=rej`, en changeant la réponse `modules`. Sans `--conflict=rej`, ce que le projet a modifié dans un
fichier retiré est supprimé sans trace.

## Workflow quotidien

| Intention | Commande |
|---|---|
| Cadrer avant action | Claude : `/aic-frame` ; CLI : `bash .ai/scripts/aic.sh frame "<objectif>"` pour bootstrap de contexte |
| Initialiser ou migrer l'overlay projet | Claude : `/aic-onboard` ; Codex : skill local `aic-onboard` |
| Piloter un audit ou suivi transverse | Claude : `/aic-pilot` ; Codex : skill local `aic-pilot` |
| Structurer le développement | Claude : `/aic-dev-plan` ; Codex : skill local `aic-dev-plan` (après cadrage ou feature existante) |
| Mener une fiche cadrée jusqu'à la PR | Claude : `/aic-dev` ; Codex : skill local `aic-dev` ; CLI : `bash .ai/scripts/aic.sh dev` (préconditions et configuration du cockpit AI Debate, rien n'est lancé) ; `bash .ai/scripts/aic.sh dev launch <nom-court> <scope/id>...` vérifie les conditions d'un chantier autonome et l'annonce, sans rien créer ; `bash .ai/scripts/aic.sh dev plan <nom-court> <plan.md>` planifie ce chantier (dossier, branche et PR de suivi en brouillon) ; pendant le chantier, `dev round`, `dev base`, `dev complement` et `dev relaunch`, puis à la fin `dev finish`, qui dépose le compte rendu et sort la PR de suivi du brouillon (procédure `.ai/workflows/dev-chantier.md`) |
| Voir où j'en suis | `bash .ai/scripts/aic.sh status` |
| Diagnostiquer un blocage | Claude : `/aic-diagnose` ; CLI : `bash .ai/scripts/aic.sh diagnose "<symptôme>"` |
| Préparer une édition avec Codex | `bash .ai/scripts/aic.sh document-feature <path>` |
| Vérifier les docs du delta | `bash .ai/scripts/aic.sh document-feature` |
| Documenter une feature | Claude : `/aic-document-feature` ; Codex : skill local `aic-document-feature` ou langage naturel |
| Réparer le mesh | `bash .ai/scripts/aic.sh repair` |
| Réparer les métadonnées Copier | `bash .ai/scripts/aic.sh repair-copier-metadata` |
| Prévisualiser le template | `bash .ai/scripts/aic.sh template-diff` |
| Planifier/appliquer les migrations post-Copier | `bash .ai/scripts/aic.sh migrate plan` puis `bash .ai/scripts/aic.sh migrate all --apply` |
| Relire mon delta | `bash .ai/scripts/aic.sh review` |
| Préparer le ship | `bash .ai/scripts/aic.sh ship` |
| Tracer les initiatives produit | `bash .ai/scripts/aic.sh product-status` puis `bash .ai/scripts/aic.sh product-portfolio` |
| Publier/rechercher de la connaissance durable | `bash .ai/scripts/aic.sh knowledge <publish\|search\|link\|import\|freshness>` |
| Vérifier avant commit | `bash .ai/scripts/aic.sh doctor` puis `bash .ai/scripts/aic.sh check --no-write` |

Claude reçoit le contexte feature automatiquement via hooks. Codex et les autres agents peuvent obtenir un bootstrap avec `frame`, obtenir le même contexte juste-à-temps avec `document-feature <path>` avant d'éditer, puis vérifier la sortie avec `document-feature` et `ship`. Pour un cadrage fiable, utiliser le skill `aic-frame`. Pour un audit ou un suivi multi-items, utiliser `aic-pilot`.

Les commandes `bash .ai/scripts/aic.sh knowledge` publient ou consultent des
connaissances durables. Une publication exige des identifiants kebab-case et
reste dans le hub choisi, y compris pour son index. Une connaissance retirée
(`retracted`) reste auditable par `freshness`, mais la recherche, le lien et
l’import refusent sa réutilisation. Les droits restent ceux du hub local.

Une fiche qui applique une règle métier du hub ou veut la changer suit `.ai/workflows/business-knowledge.md` ; `knowledge impacts` et `knowledge check-links` contrôlent ces liens. Une fiche de type `feature` créée ou close répond sur ses règles métier (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`) : `knowledge check-links --declaration` la refuse sinon, sauf `knowledge.rule_declaration: off`. `knowledge copies` retrouve les copies d'une règle qui déclare ses signatures, et `knowledge check-links --copies` signale celles qui restent sans lien.

## Contrats avancés

- Subagents : utiliser `.ai/workflows/subagent-contract.md` avant toute délégation parallèle. Un `explorer` reste lecture seule ; un `worker` reçoit un write-set explicite et disjoint.
- Hooks Codex : pilote déterministe et non LLM, généré par défaut quand `codex` est sélectionné (opt-out `enable_codex_hooks=false`), contrat dans `.ai/workflows/codex-hooks-parity.md`. Les checks VCS restent la garantie stable.
- MCP : `.ai/workflows/mcp-policy.md` garde MCP opt-in, avec allowlist explicite, pas de secrets et fallback sans MCP.

## Checks

- `bash .ai/scripts/check-shims.sh` — garde-fou structure shims.
- `bash .ai/scripts/check-agent-config.sh` — validation non destructive des configs Claude/Codex et scripts référencés.
- `bash .ai/scripts/check-features.sh --no-write` — maillage feature sans réécrire le cache.
- `bash .ai/scripts/build-feature-index.sh --write` — rebuild explicite de `.ai/.feature-index.json`.
- `bash .ai/scripts/aic.sh migrate plan` — inventorie et prévalide toutes les migrations de version sans écrire.
- `bash .ai/scripts/aic.sh migrate all [--apply]` — preview par défaut ; avec `--apply`, backfill OKF puis index Markdown et validations.
- `bash .ai/scripts/aic.sh migrate okf-indexes` — prévisualise les index Markdown racine/par scope sans écrire.
- `bash .ai/scripts/aic.sh migrate okf-indexes --apply` — génère les index project-owned, déterministes et versionnables.
- `bash .ai/scripts/check-feature-indexes.sh [--strict]` — contrôle leur fraîcheur (`warn` en vN, `--strict` prépare l'enforcement futur).
- `bash .ai/scripts/check-feature-docs.sh` — sections "bible feature" ; utiliser `--strict <scope/id>` avant le passage de la fiche à `done`.
- `bash .ai/scripts/check-product-links.sh` — liens `product.initiative` + initiatives product.
- `bash .ai/scripts/check-ai-references.sh` — vérifie les liens markdown internes.
- `bash .ai/scripts/check-commit-features.sh` — Conventional Commits + feat: touche features/.
