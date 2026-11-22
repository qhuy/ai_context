---
id: ci-guard
scope: quality
title: Workflow GitHub Actions (check-shims + check-features)
status: done
depends_on:
  - quality/smoke-test
  - quality/cycle-detection
touches:
  - .github/workflows/ai-context-check.yml
  - .github/workflows/template-smoke-test.yml
  - template/.github/workflows/ai-context-check.yml.jinja
  - .ai/scripts/check-text-hygiene.sh
  - tests/unit/test-check-text-hygiene.sh
progress:
  phase: done
  step: "CI guard livré : shellcheck scripts/hooks/tests, YAML source et dogfood validés"
  blockers: []
  resume_hint: "aucune action immédiate ; surveiller seulement les évolutions futures de workflows ou de matrix"
  updated: 2026-11-22
type: feature
keywords:
  - rattraper les contournements locaux des hooks
  - CHANGELOG et PROJECT_STATE désynchronisés
  - yq épinglé et vérifié par sha256
  - smoke-test complet absent chez le consommateur
  - dette documentaire signalée sans bloquer les projets legacy
  - régression Windows tolérée sans bloquer
  - étape de parité skills bloquante entre Claude et Codex
  - caractères invisibles ou trompeurs dans le dépôt public
  - chemin personnel publié par erreur
---

# CI guard

## Résumé

Deux workflows GitHub Actions rejouent en CI les validations critiques du framework (shims, mesh, tests de contrat, smoke du template) pour rattraper les contournements locaux des git hooks. C'est le filet d'enforcement quand `core.hooksPath` est désactivé ou `git commit --no-verify` utilisé.

## Objectif

Rejouer en CI les validations critiques pour rattraper les contournements locaux (`git commit --no-verify`, hooks désactivés).

## Périmètre

### Inclus

- Les trois workflows : `ai-context-check.yml` (source), `template-smoke-test.yml` (rendu Copier complet, source-only) et `template/.github/workflows/ai-context-check.yml.jinja` (CI livrée aux projets générés).
- Matrice `ubuntu-latest` + `macos-latest`, installation jq/yq/shellcheck (+ copier pour le smoke).
- Lint `shellcheck -S error` sur les scripts runtime, les hooks Git exécutables
  et les tests shell.
- Enchaînement des checks read-only et des tests unitaires de contrat.
- Hygiène du texte publié (source-only) : `check-text-hygiene.sh` fait échouer la CI source et la suite locale (`tests/run-unit-tests.sh`) sur un caractère invisible ou trompeur, ou un chemin personnel, dans un fichier suivi.

### Hors périmètre

- La logique des checks eux-mêmes (portée par leurs features : `doctor`, `smoke-test`, `read-only-checks-contract`…).
- L'enforcement local (couvert par `workflow/git-hooks`).
- Le support Windows (best-effort, `continue-on-error`).

## Invariants

- Un check en échec bloque le merge si la protection de branche est active côté repo cible.
- Le smoke-test complet ne s'exécute que dans le repo template, jamais chez les consommateurs.
- `yq` reste épinglé (`v4.44.3`) et vérifié par sha256 ; aucune divergence non intentionnelle entre la CI source et la CI générée (`.jinja`).
- Les workflows restent rapides et sans secret (lint/doc/tests déterministes).

## Comportement attendu

- Trigger : `push` + `pull_request`.
- Workflow généré : matrix `ubuntu-latest` + `macos-latest`, install jq/yq/shellcheck → shellcheck scripts/hooks/tests → `check-shims.sh` → `check-features.sh --no-write`.
- Le workflow source du repo lance aussi les tests unitaires des contrats critiques d'index et de read-only.
- `check-feature-docs.sh` est exécuté en mode warning par défaut pour détecter les fiches faibles sans bloquer les projets legacy.
- Workflow template repo : install jq/yq/copier → `tests/smoke-test.sh`.
- Opt-in via `enable_ci_guard: true` (default) du copier.yml.
- Workflow source : `check-text-hygiene.sh` passe avant les tests unitaires. Il lit tous les fichiers suivis par git (`.jinja` compris ; binaires, liens symboliques et fichiers supprimés ignorés) et sort en 1 avec une ligne `fichier:ligne: ...` par défaut, en 2 si un fichier suivi est illisible (jamais de succès sur un contrôle incomplet). Sont visés : espaces de largeur nulle (U+200B, U+200C, U+2060 à U+2064, U+FEFF, U+180E, trait d'union conditionnel U+00AD), marques de direction (U+061C, U+200E, U+200F, U+202A à U+202E, U+2066 à U+2069), espaces insécables ou de largeur inhabituelle (U+00A0, U+2000 à U+200A, U+202F, U+205F, U+3000), séparateurs U+2028 et U+2029, et les chemins `/Users/<nom>/` ou `/home/<nom>/` dont le nom commence par une lettre ou un chiffre. Les déclencheurs du workflow couvrent désormais toutes les racines suivies (`template/**`, `docs/**`, `.docs/**`, `.claude/**`, `.agents/**`, `.codex/**`, `.githooks/**`, `examples/**`, `.github/**`, fichiers `*.md` de la racine, `.gitignore`, `LICENSE`) ; le test unitaire vérifie que chaque racine suivie a son déclencheur, si bien qu'une nouvelle racine oubliée fait échouer la suite.

## Contrats

- Échec bloque le merge si protection de branche activée côté repo cible.
- Le smoke-test complet tourne dans le repo template uniquement, pas dans les projets scaffoldés.

## Décisions

- La CI est un **filet au-dessus** des git hooks (contournables via `--no-verify` ou `core.hooksPath` désactivé), pas un remplacement.
- Le workflow généré reste **minimal** (pas de Python, pas de cache, matrice réduite) ; le smoke lourd dépendant de Copier reste **source-only**.
- `check-feature-docs.sh` tourne en **`--warn`** : signale la dette doc sans bloquer les projets legacy.
- Windows est **best-effort** (`continue-on-error`) : une régression Windows n'empêche pas le merge.
- 2026-11-22 — `check-text-hygiene.sh` est **créé**, **source-only** et non mirroré dans le gabarit. Recherche de réutilisation : `features-search.sh` (« invisible unicode chemin personnel », « confidentialité chemins publiés », « caractères ci contrôle ») sans résultat ; `rg` ciblé sur `.ai/scripts`, `tests` et `template/.ai/scripts` : seul candidat, la section 5 de `tests/unit/test-debate-config.sh`, limitée à onze fichiers fixes du gabarit, au seul `/Users/` et sans caractère invisible ; trop étroite pour être étendue, laissée en place (désormais redondante). Racine canonique : `.ai/scripts` (environnement `aic-shell` de `.ai/project/utility-roots.json`). Le script n'est pas une capacité réutilisable par d'autres scripts : pas de fiche `type: contract`. Il n'est pas livré aux consommateurs : le dépôt source est public, alors qu'un projet consommateur privé peut légitimement citer ses chemins ; il est déclaré dans les trois listes source-only de `dogfood-runtime-lib.sh`.
- 2026-11-22 — Le liant de largeur nulle U+200D n'est **pas** visé : il assemble les emoji composés, qui restent autorisés. Aucune règle sur les emoji ni sur les sélecteurs de variante.
- 2026-11-22 — Détection par perl sur les octets UTF-8, sans décodage (compatible bash 3.2, pas de dépendance au paramétrage régional, un fichier mal encodé ne masque rien). Binaire reconnu par la règle de git (octet nul dans les 8000 premiers octets) : le test `-B` de perl prend pour du texte tout contenu UTF-8 valide.
- 2026-11-22 — Liste d'exceptions explicite (`%allowed_paths` dans le script), vide : le dépôt ne contient aucun exemple volontaire de chemin personnel. Les repères `<nom>`, `{user}`, `$USER` et `...` ne sont pas des noms et ne déclenchent rien.

## Validation

- `copier copy` rend la CI générée sans erreur Jinja (couvert par le smoke-test).
- Les checks enchaînés passent en local : `shellcheck -S error` sur scripts/hooks/tests, `check-shims.sh`, `check-features.sh --no-write`, tests unitaires `tests/unit/*.sh`.
- `check-dogfood-drift.sh` ignore `.github/workflows/**` (source-only) → l'évolution de la CI source ne déclenche pas de faux drift.
- YAML valide pour les trois workflows.
- `tests/unit/test-check-text-hygiene.sh` : neuf défauts signalés à leur fichier et leur ligne (dont un `.jinja` et un `/home/<nom>/`) ; emoji composés, texte français, repères neutres, binaire et fichier non suivi tolérés ; sortie 2 hors dépôt git et sur un fichier suivi illisible ; chaque racine suivie déclenche la CI ; dépôt réel propre.
- Clôture 2026-07-03 : shellcheck A6 PASS sur 90 fichiers collectés, YAML source OK, `check-dogfood-drift.sh` PASS, `check-feature-docs.sh --strict quality/ci-guard` PASS, `check-feature-freshness.sh --worktree --strict` OK.

## Cross-refs

Filet de sécurité au-dessus de `git-hooks` (qui peuvent être contournés localement).

## Historique / décisions

- Workflow généré volontairement minimal : pas d'install de Python, pas de cache, pas de matrix. Vise < 30s d'exécution.
- 2026-04-24 : ajout de `.github/workflows/template-smoke-test.yml` pour valider le rendu Copier complet du template dans le repo source.
- 2026-04-27 : durcissement CI : `yq` pin en `v4.44.3` + étape `shellcheck .ai/scripts/*.sh` dans les workflows check et smoke.
- 2026-04-27 : extension matrix du workflow check sur `ubuntu-latest` et `macos-latest` (install cross-platform jq/yq/shellcheck).
- 2026-04-27 : `shellcheck` exécuté en mode `-S error` pour bloquer uniquement les erreurs critiques et éviter les faux négatifs CI sur warnings non bloquants.
- 2026-04-27 : correctif template workflow : expressions GitHub Actions `${{ ... }}` échappées avec `{% raw %}` dans `template/.github/workflows/ai-context-check.yml.jinja` pour éviter `jinja2.exceptions.UndefinedError: 'matrix' is undefined` pendant `copier copy`.
- 2026-07-24 (pilotage P18a) : nouveau step `check-release-coherence` (vérifie CHANGELOG.md↔PROJECT_STATE.md et complétude `docs/variables.md` vs `copier.yml`) + nouveaux path triggers `CHANGELOG.md`/`PROJECT_STATE.md`/`copier.yml`/`docs/variables.md` — sans eux, un diff qui ne touche QUE ces fichiers ne déclenchait même pas la CI, ce qui a permis à la dette DOC-E de récidiver deux fois (audits 07-03 et 07-07). **Source-only** : `check-release-coherence.sh` compare des fichiers qui n'existent pas côté consommateur (CHANGELOG/PROJECT_STATE/copier.yml ne sont jamais rendus) ; ni le script ni ce step ne sont mirrorés dans `template/.github/workflows/ai-context-check.yml.jinja`, cohérent avec le fait que ce workflow entier est déjà exempté de la comparaison de drift (`check-dogfood-drift.sh`, liste « source-only ignored »). Vise toujours < 30s d'exécution côté template consommateur, non affecté par cet ajout.
- 2026-07-24 (pilotage P7) : nouveau step `check-runtime-template-mirror` (advisory, `--base/--head` sur PR) — signale un déséquilibre `.ai/scripts/*.sh`/`.ai/workflows/*.md` sans son miroir `template/*.jinja`. Également source-only et non mirroré, même raisonnement que `check-release-coherence` (le concept runtime↔template n'existe pas côté consommateur).
- 2026-07-24 (pilotage P8) : nouveau step `check-skills-parity` (bloquant, contrairement aux deux précédents) — **mirroré dans `template/.github/workflows/ai-context-check.yml.jinja`** : contrairement à `check-release-coherence`/`check-runtime-template-mirror`, la parité `.claude/skills`↔`.agents/skills` concerne aussi tout projet consommateur avec `agents: [claude, codex]`, pas seulement ce repo.
- 2026-11-22 : nouvelle étape `check-text-hygiene` (bloquante, source-only) et déclencheurs élargis à toutes les racines suivies. Mesure initiale : trois défauts sur 921 fichiers suivis, tous corrigés dans le même lot (deux forçages de direction U+202E en clair dans `docs/archive/AUDIT.md`, une espace fine insécable U+202F voulue dans le banc `tests/bench/run-bench.sh`, désormais écrite en échappes octales) ; aucun chemin personnel.
- 2026-04-27 : correctif template scripts : toutes les expansions Bash `${#...}` dans les fichiers `template/.ai/scripts/*.jinja` sont protégées par `{% raw %}` pour éviter `jinja2.exceptions.TemplateSyntaxError: Missing end of comment tag` au `copier copy`.
- 2026-04-28 : `template-smoke-test.yml` étendu en matrix `ubuntu-latest` + `macos-latest` (au lieu d'Ubuntu seul). Install cross-platform de copier avec gestion du `--break-system-packages` sur macOS (PEP 668), shellcheck + jq cross-platform, yq pin v4.44.3, déclencheurs étendus à `.ai/scripts/**` et `.ai/schema/**` pour rattraper les changements dogfoodés. Ajout `workflow_dispatch` pour permettre un relancement manuel. Cible : prévenir les régressions Copier/Jinja avant tag de release.
- 2026-05-04 : ajout de `check-feature-docs.sh` au workflow généré et dogfoodé en mode non strict. Objectif : signaler la dette documentaire "bible feature" sans casser les projets existants.
- 2026-05-03 : freshness documentaire rafraîchie après dogfood ; aucun changement de contrat CI.
- 2026-05-14 : le workflow check utilise `check-features.sh --no-write` pour valider le mesh sans régénérer `.ai/.feature-index.json` dans le workspace CI. Le workflow source lance en plus les tests unitaires `index contract`, `read-only checks` et `product reports read-only`.
- 2026-07-03 : A6 du frame de remédiation livré. Le shellcheck CI ne se limite
  plus à `.ai/scripts/*.sh` : il couvre aussi les hooks Git exécutables et tous
  les scripts `tests/**/*.sh`, via `find` portable Linux/macOS plutôt que
  `globstar`.
- 2026-07-03 : DONE documentaire après revalidation locale : shellcheck A6 (90 fichiers), YAML source, dogfood drift et docs stricts PASS.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.github/workflows/template-smoke-test.yml` et les filtres de `ai-context-check.yml` (dépôt et modèle) surveillent désormais `.github/workflows/review-evidence.yml`, pour qu'une modification de ce workflow lance ses tests ; contrat de cette fiche inchangé.
