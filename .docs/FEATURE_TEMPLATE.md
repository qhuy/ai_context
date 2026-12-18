---
id: <feature-id-kebab-case>
scope: <product | back | front | architecture | security>
title: <Titre court de la feature>
# Optionnel : formulations métier utilisées pour retrouver la fiche par intention.
# Renseigner la liste, ou retirer la clé si id/title couvrent déjà les requêtes.
keywords: []
# Optionnel, seulement pour une capacité technique canonique (type: contract).
# Lire .ai/rules/utility-reuse.md ; clés environnement/nom, implémentations dans touches.
# capabilities: [dotnet/xlsx-export]
status: draft
# Profil strict OKF (core/okf-strict-profile) : nature de l'asset documenté.
# feature | contract | workflow | reference. REQUIS depuis v1.0.
type: feature
# Optionnel : une phrase de résumé (champ OKF `description`). La forme longue reste ## Résumé.
description: ""
depends_on: []
touches: []
# Optionnel : surfaces partagées utiles au reporting/review, non bloquantes
# pour `check-feature-freshness --staged`.
touches_shared: []
# Optionnel : lien produit. Pour `scope: product`, décrit l'initiative.
# Pour les autres scopes, relie la feature à une initiative product/<id>.
product: {}
# Optionnel : références vers specs, stories, tickets ou artefacts externes
# (Spec Kit, BMAD, Linear, Jira, GitHub, docs internes, etc.).
# Règles métier : répondre par UNE des trois formes ci-dessous ; une fiche de fonction
# créée ou close sans réponse est refusée, une simple retouche ne l'est jamais.
#   knowledge_applies: [feature://dépôt/scope/id]   règle appliquée (forme courte : feature://scope/id)
#   knowledge_proposes: [feature://dépôt/scope/id]  règle nouvelle ou à changer
#   knowledge_none: "motif en une phrase"           aucune règle métier
# Voir .ai/workflows/business-knowledge.md, « Déclarer les règles d'une fiche ».
external_refs:
  knowledge_none: ""   # à remplacer par l'une des trois formes
# Documentation feature. Le noyau reste compact ; les modules conditionnels
# deviennent obligatoires quand doc.requires.* vaut true.
doc:
  level: standard       # brief | standard | full
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
# progress : état de reprise entre sessions (optionnel, auto-géré par `.ai/workflows/feature-update.md`)
progress:
  phase: spec         # spec | implement | test | review | done
  step: ""            # une phrase, 200 caractères au plus ; le détail va au journal
  blockers: []        # liste courte, ex : "API spec TBD"
  resume_hint: ""     # où reprendre, en une phrase de 200 caractères au plus
  updated: ""         # YYYY-MM-DD, mis à jour à chaque `.ai/workflows/feature-update.md`
---

# <Titre>

> Copier ce fichier vers `.docs/features/<scope>/<id>.md` pour chaque nouvelle feature.
> Journal d'avancement append-only : `.docs/features/<scope>/<id>.worklog.md` (créé via `.ai/workflows/feature-new.md`).
> Granularité : une fiche décrit une intention livrable cohérente, pas un domaine métier générique.
> Réutiliser une fiche seulement si objectif, DONE et validations restent les mêmes.

## Résumé

Synthèse courte : ce que la feature fait, pour qui, et pourquoi elle compte.

## Objectif

Pourquoi cette feature existe. Problème qu'elle résout.

## Périmètre

### Inclus

- Ce que cette feature couvre explicitement.

### Hors périmètre

- Ce que cette feature ne couvre pas, même si cela semble proche.
- Les étapes, acteurs, APIs, contrats, modèles, risques ou validations proches mais distincts.

### Granularité / nommage

- Nommer par livrable ou étape du flux, pas par domaine extensible.
- L'id nomme le périmètre engagé : jamais le non-couvert, la cause racine différée ou une piste future (retrouvabilité de l'exclu via `keywords:`).
- Plusieurs fiches peuvent partager un préfixe métier (`passage_*`) si elles couvrent des livrables différents.
- Créer une nouvelle fiche si le flux, l'acteur, l'API, le contrat, le modèle de données, le risque ou la validation diffère.
- Vue globale : utiliser une doc d'architecture ou d'overview non active, par exemple `docs/architecture/passage_flow.md`.
- OK : `passage_partner_polling`, `passage_client_grpc_retrieval`, `passage_webhook_restitution`, `partner_passage_storage_slimming`, `platform_passage_event_detail`.
- À éviter : `passage`, `global`, `misc`, `common`.

## Invariants

- Ce qui doit rester vrai après chaque évolution.
- Hypothèses métier ou techniques stables.
- Comportements à ne pas casser.

## Décisions

Si un utilitaire est créé ou étendu : recherches mesh/code, candidats examinés,
choix réutiliser/étendre/créer justifié, racine canonique et fiche de capacité.
La réutilisation relie le consommateur par depends_on.

- Décisions fonctionnelles validées.
- Décisions techniques non évidentes.
- Arbitrages et raisons.

Numéroter les décisions seulement pendant le cadrage ; le cycle complet est dans `.ai/workflows/business-knowledge.md`, « Ranger une fiche ».

## Comportement attendu

Description fonctionnelle depuis le point de vue utilisateur (ou du client de l'API).

## Contrats

- Endpoints / interfaces / événements exposés
- Types / schémas
- Pré / post-conditions
- Erreurs attendues et cas refusés

## Validation

- Tests unitaires / intégration / e2e attendus.
- Cas limites à couvrir.
- Preuve attendue pour considérer la feature terminée.

## Droits / accès

À renseigner si `doc.requires.auth: true`.

- Acteurs / rôles concernés :
- Permissions requises :
- Données visibles / modifiables :
- Cas refusés :
- Réponse attendue en cas d'accès interdit :

## Données

À renseigner si `doc.requires.data: true`.

- Modèles / tables / index :
- Migrations :
- Rétention / confidentialité :
- Compatibilité / backfill :

## UX

À renseigner si `doc.requires.ux: true`.

- Parcours utilisateur :
- États écran :
- Copies / messages :
- Accessibilité :

## Observabilité

À renseigner si `doc.requires.observability: true`.

- Logs :
- Métriques :
- Alertes :
- Debug / support :

## Déploiement / rollback

À renseigner si `doc.requires.rollout: true`.

- Feature flag :
- Migration progressive :
- Plan de rollback :
- Vérifications post-déploiement :

## Risques

- Risques connus :
- Décisions ouvertes :
- Points à revalider :

## Cross-refs

Dépendances déclarées dans le frontmatter `depends_on`. Décrire brièvement comment cette feature interagit avec chacune.

Si cette feature sert une initiative produit, renseigner `product.initiative`. Si cette feature est une initiative `scope: product`, renseigner le pari, la métrique, la prochaine date de décision et les critères de cut. Si le détail vit dans BMAD, Spec Kit, Linear, Jira ou un autre outil, ajouter un lien dans `external_refs` plutôt que dupliquer le contenu.

## Historique / décisions

Choix marquants, ADRs liées, décisions produit.

---

**Frontmatter obligatoire** :

- `id` : slug kebab-case unique dans ce scope
- `scope` : doit matcher le dossier parent (`features/<scope>/`)
- `title` : résumé humain
- `status` : `draft` | `planned` | `active` | `done` | `deprecated` | `archived` ; `planned` (règle métier décidée par son propriétaire, pas encore codée) est réservé à `type: reference` ou `contract` et exige une trace de validation (`.ai/workflows/business-knowledge.md`)
- `type` : `feature` | `contract` | `workflow` | `reference` (requis depuis v1.0)
- `depends_on` : liste de `<scope>/<id>` (ex : `back/payment-intent`)
- `touches` : paths (globs OK) du code qui implémente cette feature

**Frontmatter optionnel (reprise entre sessions)** :

- `keywords` : formulations métier utilisées par `features-search.sh` quand l'id et le titre ne suffisent pas. Le placeholder `[]` déclenche un warning jusqu'à ce qu'il soit renseigné ou retiré explicitement.
- `accuracy` : exactitude d'une référence de règle métier, seulement pour `type: reference` ou `contract`, par ordre de gravité : `conflict` (incohérence ouverte), `to_validate` (à valider par le métier), `to_propagate` (validée, à répercuter sur les livrables), `aligned` (livrables alignés). Écrite à la main, jamais calculée. Refusé : `draft` avec `to_propagate` ou `aligned`, `planned` avec `to_validate` ou `aligned`. Absent sur une référence `active` ou `planned` : avertissement pendant la fenêtre de migration (`bash .ai/scripts/aic.sh migrate reference-accuracy`).
- `touches_shared` : surfaces transverses liées à la feature (`tests/smoke-test.sh`, `CHANGELOG.md`, docs d'état). Ces chemins apparaissent dans les rapports mais ne déclenchent pas l'obligation de fiche/worklog dans `check-feature-freshness --staged`.
- `product` : lien produit typé. Pour une initiative `scope: product`, utiliser `product.type: initiative`, `bet`, `success_metric`, `leading_indicator`, `decision_state`, `next_decision_date`, `kill_criteria`, `portfolio.*`. Pour une feature dev, utiliser `product.initiative`, `contribution`, `evidence`.
- `external_refs.knowledge_applies` / `knowledge_proposes` / `knowledge_none` : réponse de la fiche sur les règles métier (voir le commentaire de l'en-tête). `knowledge_none` : motif d'une phrase, entre guillemets, exclusif des deux autres.
- `external_refs` : index de références externes (`speckit`, `bmad_story`, `linear`, `jira`, `github`, etc.). Sert à relier sans copier les artefacts produits par d'autres workflows.
- `doc.level` : `brief` pour petite évolution interne, `standard` par défaut, `full` pour feature à fort risque ou contrat stable. `full` rend aussi « risky » la revue de tout delta qui touche les fichiers de la fiche (`review-level.sh`, raison `critical:<scope/id>`) : à confirmer par un humain au cadrage.
- `doc.requires.*` : active les modules documentaires conditionnels (`auth`, `data`, `ux`, `api_contract`, `rollout`, `observability`).
- `progress.phase` : étape courante du cycle
- `progress.step` : une phrase de 200 caractères au plus (humain) ; le détail d'avancement va au journal
- `progress.blockers` : liste courte ; si non vide, apparaît dans la reprise feature.
- `progress.resume_hint` : où reprendre, en une phrase de 200 caractères au plus
- `progress.updated` : date ISO, auto-renseignée

Le journal complet vit dans `<id>.worklog.md` (append-only, jamais édité ailleurs).

Référence formelle du contrat : `.ai/schema/feature.schema.json`.
