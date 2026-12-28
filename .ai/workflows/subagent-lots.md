# Procédure interne — chantier en plusieurs lots

Annexe de `.ai/workflows/subagent-contract.md`, dont toutes les règles restent valables.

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
  Rappel du plafond d'historique (« Reprendre ou relancer un agent » de
  `.ai/workflows/subagent-contract.md`) : un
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
    agent neuf (`.ai/workflows/subagent-contract.md`), puis une seule nouvelle revue adverse. Un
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
