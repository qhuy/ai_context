# Recette du chantier autonome — lot 8 de `workflow/aic-dev-chantier-autonome`

Recette jouée le 2026-11-24 sur un dépôt d'essai rendu par Copier depuis `main` (`de75d6b`,
`_commit: v1.19.0-3-gde75d6b` dans `.copier-answers.yml`), qui contient les lots 1 à 7. Dépôt distant nu
local, faux script d'ouverture et de mise à jour de PR qui inscrit chaque PR dans un journal, faux outil
de débat (`contract-version` et sonde). Aucun push vers un hébergeur. Un seul appel externe : à la
première tentative de planification, la variable `AI_CONTEXT_DEBATE_COCKPIT` de la session, qui prime
sur la configuration du dépôt d'essai, a fait sonder le vrai Codex (appel refusé, modèle fictif) ; elle
a été retirée ensuite, et plus aucun service externe n'a été appelé.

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

### Seconde épreuve, après la décision 7 (gestes de l'opérateur)

Huy a lu le premier compte rendu et a répondu « non, je ne sais pas ce que je dois faire » : le critère
de fin n'était pas tenu. Après la règle 7, le compte rendu régénéré (section suivante) a été lu par deux
lecteurs naïfs neufs (agents Sonnet, niveau moyen, compte rendu seul), avec la consigne « Dites, geste
par geste, ce que vous feriez : où vous cliquez, quoi vous écrivez, quelle commande vous lancez », en
insistant sur le refus de la décision 1 et la relance du lot 3.

- **Première lecture** : chaque geste est retrouvé mot pour mot, refus et relance compris. Verdict
  « non », pour de petits points à deviner : session avec ou sans l'option pour le refus, accord avant
  l'envoi, mode de fusion, mise à jour de la PR du lot 2 après la fusion du lot 1, éditeur et
  emplacement de l'ajout dans la fiche, guillemets, envoi refusé sur `main`, dossier où lancer la
  relance, reconnaissance du poste, issue d'une relance qui n'aboutit pas, geste d'abandon. Tous sont
  corrigés dans `dev-batch.sh`, puis le compte rendu d'essai est régénéré.
- **Seconde lecture**, sur le compte rendu ci-dessous : **« Je sais quoi faire sans rien deviner :
  oui »**. Elle redonne chaque geste mot pour mot, dans l'ordre : décision 1 (accepter, ou refuser en
  trois gestes) ; PR du lot 1 puis du lot 2 ; fiche complétée sur `main`, puis relance du lot 3 depuis
  la racine du dépôt ; PR de suivi en dernier. Réserves mineures, qui ne l'empêchent pas d'agir : le
  message d'erreur exact d'un envoi refusé sur `main`, la façon dont l'agent annonce qu'il a fini, la
  conséquence d'une relance depuis un autre poste. Seuls relèvent de son jugement le motif d'un refus et
  son avis en relisant le code.

Après la seconde lecture, la relecture Codex a fait changer deux gestes du compte rendu ci-dessous : la
mise à jour de `main` avant de compléter la fiche passe de `git pull --ff-only` à `git fetch origin` puis
`git merge --ff-only origin/main`, qui ne dépend pas d'une branche de suivi configurée ; la fusion des PR
se fait en mode « merge », qui garde les commits, au lieu du « mode proposé par défaut ».

Ce test par agent ne remplace pas la personne : **reste à Huy** de relire ce nouveau compte rendu et de
confirmer qu'il sait, geste par geste, quoi valider, relire et débloquer.

## Compte rendu d'essai

Deuxième compte rendu, après la décision 7 (un geste précis par action). Le premier, refusé par Huy le
2026-11-24 (« non, je ne sais pas ce que je dois faire »), reste dans l'historique git de ce fichier
(`4b9a342`).

Chantier d'essai équivalent, rejoué avec le nouveau modèle : même dépôt de départ et même plan de trois
lots ; `aic.sh dev plan` réel (adresse de la PR de suivi inscrite dans chaque fichier de lot), états
finaux des lots repris du premier essai, section `## Fiche à compléter` ajoutée au lot 3, `aic.sh dev
finish` réel. Faux script de PR, dépôt distant local, faux nom de poste (`poste-essai`), variable
`AI_CONTEXT_DEBATE_COCKPIT` non posée (vérifié avant chaque commande) : aucun appel externe. Le geste
« compléter la fiche sur `main` » de l'action 3 a été joué tel quel dans le dépôt d'essai : `git
switch`, `git pull`, `git commit` (hooks du modèle compris) et `git push` passent.

Copie de `report.md` poussé sur la branche de suivi ; seul le chemin du dossier d'essai est remplacé par
`/srv/recette-essai`, et les titres descendent d'un niveau pour tenir sous ce titre.

## Chantier « export » — terminé le 24/11/2026 à 15 h 17

**PR de suivi** : https://pr.essai.invalid/1. Elle se fusionne en dernier (action 4).

3 lots prévus : 1 livré, à relire · 1 livré avec des décisions à valider · 1 non livré, à reprendre.

Ce compte rendu est assemblé à partir des fichiers de lot du dossier `.docs/batches/2026-11-24-export`, sur la branche de suivi `aic/batch-2026-11-24-export`. Le détail de chaque lot, dont ses rondes de correction, est dans son fichier. Les mots propres au chantier sont expliqués à la fin, section « Mots utilisés ».

### Ce que vous avez à faire, dans cet ordre

Les commandes se tapent dans un terminal ouvert à la racine du dépôt. Sur le poste poste-essai, c'est ce dossier :

```
cd /srv/recette-essai/proj
```

Sur un autre poste, ouvrez le terminal à la racine de votre propre copie du dépôt.

#### 1. Valider la décision 1 du lot 1, prise sans vous — PR https://pr.essai.invalid/2

La décision est détaillée plus bas, section « Décisions prises sans vous ». Les lots 2 et 3 reposent dessus.

**Pour accepter** : rien à écrire ici. Vous approuverez la PR du lot 1 en la relisant, à l'action 2.

**Pour refuser la décision 1**, trois gestes, dans l'ordre.

Premier geste : sur la PR https://pr.essai.invalid/2, postez ce commentaire, en remplaçant `<votre motif>` par votre raison :

```
Décision 1 refusée : <votre motif>
```

Deuxième geste : ne fusionnez pas cette PR, ni la PR du lot 2 (https://pr.essai.invalid/3), qui en dépend, avant la correction.

Troisième geste : dans le terminal ouvert à la racine du dépôt, ouvrez une session d'agent ordinaire, sans l'option du chantier autonome : tapez `claude` pour Claude Code, ou `codex` pour Codex. Puis écrivez-lui la phrase ci-dessous ; l'agent vous demandera votre accord avant de pousser, répondez oui.

```
Sur la branche aic/back-export-01, applique le refus de la décision 1 : remplace le choix retenu (le point-virgule) par l'option écartée (la virgule, standard du format CSV). Ce que demande le refus : une ligne à changer dans l'export et dans son test, puis la suite à relancer. Pousse la branche. Reporte ensuite la correction sur la branche aic/front-export-02, qui en dépend : fusionne-y aic/back-export-01 sans forcer, adapte-la si besoin et pousse-la.
```

**Ensuite** : si vous acceptez, passez à l'action suivante. Si vous refusez, l'agent pousse la correction et les PR concernées se mettent à jour d'elles-mêmes ; relisez-les à l'action 2.

#### 2. Relire puis fusionner 2 PR, dans cet ordre : lot 1 (https://pr.essai.invalid/2), puis lot 2 (https://pr.essai.invalid/3)

- **Lot 1 — Export CSV côté serveur** : ouvrez https://pr.essai.invalid/2, relisez les fichiers modifiés, approuvez la PR, puis fusionnez-la dans `main` avec le bouton de fusion de l'hébergeur, en mode « merge », qui garde les commits (ni « squash » ni « rebase » : les PR qui partent de cette branche ne se mettraient plus à jour d'elles-mêmes).
- **Lot 2 — Page d'export** : seulement après la fusion du lot 1. Cette PR part de sa branche et montre aussi son code tant qu'il n'est pas fusionné ; après cette fusion, elle se met à jour d'elle-même, sans geste de votre part. Ouvrez https://pr.essai.invalid/3, relisez les fichiers modifiés, approuvez la PR, puis fusionnez-la dans `main` avec le bouton de fusion de l'hébergeur, en mode « merge », qui garde les commits (ni « squash » ni « rebase » : les PR qui partent de cette branche ne se mettraient plus à jour d'elles-mêmes).

**Ensuite** : le code de ces lots est dans `main`. Aucun agent ne fusionne à votre place.

#### 3. Débloquer le lot 3 : la fiche ne prévoit pas de migration de données, et l'historique des exports exige une nouvelle table : c'est un blocage, le lot s'est arrêté sans rien pousser

Premier geste : complétez la fiche `.docs/features/back/export-abonnes.md` sur la branche `main` : section « Périmètre » : ajouter « Migration de données : une table d'historique des exports (date, auteur, nombre de lignes), créée par un script de migration écrit et testé, jamais exécuté sur une base partagée ». Dans le terminal ouvert à la racine du dépôt :

```
git switch main
git fetch origin
git merge --ff-only origin/main
```

Ouvrez le fichier avec l'éditeur de votre choix et ajoutez le texte à la fin de la section nommée, en nouveau paragraphe ; un texte cité entre guillemets « » se recopie sans les guillemets. Puis :

```
git add .docs/features/back/export-abonnes.md
git commit -m "docs(back): compléter la fiche back/export-abonnes pour le lot export-03"
git push origin main
```

Si `main` refuse un envoi direct, envoyez ce commit sur une branche à part, puis ouvrez chez l'hébergeur une PR de cette branche vers `main`, titrée comme le commit, et fusionnez-la avant le geste suivant :

```
git push origin HEAD:docs/fiche-export-03
```

Remettez ensuite votre `main` locale au niveau du dépôt : `git fetch origin` puis `git reset --keep origin/main`.

Deuxième geste : dans le terminal ouvert à la racine du dépôt, de préférence sur le poste poste-essai, où le travail du lot est conservé, ouvrez une session d'agent avec l'option du chantier autonome allumée. Lancez-la bien à la racine du dépôt, pas dans le dossier de travail du lot : l'agent retrouve seul le travail conservé, grâce au fichier de lot. La commande `hostname` affiche le nom du poste sur lequel vous êtes.

```
AI_CONTEXT_DEV_UNATTENDED=1 claude
```

Avec Codex : `AI_CONTEXT_DEV_UNATTENDED=1 codex`.

Troisième geste : écrivez-lui :

```
Relance le lot export-03 du chantier 2026-11-24-export.
```

**Ensuite** : l'agent reprend le travail conservé sur le poste poste-essai (depuis un autre poste, il repart de zéro), ouvre sa PR s'il aboutit, puis met à jour ce compte rendu et la PR de suivi ; s'il n'aboutit pas, le compte rendu mis à jour en donne la raison et la suite. Vous n'avez rien à surveiller pendant ce temps : relisez la PR de suivi quand l'agent vous dit avoir fini. Relisez la nouvelle PR comme à l'action 2.

#### 4. Fusionner la PR de suivi, en dernier — PR https://pr.essai.invalid/1

Faites-le quand chaque PR de lot est fusionnée ou fermée, et que chaque lot non livré est relancé ou abandonné. Abandonner un lot, c'est fermer sa PR s'il en a une ; sinon, il n'y a rien à faire. Ouvrez https://pr.essai.invalid/1 : elle ne contient que le dossier `.docs/batches/2026-11-24-export`, jamais de code. Approuvez-la, puis fusionnez-la dans `main`.

**Ensuite** : l'historique du chantier entre dans `main`, et le chantier est clos.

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
- Vérifié : la suite d'essai passe, dont le test de l'en-tête du fichier CSV ; la revue a trouvé deux défauts à la revue 0, corrigés à la revue 1.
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
- Ce qui est conservé : le script de migration écrit et non exécuté, dans le dossier de travail du lot, sur la branche locale aic/back-export-03 non poussée. Code sur le poste poste-essai, dossier de travail /srv/recette-essai/lot03.
- Pour relancer : décider si la fiche doit prévoir cette migration ; si oui, l'ajouter à la fiche, puis relancer le lot.
- Fichier de lot : `export-03.md`.

### Mots utilisés

- **Chantier** : l'ensemble des lots tirés d'une même fiche, développés à la suite par des agents, sans validation humaine entre eux.
- **Lot** : une part du chantier, développée sur sa propre branche et livrée par sa propre PR.
- **PR** (demande de fusion) : la proposition de fusionner une branche dans `main`, que vous relisez, approuvez puis fusionnez chez l'hébergeur du dépôt.
- **Fiche** : le document qui décrit la fonctionnalité attendue, sous `.docs/features/` ; les agents ne font que ce qu'elle prévoit.
- **Branche de suivi**, **PR de suivi** : la branche `aic/batch-2026-11-24-export` ne contient que les fichiers de lot et ce compte rendu, jamais de code ; sa PR se fusionne en dernier pour garder l'historique du chantier.
- **Fichier de lot** : le fichier du dossier `.docs/batches/2026-11-24-export` qui garde l'état d'un lot, ce qui a été fait et pourquoi.
- **Décision prise sans vous** : un choix que l'agent a fait seul pendant le chantier, que vous acceptez ou refusez.
- **Revue**, **ronde de correction** : une revue est la relecture du code par un agent relecteur, la première porte le numéro 0 ; une ronde est une correction suivie d'une nouvelle revue.
- **Non abouti** : un lot dont les défauts relevés ne baissaient plus ; sa PR reste en brouillon.
- **Session d'agent** : un agent de développement ouvert dans le terminal, à qui l'on écrit en français. Pour l'ouvrir, tapez `claude` pour Claude Code, ou `codex` pour Codex.
- **Option du chantier autonome** : `AI_CONTEXT_DEV_UNATTENDED=1`, écrit devant la commande qui ouvre la session ; elle laisse l'agent travailler sans vous demander d'accord.
- **Poste**, **dossier de travail** : l'ordinateur et le dossier où un lot a été développé.
