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
