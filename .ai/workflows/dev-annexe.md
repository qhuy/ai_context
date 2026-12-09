# Annexe conditionnelle — aic-dev

Lire cette annexe seulement quand `dev.md` route ici : débat `risky`, ronde de preuve ou de correction, cas D, lot ou reprise. Le parcours nominal reste dans `dev.md`.

## État du run

Le fichier `<repo>.worktrees/aic-<scope>-<id>.run`, hors dépôt, porte une ligne `clé=valeur` : `step`, `round` (`0`, puis `1` dès que la ronde est engagée), `discussion`, `deposit_before_turn`, `fingerprint` (delta déjà déposé), `pending_fingerprint` (delta corrigé pas encore déposé), `prev_outcome` (issue avant le dernier tour), `base`, `level`, `conventions`. Le dossier voisin `.run.d/` reçoit `decision-requise.md` et `blocked`; le worklog garde seulement les étapes abouties.

Le cockpit s'exécute depuis sa propre racine. Un chemin configuré relatif part de la racine du dépôt ; `~` est développé. Les tables `debate.review_<niveau>` ordonnent `agent|modèle|effort`. Si la table du niveau manque et que les arguments historiques existent, la sonde refuse en code 40 dès la précondition, avec ou sans cockpit, et demande `debate.review_<niveau>` : ces arguments opaques ne qualifient aucun modèle pour la revue adverse et ne sont jamais interprétés ni remplacés par les défauts. `--for-adverse` reste accepté et équivaut ; il n'existe plus de sélection `legacy`. Cela couvre grille ou plafond invalides et perte d’un fournisseur après un débat. La sonde choisit le premier candidat qui répond, conserve la cause des refus et inventorie le premier modèle disponible de chaque fournisseur. Un seul suffit ; le second ne conditionne jamais le run.

## Débat `risky`

### Question et contexte

Créer hors du worktree :

- `question.md` : fiche, index relu, `FP`, `BASE_SHA...HEAD`, grille et version ; consigne A6 (« changements hors fiche, structures partagées, lecteurs vérifiés ») ; delta figé pendant un tour ; interdiction des secrets ; chemins de `conventions=` et lecture identique par producteur/reviewer/juge sans recopie ; phrase indiquant que gate et non-régression sont des preuves jointes que les agents ne rejouent pas.
- `context.md` : quatre blocs complets : sorties brutes des phases 1 à 3 et de la fraîcheur staged ; sortie de non-régression avec règle « une base n'est rejouée que si la branche est rouge » et sens de `reused=` ; liste, stat et diff staged complet ; table de couverture de la fiche et sortie rouge des tests dérivés si disponible. Les agents n'ont ni commande ni écriture.

Chaque contrôle joint suit exactement : titre `### Sortie jointe par l'orchestrateur — <contrôle>`, commande exacte, code de sortie lu lors de l'exécution, puis sortie brute non tronquée dans un bloc `text`. Un bloc absent, tronqué ou sans code ne prouve rien.

Produire `delta.diff` par `git -C "$WT" diff --cached` et lire son code. Refuser plus de 120 000 octets, sans résumé de repli. Scanner tout le diff, puis `question.md` et `context.md` entiers, avec la même expression que l'export :

```bash
SECRET_RE='(bearer|basic)[[:space:]]+[A-Za-z0-9._~+/=-]{16,}|(^|[^[:alnum:]])(sk|pk|rk)-[A-Za-z0-9_-]{8,}|gh[pousr]_[A-Za-z0-9]{20,}|eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}|(api[_-]?key|access[_-]?token|refresh[_-]?token|token|secret|password|passwd|authorization)[^[:alnum:][:space:]:=]?[[:space:]]*[:=][[:space:]]*[^[:space:]]'
grep -EiI -e "$SECRET_RE" "$TMP/delta.diff" > "$TMP/secrets.txt"; rc=$?
```

Le code 0 indique une correspondance ; 1 autorise la suite ; 2 ou plus rend le scan impossible. Correspondance ou erreur : cas D avant transmission. Ne jamais afficher `secrets.txt`; rapporter seulement nombre et fichiers. Un faux positif exige décision humaine à la reprise.

### Création et boucle

Créer la discussion avec `bin/ai-debate new --title "aic-dev <scope>/<id> — revue du delta" --question-file "$TMP/question.md" --context-file "$TMP/context.md" --source-path "$WT" --base "$BASE_SHA" --head HEAD --arbitration auto --grid "$GRID" --max-iterations "$MAX_ITERATIONS" --type quality`, depuis le cockpit. `MAX_ITERATIONS` vide, code 2 ou sortie sans `NEW: id=<DID> path=<chemin>` : cas D `error`. La plage de commits est vide avant commit ; le vrai delta est joint depuis l'index.

Lancer seulement quand les deux fournisseurs sondés répondent :

```bash
bash .ai/scripts/aic-dev-debate-loop.sh \
  --discussion="$DID" --author="$AUTHOR" --state-file="$RUN_STATE" \
  --status-file="$TMP/status.json"
```

Pour une reprise ou une ronde, ajouter `--first-agent="$FIRST_AGENT" --first-prev="$FIRST_PREV"`. Passer aussi les `--codex-model/--codex-effort` et `--claude-model/--claude-effort` annoncés par la sonde ; ce sont toujours des valeurs qualifiées, et la boucle refuse `legacy` en code 2. Le script relève le statut avant et après `run` : un tour n'a progressé que si `iteration` augmente **et** si `last_turn_id` change ; un seul marqueur ne suffit pas. Une issue non terminale sans cette double preuve est une erreur, jamais un renvoi. L'issue terminale vient toujours du statut, même si `run` rend un code non nul. Si un seul fournisseur reste disponible avant ou pendant le débat, arrêter la discussion et lancer `adverse-review.sh` avec cet agent dans un contexte neuf en lui passant son propre `--author-model/--author-effort` issu de `available=` ; preuve et PR portent « revue non croisée ».

Après la boucle, exiger `.contract == 1` et lire seulement `.outcome` :

| Issue | Règle |
|---|---|
| `consensus_auto` | exiger `arbitration=auto`, grille/scores non vides, escalade/erreur vides, scores A tous `ok`, puis copier littéralement `## Décision automatique` |
| `human_required` | si `iteration == max_iterations`, budget épuisé ; sinon ronde de preuve seulement pour une preuve sans delta, avec `.question` et `.escalation` |
| `blocked` | cas D, lire `.escalation` ou `.stop_reason` |
| `agent_unavailable` | sonder de nouveau ; un agent restant relit seul, « revue non croisée » ; aucun agent : cas D avec `.unavailable.*` et remédiation exacte |
| `in_progress`, `awaiting_judge` | `renvoi=1` ouvre la correction ; sinon budget du run épuisé |
| `error` | cas D, lire `.error_reason` |
| `pending_rebase` | cas D, conflit de hash à traiter humainement |
| `not_started`, `human_arbitrated`, inconnue | cas D, jamais consensus |

Toute contradiction de verdict ou tout désaccord A est un cas D.

## Ronde de preuve

Seulement si `human_required` ou « non vérifiable » réclame une preuve que l'auteur peut produire sans modifier le delta : produire la sortie de lecture, la scanner, puis `ai-debate arbitrate "$DID" --decision "<preuve jointe>" --next <agent>` et relancer une seule fois la boucle. Si la demande persiste, modifie le delta ou requiert une décision produit : cas D ou ronde de correction. Une preuve ne remplace jamais une décision humaine.

**Option de chantier autonome** : `arbitrate` inscrit un arbitrage humain et n'est jamais appelé ; la preuve va dans un nouveau débat qui cite l'ancien (`dev-chantier.md`, « Débat »).

## Ronde de correction

Un défaut est corrigeable sans humain seulement s'il est prouvé, dans le périmètre, sans choix produit ni contrat nouveau. Toute correction suit « Corriger un défaut » de `.ai/agent/posture.md` : cause, défauts semblables, dépendants et reste sont établis avant d'éditer, et la « correction attendue » du relecteur est une piste, jamais un correctif à recopier. Une « famille récurrente » dans la revue, une seconde correction du même défaut ou un défaut révélé par la correction déclenchent le seuil de recul de la même règle avant toute édition : une étape d'analyse, qui ne crée aucun arrêt nouveau ; la voie retenue reste soumise à la condition de la première phrase. Une seule ronde par run ; noter `round=1` avant la correction. Une demande sans modification du delta relance la boucle avec l'auteur sans consommer la ronde.

**Option de chantier autonome** (`AI_CONTEXT_DEV_UNATTENDED=1`, fiche `workflow/aic-dev-chantier-autonome`) : la ronde unique devient une boucle sans plafond. Une ronde = correction, suite complète rejouée, nouvelle revue ; toute correction compte pour une ronde, qu'elle vienne de la gate, de la revue ou d'un `NO-GO`. Après chaque ronde de revues, l'initiale comprise : `bash .ai/scripts/aic.sh dev round <fichier-de-lot> --verdict=<verdict adverse> --review=<type>,<empreinte>,<bloquants>,<majeurs>,<mineurs>`, une option `--review` par revue exigée (`adverse` et la clé `required_reviews` du fichier de lot), toutes sur le même delta, gravités du relecteur jamais reclassées ; sur une situation de blocage : `--blocked=<raison>`. L'ancien `--open=` est refusé, comme une relance sur un delta inchangé. Sorties : `deliver` (verdict adverse autre que `blocked`, aucun `blocker` ni `major` dans les revues de la ronde ; mineurs listés dans `## À vérifier avant fusion` et la PR ; un « go avec réserves » qui garde un `major` n'en est pas un), livraison ordinaire après `aic.sh dev check-lot <fichier-de-lot> --proof=<preuve>` (même empreinte pour la ronde, la preuve et le delta indexé) ; `continue`, ronde suivante ; `blocked`, ni commit, ni push, ni PR ; `not-converged` (aucune baisse des `blocker` et `major` deux rondes de suite, mineurs exclus du compte) : déposer la preuve de la dernière revue avec `verdict: non abouti` et `VERDICT: non abouti`, puis livrer avec `AIC_PR_DRAFT=1`, seul cas où `check-review-evidence.sh` l'accepte ; PR en brouillon, titre préfixé « [non abouti] ». Option éteinte, rien ne change.

Après une revue adverse `risky` avec verdict `blocked`, corriger, rejouer gate et non-régression, restager, recalculer `FP` par `delta-fingerprint.sh --staged`, puis recalculer le niveau par `review-level.sh --staged --min-level=risky`, repasser la sonde puis relancer une revue adverse neuve. Cette ronde ne crée ni discussion ni `add-context`; un second `blocked`, un `fallback`, une intégrité modifiée ou un delta à nouveau changé devient un cas D.

Après un renvoi du juge `risky`, conserver la même discussion : corriger, rejouer gate et non-régression, restager, recalculer `FP` par `delta-fingerprint.sh --staged`, puis recalculer le niveau par `review-level.sh --staged --min-level=risky` et écrire `pending_fingerprint`. Construire `context-ronde-2.md` avec empreinte et plage en tête, puis les quatre blocs rejoués, liste/stat/diff et couverture à jour ; refaire taille et scans.

Déposer par `bin/ai-debate add-context "$DID" --context-file "$TMP/context-ronde-2.md"`. Seulement après `CONTEXT: id=<DID> before_turn=<k> path=…`, écrire `deposit_before_turn=<k>`, transférer `pending_fingerprint` vers `fingerprint`, puis relancer la boucle avec `FIRST_AGENT="$AUTHOR"` et un budget neuf. Code 2 ou dépôt refusé : cas D `error`, jamais nouvelle discussion de contournement. Second renvoi : « ronde de correction épuisée ». Plafond atteint : « budget de tours épuisé ».

Après `NO-GO` d'aic-ship ou régression tardive, reprendre gate et revue. Si le chemin initial était un débat clos (`consensus_auto`), le cockpit refuse le dépôt et `risky` ouvre une nouvelle discussion citant l'ancienne. Si le chemin initial était une revue adverse, relancer une revue adverse neuve sans discussion. `standard|trivial` rejoue sa revue. Ces chemins consomment aussi l'unique ronde et ne descendent jamais le niveau.

## Cas D

Liste fermée :

- risk ledger : breaking change, migration, sécurité/auth/tenancy, compatibilité arrière ;
- contrat partagé/public hors fiche, cross-scope, ou choix produit sans option dominante ;
- critère A rouge après ronde, budget `max_turns|max_iterations` épuisé, pour un débat, issue autre que `consensus_auto`, verdict contradictoire, `BASELINE regression|inconclusive` non levé ;
- `BASELINE skipped code=present|unknown` ; dépendance/paquet non prévu ; seconde correction ou gate encore rouge après correction ;
- secret potentiel, scan impossible, diff supérieur à 120 000 octets ;
- `REVIEW_LEVEL: error`, `ADVERSE_REVIEW: fallback` après tentative du fournisseur disponible ;
- aucun agent disponible (toutes les remédiations exactes sont conservées), conflit potentiel avec base avancée, commit/push refusé, reprise impossible ;
- merge, push vers la base ou publication : toujours interdits.

Arrêt : ne rien commiter, pousser, ouvrir, indexer, copier dans le dépôt ni modifier dans fiche/worklog. Conserver index et fichiers tels quels. Écrire hors dépôt `.run.d/decision-requise.md` : date, étape/cas, `BASE_SHA`, branche/worktree, enjeu, options et conséquences, recommandation, une question, discussion, `BASELINE`, `REVIEW_EVIDENCE`, preuves ; aucun secret. Écrire `.run.d/blocked` avec `date`, `case`, `step`, `outcome`, `discussion`, `fingerprint`, `base`, `question`, et mettre `step` à jour dans l'état du run. Garer la discussion. Restituer arrêt, travail conservé, chemin, même question et modèle conseillé ; aucun délai ne tranche.

**Option de chantier autonome** : cette liste fermée et cet arrêt sont remplacés par le classement des situations d'arrêt de `dev-chantier.md` (choix inscrit en six lignes dans le fichier de lot, signalement, lot complémentaire, non abouti ou blocage) ; aucune question n'est posée. Option éteinte, rien ne change.

## Lot

Un run et une PR par fiche, ordre `depends_on`, contrat-first. Une proposition tabulaire et un `go`. Parallèle seulement en worktrees distincts avec write-sets disjoints et besoins disjoints : un mécanisme dont plusieurs fiches ont besoin est d'abord construit en capacité commune par un lot de tête, revu, puis réutilisé. Une famille de constats qui revient dans deux revues est traitée par sa cause commune, et les runs en cours sont prévenus. Le reste du chantier (rôle du coordinateur, suite complète par l'agent, reprise d'agent) suit `.ai/workflows/subagent-contract.md`, section « Chantier en plusieurs lots ». Un cas D n'arrête que la fiche et ses dépendantes.

**Option de chantier autonome** : le lancement du chantier tient lieu de proposition et de `go` pour tous ses lots ; chaque lot part de la branche que rend `aic.sh dev base`, et un lot non livré n'arrête que les lots qui en dépendent (`dev-chantier.md`).

## Reprise

1. Retrouver worktree, `.run.d/`, état et dernier worklog. Worktree absent : reprise impossible.
2. Exiger `HEAD == BASE_SHA`; tout commit depuis la base rend la reprise impossible.
3. Exiger la réponse humaine. Sans réponse, arrêt. Les faux positifs de secret doivent être nommés ; sinon retirer le secret.
4. Appliquer la décision. Archiver `decision-requise.md`; inscrire la trace durable dans le worklog.
5. Restager tout et recalculer l'empreinte complète. `pending_fingerprint` : finir gate, contrôles et dépôt avant tout tour. Delta identique : repasser la sonde. Deux fournisseurs disponibles peuvent reprendre la discussion avec budget neuf (`FIRST_AGENT=.next_agent`, `FIRST_PREV=.outcome`) ; un seul déclenche une revue adverse neuve marquée « revue non croisée » ; aucun conserve le cas D et ses remédiations. Après décision humaine, utiliser `arbitrate --decision --next`. Delta modifié/autre cause : gate et nouvelle revue.

**Option de chantier autonome** : aucune réponse humaine n'est exigée ; un lot bloqué ou en attente se relance par `aic.sh dev relaunch`, qui reprend le dossier de travail s'il existe encore, sinon repart de zéro à partir du fichier de lot (`dev-chantier.md`).

## Table de conservation et de déplacement des règles

Cette table est la preuve durable qu'aucune règle du `dev.md` de 341 lignes n'a disparu. Elle couvre les règles conservées dans le parcours nominal et les règles déplacées. Une ligne correspond à une obligation atomique ou à un groupe indissociable exécuté par la même commande.

| Ancien emplacement / règle | Nouvel emplacement |
|---|---|
| Goal : fiche `spec|implement` menée jusqu'à PR, revue proportionnée | `dev.md` Goal |
| Role : autonomie bornée, workflows composés, aucun merge/base push | `dev.md` Role et règles non négociables |
| Cadrage : grille A–D dans le cockpit, jamais recopiée | `dev.md` Role |
| Input : scope/id, lot et `--resume` | `dev.md` Input ; annexe « Lot » et « Reprise » |
| Déclenchement : `go` sur proposition seulement, sinon `aic-frame` | `dev.md` Input |
| Configuration : précédence environnement, projet, défaut | `dev.md` Configuration ; primitives `_lib.sh` réutilisées par les scripts |
| Configuration : `cockpit_path`, arguments, budgets, délai, grille | `dev.md` table Configuration |
| Configuration : suite complète et commande de PR | `dev.md` table Configuration |
| Configuration revue : chemins risqués, seuil trivial, niveau minimal | `dev.md` Configuration et Niveau de revue |
| Tous les extraits sont bash, jamais collés dans zsh | `dev.md` Configuration |
| Précondition 1 : git et mécanisme de PR | `dev.md` précondition 1 |
| Préconditions 2–3 : fiche stricte/phase/scope/base, worktree jetable | `dev.md` préconditions 2–3 |
| Précondition 4 : cockpit, contrat 1, grille et plafond lisible | `dev.md` précondition 4 |
| Précondition 6 : aucun cas D connu | `dev.md` précondition 6 ; annexe « Cas D » |
| Précondition 7 : branche neuve sinon reprise | `dev.md` précondition 7 |
| Précondition 8 : baseline planifiée, dépôt documentaire seul toléré | `dev.md` précondition 8 |
| Définition dépôt de code et `unknown` prudent | `dev.md` précondition 8 |
| Niveaux trivial/standard/risky et sources de preuve | `dev.md` Niveau de revue |
| Annonce estimée, calcul réel et interdiction d'abaisser | `dev.md` Niveau de revue |
| Preuve exacte contrôlée, absence de `level` = trivial | `dev.md` Niveau de revue |
| Déroulé : aucune étape sautée, `step`, auteur/reviewer | `dev.md` Déroulé |
| Étape 1 : branche/worktree dédié, base figée, aucun commit avant 7 | `dev.md` étape 1 |
| Étape 2 : dev-plan, maillage par chemin, invariants voisins | `dev.md` étape 2 |
| Étape 2 : six familles de conventions, chemins consignés sans recopie | `dev.md` étape 2 |
| Étape 2 : worklog plan et arrêts BLOQUER/HANDOFF/contrat inconnu | `dev.md` étape 2 |
| Étape 3 : tests dérivés avant code, rouge puis vert | `dev.md` étape 3 |
| Étape 3 : table de couverture ou non-couverture motivée | `dev.md` étape 3 |
| Étape 3 : fiche/contrats/non-goals, réutilisation, aucune dépendance surprise | `dev.md` étape 3 |
| Étape 3 : doc avant empreinte, contrôles stricts, index si statut change | `dev.md` étape 3 |
| Étape 3 : aucun commit et signaux de cas D | `dev.md` étape 3 |
| Étape 4 : staging, gate phases 1–3, fraîcheur staged, missing normal | `dev.md` étape 4.1 |
| Étape 4 : rejouer après changement fiche, worklog exclu | `dev.md` étape 4.1 |
| Étape 4 : baseline, reuse, préexistant, skipped documentaire | `dev.md` étape 4.2 |
| Étape 4 : skipped code, regression/inconclusive et exception fiches ignorées | `dev.md` étape 4.2 |
| Étape 4 : une correction de gate puis échecs répétés | `dev.md` étape 4.3 |
| Étape 5 : status contrôlé, empreinte et niveau staged | `dev.md` étape 5 |
| Étape 5 trivial : relecture et sept champs de preuve | `dev.md` étape 5 |
| Étape 5 standard : adverse, verdicts, fallback/intégrité bloquants | `dev.md` étape 5 |
| Étape 6 : contrôles consensus, issues bloquantes et renvoi | `dev.md` étape 6 ; annexe « Création et boucle » |
| Étape 7.1 : empreinte inchangée | `dev.md` étape 7.1 |
| Étape 7.3 : worklog, réserves littérales, pas d'URL prématurée | `dev.md` étape 7.3 |
| Étape 7.4 : aic-ship 1–7, preuve/baseline, go vaut confirmation | `dev.md` étape 7.4 |
| Étape 7.5 : message par fichier, commit, périmètre, base avancée | `dev.md` étape 7.5 |
| Étape 7.5 : push branche seule, aucun force, reset soft si refus | `dev.md` étape 7.5 |
| Étape 7.6 : contrat complet de description de PR et limite hébergeur | `dev.md` étape 7.6 |
| Étape 7.7 : variables `AIC_PR_*`, aucun `gh` supposé | `dev.md` étape 7.7 |
| Étape 7.8 : URL réelle, commit worklog seul, échec rapporté | `dev.md` étape 7.8 |
| Étape 7.9 : rapport URL/fiche/discussion/scores/preuves/réserves | `dev.md` étape 7.9 |
| Règles finales : aucun merge/force/no-verify, go borné | `dev.md` règles non négociables |
| Règles finales : relecture croisée si possible, sinon revue non croisée ; niveau/empreinte/ronde | `dev.md` règles non négociables |
| Règles finales : cas D non arbitré, scope unique/HANDOFF | `dev.md` règles non négociables |
| Règles finales : autres skills inchangés, aucun secret | `dev.md` règles non négociables |
| Restitution : résultat d'abord et contrat de style | `dev.md` Restitution |
| Configuration : lecture du cockpit et expansion absolue/relative/`~` | `aic-dev-probe.sh`, `aic-dev-debate-loop.sh` |
| Configuration : distinction arguments absents / vides | `aic-dev-probe.sh`, `aic-dev-debate-loop.sh`, annexe « État » |
| Configuration : budget, délai et arguments rechargés entre shells | `aic-dev-debate-loop.sh` |
| Configuration : contrat complet du fichier `.run` et `.run.d/` | annexe « État du run » |
| Précondition 5 : vraie sonde ordonnée, un répondant suffit, aucun = code 40 et remédiation | `aic-dev-probe.sh`, `dev.md` précondition 5 |
| Étape 5.1 : contenu de `question.md`, A6, conventions, delta figé | annexe « Question et contexte » |
| Étape 5.1 : quatre blocs obligatoires de `context.md` | annexe « Question et contexte » |
| Étape 5.1 : format commande/code/sortie brute non tronquée | annexe « Question et contexte » |
| Étape 5.1 : diff complet, plafond 120 000, aucun résumé | annexe « Question et contexte » |
| Étape 5.1 : scan secrets diff puis fichiers entiers, aucun affichage | annexe « Question et contexte » |
| Étape 5.2 : `new`, contrat 1, `--max-iterations`, erreur code 2 | annexe « Création et boucle » |
| Étape 5.3 : tour unique, status après chaque tour, arrêt au renvoi | `aic-dev-debate-loop.sh` |
| Étape 5.3 : premier agent/reprise, issue précédente et état durable | `aic-dev-debate-loop.sh`, annexe « Création et boucle » |
| Étape 5.3 : timeout partout, budget par run, plafond par discussion | `aic-dev-debate-loop.sh`, annexe « Création et boucle » |
| Étape 5.4 / 6 : issue lue par `.outcome`, jamais code de `run` | `dev.md` étapes 5-6, annexe « Création et boucle » |
| Étape 6 : matrice exhaustive des issues et contrôles du consensus | `dev.md` étape 6, annexe « Création et boucle » |
| Étape 6 : décision automatique littérale, désaccord A bloquant | annexe « Création et boucle » |
| Ronde de preuve : preuve sans delta, scan, `arbitrate`, un rejeu | annexe « Ronde de preuve » |
| Ronde de correction : admissibilité, une seule ronde, `round=1` | annexe « Ronde de correction » |
| Ronde de correction : gate, empreinte pending, quatre blocs rejoués | annexe « Ronde de correction » |
| Ronde de correction : `add-context`, `CONTEXT`, aucun tour avant dépôt | annexe « Ronde de correction » |
| Ronde de correction : refus, second renvoi, plafond | annexe « Ronde de correction » |
| Correction après clôture : nouvelle discussion/passe, niveau plancher | annexe « Ronde de correction » |
| Étape 7.2 : preuve d'abord hors dépôt, champs et corps littéral | `dev.md` étape 7.2 |
| Étape 7.2 : scan, copie nommée et indexation ; discussion complète seulement après débat ; `--fingerprint` = sortie de `delta-fingerprint.sh` (`sha256:<hex>`) | `aic-dev-export-evidence.sh` |
| Étape 8 : liste fermée des cas D | annexe « Cas D » |
| Étape 8 : aucun changement dépôt, dossier et blocked hors dépôt | annexe « Cas D » |
| Étape 8 : contenu de décision, une question, discussion garée | annexe « Cas D » |
| Lot : ordre, isolation, dépendantes | annexe « Lot » |
| Reprise : contexte, base figée, réponse obligatoire, archivage | annexe « Reprise » points 1-4 |
| Reprise : restage complet et branchement par cause | annexe « Reprise » point 5 |
| Reprise : agent indisponible, arbitrage, budget, delta modifié | annexe « Reprise » point 5 |
