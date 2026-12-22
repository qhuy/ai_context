---
id: feature-mesh
scope: core
title: Feature mesh markdown (frontmatter + dépendances cross-scope)
status: done
depends_on:
  - core/aic-shell-frontmatter-scalar
touches:
  - .docs/FEATURE_TEMPLATE.md
  - .ai/schema/feature.schema.json
  - .ai/scripts/check-features.sh
  - .ai/scripts/check-feature-docs.sh
  - tests/unit/test-id-schema-checker-parity.sh
  - tests/unit/test-check-features-yaml-strict.sh
  - tests/unit/test-check-features-frontmatter-boundary.sh
  - tests/unit/test-check-features-quoted-paths.sh
  - tests/unit/test-feature-docs-placeholder-heuristic.sh
  - template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja
  - template/{{docs_root}}/features/**
  - template/.ai/scripts/check-features.sh.jinja
  - template/.ai/scripts/check-feature-docs.sh.jinja
  - template/.ai/scripts/migrate-features.sh.jinja
keywords:
  - statuts valides draft active done deprecated archived
  - id kebab-case rejette les underscores
  - check-features valide la structure check-feature-docs la complétude
  - comparaison confondue avec un placeholder
  - bible feature progressive doc.level doc.requires
  - cycles interdits dans depends_on
  - keywords vide reste valide mais avertit
  - scope doit matcher le dossier parent
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: false
    observability: false
progress:
  phase: done
  step: "contrat feature mesh stabilisé ; C2a clarifié et checks alignés"
  blockers: []
  resume_hint: "aucune action immédiate ; rouvrir si le frontmatter feature, le schéma ou check-features.sh change"
  updated: 2026-07-03
type: feature
---

# Feature mesh

## Résumé

Le feature mesh définit la fiche markdown canonique d'une feature : identité, scope, dépendances, fichiers touchés, progression et documentation technique. Il sert de source de vérité exploitable par les agents, les hooks et les checks.

## Objectif

Source unique de vérité pour les features d'un projet : un fichier markdown par feature, frontmatter typé, dépendances déclarées explicitement. Empêche les doublons et la dérive entre code et doc.

## Périmètre

Inclus : contrat frontmatter, structure documentaire, dépendances cross-scope, fichiers touchés et contrôles associés. Hors périmètre : contenu métier détaillé des features applicatives, qui reste dans chaque fiche dédiée.

## Invariants

- Une feature appartient à un scope primaire.
- Une dépendance cross-scope doit être explicite dans `depends_on`.
- Une fiche doit rester utile en lecture directe, sans imposer le chargement de catalogues ou de worklogs.
- Le legacy ne devient pas bloquant par défaut ; le strict est ciblé avant clôture.

## Décisions

- Le frontmatter porte les champs structurants et les flags documentaires `doc.*`.
- Le corps markdown porte les décisions techniques et fonctionnelles dans des sections stables.
- `check-features.sh` valide la structure frontmatter ; `check-feature-docs.sh` valide la complétude documentaire.
- Le mode strict de `check-feature-docs.sh` accepte une cible `scope/id` pour éviter de bloquer toutes les fiches legacy.

## Comportement attendu

- Chaque feature vit sous `docs_root/features/scope/id.md`.
- Le frontmatter expose `id`, `scope`, `title`, `status`, `depends_on`, `touches` (+ `keywords`, `touches_shared` et `progress` optionnels).
- `depends_on` autorise les arêtes cross-scope (`back/x` peut dépendre de `security/y`).
- `touches` accepte les globs ; consommé par `features-for-path.sh` pour injecter le bon contexte à l'édition.
- `doc.level` et `doc.requires.*` pilotent les modules documentaires nécessaires pour transformer la fiche en source de vérité sans imposer une fiche exhaustive par défaut.

## Contrats

- `status` ∈ {draft, active, done, deprecated, archived}.
- `id` kebab-case, unique dans le scope.
- `scope` doit matcher le dossier parent.
- `keywords`, si présent, est un tableau de chaînes non vides ; `check-features.sh` bloque un type
  invalide. Le starter pose `keywords: []` et le checker avertit tant que l'auteur ne l'a pas
  renseigné ou retiré explicitement ; le champ reste optionnel et rétrocompatible.
- Cycles dans `depends_on` interdits (cf. `cycle-detection`).
- `check-feature-docs.sh` vérifie les sections "bible feature" en warning par défaut et devient bloquant avec `--strict` ou sur une fiche `status: done`.

## Validation

- `bash .ai/scripts/check-features.sh`
- `bash .ai/scripts/check-feature-docs.sh`
- `bash .ai/scripts/check-feature-docs.sh --strict core/feature-mesh`
- Smoke-test template pour vérifier le warning, le strict ciblé et le wrapper `ai-context.sh check-docs`.

## Cross-refs

- Consommé par `feature-index-cache` (build du JSON).
- Validé par `cycle-detection` et `check-features` (CI).
- Filtré graphiquement par `graph-aware-injection` (focus + voisins 1-hop).

## Historique / décisions

- 2026-11-30 (HANDOFF depuis `quality/review-depth-by-risk`) : la lecture de `doc.level` de `check-feature-docs.sh` devient le helper partagé `feature_doc_level` de `_lib.sh`, réutilisé par `review-level.sh`. Résultat identique à l'ancienne lecture sur 116 fiches (dépôt et template, hors worklogs et preuves de revue) ; le commentaire final `# …` est désormais ignoré et une clé `level:` en double rend `?` (ambiguë) au lieu de la première valeur. `check-feature-docs.sh` le signale par « doc.level en double », garde `tests/unit/test-feature-docs-placeholder-heuristic.sh` (cas 7). `FEATURE_TEMPLATE.md` signale que `full` rend la revue risky.
- 2026-09-23 (fix, suite des revues adverses) : `check-features.sh` (+ jinja) lit le `status` des dépendances (`depends_on`) par la capacité `aic-shell/feature-frontmatter-scalar` (état 0 seulement) au lieu de l'extraction inline qui supprimait guillemets et espaces ; comportement du warning « dépendance deprecated/archived » inchangé. Ligne dans la fiche, worklog scellé.
- 2026-09-23 (HANDOFF workflow → core au strict nécessaire documentaire, lot `workflow/auto-worklog` « garde de scellement », revue adverse Codex n°6) : `check-features.sh` (+ jinja) bloque désormais une clé `status:` présente mais vide (`status:`, `status: ""`) comme une valeur hors enum, en cohérence avec les gardes des hooks qui traitent ce cas comme scellé. Régression : `tests/unit/test-check-features-status-enum-strict.sh`. Ligne dans la fiche, worklog scellé. Revue n°7 : l'extraction de `status` passe par `feature_frontmatter_scalar` (espaces internes conservés : `"act ive"` hors enum), cas de test ajouté. Revue n°8 : `depends_on` → `core/aic-shell-frontmatter-scalar` (consommation réelle), clé `status` dupliquée bloquée (« dupliquée »), cas de test ajouté. Revue n°9 : `progress.phase` extraite par la capacité, `phase` ou bloc `progress:` dupliqué bloquant (« dupliqué »), une phase simplement hors enum reste un warning. Revue n°10 : état des clés par code retour (`feature_frontmatter_key_state`), fiche sans frontmatter bloquante (« illisible ou absent »), une phase unique `"!ambiguous"` n'est plus prise pour un doublon. Revue n°11 : graphie non canonique de `status` ou frontmatter non refermé → bloquant (« indéterminable »). Revue n°12 : `progress.phase` indéterminable (état 2) bloquant, phase présente mais vide → warning, tout état inattendu → bloquant. Revue n°13 : un frontmatter ne commençant pas en ligne 1 est indéterminable (bloquant).
- v0.1 : structure initiale.
- v0.6 : `progress.{phase,step,blockers,resume_hint,updated}` pour la reprise inter-session.
- v0.8 : warn sur `depends_on` pointant vers `deprecated` / `archived`.
- 2026-04-27 : ajout du schéma `.ai/schema/feature.schema.json` comme contrat de référence ; `check-features.sh` aligné (warn enum `progress.phase`).
- 2026-04-27 : ajout de `migrate-features.sh` pour migration dry-run/apply des frontmatters legacy (schema_version, champs requis, status normalisé).
- 2026-04-27 : centralisation des enums (`status`, `progress.phase`) — `_lib.sh` les dérive maintenant du schema JSON via `read_schema_enum()`, fallback hardcodé si schema absent. Suppression de la duplication dans `check-features.sh`. Smoke-test couvre l'ajout d'un statut au schema.
- 2026-04-28 : alignement `check-features.sh` sur le schema (Option A) — `depends_on` et `touches` sont maintenant des **clés frontmatter obligatoires** (toujours déclarables comme `[]` mais ne peuvent plus être omises). Cohérence avec `feature.schema.json` qui les exige déjà dans `required`. Côté template **et** côté dogfooding (`.ai/scripts/check-features.sh`). Sync de la version dogfoodée pour qu'elle ait également le check `progress.phase` (via `is_valid_phase`, désormais dans `_lib.sh`).
- 2026-05-03 : ajout optionnel `touches_shared` au contrat frontmatter. Il distingue surfaces de review/reporting et ownership direct, sans changer l'obligation existante sur `touches`.
- 2026-05-03 : template de fiche mis à jour pour référencer `.ai/workflows/feature-new.md`, `.ai/workflows/feature-update.md` et la reprise feature au lieu d'anciens skills procéduraux.
- 2026-05-03 : ajout du scope `product` et du lien typé `product.initiative` pour relier initiative produit et features dev sans détourner `depends_on` de son rôle technique.
- 2026-05-04 : ajout du champ optionnel `external_refs` au frontmatter pour relier specs, stories, tickets et artefacts externes sans les dupliquer dans le mesh.
- 2026-05-04 : passage au modèle "bible feature" progressif. Le template de fiche ajoute `doc.level`, `doc.requires.*`, `Résumé`, `Périmètre`, `Invariants`, `Décisions`, `Validation` et les modules conditionnels (`Droits / accès`, `Données`, `UX`, `Observabilité`, `Déploiement / rollback`). Nouveau `check-feature-docs.sh` séparé de `check-features.sh` : warnings par défaut pour préserver le legacy, `--strict` avant DONE.
- 2026-06-30 : **durcissement du heuristique `has_placeholder` de `check-feature-docs.sh`** (faux positif CI). Le motif `<[^>]+>` lisait une comparaison « x < y … z > n » (ex. ligne de clôture `ratio … < 1:1 et 0 draft gelé > 30 j` d'une fiche `done`) comme un placeholder de remplissage et bloquait le step `check-feature-docs`. Resserré en `<[^>[:space:]][^>]*>` : un placeholder a un libellé collé au `<` (`<Titre court…>`, `<product | … >`), une comparaison a un espace juste après `<`. La variante naïve « aucun espace interne » aurait cassé les vrais placeholders du template (`<Titre court de la feature>`, `<product | back | …>`) — écartée. Runtime + `.jinja` (parité), garde `tests/unit/test-feature-docs-placeholder-heuristic.sh` (régression + anti-relâche).
- 2026-06-29 : **réconciliation `id` schema↔checker** (item C2b du frame de remédiation, HANDOFF depuis `core/index-contract-v2`). Le schéma déclarait `id` en kebab-case strict (`^[a-z0-9]+(?:-[a-z0-9]+)*$`) mais `check-features.sh` tolérait l'underscore (`^[a-z0-9][a-z0-9_-]*$`) → le schéma « mentait » (audit : `foo_bar` passait le checker, violait le schéma). Checker aligné sur le schéma (ERE-équivalent `^[a-z0-9]+(-[a-z0-9]+)*$`), runtime + `.jinja`. **0 fiche sur 54 en violation** → zéro casse (vérifié). `scope` laissé tel quel (le schéma n'a pas de pattern `scope`, donc pas de divergence). Test différentiel `tests/unit/test-id-schema-checker-parity.sh` : snapshot du pattern schéma + rejet underscore + acceptation kebab → verrouille contre la re-divergence. Reste C2a (appliquer/retirer le schéma décoratif) à cadrer.
- 2026-07-03 : clôture de la fiche. C2a est clarifié par le `$comment` de `.ai/schema/feature.schema.json` et par `core/index-contract-v2` : pas de validateur JSON-Schema complet au runtime, le schéma sert de source de contrat appliquée par `check-features.sh` (required, enums, pattern `id`) dans l'éthos bash/jq/yq. Les suites éventuelles de durcissement restent routées côté `quality/feature-schema-validator` et ne bloquent plus le contrat core.
- 2026-08-21 : `keywords` est enfin énuméré dans le starter et prérempli à `[]`. Ce tableau vide
  reste valide mais produit un warning de décision ; retirer la clé signifie explicitement que
  l'id et le titre suffisent au rappel.

### 2026-09-17 — Capacités techniques

Le champ optionnel `capabilities` déclare une liste de clés environnement/nom sur les fiches contract. `check-features` vérifie les métadonnées et appelle le contrôle des racines/fournisseurs ; contrat détaillé dans workflow/utility-capability-reuse.
- 2026-10-17 (porteur `quality/cycle-detection`) : `check-features.sh` échoue avec un message explicite (« détection des cycles impossible ») si `jq` échoue pendant la détection des cycles, au lieu d'un arrêt silencieux ; contrat de cette fiche inchangé.
- 2026-10-18 (HANDOFF depuis `quality/cycle-detection`, autopilote du mainteneur) : `check-features.sh` (et miroir) regroupe la suppression de l'index temporaire dans `discard_index_tmp`, qui en conserve une copie si `AI_CONTEXT_KEEP_FEATURE_INDEX` est défini (diagnostic de l'incident du test diamant) ; aucun changement du contrôle du mesh.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 2) : `check-features.sh` avertit, sans bloquer, d'une forme invalide de `knowledge_applies` / `knowledge_proposes` (type, schéma, lien du hub ou `feature://` mal formé, ce dernier jugé par `knowledge.sh check-links`).
- 2026-11-27 (HANDOFF workflow → core, accord utilisateur, traversée par `workflow/knowledge-rule-copy-campaign`, lot 1) : `feature.schema.json` (et miroir) décrit les listes facultatives `copy_terms` et `copy_values` d'une fiche `reference` ou `contract` (signatures de copie, 3 à 80 caractères en liste blanche) ; ajout seul, aucune clé requise ni enum changé. Elles sont lues par `knowledge copies` seul : `build-feature-index.sh` et `check-features.sh` sont inchangés.
- 2026-11-27 (HANDOFF workflow → core prévu au lot 2, traversée par `workflow/knowledge-rule-copy-campaign`, réserve 1 de la relecture du lot 1) : `feature.schema.json` (et miroir) porte `dependentRequired` (`copy_values` exige `copy_terms`) et une condition `allOf` qui réserve `copy_terms` aux fiches `reference` et `contract` ; ajout compatible, champs requis et enums existants inchangés.
- 2026-11-27 (HANDOFF workflow → core, décision utilisateur sur l'exception « pas une copie », traversée par `workflow/knowledge-rule-copy-campaign`, lot 3) : `feature.schema.json` (et miroir) décrit `external_refs.knowledge_not_copy`, mêmes formes que `knowledge_applies` ; `check-features.sh` (et miroir) en contrôle la forme comme les deux autres listes de liens, sans bloquer.
- 2026-11-30 (traversée par `core/feature-reference-lifecycle-accuracy`) : `check-features.sh` contrôle `planned` et `accuracy` : réservés à `reference`/`contract`, valeur dans l'énumération, clé non dupliquée, combinaisons refusées (draft avec to_propagate ou aligned, planned avec to_validate ou aligned) ; absence d'`accuracy` sur une référence active ou planned seulement signalée (fenêtre de migration) ; l'avertissement de dépendance abandonnée couvre aussi `planned`.
- 2026-11-27 (HANDOFF depuis `core/starter-go-api`, revue Codex ronde 2, constat N1) : `check-features.sh` (et miroir) ne retire plus que les guillemets qui entourent une valeur de liste YAML ; un chemin de `touches` qui porte des apostrophes et des espaces, comme le dossier de techno `{% if back_tech == 'go' %}api{% endif %}` du gabarit, est désormais lu tel quel. Test `test-check-features-quoted-paths.sh` (rouge observé puis vert) ; contrat du mesh inchangé.
- 2026-12-09 (HANDOFF workflow → core accordé par l'utilisateur, traversée par `workflow/knowledge-reference-repo-routing`, constat de la revue des développements de la v1.30.0) : `feature.schema.json` (et miroir) décrit `external_refs.knowledge_parts`, réservé aux fiches `reference` et `contract` ; `check-features.sh` (et miroir) en contrôle la forme comme les autres listes de liens, signale un lien qui n'est pas `feature://` et le champ posé sur une autre fiche, sans bloquer. Test `tests/unit/test-knowledge-reference-repos.sh`.
- 2026-12-09 (même traversée, ronde de correction de la revue) : l'avertissement « knowledge_parts ignoré » n'est émis que si la liste contient au moins un lien.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `.ai/schema/feature.schema.json`. Comportement propre à cette fiche inchangé.
- 2026-12-20 (traversée par `core/aic-surface-canonical`, contrôles des règles) : `check-features.sh` (et miroir) signale, sans refuser, les ids `passage`, `global`, `misc`, `common` (liste exacte, jamais une sous-chaîne), une fiche de type feature sans `.worklog.md` et un journal sans fiche (un projet neuf n'en a pas encore, le journal naît au premier commit). Tests dans `test-check-features-type-required.sh`.
- 2026-12-20 (traversée par `core/aic-surface-canonical`, contrôles des règles, lot 2) : `check-features.sh` (et miroir) signale en une ligne, sans refuser, les champs `progress.step` et `progress.resume_hint` de plus de 200 caractères. Test dans `test-check-features-type-required.sh`.
