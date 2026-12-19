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
status: active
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
  - template/.ai/scripts/knowledge.sh.jinja
  - template/.ai/scripts/_lib.sh.jinja
  - template/.ai/scripts/stop-doc-gate.sh.jinja
  - template/.ai/scripts/check-commit-features.sh.jinja
  - template/.ai/schema/feature.schema.json
  - template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja
  - template/.ai/workflows/business-knowledge.md.jinja
  - template/.ai/workflows/feature-new.md.jinja
  - template/.ai/workflows/feature-update.md.jinja
  - template/.ai/workflows/feature-done.md.jinja
  - template/.ai/workflows/feature-resume.md.jinja
  - template/.ai/workflows/quality-gate.md.jinja
  - template/.ai/workflows/document-feature.md.jinja
  - template/.ai/workflows/dev-plan.md.jinja
  - tests/unit/test-rule-declaration.sh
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
  step: "développement du lot terminé le 2026-12-18 sur la branche feat/rangement-regles-metier-et-decisions, en attente de revue et de relecture par Huy"
  blockers: []
  resume_hint: "Faire relire la branche, faire confirmer par Huy les décisions de mise en œuvre du 2026-12-18, puis seulement décider de la version et de la diffusion."
  updated: "2026-12-18"
---

# Déclarer les règles métier d'une fiche de fonction et ranger chaque contenu à sa place

## Résumé

Deux sujets, un seul lot, un seul objectif : chaque contenu a une seule place, vérifiée à la création et à la clôture d'une fiche. D'un côté, une fiche de fonction déclare dans son en-tête les règles métier qu'elle applique, qu'elle propose de changer, ou qu'elle n'en a aucune. De l'autre, on range : la règle vit dans sa référence, le raisonnement dans le journal, le texte du ticket dans son outil, et les décisions numérotées disparaissent de la fiche une fois le travail clos. Le cadrage est développé dans ce lot : voir « Décisions de mise en œuvre » pour les choix faits au développement.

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

- Contrôle (réalisé ailleurs que prévu, voir « Décisions de mise en œuvre ») : `knowledge.sh check-links --declaration`, appelé par la fin de tour, le commit Git et la clôture, et non `check-features.sh` ; surface d'appel à la clôture : `feature-done` et la gate (`check-feature-docs.sh --strict` ciblé, déjà bloquant sur la fiche fermée : `.docs/features/quality/gate-strict-perimeter.md:71`).
- Champ « aucune règle métier » : nom proposé `external_refs.knowledge_none`, forme d'une phrase de motif, de type chaîne, entre guillemets. Correction du cadrage : `knowledge_not_copy` porte une liste de liens, pas un motif ; l'analogie ne vaut que pour le fait que le schéma accepte des clés libres sous `external_refs`. Le schéma accepte déjà des clés libres sous `external_refs` (`.ai/schema/feature.schema.json:109`).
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

## Décisions de mise en œuvre

Choix faits au développement par la session de pilotage le 2026-12-18, sur recommandation de l'instruction du lot. Ce ne sont pas des décisions de Huy : elles sont à confirmer par lui. Elles lèvent les points ouverts du cadrage.

- **Interrupteur par dépôt.** `knowledge.rule_declaration` (configuration projet ou `AI_CONTEXT_KNOWLEDGE_RULE_DECLARATION`), exigence active par défaut ; `off` dispense un dépôt dont les fiches ne portent pas de règle métier. Ce dépôt (`ai_context`) le pose à `off` dans `.ai/project/config.yml`.
- **Champ.** `external_refs.knowledge_none` : un motif en une phrase, entre guillemets (chaîne, pas liste). Combiné avec un lien de règle, il est refusé. Il ne produit aucune ligne de règle dans l'index ni la recherche (test dédié). Le schéma l'accepte comme clé facultative ; la liste des champs obligatoires est inchangée.
- **Où vit le contrôle.** Dans `knowledge.sh` (`check-links --declaration`), pas dans `check-features.sh` ni `check-feature-docs.sh` : ces deux contrôles portent sur tout le dépôt, y compris les fiches closes sans déclaration, et auraient bloqué les fiches existantes (critère 7). `test-knowledge-neighbor-repos.sh` exige d'ailleurs que `check-features` reste non bloquant sur un lien mal formé.
- **Quand il refuse.** À la fin de tour de l'agent (hook d'arrêt), au commit Git (hook `commit-msg`, lot indexé, jamais pendant une fusion, un cherry-pick, un revert ou un rebase) et à la clôture, par l'appel explicite de `feature-done` seul. Pas en CI, pas à la gate qualité ni au contrôle de livraison (`aic-ship`).
- **Reconnaître une fiche nouvelle.** Git : fichier ajouté (état `A` ou non suivi). Hors gestion de version : fiche absente de la baseline des empreintes. TFVC : l'état d'un fichier ne se lit pas sans libellé (règle de conception de `_vcs.sh`), donc le gabarit pose `knowledge_none: ""` ; une fiche qui garde cette réponse vide est refusée, où qu'elle soit modifiée, et la clôture reste le dernier garde-fou.
- **Conception du verdict (reprise après deux revues bloquantes).** Le verdict est le code de retour de `check-links --declaration` : 0 conforme, 10 non conforme, 11 contrôle impossible ; les hooks décident sur le code, jamais sur un texte de la sortie, donc aucune donnée d'une fiche (lien, motif) n'y pèse. Fermé en cas de doute : toute lecture en échec (chemins ajoutés ou modifiés, index, git, fiche, configuration) donne 11, qui bloque avec la cause nommée ; aucune liste vide par défaut. Au commit Git, le contrôle juge ce que le commit enregistre : les fiches du lot sont lues dans l'index (`git show ":./<chemin>"`) et l'existence d'une fiche locale citée se lit dans l'index (`git ls-files --cached`, qui distingue une absence d'une erreur, là où `git cat-file -e` ne le fait pas) ; seules les fiches du lot sont lues, l'index des fiches du dépôt n'est pas reconstruit. Règle générale du commit sous git : tout ce qui appartient au dépôt courant et sert au verdict est lu dans le contenu préparé pour le commit (fiches suivies par Git, références locales, configuration y compris `features.vcs_tracked` qui choisit la source des fiches, règles du hub du dépôt courant même sans fichier suivi) ; un fichier de configuration non suivi par Git est lu sur le disque ; des fiches non suivies par Git sont jugées sur leurs fichiers de travail comparés à la baseline ; seuls restent lus sur le disque le hub extérieur au dépôt, les dépôts voisins et le fichier de voisins du poste. À la fin de tour, la version de travail fait foi. La clôture n'est jamais devinée : seul l'appel explicite `--declaration <scope/id>` de `feature-done` l'exige. Une fiche `done` retouchée ne déclenche rien, ni aux hooks, ni à la gate qualité, ni à `aic-ship` (la gate ne sait pas distinguer clôture et retouche, elle ne porte donc pas l'exigence). Limite assumée : une clôture faite hors `feature-done` n'est pas contrôlée.
- **Fiches concernées.** Le type `feature` seulement ; les références, contrats et workflows ne déclarent rien.
- **Lien cassé.** Contrôlé dans le même passage, pour les fiches du changement seulement : lien mal formé, fiche locale absente ou règle du hub (`knowledge://`) absente bloquent ; dépôt voisin sans chemin ou illisible reste informatif. Les fiches héritées hors changement ne sont jamais touchées. `knowledge.links_strict` est inchangé.
- **Proposition vers une référence à créer.** Un lien `knowledge_proposes` vers une fiche absente d'un dépôt voisin lisible est accepté (message « à créer ») si ce dépôt figure dans `knowledge.reference_repos` ; il bloque à la clôture (message « reste absente »). Le guide `business-knowledge` et le cadrage `aic-frame`, qui disaient « la référence d'abord », sont corrigés pour décrire l'exception du dépôt de cadrage.
- **Décisions numérotées à la clôture.** Règle d'écriture et constat de revue, sans script ; la procédure `feature-done` ajoute l'entrée de journal « Décisions retirées de la fiche » avant le scellement. La rubrique « Décisions » reste obligatoire : elle dit en phrases les choix durables avec un renvoi vers le journal.
- **Longueur des champs d'en-tête.** Règle de rédaction (une phrase, environ 200 caractères) et constat de revue ; aucun contrôle ni seuil.
- **Lecture du journal.** `feature-resume` et `feature-done` lisent la dernière entrée ; le reste se cherche.
- **Version.** MINOR (ajout rétro-compatible, défaut sûr par dépôt) ; ni étiquette ni diffusion dans ce lot.

### Justification de l'extension de `knowledge.sh`

Contrainte du moratoire (`CONTRIBUTING.md:55-80`). Besoin : refuser une fiche de fonction créée ou close sans réponse sur ses règles métier, et un lien cassé dans le changement. Alternatives écartées : `check-features.sh` (bloquerait tout le dépôt, voir ci-dessus) ; `check-feature-docs.sh` (même raison : il bloque tout le dépôt dès qu'une fiche est `done`) ; un nouveau script (un bash de plus, sans lecture d'index ni de voisins). `knowledge.sh` lit déjà l'index des fiches, les liens, les dépôts voisins et `knowledge.reference_repos` : l'ajout est une option de `check-links`, sans nouveau fichier. Le contrôle reste une présence de champ et un lien lu, pas une analyse de texte (`workflow/feature-granularity`).

## Limites connues

Constats de la sixième et dernière revue adverse du lot (codex, verdict bloquant, delta `origin/main` vers `24beb0a1`), **non corrigés** : ils restent ouverts et ne sont pas présentés comme résolus.

- **Une erreur de lecture du réglage `features.vcs_tracked` supprime le contrôle des fiches non suivies par Git.** `features_vcs_tracked` (`_lib.sh:2313`) lit sa valeur sans vérifier la lecture ; une lecture qui échoue donne une valeur vide, lue comme « fiches suivies par Git », et les fiches ignorées par Git échappent à la comparaison des empreintes (verdict 0 au lieu de 10, avec ou sans `--staged`). Lecture du développeur : défaut de conception réel (trois états à distinguer : suivies, non suivies, lecture impossible), mais déclenché seulement par une panne provoquée (fichier de configuration devenu illisible, outil de lecture en échec), pas par un usage normal. Correction attendue par la revue : propager un état « lecture impossible » jusqu'au code 11, y compris dans les conditions de déclenchement des hooks, avec un test d'injection de l'échec sur un dépôt contenant une fiche nouvelle ignorée.
- **L'option `--hub` est acceptée mais ignorée avec `--declaration`.** Sa valeur n'est pas transmise au contrôle de déclaration, qui reprend le hub par défaut ou `AI_CONTEXT_KNOWLEDGE_HUB` : les liens `knowledge://` sont vérifiés dans un autre hub que celui demandé (10 avec `--hub` seul pour une règle existante dans le hub choisi, 0 avec la variable d'environnement). Lecture du développeur : défaut réel et atteignable en usage normal, mais seulement quand quelqu'un passe `--hub` à la main à la commande de déclaration ; les hooks et `feature-done` ne passent jamais cette option (ils s'appuient sur la variable ou le hub du dépôt), donc aucun contrôle automatique n'est faussé. Correction attendue par la revue : transmettre le hub sélectionné, l'option primant sur la variable, avec un test à deux hubs.
- Autres limites déjà écrites ailleurs et inchangées : une clôture faite hors `feature-done` n'est pas contrôlée ; l'état « créé » sous TFVC se limite au marqueur de baseline ; la fin de tour ne s'exécute pas sans gestion de version ; `test-dev-batch` est apparu rouge dans deux passes sur trois de la suite complète (vert seul à chaque rejeu, vert en huit exemplaires parallèles sur la branche comme sur `origin/main`), cause non établie.

## Risques

- **Fausse déclaration « aucune règle métier ».** Non vérifiable par script ; constat de revue.
- **Fiche ancienne qu'on clôt.** Elle est refusée sans déclaration ; voulu, et c'est ce que prépare le chantier de reprise.
- **Fiche TFVC retouchée dont la réponse est restée vide.** Détectée par le marqueur du gabarit seulement ; une fiche écrite sans gabarit passe jusqu'à sa clôture.
- **Clôture hors `feature-done`.** Une fiche passée en `status: done` à la main n'est contrôlée par aucun hook ni par la gate.
- **Hooks Git non activés sur un poste.** Le contrôle reste à la fin de tour et à la clôture.
- **Fiche de dépôt consommateur à reprendre.** Chantier hors périmètre ; aucun contrôle de reprise de campagne n'est ajouté.

## Cross-refs

- `workflow/knowledge-business-rule-links` : ce lot la fait évoluer. Elle écrivait « aucun contrôle n'en exige » (ligne 182) et « aucun champ obligatoire » (ligne 89) ; le contrôle devient exigé à la création et à la clôture, sans rendre le champ obligatoire dans le schéma.
- `workflow/decision-trace-format` : la ligne « Décision » du journal reste la forme des décisions de l'agent ; le journal y garde aussi les numéros retirés des fiches.
- `workflow/feature-granularity` : même esprit, une règle écrite avant un contrôle ; ici le contrôle est volontairement minimal.
- `core/feature-mesh` : l'en-tête et ses outils de lecture (index, recherche) portent la déclaration.
- `quality/gate-strict-perimeter` : le contrôle de clôture s'appuie sur le check ciblé de la fiche fermée, non sur l'état du dépôt.

## Historique / décisions

- 2026-12-17 — Incident de cadrage dans `bob-cadrage` : trois fiches de fonction sans règle nommée. Origine de ce cadrage.
- 2026-12-18 — Développement du lot sur la branche `feat/rangement-regles-metier-et-decisions`, sans étiquette ni diffusion ; décisions de mise en œuvre prises par la session de pilotage, à confirmer par Huy.
- 2026-12-18 — Cadrage rédigé en brouillon à la demande de Huy, avec ses onze décisions. Faits cités relus dans ce dépôt ; les mesures de BOB V2 et BOB V3 sont reprises du constat initial.
- 2026-12-19 (traversée par `core/rule-reference-search`, références des dépôts déclarés) : les fonctions de lecture de `knowledge.reference_repos` et des voisins passent de `knowledge.sh` à `_knowledge.sh` ; contrôle de déclaration inchangé, `test-rule-declaration.sh` vert.
- 2026-12-19 (traversée par `workflow/knowledge-business-rule-links`, recherche dans les autres dépôts) : le guide renvoie à `features-search.sh` ; déclaration des règles métier inchangée.
- 2026-12-19 (traversée par `core/rule-reference-search`, classement de `--rules`) : deux mentions de l'ordre des références corrigées dans le guide ; déclaration des règles métier inchangée.
