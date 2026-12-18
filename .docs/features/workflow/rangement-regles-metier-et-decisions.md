---
id: rangement-regles-metier-et-decisions
scope: workflow
title: Déclarer les règles métier d'une fiche de fonction et ranger chaque contenu à sa place
keywords:
  - fiche de fonction sans règle métier nommée
  - déclarer aucune règle métier
  - règle métier recopiée dans la fiche de fonction
  - décisions numérotées qui alourdissent la fiche
  - fiche de ticket qui recopie le texte du ticket
  - reprise qui lit le journal en entier
  - blocage à la création et à la clôture d'une fiche
  - lien vers une référence inexistante
status: draft
type: feature
description: "Cadrage : une fiche de fonction déclare dans son en-tête les règles métier qu'elle applique, propose de changer ou n'a pas, vérifié à la création et à la clôture ; chaque contenu a une seule place (la fiche dit le vrai d'aujourd'hui, le journal dit comment on y est arrivé)."
depends_on:
  - workflow/knowledge-business-rule-links
  - workflow/decision-trace-format
  - workflow/feature-granularity
  - core/feature-mesh
  - quality/gate-strict-perimeter
touches:
  - .docs/features/workflow/rangement-regles-metier-et-decisions.md
  - .docs/features/workflow/rangement-regles-metier-et-decisions.worklog.md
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
  phase: spec
  step: "cadrage rédigé le 2026-12-18, en attente de relecture par son auteur ; aucun développement lancé"
  blockers: []
  resume_hint: "Relire la fiche, trancher les points ouverts (rubrique Risques), puis seulement planifier le développement."
  updated: "2026-12-18"
---

# Déclarer les règles métier d'une fiche de fonction et ranger chaque contenu à sa place

## Résumé

Deux sujets, un seul lot, un seul objectif : chaque contenu a une seule place, vérifiée à la création et à la clôture d'une fiche. D'un côté, une fiche de fonction déclare dans son en-tête les règles métier qu'elle applique, qu'elle propose de changer, ou qu'elle n'en a aucune. De l'autre, on range : la règle vit dans sa référence, le raisonnement dans le journal, le texte du ticket dans son outil, et les décisions numérotées disparaissent de la fiche une fois le travail clos. Ce document est un cadrage : il ne change aucun script, gabarit ni procédure.

## Objectif

Le 2026-12-17, un agent a cadré un ticket dans `bob-cadrage` et créé trois fiches de fonction (bouton d'état de la double authentification dans l'en-tête de BOB V2). Il n'a nommé aucune règle métier ni cherché leur référence, puis a affirmé deux fois que les règles allaient dans la fiche de fonction. Rien dans le modèle ne l'a arrêté.

Pourquoi rien ne l'arrête (constats relus dans ce dépôt) :

- Le guide demande de nommer les règles et de lier leur référence au cadrage (`template/.ai/workflows/business-knowledge.md.jinja:93-96`), mais c'est une consigne. `check-features` ignore une fiche sans lien (`template/.ai/scripts/check-features.sh.jinja:482-485`) et la fiche `workflow/knowledge-business-rule-links` l'écrit : « aucun contrôle n'en exige » (`.docs/features/workflow/knowledge-business-rule-links.md:182`).
- Le gabarit n'a qu'un commentaire d'en-tête (`template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja:28-29`) ; `feature-new` renvoie au guide en une ligne, en phase d'écriture (`.ai/workflows/feature-new.md:69`), donc après le cadrage.
- Les fiches grossissent sans plafond. Mesures du 2026-12-18 dans `bob-cadrage` (relues) : 221 fiches dont 6 de plus de 1000 lignes (maximum 3994, `authentification-unifiee-v2-v3-service-connexion.md`) ; les 64 fiches de ticket sont de type `feature` et aucune ne porte un lien de règle. Reprises du constat initial, non relues ici : BOB V2 744 fiches dont 1 de plus de 1000 lignes, BOB V3 464 dont 0 ; la part de 70 % de décisions numérotées dans la fiche de 3994 lignes ; la lecture de cette fiche à 100 000 - 130 000 jetons ; la part de 78 % de texte de ticket recopié dans la fiche de 1505 lignes (`wi-28265.md`). Relu pour la fiche de 3994 lignes : 101 décisions numérotées distinctes, en-tête de 73 lignes et d'environ 22 900 caractères, alors que l'extrait injecté est coupé à 3000 (`template/.ai/scripts/features-for-path.sh.jinja:22` et `:98`).
- La reprise lit tout : `feature-resume` demande la fiche et le journal « en entier » (`template/.ai/workflows/feature-resume.md.jinja:26-27`), en tension avec « borner une sortie » (`template/.ai/reminder.md.jinja:21`).

## Périmètre

### Inclus

- La déclaration des règles métier dans l'en-tête des fiches de fonction (fiches de ticket d'un dépôt de cadrage comprises) et son contrôle à la création et à la clôture.
- Le rangement : principe, rôle du journal, cycle des décisions numérotées, longueur des champs d'en-tête, reprise bornée.
- Les rappels écrits dans `feature-new` (phase de cadrage) et dans les procédures de cadrage de ticket d'un dépôt consommateur.

### Hors périmètre

- La reprise des fiches existantes (fiches longues, fiches closes sans déclaration) : chantier à part. Exigence de Huy pour ce chantier : la campagne de reprise ne doit pas être ralentie par les contrôles du travail courant. Piste à instruire : un régime de campagne activé explicitement, sur une liste de fiches nommées, tracé, avec relecture et commit par famille de fiches (guide, « Campagne de reprise d'une famille », `business-knowledge.md.jinja:912`).
- Toute vérification automatique qu'une déclaration « aucune règle métier » est juste.
- Un avertissement ou un seuil de taille de fiche.
- Le contrôle de fraîcheur des fiches.
- Tout rappel dans `reminder.md`.

## Invariants

- La fiche dit ce qui est vrai aujourd'hui ; le journal dit comment on y est arrivé.
- Une règle métier a une seule place : sa fiche de référence, dans le dépôt dont le code la porte. La fiche de fonction garde le lien et au plus le nom.
- Le contrôle prouve qu'on a répondu, pas qu'on a bien répondu : limite assumée.
- Une simple retouche d'une fiche ne déclenche jamais l'obligation de déclarer.
- Aucun champ du schéma n'est ajouté à la liste des champs obligatoires (`.ai/schema/feature.schema.json:8`).

## Décisions

Décisions de Huy du 2026-12-18, consignées telles quelles. Un seul lot, parce que les deux sujets ont le même objectif.

1. **Déclarer.** Une fiche de fonction déclare dans son en-tête les règles métier qu'elle applique (`knowledge_applies`), qu'elle propose de changer (`knowledge_proposes`), ou qu'elle n'en a aucune, par un nouveau champ facultatif dédié (nom à proposer ; précédent `knowledge_not_copy`). Huy a préféré l'en-tête à une rubrique du corps : les liens y sont déjà et les outils les lisent. La liste des champs obligatoires du schéma n'est pas touchée ; c'est le contrôle qui exige l'une des trois réponses.
2. **Fiches concernées.** Les fiches de fonction, fiches de ticket d'un dépôt de cadrage comprises. Un ticket qui pose une règle nouvelle ou en change une la déclare comme proposition ; la référence est créée ensuite dans le dépôt qui porte le code, avant le développement.
3. **Moment du blocage.** À la création d'une fiche et à sa clôture. Jamais sur une simple retouche : une ligne de trace dans une fiche voisine ne doit pas forcer une déclaration faite à la hâte.
4. **Lien cassé.** Un lien vers une référence inexistante ou mal formée devient bloquant (aujourd'hui avertissement).
5. **Déclaration « aucune règle métier ».** Vérifiée par la relecture du lot. Limite assumée : le contrôle prouve qu'on a répondu, pas qu'on a bien répondu.
6. **Ranger.** La fiche dit ce qui est vrai aujourd'hui ; le journal dit comment on y est arrivé. Une règle métier vit dans sa fiche de référence et n'est pas recopiée dans la fiche de fonction, qui garde le lien et au plus son nom. Le raisonnement (options écartées, raison d'un choix) va au journal. Le texte d'un outil externe (ticket) est remplacé par un lien. Les champs d'en-tête restent courts : l'état d'avancement détaillé va au journal.
7. **Cycle des décisions numérotées.** Elles sont utiles pendant le cadrage et vivent alors dans la fiche. À la fin du cadrage de chaque lot, avant le développement, les règles métier sortent en fiches de référence validées, et chaque numéro concerné devient une ligne de renvoi. À la clôture, les numéros disparaissent de la fiche ; le journal les garde pour retrouver un ancien renvoi. Huy proposait d'abord de ranger « une fois développé » ; il a retenu « fin du cadrage » parce que la référence fait foi pendant le développement.
8. **Journal conservé, un seul rôle.** Mémoire du raisonnement, consultée par recherche. La reprise lit la fiche et la dernière entrée du journal, plus le journal entier.
9. **Rappels écrits.** L'étape « nommer les règles et chercher leur référence » remonte à la phase de cadrage de `feature-new` ; les procédures de cadrage de ticket propres à un dépôt consommateur l'ajoutent ; rien dans `reminder.md` (coût sur chaque message). Contrainte : renvoi court, sans recopier le guide (`tests/unit/test-business-knowledge-pointers.sh:319-327`).
10. **Pas d'avertissement ni de seuil de taille.** Raison de Huy : une fiche déjà épurée qui reste longue justifie sa taille par la complexité de ses règles.
11. **Contrôle de fraîcheur non touché.** Raison de Huy : il est obligatoire, c'est la force du modèle (documentation d'abord).

## Comportement attendu

- Création d'une fiche de fonction sans aucune des trois réponses : refusée, avec un message qui nomme les trois réponses possibles. Avec `aucune règle métier` déclarée : acceptée ; la relecture du lot juge si c'est juste.
- Retouche d'une fiche existante sans déclaration : acceptée.
- Clôture (`status: done`) sans déclaration : refusée. Une fiche close ne porte plus aucun numéro de décision : ils sont dans le journal, remplacés dans la fiche par des renvois vers les références.
- Lien vers une référence absente ou mal formé : refusé, aussi sur une fiche retouchée seulement (décision 4 ; périmètre exact à instruire, voir Risques).
- Cadrage d'un ticket : l'agent nomme les règles et cherche leur référence avant de proposer les fiches ; une règle nouvelle ou changée est déclarée en proposition, la référence est créée dans le dépôt de code avant le développement.
- Reprise d'une fiche : lecture de la fiche et de la dernière entrée du journal ; le reste du journal se cherche.

## Contrats

Surfaces probables du développement, à confirmer au plan (aucune n'est modifiée par ce cadrage) :

- Contrôle : `check-features.sh` (et son miroir de modèle) pour la présence de l'une des trois réponses et pour le lien cassé ; surface d'appel à la clôture : `feature-done` et la gate (`check-feature-docs.sh --strict` ciblé, déjà bloquant sur la fiche fermée : `.docs/features/quality/gate-strict-perimeter.md:71`).
- Champ « aucune règle métier » : nom proposé `external_refs.knowledge_none`, forme d'une phrase de motif, par analogie avec `knowledge_not_copy`. Le schéma accepte déjà des clés libres sous `external_refs` (`.ai/schema/feature.schema.json:109`).
- Gabarit de fiche : le commentaire d'en-tête devient la déclaration attendue ; les guides de rangement vont dans `business-knowledge` sans être recopiés.
- Procédures : `feature-new` (phase de cadrage), `feature-resume` (lecture bornée du journal), `feature-update` et `feature-done` (cycle des numéros), procédures de cadrage de ticket des dépôts consommateurs (par exemple le skill `cadrage-ticket` de `bob-cadrage`).
- Tests à toucher ou ajouter : `test-business-knowledge-pointers.sh` (renvoi sans recopie), `test-features-search-rules.sh:66-84` et `test-knowledge-neighbor-repos.sh:277` (une fiche sans lien ne produit aucune ligne de règle).

## Validation

Critères de réussite, chacun vérifiable par un cas de test sur un dépôt de démonstration :

1. Une fiche de fonction créée sans déclaration est refusée.
2. La même fiche avec la déclaration « aucune règle métier » passe.
3. Une fiche existante retouchée sans déclaration passe.
4. Une clôture sans déclaration est refusée.
5. Un lien vers une référence absente ou mal formé est refusé.
6. La procédure de reprise ne demande plus le journal entier, seulement sa dernière entrée.
7. Aucune fiche existante d'un dépôt consommateur n'est bloquée par la simple mise à jour du modèle.
8. Les tests existants cités en Contrats restent verts, et le renvoi ajouté ne recopie pas le guide.

Preuve attendue pour clore : ces huit cas rejoués, la note de migration écrite, la justification de l'extension de `check-features` rédigée (voir Risques).

## Risques

Points ouverts, non tranchés, à instruire au développement :

- **Champ « aucune règle métier ».** Nom et forme exacts, et son effet sur l'index et la recherche : une fiche sans lien ne doit produire aucune ligne de règle (tests cités en Contrats).
- **Fiche nouvelle.** Comment le contrôle reconnaît une fiche nouvellement créée, y compris sous TFVC et hors gestion de version (`.docs/features/core/features-out-of-vcs.md`).
- **Proposition vers une référence pas encore créée** (cas du ticket) face au lien cassé devenu bloquant : quel lien est accepté tant que la référence n'existe pas.
- **Lien cassé : quel contrôle.** Aujourd'hui le lien mal formé n'est qu'un avertissement de `check-features` (`check-features.sh.jinja:480`) et le lien vers une référence absente n'est bloquant que si `knowledge.links_strict` vaut `true` (`template/.ai/scripts/knowledge.sh.jinja:1033`, défaut informatif). À décider : rendre bloquant dans `check-features`, dans `check-links --gate`, ou dans les deux.
- **Décisions de mise en œuvre à la clôture.** La rubrique « Décisions » est obligatoire et non vide (`template/.ai/scripts/check-feature-docs.sh.jinja:124-133` et `:192-194`) ; que devient-elle quand les numéros disparaissent et que les règles sont sorties ? Par exemple une phrase de renvoi vers le journal.
- **Compatibilité avec deux fiches.** `workflow/decision-trace-format` écarte un registre de décisions séparé (`.docs/features/workflow/decision-trace-format.md:83`) : ici le journal garde les numéros, ce n'est pas un registre, à confirmer. `workflow/feature-granularity` pose « ne pas ajouter de contrôle fragile » (`.docs/features/workflow/feature-granularity.md:74`) : le contrôle doit rester une présence de champ, pas une analyse de texte.
- **Moratoire du moteur bash.** Étendre `check-features.sh` exige une justification écrite dans la fiche, et un bash de plus doit être justifié (`CONTRIBUTING.md:55-80`). À rédiger au développement, avec le niveau de version (hypothèse : MINOR, ajout rétro-compatible à défaut sûr, `CONTRIBUTING.md:82-130`) et la note de migration.
- **Longueur des champs d'en-tête.** Règle de rédaction seule, ou contrôle ; la décision 10 écarte un seuil de taille de fiche, pas forcément de champ.
- **Dépôt qui outille un autre sujet que le métier.** Les fiches d'`ai_context` décrivent l'outil, pas des règles métier : à décider si elles déclarent « aucune règle métier » ou si le contrôle s'applique par dépôt.
- **Fiche ancienne qu'on clôt.** Elle sera refusée sans déclaration ; c'est voulu, et c'est ce que prépare le chantier de reprise.

## Cross-refs

- `workflow/knowledge-business-rule-links` : ce cadrage la fait évoluer. Elle écrit « aucun contrôle n'en exige » (ligne 182) et « aucun champ obligatoire » (ligne 89) ; le contrôle devient exigé à la création et à la clôture, sans rendre le champ obligatoire dans le schéma.
- `workflow/decision-trace-format` : la ligne « Décision » du journal reste la forme des décisions de l'agent ; le journal y garde aussi les numéros retirés des fiches.
- `workflow/feature-granularity` : même esprit, une règle écrite avant un contrôle ; ici le contrôle est volontairement minimal.
- `core/feature-mesh` : l'en-tête et ses outils de lecture (index, recherche) portent la déclaration.
- `quality/gate-strict-perimeter` : le contrôle de clôture s'appuie sur le check ciblé de la fiche fermée, non sur l'état du dépôt.

## Historique / décisions

- 2026-12-17 — Incident de cadrage dans `bob-cadrage` : trois fiches de fonction sans règle nommée. Origine de ce cadrage.
- 2026-12-18 — Cadrage rédigé en brouillon à la demande de Huy, avec ses onze décisions. Faits cités relus dans ce dépôt ; les mesures de BOB V2 et BOB V3 sont reprises du constat initial.
