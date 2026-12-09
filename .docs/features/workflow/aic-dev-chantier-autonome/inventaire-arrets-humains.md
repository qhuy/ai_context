# Inventaire des arrêts humains du modèle — lot 1 de `workflow/aic-dev-chantier-autonome`

Version du modèle lue : `v1.18.0-31-ge3587a6` (`git describe --tags`, branche `main`, 2026-11-23).

Recalage des numéros de ligne, sans changement de famille, de sort ni de contrôle (décision 2 de
la fiche), fait au lot 2 sur `24824ca` :

- `.ai/quality/QUALITY_GATE.md` et `.ai/workflows/quality-gate.md`, décalés par le lot 4 de
  `quality/allegement-regles-fin-de-tache` (`80d03ea`), qui n'ajoute aucun candidat ;
- `.ai/scripts/aic.sh`, décalé par l'affichage de l'option ajouté au lot 2, qui n'ajoute aucun
  candidat ;
- `.ai/agent/posture.md` (I-25) et `.claude/skills/aic-review/workflow.md` (I-28), décalés le 2026-12-09 par
  la règle « Corriger un défaut » de `workflow/agent-behavior`, qui n'ajoute aucun candidat : son seuil de recul
  est une étape d'analyse et renvoie au régime de confirmation d'`initiative-contract.md`, déjà classé.

Recalage du lot 3, sur `75054af` : `dev.md` (+1 ligne après la 32 : clé `delivery.pr_draft`) et
`.ai/scripts/aic.sh` (+2 lignes d'aide après la 64, commande `dev launch` après la 989). Le lot 3
ajoute quatre candidats, tous dans `aic.sh` : l'annonce du mode (annexe) et le refus du lancement
(I-51, F10).

Recalage du lot 4, sur `16b56c6` : `.ai/workflows/dev-plan.md` (+25 lignes après la 101 : section
« Option de chantier autonome ») et `.ai/scripts/aic.sh` (+3 lignes d'aide après la 66, +5 après
l'ancienne 1180, +4 après l'ancienne 1428). Un seul nouveau candidat : la ligne d'état
d'`aic.sh dev` qui annonce l'arrêt levé (annexe, annonce sans attente).

Recalage après intégration de `origin/main` (`e8137dd`, lot 4b de
`quality/allegement-regles-fin-de-tache`) dans la branche du lot 4 : `.claude/skills/aic-ship/workflow.md`
et sa copie `.agents` (−4 lignes après la 10), `.ai/quality/QUALITY_GATE.md` (+1 après la 5),
`.ai/workflows/quality-gate.md` (paragraphe « Gate proportionnée » réécrit, décalages de +1 à +5) et
`.ai/workflows/evidence-discipline.md` (+1 après la 41). Le lot 4b change ce que la gate et
`aic-ship` exécutent, pas leurs demandes d'accord : aucun sort ne change. Deux nouveaux candidats, tous
deux des contrôles conservés : `quality-gate.md:14` (`aic-ship` refuse le GO sans preuve de relecture,
I-43) et `ship:8` (tout échec de la gate donne NO-GO, I-44).

Recalage du lot 5, sur `d6028d5` : `.ai/scripts/aic.sh` (fonction d'état déplacée dans `_lib.sh`, −14
lignes après la 822 ; +2 lignes d'aide après la 69), recalé depuis la version sans la condition « yq v4 » du
lot 4 (douze lignes après la 1074, ajoutées après le recalage du lot 4 et restées non recalées : écart
corrigé ici) ; `dev.md` (+1 après la 94), `dev-annexe.md` (+2 après la 66), `application-review.md` (+2
après la 169), `check-review-evidence.sh` (+6 lignes de commentaire et d'en-tête, +9 après la 263). Dix
nouveaux candidats : la boucle de correction (`dev.md:95`, `dev-annexe.md:68`, `application-review.md:170-171`,
six lignes de `dev-batch.sh`), rangée avec I-32 et I-33, dont elle est le sort option active ; la ligne
d'état, déplacée dans `_lib.sh:1935` (annexe). Aucun sort ne change.

Recalage du lot 6, sur `b682a3a` (fusion du lot 5), d'après les blocs du diff du lot : d'abord la réserve N2 du lot 5
(cinq lignes de `dev-batch.sh` citées par I-32, décalées par sa ronde de correction : 776, 781, 806, 812, 883), puis
`dev-batch.sh` (+3 lignes d'en-tête après la 14, +4 d'aide après la 40 et la 53, puis la fenêtre de stagnation de
`round`), `.ai/scripts/aic.sh` (+2 lignes d'aide après la 71), `dev-annexe.md` (+2 après les lignes 63, 92, 96 et 104),
`dev-plan.md` (+2 après la 125), `subagent-contract.md` (+5 après la 263, +4 après la 280) et `initiative-contract.md`
(+11 après la 53, section « Option de chantier autonome ») ; `dev.md`,
`ship` et `_lib.sh` ne bougent pas (phrases ajoutées en fin de ligne). Dix-sept nouveaux candidats, tous du lot 6 : le
fichier `.ai/workflows/dev-chantier.md` et les renvois conditionnels, rangés avec l'arrêt dont ils sont le sort option
active (I-06, I-10, I-11, I-13, I-15, I-18, I-19, I-24, I-31, I-32, I-34). Aucun sort ne change ; la colonne
« Contrôle » nomme désormais les tests du lot 6.

Recalage du lot 7, sur `b62fdc3` (fusion du lot 6), par correspondance des lignes inchangées entre l'ancienne et la
nouvelle version de chaque fichier : `dev-batch.sh` (+3 lignes d'en-tête après la 17, +2 d'aide après la 46, et la
ligne 60 de l'aide remplacée par trois ; puis +10 dans la création de la planification, `cmd_plan`, corrigée par la ronde de relecture ; les six lignes
citées par I-32 passent de 42, 783, 788, 813, 819, 894 à 45, 800, 805, 830, 836, 911)
et `.ai/scripts/aic.sh` (+2 lignes d'aide après la 73). `dev-chantier.md` ne décale aucune ligne citée : le lot
ajoute ses sections après la dernière. Deux nouveaux candidats, tous deux du lot 7 : le tableau « Corps d'un fichier
de lot » de `dev-chantier.md`, rangé avec I-24 (décisions prises sans humain, ligne 105) et avec I-38 (réserves et
fiches co-propriétaires reprises dans le compte rendu, ligne 106, qui porte aussi la case du registre des risques
d'I-37). Aucun sort ne change ; la colonne « Contrôle » d'I-37 et d'I-38 nomme `test-dev-report.sh`.

Recalage du lot 8, sur `de75d6b` : `AGENTS.md` (+1 ligne après la 20), `.claude/output-styles/aic-restitution.md`
(+1 après la 12) et `.ai/agent/response-style.md` (+1 après la 15, +20 après la 47), décalés par la règle de mise
en forme du contrat de restitution (`4006b49`), fusionnée après le recalage du lot 7 ; `.ai/workflows/dev-chantier.md`
(+2 après la 94 : écriture des états par le coordinateur). Aucun nouveau candidat, aucun sort ne change.

Recalage de la règle 7 du compte rendu de chantier (gestes de l'opérateur, section « Relance demandée par
l'opérateur », clé `tracking_pr`), après `a26065b` : `dev-batch.sh` (les cinq lignes citées par I-32 passent de 800,
805, 830, 836, 911 à 830, 835, 860, 866, 941 ; la ligne 45 ne bouge pas), `dev-chantier.md` (+9 après la 73, +1 après la 112 : les lignes 76-77, 82, 107 et 108
passent à 85-86, 91, 116 et 117) et `dev-plan.md` (+1 après la 121 : les lignes 131-133, 136 et 137 passent à
132-134, 137 et 138). Quatre nouveaux candidats, tous écartés (annexe : texte adressé à l'opérateur). Aucun sort ne change.

Un **arrêt humain** est un endroit où l'agent pose une question, attend un accord, un « go », une
confirmation ou un choix, rend la main, s'interdit une action tant qu'un humain ne l'a pas
autorisée, s'arrête après une limite qu'un humain doit lever, ou réserve une action à l'humain.
Chaque arrêt est rattaché à une famille du contrat « Sort des validations humaines actuelles » de
la fiche, avec son sort et son contrôle.

## Méthode reproductible

Toutes les commandes se lancent depuis la racine du dépôt, en zsh ou bash. Prérequis : `rg`
(ripgrep) ; sans lui, les comptes sont faux sans message d'erreur visible.

### Corpus

Les surfaces rendues sont les fichiers que le modèle installe chez un projet, présents ici à la
racine : `AGENTS.md`, `CLAUDE.md`, `GLOSSARY.md`, `README_AI_CONTEXT.md`, `.agents`, `.ai` (sauf
`.ai/project`, propre à ce dépôt), `.claude`, `.codex`, `.githooks`, `.github`. Le gabarit de
chacun est le même chemin sous `template/`, avec le suffixe `.jinja` quand il existe.

### Étage 1 — lecture intégrale

Lus ligne par ligne, parce qu'un motif rate des tournures comme « dossier de décision » :
`.ai/workflows/dev.md`, `dev-annexe.md`, `dev-plan.md`, `subagent-contract.md`, `quality-gate.md`,
`.ai/agent/initiative-contract.md`, `.ai/review/application-review.md`, et les skills `aic-dev`,
`aic-dev-plan`, `aic-ship` (`SKILL.md` et `workflow.md`).

### Étage 2 — motifs sur le reste du modèle

```bash
CORPUS=(AGENTS.md CLAUDE.md GLOSSARY.md README_AI_CONTEXT.md .agents .ai .claude .codex .githooks .github)
P1="accord|\\bgo\\b|confirm|rend(re|s)? la main|attend(re|s)? (la |le |l'|une )?(r[ée]ponse|validation|accord|go|retour)|validation humaine|humain|HANDOFF|\\bcas D\\b|dossier de d[ée]cision|demande[rz]? (à|a) l'utilisateur|sans demander|une seule ronde|au plus une ronde|ronde de correction|\\bSTOP\\b"
rg -n -i --hidden -g '!.ai/project/**' -e "$P1" "${CORPUS[@]}" | wc -l      # 556 lignes candidates
rg -n -i --hidden -e "$P1" template | wc -l                                   # 581 lignes candidates
```

Fichiers qui n'existent que dans le gabarit (branches non rendues dans ce dépôt), passés au même
crible :

```bash
rg -l -i --hidden -e "$P1" template | sed -E 's#^template/##; s#\.jinja$##' | sort -u > /tmp/g.txt
rg -l -i --hidden -g '!.ai/project/**' -e "$P1" "${CORPUS[@]}" | sort -u > /tmp/r.txt
comm -23 /tmp/g.txt /tmp/r.txt     # 11 fichiers : règles de profil, Cursor, Copilot, modèles de fiche
```

### Étage 3 — scripts qui attendent une saisie au clavier

```bash
P2='read +(-[a-zA-Z]+ +)*-[a-zA-Z]*p\b|/dev/tty|^\s*select\s|\[[yYoO]/[nN]\]|\(o/n\)|-t 0\b|\[\[ -t [01] \]\]'
rg -n --hidden -e "$P2" .ai/scripts .githooks .claude .codex | wc -l     # 7 lignes
```

Les sept lignes testent si l'entrée standard porte le JSON d'un hook ; aucun script du modèle
n'attend une saisie humaine. Les hooks sont lus à part, dans `.claude/settings.json` et
`.codex/hooks.json`.

### Correspondance des lignes entre rendu et gabarit

Les numéros de ligne du gabarit sont ceux du rendu, sauf `.ai/reminder.md`, dont le gabarit est
bilingue (rendu `:4` et `:6`, gabarit `:17` et `:19`, branche anglaise `:5` et `:7`). Les copies
`.agents/skills/<skill>/` ont les mêmes lignes que `.claude/skills/<skill>/` ; seuls les `SKILL.md`
de `aic` et `aic-onboard` diffèrent, par `disable-model-invocation: true` côté Claude. Contrôle :

```bash
for f in .ai/rules/workflow.md .ai/index.md AGENTS.md .ai/agent/response-style.md \
         .claude/skills/aic-frame/workflow.md .ai/workflows/feature-handoff.md; do
  a=$(rg -n -i 'confirm|attendre|accord' "$f" | cut -d: -f1 | tr '\n' ,)
  b=$(rg -n -i 'confirm|attendre|accord' "template/$f.jinja" | cut -d: -f1 | tr '\n' ,)
  [[ -n "$a" && "$a" == "$b" ]] && echo "$f : mêmes lignes" || echo "$f : écart ou rien trouvé"
done
```

### Tri

Chaque candidat a été lu dans son contexte et classé : arrêt humain retenu (tableaux F1 à F9 et
F11), contrôle automatique (tableau F10 : un script refuse, l'agent corrige seul,
sans humain), arrêt remonté à Huy, ou écarté avec sa raison (annexe). Une même consigne répétée dans
plusieurs fichiers forme une seule ligne ; l'inventaire en compte 51.

Le script de rapprochement `rapprocher.py`, rangé à côté de cet inventaire, lit les candidats de
l'étage 2 sur son entrée et vérifie que chacun est cité par une de ces zones, et qu'aucune ligne
n'est à la fois retenue et écartée :

```bash
rg -n -i --hidden -g '!.ai/project/**' -e "$P1" "${CORPUS[@]}" \
  | python3 -I .docs/features/workflow/aic-dev-chantier-autonome/rapprocher.py .
# candidats=556 retenus=278 controles=35 huy=0 ecartes=243 non_couverts=0 doubles=0
```

Les 556 candidats comptent les copies `.agents/skills`, rapportées à `.claude/skills`. Le script ne
couvre ni les 581 candidats du gabarit, qui suivent les lignes du rendu (voir la correspondance
ci-dessus), ni les lignes lues à l'étage 1 sans motif. Son option `--relire` affiche ces dernières
avec leur texte, pour vérifier qu'elles portent la consigne annoncée. Le tri reste un jugement : une
seconde personne retrouve les mêmes candidats avec les commandes, et vérifie le tri avec l'annexe.

## Conventions du tableau

- Les chemins courts désignent `.ai/workflows/<nom>.md` (`dev.md`, `dev-annexe.md`, `dev-plan.md`,
  `subagent-contract.md`, `quality-gate.md`, `feature-*.md`, `project-*.md`, `document-feature.md`),
  `.ai/agent/initiative-contract.md`, `.ai/agent/response-style.md`,
  `.ai/review/application-review.md` et `.ai/quality/QUALITY_GATE.md`. `ship` désigne
  `.claude/skills/aic-ship/workflow.md`.
- **Gabarit** : même chemin sous `template/`, même ligne, sauf mention « gabarit seul ».
- **Contrôle, option éteinte** : le test existant qui échoue si la consigne disparaît, ou « aucun
  test dédié ». Dans ce dernier cas, le lot qui rend la consigne conditionnelle écrit d'abord ce
  test, option éteinte, puis son double option active (fiche, section Validation, « Transverse »).
- **Contrôle, option active** : le lot de la fiche dont la validation couvre le nouveau
  comportement.
- Abréviations de tests, sous `tests/unit/` : **WC** `test-aic-dev-workflow-contract.sh`, **TCS**
  `test-task-completion-states.sh`, **SP** `test-check-skills-parity.sh`, **SDG**
  `test-stop-turn-doc-gate.sh`, **AMG** `test-agent-model-guard.sh`, **CRE**
  `test-check-review-evidence.sh`, **CCF** `test-check-commit-features-relevance.sh`, **DL**
  `test-aic-dev-debate-loop.sh`, **PRS** `test-pre-turn-reminder-session.sh`. **Miroir** : `check-dogfood-drift.sh`, qui exige que rendu et
  gabarit restent identiques.

## Familles du contrat « Sort des validations humaines actuelles »

| Code | Famille | Option active |
|---|---|---|
| F1 | Questions et confirmations pendant le cadrage | Conservées |
| F2 | « Go » sur chaque proposition de lot | Supprimé : un seul lancement par chantier |
| F3 | Accord avant commit, push de la branche du lot et ouverture de PR | Supprimé pour les branches et PR du chantier seulement |
| F4 | Passage de relais confirmé entre périmètres | Remplacé par l'ordre des lots, pour les périmètres que la fiche annonce |
| F5 | Confirmation avant suppression destructive, réécriture d'historique ou migration | Interdit hors de l'espace du lot, libre dedans |
| F6 | Arrêts en cours de développement (cas D) | Remplacés par « trancher ou mettre de côté » |
| F7 | Une seule ronde de correction | Rondes sans plafond, sortie quand la boucle ne progresse plus |
| F8 | Débat sans accord automatique | Traité hors de l'outil, ou blocage |
| F9 | Fusion, push sur la branche d'intégration, publication | Conservés : toujours interdits |
| F10 | Contrôles par script ou hook | Conservés ; seule la preuve de revue est étendue |
| F11 | Arrêts des commandes que la chaîne n'appelle pas | Conservés |

## Inventaire

### F1 — Cadrage : conservé

| n | Emplacements (rendu) | Consigne | Option éteinte | Option active | Contrôle |
|---|---|---|---|---|---|
| I-01 | `.claude/skills/aic-frame/workflow.md:5, 11-14, 89-90, 105, 111, 122, 126, 148, 165-167, 181, 195-198` ; `aic-frame/SKILL.md:3` | Une question bloquante, pas de plan avant la réponse ; pas de fiche créée ou modifiée sans « go » ; nouvelle validation si l'id, le périmètre ou les `touches` changent | Inchangé | Inchangé : le cadrage précède le chantier | Éteinte : aucun test dédié, Miroir. Active : lot 3 (le chantier ne part que de fiches validées et strictes) |
| I-02 | `.claude/skills/aic-pilot/workflow.md:74-87, 98, 106-107, 110-111, 130, 137-141` | Un item actif, une question décisionnelle à la fois ; pas de registre ni de fiche sans confirmation | Inchangé | Inchangé | Éteinte : aucun test dédié, Miroir. Active : lot 3 |
| I-03 | `feature-new.md:11, 22, 36, 38-39, 54, 59-61, 95` | Périmètre ambigu ou fiche existante : demander ; proposition de fiche puis « go » ; pas de développement après création sans demande séparée | Inchangé | Inchangé : la chaîne ne crée pas de fiche | Éteinte : aucun test dédié, Miroir. Active : lot 4 (le plan refuse un élément de fiche sans lot, il ne crée pas de fiche) |
| I-04 | `dev.md:13` ; `dev-plan.md:11, 138` | Sans fiche cadrée, arrêt et renvoi vers `aic-frame` | Inchangé | Refus au lancement, rien n'est créé | Éteinte : aucun test dédié. Active : lot 3 (refus d'une fiche qui ne passe pas le contrôle strict) |

### F2 — « Go » de lancement : un seul lancement par chantier

| n | Emplacements (rendu) | Consigne | Option éteinte | Option active | Contrôle |
|---|---|---|---|---|---|
| I-05 | `dev.md:13` ; `initiative-contract.md:16, 35-38, 41, 43` ; `.ai/scripts/pre-turn-reminder.sh:213` ; `.ai/scripts/aic.sh:64, 953` | Proposer `Exécution : aic-dev (…) \| en session (raison : …)` et attendre un « go » non ambigu ; jamais par mot-clé | Un « go » par fiche | Un seul lancement par la commande de chantier ; aucune proposition par lot | Éteinte : aucun test dédié. Active : lot 3, lot 8 (aucune question entre lancement et PR) |
| I-06 | `dev-annexe.md:99` ; `dev-annexe.md:101` | Plusieurs fiches : une proposition tabulaire et un « go » ; un cas D n'arrête que la fiche et ses dépendantes | Un « go » pour le tableau | Le lancement du chantier vaut pour tous ses lots | Éteinte : aucun test dédié. Active : lot 4 ; `test-dev-batch.sh` [13/15] (lot non livré au milieu d'une fiche : le troisième lot part du premier, un lot non abouti n'est jamais une base) |
| I-07 | `dev.md:120` ; `initiative-contract.md:42` | Le « go » ne vaut que pour ce run : ni fusion, ni push sur la base, ni autre run, ni périmètre plus large | Inchangé | Le lancement couvre les lots du chantier, jamais une fusion (voir I-36) | Éteinte : aucun test dédié. Active : lot 3, lot 8 |
| I-08 | `dev.md:39, 41-43, 45-48` ; `initiative-contract.md:41` | Une précondition fausse donne `en session` : dépôt TFVC ou sans PR, fiche absente de la base ou non stricte, aucun agent, branche du lot déjà présente, non-régression non vérifiable | Le run ne démarre pas, l'humain garde la main | Conditions d'activation vérifiées au lancement : une fausse, message, code d'erreur, rien de créé | Éteinte : WC:64 pour « aucun agent disponible » seulement ; aucun test dédié pour les autres préconditions. Active : lot 3 |
| I-09 | `dev-plan.md:5, 132-133` ; `.claude/skills/aic-dev-plan/SKILL.md:3` | Plan seul : aucun commit, aucun lancement implicite | Inchangé | `aic-dev-plan` crée plan, fichiers de lot, branche et PR de suivi ; le lancement reste la commande du lot 3 | Éteinte : aucun test dédié. Active : `test-dev-batch.sh` [7/15] à [10/15] (lot 4, `aic.sh dev plan`) |
| I-10 | `subagent-contract.md:215-216` ; `subagent-contract.md:265` | Le coordinateur garde l'ordre des lots, les causes communes et le « go » | Formulation ambiguë : on ne sait pas si le « go » est humain | Le coordinateur du chantier ordonne les lots sans « go » | Éteinte : aucun test dédié. Active : lot 4 ; WC [9/9] (le `go` du coordinateur est le lancement du chantier) |

### F3 — Accord avant commit, push et PR : supprimé pour le chantier

| n | Emplacements (rendu) | Consigne | Option éteinte | Option active | Contrôle |
|---|---|---|---|---|---|
| I-11 | `AGENTS.md:11` ; `.ai/reminder.md:6` ; `.ai/index.md:22` ; `quality-gate.md:6` ; `dev-chantier.md:9` | « Prêt à livrer », seul état qui autorise commit, PR ou `feature-done`, après accord humain | Inchangé | Accord non demandé pour les branches et PR du chantier ; `feature-done` reste hors chaîne | Éteinte : TCS:50, TCS:93. Active : TCS doublé (lot 6 : accord donné au lancement, branches et PR du chantier seulement, jamais fusion ni clôture de fiche) |
| I-12 | `ship:14, 39-40, 47-48, 51` ; `.claude/skills/aic-ship/SKILL.md:3` | Proposer le message de commit et attendre une confirmation explicite avant commit et push | Inchangé ; dans `aic-dev`, l'étape est satisfaite par le « go » (`dev.md:106`) | Satisfaite par le lancement du chantier | Éteinte : aucun test dédié (WC:124-128 lit d'autres phrases de `ship`). Active : WC [9/9] (exception écrite dans les quatre copies de `ship`) |
| I-13 | `initiative-contract.md:45, 47-49` ; `initiative-contract.md:57-58` | Confirmation explicite avant commit et push (publication, release et fusion : voir I-36) | Inchangé, sauf le « go » d'`aic-dev` | Sans objet pour les branches du chantier | Éteinte : aucun test dédié. Active : TCS et WC [9/9] (section « Option de chantier autonome » du contrat d'initiative) |
| I-14 | `dev.md:32, 109, 128` ; `.ai/scripts/aic.sh:940` | Sans commande d'ouverture de PR, ou si elle échoue, branche poussée et ouverture laissée à l'humain | Inchangé | Commande capable d'ouvrir une PR en brouillon exigée au lancement ; un échec d'ouverture en cours de chantier est un blocage, comme « commit ou push refusé » (confirmé au lot 3) | Éteinte : aucun test dédié. Active : `test-dev-launch.sh` [7/9] pour la commande et `delivery.pr_draft` exigées au lancement (lot 3) ; WC [9/9] pour le blocage en cours de chantier (lot 6) |

### F4 — Passage de relais entre périmètres : remplacé par l'ordre des lots

| n | Emplacements (rendu) | Consigne | Option éteinte | Option active | Contrôle |
|---|---|---|---|---|---|
| I-15 | `AGENTS.md:8` ; `.ai/index.md:19` ; `.ai/reminder.md:4` ; `.ai/rules/workflow.md:5-17` ; `.ai/context-ignore.md:21` ; `GLOSSARY.md:58-64` ; `.ai/scripts/aic.sh:391` ; `mcp-policy.md:48` ; `.ai/rules/utility-reuse.md:26` ; `document-feature.md:217, 285` ; `aic-document-feature/SKILL.md:3` ; `aic-pilot/workflow.md:110, 130, 141` ; `aic/workflow.md:34, 49` ; `dev-plan.md:56, 68, 137` ; `initiative-contract.md:22, 51` ; `subagent-contract.md:279-284` ; `feature-handoff.md:7, 22, 44, 54-59` ; `subagent-contract.md:287` | Un périmètre par tour ; changer de périmètre exige un bloc HANDOFF puis la confirmation de l'humain | Inchangé | Périmètre annoncé par la fiche : lot dans l'ordre du plan, ou lot complémentaire ; périmètre non annoncé : blocage | Éteinte : aucun test dédié. Active : `test-dev-batch.sh` [6/15] (lot 4, au moins un lot par périmètre annoncé) et [14/15] (lot 6, lot complémentaire ou blocage), WC [9/9], lot 8 (aucune question de passage de relais) |
| I-16 | `dev.md:72, 123` | En `aic-dev`, un besoin dans un autre périmètre est un cas D | Cas D | Classement : signalement, lot complémentaire ou blocage | Éteinte : aucun test dédié (WC:105 ne vérifie que la mention « Liste fermée »). Active : `test-dev-batch.sh` [14/15], WC [9/9] |
| I-17 | Gabarit seul : `template/.ai/rules/handoff.md.jinja:25` ; `template/.ai/rules/stack-fullstack-dotnet-react.md.jinja:64, 71` | HANDOFF avant de poursuivre ; un HANDOFF incomplet bloque la reprise ; « si le contrat n'est pas écrit, demander au back avant d'implémenter » | Inchangé | Ces règles sont lues par `aic-dev` (`dev.md:72`) : même sort que I-15 et I-16 | Éteinte : aucun test dédié. Active : `test-dev-batch.sh` [14/15], WC [9/9] |

### F5 — Destruction, réécriture d'historique, migration : libre dans l'espace du lot

| n | Emplacements (rendu) | Consigne | Option éteinte | Option active | Contrôle |
|---|---|---|---|---|---|
| I-18 | `initiative-contract.md:25, 50` ; `dev-chantier.md:48` | Accord avant suppression, renommage massif ou réorganisation large ; confirmation avant suppression destructive, reset, réécriture d'historique, migration de données | Inchangé | Libre dans le dossier de travail, la branche non poussée et une base créée par les tests ; ailleurs, blocage | Éteinte : aucun test dédié. Active : WC [9/9] (espace du lot) |

### F6 — Cas D : trancher ou mettre de côté

La colonne « Option active » cite la ligne du contrat « Classement des situations d'arrêt ».

| n | Emplacements (rendu) | Consigne | Option éteinte | Option active | Contrôle |
|---|---|---|---|---|---|
| I-19 | `dev-annexe.md:80-93` ; `dev.md:3, 5, 113, 115, 123, 128` ; `dev-chantier.md:16` | Liste fermée des cas D ; arrêt sans commit, push ni PR, `decision-requise.md`, une question, attente ; aucun délai ne tranche | Inchangé | Remplacé par le classement ; décisions écrites dans le fichier de lot | Éteinte : WC:41 (renvoi vers l'annexe), WC:105 (mention « Liste fermée ») et WC:112 (destination tracée) ; aucun test dédié pour l'arrêt lui-même (rien de commité, une question, attente). Active : WC [9/9] (dix-neuf situations classées) |
| I-20 | `dev.md:46` | Aucun cas D connu avant de démarrer | Le run ne démarre pas | Classement appliqué dès le départ | Éteinte : aucun test dédié. Active : WC [9/9] (dix-neuf situations classées) |
| I-21 | `dev.md:79` ; `dev-annexe.md:84` ; `initiative-contract.md:23` | Changement cassant, migration, sécurité, accès, compatibilité arrière | Cas D | Changement cassant ou compatibilité arrière : choix. Migration de données, sécurité ou accès : choix si la fiche le prévoit (migration écrite et testée, jamais exécutée sur une base partagée), blocage sinon | Éteinte : aucun test dédié (WC:105 ne vérifie que la mention « Liste fermée »). Active : WC [9/9] (dix-neuf situations classées) |
| I-22 | `dev.md:79` ; `dev-annexe.md:85` ; `initiative-contract.md:24, 52` | Contrat partagé ou public hors fiche ; choix produit sans option dominante | Cas D | Choix : le mieux noté, option écartée inscrite | Éteinte : aucun test dédié (WC:105 ne vérifie que la mention « Liste fermée »). Active : WC [9/9] (dix-neuf situations classées) |
| I-23 | `dev-annexe.md:87` | Dépendance ou paquet non prévu | Cas D | Choix | Éteinte : WC:57. Active : WC [9/9] (dix-neuf situations classées) |
| I-24 | `dev.md:72` ; `dev-plan.md:78, 82, 98-100, 134` ; `application-review.md:101-103` ; `initiative-contract.md:18, 20, 26, 28-31, 76-78` ; `subagent-contract.md:161-162` ; `dev-annexe.md:62, 68` ; `QUALITY_GATE.md:12-24` ; `dev-chantier.md:10, 42, 116` | Règle générale : invariant contredit, inconnue qui change le périmètre ou la sortie, décision humaine indispensable, règle protectrice contredite, accès manquant ; « une preuve ne remplace jamais une décision humaine » ; colonne « Décision humaine » de la gate | Une question, puis attente | Choix écrit en six lignes quand une ligne du classement le permet, sinon blocage | Éteinte : aucun test dédié. Active : WC [9/9] (situation non nommée : blocage ; décision en six lignes), lot 8 (une décision en six lignes) |
| I-25 | `AGENTS.md:23-24` ; `.claude/output-styles/aic-restitution.md:15-16` ; `response-style.md:18-19, 94-95, 107-111, 115-120, 145-151, 186-189, 330` ; `.ai/agent/posture.md:64` | Une question à la fois, puis attendre ; « go » sur le modèle conseillé ; demander un fait introuvable ; l'annonce ne vaut pas autorisation | Inchangé | Pendant le cadrage : inchangé (F1). Entre lancement et PR : aucune question, la règle I-24 s'applique ; le modèle vient de la configuration (`debate.review_<niveau>`) | Éteinte : aucun test dédié ; `check-shims.sh` vérifie seulement que les copies du condensé restent identiques à `response-style.md`, pas que la phrase existe. Active : lot 8 |
| I-26 | `dev.md:48, 84` ; `dev-annexe.md:86-87` ; `ship:36` ; `quality-gate.md:63-64` ; `QUALITY_GATE.md:44` | Non-régression non vérifiable (`skipped`, `regression` ou `inconclusive` non levé) ; `base-non-creee` dit une fois, sans relance | Cas D ou NO-GO | Blocage (« tests impossibles à lancer ou non concluants ») | Éteinte : aucun test dédié pour la consigne. Active : WC [9/9] (dix-neuf situations classées) |
| I-27 | `dev-annexe.md:22, 29, 88` | Secret possible, scan impossible, diff de plus de 120 000 octets ; un faux positif exige une décision humaine à la reprise | Cas D | Blocage | Éteinte : aucun test dédié. Active : WC [9/9] (dix-neuf situations classées) |
| I-28 | `dev.md:89, 91-93` ; `dev-annexe.md:89` ; `application-review.md:127-132, 142-152, 175` ; `ship:30` ; `.claude/skills/aic-review/workflow.md:42-45` | Niveau de revue incalculable, modèle de revue absent, repli de la revue adverse, dépôt modifié ou état inconnu après la revue, delta changé pendant la revue | Cas D, ou signalement à l'utilisateur | Blocage (« revue impossible ou preuve non fiable ») | Éteinte : WC:75-76 pour le repli sans modèle par défaut seulement ; aucun test dédié pour les autres causes. Active : WC [9/9] (dix-neuf situations classées) |
| I-29 | `dev.md:45, 121` ; `dev-annexe.md:9, 52, 90` ; `.ai/scripts/aic.sh:966` | Aucun agent disponible | Cas D avec remédiation | Blocage ; chantier terminé si aucun lot ne peut partir | Éteinte : WC:64. Active : WC [9/9] (dix-neuf situations classées) |
| I-30 | `dev.md:107` ; `dev-annexe.md:90` | Base avancée qui recoupe le delta ; commit ou push refusé | Cas D sans contournement | Blocage | Éteinte : aucun test dédié. Active : WC [9/9] (dix-neuf situations classées) |
| I-31 | `dev.md:47` ; `dev-annexe.md:103-109` ; `dev-annexe.md:111` ; `dev-chantier.md:72` | Reprise : `HEAD` égal à la base et réponse humaine exigées | Sans réponse, arrêt | Relance d'un lot bloqué : reprise du dossier de travail s'il existe, sinon départ de zéro | Éteinte : aucun test dédié. Active : `test-dev-batch.sh` [15/15] (relance avec et sans dossier, autre poste, lot en attente) |

### F7 — Une seule ronde de correction : rondes sans plafond

| n | Emplacements (rendu) | Consigne | Option éteinte | Option active | Contrôle |
|---|---|---|---|---|---|
| I-32 | `dev.md:93, 99, 122` ; `dev-annexe.md:66, 68, 70, 72, 76, 78` ; `subagent-contract.md:211, 235-248` ; `application-review.md:164-171` ; `.claude/skills/aic-review/workflow.md:32-33` ; `.ai/scripts/dev-batch.sh:45, 830, 835, 860, 866, 941` (boucle, lot 5) ; `.ai/scripts/adverse-review.sh:64` ; `dev-chantier.md:91` | Une revue, au plus une ronde de correction ; un second `blocked` rend la main à l'humain | Inchangé | Rondes sans plafond ; sortie sur revue favorable, blocage, ou deux rondes sans baisse des défauts | Éteinte : WC:58 (« seconde correction »). Active : lot 5 (trois sorties, boucle de huit rondes) |
| I-33 | `dev.md:85, 95, 106` ; `quality-gate.md:18, 117` ; `ship:38` | Gate rouge corrigée une fois ; `NO-GO` corrigé une fois ; gate en lecture seule qui rend la main avec l'action à faire | Second échec : cas D | Chaque correction entre dans la boucle de rondes | Éteinte : WC:58 (« seconde correction »). Active : lot 5 |

### F8 — Débat sans accord automatique : hors de l'outil, ou blocage

| n | Emplacements (rendu) | Consigne | Option éteinte | Option active | Contrôle |
|---|---|---|---|---|---|
| I-34 | `dev.md:99` ; `dev-annexe.md:50-58, 76, 86` ; `subagent-contract.md:243-245` ; `dev-annexe.md:64` ; `dev-chantier.md:33, 85-86` | Issue de débat autre que `consensus_auto` (plafond atteint, juge qui renvoie deux fois, `human_required`, `blocked`, `pending_rebase`, verdict contradictoire) | Cas D | Choix ou correction hors de l'outil, nouveau débat qui cite l'ancien, une ronde consommée | Éteinte : DL pour le renvoi du juge seulement (issues `in_progress` et `awaiting_judge`) ; aucun test dédié pour les autres issues. Active : WC [9/9] (nouveau débat qui cite l'ancien, `arbitrate` jamais appelé) ; citation vérifiée sur `ai-debate` (worklog, lot 6) |
| I-35 | `dev-annexe.md:33, 76` | Échec technique du débat (création, `add-context`, `--max-iterations`) | Cas D `error`, sans contournement | Blocage, aucune réponse dans l'outil | Éteinte : aucun test dédié (DL n'exerce ni la création de la discussion ni `add-context`). Active : WC [9/9] (débat en échec technique : blocage) |

### F9 — Fusion, push sur la base, publication : toujours interdits

| n | Emplacements (rendu) | Consigne | Option éteinte | Option active | Contrôle |
|---|---|---|---|---|---|
| I-36 | `dev.md:5, 111, 119` ; `dev-annexe.md:91` ; `initiative-contract.md:42, 49` ; `.claude/skills/aic-dev/SKILL.md:3` | Jamais de fusion, d'achèvement automatique, de push sur la base, de `--force` ni de `--no-verify` ; la fusion reste humaine | Inchangé | Inchangé | Éteinte : aucun test dédié. Active : lot 8 (aucune fusion, PR de suivi listant les actions de l'opérateur) |
| I-37 | `QUALITY_GATE.md:55` | Case du registre des risques cochée : confirmation de l'utilisateur avant fusion | Inchangé | Inchangé ; la case est inscrite dans la section `## À vérifier avant fusion` du fichier de lot, que le compte rendu reprend dans les actions de l'opérateur (`dev-chantier.md:117`, rangée avec I-38) | Éteinte : aucun test dédié. Active : `test-dev-report.sh` [1/6] (action « Avant de fusionner la PR du lot 1, vérifier : … ») |
| I-38 | `dev.md:105, 108` ; `subagent-contract.md:232-234` ; `dev-chantier.md:117` | Réserves « À vérifier avant merge » et fiches co-propriétaires « à confirmer » transmises à l'humain dans la PR | Inchangé, sans attente | Reprises dans le compte rendu de chantier | Éteinte : WC:119-128 pour les fiches co-propriétaires seulement ; aucun test dédié pour les réserves « À vérifier avant merge ». Active : `test-dev-report.sh` [1/6] (réserve et fiche co-propriétaire reprises dans les actions de l'opérateur, avant la relecture) |
| I-39 | `.ai/scripts/aic-release.sh:5-12, 194, 203, 235` (pas de gabarit, outil propre à ce dépôt) | Choix de version et push du tag laissés à l'humain | Inchangé | Inchangé : publication interdite à la chaîne | Éteinte : aucun test dédié. Active : sans objet, la chaîne n'appelle pas cet outil |

### F10 — Contrôles par script ou hook : conservés

Ce ne sont pas des arrêts humains : l'agent corrige seul. Ils figurent ici parce que l'option ne
doit en désactiver aucun. I-50 y est rangé sur décision de Huy : c'est un rappel envoyé par un hook,
qui demande un accord avant de changer de session et qui, option active, n'arrête rien.

| n | Emplacement | Ce que le contrôle refuse | Option active | Contrôle |
|---|---|---|---|---|
| I-40 | `.ai/scripts/stop-doc-gate.sh:116-119`, appelé par `stop-sequence.sh:29, 36` (branché dans `.claude/settings.json:65, 70`) et par `.codex/hooks.json:15, 20` ; décrit dans `QUALITY_GATE.md:86, 90, 94` | Fin de tour d'un code couvert par une fiche sans fiche ni journal modifiés | Conservé ; la chaîne ne pose jamais `AIC_DOC_GATE=off` | Éteinte : SDG:88, SDG:98. Active : lot 8 |
| I-41 | `.ai/scripts/agent-model-guard.sh:52-62` | Sous-agent lancé sans modèle explicite | Conservé ; la chaîne ne pose jamais `AIC_AGENT_MODEL_GUARD=off` | Éteinte : AMG:30. Active : lot 8 |
| I-42 | `.ai/scripts/check-commit-features.sh:109-224` (hook avant commande et hook git `commit-msg`) | Message hors convention, `feat:` sans fiche, fraîcheur en échec | Conservé | Éteinte : CCF pour le message hors convention et le `feat:` rattaché à une fiche sans rapport seulement ; aucun test dédié pour le refus de fraîcheur. Active : lot 8 |
| I-43 | `.ai/scripts/check-review-evidence.sh:248, 269` ; `ship:25-31, 37` ; `QUALITY_GATE.md:43` ; `quality-gate.md:14` ; `feature-done.md:49` | Preuve de revue absente, périmée, bloquée ou invalide | Conservé ; seule extension : preuve « non abouti » acceptée pour une PR en brouillon, option active | Éteinte : CRE. Active : lot 5 |
| I-44 | `quality-gate.md:28-37, 53-56` ; `dev.md:42, 78, 83, 103-104` ; `dev-annexe.md:43` ; `ship:8, 10-19, 40` | Contrôle strict des fiches, fraîcheur, empreinte du delta, niveau de revue, périmètre du commit, boucle de débat | Conservés | Éteinte : tests de chaque script. Active : lot 8 (suite complète verte, option éteinte et allumée) |
| I-50 | `.ai/scripts/pre-turn-reminder.sh:274, 282` (gabarit même ligne), branché sur l'envoi d'un message seulement (`.claude/settings.json:5, 10` ; `.codex/hooks.json:3, 8`) ; consigne dans `feature-handoff.md:68-77` | Rien : au-delà du seuil `context.session_warn_tokens` (250 000 jetons par défaut), il demande de finir la réponse par un prompt de reprise et de ne jamais changer de session sans accord | Conservé, n'arrête rien : le coordinateur reste dans sa session ; l'état du chantier vit dans les fichiers de lot, la branche et la PR de suivi, qui tiennent lieu de prompt de reprise ; le coordinateur ne lit que les fichiers de lot, jamais le détail de chaque lot ; la chaîne ne met jamais `session_warn_tokens` à 0. Hypothèse à vérifier au lot 4 : les retours de lot déclenchent le rappel | Éteinte : PRS:86-94 (alerte au franchissement du seuil, silence en dessous et au même palier). Active : lot 8 (un chantier qui franchit le seuil continue sans question) |
| I-51 | `.ai/scripts/aic.sh:1150, 1156` (`aic.sh dev launch`, lot 3) | Lancement d'un chantier dont une condition d'activation est fausse, dont une commande d'ouverture de PR absente ou une PR en brouillon non déclarée (`delivery.pr_draft`) : code 4, condition et fiche nommées, rien de créé | Conservé ; option éteinte, la commande refuse en code 3 | Éteinte : `test-dev-launch.sh` [1/9]. Active : `test-dev-launch.sh` [2/9] à [9/9] |

### F11 — Commandes que la chaîne n'appelle pas : conservés

Ces arrêts appartiennent à des commandes que la chaîne n'appelle pas entre le lancement et les PR.
Famille ajoutée au contrat sur décision de Huy (2026-11-23). Sort : conservés sans changement,
option éteinte comme allumée.

| n | Emplacements (rendu) | Consigne | Contrôle |
|---|---|---|---|
| I-45 | `.claude/skills/aic/workflow.md:7, 18-19, 40-41, 50, 53-63, 71, 74-76, 83` ; `aic/SKILL.md:4`, `aic-onboard/SKILL.md:3` (côté Claude seulement) | `/aic undo` et le forçage d'une règle attendent « go » ; `/aic done` s'arrête sans preuve ; fiche ambiguë : demander ; deux skills réservés à l'humain | Éteinte : aucun test dédié (SP:39-52 vérifie seulement, sur des fichiers d'essai, que le contrôle de parité tolère la marque `disable-model-invocation` ; rien ne vérifie le « go » de `/aic undo`). Active : WC [9/9] (la procédure de l'option ne renvoie vers aucune de ces commandes) |
| I-46 | `project-overlay-sync.md:3, 10, 54-58, 67-69, 71, 80, 88` ; `aic-onboard/SKILL.md:4` ; `.ai/scripts/aic.sh:1413` ; `project-guardrails.md:14-15, 29, 36-37, 44, 46, 55-57, 62, 80-83, 114, 136, 141` ; `aic-frame/workflow.md:148` | Installation du projet et garde-fous : une question à la fois, pas d'écriture sans proposition validée | Éteinte : aucun test dédié. Active : WC [9/9] (aucun renvoi vers ces commandes) |
| I-47 | `feature-audit.md:3, 7, 11, 43, 46, 49, 65, 68, 79, 85` ; `feature-resume.md:18-21, 35-42` ; `feature-done.md:16-17, 21, 24-30, 78, 87` ; `document-feature.md:30, 88` | Audit des fiches avec confirmation par ligne ; reprise « d'accord ? » ; clôture d'une fiche et commit laissé à l'humain ; information manquante demandée | Éteinte : aucun test dédié. Active : WC [9/9] (aucun renvoi vers ces commandes) |
| I-48 | `.claude/skills/aic-diagnose/workflow.md:67-69, 77` ; `.claude/skills/aic-status/workflow.md:22-23` | Une question, puis attente | Éteinte : aucun test dédié. Active : WC [9/9] (aucun renvoi vers ces commandes) |
| I-49 | Gabarit seul : `template/.github/copilot-instructions.md.jinja:8, 10` ; `template/.cursor/rules/back.mdc.jinja:41` ; `template/.cursor/rules/front.mdc.jinja:46` ; `template/.ai/rules/stack-fullstack-dotnet-react.md.jinja:74` | Règles pour Copilot et Cursor (HANDOFF, accord humain) ; demande d'exception pour un point d'entrée hors hiérarchie | Éteinte : aucun test dédié. Active : sans objet pour Copilot et Cursor, qui ne portent pas la chaîne ; la ligne `:74` relève de I-24 quand `aic-dev` lit ce profil |

## Arrêts remontés à Huy

Les deux arrêts sans famille ont été tranchés par Huy le 2026-11-23.

1. **Commandes hors de la chaîne (I-45 à I-49).** Réponse : « oui, ajoute la onzième famille ».
   Famille F11, « Arrêts des commandes que la chaîne n'appelle pas : conservés », contrôlée au
   lot 6.
2. **Seuil de taille de contexte (I-50).** Réponse : « option 1 ». Le rappel est rattaché aux
   contrôles par script ou hook (F10) : conservé, il n'arrête rien quand l'option est active. Huy a
   ajouté une parade : le coordinateur ne lit que les fichiers de lot, jamais le détail de chaque
   lot. Le rappel n'est branché que sur l'envoi d'un message ; une session de lot, lancée par un
   seul message, ne le reçoit pas. Vérifié au lot 4, par observation et non par un test : sous
   Claude Code, le texte injecté par le hook d'envoi de message est apparu dans la session qui a
   réalisé les lots 3 et 4, sur des tours ouverts par la notification de fin d'une tâche de fond et
   par le message d'une autre session, alerte des 250 000 jetons comprise. Les retours de lot qui
   arrivent comme notifications ou messages déclenchent donc le rappel. Le résultat d'un sous-agent,
   rendu dans le tour, ne le déclenche pas. Sous Codex : à vérifier. Le rappel n'arrête rien option
   active (sort retenu) ; scénario au lot 8.

## Points à reprendre dans les lots, sans décision de Huy

- **Budget de correction ambigu** (lot 5) : `dev.md:85` corrige la gate une fois, `dev.md:106`
  corrige un `NO-GO` une fois, et `dev-annexe.md:78` dit que ces corrections consomment la même
  ronde. La boucle devra compter une ronde par correction, quelle qu'en soit la cause.
- **Exception d'`aic-ship` écrite ailleurs** (lot 6, fait : exception écrite à côté de la consigne, dans les quatre copies de `ship`) : `ship:39, 51` et `aic-ship/SKILL.md:3`
  disent « jamais sans confirmation explicite » sans l'exception d'`aic-dev`, qui vit dans
  `dev.md:106` et `initiative-contract.md:42, 49`.
- **Échappatoires des hooks** (lot 8, fait : vérifié en recette, `recette-lot8.md`) : le message de blocage de `stop-doc-gate.sh:117` suggère lui-même
  `AIC_DOC_GATE=off`. L'invariant « aucun contrôle désactivé » doit être vérifié en recette.
- **Hook de commit avant commande** (lot 8, fait : le hook git `commit-msg` refuse option allumée, `recette-lot8.md`) : `check-commit-features.sh` sort en code 1. À vérifier :
  Claude Code ne bloque une commande que sur un code 2 ou une décision `deny`. Le blocage sûr est
  alors le hook git `commit-msg`, s'il est activé.
- **Ouverture de PR en échec** (lot 3, fait) : I-14 rattache cet échec au blocage « commit ou
  push refusé ». Confirmé au lot 3 : le lancement exige `delivery.pr_create_cmd` et
  `delivery.pr_draft: true` (I-51) ; un échec de la commande en cours de chantier reste un blocage,
  câblé au lot 6 (fait : `dev-chantier.md`, « Fin d'un lot » ; la branche poussée est nommée dans le fichier de lot).
- **Écarts hors de cet inventaire, signalés pour mémoire** : `.ai/scripts/audit-features.sh:11`
  annonce « aucune confirmation interactive » alors que `feature-audit.md:46-49, 85` impose une
  confirmation par ligne ; `back.mdc` et `front.mdc` renvoient vers `/aic-feature-handoff`, qui
  n'existe pas parmi les skills rendus.

## Coordination avec `quality/allegement-regles-fin-de-tache`

Relu le 2026-11-23 (`progress` de cette fiche) : lots 1 à 3 livrés, lot 4 (gate proportionnée) en
attente de l'accord de Huy. S'il est livré, il change la validation complète et touche I-11, I-26 et
I-33 ; le lot de ce chantier qui modifie ces consignes recompare alors l'inventaire (décision 2 de
la fiche).

Ce lot 4 a commencé : la branche `refactor/gate-proportionnee` (dossier de travail `wt/aic-lot4`)
n'a aucun commit propre au 2026-11-23 (`git log` : même commit que `main`), mais `git status` y
montre 29 fichiers modifiés et indexés, dont `AGENTS.md`, `.ai/index.md`, `.ai/reminder.md`,
`quality-gate.md`, `QUALITY_GATE.md` et leurs gabarits. Ces fichiers portent I-11, I-26, I-33,
I-43 et I-44 : leurs numéros de ligne sont à recomparer dès que ce lot sera fusionné.

Relu au lot 3 (2026-11-24) : le lot 4 de l'allègement est fusionné (`80d03ea`, fusion `9d3c31c`,
recalé au lot 2) ; `git log` sur sa fiche et son worklog ne montre rien depuis. Aucun conflit de
consigne.

## Annexe — candidats écartés

Raisons et emplacements, pour vérifier le tri.

- **Mention descriptive, nom de hook ou de fichier « stop »** : `GLOSSARY.md:55` ;
  `.githooks/pre-commit:4, 6, 19, 42` ; `.githooks/README.md:23, 27` ; `aic/workflow.md:3, 5, 64` ;
  `codex-hooks-parity.md:10, 33, 36, 47-92` ; `.ai/rules/workflow.md:33` ;
  `aic-review/workflow.md:64` ; `application-review.md:21` ; `.ai/.gitignore:12` ;
  `.ai/scripts/aic.sh:7` ; scripts `auto-worklog-flush.sh`, `auto-worklog-log.sh`,
  `auto-progress.sh`, `stop-sequence.sh:2-13`, `stop-doc-gate.sh:2, 25-26, 29, 51`,
  `check-feature-freshness.sh:10`, `check-agent-config.sh:68, 135`, `doctor.sh:199`,
  `_lib.sh:568-569`, `build-feature-index.sh:643`, `review-level.sh:158-159`,
  `features-search.sh:190, 194`.
- **Avertissement sans blocage** : `stop-doc-gate.sh:129` (chemins non couverts signalés à
  l'agent, le tour se termine).
- **« humain » au sens de langue humaine ou de titre lisible** : `AGENTS.md:19` ;
  `.ai/reminder.md:10` ; `response-style.md:14, 30` ; `.claude/output-styles/aic-restitution.md:11` ;
  `document-feature.md:25, 119`.
- **« cas d' » dans une autre tournure** : `check-features.sh:402` (« en cas d'erreur »).
- **« go », « confirmed » ou « accord » dans un autre sens** (verdict, statut, cohérence) :
  `quality-gate.md:118` ; `QUALITY_GATE.md:31` ; `application-review.md:66, 68` ; `ship:44` ;
  `review-level.sh:27, 147` ; `.ai/config.yml:33` ; `check-feature-coverage.sh:61` ; `check-review-evidence.sh:11, 143, 157` ;
  `adverse-review.sh:382, 440-441, 479` ; `review-level.sh:4` ; `.ai/native-context-support.tsv:3-4` ;
  `check-agent-native-context.sh:6-112` ; `check-shims.sh:108-324` ;
  `evidence-discipline.md:14, 15, 87` ; `aic-review/workflow.md:38, 49, 54, 61` ;
  `aic.sh:284, 315, 344, 372, 532, 543, 554, 717, 748` ; `check-release-coherence.sh:40`.
- **Vocabulaire HANDOFF ou format de bloc, sans attente propre** :
  `aic-pilot/workflow.md:19, 48, 50, 128` ; `aic-diagnose/workflow.md:47` ;
  `document-feature.md:14, 28, 39, 49, 199-204, 253, 260, 275` ;
  `feature-handoff.md:1, 3, 24-27, 45-46, 63-66` ; `feature-update.md:7` ;
  `dev-plan.md:54, 59` ; `document-feature.md:261` ; `QUALITY_GATE.md:119` ;
  `check-dogfood-drift.sh:174, 179` ; `check-runtime-template-mirror.sh:8` ; `.ai/index.md:6` ;
  `README_AI_CONTEXT.md:5` ; `.ai/guardrails.md:18, 28` ; `aic.sh:1434`.
- **Redirection ou règle de preuve, sans attente humaine** : `feature-update.md:11-23, 89-90` ;
  `document-feature.md:284` ; `.ai/rules/utility-reuse.md:104` ; `feature-done.md:82-86` ;
  `aic/workflow.md:17` ; `feature-new.md:88` ; `response-style.md:271`.
- **Mécanisme interne sans arrêt** : `aic-frame/workflow.md:44, 55, 58, 93` ; `_lib.sh:436` (délai
  d'attente d'un index) ; `_lib.sh:1806` ; `aic-dev-probe.sh:138` ; `aic-undo.sh:9` (la confirmation
  est dans le skill, I-45) ; `audit-features.sh:11` ; `features-for-path.sh:49-51` ;
  `migrate-all.sh:125, 166` (message d'étape restante, sans blocage) ; `subagent-contract.md:192`
  (coût du cache après une longue attente).
- **Autonomie ou action permise, aucun arrêt** : `initiative-contract.md:5-15` ; `dev.md:68, 94, 110` ; `dev-plan.md:50, 79-80` ; `subagent-contract.md:11-18, 116-128, 166-174`.
- **Annonce à l'utilisateur sans attente** : `subagent-contract.md:63-83, 150-153` ;
  `aic.sh:1070-1071` (annonce du mode sans validation humaine au lancement d'un chantier, lot 3) ;
  `_lib.sh:1935` (ligne d'état d'`aic.sh dev`, dans `_lib.sh` depuis le lot 5, qui nomme les arrêts levés) ;
  `initiative-contract.md:70-75` ;
  `project-guardrails.md:38, 129` (exemples).
- **Texte adressé à l'opérateur dans le compte rendu de chantier, sans arrêt de la chaîne** (règle 7 : gestes de
  l'opérateur, lexique « Mots utilisés ») : `dev-batch.sh:1397` (refus d'une décision : l'agent d'une session ordinaire,
  hors chantier autonome, demande son accord avant de pousser) ; `dev-batch.sh:1532, 1539, 1542` (définitions du
  lexique : chantier « sans validation humaine entre les lots », ronde de correction, option du chantier autonome).
- **Option d'outil facultative** : `subagent-contract.md:260-263` ; `application-review.md:180`.
- **Accusé de réception, sans attente** : `feature-update.md:72` (« progress sauvé »).
- **Définition, rôle ou historique** : `initiative-contract.md:3` ;
  `dev.md:1-2, 4, 6-8, 15-31, 34-35, 50-60, 64, 126` ;
  `dev-annexe.md:1-7, 11-21, 23-27, 113-203` (table de conservation) ; `dev-plan.md:1-3, 13-47, 84-96` ;
  `quality-gate.md:1-4, 20, 69-91, 94-113, 120-122` ; `application-review.md:1-19, 24-60, 71-99, 182-199` ;
  `subagent-contract.md:1-7, 20-146` ; `initiative-contract.md:84-94` (diagnostic proactif, qui peut
  mener à une question sans l'imposer).
- **Fichiers du gabarit sans arrêt propre** : `template/.ai/rules/architecture.md.jinja`,
  `tech-react.md.jinja`, `template/docs/design-system-registry.md.jinja`, et sous
  `template/{{docs_root}}/` : `FEATURE_TEMPLATE.md`, `frames/0000-template.md`,
  `pilots/0000-template.md` (la section « Question active » reprend I-02).
- **Étage 3** : les sept lignes lisent le JSON d'un hook, aucune n'attend un humain.
