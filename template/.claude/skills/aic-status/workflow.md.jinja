# Workflow — aic-status

**Goal** : donner une reprise de contexte actionnable en lecture seule.

## Actions

1. Lire `.ai/index.md`.
2. Exécuter `bash .ai/scripts/resume-features.sh`.
3. Si un delta git existe, exécuter `bash .ai/scripts/review-delta.sh --staged` si des fichiers sont staged, sinon `bash .ai/scripts/review-delta.sh`.
4. Restituer uniquement les éléments qui existent et aident à reprendre :
   - feature la plus probable à reprendre ;
   - blockers ;
   - fichiers à risque ;
   - prochaine action du travail en cours, si elle est utile.
5. Liens vers les règles métier, seulement s'il y en a : liens cassés (`bash .ai/scripts/aic.sh knowledge check-links`) et propositions en cours (`idx="$(bash .ai/scripts/build-feature-index.sh)" && jq -r '.features[] | select(.status as $s | ["done", "deprecated", "archived"] | index($s) | not) | select([.external_refs.knowledge_proposes? // empty | if type == "array" then .[] else . end | select(type == "string") | ltrimstr("[") | rtrimstr("]") | select(test("[^\\s,]"))] | length > 0) | .scope + "/" + .id' <<<"$idx"`) ; une commande en échec se dit « vérification indisponible », jamais « aucune proposition » ; `.ai/workflows/business-knowledge.md`, « Cycle d'une proposition ».
6. Campagne de reprise de règles recopiées, seulement si un registre `reprise` est actif : divergences encore ouvertes ; `.ai/workflows/business-knowledge.md`, « Campagne de reprise d'une famille ».

## Restitution

Commencer par l'état actuel et la reprise recommandée. Ajouter les blocages ou
fichiers à risque seulement s'ils existent. Ne pas afficher de rubrique vide,
ne pas détailler les commandes de collecte et ne pas répéter l'historique.

Lecture seule. Ne pas modifier de fichiers. Si une décision humaine est
nécessaire, poser une seule question selon `.ai/agent/response-style.md`.
