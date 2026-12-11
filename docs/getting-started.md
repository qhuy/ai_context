# Getting Started

Vocabulaire utilisé ci-dessous (Pack A, shim, mesh, touches, HANDOFF, frame, OKF...) : [`GLOSSARY.md`](../GLOSSARY.md).

## Prérequis

- Python 3.9+ (requis par copier)
- `copier` ≥ 9.x : `pip install --user copier` ou `brew install copier`
- `jq` (pour les checks et hooks) : `brew install jq` sur macOS, `apt install jq` sur Linux
- `yq` v4 (recommandé, parsing YAML propre ; **requis** pour l'option de chantier autonome d'`aic-dev`,
  `AI_CONTEXT_DEV_UNATTENDED=1`, qui valide par lui les fichiers de lot) : <https://github.com/mikefarah/yq>

## Plateformes supportées

| Plateforme | Statut | Notes |
|---|---|---|
| Linux (Ubuntu, Debian, Arch...) | ✅ Supporté | CI matrix `ubuntu-latest` |
| macOS | ✅ Supporté | CI matrix `macos-latest` |
| Windows + WSL2 | ✅ Supporté (best-effort) | Recommandé pour les devs Windows ; comportement identique à Linux |
| Windows + Git Bash | ⚠️ Best-effort | Marche en pratique (mkdir-lock, mktemp, find -print0 sont portables), pas de CI dédiée. Installer `jq`/`yq` via Scoop ou Chocolatey |
| Windows + PowerShell pur | ❌ Non supporté | Les scripts `.ai/scripts/*.sh` et les git hooks sont en bash |

Sous Windows + Git Bash :

```powershell
# Scoop (recommandé)
scoop install jq yq

# Ou Chocolatey
choco install jq yq
```

Puis ouvrir Git Bash dans le projet et lancer les commandes habituelles.

Limites connues sous Windows + Git Bash (constatées le 2026-09-17, poste Windows 11) :

- `jq` natif Windows écrit des fins de ligne CRLF : les scripts qui sourcent
  `.ai/scripts/_lib.sh` l'appellent automatiquement avec `-b` (mode binaire).
  Pour tes propres pipelines sous Git Bash, ajoute `-b` toi-même.
- `core.autocrlf=true` (défaut de Git for Windows) rend le working tree en CRLF
  alors que Copier rend en LF : `check-dogfood-drift.sh` compare sans tenir
  compte des fins de ligne, ce n'est pas un drift.
- L'outillage dogfood du dépôt source (`dogfood-update.sh`,
  `check-dogfood-drift.sh`, `tests/smoke-test.sh` et les tests `dogfood-*`)
  dépend de `rsync`, absent de Git for Windows. Sans lui, la seule exécution
  complète du smoke test est la CI (`ubuntu-latest`, `macos-latest` ;
  `windows-latest` reste best-effort).

## Scaffold

```bash
copier copy gh:qhuy/ai_context ./mon-projet
cd mon-projet
git init && git add -A && git commit -m "chore: installer ai_context"
```

Le message affiché après le scaffold (`_message_after_copy`) résume déjà les
prochaines étapes pour le mode d'adoption choisi — cette page les détaille.

## Installer ai_context dans un dépôt externe sans l'exposer

Cas d'usage : un dépôt client où l'outillage IA ne doit **jamais** apparaître
dans l'historique ni dans une merge request.

Poser l'exclusion **avant** `copier copy` — `.git/info/exclude` est local au
clone et n'est pas poussé, contrairement à `.gitignore` qui révélerait
l'outillage à toute personne lisant le dépôt :

```bash
cat >> .git/info/exclude <<'EOF'
/.ai/
/.claude/
/.githooks/
/.docs/
/.copier-answers.yml
/AGENTS.md
/CLAUDE.md
/GLOSSARY.md
/README_AI_CONTEXT.md
EOF
```

Puis scaffolder avec des réponses adaptées à un dépôt hôte :

```bash
copier copy gh:qhuy/ai_context .
```

- `agents` : `["claude"]` seul si `.agents/` appartient déjà au projet hôte —
  sinon le dossier tiers coexiste, mais autant ne pas en générer un second ;
- `enable_ci_guard` : `false`, la CI du dépôt hôte ne doit pas voir ai_context ;
- `commit_language` : celle du dépôt hôte, pas la tienne.

Activer enfin le mode « fiches hors VCS », sans lequel les gates de fraîcheur
échouent systématiquement (une fiche exclue n'est ni « staged » ni « pending ») :

```bash
mkdir -p .ai/project
cat >> .ai/project/config.yml <<'EOF'
features:
  vcs_tracked: false
EOF
git config core.hooksPath .githooks
bash .ai/scripts/docs-baseline.sh --write
bash .ai/scripts/doctor.sh   # → « fiches hors VCS : actif »
```

`core.hooksPath` n'est pas optionnel ici : le hook `post-commit` resynchronise
`.ai/.docs-baseline.json` après chaque commit, et c'est cette baseline qui dit
aux gates ce qui a bougé depuis. Détail des clés : `docs/variables.md`.

## Vérifier l'installation

```bash
bash .ai/scripts/check-shims.sh              # → ✅ PASS attendu
bash .ai/scripts/check-features.sh --no-write # → ⚠️ aucune feature (normal au départ, mesh vide)
bash .ai/scripts/doctor.sh                    # → diagnostic complet (dépendances, hooks, checks)
```

`--no-write` est important : sans lui, `check-features.sh` régénère
`.ai/.feature-index.json` sur disque. Les checks read-only (`doctor`,
`quality-gate`, la CI) consomment tous un index temporaire ou le cache
existant — préfère `--no-write` pour toute vérification qui ne doit pas
modifier le workspace.

## Après scaffold

1. **Lire `AGENTS.md`** à la racine du projet généré, puis `.ai/index.md`.
2. **Activer les git hooks** (si le mode d'adoption choisi les génère —
   absent en mode `lite`) :
   ```bash
   git config core.hooksPath .githooks
   chmod +x .githooks/*
   ```
3. **Registre de scopes projet** (optionnel, recommandé si le projet a
   plusieurs apps/couches/préoccupations) : skill `aic-onboard` (Claude/Codex)
   — peuple `.ai/project/<scope>/index.md` avec les conventions tribales que
   le scan de code ne peut pas inférer. Garder `.ai/rules/<scope>.md`
   générique par ailleurs.
4. **Cadrer la première tâche** : skill `aic-frame` (une intention précise)
   ou `aic-pilot` (un audit, plusieurs constats, un suivi transverse). En
   CLI/Codex sans hook : `bash .ai/scripts/aic.sh frame "<objectif>"`.
5. **Créer la première fiche feature** quand une vraie feature démarre :
   skill `aic-document-feature`, ou directement `.docs/FEATURE_TEMPLATE.md`
   comme squelette sous `.docs/features/<scope>/<id>.md`.
6. **Activer les hooks Claude** : dans Claude Code, commande `/hooks`, activer
   ce que tu veux (`UserPromptSubmit` reminder, `PreToolUse` contexte +
   commit guard, `PostToolUse`/`Stop` auto-worklog/auto-progress).

## Quand utiliser quoi

| Situation | Commande |
|---|---|
| Projet multi-apps/couches, savoir tribal à capturer | `aic-onboard` |
| Une intention précise, avant d'écrire du code | `aic-frame` |
| Un audit, plusieurs constats/bugs/décisions à ne pas oublier | `aic-pilot` |
| Cadrage déjà posé, besoin de structurer l'exécution multi-étapes | `aic-dev-plan` |
| Fiche cadrée à mener seule jusqu'à la PR, revue par débat (cockpit AI Debate configuré) | `aic-dev` |
| Intention à cadrer sans vous, ou fiches déjà fusionnées à développer sans vous, jusqu'à des PR en brouillon et un bilan (expérimental ; sur votre demande explicite seulement) | `aic-autopilote` |
| La demande ou la tâche est floue, bloquée, contradictoire | `aic-diagnose` |
| Où en est le travail (en cours, bloqué, stale) ? | `aic-status` |
| Documenter, auditer ou clôturer une fiche feature | `aic-document-feature` |
| Relire les risques du delta courant avant review/PR | `aic-review` |
| Est-ce prêt à commit/PR ? | `aic-ship` |

Détail des onze intentions et de leur surface CLI équivalente (Codex, agents
non hookés) : `README_AI_CONTEXT.md` § Workflow quotidien.

### Règles métier partagées

Quand une fiche applique ou veut changer une règle métier écrite ailleurs
(fiche `reference` ou `contract`, éventuellement dans un autre dépôt), elle la
cite par un lien au lieu de la recopier : `.ai/workflows/business-knowledge.md`.
Pour vérifier ces liens :

```bash
bash .ai/scripts/aic.sh knowledge check-links
bash .ai/scripts/aic.sh knowledge impacts feature://<scope>/<id>
```

Les liens vers un autre dépôt deviennent vérifiables quand le poste indique le
chemin de ce dépôt, facultativement, dans `.ai/neighbors.local` (non versionné,
une ligne `nom=chemin`) ou dans `AI_CONTEXT_NEIGHBOR_REPOS`.

#### Exemple : un dépôt de cadrage pour deux applications

Un dépôt `cadrage` décrit les évolutions de deux applications fictives :
`billetterie`, codée dans le dépôt `appli-billetterie`, et `paiement`, codée
dans `appli-paiement`. Il déclare cette correspondance une fois, dans sa couche
projet (que `copier update` ne réécrit pas) :

```yaml
# .ai/project/config.yml du dépôt cadrage
knowledge:
  reference_repos:
    - billetterie|appli-billetterie|docs/regles   # dossier des références connu
    - paiement|appli-paiement                     # dossier fixé à la première référence
```

```bash
bash .ai/scripts/aic.sh knowledge repos
```

Une évolution pose une règle nouvelle : « un bénéficiaire se modifie au plus
deux fois ». La billetterie refuse le troisième changement ; le paiement bloque
le remboursement d'un billet modifié deux fois. Ce sont deux parts distinctes,
chacune produisant son propre résultat :

- la fiche de cadrage reste dans `cadrage` et vise les deux parts par
  `knowledge_proposes` ;
- l'agent propose de créer `billet-beneficiaire-modifiable` dans
  `appli-billetterie` (dossier `docs/regles`) et
  `paiement-beneficiaire-modifie-remboursement` dans `appli-paiement` (dossier
  à fixer), chacune validée par son propriétaire ;
- chaque part nomme l'autre dans `external_refs.knowledge_parts`, si bien que
  `knowledge copies` ne prend pas l'une pour une copie de l'autre.

Sans déclaration, rien ne change : l'agent demande le dépôt de chaque
référence. Détail : `.ai/workflows/business-knowledge.md`, « Dépôt de cadrage :
application, dépôt et dossier ».

`aic.sh frame-bootstrap` / `aic.sh frame-context` sont des alias historiques
stricts de `aic.sh frame` (voir `bash .ai/scripts/aic.sh --help`) : préférer
`frame` pour toute nouvelle documentation ou automatisation.

## Test en local du template lui-même

Depuis le repo `ai_context` (mainteneur du template, pas un projet
consommateur) :

```bash
bash tests/smoke-test.sh
```

Génère plusieurs projets dans `/tmp/ai-context-*` et valide l'ensemble des
checks (shims, features, docs, freshness, hooks réels, dogfood-drift) sur
une trentaine de combinaisons de profils.
