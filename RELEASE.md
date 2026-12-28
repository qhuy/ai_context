# RELEASE — ai_context

Checklist pour préparer une release du template. À suivre intégralement avant de poser un tag (et de l'utiliser via `copier copy --vcs-ref=vX.Y.Z`).

## Pré-requis

- Working tree propre (`git status` vide).
- Branche à jour avec `main`.
- Toutes les PRs prévues pour la version sont mergées.
- `bash .ai/project/scripts/controles-github.sh` rend `CONTROLES: ok` sur le commit à publier (§ 6).

## Checklist version

### 0. Allègement

`python3 .ai/project/scripts/alleger-journaux.py` annonce les preuves de relecture de plus de quatorze jours et les entrées automatiques des journaux à retirer ; `--appliquer` les retire. Livrer ce retrait avant la version.

### 1. Tests

La suite complète tourne sur GitHub, sous Linux, macOS et Windows : elle n'est pas à rejouer sur le poste. La
branche principale la joue à chaque envoi ; une demande de fusion laisse de côté le code de départ quand elle ne le
touche pas. Le contrôle du § 6 refuse un passage absent, partiel, rouge ou en cours.

Sans GitHub, ou pour chercher un défaut : `bash tests/run-unit-tests.sh`, puis `bash tests/smoke-test.sh`.

### 2. Rendus Copier critiques

Tester les profils suivants — chacun doit rendre sans erreur Jinja/YAML :

```bash
copier copy --defaults --trust --vcs-ref=HEAD --data project_name=smoke-standard . /tmp/ai-context-standard
copier copy --defaults --trust --vcs-ref=HEAD --data project_name=smoke-lite --data adoption_mode=lite . /tmp/ai-context-lite
copier copy --defaults --trust --vcs-ref=HEAD --data project_name=smoke-strict --data adoption_mode=strict . /tmp/ai-context-strict
copier copy --defaults --trust --vcs-ref=HEAD --data project_name=smoke-docs --data docs_root=docs . /tmp/ai-context-docs
copier copy --defaults --trust --vcs-ref=HEAD --data project_name=smoke-en --data commit_language=en . /tmp/ai-context-en
copier copy --defaults --trust --vcs-ref=HEAD --data project_name=smoke-codex --data 'agents=[codex]' . /tmp/ai-context-codex
copier copy --defaults --trust --vcs-ref=HEAD --data project_name=smoke-tfvc --data vcs_provider=tfvc . /tmp/ai-context-tfvc
copier copy --defaults --trust --vcs-ref=HEAD --data project_name=smoke-fullstack \
  --data scope_profile=fullstack --data back_tech=dotnet --data front_tech=react . /tmp/ai-context-fullstack
copier copy --defaults --trust --vcs-ref=HEAD --data project_name=smoke-mobile \
  --data scope_profile=fullstack --data back_tech=go --data front_tech=expo . /tmp/ai-context-mobile
```

Vérifier pour chaque rendu :
- pas d'erreur Jinja / YAML
- fichiers attendus présents (`AGENTS.md`, `.ai/index.md`, `.ai/scripts/*`, `.docs/FEATURE_TEMPLATE.md`)
- fichiers exclus correctement absents (`.githooks` en `lite`, `.claude/` sans Claude, `tech-react.md` hors `front_tech=react`, etc.)
- message post-copy cohérent avec les fichiers générés (pas d'instruction pour un fichier absent)
- profil `tfvc` : **pas** de `.githooks` (l'enforcement passe par les hooks agent + CI),
  provider persisté dans `.ai/config.yml` / `.copier-answers.yml`. La chaîne complète
  (doctor, review, freshness strict sur pending changes) est couverte automatiquement
  par `tests/unit/test-tfvc-e2e.sh` avec un faux `tf` ; la validation sur le `tf` RÉEL
  de l'organisation reste une étape mainteneur — voir `core/vcs-provider-abstraction`.

### 3. `copier update` sur un projet existant

Si un projet consommateur de référence est dispo, tester sur une **copie jetable** (jamais le projet réel) :

```bash
git clone --no-hardlinks <projet-consommateur> /tmp/update-test
cd /tmp/update-test
# _src_path pointe normalement vers gh:qhuy/ai_context ; pour tester le repo source local,
# éditer .copier-answers.yml (_src_path: <chemin-vers-ai_context>) puis committer localement.
copier update --vcs-ref=HEAD --conflict=rej --defaults --trust
```

`copier update` n'a qu'un seul positionnel (`destination_path`, défaut `.`) — il n'existe **aucun** moyen de passer la source en argument (contrairement à `copier copy`). La source est toujours lue depuis `_src_path` dans `.copier-answers.yml` du projet cible. Vérifier qu'aucune surprise sur les fichiers customisés (mesh existant, rules métier) et l'absence de fichiers `.rej`.

### 4. Documentation

- `CHANGELOG.md` : `Unreleased` finalisé sous le bon numéro de version, regroupé par sections (Nouveau / Changé / Corrigé / Tests / Migration / Breaking).
- `PROJECT_STATE.md` : section « Dernière version publiée » à jour, roadmap actualisée.
- `MIGRATION.md` : si comportement utilisateur change, instructions claires.
- `README.md` : tableaux Modes d'adoption / Champs actifs `.ai/config.yml` / Variables d'env synchronisés.
- Toutes les fiches `.docs/features/**/*.md` impactées : section **Historique** mise à jour avec la date et un résumé.
- Vérification automatique : `bash .ai/scripts/check-release-coherence.sh` (version CHANGELOG↔PROJECT_STATE + questions `copier.yml` toutes documentées dans `docs/variables.md`). Aussi branché en continu dans `.github/workflows/ai-context-check.yml`.

### 5. Versioning

Schema [SemVer](https://semver.org/) : `vMAJOR.MINOR.PATCH`.

| Type de changement | Bump |
|---|---|
| Breaking pour `copier update`, ou retrait, renommage ou resserrement du contrat public | MAJOR |
| Nouvelle option, nouveau script, nouveau hook (additif) | MINOR |
| Correction bug, doc-drift, sync template/runtime | PATCH |

Ce tableau est un résumé : la règle qui fait foi est celle de `CONTRIBUTING.md` § « Moratoire de surface (v1.0+) », avec la liste
de ce qui est gelé. La relire avant de choisir le numéro.

### 6. Commit + tag

```bash
git add CHANGELOG.md PROJECT_STATE.md ...
git commit -m "chore(release): vX.Y.Z"
git push origin main
# Attendre la fin des contrôles, puis :
bash .ai/project/scripts/controles-github.sh && git tag vX.Y.Z && git push origin vX.Y.Z
```

Si le script signale un contrôle jamais lancé sur ce commit (les filtres de chemins l'ont écarté), lancer la commande
qu'il donne. Même règle pour une version publiée depuis la page GitHub : le script d'abord, le bouton ensuite. La
v3.0.2 est sortie sans contrôle GitHub complet, et la v3.0.3 a corrigé ce qu'il aurait montré.

### 7. Sanity post-release

```bash
copier copy --trust --vcs-ref=vX.Y.Z gh:qhuy/ai_context /tmp/ai-context-released
bash /tmp/ai-context-released/.ai/scripts/check-shims.sh
bash /tmp/ai-context-released/.ai/scripts/doctor.sh
```

Si l'un échoue, créer un patch immédiat (`vX.Y.Z+1`) plutôt que rétracter le tag.

## Cas particuliers

### Breaking change (bump MAJOR)

- **Toujours** documenter dans `MIGRATION.md` une section dédiée `## vX.0.0 → vX+1.0.0`.
- Ajouter une note dans `CHANGELOG.md` avec un exemple concret de mise à jour.
- Préférer un message de dépréciation lors de la version précédente (`v(X-1).Y.Z`) qui annonce le breaking.

### Hotfix sur une release passée

Si `vX.Y.Z` a un bug critique, brancher depuis le tag :

```bash
git checkout -b hotfix/vX.Y.Z+1 vX.Y.Z
# fix + commit
git tag vX.Y.Z+1
git push origin vX.Y.Z+1
```

Puis cherry-pick / forward-port le fix sur `main`.

### Pré-release

Pour tester un changement risqué avec des early adopters :

```bash
git tag vX.Y.Z-rc.1
git push origin vX.Y.Z-rc.1
```

`copier copy --vcs-ref=vX.Y.Z-rc.1` permet de cibler la release candidate.
