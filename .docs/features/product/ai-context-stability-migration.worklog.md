# Worklog — product/ai-context-stability-migration

## 2026-05-14 — création

- Feature créée via cadrage `aic-frame` officialisé.
- Scope : product.
- Intent initial : piloter la stabilisation et la migration de `ai_context` après audits exhaustifs et décisionnels.
- Frame durable : `.docs/frames/2026-05-14-ai-context-stability-migration.md`
- Première reprise recommandée : cadrer `quality/read-only-checks-contract` et `core/index-contract-v2` avec compatibilité downstream explicite.

## 2026-05-14 — suivi / P0 index + read-only

- `core/index-contract-v2` est en review : ordre stable, stdout non mutant, cache idempotent hors `generated_at`, index vide valide.
- `quality/read-only-checks-contract` est en review : diagnostics, rapports, quality gate et CI alignés sur `--no-write` ou index temporaire.
- `product/product-portfolio-loop` aligne les rapports product sur le contrat read-only.
- Migration downstream documentée dans `docs/upgrading.md`, `MIGRATION.md`, `CHANGELOG.md` et `README_AI_CONTEXT.md`.
- next : choisir la prochaine tranche entre alignement schema/checker/parser fallback et rationalisation des workflows/skills.

## 2026-05-14 — suivi / fallback feature mesh

- `core/feature-mesh-contract-alignment` est en review : le fallback sans `yq` conserve maintenant `product.portfolio.*`.
- Impact produit : les scores `product-portfolio` restent cohérents sur environnements minimalistes.
- CI source : test fallback ajouté au workflow check.
- next : poursuivre soit sur rationalisation workflow/skills, soit sur réorganisation des tests si l'objectif est de sécuriser la suite avant nouveaux changements.

## 2026-06-19 — rattachement migration overlay (registre de scopes)

- `docs/upgrading.md` : nouvelle section « Overlay projet : registre de scopes (`aic-onboard`) » documentant la migration deux-temps (copier update apporte le skill + contrat ; `aic-onboard` migre l'overlay project-owned).
- Garde-fous documentés : non bloquant, non destructif, idempotent (`overlay_contract_version`), durable vs volatile.
- Clôture le 3ᵉ maillon du chantier overlay : `core/project-overlay-scope-registry` (contrat) + `workflow/project-overlay-onboarding` (skill) + ce rattachement produit.

## 2026-06-26 — couverture incidente (CHANGELOG clôture session)
- `CHANGELOG.md` (entrées [Unreleased] des features de la session) couvert par le glob `touches:` de cette feature. Aucun changement de comportement propre. (CHANGELOG.md = candidat touches_shared, cf. quality/touches-breadth-guard.)

## 2026-07-03 — migration shims AGENTS.md
- `docs/upgrading.md` documente le passage aux shims agents moins dupliqués : `AGENTS.md` auto-suffisant, shims dérivés selon `agents` dans `.copier-answers.yml`, fallback anciens scaffolds, et conservation prudente de `CLAUDE.md`.
- `CHANGELOG.md` ajoute la note migration Unreleased correspondante.
- Rattachement produit : la page d'upgrade reste l'owner direct via cette initiative ; les features techniques concernées sont visibles en `touches_shared`.

## 2026-07-03 — migration kill criterion AGENTS.md natif
- `docs/upgrading.md` ajoute `check-agent-native-context.sh` au parcours post-update et documente le guard `--require-confirmed claude` avant toute optionnalité de `CLAUDE.md`.
- `CHANGELOG.md` ajoute la note Unreleased sur `.ai/native-context-support.tsv` comme matérialisation du kill criterion.
- Décision produit : statut prudent maintenu (`claude=pending`) tant que les issues Anthropic #34235/#6235 restent ouvertes.

## 2026-07-07 — couverture incidente (fix post-review, core/agents-md-shim-canonical)
- MIGRATION.md / docs/upgrading.md : sémantique `copier update` des shims élagués corrigée sur preuve empirique (copier update ne supprime jamais un chemin `_exclude`). Aucun changement du contrat propre de cette fiche. Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-08 — couverture audit strict
- Surface couverte touchée dans le delta d'audit strict : `docs/upgrading.md`.
- Rattachement documentaire pour le gate `check-feature-freshness --staged --strict`; aucun nouveau changement du contrat propre de cette fiche.
- Validation : gate ship relancée avant commit.

## 2026-07-16 — HANDOFF upgrade index Markdown
- `docs/upgrading.md` ajoute la migration opt-in `okf-indexes`, sa fenêtre warn-only et la vérification stricte explicite.
- Le scénario Copier v0.11 → HEAD prouve la non-mutation, l'idempotence et le rollback.

## 2026-07-24 — couverture incidente (v1.0, retrait gemini)
- `docs/upgrading.md` : mentions `GEMINI.md` retirées des sections shims (le fichier n'est plus rendu ; le registre natif n'a pas de ligne `gemini`). Aucun changement du contrat de migration/stabilité.

## 2026-07-24 — v1.0 / B6 : chemin d'upgrade TFVC documenté
- `docs/upgrading.md` : nouvelle section « Mettre à jour un workspace TFVC (sans `.git`) ». Comble un trou réel du parcours de migration — `copier update` refuse un workspace non-git (vérifié), et aucun chemin alternatif n'était documenté pour le provider principal de l'organisation utilisatrice.
- Chemin documenté prouvé end-to-end (copie Git jetable hors workspace → update → `tf checkout` → application) : `_commit` avance, code métier préservé, 0 `.rej`, aucun `.git` dans le workspace, checks verts. Détail dans `core/vcs-provider-abstraction`.

## 2026-08-06 — couverture incidente
- `docs/upgrading.md` : nouvelle section « Tes propres skills Claude (namespace projet) ». Explique qu'un consommateur n'a ni à dupliquer ses skills vers `.agents/skills`, ni à maintenir une liste d'exclusion, et qu'un skill nommé `aic-*` entre dans le namespace réservé. Chemin de migration pour les repos ayant contourné le FAIL de v1.0.0.

## 2026-08-21 — remédiation pré-tag v1.1.0 / update Copier legacy

- Reproduction sur scaffold jetable v0.13.0 : `.copier-answers.yml` n'est pas
  matérialisé ; `aic.sh repair-copier-metadata --apply` le recrée avec exit 0.
- Après commit de la métadonnée, `copier update --vcs-ref=HEAD
  --conflict=rej` refuse la migration native avec exit 4 ; la même commande
  avec `--trust --defaults` termine avec exit 0.
- `docs/upgrading.md` relie donc la procédure standard à la réparation des
  métadonnées, impose un dépôt propre, documente `--trust` pour franchir v0.14.0
  et réserve `--defaults` aux environnements non interactifs.
- La sémantique `--conflict=rej` est alignée sur la documentation officielle :
  les différences non résolues vivent dans des `.rej` à réappliquer
  manuellement, sans marqueurs inline dans les fichiers mis à jour.

## 2026-08-21 — HANDOFF wording Copilot dans le guide d'upgrade

- `docs/upgrading.md` reflète la preuve officielle du support `AGENTS.md` par Copilot Code Review annoncée le 2026-06-18.
- Le parcours de migration ne change pas : le shim reste opt-in et n'est conservé que comme canal de consignes spécifiques à Copilot.
- Décision technique et test de non-régression portés par `core/agents-md-native-collapse-path`.
## 2026-08-25 — procédure v1.1.0 vers v1.1.1

- `docs/upgrading.md` documente l'update Copier vers le PATCH recommandé, la reconstruction
  explicite de l'index et l'absence de migration de fiche/configuration. Le témoin v1.1.0 vide est
  invalidé automatiquement ; rollback documenté vers v1.1.0 puis rebuild.

## 2026-08-25 — HANDOFF upgrade v1.1.2 depuis core/vcs-provider-abstraction

- `docs/upgrading.md` documente l'update Copier vers v1.1.2 et l'absence de
  migration de donnée ou de configuration.
- Le wrapper `tf` doit être exposé dans le `PATH` des hooks et de la CI ; les
  commandes de diagnostic sont explicites et l'échec fermé est annoncé comme
  intentionnel.
- La preuve fonctionnelle reste portée par `core/vcs-provider-abstraction` ; ce
  handoff rattache uniquement le parcours downstream à son owner produit.

## 2026-08-26 — HANDOFF upgrade v1.1.3 depuis core/feature-intent-retrieval

- `docs/upgrading.md` prépare le PATCH v1.1.3 sans l'appliquer : schéma public inchangé,
  reconstruction explicite de l'index et rollback vers v1.1.2.
- Le processus downstream est borné à `BOB.Cadrage` et `BOBV2`, seulement après publication et
  confirmation. `ticketing.apps` reste explicitement un corpus d'audit en lecture seule.
- Aucun tag ni `copier update` n'est lancé par ce handoff ; la preuve fonctionnelle et le benchmark
  restent portés par `core/feature-intent-retrieval`.

## 2026-08-26 — release locale v1.1.3 autorisée

- La décision utilisateur ultérieure autorise le commit et le tag local `v1.1.3` ; elle ne lance
  ni ne préautorise aucune migration downstream.
- Après publication distante et confirmation explicite seulement, le parcours documenté reste
  borné à `BOB.Cadrage` et `BOBV2`. `ticketing.apps` demeure un corpus d'audit en lecture seule.
- Aucun `copier update` n'est exécuté pendant la release.

## 2026-09-07 — HANDOFF depuis core/feature-intent-retrieval

- `docs/upgrading.md` documente l'arrivée du repli lexical lors du prochain update Copier : nouvelle clé générique additive à `[]`, overlay projet prioritaire et aucun chargement global des docs.
- Le smoke vérifie qu'un `.ai/project/config.yml` existant reste intact pendant l'update. Aucune migration de données, de fiche ou d'overlay n'est requise.
- La preuve fonctionnelle reste portée par `core/feature-intent-retrieval`; ce HANDOFF rattache uniquement le parcours de migration à son owner produit.

## 2026-09-07 — HANDOFF documentaire de la release v1.3.0 depuis core

- Le parcours déjà documenté dans `docs/upgrading.md` cible désormais v1.3.0, conformément à la montée de version validée.
- Aucun changement des instructions de migration, de l'overlay ou des données ; aucun update sur un projet consommateur réel dans ce lot.
- La validation de release reste pilotée dans le scope primaire core ; aucune initiative produit n'est rouverte.
- Vérification sur une copie jetable de `bob-cadrage` depuis v1.1.3 : update Copier PASS sans `.rej` ; les 146 fichiers présents dans `.ai/project` et `.docs/features` restent identiques, et les shims passent leur contrôle. Le projet consommateur source n'est pas mis à jour.

## 2026-09-08 — HANDOFF correctif documentaire v1.3.2

- Le scope runtime transmet la note de mise à jour v1.3.2 : correction des contrôles sur longues fiches, sans migration de données, de schéma, d'overlay ou de configuration.
- `CHANGELOG.md` conserve v1.3.1 et documente ce PATCH séparé ; le tag existant reste immuable.
- Les quatre consommateurs autorisés sont mis à jour après publication du nouveau tag ; l'authentification TFVC et la confiance des hooks restent des opérations distinctes.

## 2026-10-04 — couverture incidente (workflow/aic-dev-skill)

`docs/upgrading.md` : le décompte des skills du namespace réservé passe de 10 à 11 (`aic-dev`). Le contrat de migration et de stabilité ne change pas : ajout rétro-compatible (MINOR), aucune action de migration pour les consommateurs.

## 2026-12-26 — choisir ses modules

- `docs/upgrading.md` gagne « Choisir ses modules » et l'étape TFVC qui retire les fichiers d'un module enlevé ; une mise à jour garde les six modules par défaut (`core/noyau-et-modules`).

## 2026-12-26 — retrait d'un module, option à garder

- `docs/upgrading.md`, « Choisir ses modules » : sans `--conflict=rej`, Copier supprime un fichier modifié par le projet sans
  `.rej` ni message ; un module remis revient tel que livré, sans les ajouts du projet (`core/noyau-et-modules`).
- Même section : `aic.sh onboard`, `pilot` et `dev-plan` refusent (code 2) sans le module `procedures`.
