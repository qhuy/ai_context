# Worklog — core/starter-proof-and-docs

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Preuve des paires, traçabilité et documentation des socles
- Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`
- Phase : spec ; rien d'implémenté.

## 2026-11-26 — Revue Codex des fiches, ronde 0 : constats corrigés
- Constat 2 : contrôles par type de cellule définis (paire = `make check` + conformité + scénario ; back seul = `make check` + conformité ; front seul = `make check` seul) et vérification de la matrice par catégorie, qui refuse un scénario exigeant un composant absent.
- Constat 3 : inventaire de traçabilité étendu aux identifiants des fiches de lots (PRE-, DOC-, ACC-, préfixes locaux) ; témoin : supprimer une ligne PRE fait échouer le test.

## 2026-11-26 — Revue Codex des fiches, ronde 1 : constats corrigés
- Constat 1 : décision du coordinateur inscrite : front seul = contrat `apps/api/openapi.yaml` (sans code back) + `packages/api-client` ; contrat, validation mis à jour.

## 2026-11-26 — preset Python (surface traversée)

- `README.md` (table des presets), `MIGRATION.md` et `CHANGELOG.md` (section non publiée) : valeur `python` de `back_tech` ajoutée par le lot 7. Le lot 11 reprend ces trois documents ; rien à faire à ce stade. Référence : [core/tech-python-preset](../core/tech-python-preset.md) ; cette fiche n'évolue pas.

## 2026-11-26 — preset Flutter (surface traversée)

- `README.md` (table des presets), `MIGRATION.md`, `CHANGELOG.md` (section non publiée) et `examples/mobile-go-flutter.yml` : valeur `flutter` de `front_tech` ajoutée par le lot 9. Le lot 11 reprend ces documents ; rien à faire à ce stade. Référence : [core/tech-flutter-preset](../core/tech-flutter-preset.md) ; cette fiche n'évolue pas.

## 2026-11-26 — code de départ (surface traversée)

- `CHANGELOG.md` : entrée « Code de départ optionnel » sous `[Unreleased]` ; la rédaction finale du changelog et de `MIGRATION.md` reste au lot 11. Référence : [core/starter-engine](../core/starter-engine.md) ; cette fiche n'évolue pas.

## 2026-11-26 11:53 — auto-progress
- Bascule phase : spec → implement (édits réels détectés sur 2 fichier(s))
- Annulable via /aic undo (snapshot dans .ai/.progress-history.jsonl)

## 2026-12-02 16:59 — auto-progress
- Bascule phase : spec → implement (édits réels détectés sur 3 fichier(s))
- Annulable via /aic undo (snapshot dans .ai/.progress-history.jsonl)

- 2026-12-02 — surface traversée : release v1.28.0 (CHANGELOG, MIGRATION, PROJECT_STATE). Le CHANGELOG décrit les socles livrés par les lots 03 à 09 et dit que le code de départ Flutter manque ; le lot 11 (DOC-5 et suivants) reste à faire, cette entrée ne le remplace pas.

- 2026-12-03 — surface traversée : CHANGELOG, entrée « Processus en cours visibles, relais plus propres » (PR #67, fusionnée après l'étiquette v1.28.0) déplacée de la section 1.28.0 vers « Unreleased » ; aucun changement de comportement de cette fiche.

- 2026-12-03 — surface traversée : CHANGELOG, entrée « Références de règles métier plus lisibles » ajoutée sous « Unreleased » (`workflow/knowledge-reference-extraction`) ; aucun changement de comportement de cette fiche.

- 2026-12-06 — surface traversée : CHANGELOG, entrée « Cadrage plus à l'écoute de la demande » ajoutée sous « Unreleased » (`workflow/aic-frame-dialogue-intention`) ; aucun changement de comportement de cette fiche.

- 2026-12-07 — surface traversée : CHANGELOG, entrée « Décisions de l'agent écrites sous une forme imposée » ajoutée sous « Unreleased » (`workflow/decision-trace-format`) ; aucun changement de comportement de cette fiche.

- 2026-12-07 — surface traversée : CHANGELOG, entrées « Cadrage plus à l'écoute de la demande » et « Décisions de l'agent écrites sous une forme imposée » raccourcies sous « Unreleased » ; aucun changement de comportement de cette fiche.

- 2026-12-07 — surface traversée : release v1.29.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-08 — surface traversée : CHANGELOG v1.29.0, section « Corrigé » ajoutée (failles minimatch et cross-spawn des codes de départ React et Expo) ; aucun changement de comportement de cette fiche.

- 2026-12-08 — surface traversée : CHANGELOG, entrée « Unreleased » pour `workflow/knowledge-reference-repo-routing` (déclaration application → dépôt, parts d'une règle) ; aucun changement de comportement de cette fiche.

- 2026-12-08 — surface traversée : release v1.30.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-09 — surface traversée : release v1.31.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-10 — surface traversée : release v1.31.1 (CHANGELOG, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-16 — surface traversée : release v1.31.2 (CHANGELOG, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-18 — surface traversée : release v1.32.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-12-19 — règles contradictoires

- Sujet 1 (`docs/audit/2026-12-19-inventaire-regles.md`, HANDOFF depuis `quality/doc-freshness`) : `.ai/guardrails.md` définit le scope « par tâche » au lieu de « par tour ». `CHANGELOG.md`, rubrique `[Unreleased]`, annonce le lot.

- 2026-12-20 — surface traversée par `core/aic-surface-canonical` (contrôles de livraison en une commande) : entrée du `CHANGELOG.md` ; aucun changement de comportement de cette fiche.

- 2026-12-20 — surface traversée par `core/aic-surface-canonical` (code de retour de `aic.sh ship`) : entrée du `CHANGELOG.md` ; aucun changement de comportement de cette fiche.

- 2026-12-20 — surface traversée : `CHANGELOG.md`, `MIGRATION.md` (contrôles des règles : ids génériques, hook `Stop`, fiche nommée de `aic.sh ship`) ; sans changement du comportement de cette fiche.
- 2026-12-20 — surface traversée : `CHANGELOG.md`, `MIGRATION.md` (contrôles des règles, lot 2 : clé secrète au commit, hook `pre-push`, deux signalements) ; aucun changement de comportement de cette fiche.
- 2026-12-20 — surface traversée : `CHANGELOG.md`, `MIGRATION.md` (barrière au commit, porteur `quality/review-evidence-gate`) ; aucun changement de comportement de cette fiche.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière à l'envoi) : surface traversée, `CHANGELOG.md` et `MIGRATION.md` ; aucun changement de comportement de cette fiche.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, lecteur de configuration) : surface traversée, `CHANGELOG.md` et `MIGRATION.md` (un réglage illisible peut faire refuser un commit ou un envoi) ; aucun changement de code de départ.

## 2026-12-20 — traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC

- CHANGELOG et MIGRATION : entrées de la barrière TFVC, du relevé et des corrections ; rien du code de départ.

## 2026-12-20 — traversée par `core/aic-review-adverse-ai`, dépôt de la preuve

- 2026-12-20 (traversée par `core/aic-review-adverse-ai`, dépôt de la preuve) : `CHANGELOG.md` annonce la correction ; comportement de cette fiche inchangé.

## 2026-12-21 — traversée par `quality/review-evidence-gate`, correction du guide de migration TFVC

- MIGRATION, entrée « Projet TFVC » : une panne de l'analyse de la commande avec un réglage lisible n'est plus rangée parmi les réglages illisibles ; rien d'autre ne change.

## 2026-12-21 — traversée par `quality/review-depth-by-risk`, configuration illisible

- 2026-12-21 (traversée par `quality/review-depth-by-risk`, configuration illisible) : surface traversée, `CHANGELOG.md` (rubrique « Corrigé ») ; aucun changement de comportement de cette fiche.

## 2026-12-20 — traversée par `core/feature-index-cache`, boucles qui écrivent

- 2026-12-20 (traversée par `core/feature-index-cache`, boucles qui écrivent) : surface traversée, `CHANGELOG.md` (rubrique Corrigé, plus de ligne perdue dans les listes sous Bash 3.2) ; aucun changement de comportement de cette fiche.

## 2026-12-22 — traversée par `quality/review-evidence-gate`, lot 2 du registre des relectures

- MIGRATION et CHANGELOG : une entrée « relecture non attestée » (attestation par le registre du poste, jamais un refus) ; rien d'autre ne change.

## 2026-12-25 — traversée par `workflow/stop-turn-doc-gate` et `workflow/git-hooks`

- Entrées du `CHANGELOG.md` ; rien d'autre ne change ici.
- Même jour, `core/feature-intent-retrieval` : entrées du `CHANGELOG.md` ; rien d'autre ne change ici.
- 2026-12-25 — surface traversée : préparation de la version 2.1.0 (CHANGELOG, MIGRATION) ; aucun changement de comportement de cette fiche.
- 2026-12-25 — surface traversée : préparation de la version 2.1.1 (CHANGELOG, PROJECT_STATE) ; aucun changement de comportement de cette fiche.
- 2026-12-25 — surface traversée : CHANGELOG, section « Unreleased » (failles du code de départ Expo, fichiers de lot et versions de `yq`) ; aucun changement de comportement de cette fiche.
- 2026-12-25 — surface traversée : `CHANGELOG.md`, deux entrées sous « Unreleased » (`workflow/feature-id-naming-guard`, `core/starter-go-api`) ; contrat de cette fiche inchangé.
- 2026-12-25 — même jour, intégration des PR 97 et 98 : les deux entrées du `CHANGELOG.md` sont rangées dans les rubriques de `main` ; rien d'autre ne change ici.


## 2026-12-26 — surfaces partagées

- `CHANGELOG.md` et `README.md` passent en `touches_shared` : chaque livraison les modifie (`core/noyau-et-modules`).
