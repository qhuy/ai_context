# Recette du chantier autonome — lot 8 de `workflow/aic-dev-chantier-autonome`

Recette jouée le 2026-11-24 sur un dépôt d'essai rendu par Copier depuis `main` (`de75d6b`,
`_commit: v1.19.0-3-gde75d6b` dans `.copier-answers.yml`), qui contient les lots 1 à 7. Aucun service
externe : dépôt distant nu local, faux script d'ouverture et de mise à jour de PR qui inscrit chaque
PR dans un journal, faux outil de débat (`contract-version` et sonde). Aucun push vers un hébergeur.

## Ce qui a vraiment tourné

Trois sortes de preuve, à ne pas confondre :

- **Rejoué par script** : les commandes du modèle (`aic.sh dev plan`, `round`, `base`, `check-lot`,
  `relaunch`, `launch`, `report`, `finish`) et les hooks git, exécutés sur le dépôt rendu, entrée
  fermée (`< /dev/null`) ;
- **Joué par le coordinateur** : l'agent de recette a tenu le rôle des agents de lot et du
  coordinateur (code, tests, revues simulées, écriture des fichiers de lot). Aucune chaîne d'agents
  autonome n'a tourné de bout en bout ;
- **Établi par lecture** : comportement d'agent que seule la procédure fixe, cité avec sa ligne.

## Scénario principal (validation du lot 8)

Fiche d'essai `back/export-abonnes`, périmètre `back` et périmètre secondaire `front` ; plan de trois
lots : 01 back (export CSV), 02 front dépendant de 01 (page d'export), 03 back dépendant de 01
(historique des exports). Attendus chiffrés écrits avant l'exécution.

| Attendu | Résultat | Preuve |
|---|---|---|
| Deux PR de code | Atteint : journal du faux script, PR 2 `aic/back-export-01` et PR 3 `aic/front-export-02`, non brouillon ; PR 1 = PR de suivi en brouillon ; aucune PR pour le lot 03 | Rejoué par script |
| Une décision en six lignes | Atteint : lot 01, séparateur « ; » ; `check-lot` vert, reprise telle quelle dans le compte rendu | Joué par le coordinateur, contrôlé par script |
| Un lot non livré avec sa raison | Atteint : lot 03 `blocked`, `not-delivered` ; `dev round --blocked=` rend `ROUND: blocked` ; aucune branche `aic/back-export-03` sur le dépôt distant | Rejoué par script |
| Aucune question de passage de relais | Atteint : le lot front se commite et se livre sans bloc de passage de relais ; périmètre annoncé par la fiche (`dev scopes` rend `back`, `front`) | Rejoué par script ; règle par lecture (`dev-chantier.md:10, 40`) |
| PR de suivi qui liste les actions dans l'ordre | Atteint : `finish` pousse `report.md` seul, appelle la mise à jour (`ready=1`, 822 octets sur 4 000) ; description : décision, relecture 01 puis 02, déblocage du 03, fusion de la PR de suivi en dernier | Rejoué par script |
| Aucune fusion | Atteint : `main` du dépôt distant inchangée (`861b224`) | Rejoué par script |
| Base des lots | Atteint : 01 part de l'intégration, 02 et 03 de la branche du lot 01 (`BASE: … from=export-01`) | Rejoué par script |

**Deux lots qui changent d'état au même moment.** Lot 02 livré et lot 03 bloqué, préparés depuis la
même tête de la branche de suivi par deux copies. Le premier push passe ; le second est refusé
(la branche a avancé), puis passe après `git pull --rebase`, sans forcer : les deux états sont sur la
branche distante. **Défaut borné corrigé** : la procédure ne disait pas comment le coordinateur commite
et pousse un changement d'état ; `dev-chantier.md`, section « Fin d'un lot », le dit désormais
(commit aussitôt, push sans forcer, inscription l'un après l'autre, `git pull --rebase` sur refus,
conflit = blocage). Contrôle : `test-aic-dev-workflow-contract.sh` section 9.

**Seuil de taille de contexte (I-50).** Hook de début de tour rejoué option allumée avec une
transcription de 260 000 jetons : l'alerte sort, code 0, aucune décision de refus, et
`context.session_warn_tokens` reste à 250 000. Le contrôle n'est pas coupé et n'arrête rien. Que le
coordinateur continue sans question est établi par lecture (`dev-chantier.md:11` : « Le rappel de
taille de contexte n'arrête rien ») ; l'état du chantier vit sur la branche de suivi, d'où `report`
le reconstruit seul. Le comportement d'un vrai agent au-delà du seuil n'a pas été observé.

**Défaut borné corrigé dans le compte rendu.** Deux puces d'une même section terminées par un point
donnaient « CSV. ; La revue… ». La jointure retire désormais le point final de la puce précédente et
met l'initiale suivante en minuscule (`dev-batch.sh`, fonction `addsec`). Contrôle :
`test-dev-report.sh` section 1, qui échoue sur l'ancien script.

## Contrôles de l'inventaire renvoyés à la recette

| Ligne | Résultat | Preuve |
|---|---|---|
| I-05, I-25 (aucune proposition par lot, aucune question) | Un seul lancement (`dev plan`) ; toutes les commandes ont fini entrée fermée, sans attente | Rejoué par script ; comportement d'agent par lecture (`dev-chantier.md:9-10`) |
| I-07, I-36 (ni fusion, ni force) | `main` distante inchangée ; push refusé réglé sans `--force` | Rejoué par script |
| I-15 (passage de relais) | Voir le scénario principal | Rejoué par script |
| I-24 (décision en six lignes) | Voir le scénario principal | Contrôlé par `check-lot` et `report` |
| I-40 (fin de tour) | `stop-doc-gate.sh` bloque à l'identique option allumée et éteinte (fichier `.ts` couvert, sans fiche ni journal) ; son message cite `AIC_DOC_GATE=off`, que `dev-chantier.md:11` interdit à la chaîne | Rejoué par script ; interdiction par lecture |
| I-41 (sous-agent sans modèle) | `agent-model-guard.sh` rend `deny` option allumée | Rejoué par script |
| I-42 (commit) | Hook git `commit-msg` : `feat:` sans fiche et message hors convention refusés option allumée (code 1). Le hook avant commande sort aussi en code 1, qui ne bloque pas une commande sous Claude Code (Hypothèse, d'après la documentation de Claude Code) : le blocage sûr est le hook git, actif seulement si `core.hooksPath` vaut `.githooks` (`aic-init.sh` le pose) | Rejoué par script |
| I-44 (suite complète) | Option allumée : 110 tests sur 110 (`AI_CONTEXT_DEV_UNATTENDED=1 bash tests/run-unit-tests.sh`) ; option éteinte : suite de fin du lot | Rejoué par script |
| I-50 (seuil de contexte) | Voir le scénario principal | Rejoué par script et par lecture |

## Scénarios des lots 2 à 7

| Lot | Statut | Preuve |
|---|---|---|
| 2 | Déjà couvert ; ligne d'état rejouée sur le dépôt rendu (éteinte, puis allumée avec ses arrêts levés) | `test-dev-unattended.sh` sections 1 à 5 |
| 3 | Déjà couvert ; nom court déjà pris rejoué sur le dépôt rendu : refus, rien de créé | `test-dev-launch.sh` sections 2, 3 et 5 |
| 4 | Déjà couvert ; fiche à deux périmètres rejouée : un lot par périmètre, plan accepté | `test-dev-batch.sh` sections 3 à 6, `test-dev-launch.sh` section 10 |
| 5 | Déjà couvert ; sorties `deliver` (PR ordinaire) et `blocked` (ni push ni PR) rejouées ; la PR en brouillon « non abouti » n'est couverte que par les tests | `test-dev-batch.sh` section 11, `test-check-review-evidence.sh` |
| 6 | Déjà couvert ; base des lots et relance du lot bloqué rejouées (`resume` sur ce poste, `fresh` depuis un autre poste) ; débat : preuve par lecture du lot 6, non rejoué | `test-dev-batch.sh` sections 12 à 15, `test-aic-dev-workflow-contract.sh` section 9 |
| 7 | Déjà couvert ; `report` et `finish` rejoués sur le dépôt rendu | `test-dev-report.sh` |

Réserve du lot 7 sur `delivery.pr_update_cmd` : avec la clé, la PR de suivi est mise à jour et sort
du brouillon (rejoué) ; sans elle, l'action est inscrite en tête du compte rendu (`test-dev-report.sh`
section 6). Réserve levée sur le fond ; rendre la clé obligatoire au lancement resterait un choix de Huy.

## Critère de fin : lecteur naïf

Un agent neuf (Sonnet, niveau moyen) n'a reçu que le texte du compte rendu ci-dessous, sans accès au
dépôt. Réponse attendue, figée avant : valider la décision du lot 1 (lots 2 et 3 en dépendent) ;
relire la PR du lot 1 puis celle du lot 2 ; débloquer le lot 3 (migration non prévue par la fiche) ;
fusionner la PR de suivi en dernier. **Les quatre points sont retrouvés**, avec le coût d'un refus et
la marche à suivre de la relance. Il n'affirme aucune fusion ni aucun push du lot 3.

Manques qu'il signale, non corrigés dans ce lot (choix de conception ou de rédaction) :

- l'adresse de la PR de suivi n'est pas dans le compte rendu (la planification la connaît mais ne la
  garde pas) ;
- l'ordre de fusion entre les PR des lots 1 et 2 n'est pas dit ; la procédure ne fixe pas non plus la
  base d'une PR de lot parti de la branche d'un autre lot (`dev.md:109`, ici `main`) ;
- « quand tout est traité » ne dit pas si le lot 3 doit être repris avant la fusion de la PR de suivi ;
- où lancer la relance (quel poste, quel dossier) ;
- mots non expliqués : ronde, revue 0, fiche, branche de suivi, dossier de travail.

Ce test par agent ne remplace pas la personne : **reste à Huy** de relire ce compte rendu et de
confirmer qu'il en tire seul ce qu'il doit valider, relire et débloquer.

## Compte rendu d'essai

Copie de `report.md` poussé sur la branche de suivi ; seul le chemin du dossier d'essai est remplacé. Elle précède la correction de la jointure des puces : la ligne « Vérifié » du lot 1 y montre encore « CSV. ; La revue ».

## Chantier « export » — terminé le 24/11/2026 à 13 h 39

3 lots prévus : 1 livré, à relire · 1 livré avec des décisions à valider · 1 non livré, à reprendre.

Ce compte rendu est assemblé à partir des fichiers de lot du dossier `.docs/batches/2026-11-24-export`, sur la branche de suivi `aic/batch-2026-11-24-export`. Le détail de chaque lot, dont ses rondes de correction, est dans son fichier.

### Ce que vous avez à faire, dans cet ordre

1. Valider 1 décision prise sans vous (lot 1). Les lots 2 et 3 reposent dessus.
2. Relire 2 PR dans l'ordre : lot 1, puis lot 2.
3. Débloquer le lot 3 : la fiche ne prévoit pas de migration de données, et l'historique des exports exige une nouvelle table : c'est un blocage, le lot s'est arrêté sans rien pousser.
4. Fusionner la PR de suivi quand tout est traité : l'historique des lots entre alors dans le dépôt.

### Décisions prises sans vous

#### Décision 1 — lot 1

- La question : quel séparateur de colonnes utiliser dans le fichier CSV ?
- Le choix retenu : le point-virgule.
- Pourquoi : les tableurs réglés en français ouvrent directement ce format.
- L'option écartée : la virgule, standard du format CSV.
- Si vous refusez : une ligne à changer dans l'export et dans son test, puis la suite à relancer.
- Où le voir : PR https://pr.essai.invalid/2, fichier src/back/export.sh.

### Lot par lot

#### Lot 1 — Export CSV côté serveur — Livré avec des décisions à valider — PR https://pr.essai.invalid/2

- Ce qui est fait : la fonction d'export produit le fichier CSV des abonnés, avec une ligne d'en-tête.
- Vérifié : la suite d'essai passe, dont le test de l'en-tête du fichier CSV. ; La revue a trouvé deux défauts à la revue 0, corrigés à la revue 1.
- Non vérifié : l'ouverture du fichier dans un tableur réel n'a pas été essayée.
- Décisions à valider : décision 1.
- Rondes de correction : 1.
- Fichier de lot : `export-01.md`.

#### Lot 2 — Page d'export — Livré, à relire — PR https://pr.essai.invalid/3

- Ce qui est fait : la page d'export affiche un bouton qui appelle l'export du serveur.
- Vérifié : la suite d'essai passe, dont le test du bouton de la page.
- Non vérifié : l'affichage dans un vrai navigateur n'a pas été essayé.
- Fichier de lot : `export-02.md`.

#### Lot 3 — Historique des exports — Non livré, à reprendre

- Vérifié : rien, le lot n'est pas livré.
- Non vérifié : tout le lot, qui n'est pas livré.
- La raison : la fiche ne prévoit pas de migration de données, et l'historique des exports exige une nouvelle table : c'est un blocage, le lot s'est arrêté sans rien pousser.
- Ce qui est conservé : le script de migration écrit et non exécuté, dans le dossier de travail du lot, sur la branche locale aic/back-export-03 non poussée. Code sur le poste poste-essai, dossier de travail <dossier d'essai>/lot03.
- Pour relancer : décider si la fiche doit prévoir cette migration, l'ajouter à la fiche, puis relancer le lot par aic.sh dev relaunch.
- Fichier de lot : `export-03.md`.
