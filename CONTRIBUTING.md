# CONTRIBUTING — ai_context

Merci de contribuer ! Ce projet est un template `copier` — toute évolution doit rester rétro-compatible côté consommateurs (`copier update` ne doit pas casser un projet déjà scaffoldé) et synchronisée des deux côtés (template + dogfooding).

## Installation dev

```bash
# Cloner le repo
git clone https://github.com/qhuy/ai_context.git
cd ai_context

# Activer les git hooks (Conventional Commits + auto-progression)
git config core.hooksPath .githooks
chmod +x .githooks/*

# Prérequis runtime
brew install jq yq shellcheck             # macOS
# ou : apt install jq shellcheck + yq depuis https://github.com/mikefarah/yq

# Copier (pour rendre le template)
pip install --user 'copier>=9'

# Lancer la suite unitaire complète (parallèle, une sortie par test)
bash tests/run-unit-tests.sh

# Lancer le smoke-test (28+ étapes ; ne rejoue pas la suite unitaire)
bash tests/smoke-test.sh
```

## Synchronisation template ↔ runtime dogfoodé

Le repo contient **deux** copies de chaque script runtime :

| Emplacement | Rôle |
|---|---|
| `.ai/scripts/<name>.sh` | runtime dogfoodé — utilisé pour valider sur ce repo |
| `template/.ai/scripts/<name>.sh.jinja` | source du template — rendue par `copier copy` |

**Règle** : si une correction touche un script qui existe des deux côtés, applique-la des deux côtés dans le même chantier. Une divergence accidentelle est un bug.

Cas spéciaux :
- Certains scripts ont des helpers ou routes source-only côté dogfood (`dogfood-update`, `check-dogfood-drift`) ; documente explicitement toute absence volontaire de miroir template.
- Le template peut contenir des constructs Jinja (`{{ project_name }}`, `{% raw %}${#arr[@]}{% endraw %}`) absents côté runtime. Ne supprime pas ces blocs sans comprendre ce qu'ils protègent.

## Ajouter un script runtime

1. Décide où il vit : seulement template (rare) ou des deux côtés (par défaut).
2. Sourcer `_lib.sh` au début (`require_cmd`, `path_matches_touch`, etc.).
3. Préfère les helpers existants : ne ré-implémente pas le matching `touches:`.
4. Compatibilité Bash 3.2 (macOS) — voir section dédiée.
5. Ajoute au moins une assertion dans `tests/smoke-test.sh`.
6. Documente dans le tableau « Scripts runtime » du `README.md`.
7. Si le script est utile depuis la surface `aic`, ajoute une route dans `template/.ai/scripts/aic.sh.jinja`.

### Moratoire sur la croissance du moteur bash

Le runtime totalise ~8 700 lignes de bash (41 scripts) : c'est le principal coût
de maintenance du projet, avec un vrai risque de fond (parsing YAML en
grep/sed/awk, locks fragiles sur de gros repos). L'inertie a de la valeur — 43
tests unitaires, CI 3 OS, `copier update` chez des consommateurs existants — donc
pas de réécriture. Mais la croissance doit être **gelée** :

- Toute nouvelle logique **non triviale** (parsing, résolution de graphe,
  scoring, ranking) ne s'ajoute pas en bash par défaut. Pose la question avant
  d'écrire : un helper `_lib.sh` existant suffit-il ? Sinon, justifie le choix
  du bash dans la fiche feature (`Décisions`), ou propose un module unique
  (un seul point d'entrée, pas dispersé script par script).
- Étendre le cœur du mesh (`build-feature-index.sh`, `check-features.sh`,
  `features-for-path.sh` et leurs parsers YAML) demande une justification
  explicite dans la fiche — ce cœur est déjà le plus dense et le plus fragile
  du runtime.
- Le fallback YAML sans `yq` (awk/sed, `build-feature-index.sh` et
  `check-features.sh`) est un choix délibéré de portabilité (Bash 3.2 macOS, CI
  nue, conteneurs minimalistes sans `yq`) — voir `core/feature-mesh-contract-alignment`
  (« Hors périmètre : rendre `yq` obligatoire »). Ne le retire pas pour
  simplifier le code ; durcis-le si tu trouves un bug, comme les correctifs
  précédents (bornage au frontmatter, flow-style `touches: [a, b]`).
- Ce moratoire est une règle de revue, pas un gate automatisé : aucun script ne
  peut mesurer la « trivialité » d'un ajout. Une PR qui grossit sensiblement le
  moteur bash sans justification écrite doit être refusée en review.

### Moratoire de surface (v1.0+)

À partir de v1.0, le **contrat public est gelé**. Contrairement au moratoire bash
ci-dessus, celui-ci est **gaté automatiquement** : les surfaces sont énumérables,
donc snapshotées dans `tests/unit/test-surface-manifest.sh` (lancé en CI et par la
suite unitaire complète). Ce qui est gelé :

1. **Questions Copier** — identifiants, ordre, types, `multiselect`, valeurs de
   choix, défauts, conditions `when`, validateurs, et leurs effets de rendu.
2. **Cycle d'update** — `_answers_file`, `_skip_if_exists` (l'overlay projet n'est
   jamais réécrit), `_migrations` en **lecture seule** (Copier n'écrit jamais dans
   le mesh d'un consommateur).
3. **Surface CLI classée en 4 niveaux** — `stable`, `stable-maintenance`,
   `deprecated`, `interne` (voir `bash .ai/scripts/aic.sh --help`).
4. **Schéma fiche** — champs requis, enums fermés, patterns.
5. **Contrat machine de l'index** — enveloppe, clés, types, nullabilités,
   `schema_version`.
6. **Clés `.ai/config.yml` réellement lues** (une clé scaffoldée que rien ne lit
   n'a pas sa place dans le contrat : soit on l'implémente, soit on la retire).
7. **Modèle de shims** — `AGENTS.md` toujours rendu et auto-suffisant, dérivés
   conditionnels, agents dépréciés sans artefact.
8. **Matrice de capacités et d'enforcement** par profil (`agents`,
   `adoption_mode`, `vcs_provider`, `enable_*`, `scope_profile`). C'est la matrice
   qui est gelée, **pas** le câblage par agent : Claude, Codex, les git hooks et
   la CI portent chacun un sous-ensemble différent des garanties, et ce
   sous-ensemble peut évoluer.

Règle SemVer :

| Changement | Bump |
|---|---|
| Retrait, renommage ou resserrement d'un élément gelé | MAJOR + section `MIGRATION.md` |
| Ajout rétro-compatible à défaut sûr | MINOR + justification écrite (fiche, section Décisions) |
| Correction sans effet sur le contrat | PATCH |

Quand le manifeste échoue, il ne dit pas quel bump appliquer — il force la
décision. Mets à jour le snapshot **et** tranche explicitement le bump.

**Piège vérifié à connaître** : retirer une *valeur de choix* Copier n'est pas
équivalent à retirer une question. Face à une réponse stockée hors `choices`,
Copier jette la réponse **entière** et applique le défaut — un consommateur en
`agents: [cursor, gemini]` se retrouve en `[claude, codex]`, donc perd `cursor` et
gagne `claude` sans l'avoir demandé. Pour retirer une valeur, préfère la
**déprécier** (valeur conservée, plus aucun artefact rendu) et ne la retirer qu'au
MAJOR suivant. C'est la raison d'être du niveau `deprecated`.

Enfin, même quand le manifeste est à jour, une PR qui grossit le contrat public
sans justification écrite doit être refusée en review : le gate empêche
l'accident, pas la dérive volontaire.

## Ajouter un preset technique

Un preset est un fichier `template/.ai/rules/tech-<techno>.md.jinja`, rattaché à un seul scope
(`back_tech` ou `front_tech`). Il énonce des règles vérifiables, pas des conseils.

1. Reprendre le socle des presets existants : Stack déclarée, Architecture, Structure des dossiers,
   Modularité, Réutilisabilité, Maintenabilité, Sécurité, Performance, Interdits explicites, Quality
   gate (commandes bloquantes, seuil de tests minimum, documentation à mettre à jour). S'inspirer d'un
   preset du même scope quand une règle est pertinente pour la nouvelle techno.
2. Brancher la section Sécurité sur `.ai/rules/stack-auth.md` : le preset dit comment la techno applique
   le protocole, il ne le redéfinit pas.
3. Ajouter la valeur à `back_tech` ou `front_tech` dans `copier.yml`, sa règle `_exclude` (avec le repli
   sur `tech_profile`, voir le commentaire en place), puis `template/.ai/index.md.jinja` et
   `template/README_AI_CONTEXT.md.jinja`.
4. Mettre à jour `tests/unit/test-surface-manifest.sh` (ajout de valeur = MINOR), compléter
   `tests/unit/test-tech-stack-presets.sh` et `docs/variables.md`.

Une techno par scope : ne jamais ajouter une valeur qui combine deux technos.

## Ajouter un skill Claude

1. Crée le squelette `template/.claude/skills/<verb>/SKILL.md.jinja` + `workflow.md.jinja`.
2. Frontmatter `name: <verb>` exact (vérifié par `tests/smoke-test.sh`).
3. Distingue clairement « commande exposée » vs « skill interne » dans la table du `README.md`.
4. Si la commande modifie l'état projet, ajoute un test smoke (ex: scaffold, exécution, vérif effet).

## Compatibilité Bash 3.2 (macOS)

macOS livre Bash 3.2 par défaut. Les scripts générés **doivent** rester compatibles sauf justification :

- ❌ `mapfile` / `readarray` (Bash 4+)
- ❌ `declare -A` (associative arrays — Bash 4+)
- ❌ Substitutions GNU-only (`sed -i ''` vs `sed -i`, `date -d` vs `date -r`, etc.) sans fallback
- ❌ `${var,,}` / `${var^^}` (case modification — Bash 4+)
- ✅ `[[ ${#arr[@]} -gt 0 ]]` puis `for x in "${arr[@]}"` pour itérer en safety set -u

Le smoke-test vérifie l'absence de `mapfile` dans `pr-report.sh`. Étends-le si tu introduis un nouveau script critique.

## Conventions de commit

Conventional Commits **bloquant** via `.githooks/commit-msg`. Format :

```
<type>[(scope)][!]: <description>

<body optionnel>
```

Types : `feat`, `fix`, `refactor`, `chore`, `test`, `docs`, `style`, `perf`, `ci`, `build`, `revert`.

Règles spécifiques :
- `feat:` exige une fiche feature touchée dans le même commit (`.docs/features/<scope>/*.md`). Bloqué par `commit-msg`.
- `fix:` / `refactor:` sur du code de feature → entrée au worklog (fiche `done` : ligne d'Historique).
- Commits en **français** (règle projet héritée par les scaffolds via `commit_language`).

## Anti-doc-drift (BLOQUANT)

Quand une feature change, vérifie dans le même chantier :

- `README.md` (référence utilisateur)
- `CHANGELOG.md` (`Unreleased` regroupé pour la prochaine release)
- `PROJECT_STATE.md` (état + roadmap)
- `MIGRATION.md` (si la migration utilisateur change)
- `copier.yml` (questions + `_message_after_copy`)
- `template/.claude/skills/**/*.jinja` (workflows skill alignés)
- `tests/smoke-test.sh` (au moins une assertion)
- Scripts dogfoodés **et** template si applicable

Tu as raté un fichier ? Ajoute-le ici, pour la prochaine fois.

## Release

Voir [`RELEASE.md`](RELEASE.md) pour la checklist complète. En résumé :

```bash
bash tests/run-unit-tests.sh
bash tests/smoke-test.sh
# Tester les rendus Copier sur les profils critiques (lite/strict/docs/en/codex)
# Mettre à jour CHANGELOG.md (Unreleased → vX.Y.Z)
# Mettre à jour PROJECT_STATE.md
# Tag : git tag vX.Y.Z && git push --tags
```

## Sécurité

Voir [`SECURITY.md`](SECURITY.md) pour la politique de signalement et les règles de logging des hooks (worklogs, `.progress-history.jsonl`, `.session-edits.log`).
