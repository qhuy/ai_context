# Worklog — core/tech-python-preset

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Preset de règles Python et valeur python de back_tech
- Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`
- Phase : spec ; rien d'implémenté.

## 2026-11-26 — Revue Codex des fiches, ronde 0 : constats corrigés
- Constat 4 : vérifié, PRE-1 à PRE-6 est cohérent avec les puces ; aucune modification de la fiche.

## 2026-11-26 — Plan d'implémentation (chantier autonome, lot 7)
- Exécution : chantier autonome, copie de travail jetable (branche `aic/core-socles-techniques-01`), aucun commit.
- Surfaces : `tests/unit/test-tech-stack-presets.sh` et `tests/unit/test-surface-manifest.sh` (tests d'abord) ; `template/.ai/rules/tech-python.md.jinja` ; `copier.yml` (valeur `python`, `_exclude`) ; `template/.ai/index.md.jinja` ; `template/README_AI_CONTEXT.md.jinja` ; `docs/variables.md` ; `examples/backend-python.yml` ; `MIGRATION.md` ; `CHANGELOG.md` ; `tests/smoke-test.sh` ; `.ai/scripts/check-dogfood-drift.sh`.
- Ordre : tests (constat du rouge) → preset → `copier.yml` → index et README du gabarit → docs et exemple → smoke-test et dogfood → vérifications.
- Conventions lues : modèle du lot 0 (commit `4ff81f6` : `tech-go.md.jinja`, `stack-auth.md.jinja`, `copier.yml`, tests, docs), `template/.ai/review/tech/python.md.jinja` (cohérent, non modifié), `.ai/rules/utility-reuse.md`, `CONTRIBUTING.md` « Ajouter un preset technique ».

## 2026-11-26 — Revue Codex, ronde 0
- `adverse-review.sh --author=claude --adverse=codex --model=gpt-6-astra --effort=high --staged`, niveau `risky`, `crossed: yes`, intégrité intacte, verdict « go avec réserves ». Preuve : `lot01-review/r0.md`.
- Constat 1 (major, corrigé) : les scénarios `upd-python-new` et `upd-python-keep` toléraient un plantage du nettoyage de Copier sans vérifier la version atteinte ; un update non abouti passait au vert. Correction : contrôle de `_commit` (`v999.0.0`, `v999.0.1`) après chaque update, comme les scénarios historiques. Preuve : l'assertion échoue sur un fichier de réponses resté à `v999.0.0` (simulation à la main), puis scénarios réels rejoués.
- Constat 2 (minor, réfuté) : le preset n'est pas décliné selon `commit_language`. La décision D12 vise la documentation du projet généré par les socles de code (lots 3 et suivants) ; aucun fichier `template/.ai/rules/*.md.jinja` n'utilise `commit_language`, et les quatre presets existants sont en français. Une version anglaise du seul preset Python casserait le socle commun et son test. Réserve conservée pour le mainteneur : une traduction des règles, si elle est voulue, concerne tous les presets à la fois.

## 2026-11-26 — Revue Codex, ronde 1 et vérifications
- Ronde 1 : `adverse-review.sh --staged --previous=<ronde 0>`, `crossed: yes`, intégrité intacte, verdict « go avec réserves » ; constats 1 (réfuté) et 2 (corrigé) levés, aucun nouveau défaut. Réserve de Codex : son bac à sable en lecture seule n'a pas pu exécuter les tests de rendu et de mise à jour (rejoués ici).
- Preuves : `test-tech-stack-presets.sh` vert après correction (deux updates réels, `_commit` contrôlé) ; `test-surface-manifest.sh` vert ; `check-feature-docs.sh --strict` vert ; `check-dogfood-drift.sh` vert avec le profil `python-react` ; `check-feature-freshness.sh --staged --strict` OK (lignes ajoutées aux worklogs core `dogfood-runtime-sync`, `template-engine`, `aic-surface-canonical`, `feature-index-cache`, `starter-proof-and-docs`).
- Non-régression : `BASELINE: preexisting reason=rouge-sur-base-et-branche` ; mêmes tests rouges sur `origin/claude/exciting-mayer-rfk4er` et sur la branche (environnement Git Bash du poste).
- Points à revalider : règles Python à relire par un praticien de la techno (PRE-6) ; `smoke-test.sh` non rejoué en entier sur ce poste (échec connu de `grep` sous charge) ; ses ajouts ont été vérifiés par un rendu manuel équivalent.
