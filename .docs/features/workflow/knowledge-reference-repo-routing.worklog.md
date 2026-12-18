# Worklog — workflow/knowledge-reference-repo-routing

## 2026-12-08 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : workflow
- Intent initial : Proposer le dépôt d'une référence de règle depuis une déclaration du projet
- Cadrage `aic-frame` (niveau élevé : format durable, script partagé, procédure) ; décisions validées par l'utilisateur : déclaration `knowledge.reference_repos` dans `.ai/project/config.yml`, lignes `application|dépôt|dossier` ; règle codée par plusieurs dépôts : parts distinctes dans leur dépôt, contrôle redoublé cité (« combiner les deux »).
- Cible de livraison : v1.30.0 (v1.29.0 déjà publiée).

## 2026-12-08 — développement
- `.ai/scripts/knowledge.sh` (et modèle) : commande `repos` (lecture seule de `knowledge.reference_repos` dans `.ai/project/config.yml` ; refus des lignes mal formées, doublons, liste en ligne et déclaration partagée) ; `copies` classe « part » les fiches liées à une autre part de la règle (`external_refs.knowledge_parts`).
- Procédure `business-knowledge.md` (et modèle) : étape 1 de « Rédiger une règle nouvelle », parts distinctes dans « Créer la référence d'un projet », section « Dépôt de cadrage : application, dépôt et dossier », motif `part` dans « Retrouver les copies ».
- Exemple : `docs/getting-started.md`, deux applications fictives.
- Test : `tests/unit/test-knowledge-reference-repos.sh` PASS ; tests existants de copies, liens voisins et campagne PASS sans changement.

## 2026-12-09 — corrections après revue
- `.ai/scripts/knowledge.sh` (et modèle) : `knowledge_parts` compté seulement sur une fiche de type `reference` ou `contract` (fonction jq `declares_parts`) ; `reference_repos: []` accepté comme liste vide.
- Test `tests/unit/test-knowledge-reference-repos.sh` : liste vide `[]`, `check-links --copies` identique sans clé, avec liste vide et avec déclaration, champ sur une fiche ordinaire sans effet.
- Fiche : avancement en `review`, décision d'emplacement réécrite (couche projet seule), décision du 2026-12-09 sur le type, validation précisée.
- Reste hors de cette fiche : contrôle de forme de `knowledge_parts` dans `check-features.sh` et le schéma (propriétaire `core/feature-mesh`).
- 2026-12-09 — Contrôle de forme de `knowledge_parts` ajouté à `check-features.sh` et au schéma des fiches (propriétaire `core/feature-mesh`, accord de l'utilisateur pour ce passage d'une partie à l'autre).
- 2026-12-09 — Ronde de correction après la revue non croisée `review/2026-12-09-6456f8bc.md` (go avec réserves) : la procédure `business-knowledge.md` (et modèle) dit que `knowledge_parts` n'est lu que sur une fiche `reference` ou `contract` ; `check-features.sh` (et miroir) n'avertit plus pour une liste de parts vide sur une fiche ordinaire ; cas ajouté au test.

## 2026-12-09 09:56 — auto
- Fichiers modifiés :
  - tests/unit/test-knowledge-reference-repos.sh

## 2026-12-16 10:45 — DONE

### Evidence
- Build : `bash tests/smoke-test.sh` ✅ (rendus du gabarit)
- Tests : `tests/unit/test-knowledge-reference-repos.sh`, rejoué par la suite complète exigée avant le commit de clôture
- Revue du delta : `knowledge-reference-repo-routing/review/2026-12-16-268e75af.md` (codex, go avec réserves ; les deux contrôles que son bac à sable n'a pas pu lancer sont verts hors bac à sable)
- Non-régression : la clôture n'est commitée que sur `BASELINE: ok`

### Résumé livré
- Proposition du dépôt d'une référence de règle depuis `knowledge.reference_repos` (publiée dans la v1.30.0, corrections `2eed117c`).

### Commit suggéré
docs(workflow): clôturer la fiche knowledge-reference-repo-routing

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-knowledge-reference-repos.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
