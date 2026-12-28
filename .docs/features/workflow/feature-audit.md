---
id: feature-audit
scope: workflow
title: Procédure feature-audit — rétro-doc & re-sync des fiches feature
status: done
depends_on:
  - core/feature-mesh
  - core/feature-index-cache
  - workflow/claude-skills
touches:
  - .ai/workflows/feature-audit.md
  - template/.ai/workflows/feature-audit.md.jinja
  - template/.ai/scripts/audit-features.sh.jinja
  - .ai/scripts/audit-features.sh
touches_shared:
  - tests/smoke-test.sh
  - tests/unit/test-audit-features-open-status.sh
progress:
  phase: done
  step: "procédure feature-audit prête et routée depuis aic-review en lecture seule"
  blockers: []
  resume_hint: "aucune action immédiate ; rouvrir seulement si le mode refresh scripté ou le contrat rétro-doc/resync change"
  updated: 2026-07-03
type: feature
keywords:
  - code orphelin sans fiche
  - dérive touches depends_on
  - mode discover scope
  - mode refresh id
  - dry-run avant écriture
  - fichiers non trackés
  - dette documentaire accumulée
  - script audit-features.sh
---

# Procédure feature-audit

## Résumé

Procédure de maintenance du mesh qui détecte les écarts entre le code et les fiches feature — code orphelin sans fiche, frontmatter dérivé du réel — et propose des patchs validés un par un. Comble les deux cas du cycle de vie feature jusqu'ici non outillés : rétro-documentation et re-synchronisation forcée.

## Objectif

Combler le trou entre la création a priori d'une fiche et l'édition consciente de son frontmatter : couvrir deux cas jusqu'ici non outillés du cycle de vie feature.

1. **Rétro-documentation** — du code existe dans un scope sans fiche feature correspondante (legacy, contribution externe, dette accumulée avant l'adoption du mesh).
2. **Re-synchronisation forcée** — une fiche feature existe mais son frontmatter (`touches`, `depends_on`, `status`, `progress`) a dérivé de la réalité du code (renommages, refacto, status non mis à jour).

Ces deux cas sont détectables mais jamais automatisés sans contrôle humain : ce skill outille la détection et propose des patchs, l'utilisateur décide fiche par fiche.

## Comportement attendu

Deux modes explicites (argument obligatoire, pas d'auto-détection) :

### Mode `discover <scope>`

- Collecte les chemins modifiés récemment (git log, window configurable) et la liste des `touches:` de toutes les fiches ouvertes du scope : statuts `draft`, `planned` et `active` ; les statuts `done`, `deprecated` et `archived` ne couvrent aucun fichier.
- Calcule les fichiers orphelins (modifiés mais ne matchent aucun `touches:`).
- Pour chaque orphelin (ou groupe cohérent d'orphelins) : propose `id` candidat + `title` inféré du git log + dossier parent.
- Dry-run par défaut : affiche un tableau `fichier(s) → feature suggérée`.
- Avec `--apply` : demande confirmation ligne par ligne, puis applique `.ai/workflows/feature-new.md` pour chaque ligne validée.

### Mode `refresh <scope>/<id>`

- Charge la fiche feature et son worklog.
- Recompare :
  - `touches:` déclarés vs fichiers réellement modifiés via git log sur la fiche
  - `depends_on:` vs features mentionnées dans le worklog
  - `progress.updated` vs date du dernier commit touchant la fiche
  - `status` vs signaux (worklog clôturé ? tests passants ?)
- Dry-run par défaut : affiche un diff frontmatter proposé.
- Avec `--apply` : demande confirmation globale, puis applique `.ai/workflows/feature-update.md` pour écrire les changements.

## Périmètre

### Inclus

- Les deux modes explicites `discover <scope>` (orphelins → fiche suggérée) et `refresh <scope>/<id>` (diff frontmatter proposé).
- Le script agent-agnostique `audit-features.sh` (MVP `discover` only) + la procédure `.ai/workflows/feature-audit.md`, appelée via `/aic-review` ou en langage naturel.
- Le calcul des orphelins sur fichiers trackés ET non trackés (`git ls-files --cached --others --exclude-standard`), avec fallback `find` hors repo git.

### Hors périmètre

- L'écriture directe du frontmatter ou la création de fiche : déléguées à `.ai/workflows/feature-new.md` et `.ai/workflows/feature-update.md`.
- Le format et les règles de validation du frontmatter (portés par `core/feature-mesh`).
- L'auto-détection du mode : l'argument (`discover`/`refresh`) est toujours obligatoire.
- Le mode `refresh` côté script `audit-features.sh` (MVP `discover` only ; l'UX riche reste dans la procédure).

## Invariants

- Dry-run par défaut : aucune écriture sans `--apply` explicite.
- Jamais de batch silencieux : `--apply` confirme fiche par fiche en `discover`, ou globalement en `refresh`.
- L'audit ne modifie jamais une fiche directement ; il passe par les procédures internes pour préserver worklog et bump de `progress`.
- La validation finale (`build-feature-index.sh --write` + `check-features.sh`) tourne avant de rendre la main.
- Le script reste compatible Bash 3.2 et fidèle aux chemins comportant des espaces.

## Décisions

- Une **procédure unique à deux modes** plutôt que deux procédures séparées, pour garder la maintenance du mesh lisible.
- **Dry-run par défaut** assumé : éviter de polluer le mesh avec des fiches auto-générées sans contrôle humain.
- **Délégation** aux workflows `feature-new`/`feature-update` plutôt que d'écrire en propre : un seul chemin garantit les invariants du mesh.
- **Logique non exposée comme skill Claude** : déplacée sous `.ai/workflows/feature-audit.md`, déclenchée par `/aic-review` ou par Codex, pour ne pas multiplier les skills procéduraux.
- `tests/smoke-test.sh` en **`touches_shared`** : signale le lien de review sans bloquer la fraîcheur documentaire à chaque ajout de smoke global.

## Contrats

- **Procédure interne / maintenance mesh** — anciennement exposée directement ; l'UX recommandée passe désormais par `/aic-review` ou une demande naturelle de rétro-doc.
- **Dry-run par défaut** — aucune écriture sans `--apply` explicite.
- **Jamais de batch silencieux** — `--apply` demande toujours confirmation fiche par fiche en `discover`, ou une confirmation globale en `refresh`.
- **Délègue aux procédures internes** — n'écrit pas directement. Passe par `.ai/workflows/feature-new.md` (discover) ou `.ai/workflows/feature-update.md` (refresh) pour préserver les invariants (worklog, progress bump).
- **Validation finale** — appelle `build-feature-index.sh --write` + `check-features.sh` avant de rendre la main.

## Validation

- `tests/smoke-test.sh` couvre `discover` : assertion `--help` (annonce `MVP discover only`) + détection des orphelins `src/orphan.ts` et `src/with space/file.ts` dans la sortie (cas [12/28]).
- `tests/unit/test-audit-features-open-status.sh` vérifie que `draft`, `planned` et `active` couvrent un fichier, que `done`, `deprecated` et `archived` le laissent orphelin, que le miroir template reste identique au script runtime hors balises `{% raw %}`, et que l'absence d'orphelin se conclut sans erreur sous bash 3.2.
- Deux tests unitaires de régression s'exécutent en tête du smoke partagé avant les scénarios Copier.
- Le dry-run par défaut est vérifié : aucune écriture sans `--apply`.
- Compatibilité Bash 3.2 et fidélité des chemins à espaces validées par le smoke (cas `src/with space/file.ts`).
- Fallback `find` hors repo git couvert par le scénario scaffold neuf.

Validation de reprise 2026-07-03 :

- `bash .ai/scripts/check-feature-docs.sh --strict workflow/feature-audit` PASS.
- `bash .ai/scripts/audit-features.sh --help` PASS.
- `rg "feature-audit|audit-features" ...` confirme la procédure runtime/template, mais aucun wrapper `aic-review` ne la référence explicitement.
- Conclusion : la procédure est prête ; l'intégration stricte dans `aic-review` relève du scope `core/aic-review-application-skill`.

Preuve de clôture 2026-07-03 :

- HANDOFF `core/aic-review-application-skill` traité par le commit `2967507`.
- Les wrappers `aic-review` runtime/template lisent désormais `.ai/workflows/feature-audit.md` en lecture seule pour router rétro-doc/orphelins/resync.
- `bash .ai/scripts/check-feature-docs.sh --strict workflow/feature-audit` PASS.
- `bash .ai/scripts/check-features.sh --no-write` PASS.
- `bash .ai/scripts/check-feature-freshness.sh --worktree --strict` PASS.

## Cross-refs

- **`core/feature-mesh`** : fournit le format frontmatter et les règles de validation que l'audit vérifie.
- **`core/feature-index-cache`** : source de vérité pour lister les features actives par scope sans re-parser à chaque run.
- **`workflow/claude-skills`** : catalogue global ; cette logique n'est plus exposée comme skill Claude.

## Historique / décisions

- **2026-04-24** — Création. Origine : lacune identifiée en conversation — aucun skill ne permettait de rattraper du code pré-mesh ou des fiches stale. Choix d'un skill unique à deux modes plutôt que deux skills séparés pour garder la famille `/aic-feature-*` lisible. Dry-run par défaut pour éviter la pollution du mesh par des fiches auto-générées sans contrôle.
- **2026-04-27** — Ajout du script agent-agnostique `audit-features.sh` (MVP `discover <scope>`), dry-run par défaut + `--apply` explicite. Objectif : rendre l'audit utilisable hors Claude skills.
- **2026-04-27** — Correctif discover : l'audit inclut maintenant aussi les fichiers non trackés (`git ls-files --cached --others --exclude-standard`) pour détecter `src/orphan.ts` dans le smoke-test ; retrait de `mapfile`/`declare -A` pour meilleure compatibilité Bash 3.2.
- **2026-04-27** — Correctif discover (smoke-test CI rouge) : fallback `find` quand `audit-features.sh` tourne hors repo git (cas scaffold neuf), et garde `${arr[@]+...}` pour tolérer `tracked`/`touches` vides sous `set -u` en Bash 3.2.
- **2026-04-28** — Robustesse aux paths-with-spaces : refactor des boucles `for f in ${arr[@]+"${arr[@]}"}` (sujettes à word-splitting selon les versions Bash) vers `if [[ ${#arr[@]} -gt 0 ]]; then for f in "${arr[@]}"; fi`. Préserve la sécurité `set -u` Bash 3.2 ET la fidélité des chemins avec espaces. Ajout du sous-mode `--help` (et `-h`) qui annonce explicitement le périmètre `MVP discover only` avec renvoi vers le skill `/aic-feature-audit` pour l'UX riche (refresh, --interactive). Smoke-test [12/28] enrichi : assertion `--help` + cas `src/with space/file.ts` orphelin doit apparaître dans la sortie discover.
- **2026-05-03** — Le smoke-test partagé exécute deux tests unitaires de régression avant les scénarios Copier. Aucun changement sur `audit-features.sh`, mais le fichier `tests/smoke-test.sh` est couvert par cette feature.
- **2026-05-03** — `tests/smoke-test.sh` passe en `touches_shared` pour signaler le lien de review sans bloquer la fraîcheur documentaire de cette feature à chaque ajout de smoke global.
- **2026-05-03** — Retrait du skill Claude `/aic-feature-audit` et déplacement de la logique sous `.ai/workflows/feature-audit.md`, appelée via `/aic-review` ou par Codex en langage naturel.
- **2026-07-03** — HANDOFF requis vers `core/aic-review-application-skill` : les wrappers `aic-review` ne référencent pas encore explicitement `.ai/workflows/feature-audit.md`.
- **2026-07-03** — DONE. HANDOFF core traité ; `aic-review` route désormais vers `feature-audit` sans écrire depuis la review.
- **2026-11-27** — (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 1) Mode `refresh` : repérer les règles métier recopiées et lancer `aic.sh knowledge check-links`, gestes renvoyés à `.ai/workflows/business-knowledge.md` (« Reprise des fiches existantes »).
- **2026-11-30** — (HANDOFF depuis `core/dogfood-runtime-sync`, accord utilisateur) Miroir `template/.ai/scripts/audit-features.sh.jinja` : `discover` compte une fiche `planned` comme ouverte dans la couverture du scope, à l'identique du script runtime ; test `tests/unit/test-audit-features-open-status.sh`. Même lot : sans aucun orphelin, `discover` échouait sous bash 3.2 (« unbound variable ») ; le regroupement des orphelins vient désormais après la sortie « Aucun orphelin détecté », cas couvert par le même test. La procédure `.ai/workflows/feature-audit.md` et son modèle énumèrent les mêmes statuts ouverts (constat de la revue adverse).
- **2026-12-19** — (règles contradictoires, sujet 6, `docs/audit/2026-12-19-inventaire-regles.md`) Le script `audit-features.sh` ne crée plus de fiche : son option `--apply`, qui écrivait sans demander, est refusée avec un renvoi vers `feature-new.md`. Le mode `--apply` de la procédure, qui confirme fiche par fiche, reste ; la procédure précise qu'il n'est pas une option du script. Aucun usage de l'option trouvé (ce dépôt, six projets équipés, sessions Claude Code du poste ; Codex non vérifié). Test : `test-audit-features-open-status.sh`.
- 2026-12-28 (traversée par `workflow/knowledge-business-rule-links`) : procédure raccourcie ; essai à blanc par défaut, confirmation par ligne ou globale et délégation de l'écriture inchangés.
