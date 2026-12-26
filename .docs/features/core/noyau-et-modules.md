---
id: noyau-et-modules
scope: core
title: Noyau toujours installé et modules facultatifs
status: active
type: feature
description: "Un projet neuf reçoit le noyau d'ai_context ; six ensembles de fichiers deviennent des modules à cocher, sans rien retirer aux projets existants."
keywords:
  - noyau
  - modules facultatifs
  - choisir ses modules
  - retirer un module
  - page de règles courte
  - fichiers restés après une mise à jour TFVC
depends_on:
  - core/template-engine
  - core/dogfood-runtime-sync
  - core/vcs-provider-abstraction
  - quality/review-evidence-gate
touches:
  - .ai/index.md
  - .ai/modules.tsv
  - .ai/scripts/modules.sh
  - .ai/workflows/recherche-documentaire.md
  - template/.ai/index.md.jinja
  - template/.ai/modules.tsv.jinja
  - template/.ai/scripts/modules.sh.jinja
  - template/.ai/workflows/recherche-documentaire.md.jinja
  - tests/unit/test-noyau-et-modules.sh
touches_shared:
  - copier.yml
  - MIGRATION.md
  - CHANGELOG.md
  - README.md
  - docs/upgrading.md
  - docs/variables.md
  - template/README_AI_CONTEXT.md.jinja
  - template/.ai/OWNERSHIP.md.jinja
external_refs:
  knowledge_none: "Organisation interne du gabarit, aucune règle métier."
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: true
    observability: false
progress:
  phase: review
  step: "Défauts de la 3.0.0 corrigés après relecture (retrait d'un module, noyau seul, liste abîmée) ; version 3.0.1 préparée."
  blockers: []
  resume_hint: "Essais reportés après la 3.0.0 par le mainteneur : bobv2 sous TFVC, Windows, session d'agent réelle."
  updated: "2026-12-26"
---

# Noyau toujours installé et modules facultatifs

## Résumé

Le gabarit sépare ce qui sert à toute tâche (le noyau) de ce qui ne sert qu'à certaines (six modules). Un projet neuf
reçoit le noyau et coche ce qu'il veut. Un projet existant garde tout tant qu'il ne choisit pas. Rien n'est supprimé du
gabarit.

## Objectif

La mesure du 2026-12-25 (`docs/benchmarks/reports/2026-12-25-regles-modification.md`) montre qu'une page courte fait
aussi bien que l'ensemble des règles sur huit demandes, pour moins de lecture. Origine : demande de Huy du 2026-12-25
(« Autant tout faire pour parfaitionner ai_context »), après son accord sur ce rapport.

## Périmètre

### Inclus

- La question `modules` de `copier.yml`, ses dépendances et une exclusion par fichier de module.
- La page `.ai/index.md`, reprise de `tests/bench/modification/noyau.md`, et le détail de l'ancienne page dans
  `.ai/workflows/recherche-documentaire.md`.
- `.ai/modules.tsv` et `aic.sh modules`, avec le retrait des fichiers restés sous TFVC.
- Le comportement des contrôles et commandes quand leur module est absent.

### Hors périmètre

- La réécriture du moteur en Python.
- Le contenu des règles, procédures et contrats eux-mêmes.
- Les règles d'une techno (`tech-*.md`, `stack-*.md`), toujours choisies par `back_tech` et `front_tech`.

## Invariants

- Une mise à jour ne retire aucun fichier à un projet existant sans que sa réponse `modules` change.
- Le noyau seul passe tous les contrôles bloquants de `aic.sh ship`.
- La ligne qui fait lancer `check-feature-freshness.sh` reste dans la page : sous TFVC, aucun hook ne le fait.
- `.ai/modules.tsv` est la seule liste lue par les scripts. Un fichier absent ou une ligne manquante valent « installé » :
  supprimer un fichier à la main ne désactive jamais un contrôle.
- `modules --prune` ne supprime que ce que le gestionnaire de version sait rendre, et que des fichiers nommés par un
  chemin relatif au projet, sans `..` ni `//`, hors `.ai/project/` quelle que soit la casse. Toute autre ligne `chemin`
  rend la liste illisible.
- Le noyau seul ne conseille pas d'agir avec un outil d'un module absent : ni le rappel de tour (ligne `aic-dev`, alerte
  de session longue), ni `aic.sh init`, `frame`, `onboard`, `pilot` ou `dev-plan`, ni les messages affichés par Copier
  après une installation ou une mise à jour, ni `.ai/context-ignore.md`, ni les
  sections « Premier pas » et « Scopes » de `README_AI_CONTEXT.md`. Les autres renvois (reste du guide, commentaires,
  glossaire, gabarit de fiche) ne sont pas garantis : le guide dit qu'un fichier cité et absent appartient à un module
  non installé.
- Toute consigne livrée de changement de modules porte `--conflict=rej` : la commande affichée par `aic.sh modules`,
  `README_AI_CONTEXT.md`, `.ai/OWNERSHIP.md`, l'en-tête de `.ai/modules.tsv` et `docs/upgrading.md`.
- Une exclusion Copier vise un fichier nommé, jamais un dossier où le projet peut écrire (sauf les dossiers de skills).

## Décisions

- **Neuf : noyau seul ; existant : tout.** `modules` est la première question, pour que sa valeur par défaut voie si
  `docs_root` et `agents` sont déjà répondus. `_commit` ne permet pas de faire la différence. Contrepartie : une copie neuve
  qui passe ces deux réponses en ligne de commande reçoit les six modules ; c'est documenté.
- **Six modules, trois dépendances.** `procedures` demande `contrats`, `relectures` demande `procedures`, `lots` demande
  `relectures`, parce que les textes se renvoient les uns aux autres. Copier refuse une liste incomplète.
- **`utility-reuse.md` reste dans le noyau** : la page y renvoie avant toute création.
- **`sans-module` plutôt qu'une preuve manquante** : sans relectures croisées, exiger leur preuve bloquerait tout projet
  réduit au noyau. Sous `delivery.barrier: refuse`, l'absence reste un manque, car ce réglage est un choix explicite.
- **Retrait TFVC par commande** : la recopie manuelle ne supprime rien. La commande passe par `tf delete`, annulable, et
  garde tout fichier en attente. Alternative écartée : une liste de fichiers à supprimer dans le guide, qui vieillirait.
- **Retrait d'un module : corriger la commande affichée, pas encore de refus par le gabarit** (2026-12-26). Sans
  `--conflict=rej`, Copier 9.19.2 supprime un fichier modifié par le projet sans `.rej` ni message. La commande affichée et
  le guide portent maintenant l'option. Deux refus automatiques ont été étudiés et écartés pour l'instant. Un `validator`
  de la question `modules` ne voit pas l'ancienne réponse ; la lire par `_external_data` affiche un avertissement
  « File not found » à chaque rendu interne de Copier. Une migration « before » lancerait une commande shell à chaque
  mise à jour, sur des postes (Windows, TFVC) où rien n'est essayé. Limite assumée : une commande tapée sans l'option perd
  encore la modification, récupérable dans l'historique du gestionnaire de version.
- **`--prune` ne compare pas au contenu livré** (2026-12-26). Il garde un fichier dont la modification est en cours, pas
  celui dont la modification est déjà enregistrée : le contenu livré n'est pas connu du script, et la suppression reste
  annulable. La liste sans `--apply` invite à relire. La phrase « un fichier modifié est gardé » du CHANGELOG 3.0.0 était
  trop large ; elle est précisée dans la version suivante.
- **Version majeure** : la page change de forme, un projet neuf reçoit moins, l'agent demande une confirmation nouvelle
  (`workflow/agent-behavior`).

## Comportement attendu

- `aic.sh modules` liste les modules, leur état et les fichiers restés d'un module absent. Codes : 0 rien à faire ou fait,
  1 fichier gardé ou suppression refusée, 2 mauvais usage ou liste illisible.
- `aic.sh knowledge`, `dev`, `onboard`, `pilot` et `dev-plan` sans leur module sortent en 2 avec la façon de l'ajouter.
- Sans le module `procedures`, `aic.sh init` et `aic.sh frame` proposent les commandes du noyau, pas les skills `aic-*`.
  Sans le module `lots`, le rappel de tour ne propose pas `aic-dev`.
- La page ne cite, dans sa dernière section, que les fichiers des modules installés.

## Contrats

- Réponse Copier `modules` : liste parmi `regles`, `contrats`, `procedures`, `relectures`, `inter-depots`, `lots`.
- `.ai/modules.tsv` : lignes `module <nom> <installe|absent> <demande> <libellé>` et `chemin <nom> <fichier>`, séparées par
  des tabulations.
- `_vcs.sh` : `module_installed <nom> [racine]`.
- `check-shims.sh` : la page, jusqu'à « À lire seulement si la tâche le demande », tient en 520 mots.

## Validation

- `tests/unit/test-noyau-et-modules.sh` : noyau seul, chaque dépendance, mise à jour depuis la v2.1.1, retrait sous Git,
  retrait sous TFVC avec un `tf` simulé. La procédure TFVC de `docs/upgrading.md` y est jouée telle qu'écrite : chaque
  fichier modifié ou nouveau finit en attente. Depuis le 2026-12-26 : aucun outil absent conseillé dans le noyau seul,
  retrait puis remise d'un module dont le projet a modifié un fichier (`.rej` gardé), liste abîmée refusée. Sans
  l'étiquette `v2.1.1`, le test saute la mise à jour et TFVC et l'annonce par « PASS partiel ».
- `tests/unit/test-surface-manifest.sh`, `check-dogfood-drift.sh`, `aic.sh ship`.
- Essai sur une copie d'un projet réel en v2.1.1 : mise à jour complète sans `.rej`, puis noyau seul, contrôles bloquants
  réussis dans les deux cas.

## Déploiement / rollback

- Migration progressive : mise à jour d'abord, choix des modules ensuite, dans deux commits.
- Plan de rollback : annuler le commit ; un module se remet en changeant la réponse `modules`.
- Vérifications : `aic.sh modules`, `check-shims.sh`, `aic.sh ship`.

## Risques

- La mesure porte sur huit demandes et un seul modèle : un signal, pas une preuve.
- Non essayés : vrai serveur TFVC, Windows, session d'agent réelle sur la page finale.

## Cross-refs

- `core/template-engine` porte `copier.yml` ; `core/dogfood-runtime-sync` rend ce dépôt avec tous les modules.
- `core/vcs-provider-abstraction` porte `_vcs.sh` ; `quality/review-evidence-gate` porte l'état `sans-module`.

## Historique / décisions

Voir le [journal](noyau-et-modules.worklog.md).
