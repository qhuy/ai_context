# Procédure interne — subagent-contract

**Goal** : encadrer toute délégation à des subagents Claude, Codex ou équivalents sans casser le scope primaire, la traçabilité feature et la compatibilité multi-agent.

**Role** : Contrat de délégation. Ne remplace ni le feature mesh, ni les checks, ni les handoffs.

**Procedure chain** : cadrage → **`.ai/workflows/subagent-contract.md`** → délégation bornée → intégration → docs/checks.

## Quand déléguer

Déléguer seulement si la tâche parallèle est autonome, bornée et utile sans bloquer la prochaine décision de l'agent principal.

Ne pas déléguer :

- la décision de scope primaire ;
- la création du HANDOFF ;
- une écriture dans un scope non confirmé ;
- une correction urgente dont le résultat bloque l'action suivante.

## Identité des agents

Chaque agent porte un emoji et un poste, pour que l'utilisateur sache toujours
qui parle et qui répond. La distribution est fixe, pour qu'on reconnaisse un
poste d'une session à l'autre.

| Emoji | Poste | Rôle technique | Missions typiques |
|---|---|---|---|
| 🧭 | Tech lead | session principale | coordonne, arbitre, répond à l'utilisateur |
| 🔎 | Chercheur | explorer | retrouver du code, une doc, la cause d'un problème |
| 🏛️ | Architecte | explorer | concevoir un plan, comparer des options |
| 🧐 | Relecteur | explorer | relire du code, auditer, contre-vérifier un constat |
| 🛡️ | Expert sécurité | explorer | revue de sécurité, données sensibles |
| 📊 | Analyste | explorer | mesurer, compter, chiffrer un coût |
| 🛠️ | Développeur | worker | écrire ou corriger du code |
| 🧪 | Testeur | worker | écrire et lancer des tests |
| ✍️ | Rédacteur | worker | écrire ou mettre à jour la documentation |

- La mission décide du poste, pas le type d'agent proposé par l'outil. Un
  agent qui lit seulement prend un poste `explorer` ; un agent qui écrit prend
  un poste `worker` (voir « Rôles »).
- L'identité complète s'écrit « <emoji> <poste> (<sujet>, <modèle>,
  <niveau>) », par exemple « 🔎 Chercheur (pages, Sonnet 5, niveau moyen) ».
  Le sujet, en un ou deux mots, dit sur quoi l'agent travaille et distingue
  deux agents au même poste. Un numéro ne s'ajoute que si deux agents
  partagent aussi le sujet.
- Le sujet est obligatoire. Le modèle et le niveau sont ceux réellement
  demandés au lancement ; chacun s'écrit seulement s'il est connu, sans être
  deviné. Exemple quand le niveau n'a pas été choisi : « 🔎 Chercheur (pages,
  Sonnet 5) ».
- L'identité complète figure dans l'annonce et dans le premier retour de
  l'agent ; ensuite, la forme courte « 🔎 Chercheur (pages) » suffit.
- Une mission sans poste adapté reçoit un poste parlant et un emoji absent de
  la table, annoncés avant le lancement.
- L'identité figure dans le briefing ; l'agent ouvre sa sortie par elle
  (ligne `Agent:` du contrat de sortie). Quand l'outil de lancement accepte un
  libellé libre (description courte côté Claude), ce libellé commence aussi par
  l'emoji et le poste. Quand il n'accepte qu'un nom technique (lettres
  minuscules, chiffres, soulignés), le nom reprend le poste et le sujet sans
  emoji, en minuscules sans accents, les espaces remplacés par des soulignés
  (`chercheur_pages`, `chercheur_export_video`). Si deux agents auraient le
  même nom, ajouter `_2`, `_3` ; un nom donné reste le même toute la session.
  L'identité complète apparaît alors dans l'annonce et les messages.
- Quand le Tech lead rapporte le travail d'un agent, chaque passage rapporté
  commence par l'identité de cet agent (« 🔎 Chercheur (pages) : … »). Dans un
  message qui mêle plusieurs voix, les phrases propres au Tech lead commencent
  par « 🧭 Tech lead : ». Un message sans agent délégué ne porte aucun préfixe.
- Même identité côté Claude et côté Codex dans l'annonce, le briefing, la
  sortie et les passages rapportés : c'est du texte simple.

## Annonce avant lancement

Avant de lancer un ou plusieurs subagents, l'agent principal annonce à
l'utilisateur, en texte simple valable pour Claude et Codex :

- le nombre d'agents lancés ;
- pour chacun : son identité complète (emoji, poste, sujet, puis modèle et
  niveau s'ils sont connus, voir « Identité des agents »), son rôle technique (`explorer` ou `worker`), sa mission en une phrase, et
  s'il lit seulement ou quels fichiers il peut modifier.

Un seul agent tient en une ligne ; pas d'arbre pour une délégation unique.
L'annonce ne dispense pas du contrat de sortie ci-dessous et ne vaut pas
HANDOFF. Forme détaillée : `.ai/agent/response-style.md`, section
« Transparence du contexte et des délégations ».

## Briefing

Le briefing est écrit par le modèle le plus cher de la chaîne et reste ensuite
dans le contexte du coordinateur. Mesuré le 2026-09-12 sur un lot de 36
délégations : il pèse environ 3,7 fois le résultat qu'il rapporte (non
re-mesuré depuis).

- Donner à l'agent son identité complète (voir « Identité des agents ») ; il
  ouvre sa sortie par elle, sans y ajouter un modèle ou un niveau qu'il ne
  connaît pas.
- Donner des pointeurs, pas du contexte recopié : chemins, question précise,
  write-set, forme de sortie attendue. L'agent lit lui-même ce qu'il lui faut.
- Ne pas recopier un extrait déjà lisible depuis un chemin cité.
- Grouper les missions voisines : chaque agent lancé recharge son contexte de
  départ avant d'agir.

## Rôles

### Explorer

- Lecture seule.
- Question précise.
- Sortie : réponse, fichiers consultés, incertitudes.
- Interdit : modification, suggestion de patch non demandée, exploration large.

### Worker

- Write-set explicite et disjoint.
- Contexte minimal : objectif, paths autorisés, fichiers interdits, checks attendus.
- Sortie : fichiers modifiés, décision prise, risques, checks lancés ou non lancés.
- Interdit : revert de changements tiers, édition hors assignation, changement de scope sans HANDOFF.

## Limites de fanout

- Par défaut : 0 ou 1 subagent.
- Un agent est le cas général ; un second agent améliore éventuellement la
  contre-vérification mais son absence ne bloque jamais un workflow. Toute
  procédure multi-agent définit un repli à un agent et le rend visible.
- Plusieurs subagents seulement si les write-sets sont disjoints ou si tous sont lecture seule.
- Des lots en parallèle seulement si leurs besoins sont aussi disjoints ; un
  besoin partagé passe d'abord par un lot de tête (voir « Chantier en
  plusieurs lots »).
- Ne pas dupliquer le même travail entre agent principal et subagent.
- Fermer un subagent dès que son résultat est intégré et jugé ✅ suffisant
  (voir « Retour et tri ») ; un agent en 🔁 reste ouvert pour être continué.

## Contrat de sortie

Chaque subagent doit produire :

```text
Agent: <emoji> <poste> (<sujet>[, <modèle>][, <niveau>])
RESULT: DONE | BLOCKED | PARTIAL
Scope:
Files read:
Files changed:
Decisions:
Risks:
Checks:
Next:
```

Les crochets marquent les champs à omettre quand ils ne sont pas connus.

## Retour et tri

- **Retour au fil de l'eau** : dès que l'outil prévient le coordinateur qu'un
  agent a terminé, le coordinateur rapporte ce retour sans attendre les
  autres, et dit combien d'agents restent en cours. Si l'outil ne prévient
  pas, rapporter chaque retour au moment où il est récupéré.
- **Tri de chaque retour**, même pour un agent unique : une ligne par agent,
  avec un verdict et sa raison. Le verdict ne résume pas le retour déjà
  rapporté.
  - ✅ **suffisant** : la réponse permet d'avancer ; dire pourquoi en quelques
    mots.
  - 🔁 **à continuer** : il manque quelque chose ; nommer les cibles précises
    de la suite.
  - ⛔ **bloqué** : l'agent ne peut pas conclure ; dire ce qui manque. Si c'est
    une décision ou un accès, le demander à l'utilisateur.
- **Le verdict du coordinateur décide de la suite**, même quand il diffère de
  l'état annoncé par l'agent (ligne `RESULT:`) : un agent qui se dit terminé
  peut être 🔁 à continuer, et un agent partiel peut suffire.
- **Agir sujet par sujet** : n'agir sur un sujet qu'après son ✅. Les sujets
  déjà ✅ et la réflexion du coordinateur avancent pendant qu'un autre sujet
  est en 🔁.
- **Continuer ou relancer** : un 🔁 s'adresse à l'agent existant quand il
  remplit les conditions de « Reprendre ou relancer un agent » ci-dessous ;
  sinon, un agent neuf reçoit un brief court.
- Le tri ne change pas le nombre d'agents : « Limites de fanout » reste la
  règle. Il juge la réponse de l'agent, pas ses fichiers : « Relecture après
  délégation » reste valable.

## Reprendre ou relancer un agent

Continuer un agent lui fait relire tout son historique à chaque appel. C'est
rentable juste après son retour, quand la suite vise ce qu'il vient de lire ;
c'est coûteux quand son historique est long ou que son cache a expiré.

- **Continuer l'agent existant** quand l'outil le permet (côté Claude, un
  message à un agent encore ouvert) et que toutes ces conditions tiennent : la
  suite complète sa propre mission (🔁 sur un manque nommé), elle porte sur
  des fichiers qu'il a déjà lus, elle arrive juste après son retour, et
  l'agent n'a pas encore été continué deux fois.
- **Lancer un agent neuf** dans tous les autres cas, notamment :
  - l'agent a rendu `DONE` et la suite est une autre étape, par exemple la
    correction de constats de revue ;
  - l'agent a déjà été continué deux fois ;
  - la suite arrive après une longue attente (revue adverse, suite de tests,
    réponse humaine) : son cache a probablement expiré et son historique se
    repaie en entier (Hypothèse sur la durée du cache, à vérifier par la
    mesure).
- **Brief court de l'agent neuf** : worktree et branche, fichier de revue ou
  retour précédent par son chemin, constats à traiter par leur numéro,
  write-set, checks attendus. Le code du worktree porte l'état du travail ;
  l'historique de l'agent précédent ne se recopie pas.
- Une règle de projet qui impose « la même session corrige ses constats » doit
  céder à celle-ci, sauf raison nommée dans le skill ; la signaler au
  mainteneur du skill.
- **Plafond d'historique : environ 250 000 jetons.** Au-delà, ni le
  coordinateur ni un agent ne continuent. Le coordinateur ouvre une session
  neuve avec un texte de reprise. Un agent rend la main (`PARTIAL`, avec ce qui
  reste à faire) et un agent neuf reprend sur un brief court. Un lot « gros et
  autonome » se découpe donc en étapes confiées à des agents courts : la
  session du lot coordonne, elle ne fait pas tout elle-même. Quand l'outil
  n'affiche pas la taille de l'historique, il n'existe pas de mesure fiable :
  sur une seule session, le plafond a été franchi entre le 25ᵉ et le 58ᵉ appel
  (médiane au 38ᵉ), un repère estimatif et non un seuil. Dans le doute, l'agent
  rend la main à la fin de l'étape en cours.
  - Preuve : sur une session Claude Code du dépôt consommateur bob-cadrage
    (mesure du 2026-12-02 : 1 session principale Opus, 30 sous-agents Sonnet,
    2 007 requêtes ; lecture en cache pondérée ×0,1, écriture en cache ×2,
    sortie ×5), la relecture de leur propre historique fait 66 % du coût
    pondéré des agents (44,5 M sur 67,4 M). 14 agents sur 30 ont dépassé
    250 000 jetons, le plus long 590 346 ; les cinq plus longs portent 52 % de
    la relecture.
  - Hypothèse à re-mesurer : le seuil vient d'une seule session. Registre,
    dans le dépôt source du gabarit ai_context et absent d'un projet généré :
    `.docs/pilots/2026-09-12-cout-execution-agents.md`.

## Chantier en plusieurs lots

S'applique dès que le coordinateur répartit un chantier en plusieurs lots
livrés séparément (pages, écrans, fiches), avec ou sans `aic-dev`. Chaque
étape mécanique du chantier repasse par la frontière de délégation
(`.ai/agent/response-style.md`), pas seulement le premier message.

- **Le lot porte sa boucle.** L'agent ou la session du lot enchaîne code,
  tests ciblés, suite complète, revue, au plus une ronde de correction, puis
  PR prête ou branche poussée. Il rend un retour court : verdict, branche ou
  PR, une ligne par famille de constats, réserves. Le coordinateur ne relaie
  pas chaque revue. Le retour recopie telles quelles les lignes de verdict que produit
  son parcours de revue : `BASELINE:` pour tout lot qui écrit du code ;
  `REVIEW_EVIDENCE:` dans les deux parcours (`.ai/scripts/check-review-evidence.sh`) ;
  `ADVERSE_REVIEW:` seulement pour le parcours revue adverse ; pour le parcours
  débat, la preuve équivalente est l'issue `consensus_auto` du débat
  (`.ai/workflows/dev.md`, étape 6) et la preuve `reviewer: debate`,
  `source: ai-debate <DID>` que `REVIEW_EVIDENCE:` valide
  (`.ai/workflows/dev.md`, étape 7 ; `.ai/workflows/dev-annexe.md`). Un retour
  sans la preuve de son parcours est 🔁 à continuer et ne fonde jamais un
  accord de commit.
  Rappel du plafond d'historique (« Reprendre ou relancer un agent ») : un
  lot qui approche d'environ 250 000 jetons se continue dans un agent ou une
  session neufs, pas dans le même.
- **Le coordinateur arbitre.** Il garde l'ordre des lots, les causes communes,
  les conflits de conception entre lots et le `go`. Il confie à un worker du
  barreau le plus bas qui tient : fusion sans conflit, application d'une
  résolution qu'il a décidée, lancement des gates, recette API ou SQL,
  création des PR. De ces étapes, il ne lit que les lignes de verdict
  (`BASELINE:`, `REVIEW_EVIDENCE:`, puis `ADVERSE_REVIEW:` ou l'issue du débat
  selon le parcours, résultat de recette).
- **Lot de tête avant le parallèle.** Quand plusieurs lots partagent un besoin
  qui n'existe pas encore (même mécanisme, même composant, même règle), un
  premier lot le construit en capacité commune
  (`.ai/rules/utility-reuse.md`) et passe sa revue ; les autres lots partent
  ensuite en parallèle et la réutilisent. Des write-sets disjoints ne suffisent
  pas : le besoin aussi doit l'être.
- **Revue bornée.** Une revue par lot, sur son delta complet, avant la PR,
  par le moyen qu'exige son niveau (`review-level.sh` ; débat pour `risky`
  quand il est disponible, sinon revue adverse). La règle borne le nombre de
  revues et de rondes, jamais le moyen, et ne change pas les conditions
  d'arrêt propres à chaque moyen.
  - `go` ou `go avec réserves` d'une revue adverse, ou consensus d'un débat :
    livrer ; les réserves vont dans la PR (« À vérifier avant merge ») ou
    dans le lot suivant.
  - `blocked` d'une revue adverse : une seule ronde de correction par un
    agent neuf (voir ci-dessus), puis une seule nouvelle revue adverse. Un
    second `blocked` rend la main à l'humain avec les constats restants. Un
    refus de livraison ou une régression tardive consomme cette même ronde
    (`.ai/workflows/dev-annexe.md`, « Ronde de correction »).
  - Débat : appliquer tels quels ses propres parcours, sans les résumer :
    issues et repli sur l'agent restant (`.ai/workflows/dev.md`, étape 6),
    ronde de correction et reprise après contrôle de livraison
    (`.ai/workflows/dev-annexe.md`, « Ronde de correction »). Toujours une
    seule ronde ; une issue qui n'y ouvre pas de correction rend la main à
    l'humain.
  - Ce sont les règles d'`aic-dev` (`.ai/workflows/dev.md`, étapes 5 et 6 ;
    `.ai/workflows/dev-annexe.md`, « Ronde de correction »), appliquées à
    tout lot, avec ou sans `aic-dev`.
- **Famille récurrente.** Quand des constats de même nature reviennent dans
  deux revues, du même lot ou de deux lots, ne plus corriger les cas un par
  un : une correction unique extrait la cause commune en capacité partagée,
  et le coordinateur prévient les lots encore en cours avant qu'ils ne la
  recopient.
- **Suite complète avant `DONE`.** Un worker qui écrit du code lance, après
  ses tests ciblés, `bash .ai/scripts/check-baseline-regression.sh` et
  recopie sa ligne `BASELINE:` dans `Checks:`. Elle coûte du temps, pas du
  contexte, et évite un cycle rouvert à l'intégration. Si elle rend
  `skipped`, l'écrire avec sa raison ; le coordinateur la lance alors une
  fois à l'intégration.
- **Sessions séparées.** Quand l'outil permet d'ouvrir un lot dans une session
  que l'humain peut suivre et piloter, un lot long peut y partir au lieu d'un
  sous-agent. Les règles ci-dessus restent les mêmes ; le gain vient du retour
  court, pas du type d'outil.
  - Fixer le modèle et le niveau à chaque lancement : sans réglage, la session
    hérite de ceux du coordinateur (documenté par l'outil de lancement de
    Claude Code : « Omit to inherit yours »). Un modèle ne change pas en cours
    de session : le changer réécrit tout l'historique en cache (voir
    `.ai/agent/response-style.md`, « Questions et choix du modèle »).
  - Le coordinateur peut ne recevoir que le début de la note de retour : elle
    s'ouvre donc par le verdict et par le chemin du fichier de suivi complet.
  - Le coordinateur relaie en entier. Quand une session lancée rend la main
    ou attend l'utilisateur, il lit son dernier message en entier (en
    remontant d'un message si le dernier n'est qu'une ligne de résultat),
    jamais le seul extrait de la note. Il transmet ensuite, dans cet ordre :
    ce qu'elle a fait et prouvé ; chaque demande qu'elle pose, mot pour mot
    quand c'est un texte à valider (message de commit, description) ; sa
    proposition ; puis son propre avis, en disant qu'il relaie. Il pose la
    question dans sa propre session, puis fait suivre la réponse de
    l'utilisateur à la session lancée en citant ses mots.
- **Option de chantier autonome** (`AI_CONTEXT_DEV_UNATTENDED=1`) : le
  `go` du coordinateur est le lancement du chantier ; la revue bornée devient
  la boucle sans plafond de `.ai/workflows/dev-annexe.md` ; un retour ⛔, une
  décision ou un besoin hors périmètre suivent le classement des situations
  d'arrêt de `.ai/workflows/dev-chantier.md`, sans question à l'utilisateur.

## Relecture après délégation

Le coordinateur ne relit pas le write-set d'un délégué pour contrôler son
travail : le contrat de sortie ci-dessus porte déjà les fichiers modifiés, les
décisions et les checks. Il relit seulement quand une preuve annoncée manque,
quand un check est rouge, ou quand il doit lui-même éditer ces fichiers.

## Cross-scope

Si un subagent découvre un besoin hors scope :

1. Il stoppe les écritures hors scope.
2. Il remonte le besoin à l'agent principal.
3. L'agent principal produit un HANDOFF explicite.
4. La session cible reprend seulement après confirmation.

Option de chantier autonome : pour un périmètre que la fiche annonce, l'ordre
des lots ou un lot complémentaire remplace la confirmation ; ailleurs, blocage
(`.ai/workflows/dev-chantier.md`).

## Validation

- Vérifier que Pack A ne charge pas ce fichier par défaut.
- Vérifier que les features impactées documentent les décisions.
- Lancer les checks ciblés avant ship.
