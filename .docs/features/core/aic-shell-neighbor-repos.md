---
id: aic-shell-neighbor-repos
scope: core
title: Lire les dépôts voisins déclarés sans y écrire (capacité aic-shell)
status: done
type: contract
capabilities:
  - aic-shell/neighbor-repos
description: "Capacité shell qui lit la liste des dépôts voisins d'un poste, les dépôts de références déclarés par le projet et l'index des fiches d'un voisin, en lecture seule ; sert à la recherche et au contrôle des liens entre dépôts."
depends_on:
  - core/feature-index-cache
touches:
  - .ai/scripts/_knowledge.sh
touches_shared:
  - template/.ai/scripts/_knowledge.sh.jinja
  - .ai/scripts/features-search.sh
  - .ai/scripts/knowledge.sh
  - tests/unit/test-features-search-neighbors.sh
  - tests/unit/test-knowledge-neighbor-repos.sh
  - tests/unit/test-knowledge-reference-repos.sh
product: {}
keywords:
  - lire un dépôt voisin
  - liste des dépôts voisins du poste
  - index des fiches d'un autre dépôt
  - dépôts de références déclarés
external_refs:
  knowledge_none: "fiche d'outil, aucune règle métier"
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
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-12-20"
  updated: 2026-12-20
---

# Lire les dépôts voisins déclarés sans y écrire (capacité aic-shell)

## Résumé

Quatre fonctions de `.ai/scripts/_knowledge.sh` disent quels dépôts sont
déclarés et lisent les fiches d'un voisin, sans rien y écrire ni exécuter ses
scripts. Elles étaient dans `knowledge.sh` ; la recherche en est le second
utilisateur.

## Objectif

Une seule façon de lire un dépôt voisin, avec les mêmes refus et les mêmes
garanties, pour la recherche (`core/rule-reference-search`) et pour les liens,
impacts, copies et déclarations (`workflow/knowledge-publish-search-link`).

## Périmètre

### Inclus

- `neighbor_map_json`, `neighbor_checkouts`, `neighbor_feature_index` et
  `reference_repos_json`.

### Hors périmètre

- Ce que l'appelant fait du résultat : classement, affichage, blocage.
- L'assemblage de plusieurs dépôts pour les liens (`load_repos_json`) et le
  refus de l'ancienne clé `neighbor_repos`, qui restent dans `knowledge.sh`.

## Invariants

- Aucun fichier du voisin n'est créé ni modifié, et aucun de ses scripts n'est
  exécuté : ses fiches sont copiées dans un dossier temporaire, où le
  constructeur d'index du dépôt courant les lit.
- Une entrée mal formée fait échouer la lecture ; elle n'est jamais ignorée.
- Un index mémorisé n'est rendu que si `feature_index_is_fresh` le juge à jour.

## Décisions

- 2026-12-19 — **étendre plutôt que créer** (`.ai/rules/utility-reuse.md`) : les
  fonctions existaient, elles changent de fichier sans copie. Recherches et
  candidat écarté : `core/rule-reference-search`, Décisions, « Réutilisation ».
  Racine canonique `.ai/scripts`, environnement `aic-shell`.
- 2026-12-19 — pas de `<<<` dans ces fonctions : sous Bash 3.2 il écrit un
  fichier temporaire, ce qui échoue dans un environnement en lecture seule.

## Comportement attendu

```bash
liste="$(neighbor_map_json "$project_root" own)"      # {"autre-depot":"/chemin/absolu"}
neighbor_checkouts "$liste"                           # autre-depot, tabulation, /chemin/absolu
neighbor_feature_index /chemin/absolu autre-depot     # index JSON des fiches, mémorisé
reference_repos_json "$project_root"                  # [{"application":"paiement","repo":"autre-depot","folder":null}]
```

## Contrats

- **Préalable** : l'appelant charge `_lib.sh`, puis pose `script_dir` (dossier
  des scripts) et `project_root` (racine du dépôt courant, chemin physique).
- `neighbor_map_json <racine> [own]` : objet JSON `{nom: chemin absolu}`, `{}`
  sans déclaration. Avec `own`, `AI_CONTEXT_NEIGHBOR_REPOS` prime sur
  `.ai/neighbors.local`, même vide. Entrée refusée ou fichier illisible :
  message sur la sortie d'erreur, code 1.
- `neighbor_checkouts <objet> [noms]` : une ligne `nom<TAB>chemin` par dépôt,
  sans le dépôt courant ni un chemin déjà rendu sous un autre nom. L'existence
  du chemin n'est pas vérifiée.
- `neighbor_feature_index <racine> [nom]` : index des fiches sur la sortie
  standard. Code non nul si le voisin est absent, sans dossier de fiches ou
  illisible. Avec `nom`, l'index est mémorisé dans
  `.ai/.feature-index.json.neighbor-<nom>` et son témoin
  `.ai/.feature-index.checked.neighbor-<nom>`, ignorés par Git ; un échec de
  cette écriture ne change pas le résultat. Sans `nom`, rien n'est mémorisé.
- `reference_repos_json [racine]` : tableau des lignes
  `application|dépôt|dossier` de `knowledge.reference_repos`, `[]` sans
  déclaration. Ligne mal formée ou clé dans la configuration partagée : message
  sur la sortie d'erreur, code 1.
- Limite : sans index à jour, un dossier temporaire inscriptible est nécessaire ;
  sinon le voisin est rendu illisible. Compter environ trois secondes par voisin
  de 600 fiches.
- Dépendances : `jq`, et le constructeur d'index du dépôt courant.

## Validation

- `tests/unit/test-features-search-neighbors.sh` : index mémorisé, périmé ou
  abîmé, lecture seule, voisin hors Git, voisin jamais modifié ni exécuté.
- `tests/unit/test-knowledge-neighbor-repos.sh` : forme de la liste, refus,
  priorité de la variable.
- `tests/unit/test-knowledge-reference-repos.sh` : forme de la déclaration.

## Historique / décisions

- 2026-12-19 : créée avec l'accord du mainteneur, après la relecture croisée du
  lot 1 de `core/rule-reference-search`
  (`rule-reference-search/review/2026-12-19-7a046248.md`, constat 1).
- 2026-12-20 : clôture avec la v1.33.0, comportement inchangé.
- 2026-12-20 — surface traversée par le lot « boucles qui écrivent » (porteuse : `core/feature-index-cache`) : `neighbor_checkouts` (`_knowledge.sh` et miroir) (dépôts voisins à lire). Chaque boucle concernée lit désormais toute son entrée avant d'écrire : avec Bash 3.2, une boucle nourrie par `< <(…)` qui écrit dans un tube pendant que son processus enfant se termine perdait la ligne (« Interrupted system call »). Sortie, ordre et code de retour inchangés (comparés avant et après), autant de processus qu'avant ; cette fiche n'évolue pas. Détail et preuves : historique de `core/feature-index-cache`.
