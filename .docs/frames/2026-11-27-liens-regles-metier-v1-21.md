---
frame_id: "2026-11-27-liens-regles-metier-v1-21"
status: "validated"
scope_probable: "workflow"
route: "feature"
level: "high"
evidence: "Pilote réel sur un projet consommateur (références en fiches reference/contract dans un autre dépôt, copies écrites par des routines, contradictions qui exigent une décision métier)."
next_hint: "Exécuter les lots 1 à 3 puis la release v1.21.0 ; chaque lot porte sa relecture croisée."
created_at: "2026-11-27"
updated_at: "2026-11-27"
---

# Frame 2026-11-27-liens-regles-metier-v1-21 — Faire appliquer les liens vers les règles métier par toutes les procédures

## Intention

Lancement humain explicite d'un chantier autonome, en une nuit, sans question
entre le lancement et les PR. Mots de l'utilisateur : « fais les 3 lots en
autopilot (aic-dev en autopilot), 1 seule nouvelle version, challenge croiser
avec Codex ; demain matin je veux un ai_context au TOP de sa qualité, toutes
les procédures parfaitement fonctionnelles ». Ce message vaut lancement du
chantier au sens de `.ai/workflows/dev-chantier.md`.

Problème réel : les liens `knowledge_applies` / `knowledge_proposes` existent
(fiche `workflow/knowledge-business-rule-links`), mais aucune procédure ni
aucun skill ne les fait utiliser au moment où un agent écrit une règle. Le
pilote a montré que les copies de règles naissent de routines automatiques
qui suivent `aic-document-feature` et un prompt local qui demande de
« résumer la règle » d'une autre fiche.

## Niveau de cadrage

Niveau : `high`

Justification :

- Contrat d'agents (procédures, skills, revue, gate) et outillage partagé
  (`knowledge.sh`, rappel par chemin, schéma des fiches) ; distribué à tous
  les projets par une version.

## Objectif

- Une seule source pour la logique : le guide `.ai/workflows/business-knowledge.md`.
- Partout ailleurs, un renvoi d'une ligne au moment de l'action.
- Un contrôle mécanique (`knowledge check-links`) qui vérifie le résultat.
- Une seule version publiable : v1.21.0.

## Non-objectifs

- Aucun nouveau skill, aucun champ obligatoire, aucune recopie du guide.
- Aucune écriture dans un autre dépôt, aucune fusion, aucun tag.
- Aucune migration en masse des fiches existantes : reprise opportuniste.

## Scope et route

Scope primaire probable : `workflow` (fiche `workflow/knowledge-business-rule-links`).

Route : `feature`

Justification :

- La fiche existante couvre l'intention ; elle est complétée, pas dupliquée.
- Les surfaces `core` (rappel par chemin, schéma, recherche) et `quality`
  (`check-features`) sont touchées par HANDOFF tracé dans leurs fiches
  propriétaires.

## Challenge IA

- Le vrai problème est l'absence de renvoi au moment de l'écriture, pas
  l'outillage : le lot 1 (guide + renvois) passe avant tout.
- Une consigne locale (prompt de routine) peut contredire le guide : le
  guide dit explicitement qu'il prime, et la note de migration liste ces
  consignes à vérifier dans les projets.
- Le lien vers un autre dépôt n'est vérifiable que si ce dépôt est présent
  localement : liste facultative de dépôts voisins, lue en lecture seule.

## Analyse technique

Surfaces probables :

- Lot 1 : guide, procédures `document-feature`, `feature-new`,
  `feature-update`, `feature-done`, `feature-audit`, skills `aic-document-feature`
  et `aic-frame`, gabarit de fiche, modules de revue `business` et
  `documentation`, gates `quality-gate.md` et `QUALITY_GATE.md` ; miroirs
  `.agents/skills/**` et `template/**/*.jinja`.
- Lot 2 : `.ai/config.yml`, `knowledge.sh` (`impacts`, `check-links`),
  `features-for-path.sh --with-docs`, `feature.schema.json`, `check-features.sh`.
- Lot 3 : `dev-plan.md`, skills `aic-dev`, `aic-pilot`, `aic-status`,
  `aic-onboard`, `features-search.sh`, `GLOSSARY.md`, `docs/getting-started.md`.
- Lot final : `CHANGELOG.md`, `MIGRATION.md`, `PROJECT_STATE.md`.

Contrats touchés :

- Sortie de `knowledge impacts` / `check-links` (champs additifs seulement).
- Sortie JSON de `features-search.sh` : le golden ne doit pas changer.
- Configuration `.ai/config.yml` : clés facultatives seulement.

Compatibilité Claude/Codex/templates/downstream :

- Chaque édit runtime reçoit son miroir `template/*.jinja` ; parité des
  skills `.claude` / `.agents` ; `check-dogfood-drift` vert.
- Sans la nouvelle configuration, comportement strictement inchangé.

## Scénario nominal

- Une routine documente une fiche qui applique une règle portée par une
  fiche `reference` d'un autre dépôt : elle trouve la référence, écrit un
  renvoi et `knowledge_applies: [feature://<dépôt>/<scope>/<id>]`, sans
  résumer la règle ; `check-links` vérifie la cible si le dépôt est déclaré.

## Cas limites

- Le prompt local demande de « résumer la règle » : le guide prime.
- La copie diverge de la référence : rien n'est tranché, la divergence est
  inscrite dans un fichier de pilotage avec la question métier.
- Le dépôt voisin déclaré est absent du poste : signalé, jamais bloquant
  hors mode strict.

## Incertitudes

| Catégorie | Point | Décision |
|---|---|---|
| Hypothèse de travail | Le lancement formel `aic.sh dev plan` exige une fiche en phase `spec`/`implement` sur `origin/main` et une PR en brouillon : impossible sans écrire sur main | Lots menés en session avec la même discipline, décision inscrite au compte rendu |
| Hypothèse de travail | Un seul fichier de configuration (`.ai/config.yml`) suffit pour les dépôts voisins et le mode strict | Clés sous `knowledge:` |
