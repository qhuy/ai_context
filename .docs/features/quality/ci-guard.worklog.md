# Worklog — quality/ci-guard

## 2026-07-07 — fix P1 : check-feature-docs --strict câblé hors du bloc adoption_mode=strict

- Constat (second audit du delta CI-7/CI-8 non commité) : `template/.github/workflows/ai-context-check.yml.jinja` câblait `check-feature-docs.sh --strict` (sans cible) hors du bloc `{%- if adoption_mode == 'strict' %}`, contrairement à `check-feature-coverage.sh --strict` correctement cantonné à ce bloc dans le même diff. Repro : une fiche `status: draft` avec sections encore vides (cas nominal d'une feature en cours, cf. AGENTS.md "fiche feature avant feat:") fait échouer `check-feature-docs.sh --strict` — donc la CI casse par défaut (`adoption_mode=standard`) au premier commit touchant des fiches feature, sans aucun avertissement dans `copier.yml`/CHANGELOG contrairement à `check-feature-coverage`.
- Fix : `template/.github/workflows/ai-context-check.yml.jinja` — `check-feature-docs.sh` (sans --strict) au step de base, `check-feature-docs.sh --strict` déplacé dans le bloc `{%- if adoption_mode == 'strict' %}`, symétrique à `check-feature-coverage`. `.ai/quality/QUALITY_GATE.md` (+ template) : ligne "Complétude fiche" alignée sur la formulation déjà utilisée pour "Couverture code→feature" (`adoption_mode=strict côté template`).
- Runtime `.github/workflows/ai-context-check.yml` (ce repo, dogfoodé en `adoption_mode=strict` permanent) inchangé à raison : les deux `--strict` inconditionnels y sont corrects, `check-dogfood-drift.sh` exclut explicitement ce fichier de la comparaison automatique (liste "source-only ignored").
- Validation : rendu Copier réel (rsync du working tree, comme `tests/smoke-test.sh`) en `adoption_mode=strict` → les deux `(strict)` présents et symétriques ; en `adoption_mode=standard` → aucun `--strict` sur check-feature-docs/coverage, YAML valide (`yaml.safe_load` PASS) dans les deux cas. `bash tests/smoke-test.sh` PASS.

## 2026-05-08 — couverture dogfood source
- Intent : eviter qu'un drift runtime dogfoode puisse passer hors CI source.
- Changement : `template-smoke-test.yml` se declenche aussi sur `.agents/**`, `.ai/**`, `.claude/**`, `.githooks/**`, `AGENTS.md`, `CLAUDE.md`, `README_AI_CONTEXT.md`, `.docs/FEATURE_TEMPLATE.md` et `tests/unit/**`.
- Ajout : etape explicite `bash .ai/scripts/check-dogfood-drift.sh` avant le smoke test.
- Validation : `check-dogfood-drift.sh` PASS local.

## 2026-05-12 — veille Claude/Codex
- Impact direct : le workflow CI source lance `bash .ai/scripts/check-agent-config.sh` avant le smoke-test.
- Parite template : `template/.github/workflows/ai-context-check.yml.jinja` alignee.
- Validation locale : `check-agent-config`, `doctor` et smoke-test PASS.

## 2026-05-14 — read-only CI

- Intent : aligner le workflow généré sur le contrat read-only des checks.
- Fichiers/surfaces : `.github/workflows/ai-context-check.yml`, `template/.github/workflows/ai-context-check.yml.jinja`.
- Décision : `check-features` est lancé avec `--no-write` en CI ; les rebuilds d'index restent explicites hors gate.
- Couverture : ajout des tests `test-build-feature-index-contract`, `test-read-only-checks-contract` et `test-product-reports-read-only` au workflow source. Le workflow template reste limité aux commandes rendues dans les projets downstream.
- Validation : à relancer via les tests unitaires ciblés, `check-features --no-write`, `check-feature-docs quality/ci-guard` et contrôle dogfood.

## 2026-05-14 — handoff core / index fallback

- HANDOFF core -> quality : `core/feature-mesh-contract-alignment` ajoute `test-build-feature-index-fallback`.
- Impact CI source : le workflow lance maintenant ce test après `test-build-feature-index-contract`.
- Le workflow template reste inchangé : les tests unitaires source ne sont pas rendus dans les projets downstream.
- Validation : `test-build-feature-index-fallback` PASS et `check-feature-docs quality/ci-guard` PASS avec warnings historiques.

## 2026-06-01 — suite unitaire complète en CI (audit U2)

- `ai-context-check.yml` : la liste manuelle de 6 tests unitaires (qui laissait 5 orphelins jamais exécutés en CI) est remplacée par une boucle `for t in tests/unit/*.sh`. Tout futur test est désormais couvert sans édition du YAML.
- Triggers `push`/`pull_request` élargis à `tests/**` (+ le workflow lui-même) : une PR ne modifiant que des tests déclenche désormais ce workflow.
- Les tests dépendant de copier (drift, overlay, regressions) se court-circuitent proprement quand copier est absent — ce workflow ne l'installe pas (couverture complète via le smoke).
- Validation : YAML chargé (yaml.safe_load) ; 5 orphelins relancés localement, PASS.

## 2026-06-01 — intégrité supply-chain du binaire yq (audit U6)

- Les 3 workflows (`ai-context-check.yml`, `template-smoke-test.yml`, et le template `.jinja` livré aux consommateurs) téléchargeaient yq v4.44.3 puis `chmod +x` sans vérification d'intégrité.
- Ajout d'une vérification sha256 épinglée (checksums officiels mikefarah/yq v4.44.3) entre download et chmod : Linux via `sha256sum -c`, macOS via `shasum -a 256 -c` (hash par arch arm64/amd64). Un asset corrompu ou substitué fait échouer le job.
- Hashes vérifiés contre les vrais binaires : linux_amd64, darwin_arm64, darwin_amd64 → match exact. Template rendu OK (la CI générée hérite du checksum).
- NB : à mettre à jour si `YQ_VERSION` change (les 3 hashes sont liés à v4.44.3).

## 2026-07-03 — A6 shellcheck hooks/tests
- Intent : fermer l'item A6 du frame de remédiation 2026-06-28 en lintant le code d'enforcement réel au-delà de `.ai/scripts/*.sh`.
- Fichiers/surfaces : `.github/workflows/ai-context-check.yml`, `.github/workflows/template-smoke-test.yml`, `template/.github/workflows/ai-context-check.yml.jinja`.
- Décision : utiliser `find` portable Linux/macOS pour collecter les hooks exécutables et `tests/**/*.sh`, au lieu de `globstar` qui n'est pas disponible sur le bash macOS 3.2.
- Validation : `shellcheck -S error` sur 83 fichiers collectés PASS ; YAML source OK ; `check-feature-docs --strict quality/ci-guard` PASS ; `check-features --no-write` PASS avec warnings OKF préexistants ; `check-feature-freshness --worktree --strict` OK ; `git diff --check` OK ; `check-dogfood-drift` PASS ; `tests/smoke-test.sh` PASS.
- Next : commit dédié A6, puis reprendre le frame de remédiation.

## 2026-07-03 — done
- Intent : clôturer `quality/ci-guard` après livraison A6 et revalidation du workflow source/template.
- Fichiers/surfaces : `.docs/features/quality/ci-guard.md`, `.docs/features/quality/ci-guard.worklog.md`.
- Décision : statut `done` ; la CI reste le filet d'enforcement au-dessus des hooks locaux, avec Windows best-effort.
- Validation : `shellcheck -S error` sur 90 fichiers collectés PASS ; YAML source chargé par `yaml.safe_load` ; `bash .ai/scripts/check-dogfood-drift.sh` PASS ; `bash .ai/scripts/check-feature-docs.sh --strict quality/ci-guard` PASS ; `bash .ai/scripts/check-feature-freshness.sh --worktree --strict` OK.
- Next : aucune action immédiate.

## 2026-07-24 — couverture incidente (v1.0, retrait gemini)
- Path trigger `GEMINI.md` retiré des deux workflows (runtime `.github/workflows/ai-context-check.yml` + miroir template) : le fichier n'est plus rendu depuis le retrait du choix `gemini`. Aucun changement des étapes de check ni du contrat CI.

## 2026-07-24 — v1.0 / C12 : manifeste de surface gaté en CI
- Nouvelle étape `test-surface-manifest (contrat public v1.0)` dans `.github/workflows/ai-context-check.yml` : fait échouer la CI sur tout écart au contrat gelé (routes par niveau, questions Copier, cycle d'update, schéma, index typé, clés config lues, shims, matrice de capacités).
- Source-only, non mirrorée dans le template : un consommateur n'a ni `copier.yml` ni `template/` à snapshoter — même raison que `check-release-coherence`.
- Le workflow runtime étant déjà exempté du drift dogfood (source-only), aucun miroir à synchroniser.

## 2026-08-21 — PATH Copier portable dans le smoke multi-OS

- Constat CI pré-release : sur le runner macOS, `python3 -m pip install --user` a installé `copier` sous le répertoire utilisateur de Python 3.14, absent du `PATH`; l'étape dogfood échouait avant même le smoke. Le chemin codé en dur dans l'étape suivante ne couvrait que Python 3.12/3.9 et arrivait trop tard.
- Correction : après installation, le workflow calcule le répertoire `scripts` du schéma utilisateur de l'interpréteur réellement employé et l'ajoute à `GITHUB_PATH`. Toutes les étapes suivantes, y compris dogfood, utilisent ainsi le même binaire sur Linux, macOS et Windows best-effort.
- Le `PATH` statique de l'étape smoke est supprimé. Validation attendue : YAML chargé localement puis matrice GitHub Actions Linux/macOS verte.

## 2026-10-04 — Windows : yq installé et vérifié (fiche quality/ci-windows-yq-install)

- Les branches Windows de `ai-context-check.yml` et `template-smoke-test.yml` téléchargent maintenant `yq_windows_amd64.exe` en `YQ_VERSION` (v4.44.3) et vérifient son empreinte SHA-256 épinglée avant de l'ajouter au `PATH` et à `GITHUB_PATH` ; Linux et macOS inchangés, Windows reste `continue-on-error`.
- Divergence intentionnelle avec la CI générée : `template/.github/workflows/ai-context-check.yml.jinja` suppose toujours `yq` préinstallé sur Windows. Elle est nommée dans les `Décisions` de `quality/ci-windows-yq-install` (invariant « aucune divergence non intentionnelle » de cette fiche) ; l'alignement du template reste à cadrer séparément.

## 2026-10-05 — couverture incidente (`quality/gate-rapide`)

`ai-context-check.yml` : la suite unitaire passe par `tests/run-unit-tests.sh` (parallèle, rouge si un test échoue). `template-smoke-test.yml` : nouvelle étape « tests unitaires (suite complète, avec copier) » avant le smoke, qui ne rejoue plus les tests unitaires ; la couverture Copier des tests unitaires en CI passe de 42 à tous les tests.

## 2026-11-22 — hygiène du texte publié : caractères invisibles et chemins personnels

- Besoin : le dépôt est public. La CI doit échouer sur un caractère invisible ou trompeur (largeur nulle, direction, espace insécable inattendue ; `.jinja` compris ; emoji autorisés) et sur un chemin `/Users/<nom>/` ou `/home/<nom>/` dans un fichier suivi.
- Recherche de réutilisation (`.ai/rules/utility-reuse.md`) : aucune fiche par `features-search.sh` ; seul contrôle proche, la section 5 de `tests/unit/test-debate-config.sh` (onze fichiers fixes, `/Users/` seulement). Choix : créer `.ai/scripts/check-text-hygiene.sh`, source-only, raisons dans les Décisions de la fiche.
- Mesure avant correction : 3 défauts sur 921 fichiers suivis, 0 chemin personnel (les mentions existantes sont des repères `/Users/...` ou la racine seule). Corrigés : `docs/archive/AUDIT.md` (deux U+202E en clair remplacés par leur notation), `tests/bench/run-bench.sh:471` (U+202F écrit en `\342\200\257` ; `run-bench.sh --self-check` garde « parseur tokens » vert).
- Branchements : étape CI avant les tests unitaires, déclencheurs élargis ; suite locale via le test unitaire, qui rejoue le contrôle sur le dépôt réel ; trois listes source-only de `dogfood-runtime-lib.sh` (`check-dogfood-drift.sh` vert).
- Relecture Codex (`go avec réserves`), deux réserves traitées : `.gitignore` et `LICENSE` ajoutés aux déclencheurs, et le test vérifie désormais que chaque racine suivie en a un (retirer `LICENSE` fait échouer le cas) ; un fichier suivi illisible fait sortir le contrôle en 2 au lieu d'un succès. Les filtres de chemins sont gardés plutôt que supprimés : `tests/unit/test-review-evidence-ci.sh:27` en fait un contrat.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-check-text-hygiene.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-27 — premiers contrôles GitHub joués depuis octobre

- Contrôles relancés sur `4faa1158` (v3.0.2) une fois la facturation rétablie. Aucun échec ne vient des corrections de la 3.0.2.
- **shellcheck** : 13 scripts de `tests/bench/modification/` n'annonçaient pas leur langage (SC2148) et arrêtaient le contrôle
  avant les tests. HANDOFF vers `product/agent-efficacy-benchmark`.
- **Windows** : `rsync` manque dans Git Bash. Les deux workflows prennent celui de MSYS2, déjà présent sur la machine. Aucun test
  n'est sauté. Vérifiable seulement sur GitHub.
- Échecs des projets de départ : HANDOFF vers `core/starter-engine`.

## 2026-12-27 — premiers résultats GitHub de la PR 107

- **yq 4.44.3 trop ancien** pour l'option que lisent les projets de départ (`--yaml-fix-merge-anchor-to-spec`) : `test-starter-engine.sh`
  échouait sous Linux. Les deux workflows installent la 4.54.3, la version de l'image Docker de `template/starter.mk`, empreintes lues dans
  le fichier `checksums` de sa publication. Le workflow livré aux projets garde la 4.44.3 : il ne lance pas ces tests.
- **Limite de 30 minutes par test atteinte** sous Linux par `test-starter-api-contract` et `test-starter-dotnet-api`, encore en progression :
  90 minutes dans `template-smoke-test`, là seulement. Aucun test n'est sauté.
- HANDOFF : `core/starter-engine` pour le Mac sans Go ni Docker.

## 2026-12-27 — contrôles GitHub allégés

- (porteur `quality/gate-rapide`, § Lot 4) `push` limité à la branche principale, annulation par demande de fusion, contrôles courts avant les tests, chacun
  joué même si le précédent est rouge. shellcheck n'est plus rejoué par `template-smoke-test`. Workflow livré aux projets inchangé.
- Windows : `template-smoke-test` y joue pour la première fois `tests/smoke-test.sh`, jamais atteint avant car les tests longs, rouges, le
  précédaient. Il s'arrête après `aic.sh init OK` sans message : cause non établie. Il nomme maintenant la ligne et la commande en échec.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- `template-smoke-test` se lance à la main sur un seul système (`os`) et sur quelques tests (`tests`) ; sans choix, le contrôle complet est inchangé.

## 2026-12-27 — Durée des tests sous Windows

- `ai-context-check.yml` accorde 90 minutes à chaque test, comme `template-smoke-test.yml` : sur une machine Windows lente, `test-delivery-barrier-push`, `test-dev-report` et `test-rule-declaration` étaient arrêtés à 30 minutes ; ils réussissent en 19 à 24 minutes dans les autres passages.
