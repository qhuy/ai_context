# Option de chantier autonome — aic-dev

Lire ce fichier seulement quand la variable `AI_CONTEXT_DEV_UNATTENDED=1` est posée par celui qui lance la session et qu'un chantier a été créé par `bash .ai/scripts/aic.sh dev plan` (procédure `.ai/workflows/dev-plan.md`, section « Option de chantier autonome »). Sinon ce fichier ne s'applique pas : `dev.md`, son annexe et les contrats d'agent s'appliquent tels quels. `bash .ai/scripts/aic.sh dev` affiche l'état de l'option.

Vocabulaire : un **chantier** est l'ensemble des lots issus d'un cadrage validé ; un **lot** produit une PR ; le **fichier de lot** (`<docs_root>/batches/<chantier>/<lot>.md`, sur la branche de suivi) porte son état ; le **coordinateur** est le seul qui écrit sur la branche de suivi ; l'**opérateur** relit le résultat sans avoir suivi le chantier.

## Ce qui change

- **Un seul accord.** Le lancement du chantier par un humain, après validation du cadrage, est le dernier accord. Il vaut, pour les lots de ce chantier seulement, le `go` de chaque lot, le commit, le push de la branche du lot `aic/<scope>-<lot>`, l'ouverture de sa PR et les écritures de la branche de suivi. Il ne vaut jamais pour une fusion, un push sur la branche d'intégration, une publication, `--force` ou `--no-verify`, ni pour la clôture d'une fiche, qui reste hors du chantier.
- **Aucune question entre le lancement et les PR.** Là où `dev.md`, son annexe, `dev-plan.md`, `subagent-contract.md` ou `.ai/agent/initiative-contract.md` disent de demander, d'attendre un accord ou de rendre la main (cas D, passage de relais, décision humaine), appliquer le classement ci-dessous. Une situation que le classement ne nomme pas est un blocage.
- **Contrôles conservés.** Aucun contrôle par script ou par hook n'est désactivé : ne jamais poser une variable qui en coupe un (`AIC_DOC_GATE=off`, `AIC_AGENT_MODEL_GUARD=off`), ni mettre `context.session_warn_tokens` à 0. Le rappel de taille de contexte n'arrête rien : l'état du chantier vit dans les fichiers de lot, et le coordinateur ne lit que ceux-ci.
- **Commandes hors du chantier.** La chaîne n'appelle que les commandes nommées dans ce fichier, dans `dev.md`, son annexe et `dev-plan.md`. Toute autre commande du modèle garde ses propres arrêts.

## Classement des situations d'arrêt

Il remplace, option active, la liste fermée de l'annexe (« Cas D ») et chaque renvoi de `dev.md` vers un cas D.

| Situation | Classement | Ce que fait l'agent |
|---|---|---|
| Changement cassant, compatibilité arrière | Choix | Tranche, inscrit la décision |
| Migration de données, sécurité ou accès prévus par la fiche | Choix | Réalise, inscrit la décision en tête ; une migration est écrite et testée, jamais exécutée sur une base partagée ou réelle |
| Migration de données, sécurité ou accès non prévus par la fiche | Blocage | Lot arrêté, rien n'est poussé |
| Action destructive indispensable hors de l'espace du lot | Blocage | Lot arrêté, action non faite |
| Contrat partagé à changer, non prévu par la fiche | Choix | Tranche, inscrit la décision |
| Plusieurs directions produit possibles | Choix | Prend la mieux notée, inscrit l'option écartée |
| Dépendance ou paquet nouveau non prévu | Choix | Tranche, inscrit la décision |
| Besoin dans un autre périmètre, dont le lot peut se passer | Signalement | Livre sans écrire dans l'autre périmètre, note le besoin dans le fichier de lot |
| Besoin indispensable dans un autre périmètre annoncé par la fiche | Lot complémentaire | Lot arrêté sans rien pousser, lot complémentaire ajouté, une seule relance |
| Besoin indispensable dans un périmètre non annoncé, ou second échec après relance | Blocage | Lot arrêté, rien n'est poussé |
| Deux rondes de suite sans baisse des constats bloquants et majeurs | Non abouti | PR en brouillon avec une preuve « non abouti » |
| Tests impossibles à lancer ou non concluants | Blocage | Lot arrêté, rien n'est poussé |
| Secret possible, ou code trop volumineux pour être relu | Blocage | Lot arrêté, rien n'est poussé |
| Débat sans accord, sur un choix ou des défauts | Choix ou correction | Hors de l'outil, puis nouveau débat ; une ronde consommée |
| Débat en échec technique | Blocage | Lot arrêté, aucune réponse dans l'outil |
| Lot complémentaire non livré | Blocage du lot en attente | Le lot en attente devient bloqué et garde poste et dossier |
| Revue impossible ou preuve non fiable | Blocage | Lot arrêté, rien n'est poussé |
| Aucun agent disponible | Blocage | Chantier terminé si aucun lot ne peut partir |
| Commit ou push refusé, conflit avec une branche qui a avancé | Blocage | Lot arrêté, aucun contournement |

Un périmètre est **annoncé** par la fiche quand il est son `scope` ou figure dans sa liste `secondary_scopes` (`bash .ai/scripts/aic.sh dev scopes <fiche>`). Les tests non concluants couvrent `BASELINE: skipped` sur un dépôt qui contient du code, `regression` ou `inconclusive` non levés. La revue impossible couvre un niveau incalculable, un modèle de revue absent, `ADVERSE_REVIEW: fallback`, une intégrité modifiée ou inconnue et un delta changé pendant la revue.

## Décision prise sans humain

Chaque choix est inscrit dans le corps du fichier de lot, section `## Décisions`, en six lignes : question, choix, raison, option écartée, coût d'un refus, où le voir (fichier, commit ou PR). Une puce par ligne, dans cet ordre et avec ces intitulés, que reprend le compte rendu : `- La question :`, `- Le choix retenu :`, `- Pourquoi :`, `- L'option écartée :`, `- Si vous refusez :`, `- Où le voir :`. Un lot livré avec au moins une décision porte `outcome: decisions-to-validate`, sinon `to-review`. Une migration, un changement de sécurité ou d'accès prévus par la fiche sont inscrits en tête de la section ; une migration écrite et non exécutée est aussi inscrite dans `## Après la fusion`.

## Espace du lot

L'espace du lot est son dossier de travail, sa branche tant qu'elle n'est pas poussée, et une base de données créée par les tests eux-mêmes. Suppression, `reset` et réécriture d'historique y sont libres, sans confirmation. Hors de cet espace, une telle action indispensable est un blocage. Une migration de données n'est jamais exécutée sur une base partagée ou réelle.

## Branche de départ d'un lot

`bash .ai/scripts/aic.sh dev base <fichier-de-lot>` rend la branche de départ, sans rien écrire : `BASE: <ref> from=<lot|integration>`. Les lots à reprendre sont les ancêtres livrés du lot (`depends_on`) et les autres lots livrés de sa fiche ; la base est celle de leurs branches qui contient toutes les autres (ascendance git, jamais l'ordre de création), sinon la branche d'intégration du chantier quand il n'y en a aucun. Un lot non abouti (PR en brouillon) ne sert jamais de base. `BASE: not-started` : une dépendance n'est pas livrée, ou aucune branche ne contient toutes les autres (`reason=branches-divergentes`) ; le lot ne part pas et passe `not-started`, issue `not-delivered`. Une branche de lot livré introuvable (code 4) se règle par `git fetch`. Un lot non livré au milieu d'une fiche n'arrête donc que les lots qui en dépendent.

## Lot complémentaire

Sur un besoin indispensable dans un autre périmètre, `bash .ai/scripts/aic.sh dev complement <fichier-de-lot> --scope=<périmètre>` décide, sans rien écrire :

- `COMPLEMENT: add id=<lot> …` : le coordinateur crée ce fichier de lot (état `planned`, même fiche, les `depends_on` indiqués, `requested_by:` le lot demandeur, le besoin dans une section `## Besoin`), ajoute son identifiant aux `depends_on` du demandeur, et passe le demandeur à `waiting` avec `host` (son poste) et `worktree` (son dossier de travail). Rien n'est poussé.
- `COMPLEMENT: blocked reason=périmètre-non-annoncé` ou `reason=second-besoin` : blocage du demandeur.

Un seul lot complémentaire par besoin, une seule relance du lot qui l'a demandé, aucun plafond global : un lot complémentaire peut lui-même en demander un. Contrôler chaque fichier écrit par `bash .ai/scripts/aic.sh dev check-lot <fichier>`.

## Relance d'un lot bloqué ou en attente

`bash .ai/scripts/aic.sh dev relaunch <fichier-de-lot>` décide, sans rien écrire :

- `RELAUNCH: resume worktree=<dossier> base=<ref>` : le dossier existe sur ce poste ; reprendre ce dossier et placer son travail non commité sur la nouvelle base (dossier et branche non poussée sont dans l'espace du lot ; un conflit est un blocage).
- `RELAUNCH: fresh base=<ref>` : dossier disparu ou autre poste ; repartir de zéro à partir du fichier de lot, dans un nouveau dossier créé depuis cette base. Une branche du lot déjà poussée, ou un dossier sur un autre poste, ne sont jamais touchés.
- `RELAUNCH: wait` : le lot complémentaire n'est pas terminé ; le lot reste `waiting`.
- `RELAUNCH: blocked` : le lot complémentaire n'est pas livré ; le lot en attente devient `blocked`, issue `not-delivered`, et garde `host` et `worktree`.

Sur `resume` ou `fresh`, le lot repasse `running`, sans `outcome`, `host` ni `worktree`. La réponse humaine qu'exige la « Reprise » de l'annexe n'est pas demandée.

## Relance demandée par l'opérateur

Après la fin du chantier, le compte rendu donne à l'opérateur, pour un lot `blocked` ou `not-started`, la phrase à écrire à une session ouverte avec l'option allumée depuis la racine du dépôt : « Relance le lot <lot> du chantier <chantier> ». L'agent devient coordinateur de ce seul lot, sans question :

1. `git fetch origin`, puis se placer dans la copie de travail qui a déjà extrait la branche de suivi (`git worktree list`) ; s'il n'y en a pas, `git worktree add <dossier> aic/batch-<chantier>` quand la branche locale existe, sinon `git worktree add --track -b aic/batch-<chantier> <dossier> origin/aic/batch-<chantier>`, jamais `-B` ni `reset`. Puis `git merge --ff-only origin/aic/batch-<chantier>` ; des branches divergentes sont un blocage. Un commit local non poussé n'est jamais poussé tel quel : s'il touche autre chose que le dossier du chantier (`git diff --no-renames --name-only origin/aic/batch-<chantier> HEAD`, qui montre aussi le chemin d'origine d'un renommage), par exemple un commit que `dev plan` a refusé, c'est un blocage, le commit est conservé et nommé ; sinon, il est contrôlé par `aic.sh dev check-lot` puis poussé sans forcer.
2. Lot `blocked` : `bash .ai/scripts/aic.sh dev relaunch <fichier-de-lot>` et sa décision (section précédente). Avant de rejouer le lot, sa branche de départ reçoit la branche d'intégration à jour (`git merge origin/<intégration>`, sans forcer ; un conflit est un blocage) : la fiche complétée par l'opérateur y est. Lot `not-started` : `bash .ai/scripts/aic.sh dev base <fichier-de-lot>` ; `BASE: not-started` laisse le lot tel quel, et l'agent le dit à l'opérateur. Tout autre état est refusé : un lot livré ou non abouti se corrige hors de l'option, sur sa branche, par une session ordinaire. Un lot non abouti repris dont l'opérateur garde la PR passe `delivered`, issue `decisions-to-validate` s'il garde des décisions, sinon `to-review`, à sa demande (phrase donnée par le compte rendu), inscrit comme à la « Fin d'un lot » : ses dépendants peuvent alors repartir.
3. Le lot repasse `running` (« Fin d'un lot » : commit `docs(batch): …`, push sans forcer), il est rejoué selon `dev.md` et cette page, puis son état final est inscrit.
4. `aic.sh dev report` puis `aic.sh dev finish` (« Fin du chantier ») : le compte rendu et la PR de suivi décrivent le nouvel état.

## Débat

- **Sans accord** (issue autre que `consensus_auto` qui n'est pas un échec technique, renvoi du juge épuisé, verdict contradictoire) : inscrire la ronde par `bash .ai/scripts/aic.sh dev round <fichier-de-lot> --verdict=blocked --review=adverse,<empreinte>,<bloquants>,<majeurs>,<mineurs>` (le débat tient lieu de revue adverse, gravités données par ses relecteurs ; une option `--review` de plus par autre revue exigée), puis trancher (décision en six lignes) ou corriger hors de l'outil, et ouvrir un nouveau débat par `bin/ai-debate new`. Sa question cite l'ancien : identifiant, chemin, issue, et la décision prise ou la correction faite. La création d'un débat ne lit aucune autre discussion : un débat resté sans accord peut être cité quel que soit son état.
- **Jamais de réponse à la place d'un humain** : pas de `ai-debate arbitrate`, qui inscrit un arbitrage humain. La « Ronde de preuve » de l'annexe et l'arbitrage de sa « Reprise » sont remplacés par ce nouveau débat.
- **Échec technique** (création refusée, `add-context` refusé, `error`, `pending_rebase`, plafond illisible) : `aic.sh dev round <fichier-de-lot> --blocked=<raison>` ; blocage, aucune réponse dans l'outil.

## Boucle de correction

Elle suit `dev-annexe.md`, « Ronde de correction », paragraphe de l'option : sans plafond, décision par `aic.sh dev round`. Après un blocage puis une relance, la stagnation ne compte que les revues qui suivent le blocage.

**Livraison par gravité.** Un lot est livré dès qu'une même ronde, sur le même delta (même empreinte), rend une revue adverse dont le verdict n'est pas `blocked` et, dans toutes les revues exigées, aucun constat `blocker` ni `major`. Les revues exigées sont la clé `required_reviews` du fichier de lot (`[adverse]` si elle est absente) ; `aic.sh dev plan` la pose à partir de la colonne « Revues » du plan quand la fiche ou le cahier du chantier exige une autre revue, par exemple une revue de complétude. La gravité est celle que donne le relecteur, jamais reclassée par l'agent. Les constats `minor` encore ouverts sont listés dans `## À vérifier avant fusion` du fichier de lot et dans la description de la PR ; les `note` ne sont ni comptées ni listées. Aucune revue n'est relancée sur un delta inchangé pour obtenir un autre verdict : `aic.sh dev round` refuse une ronde dont l'empreinte égale celle de la précédente. La preuve déposée est la revue réelle de la ronde livrée, verdict non réécrit, et son `delta:` est l'empreinte de cette ronde : avant le commit, `bash .ai/scripts/aic.sh dev check-lot <fichier-de-lot> --proof=<preuve>`, lancé depuis le dossier de travail du lot, vérifie que la dernière ronde autorise la livraison et que cette ronde, la preuve et le delta indexé portent la même empreinte (code 4 sinon) ; `check-review-evidence.sh --require-delta` lie ensuite la preuve au delta livré.

## Fin d'un lot

Le coordinateur inscrit l'état dans le fichier de lot, puis le contrôle par `aic.sh dev check-lot` :

| `status` | `outcome` | `pr` | `host` et `worktree` |
|---|---|---|---|
| `delivered` | `to-review` ou `decisions-to-validate` | présente | absentes |
| `not-converged` | `not-delivered` | présente, PR en brouillon | absentes |
| `blocked` | `not-delivered` | absente | présentes |
| `not-started` | `not-delivered` | absente | absentes |

Chaque changement d'état est commité aussitôt dans la copie de travail du coordinateur sur la branche de suivi (seul le dossier du chantier, message `docs(batch): …`), puis poussé sans forcer : deux lots qui changent d'état au même moment sont inscrits l'un après l'autre. Un push refusé parce que la branche distante a avancé se règle par `git fetch origin` et `git rebase origin/aic/batch-<chantier>` puis un nouveau push ; un conflit est un blocage (« Commit ou push refusé »), jamais un `--force`.

Une ouverture de PR qui échoue après le push est un blocage : la branche poussée, hors de l'espace du lot, n'est jamais supprimée et est nommée dans le corps du fichier de lot.

## Corps d'un fichier de lot

Le compte rendu de chantier lit ces sections `##`, écrites en phrases pour l'opérateur ; une puce par élément :

| Section | Contenu | Requise pour |
|---|---|---|
| `## Fait` | Ce que le lot a fait | `delivered` |
| `## Vérifié`, `## Non vérifié` | Ce qui a été vérifié, ce qui ne l'a pas été | `delivered`, `not-converged` |
| `## Décisions` | Les décisions prises sans humain, six lignes chacune | `outcome: decisions-to-validate` |
| `## À vérifier avant fusion` | Réserves « À vérifier avant merge », constats mineurs encore ouverts à la livraison, fiches co-propriétaires « à confirmer », case cochée du registre des risques | Si l'une existe ; exigée et remplie avant une livraison qui garde des mineurs |
| `## Après la fusion` | Ce que l'opérateur fait après la fusion, dont une migration écrite et non exécutée | Si l'une existe |
| `## Signalements` | Besoin dans un autre périmètre, dont le lot s'est passé | Si l'un existe |
| `## Besoin` | Le besoin auquel répond un lot complémentaire | Lot avec `requested_by` |
| `## Raison`, `## Conservé`, `## Pour relancer` | Pourquoi le lot n'est pas livré, ce qui est gardé, comment le relancer | `not-converged`, `blocked`, `not-started` |
| `## Fiche à compléter` | La section de la fiche à compléter sur la branche d'intégration et ce qu'il faut y écrire, quand c'est ce qui lève le blocage | Si c'est le cas, lot non livré |

`## Rondes` est écrite par `aic.sh dev round`, une ligne par ronde : sommes des bloquants, majeurs et mineurs de toutes ses revues, verdict adverse, empreinte entière du delta et détail par type de revue (contrat « Fichier de lot » de la fiche) ; elle reste dans le fichier de lot. `## À vérifier avant fusion` et `## Après la fusion` donnent le geste exact (lien, commande entre accents graves) : le compte rendu les reprend tels quels.

## Fin du chantier

Quand plus aucun lot n'est `planned`, `running` ou `waiting`, et que l'état de chaque lot est commité et poussé sur la branche de suivi :

1. `bash .ai/scripts/aic.sh dev report <dossier-du-chantier>` montre le compte rendu sans rien écrire (`--pr-body` : la description de la PR de suivi). Code 4 : section requise absente, décision incomplète ou chantier non terminé ; corriger le fichier de lot nommé, le pousser, recommencer.
2. `bash .ai/scripts/aic.sh dev finish <dossier-du-chantier>`, depuis la copie de travail de la branche de suivi, propre et sans commit non poussé : construit lui-même un commit dont le parent est la tête distante de la branche de suivi et où seul `report.md` change, dans un dossier de travail temporaire et avec les hooks git du projet, le pousse sans forcer (la copie de travail n'est pas écrite ; `git fetch origin` puis `git merge --ff-only origin/aic/batch-<chantier>` la met à jour), puis appelle `delivery.pr_update_cmd` (description de la PR de suivi, sous 4 000 octets, et sortie du brouillon). Sans cette clé, l'action est inscrite en tête du compte rendu. Code 5 : blocage nommé, l'état laissé est décrit ; relancer la commande une fois la cause levée.

Le compte rendu suit le contrat de la fiche : actions de l'opérateur d'abord et numérotées ; trois états de lot (« livré, à relire », « livré avec des décisions à valider », « non livré, à reprendre ») ; décisions en six lignes ; vérifié et non vérifié pour chaque lot ; langage du contrat de restitution ; lot ajouté signalé avec le lot demandeur et son besoin. Règle 7 : chaque action donne un geste précis (lien ou commande exacte, ce qu'il faut y faire, ce qui se passe ensuite), dont le refus d'une décision et la relance d'un lot ; l'adresse de la PR de suivi (`tracking_pr`) est en tête ; les mots du chantier sont expliqués en fin de compte rendu. La fusion reste à l'opérateur.
