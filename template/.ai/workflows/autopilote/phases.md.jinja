# Autopilote — les phases

Les phases réutilisent les procédures du cadre. L'autopilote n'ajoute aucun document parallèle : les spécifications et le cahier des charges sont les fiches, le planning est le plan du chantier, le suivi est le compte rendu du chantier.

| Phase | Qui | Produit | Porte de sortie |
|---|---|---|---|
| P0 Mandat et préflight | Orchestrateur, un agent court | Mandat, registre | Préflight sans refus |
| P1 Cadrage | Chef de cadrage | Fiches, références de règles, décisions, pré-mortem | Fiches prêtes, revue adverse, revue de cap |
| P2 Arbitrages | Celui qui porte la question | Décisions en six lignes | Voir `arbitrage.md` |
| P3 Plan et planning | Chef de chantier | Lots, couverture, vagues | Plan vérifié, dans l'allocation |
| P4 Développement | Chef de chantier, exécutants | Une PR en brouillon par lot | Compte rendu de chantier sans erreur |
| P5 Recette d'ensemble | Recetteur | Constat sur l'assemblage | Suite complète verte, scénarios passés |
| P6 Déploiement | Chef de déploiement | Répétition, mode d'emploi, gestes de l'humain | Répétition réussie, ou raison écrite |
| P7 Bilan | Orchestrateur | Bilan | Revue d'ensemble de la vigie |

## Enchaînement

| Phase close | Condition | Suite |
|---|---|---|
| P0 | Préflight sans refus | P1 |
| P1 | Porte passée, vigie « continuer », conditions du développement réunies | P3 |
| P1 | Porte passée, mais une condition du développement manque, ou la mission a créé ou modifié une fiche de la tranche | P7 : la mission s'arrête au cadrage et propose la suite |
| P1 | Porte non passée après une ronde de correction | Vigie : réduire à la tranche prête, ou suspendre |
| P3 | Chantier bloqué avant le plan : suite complète non verte, ou condition refusée | P7 : la mission s'arrête au cadrage et propose la suite |
| P3 | Plan dans l'allocation | P4, dans la même sous-session |
| P3 | Plan hors allocation | Vigie : réduire à une première tranche |
| P4 | Au moins un lot livré | P5 |
| P4 | Aucun lot livré | P7 |
| P5 | Porte passée | P6 si le mandat prévoit de faire tourner quelque chose, sinon P7 |
| P5 | Régression ou conflit d'assemblage | Un chantier correctif, une seule fois, si le budget le permet ; puis P5 ; sinon P7 |
| P6 | Dans tous les cas | P7 |

P2 n'est pas une étape : elle s'ouvre partout où une question se pose. P1 n'est jamais sautée.

## P0 — Mandat et préflight

Le préflight est confié à un agent court en lecture seule : il ne lance que git et des scripts du cadre, aucun test, et n'écrit aucun fichier suivi. Il rend trois choses.

**1. Une ligne par contrôle** : `ok`, `manque réparable` ou `refus`. Les contrôles se suivent dans l'ordre du tableau, et le premier refus arrête le préflight. Les quatre premiers n'emploient que git : aucun script du dépôt ne tourne avant que le point de départ soit vérifié. Aucun test ne tourne au préflight : la suite complète est lancée au début du développement, dans une sous-session (P3).

| Contrôle | Commande ou constat |
|---|---|
| Dépôt propre, branche de pilotage connue, dépôt distant joignable | `git status --short`, `git ls-remote` |
| Branche par défaut | `git ls-remote --symref origin HEAD` ; si les mots de l'humain en nomment une autre, c'est la sienne |
| Point de départ fusionné par l'humain | `git fetch origin <branche par défaut>`, puis `git merge-base --is-ancestor HEAD origin/<branche par défaut>` : le commit de départ est sur la branche par défaut |
| Aucune mission déjà ouverte | Aucun registre à l'état « en cours » dans `<docs_root>/autopilote/`, sur aucune branche distante |
| Cadre en état | `bash .ai/scripts/doctor.sh` |
| Hôte capable de lancer un agent à contexte neuf | Outils réellement présents (`delegation.md`, § 1) |
| Branche par défaut protégée contre le push direct | Constat par l'interface du dépôt distant, sans rien tenter ; à défaut : « non vérifiée » |

- **Refus** (le lancement s'arrête, rien n'est écrit) : hôte incapable, dépôt avec des changements non commités, point de départ absent de la branche par défaut, mission déjà ouverte.
- **Point de départ refusé.** Une mission, même à blanc, ne part que d'un commit que l'humain a fusionné. Le geste lui est dit : fusionner d'abord sa branche, ou lancer depuis une session ouverte sur la branche par défaut.
- **Manque réparable** : un outil absent ou d'une mauvaise version (constaté : un `yq` qui n'est pas la version 4 fait échouer des contrôles sains). Le préflight le signale sans rien installer ; chaque session qui en a besoin l'installe dans un dossier temporaire, hors du dépôt (`garde-fous.md`, § 1). Si l'installation est refusée, la session écarte l'outil défectueux de son chemin de recherche et le dit dans chaque preuve.
- La protection de la branche par défaut n'est jamais un refus, mais son état est dit dans l'annonce ; « non vérifiée » y devient une réserve écrite (`garde-fous.md`, § 8).

**2. Les conditions du développement.** Sans elles, la mission se limite au cadrage.

| Condition | Commande ou constat |
|---|---|
| Accord « chantier autonome » | Les mots de l'humain dans le mandat |
| Option de chantier autonome allumée par l'humain | `bash .ai/scripts/aic.sh dev` la montre allumée ; aucun agent ne pose la variable (`garde-fous.md`, § 3) |
| Clés de livraison `delivery.pr_create_cmd` et `delivery.pr_draft: true` | `.ai/project/config.yml`, puis `.ai/config.yml` |
| Cadrage validé par l'humain | Chaque fiche de la tranche existe sur la branche par défaut et y est identique : `git diff --quiet origin/<branche par défaut> HEAD -- <chemin de la fiche>` |

**Cadrage validé par l'humain.** Le cadre lance un chantier après la validation du cadrage par l'humain (`.ai/workflows/dev-chantier.md`, « Un seul accord ») : ici, cette validation est la fusion des fiches sur la branche par défaut, faite par lui. Une fiche que la mission crée ou modifie n'est donc pas validée, quelle que soit la qualité du cadrage : la mission se limite au cadrage, et le bilan donne le geste (relire puis fusionner la PR de cadrage) et la phrase qui lance la mission de développement. Le préflight dit ce qu'il en est au départ ; le chef de cadrage le constate à la fin de P1 ; le chef de chantier le vérifie avant le plan.

La mission n'écrit jamais ces clés (`garde-fous.md`, § 2). Si elles manquent, les lignes à ajouter sont préparées dans la file de l'humain, selon le contrat de `.ai/workflows/dev.md` (variables `AIC_PR_BRANCH`, `AIC_PR_BASE`, `AIC_PR_TITLE`, `AIC_PR_BODY_FILE`).

**3. La portée de l'intention**, en dix lignes au plus, pour que l'orchestrateur choisisse la taille sans rien lire lui-même :

- les fiches déjà liées à l'intention (`bash .ai/scripts/features-search.sh -- <mots>`), leur phase, les blocages qui y sont écrits ;
- le nombre de puces de « Comportement attendu » et de « Validation » de ces fiches, ou une estimation dite comme telle s'il n'y a pas de fiche ;
- les règles métier qui restent à fixer ;
- s'il faudra faire tourner quelque chose, et où ;
- une proposition : « Fini quand » en une phrase, tranches si l'intention dépasse la taille S.

## P1 — Cadrage

Le chef de cadrage travaille sur la branche de mission. Aucun code. Un cadrage de conception (règles métier à fixer, plusieurs débats) se prévoit en deux sous-sessions dès l'allocation (`delegation.md`, § 6, « Session qui grossit »). Si les fiches existent et passent déjà la porte, il se borne à le prouver et à faire le pré-mortem, sans les modifier : une fiche modifiée n'est plus le cadrage que l'humain a validé, et le développement ne part pas dans cette mission (P0, « Cadrage validé par l'humain »).

1. **Chercher l'existant** : `bash .ai/scripts/features-search.sh -- <mots>`. Une fiche existante se reprend, elle ne se double pas.
2. **Choisir la procédure** : `aic-diagnose` si l'objectif est flou, `aic-frame` pour une feature, `aic-pilot` pour un paquet de sujets.
3. **Écrire les fiches** (`.ai/workflows/feature-new.md`). « Comportement attendu » et « Validation » sont en puces de premier niveau : ce sont les éléments que le plan devra couvrir. Dans une fiche existante, les invariants, les blocages et les décisions validées par l'humain ne sont ni retirés ni adoucis (`garde-fous.md`, § 2). Une fiche créée par la mission n'ouvre que son périmètre primaire : une fiche par périmètre (`garde-fous.md`, § 7).
4. **Règles métier nouvelles** : une référence par règle, selon `.ai/workflows/business-knowledge.md`, à l'état `draft` et `accuracy: to_validate`. Elle n'est jamais promue par la mission. Le code qui en dépend sort de la tranche, sauf accord « règles métier déléguées ».
5. **Questions ouvertes** : chacune est tranchée selon `arbitrage.md`, ou rangée dans la file de l'humain si elle est de niveau 3. Ce qui dépend d'une question rangée dans la file sort de la tranche.
6. **Pré-mortem** (`cap.md`, § 1).
7. **Tranches** : si l'intention dépasse la taille, proposer le découpage ; cette mission ne porte que la première tranche.
8. **Contrôles** : `bash .ai/scripts/check-features.sh`, `bash .ai/scripts/check-feature-docs.sh --strict <scope/id>` pour chaque fiche, index à jour, revue adverse du delta au niveau calculé (`bash .ai/scripts/review-level.sh`), une ronde de correction au plus puis une revue de vérification. Après un commit, la preuve de revue se contrôle avec ses deux bornes : `bash .ai/scripts/check-review-evidence.sh <scope/id> --base=<commit de départ> --head=HEAD --require-delta`.
9. **Commit et push** sur la branche de mission, puis PR en brouillon vers la branche par défaut ; sans commande de PR configurée, son ouverture entre dans la file de l'humain (`garde-fous.md`, § 1). L'ouverture de la PR est écrite dans l'ordre de mission initial : demandée après coup à une session déjà lancée, elle peut être refusée comme un message d'agent (constaté le 2026-12-10).

**Prêt à développer** quand, pour chaque fiche de la tranche : la phase est `spec` ; le contrôle strict est vert ; aucune question n'est sans décision ; rien dans la tranche ne dépend d'un acte de la file de l'humain, d'un blocage non levé ou d'une règle non validée (sauf accord exprès) ; la revue adverse ne laisse ni constat bloquant ni constat majeur ouvert ; la fiche est identique à celle de la branche par défaut (P0, « Cadrage validé par l'humain »). Une tranche dont une fiche vient d'être créée ou modifiée est prête à être relue par l'humain, pas à être développée.

Le compte rendu liste : les fiches, et pour chacune si elle est identique à celle de la branche par défaut (commande et résultat), les décisions (nombre, et où les lire), les règles à valider, les actes pour la file de l'humain, ce qui est sorti de la tranche et pourquoi, les signaux d'alerte du pré-mortem, les tranches proposées.

## P2 — Arbitrages

Voir `arbitrage.md`. Le débat se tient là où naît la question. Une question qui engage plusieurs phases, ou qu'une session ne peut pas faire plaider par des agents neufs, remonte à l'orchestrateur, qui ouvre une sous-session de débat.

## P3 — Plan et planning

Le chef de chantier suit `.ai/workflows/dev-plan.md`, « Option de chantier autonome », avec la branche de mission pour base. Il vérifie d'abord l'accord « chantier autonome » : les mots de l'humain dans la citation du mandat, la variable posée par l'humain, qu'il constate dans sa propre session sans jamais la poser (`garde-fous.md`, § 3), et le cadrage validé par l'humain : chaque fiche de la tranche est identique à celle de la branche par défaut (P0). Si l'un des trois manque, le chantier ne part pas.

1. Suite complète d'abord, depuis la branche de mission : `bash .ai/scripts/check-baseline-regression.sh --base=origin/<branche par défaut>`. Le résultat attendu est `BASELINE: ok` ; `skipped` n'est toléré que sur un dépôt sans code (`code=absent`), comme le prévoit le cadre. Tout autre résultat est un blocage : le chantier ne part pas. C'est la première fois que des tests tournent dans la mission, et c'est dans la sous-session du chef de chantier.
2. Conditions : `bash .ai/scripts/aic.sh dev launch <nom-court> <scope/id>... --base=<branche de mission>`. Une condition refusée est un blocage, rendu tel quel : le chef de chantier ne modifie ni la branche de mission ni la configuration.
3. Éléments à couvrir : `bash .ai/scripts/aic.sh dev elements <scope/id>... --base=<branche de mission>`.
4. Plan écrit hors du dépôt : tableaux « Lots » et « Couverture ». Aucun lot hors du périmètre primaire d'une fiche créée par la mission (`garde-fous.md`, § 7).
5. Vérification : `bash .ai/scripts/aic.sh dev check-plan <nom-court> <plan.md> --base=<branche de mission>`.
6. **Allocation** : si le nombre de lots dépasse l'allocation, s'arrêter et rendre compte, sans rien créer.
7. Création : `bash .ai/scripts/aic.sh dev plan <nom-court> <plan.md> --base=<branche de mission>`, qui crée la branche de suivi et sa PR en brouillon.

Le **planning** est l'ordre des vagues : une vague réunit les lots dont toutes les dépendances sont dans les vagues précédentes. Aucune date n'est promise. Le chef de chantier envoie à l'orchestrateur un point d'étape de dix lignes (nombre de lots, vagues, besoin en lancements) et continue sans attendre.

## P4 — Développement

Les règles sont celles du cadre : `.ai/workflows/dev.md`, son annexe et `.ai/workflows/dev-chantier.md`. L'autopilote n'y ajoute que ceci.

- **Qui exécute un lot.** Un agent à contexte neuf, selon ce que l'hôte permet (`delegation.md`, § 2). Les lots d'une même vague partent en parallèle, dans la limite du budget.
- **Ce que rappelle l'ordre de mission d'un lot** : les chemins interdits et les outils interdits (`garde-fous.md`, § 2) ; « prévu par la fiche » se lit sur la branche par défaut (`garde-fous.md`, § 7) ; quatre rondes de correction au plus ; une échéance ; les contrôles du dépôt activés dans la copie de travail (`bash .ai/scripts/doctor.sh`).
- **Un lot bloqué ou non abouti n'arrête pas la mission.** Seuls les lots qui en dépendent s'arrêtent. Le cadre prévoit une relance ; il n'y en a pas d'autre.
- **Un lot qui repose sur une règle non validée** (accord « règles métier déléguées ») le dit dans `## À vérifier avant fusion` et dans la description de sa PR, avec le chemin de la référence.
- **Un choix lourd découvert dans un lot** (coûteux à défaire, `arbitrage.md`, niveau 2) est inscrit comme le cadre le prévoit, et signalé à l'orchestrateur : c'est un signe de cadrage incomplet, donc un déclencheur de revue de cap.
- **Fin** : `bash .ai/scripts/aic.sh dev report <dossier-du-chantier>`, puis `bash .ai/scripts/aic.sh dev finish <dossier-du-chantier>`.

Le compte rendu donne : l'adresse de la PR de suivi, le nombre de lots par état, le nombre de décisions à valider, les lancements consommés.

## P5 — Recette d'ensemble

Chaque lot a été vérifié seul ; la recette vérifie l'ensemble. Le recetteur n'a écrit aucun lot.

1. Réunir, sur la branche de recette, les lots à l'état `delivered`, dans l'ordre des dépendances. Les lots non livrés ou non aboutis n'y entrent pas.
2. Rejouer la suite complète : `bash .ai/scripts/check-baseline-regression.sh --base=<branche de mission>`. C'est ici, dans la sous-session du recetteur, que se rejouent les preuves d'exécution des lots (`delegation.md`, § 5).
3. Passer chaque puce de « Validation » des fiches : vérifiée (avec la commande), ou non vérifiée (avec la raison).
4. Faire relire l'assemblage par une revue adverse, au niveau calculé.
5. Pousser la branche de recette comme preuve. Elle n'est jamais fusionnée.

Le recetteur ne corrige rien. Un conflit ou une régression est décrit, avec le lot en cause ; l'orchestrateur ouvre au plus un chantier correctif.

## P6 — Déploiement

Seulement si le mandat prévoit de faire tourner quelque chose. Ce qui se déploie (scripts, conteneur, réglages du livrable) est du code : il a été planifié en P3 et livré en P4, hors des chemins interdits. Ce qui s'exécuterait seul à la poussée (intégration continue, hooks) n'est jamais livré : il est préparé dans la file de l'humain.

| Cible | Ce que fait la mission |
|---|---|
| L'espace de travail de l'agent | Répétition complète : installation, démarrage, contrôles, arrêt, retour arrière. |
| Une cible hors production que l'humain a nommée lui-même (accord « cible d'exécution ») | Exécution, contrôles après déploiement, retour arrière essayé. |
| Toute autre cible, dont la production | Rien. Le geste exact entre dans la file de l'humain. |

Aucun interrupteur qui représente un accord de l'humain n'est allumé, même pour la répétition (`garde-fous.md`, § 2).

Le chef de déploiement rend un **mode d'emploi** rangé dans la fiche (« Déploiement / rollback »), sur la branche de déploiement et par une PR en brouillon vers la branche de mission : prérequis, gestes dans l'ordre, contrôle de bon fonctionnement, retour arrière, ce qui reste à l'humain (comptes, clés, argent). Aucun secret n'y figure : seulement l'endroit où l'humain le posera.

## P7 — Bilan

Écrit par l'orchestrateur depuis le registre et les comptes rendus rangés, selon `modeles.md`, « Bilan ». Il suit le contrat de restitution du projet (`.ai/agent/response-style.md`) : les gestes de l'humain d'abord, numérotés, chacun avec un lien ou une commande exacte (`garde-fous.md`, § 4) ; puis les décisions à valider en six lignes ; ce qui est vérifié et ce qui ne l'est pas ; le budget consommé ; les leçons (`cap.md`, § 6).

L'ordre des gestes de fusion est donné, et la fusion reste à l'humain.

Mission qui a cadré (elle a créé ou modifié une fiche) :

1. relire le cadrage sur la PR de la branche de mission ;
2. valider ou refuser les règles métier et les décisions marquées « fragile » ;
3. fusionner la PR de la branche de mission vers la branche par défaut : c'est la validation du cadrage ;
4. pour développer, lancer une nouvelle mission sur les fiches fusionnées, avec la phrase donnée par le bilan ;
5. fusionner la PR de la branche de pilotage, qui porte le dossier de la mission, s'il veut en garder la trace.

Mission qui a développé (cadrage déjà fusionné) :

1. valider ou refuser les décisions marquées « fragile » ;
2. fusionner les PR des lots dans la branche de mission, dans l'ordre de leurs dépendances ;
3. fusionner la PR de la branche de mission vers la branche par défaut ;
4. retirer la variable de chantier autonome de l'environnement, sauf s'il veut la garder (`garde-fous.md`, § 3) ;
5. fusionner en dernier la PR de la branche de pilotage, s'il veut en garder la trace.
