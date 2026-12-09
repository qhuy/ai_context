---
id: knowledge-reference-repo-routing
scope: workflow
title: Proposer le dépôt d'une référence de règle depuis une déclaration du projet
keywords:
  - dépôt de cadrage
  - dépôt qui codera la règle
  - correspondance application dépôt
  - référence d'une règle nouvelle dans un autre dépôt
  - règle répartie sur plusieurs dépôts
  - part d'une règle
status: active
type: feature
description: "Un projet déclare une fois quelle application vit dans quel dépôt ; l'agent propose le dépôt d'une référence de règle nouvelle sans arrêter le cadrage."
depends_on:
  - workflow/knowledge-reference-extraction
  - workflow/knowledge-business-rule-links
  - core/rule-reference-search
touches:
  - .docs/features/workflow/knowledge-reference-repo-routing.md
  - .docs/features/workflow/knowledge-reference-repo-routing.worklog.md
  - tests/unit/test-knowledge-reference-repos.sh
touches_shared:
  - .ai/workflows/business-knowledge.md
  - template/.ai/workflows/business-knowledge.md.jinja
  - .ai/scripts/knowledge.sh
  - template/.ai/scripts/knowledge.sh.jinja
  - docs/getting-started.md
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
  step: "livré dans la v1.30.0 ; constats de la revue du 2026-12-08 corrigés (parts réservées aux références et contrats, liste vide [] acceptée, test de check-links, contrôle de forme de knowledge_parts dans check-features.sh et le schéma)"
  blockers: []
  resume_hint: "Clôture avec accord humain, après commit des corrections du 2026-12-09."
  updated: "2026-12-09"
---

# Proposer le dépôt d'une référence de règle depuis une déclaration du projet

## Résumé

Un dépôt de cadrage décrit des évolutions qui seront codées dans d'autres dépôts.
Aujourd'hui, pour chaque règle nouvelle, l'agent doit demander quel dépôt la codera,
et le cadrage s'arrête tant que ce n'est pas décidé. Cette fiche permet au projet de
déclarer une seule fois quelle application vit dans quel dépôt (et, si on le sait,
dans quel dossier ses références sont rangées). L'agent propose alors le dépôt sans
bloquer ; le propriétaire de la règle continue de valider la règle elle-même.

## Objectif

Supprimer une question répétée dont la réponse découle d'une correspondance stable
entre applications et dépôts, sans changer le comportement d'un projet qui ne
déclare rien, et permettre qu'une règle appliquée par plusieurs applications soit
répartie en parts, chacune dans le dépôt qui la code, sans que l'outil de recherche
des copies prenne une part pour une copie de l'autre.

## Périmètre

### Inclus

- Déclaration `knowledge.reference_repos` dans `.ai/project/config.yml` (couche
  projet, jamais réécrite par `copier update`), une ligne
  `application|dépôt|dossier` par application, le dossier étant facultatif.
- Commande `bash .ai/scripts/aic.sh knowledge repos [--json]` : lecture seule,
  liste la déclaration, refuse une ligne mal formée ou une application déclarée
  deux fois ; sans déclaration, sortie vide et code de retour 0.
- Champ `external_refs.knowledge_parts` sur une référence : les autres parts de la
  même règle, en liens `feature://[<dépôt>/]<scope>/<id>`.
- `knowledge copies` sur une part : une fiche liée à une autre part déclarée n'est
  plus proposée comme copie ; elle est listée à part, motif « liée à une autre part
  de la règle ».
- Procédure `.ai/workflows/business-knowledge.md` : étape 1 de « Rédiger une règle
  nouvelle », « Créer la référence d'un projet », « Plusieurs dépôts » et
  « Retrouver les copies d'une référence » ; même texte dans le modèle.
- Exemple générique dans `docs/getting-started.md` (« Règles métier partagées ») :
  deux applications fictives et une règle répartie en deux parts.

### Hors périmètre

- Écrire dans un autre dépôt : la référence y est créée par le circuit de ce dépôt
  (enregistrement humain sous TFVC, par exemple), jamais depuis la tâche courante.
- Valider une règle à la place de son propriétaire.
- Découvrir automatiquement les dépôts (lecture d'un annuaire, d'une base
  documentaire) : la déclaration est écrite à la main.
- Les chemins des dépôts sur le poste : ils restent dans `.ai/neighbors.local`.
- Reprendre les références déjà écrites selon la décision du 2026-12-01.

### Granularité / nommage

- L'id nomme le livrable : le routage d'une référence vers son dépôt à partir d'une
  déclaration. Les parts d'une règle en font partie parce que la déclaration en
  dépend (une application par part), pas comme chantier séparé.

## Invariants

- Sans clé `knowledge.reference_repos`, ou avec une liste vide, tout se comporte
  comme avant : procédure, `knowledge copies`, `check-links`, `impacts`.
- Le nom du dépôt est le même partout : déclaration, liens
  `feature://<dépôt>/…` et `.ai/neighbors.local`.
- La déclaration ne porte aucun chemin du poste ni aucune adresse : un nom court.
- La déclaration propose, elle ne décide pas : le dépôt proposé reste confirmé par
  un humain, la règle reste validée par son propriétaire.
- Le cadrage (fiche feature, décisions, questions ouvertes) reste dans le dépôt de
  cadrage ; aucune copie d'une référence d'un dépôt à l'autre.

## Décisions

- 2026-12-08 — Emplacement : `.ai/project/config.yml`, section `knowledge`, clé
  `reference_repos`, liste en style bloc (une liste vide peut s'écrire `[]`) ;
  lue dans la couche projet seule (`_read_yaml_list`, `.ai/scripts/_lib.sh`) ;
  la clé posée dans la configuration partagée `.ai/config.yml` est refusée
  (précision du 2026-12-09 : la première rédaction citait à tort
  `project_config_list`, qui lit aussi la configuration partagée).
- 2026-12-08 — Forme d'une ligne : `application|dépôt|dossier`, dossier facultatif
  (« dépôt seul »). Le dossier est fixé à la création de la première référence et
  l'agent propose alors de compléter la ligne.
- 2026-12-08 — Règle codée par plusieurs dépôts (choix utilisateur « combiner les
  deux ») : une part réellement distincte va dans le dépôt qui la code ; un
  contrôle qui ne fait que redoubler en amont celui d'un autre dépôt cite la
  référence de ce dépôt, comme le prévoit la décision du 2026-12-01, qui est
  précisée et non remplacée.
- 2026-12-08 — Les parts se relient entre elles par `external_refs.knowledge_parts` ;
  la fiche de cadrage vise chaque part par `knowledge_proposes`.
- 2026-12-08 — Décision : une fiche est classée « part » dans `knowledge copies`
  si elle est elle-même une part déclarée par la référence, si elle déclare la
  référence parmi ses parts, si elle est liée à une part déclarée par la
  référence, ou si elle est liée à une fiche locale qui déclare la référence
  parmi ses parts — la dernière forme couvre le dépôt de code, qui ne connaît
  pas son propre nom dans `.ai/neighbors.local` — coût si elle est fausse : une
  fiche liée à une part sans lien réel avec la règle sortirait de l'inventaire,
  ce que seul un `knowledge_parts` déclaré par le propriétaire peut provoquer.
- 2026-12-09 — Décision : seule une fiche de type `reference` ou `contract`
  déclare des parts ; `knowledge_parts` posé sur une autre fiche n'exclut ni
  cette fiche ni celles qui la lient — coût si elle est fausse : une part
  rédigée comme fiche ordinaire reste proposée comme copie, ce qui coûte un
  examen, jamais une reprise à tort (constat de la revue du 2026-12-08).

## Comportement attendu

- **Application déclarée** : à l'étape 1 de « Rédiger une règle nouvelle », l'agent
  propose l'id de la référence, la règle en une phrase, le dépôt et le dossier tirés
  de la déclaration, puis attend la confirmation ; le cadrage n'est plus arrêté par
  la question du dépôt.
- **Application non déclarée, ou aucune déclaration** : comportement actuel, l'agent
  demande le dépôt et le cadrage s'arrête tant qu'il n'est pas décidé.
- **Dépôt déclaré sans dossier** : l'agent propose un dossier à la première
  référence ; une fois validé, il propose d'ajouter la ligne complète dans la
  déclaration.
- **Règle appliquée par plusieurs applications** : une part par dépôt qui en code
  une partie distincte, chaque part déclarant les autres dans `knowledge_parts` ;
  un contrôle redoublé reste une citation.
- **Dépôt cible sous TFVC** : rien de particulier, le dépôt n'est qu'un nom.
- **Déclaration mal formée** (champ manquant, application en double, caractère
  interdit) : `knowledge repos` s'arrête en erreur avec la ligne fautive.

## Contrats

- Clé de configuration `knowledge.reference_repos` (couche projet) : liste de
  chaînes `application|dépôt|dossier`. `application` et `dépôt` sont des noms
  courts (lettres, chiffres, `-`, `_`, `.`) ; `dossier` est un chemin relatif à la
  racine du dépôt cible, sans `..`.
- Champ de fiche `external_refs.knowledge_parts` : liste de liens `feature://`,
  même forme que `knowledge_not_copy`, pris en compte seulement sur une fiche de
  type `reference` ou `contract`.
- Sortie `knowledge repos --json` : un tableau d'objets
  `{application, repo, folder}`, `folder` à `null` quand il n'est pas déclaré.

## Validation

- Nouveau test `tests/unit/test-knowledge-reference-repos.sh` :
  projet sans déclaration (`knowledge repos` vide, code 0 ; inventaire de
  `copies` inchangé sans `knowledge_parts`) ; liste vide écrite `[]` acceptée ;
  `check-links --copies` rend la même sortie sans clé, avec une liste vide et
  avec une déclaration ; déclaration valide, avec et sans dossier ; lignes mal
  formées et application en double refusées ; `copies` sur une part ne propose
  plus une fiche liée à une autre part ; `knowledge_parts` sur une fiche
  ordinaire n'exclut rien.
- Tests existants de `knowledge.sh` et de la procédure au vert.
- `check-dogfood-drift.sh` : modèle et dépôt identiques.
- `check-feature-docs.sh workflow/knowledge-reference-repo-routing` au vert.

## Risques

- Une déclaration périmée (application déplacée dans un autre dépôt) propose un
  mauvais dépôt : la confirmation humaine de l'étape 1 reste obligatoire.
- Confusion entre part et copie : la distinction repose sur `knowledge_parts`
  déclaré par le propriétaire ; sans lui, l'outil de copies continue de proposer la
  fiche, ce qui coûte un examen, jamais une reprise à tort.

## Cross-refs

- `workflow/knowledge-reference-extraction` : création et rapatriement des
  références, décision « la référence vit dans le dépôt du code ».
- `workflow/knowledge-business-rule-links` : liens entre dépôts et
  `.ai/neighbors.local`.
- `core/rule-reference-search` : retrouver la référence en vigueur.

## Historique / décisions

- 2026-12-08 — Création depuis une demande d'évolution « routage des fiches de
  référence pour un dépôt de cadrage », cadrée avec `aic-frame` ; format de la
  déclaration et choix « combiner les deux » validés par l'utilisateur.
- 2026-12-08 — Livraison : `knowledge repos` (lecture et contrôle de la
  déclaration), motif `part` dans `knowledge copies`, procédure des règles
  métier (étape 1, « Créer la référence d'un projet », « Plusieurs dépôts » et
  « Retrouver les copies »), exemple dans `docs/getting-started.md`, test
  `tests/unit/test-knowledge-reference-repos.sh`.
- 2026-12-09 — Corrections après la revue des développements publiés dans la
  v1.30.0 : `knowledge_parts` pris en compte seulement sur une référence ou un
  contrat ; `reference_repos: []` accepté comme liste vide ; test étendu
  (`check-links --copies`, liste vide, champ sur une fiche ordinaire) ; décision
  d'emplacement réécrite selon la lecture réellement codée ; avec l'accord de
  l'utilisateur, `knowledge_parts` décrit dans le schéma des fiches et contrôlé
  par `check-features.sh` (propriétaire `core/feature-mesh`).
