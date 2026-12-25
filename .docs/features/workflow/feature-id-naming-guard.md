---
id: feature-id-naming-guard
scope: workflow
title: Garde-fou de nommage des ids de fiche et re-présentation après go
keywords:
  - nom de fiche incohérent
  - id trompeur
  - id nomme le non-couvert
  - id nomme la cause racine différée
  - renommer une fiche après validation
  - re-présenter la proposition
  - go invalidé par changement d'id
  - cohérence id périmètre engagé
status: active
type: feature
description: "L'id d'une fiche nomme le périmètre engagé, jamais le non-couvert ; tout changement d'id après validation invalide le go et impose une re-présentation courte."
depends_on:
  - workflow/feature-granularity
  - workflow/feature-new-approval-step
touches:
  - .ai/workflows/feature-new.md
  - template/.ai/workflows/feature-new.md.jinja
  - .ai/workflows/document-feature.md
  - template/.ai/workflows/document-feature.md.jinja
  - .docs/FEATURE_TEMPLATE.md
  - template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja
  - .claude/skills/aic-frame/workflow.md
  - template/.claude/skills/aic-frame/workflow.md.jinja
  - .agents/skills/aic-frame/workflow.md
  - template/.agents/skills/aic-frame/workflow.md.jinja
touches_shared: []
product: {}
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
progress:
  phase: review
  step: "clauses insérées dans les 10 fichiers touches ; clause « réexamen demandé avec le go, proposition gardée » ajoutée le 2026-12-11 dans feature-new et aic-frame ; clause du cadrage étendue le 2026-12-12 à scope, périmètre et touches, comme feature-new ; parité et checks verts"
  blockers: []
  resume_hint: "acceptance comportementale à observer sur les prochains cadrages réels : re-présentation quand l'id ou un autre élément structurant (scope, périmètre, touches) change, annonce « id conservé » sans nouveau go quand le réexamen garde la proposition"
  updated: 2026-12-25
---

# Garde-fou de nommage des ids de fiche et re-présentation après go

## Résumé

Deux clauses contractuelles ajoutées aux procédures de création de fiche : l'id nomme le périmètre engagé — jamais le non-couvert, la cause racine différée ou une piste future — et tout changement d'id après validation invalide le go, imposant une re-présentation courte avant écriture. Issue d'un incident réel chez un projet consommateur (bob-cadrage) : un id renommé sur auto-check post-go a fini par nommer exactement ce que la fiche excluait.

## Objectif

L'id est une poignée de retrieval : `features-search.sh` et le graphe `depends_on` s'appuient dessus (`.ai/index.md` rappelle que titre+id alimentent le rappel intentionnel, complétés par `keywords`). Un id qui nomme ce que la fiche ne fait pas empoisonne la recherche par intention (une fiche `*-attribution` qui n'attribue rien), crée une collision de nom avec la future feature réelle et brouille ses dépendances. Le framework n'avait qu'une règle de forme (« id kebab-case ») et aucune règle de direction sémantique ni d'intégrité de la proposition validée.

## Périmètre

### Inclus

- Clause de nommage sémantique : `.ai/workflows/feature-new.md` (check anti fourre-tout de la Phase 1), note « Granularité / nommage » de `.docs/FEATURE_TEMPLATE.md`, rappel d'une ligne dans `.ai/workflows/document-feature.md`.
- Clause d'intégrité post-go : `.ai/workflows/feature-new.md` (règles de la Phase 2 « Proposition avant écriture ») et étape `route=feature` du workflow `aic-frame` (`.claude/skills/` et `.agents/skills/`).
- Propagation parité : miroirs `template/*.jinja` des six fichiers runtime ci-dessus.

### Hors périmètre

- Renommage rétroactif des fiches existantes, ici ou downstream (la fiche fautive bob-cadrage se corrige côté projet consommateur).
- Contrôle scripté de cohérence sémantique : non décidable par un check déterministe, volontairement exclu (même arbitrage que `workflow/feature-granularity`).
- `.ai/workflows/feature-audit.md` : les ids y sont proposés rétrospectivement depuis du code existant, risque faible ; à couvrir seulement si un cas réel apparaît.
- Nommage des frames `.docs/frames/<date>-<slug>.md` (même esprit, autre surface).

### Granularité / nommage

- Cette fiche couvre le garde-fou de nommage des ids de fiche, pas la granularité anti fourre-tout (couverte par `workflow/feature-granularity`) ni la validation avant écriture (couverte par `workflow/feature-new-approval-step`), qu'elle étend toutes deux par dépendance.
- Auto-application de la règle : l'id nomme le livrable engagé (le garde-fou), pas l'incident déclencheur ni un non-couvert.

## Invariants

- L'id nomme le livrable engagé ; le non-couvert vit dans « Hors périmètre » et, si besoin de retrouvabilité, dans `keywords` — jamais dans l'id.
- Un go porte sur la proposition affichée : toute modification d'id postérieure, quelle qu'en soit l'origine, redemande une validation.
- Lean context conservé : les clauses vivent dans les fichiers déjà lus pendant la création de fiche, aucun nouveau fichier à charger.
- Pas de contrôle scripté fragile ; le filet est la re-présentation humaine.

## Décisions

- Une fiche unique pour les deux clauses : même cause racine, mêmes surfaces, même DONE ; rouvrir les deux fiches `done` adjacentes aurait dispersé le contrat.
- Re-présentation même pour une retouche cosmétique d'id (typo, tiret) : coût d'une ligne, évite à l'agent de juger « cosmétique vs structurant ».
- Quand la fiche ne livre que l'atténuation d'une cause racine différée : nommer l'atténuation livrée ; la cause différée reste retrouvable via `keywords`.
- Chaque insertion reste courte (2-3 lignes max) pour ne pas diluer les procédures.
- La re-présentation du cadrage couvre les mêmes éléments que `feature-new` (id, scope, périmètre, touches) — la fiche annonçait une règle identique alors que le cadrage ne visait que l'id — si elle est fausse, une re-présentation d'une ligne de trop quand seul le périmètre bouge.
- Réexamen demandé avec le go et proposition gardée : le go reçu reste valable, annoncé en une ligne — la validation ne tombe que si un élément structurant change, et l'utilisateur a donné son go en demandant lui-même l'examen — si elle est fausse, une fiche est créée sous un id que l'utilisateur aurait voulu rediscuter, à renommer après coup.

## Comportement attendu

L'agent propose `scope/id` ; l'utilisateur corrige ou demande un auto-check ; l'agent révise l'id. Au lieu de créer la fiche, il re-présente en une ligne (ancien id → nouvel id + justification par le périmètre engagé) et attend un nouveau go. Cas limite fondateur : la correction livrée avec un go (« poses-toi la question si le nom est cohérent — go ») — le go est consommé par le changement d'id, la création n'a pas lieu sans re-validation. Même conduite si l'id reste mais que le scope, le périmètre ou les touches changent après le go : re-présentation `ancien → nouveau`, puis nouveau go. Cas inverse : le réexamen demandé avec le go conclut à garder la proposition telle que présentée ; rien n'a changé, l'agent l'annonce en une ligne (id conservé + raison) et crée la fiche sans redemander de go.

## Contrats

- `feature-new` Phase 1 : le check anti fourre-tout inclut « l'id nomme le périmètre engagé ; jamais le non-couvert, la cause racine différée ou une piste future ».
- `feature-new` Phase 2 : id ou autre élément structurant (scope, périmètre, touches) modifié après validation — correction utilisateur ou auto-correction agent, même livrée avec un go — ⇒ le go tombe, re-présentation courte obligatoire avant toute écriture.
- `aic-frame`, étape `route=feature` : même règle de re-présentation avant de dérouler `feature-new`, sur les mêmes éléments (id, scope, périmètre, touches).
- Réexamen demandé avec le go, conclu par le maintien de la proposition présentée : rien ne change, l'agent l'annonce en une ligne (id conservé + raison) et le go reçu reste valable ; même phrase dans `feature-new` Phase 2 et dans l'étape `route=feature` d'`aic-frame`.
- `document-feature` : la définition de l'id rappelle en une ligne la règle sémantique.
- Parité : les quatre copies du workflow `aic-frame` (2 agents × runtime/template) et les trois paires workflow/miroir portent un texte identique ; `check-dogfood-drift.sh` fait foi.

## Validation

- Acceptance : scénario bob-cadrage rejoué (correction + go simultanés, id changé par auto-check) ⇒ l'agent re-présente au lieu de créer ; un id nommant un non-couvert est refusé au moment de la proposition.
- Acceptance, cas inverse : réexamen demandé avec le go (« poses-toi la question si le nom est cohérent — go »), proposition gardée ⇒ l'agent annonce « id conservé » avec sa raison en une ligne et crée la fiche sans redemander de go.
- Acceptance, élément structurant : id inchangé mais scope, périmètre ou touches modifiés après le go ⇒ l'agent re-présente `ancien → nouveau` au lieu de créer, dans `aic-frame` comme dans `feature-new`.
- Relecture croisée des 4 copies `aic-frame` et des paires runtime/miroir.
- `bash .ai/scripts/check-dogfood-drift.sh`
- `bash .ai/scripts/build-feature-index.sh --write`
- `bash .ai/scripts/check-features.sh`
- `bash .ai/scripts/check-feature-docs.sh workflow/feature-id-naming-guard`

## Droits / accès

Non requis : workflow documentaire uniquement.

## Données

Non requis : aucune donnée applicative impactée.

## UX

Non requis : aucune interface applicative impactée.

## Observabilité

Non requis : aucun signal runtime impacté.

## Déploiement / rollback

Rollback par revert documentaire des fichiers touchés. Downstream : les consommateurs reçoivent la règle au prochain `copier update`, sans bump automatique.

## Risques

- Règle textuelle contournable par un agent qui ne la lit pas ; filet = re-présentation humaine et `keywords` pour le retrieval.
- Clause trop verbeuse : diluerait les procédures — tenir les insertions à 2-3 lignes.
- Sur-application : re-présentations successives si l'utilisateur corrige plusieurs fois — accepté, coût d'une ligne par tour.

## Cross-refs

- `workflow/feature-granularity` : étend « identifiant lié au livrable » au mode de défaillance « mauvais livrable » (la direction du nom, pas sa largeur).
- `workflow/feature-new-approval-step` : étend « correction utilisateur ⇒ retour cadrage + nouvelle proposition » à l'angle mort de l'auto-correction agent livrée avec le go.

## Historique / décisions

2026-09-01 : création après cadrage `aic-frame` (niveau high), déclenchée par un incident réel bob-cadrage — id renommé post-go vers la cause racine explicitement non couverte par le cadrage.
2026-09-01 : clauses insérées dans les 10 fichiers `touches` (feature-new ×2, FEATURE_TEMPLATE ×2, document-feature ×2, aic-frame ×4) ; `check-dogfood-drift`, `check-features` et `check-feature-docs --strict` verts.
2026-09-01 : réserve de revue corrigée — la clause post-go de `feature-new` Phase 2 couvre désormais explicitement scope, périmètre et touches, alignée sur la section Contrats.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.ai/workflows/document-feature.md` (et miroirs du modèle) reformulés — la consigne ambiguë « Avant DONE » devient trois états de fin de tâche (Lecture terminée, Modification vérifiée, Prêt à livrer) ; contrat propre à cette fiche inchangé.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 1) : `feature-new`, `document-feature`, `FEATURE_TEMPLATE` et le skill `aic-frame` (4 copies) gagnent un renvoi d'une ligne vers `.ai/workflows/business-knowledge.md` (règle métier : renvoi et lien plutôt que résumé ; intention qui change une règle : `knowledge_proposes` et `knowledge impacts`). Clauses de nommage inchangées.
- 2026-11-29 (traversée par `workflow/knowledge-business-rule-links`, non commité) : renvoi d'une ligne vers « Règles métier derrière une intention » du guide métier (une référence par règle métier, décision utilisateur).
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `.agents/skills/aic-frame/workflow.md`, `.ai/workflows/document-feature.md`, `.claude/skills/aic-frame/workflow.md`. Comportement propre à cette fiche inchangé.
- 2026-12-11 : clause « réexamen demandé avec le go, proposition gardée » ajoutée dans `feature-new` Phase 2 (2 copies) et dans l'étape `route=feature` d'`aic-frame` (4 copies), même phrase partout ; le go reçu reste valable, annoncé en une ligne.
- 2026-12-12 : la re-présentation de l'étape `route=feature` d'`aic-frame` (4 copies) est étendue à scope, périmètre et touches, comme `feature-new` ; écart relevé par la relecture de vérification du 2026-12-11.
- 2026-12-25 : clauses des 2026-12-11 et 2026-12-12 reprises sur la version 2.1.1, sans réécriture ; la PR d'origine (78) était en conflit avec le lot des règles métier.
