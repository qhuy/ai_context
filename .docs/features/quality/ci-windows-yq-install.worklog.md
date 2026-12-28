# Worklog — quality/ci-windows-yq-install

## 2026-10-04 — création
- Fiche témoin du dogfood aic-dev (v1.8.0) : besoin réel constaté sur les CI des PR #4 et #5.

## 2026-10-04 — aic-dev : démarrage et plan
- Run aic-dev (premier run réel, dogfood v1.8.0). Base figée `BASE_SHA=dcad61bfad62e0c0df3f3d407404abb8a595060b` (origin/main), branche `aic/quality-ci-windows-yq-install`, worktree `../ai_context.worktrees/aic-quality-ci-windows-yq-install`.
- Préconditions : fiche `--strict` verte (doc.level brief), présente dans origin/main, cockpit `ai-debate-contract 1`, grille v1 présente, sonde verte (claude ok, codex ok avec `-m gpt-6-astra`), branche inexistante.
- Plan (scope primaire `quality`, une seule surface : CI GitHub Actions, aucun contrat traversant, aucun HANDOFF) :
  1. `.github/workflows/ai-context-check.yml` puis `.github/workflows/template-smoke-test.yml`, branche Windows de l'étape d'installation uniquement : télécharger `yq_windows_amd64.exe` en `YQ_VERSION`, vérifier l'empreinte SHA-256 épinglée par `sha256sum -c`, ajouter son dossier au `PATH` de l'étape et à `GITHUB_PATH` pour les étapes suivantes ; branches Linux/macOS inchangées. Check : YAML valide (`yq` local), diff limité à la branche `else`.
  2. Empreinte : colonne SHA-256 du fichier `checksums` officiel de la release v4.44.3 (rang donné par `checksums_hashes_order`), recoupée par téléchargement de l'asset ; contrôle de la méthode : les empreintes Linux et macOS déjà épinglées sortent identiques de la même colonne.
  3. Fiche : `Décisions` (emplacement de l'exécutable, empreinte), `progress` en `review`.
  4. Gate : `check-feature-docs --strict`, `check-feature-freshness --worktree --strict`, `check-features --no-write`, `shellcheck` inchangé (aucun script touché), suite `tests/unit`, `check-baseline-regression`.
- Réutilisation : pas de mécanique générique créée ; la logique d'installation reste dupliquée dans les deux workflows, comme pour Linux et macOS (factorisation hors périmètre).
- Risques : Hypothèse — `jq` reste préinstallé sur `windows-latest` (la fiche ne vise que `yq`) ; la validation réelle n'a lieu que sur le runner de la PR. Risque accepté : un autre échec Windows révélé une fois `yq` présent est hors périmètre (nommé dans la PR).

## 2026-10-04 — aic-dev : arrêt (cas D)
- Gate phases 1 à 3 verte ; `BASELINE: ok reason=suite-verte` sur le delta final ; `.docs/features/quality/index.md` régénéré (statut `draft` → `active`). Divergence avec la CI générée (`template/.github/workflows/ai-context-check.yml.jinja`) déclarée dans `Décisions` (invariant de `quality/ci-guard`).
- Empreinte relue : `sha256:487c455b16ef26f3eff97d0570ae121c45721c10ba5ccbb9c49300815b42bba1` ; diff de 9 534 octets ; aucun motif de secret (diff, question et contexte).
- Débat : discussion ai-debate `0030`, arbitrage auto, grille v1. Tour 1 `claude` (producteur) : go avec réserves. Tour 2 `codex` : quatre dépassements du délai par tour de 120 s (défaut du cockpit). Issue `outcome=agent_unavailable` (`stop_reason=agent_unavailable:codex:transient:timeout`).
- Étape arrêtée : 6 (lecture de l'issue). Base `BASE_SHA=dcad61bfad62e0c0df3f3d407404abb8a595060b`. Rien n'est commité ni poussé ; travail indexé dans le worktree.
- Question : autoriser la relance du débat 0030 avec `--timeout-seconds 900` ? Dossier : `ci-windows-yq-install/decision-requise.md`.

## 2026-10-04 — aic-dev : reprise
- Réponse à la question du cas D (donnée par le lead au titre du mandat d'autopilote du mainteneur) : oui, relancer avec `--timeout-seconds 900` sur toute commande `run` (écart assumé à `dev.md`, qui ne prévoit pas ce réglage).
- Contrôle de base figée : `HEAD` = `BASE_SHA` = `dcad61bfad62e0c0df3f3d407404abb8a595060b`, aucun commit sur la branche.
- `decision-requise.md` supprimé, `progress.blockers` vidé ; `resume_hint` remis à sa valeur d'avant l'arrêt (la fiche doit être à jour avant l'empreinte, étape 3 de `dev.md` ; la reprise ne le dit pas).
- Empreinte recalculée après restage : `sha256:487c455b16ef26f3eff97d0570ae121c45721c10ba5ccbb9c49300815b42bba1`, identique au fichier d'état ; cause `agent_unavailable` : sonde verte (claude 6,9 s, codex 8,0 s), relance du même run 0030 avec `--next codex` (la discussion attend codex ; `--next claude` est refusé par le cockpit), `--max-turns 9` (un tour déjà joué sur le budget de 10), `--timeout-seconds 900`.

## 2026-10-04 — aic-dev : arrêt (cas D) n° 2
- Débat 0030, tours 2 à 5 (codex 285 s et 260 s, claude 87 s et 58 s). Tour 2 codex : no-go provisoire, A6.2 non prouvé (`check-baseline-regression.sh` ne lance la base que si la branche est rouge, la grille v1 exige base et branche) et R1 à préciser (prouver `yq` dans une étape suivante). Tour 3 claude : objections acceptées. Tour 4 codex : revue des régressions hors cadrage, aucun lecteur en régression. Tour 5 claude : renvoi à l'humain.
- Issue `outcome=human_required`, `scores` vides. Étape arrêtée : 6. Base `BASE_SHA=dcad61bfad62e0c0df3f3d407404abb8a595060b`. Rien n'est commité ni poussé.
- Preuve A6.2 produite après l'arrêt, commande `quality.full_test_cmd` (`for t in tests/unit/*.sh; do bash "$t" >/dev/null 2>&1 || exit 1; done`) :
  - base, checkout détaché de `dcad61bfad62e0c0df3f3d407404abb8a595060b` (worktree temporaire, supprimé) : code 0, 2026-10-04 14:53:59 → 14:59:26 ;
  - branche, worktree du run, index d'empreinte `sha256:487c455b16ef26f3eff97d0570ae121c45721c10ba5ccbb9c49300815b42bba1` : code 0, 2026-10-04 14:53:59 → 14:59:30.
- R1 précisée par le débat (preuve runtime sur la PR, job `windows-latest` de chaque workflow) : installation `yq.exe: OK` puis version `v4.44.3` ; dans une étape suivante, lignes `✓` de `test-surface-manifest` et aucune ligne `SKIP (yq absent)`.
- Question : reprendre par une nouvelle discussion (procédure de reprise) avec cette preuve ? Dossier : `ci-windows-yq-install/decision-requise.md`.

## 2026-10-04 — aic-dev : reprise n° 2
- Réponse à la question du cas D n° 2 (lead, mandat d'autopilote du mainteneur) : option 1, nouvelle discussion ; contexte enrichi des deux exécutions de la suite complète (preuve A6.2 produite par l'orchestrateur) et de la sortie brute des contrôles de gate (A3 rejouée par l'orchestrateur) ; `--timeout-seconds 900` sur `run`.
- `HEAD` = `BASE_SHA` ; `decision-requise.md` supprimé ; `progress.blockers` vidé ; `resume_hint` remis à sa valeur d'avant l'arrêt. Reprise à l'étape 4 (gate, taille, secrets), discussion 0030 citée.

## 2026-10-04 — aic-dev : PR ouverte
- Étape 7. Discussion ai-debate `0031` (reprise de `0030`), `outcome=consensus_auto`, grille v1, A1 à A6 et C16 à C20 `ok` ; verdict « go avec réserves » (R1 : preuve runtime Windows avant merge ; R2 : template `.jinja` à cadrer séparément ; R3 : empreinte non recalculée par un relecteur).
- Empreinte inchangée après le débat : `sha256:487c455b16ef26f3eff97d0570ae121c45721c10ba5ccbb9c49300815b42bba1`.
- Preuve : `ci-windows-yq-install/review/2026-10-04-487c455b.md` (`REVIEW_EVIDENCE: ok`).

## 2026-10-05 — couverture incidente (`quality/gate-rapide`)

Workflows touchés hors de l'installation de `yq` : étape de suite unitaire (lanceur parallèle) et nouvelle étape de suite avant le smoke. Le lanceur utilise `xargs -P` (GNU findutils de Git for Windows) ; nombre de cœurs lu par `getconf`, `nproc` ou `NUMBER_OF_PROCESSORS`.

## 2026-12-27 — surface traversée par `quality/ci-guard`

- L'étape d'installation Windows fournit aussi `rsync`, pris dans MSYS2. L'installation de yq ne change pas.

## 2026-12-27 — yq 4.54.3

- Version et empreinte Windows mises à jour avec celles de Linux et macOS. Raison : journal de `quality/ci-guard`, même date.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- lancement à la main limité à Windows (`os=windows-latest`) ; installation de `yq` inchangée.
