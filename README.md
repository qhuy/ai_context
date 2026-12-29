# ai_context

Le template qui rend les agents IA plus fiables sur un repo réel sans promettre
la même automatisation partout : Claude Code est le runtime le plus intégré,
Codex est le pilote multi-agent le mieux outillé après Claude, et les autres
agents s'appuient surtout sur `AGENTS.md`, les hooks git et les checks.

`README.md` est la porte d'entrée canonique du repo source. Le fichier
`README_AI_CONTEXT.md` est le guide rendu dans les projets consommateurs ; il
montre le résultat du template, mais ne remplace pas cette page pour comprendre
ou maintenir `ai_context`.

`ai_context` installe une couche de contexte versionnée dans ton projet :
instructions agents, feature mesh, worklogs, hooks, checks, skills `aic-*` et
commandes CLI. L'objectif est simple : un agent doit comprendre quoi faire, où
reprendre, quels fichiers sont liés à quelle feature, et quand il peut vraiment
dire "c'est prêt".

## Pourquoi l'utiliser

Sans structure, les agents IA dérivent vite :

- ils relisent trop de fichiers ou pas les bons ;
- ils oublient les décisions prises dans les sessions précédentes ;
- ils modifient du code sans mettre la doc feature à jour ;
- ils valident trop tôt, sans preuve ;
- chaque repo finit avec un `CLAUDE.md` ou `AGENTS.md` différent.

`ai_context` remplace cette improvisation par un protocole léger, repo-native et
testé.

| Ce que tu veux | Ce que le template installe |
|---|---|
| Une entrée agent standard sans duplication | `AGENTS.md` auto-suffisant + `.ai/index.md` lean, avec shims/imports dérivés selon l'agent |
| Reprendre une feature sans redemander l'historique | fiches `.docs/features/<scope>/<id>.md` + worklogs append-only |
| Eviter le contexte géant | Pack A lean, règles on-demand, mesure de coût tokens |
| Relier code, doc, commit et review | `touches:`, `depends_on`, checks feature, freshness staged |
| Utiliser Claude et Codex avec le même langage | surface `aic` : frame, pilot, status, diagnose, document-feature, review, ship |
| Garder un projet mature propre | hooks git, checks CI, doctor, smoke-test, migration Copier |

Vocabulaire maison utilisé dans ce README (Pack A, shim, touches, HANDOFF...) : voir [GLOSSARY.md](GLOSSARY.md).

## Pour qui

`ai_context` est utile si tu as :

- un projet qui va durer plus que quelques prompts ;
- plusieurs features en parallèle ;
- Claude Code, Codex, Cursor ou Copilot sur le même repo ;
- une équipe qui veut que les agents suivent les mêmes règles ;
- un besoin de traçabilité entre décisions produit, docs et code.

Ce n'est pas un outil de roadmap, ni un remplaçant de Linear/Jira/BMAD/Spec Kit.
C'est la couche locale qui permet aux agents de travailler proprement avec ces
artefacts.

## Démarrage rapide

Prérequis :

```bash
pip install --user copier
brew install jq yq
```

Scaffold :

```bash
copier copy gh:qhuy/ai_context ./mon-projet
cd mon-projet
git init
git add -A
git commit -m "chore: installer ai_context"
```

Un projet neuf reçoit le **noyau** : les fiches, leur recherche, leur rappel au moment de modifier, les règles propres
au projet et les contrôles. Le reste est en modules, à cocher à la première question ou plus tard :

| Module | Apporte | Demande |
|---|---|---|
| `regles` | Règles par domaine (`.ai/rules/`) | |
| `contrats` | Posture, prise d'initiative, forme des réponses, sous-agents | |
| `procedures` | Procédures et skills `aic-*` pour cadrer, documenter, reprendre et livrer | `contrats` |
| `relectures` | Relecture par une autre IA (`aic-review`) et sa preuve | `procedures` |
| `inter-depots` | Règles métier partagées entre dépôts | |
| `lots` | Exécution d'une fiche ou d'un lot jusqu'à la pull request (`aic-dev`) | `relectures` |

Tout installer, comme avant la version 3 :

```bash
copier copy gh:qhuy/ai_context ./mon-projet --data 'modules=[regles, contrats, procedures, relectures, inter-depots, lots]'
```

`bash .ai/scripts/aic.sh modules` liste ce qui est installé. Changer d'avis : [docs/upgrading.md](docs/upgrading.md),
« Choisir ses modules ». Les commandes `/aic-*` citées plus bas viennent des modules `procedures`, `relectures` et `lots`.

Réponses pré-remplies pour un scaffold non-interactif (`copier copy --data-file examples/backend-only.yml ...`) : voir [examples/](examples/).

Activer les hooks git si le mode choisi les génère :

```bash
git config core.hooksPath .githooks
chmod +x .githooks/*
```

Vérifier l'installation :

```bash
bash .ai/scripts/check-shims.sh
bash .ai/scripts/check-features.sh --no-write
bash .ai/scripts/check-feature-docs.sh
bash .ai/scripts/aic.sh frame "première tâche"
```

`aic.sh frame` donne un bootstrap de contexte. Pour un cadrage critique ou durable, utiliser le skill `/aic-frame`. Pour un audit général ou un suivi transverse, utiliser `/aic-pilot`.

Dans Claude Code, lance ensuite `/hooks` et active les hooks proposés si tu veux
l'injection de contexte automatique à chaque tour.

## Le workflow quotidien

La surface utilisateur canonique est `aic`.

| Besoin | Claude | Codex / terminal |
|---|---|---|
| Cadrer avant d'écrire | `/aic-frame` | `bash .ai/scripts/aic.sh frame "<objectif>"` pour bootstrap |
| Initialiser ou migrer l'overlay projet | `/aic-onboard` | skill local `aic-onboard` |
| Piloter un audit ou suivi transverse | `/aic-pilot` | skill local `aic-pilot` |
| Structurer le développement | `/aic-dev-plan` | skill local `aic-dev-plan` |
| Mener une fiche cadrée jusqu'à la PR | `/aic-dev` | skill local `aic-dev` ; `bash .ai/scripts/aic.sh dev` pour les préconditions |
| Savoir où reprendre | `/aic-status` | `bash .ai/scripts/aic.sh status` |
| Diagnostiquer un blocage | `/aic-diagnose` | `bash .ai/scripts/aic.sh diagnose "<symptôme>"` |
| Charger le contexte d'un fichier | `/aic-document-feature` | `bash .ai/scripts/aic.sh document-feature <path>` |
| Relire le delta courant | `/aic-review` | `bash .ai/scripts/aic.sh review` |
| Préparer commit / PR | `/aic-ship` | `bash .ai/scripts/aic.sh ship` |

Flux recommandé :

```text
frame -> feature doc -> implémentation -> review -> ship -> commit
pilot -> item actif -> frame/feature/fix/docs/handoff -> validation -> item suivant
```

En langage naturel, ça donne :

```text
Cadre cette feature, crée la fiche si nécessaire, implémente, teste, puis prépare le ship.
```

L'agent doit garder un scope primaire. Si le travail sort du scope, il produit un
handoff explicite au lieu de mélanger les responsabilités.

Les commandes `bash .ai/scripts/aic.sh knowledge` publient ou consultent des
connaissances durables. Une publication exige des identifiants kebab-case et
reste dans le hub choisi, y compris pour son index. Une connaissance retirée
(`retracted`) reste auditable par `freshness`, mais la recherche, le lien et
l’import refusent sa réutilisation. Les droits restent ceux du hub local.

## Ce que le template génère

Selon les agents, scopes et modes choisis :

```text
mon-projet/
├── AGENTS.md / CLAUDE.md
├── .ai/
│   ├── index.md                  # entrée canonique, chargement lean
│   ├── context-ignore.md         # exclusions de contexte Codex/on-demand
│   ├── modules.tsv               # modules installés ou non, et leurs fichiers
│   ├── rules/<scope>.md          # règles courtes par scope (module regles)
│   ├── workflows/*.md            # procédures agent-agnostic (module procedures)
│   ├── agent/*.md                # posture/diagnostic/style (module contrats)
│   ├── scripts/*.sh              # checks, aic CLI, hooks, reports
│   └── schema/feature.schema.json
├── .agents/skills/aic-*          # skills Codex locaux si codex est sélectionné (modules procedures, relectures, lots)
├── .claude/skills/aic-*          # skills Claude si claude est sélectionné (mêmes modules)
├── .claude/settings.json         # hooks Claude Code
├── .codex/hooks.json             # hooks Codex natifs (défaut si codex ; opt-out enable_codex_hooks=false)
├── .githooks/                    # commit-msg, pre-commit, post-checkout
├── .github/workflows/            # CI optionnelle
└── .docs/
    ├── FEATURE_TEMPLATE.md
    └── features/<scope>/
        ├── <id>.md               # fiche feature + frontmatter
        └── <id>.worklog.md       # journal append-only
```

## Comment ça marche

```mermaid
flowchart LR
  Prompt["Prompt utilisateur"] --> Index[".ai/index.md"]
  Index --> Rules["Règles on-demand"]
  Index --> Mesh["Feature mesh"]
  Mesh --> Agent["Claude / Codex / autre agent"]
  Agent --> Edits["Edits code/docs"]
  Edits --> Worklog["Worklog + progress"]
  Edits --> Checks["Checks feature / freshness / coverage"]
  Checks --> Ship["aic ship"]
```

Le principe :

1. `AGENTS.md` donne l'entrée standard et les règles dures suffisantes.
2. `.ai/index.md` reste la source de contexte lean chargée juste-à-temps.
3. Les shims dérivés importent ou pointent vers `AGENTS.md` selon l'agent.
4. Les fichiers ciblés déclenchent la recherche des fiches feature liées.
5. Les worklogs gardent la mémoire entre sessions.
6. Les hooks et checks empêchent les commits incohérents.
7. `aic` sert de langage commun entre humain, Claude, Codex et terminal.

## Honnêteté runtime

Tous les agents ne reçoivent pas le même niveau d'automatisation.

| Capacité | Claude Code | Codex | Cursor | Copilot |
|---|---|---|---|---|
| Entrée racine (AGENTS.md ou shim dédié) | `CLAUDE.md` (@AGENTS.md) | `AGENTS.md` natif | `AGENTS.md` natif | `AGENTS.md` natif (coding agent) ; shim opt-in pour Chat/review |
| Git hooks et checks au commit | Oui | Oui | Oui | Oui |
| Skills `aic-*` locaux | Oui | Oui, si `codex` sélectionné | Non | Non |
| Injection automatique au début du tour | Oui | Oui par défaut (opt-out `enable_codex_hooks=false`) | Non | Non |
| Injection feature avant édition | Oui | Manuel via `aic.sh document-feature` | Partiel via `.mdc` scopés (back/front) | Non |
| Gate de fraîcheur doc en fin de tour | Oui | Oui par défaut (opt-out `enable_codex_hooks=false`) | Non | Non |
| Garde-fou du modèle des sous-agents (refus d'une délégation sans `model`) | Oui | Non | Non | Non |
| Auto-worklog en fin de tour | Oui | Non | Non | Non |
| Auto-progression `spec -> implement` au commit | Oui | Oui | Oui | Oui |

Conclusion pragmatique :

- Claude Code a l'expérience la plus automatisée.
- Codex s'en rapproche par défaut : reminder injecté à chaque tour et gate de
  fraîcheur en fin de turn via `.codex/hooks.json`, généré dès que `codex` est
  sélectionné (opt-out `enable_codex_hooks=false` ; trust de la couche projet
  demandé au premier lancement). L'auto-worklog et le garde-fou du modèle des sous-agents restent Claude-only. Sans hooks :
  skills locaux, `.ai/index.md` et `aic.sh`.
- Cursor et Copilot lisent `AGENTS.md` nativement : leurs shims dédiés ne sont
  plus générés par défaut (registre `.ai/native-context-support.tsv`) ; Cursor
  garde les `.mdc` scopés par globs, Copilot un shim compat opt-in
  (`enable_copilot_shim`) pour Chat/review IDE.
- Tous les agents bénéficient des règles, hooks git et checks.

## Contrats multi-agent

Les capacités avancées restent opt-in et gouvernées par `.ai/rules/workflow.md` :

- Subagents : déléguer seulement avec rôle clair (`explorer` lecture seule, `worker` avec write-set explicite), sortie structurée et aucun cross-scope sans HANDOFF.
- Hooks Codex : pilote déterministe généré par défaut quand `codex` est sélectionné (opt-out `enable_codex_hooks=false` ; reminder par tour + gate de fraîcheur, contrat `.ai/workflows/codex-hooks-parity.md`) ; les hooks Git et checks `.ai/scripts/*` restent la garantie stable.
- MCP : aucun serveur par défaut ; allowlist explicite, pas de secrets, source des données annoncée et fallback sans MCP.

## Feature mesh

Une feature est un fichier Markdown versionné :

```yaml
---
id: auth-session
scope: back
title: Session JWT + refresh token
status: active
depends_on: []
touches:
  - src/auth/**
progress:
  phase: implement
  step: "service layer"
  blockers: []
  resume_hint: "reprendre sur src/auth/service.ts"
  updated: 2026-05-06
---
```

Ce frontmatter permet aux scripts de répondre à des questions que les agents
ratent souvent :

- quel contexte charger pour `src/auth/service.ts` ?
- quelles features sont impactées par ce diff ?
- quelles docs doivent être dans le même commit ?
- qu'est-ce qui est bloqué, stale, done ou à reprendre ?

## Modes d'adoption

| Mode | Quand l'utiliser |
|---|---|
| `lite` | Tu veux seulement les shims, `.ai/`, les scripts et les docs, sans hooks git ni CI. |
| `standard` | Recommandé. Git hooks + CI optionnelle + hooks Claude si Claude est sélectionné. |
| `strict` | Projet déjà mature. CI forcée, `doctor --strict`, coverage strict. Peut rendre un jeune repo rouge. |

Avec les hooks Git activés, un commit qui ajoute une clé secrète de forme connue est refusé, ainsi qu'un envoi forcé sur la
branche par défaut. La barrière de livraison signale en plus une relecture absente ou une fiche bloquée, sans refuser tant
que `delivery.barrier` vaut `signale` (défaut ; `refuse` ou `eteinte` dans `.ai/project/config.yml`). Détail :
[MIGRATION.md](MIGRATION.md).

## Profils disponibles

Scopes :

| Profil | Scopes générés |
|---|---|
| `minimal` | core, quality, workflow, product |
| `backend` | minimal + back, architecture, security, handoff |
| `fullstack` | backend + front |
| `custom` | minimal, puis ajout manuel |

Presets techniques, une seule techno par scope :

| Question | Valeur | Ajout |
|---|---|---|
| `back_tech` | `dotnet` | règles .NET Clean Architecture + CQRS |
| `back_tech` | `go` | règles Go : API performante, hébergement léger |
| `back_tech` | `python` | règles Python / FastAPI : API typée, hébergement léger |
| `front_tech` | `react` | règles React / Next (web) |
| `front_tech` | `expo` | règles Expo / React Native : iOS, iPadOS, Android, web, publication sur les stores |
| `front_tech` | `flutter` | règles Flutter / Dart : iOS et Android, publication sur les stores |

Chaque preset suit le même socle : architecture, structure des dossiers, modularité, réutilisabilité,
maintenabilité, sécurité, performance, interdits et quality gate. Dès qu'une techno est choisie,
`.ai/rules/stack-auth.md` fixe le protocole d'authentification que le back implémente et auquel le
front se branche. Ce sont des règles pour les agents : le template ne génère pas de code applicatif.
`back_tech=dotnet` avec `front_tech=react` ajoute le contrat back/front de cette paire.

L'ancienne question `tech_profile` est dépréciée ; un projet existant garde ses règles sans rien
changer (voir `docs/variables.md`).

## Installer sur un projet existant

Ne copie pas le template directement dans un repo mature sans preview.

```bash
cd mon-projet
git checkout -b codex/install-ai-context

rm -rf /tmp/ai-context-preview
copier copy gh:qhuy/ai_context /tmp/ai-context-preview \
  --data project_name=mon-projet \
  --data scope_profile=backend \
  --data docs_root=.docs

diff -qr /tmp/ai-context-preview . | less
```

Copie en priorité les scripts, hooks, quality gate et templates. Fusionne
manuellement les shims, règles locales et features existantes.

Guide complet : [MIGRATION.md](MIGRATION.md).

## Mettre à jour le template

```bash
copier update --conflict=rej
```

Par défaut, Copier cible le dernier tag publié (cadence régulière, voir `RELEASE.md`). Pour suivre `main` sans attendre le prochain tag, `--vcs-ref=HEAD` reste disponible mais peut appliquer des changements pas encore stabilisés — voir `docs/upgrading.md`.

`--conflict=rej` garde les scripts exécutables sans marqueurs `<<<<<<<` inline ; inspecte les `.rej` avant commit.

Si `.copier-answers.yml` manque :

```bash
bash .ai/scripts/aic.sh repair-copier-metadata
bash .ai/scripts/aic.sh repair-copier-metadata --apply
```

Pour estimer une update sans toucher au worktree courant :

```bash
bash .ai/scripts/aic.sh template-diff
```

Guide complet : [docs/upgrading.md](docs/upgrading.md).

## Checks utiles

| Commande | Rôle |
|---|---|
| `bash .ai/scripts/check-shims.sh` | vérifie que les shims restent minces et pointent vers `.ai/index.md` |
| `bash .ai/scripts/check-agent-config.sh` | vérifie les configs Claude/Codex et scripts de hooks référencés |
| `bash .ai/scripts/check-features.sh --no-write` | valide frontmatter, scopes, `depends_on`, `touches` (read-only) |
| `bash .ai/scripts/check-feature-docs.sh` | vérifie les sections obligatoires des fiches |
| `bash .ai/scripts/check-feature-freshness.sh --staged --strict` | bloque si code stage sans fiche/worklog stage |
| `bash .ai/scripts/check-feature-coverage.sh` | détecte les fichiers non couverts par une feature |
| `bash .ai/scripts/check-product-links.sh` | valide les initiatives `product` et leurs liens |
| `bash .ai/scripts/measure-context-size.sh` | mesure le coût du contexte injecté |
| `bash .ai/scripts/doctor.sh` | diagnostic installation |
| `bash .ai/scripts/aic.sh ship` | tous les contrôles structurels de livraison ; code 1 si l'un d'eux bloque |
| `bash .ai/scripts/check-delivery-barrier.sh report` | résume ce que la barrière de livraison a signalé |
| `bash tests/smoke-test.sh` | test end-to-end du template |

## Variables d'environnement

| Variable | Effet |
|---|---|
| `AI_CONTEXT_DEBUG=1` | logs debug des hooks |
| `AI_CONTEXT_SHOW_ALL_STATUS=1` | inclut `done`, `deprecated`, `archived` dans le reminder |
| `AI_CONTEXT_FOCUS=<scope>` | réduit l'inventaire au scope + voisins 1-hop |
| `AI_CONTEXT_JOBS=<1 à 64>` | nombre de parts des contrôles lancées ensemble (défaut : nombre de processeurs, 8 au plus) |
| `AI_CONTEXT_DOCS_ROOT=<dir>` | override du dossier de docs métier |
| `AIC_DOC_GATE=off` | échappatoire tracée du gate Stop de fraîcheur (WIP explicite) |
| `AI_CONTEXT_REVIEW_REGISTRY=<fichier>` | remplace le registre des relectures du poste (défaut `~/.local/state/ai-context/relectures.registre`) |
| `AIC_AGENT_MODEL_GUARD=off` | désactive le garde-fou Claude Code qui refuse une délégation à un sous-agent sans paramètre `model` |

## FAQ

**Faut-il documenter tout le code dès le départ ?**

Non. Tu peux adopter progressivement. `check-feature-coverage.sh --warn` liste
les orphelins. Passe en `--strict` seulement quand le mesh couvre suffisamment le
projet.

**Est-ce que ça marche sans Claude ?**

Oui. Codex reçoit par défaut le reminder par tour et le gate de fraîcheur en fin
de turn (hooks natifs `.codex/hooks.json` générés dès que `codex` est sélectionné,
opt-out `enable_codex_hooks=false`, trust de la couche projet au premier
lancement). Les autres agents ont les shims, règles,
git hooks, checks et scripts `aic.sh`. Claude ajoute l'injection feature avant
édition et l'auto-worklog.

**Pourquoi ne pas tout mettre dans `AGENTS.md` ou `CLAUDE.md` ?**

Parce que ces fichiers grossissent vite et deviennent chers en tokens. Ici, les
shims restent minces. `AGENTS.md` porte l'entrée standard et les règles dures ;
`.ai/index.md` charge le reste juste-à-temps.

**Où mettre les règles spécifiques à mon projet ?**

Dans `.ai/project/index.md` et les fichiers qu'il référence. Ce dossier est
project-owned et n'est pas écrasé par `copier update`.

**Comment éviter une roadmap parallèle ?**

Le scope `product` ne remplace pas ton outil produit. Il relie initiative,
références externes, features dev, evidence et prochaine décision.

**Le template supporte-t-il les monorepos ?**

Oui. Utilise `docs_root=docs` si nécessaire et crée des scopes adaptés
(`back-api`, `back-worker`, `front-web`, etc.).

## Documentation

- [README_AI_CONTEXT.md](README_AI_CONTEXT.md) - guide généré dans les projets consommateurs ; dans ce repo source, `README.md` reste l'entrée canonique
- [GLOSSARY.md](GLOSSARY.md) - vocabulaire maison (Pack A, shim, mesh, touches, HANDOFF, frame, OKF, dogfood...)
- [docs/getting-started.md](docs/getting-started.md) - démarrage détaillé
- [MIGRATION.md](MIGRATION.md) - migration brownfield
- [docs/upgrading.md](docs/upgrading.md) - updates Copier
- [docs/variables.md](docs/variables.md) - variables Copier
- [examples/](examples/) - réponses Copier pré-remplies (`--data-file`) pour scaffold non-interactif
- [CHANGELOG.md](CHANGELOG.md) - versions et breaking changes
- [PROJECT_STATE.md](PROJECT_STATE.md) - état et roadmap mainteneur

Routines mainteneur (prompts versionnés, exécutés par un agent) :

- [docs/audit/REVIEW_PROMPT.md](docs/audit/REVIEW_PROMPT.md) - audit interne du dépôt (qualité, parité, sécurité) ; rapports dans [docs/audit/reports/](docs/audit/reports/)
- [docs/veille/WATCH_PROMPT.md](docs/veille/WATCH_PROMPT.md) - veille hebdo écosystème Claude/Codex et standards agents ; rapports dans [docs/veille/reports/](docs/veille/reports/)

## Contribuer

Pour modifier le template :

```bash
bash tests/smoke-test.sh
```

Règles mainteneur :

- un sous-chantier = un commit ;
- commits en français ;
- si un script existe dans `.ai/scripts/` et `template/.ai/scripts/`, modifier les deux ;
- ne pas grossir Pack A sans raison.

Voir aussi :

- [CONTRIBUTING.md](CONTRIBUTING.md)
- [SECURITY.md](SECURITY.md)
- [RELEASE.md](RELEASE.md)

## Réutilisation des utilitaires

Le Feature Mesh porte les capacités via `capabilities: [environnement/nom]` sur
une fiche `type: contract`. Les racines communes sont project-owned dans
`.ai/project/utility-roots.json`, absent d'un rendu neuf : tant qu'aucune capacité
n'est déclarée, le contrôle est un no-op. Contrat :
[.ai/rules/utility-reuse.md](.ai/rules/utility-reuse.md).
`bash .ai/scripts/check-utility-capabilities.sh` vérifie les déclarations ; il est
aussi appelé par `check-features.sh` dans la CI et la quality gate.

## Licence

PolyForm Noncommercial 1.0.0 - voir [LICENSE](LICENSE). Toute utilisation
commerciale exige l'accord écrit préalable de l'auteur.
