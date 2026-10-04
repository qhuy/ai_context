# Workflow — aic-dev

**Goal** : mener une fiche cadrée de `spec` ou `implement` jusqu'à une PR ouverte, sans arrêt humain : plan, implémentation, gate, revue par débat AI Debate arbitrée par une grille, puis commit, push et PR. Une liste fermée de cas (D) rend la main sans rien commiter ni pousser : le travail reste dans le worktree et un dossier de décision est écrit dans `.docs/features/<scope>/<id>/decision-requise.md`.

**Role** : Exécutant autonome borné. L'agent déroule les procédures existantes (`dev-plan`, `quality-gate`, `aic-ship`) dans un worktree dédié ; il ne décide jamais un cas D, ne merge jamais, ne pousse jamais sur la branche d'intégration.

Cadrage de référence : fiche `workflow/aic-dev-skill` (ce dépôt). La grille de décision (critères A–D, liste D) vit dans le cockpit AI Debate, `.ai-debate/grids/v1.md` : la lire là, ne pas la recopier ici ni dans les discussions.

## INPUT

- `<scope>/<id>` d'une fiche (`.docs/features/<scope>/<id>.md`), ou un lot de fiches (voir « Lot »).
- `--resume <scope/id>` : reprise d'un run arrêté (voir « Reprise »).
- Déclenchement : un `go` sur une proposition qui porte `Exécution : aic-dev` (`.ai/agent/initiative-contract.md`, « Proposer un lot »). Jamais un mot-clé détecté, jamais sans proposition préalable. Sans fiche cadrée : STOP, rediriger vers `aic-frame`.

## CONFIGURATION

Lue par `bash .ai/scripts/aic.sh dev` (affichage seul, rien n'est lancé). Précédence : variable d'environnement, puis `.ai/project/config.yml`, puis `.ai/config.yml`.

| Clé | Variable | Rôle |
|---|---|---|
| `debate.cockpit_path` | `AI_CONTEXT_DEBATE_COCKPIT` | racine du dépôt AI Debate (`bin/ai-debate`) ; absent ou vide : pas de revue autonome |
| `debate.codex_args` | `AI_CONTEXT_DEBATE_CODEX_ARGS` | arguments opaques passés à `codex` (ex. choix du modèle accepté par le compte) |
| `debate.claude_args` | `AI_CONTEXT_DEBATE_CLAUDE_ARGS` | idem pour `claude` |
| `debate.max_turns` | — | budget de tours du débat, défaut 10 |
| `delivery.pr_create_cmd` | — | commande qui ouvre la PR (voir étape 7) ; absente : pas de PR automatique |

Lire les valeurs en shell, depuis la racine du dépôt (chaque appel shell est indépendant : recharger ce bloc à chaque fois, ou garder le résultat dans le fichier d'état du run) :

```bash
. .ai/scripts/_lib.sh
COCKPIT="$(project_config_scalar debate cockpit_path AI_CONTEXT_DEBATE_COCKPIT .)"
CODEX_ARGS="$(project_config_scalar debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS .)"
CLAUDE_ARGS="$(project_config_scalar debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS .)"
AGENT_ARGS=()   # absent : rien n'est passé ; défini, même vide : l'option est passée telle quelle
if project_config_has debate codex_args AI_CONTEXT_DEBATE_CODEX_ARGS .; then AGENT_ARGS+=(--codex-args "$CODEX_ARGS"); fi
if project_config_has debate claude_args AI_CONTEXT_DEBATE_CLAUDE_ARGS .; then AGENT_ARGS+=(--claude-args "$CLAUDE_ARGS"); fi
MAX_TURNS="$(debate_max_turns .)"
PR_CMD="$(project_config_scalar delivery pr_create_cmd "" .)"
```

`COCKPIT` commençant par `~` est développé, un chemin relatif se lit depuis la racine du dépôt (préférer un chemin absolu). Toute commande `ai-debate` s'exécute **depuis le cockpit** : `(cd "$COCKPIT" && bin/ai-debate …)`, car il écrit ses discussions dans son propre dépôt. Les arguments d'agent se transmettent par `"${AGENT_ARGS[@]+"${AGENT_ARGS[@]}"}"` (valable en bash 3.2 sous `set -u`). On distingue **absent** et **explicitement vide** : clé ou variable absente, rien n'est passé et le cockpit applique ses propres variables `AI_DEBATE_CODEX_ARGS` / `AI_DEBATE_CLAUDE_ARGS` ; clé ou variable définie mais vide, `--codex-args ""` / `--claude-args ""` est passé et le cockpit désactive alors ces variables (opt-out voulu).

Fichier d'état du run (hors worktree, pour la reprise et pour passer les valeurs d'un appel shell à l'autre) : `<repo>.worktrees/aic-<scope>-<id>.run`, une ligne `clé=valeur` par information : `step`, `round`, `discussion`, `fingerprint`, `base`. Le worklog de la fiche reste le journal durable.

## PRÉCONDITIONS

Toutes doivent tenir avant de proposer ou de lancer `aic-dev`. Une seule fausse : la ligne devient `Exécution : en session (raison : <la précondition>)`, et rien ne démarre.

1. Dépôt git, avec un mécanisme de PR possible (TFVC, `none` : refus, proposer la session).
2. Fiche : `bash .ai/scripts/check-feature-docs.sh --strict <scope/id>` vert ; `progress.phase` ∈ `spec`, `implement` ; un seul scope primaire ; `Comportement attendu`, `Contrats` et `Validation` remplis (c'est ce que `--strict` contrôle).
3. Fiche présente dans la base d'intégration : `git cat-file -e origin/<base>:.docs/features/<scope>/<id>.md` (la base est celle que la proposition annonce, sinon `origin/HEAD`). Une fiche seulement locale n'existerait pas dans le worktree.
4. Cockpit joignable : `$COCKPIT/bin/ai-debate` exécutable, `ai-debate contract-version` = `ai-debate-contract 1` exactement (autre version : refus), `$COCKPIT/.ai-debate/grids/v1.md` présent.
5. Sonde verte avec les arguments d'agent configurés : `(cd "$COCKPIT" && bin/ai-debate run 0000 --probe-only --allow-real-agents "${AGENT_ARGS[@]+"${AGENT_ARGS[@]}"}")`, code 0 (`PROBE claude: ok` et `PROBE codex: ok`). `command -v` ne prouve rien : un CLI présent peut répondre 401. Code 40 : la ligne `PROBE` donne la remédiation à relayer.
6. Aucun cas D connu d'avance (voir « Cas D »).
7. La branche `aic/<scope>-<id>` n'existe pas encore (sinon c'est une reprise).

## DÉROULÉ

Une étape non terminée n'est jamais sautée. Après chaque étape, mettre `step` à jour dans le fichier d'état. L'agent auteur (`AUTHOR`) est celui qui exécute cette procédure : `claude` sous Claude Code, `codex` sous Codex ; le reviewer est l'autre.

### 1. Worktree et branche

```bash
git fetch origin
git worktree add -b "aic/<scope>-<id>" "../<repo>.worktrees/aic-<scope>-<id>" "origin/<base>"
```

Convention de `.ai/rules/workflow.md` (« Isolation des tâches concurrentes ») : une vraie branche `aic/<scope>-<id>`, jamais le checkout partagé. Travailler ensuite **uniquement** dans ce worktree (`WT`). Figer la base : `BASE_SHA="$(git -C "$WT" rev-parse HEAD)"` (le SHA de la branche d'intégration au départ). Le noter dans le fichier d'état et dans la première entrée de worklog de la fiche : il sert à la reprise et à `decision-requise.md`. **Aucun commit n'est fait sur la branche avant l'étape 7** : tout le travail vit dans le worktree et son index.

### 2. Plan

Exécuter `.ai/workflows/dev-plan.md` sur la fiche (plan seulement). Écrire le plan résumé (surfaces, ordre, contrats traversants, checks par étape) dans une entrée de worklog de la fiche. Un `BLOQUER`, un passage cross-scope (bloc HANDOFF) ou un contrat traversant inconnu : cas D (étape 8), avant toute écriture de code.

### 3. Implémentation

- Suivre la fiche : comportement attendu, contrats, non-goals. Appliquer `.ai/rules/utility-reuse.md` avant toute mécanique générique.
- Tests proportionnés au risque, selon la section `Validation` de la fiche.
- **Doc d'abord, revue ensuite** : avant de figer l'empreinte (étape 5), la fiche est complète et à jour (`touches`, `Décisions`, `progress.phase: review`, `progress.blockers: []`, `resume_hint` sans URL de PR) ; toute modification de la fiche après la revue la périmerait. Seul le worklog échappe à l'empreinte. Contrôles : `check-feature-docs.sh --strict <scope/id>` et `check-feature-freshness.sh --worktree --strict`.
- Aucun commit à ce stade : le delta relu est l'index du worktree, ce que `aic-ship` vérifie ensuite (`--staged`).
- Tout besoin d'un cas D (risk ledger coché, contrat partagé ou public à changer sans que la fiche le demande, choix produit) : arrêt, étape 8.

### 4. Gate et non-régression

1. `.ai/workflows/quality-gate.md` avec `<scope/id>` (phases 1 à 3). La phase 3 bis, preuve de revue, répond `missing` à ce stade : normal, elle est rejouée à l'étape 7.
2. `bash .ai/scripts/check-baseline-regression.sh`. `ok` ou `preexisting` (nommer le rouge hérité pour la PR) : continuer. `skipped` : continuer en retenant « non-régression non vérifiée » avec sa raison, à écrire dans la PR. `regression` ou `inconclusive` : corriger puis rejouer (voir « Ronde de correction »), sinon cas D.
3. Gate non verte : corriger puis rejouer, sinon cas D. Conserver les sorties pour la PR (commandes et périmètre).

### 5. Débat

1. Indexer le delta voulu : `git -C "$WT" add -A` après `git -C "$WT" status --short` (vérifier qu'il ne contient que le travail attendu).
2. Empreinte : `FP="$(bash .ai/scripts/delta-fingerprint.sh --staged)"` depuis le worktree. `DELTA: empty` ou `DELTA: error` : arrêt, cas D. Noter `FP` dans le fichier d'état.
3. Générer, **hors du worktree** (répertoire temporaire), deux fichiers :
   - `question.md` : la fiche (chemin) ; le delta relu (index du worktree, empreinte `FP`, plage `BASE_SHA...HEAD`) ; la grille (`.ai-debate/grids/v1.md`, version 1) ; la consigne A6, « régressions hors cadrage » : *qu'est-ce qui a changé que la fiche ne demande pas, et qui d'autre lit ce que le delta a touché ? Pour chaque fichier hors du `touches` de la fiche et chaque structure partagée modifiée, énumérer les lecteurs et vérifier chacun* ; la règle que le delta est figé pendant le débat (un défaut prouvé est une objection, il sera corrigé après) ; l'interdiction de recopier la moindre valeur de secret.
   - `context.md` : le résultat de `check-baseline-regression.sh`, la liste des fichiers du delta, `git diff --cached --stat`, puis le diff complet. Les agents du cockpit n'ont qu'un accès en lecture aux fichiers, sans commande `git` : le diff doit donc figurer dans le contexte.

   Avant de créer la discussion, deux contrôles bloquants sur le diff, `git -C "$WT" diff --cached > "$TMP/delta.diff"` (code lu : non nul ⇒ cas D `error`) :
   - **Taille** : `wc -c < "$TMP/delta.diff"` au plus 120 000. Au-delà : cas D « lot trop volumineux pour une revue autonome, découper la fiche ». Aucun résumé de repli : une revue sans le diff complet ne vaut pas revue.
   - **Secrets** (tout le diff : lignes ajoutées, supprimées **et de contexte**, puisque le diff entier est transmis), même famille de motifs que le cockpit (`Bearer`/`Basic`, `sk-`/`pk-`/`rk-`, `gh[pousr]_`, JWT `eyJ…`, `token|secret|password|api_key|authorization` en clé: valeur) :
     ```bash
     SECRET_RE='(bearer|basic)[[:space:]]+[A-Za-z0-9._~+/=-]{16,}|(^|[^[:alnum:]])(sk|pk|rk)-[A-Za-z0-9_-]{8,}|gh[pousr]_[A-Za-z0-9]{20,}|eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}|(api[_-]?key|access[_-]?token|refresh[_-]?token|token|secret|password|passwd|authorization)[^[:alnum:][:space:]:=]?[[:space:]]*[:=][[:space:]]*[^[:space:]]'
     grep -EiI -e "$SECRET_RE" "$TMP/delta.diff" > "$TMP/secrets.txt"; rc=$?
     ```
     `rc` 0 : au moins une correspondance ⇒ cas D « secret dans le delta » ; `rc` 2 ou plus : scan impossible ⇒ cas D `error`. `rc` 1 : aucune correspondance, continuer. Rien n'est transmis au cockpit tant que le contrôle n'est pas passé. Ne jamais afficher ni recopier le contenu de `secrets.txt` : donner seulement le nombre de lignes et les fichiers (relancer la commande fichier par fichier). Le motif est volontairement large : un faux positif est aussi un cas D, que l'humain lève en nommant les correspondances comme fausses à la reprise.
     Joindre ensuite le diff complet à `context.md`, puis relancer le même `grep -EiI -e "$SECRET_RE"` sur `question.md` et `context.md` **en entier**, sans filtre de préfixe (sortie de gate comprise) ; une correspondance ⇒ cas D « secret dans le delta », la discussion n'est pas créée.
4. Créer la discussion :
   ```bash
   (cd "$COCKPIT" && bin/ai-debate new --title "aic-dev <scope>/<id> — revue du delta" \
     --question-file "$TMP/question.md" --context-file "$TMP/context.md" \
     --source-path "$WT" --base "$BASE_SHA" --head HEAD \
     --arbitration auto --grid 1 --type quality)
   ```
   La sortie `NEW: id=<DID> path=<chemin dans le cockpit>` donne l'identifiant ; code 2 : arrêt (`ERROR:` sur stderr), cas D `error`. Aucun commit n'ayant été fait depuis `BASE_SHA`, la plage `--base`/`--head` est vide : le delta relu est l'index, joint dans le contexte.
5. Lancer le débat, producteur = `AUTHOR`, en arrière-plan avec journal hors worktree (un tour dure des minutes ; `run` est borné par `--max-turns`) :
   ```bash
   (cd "$COCKPIT" && bin/ai-debate run "$DID" --next "$AUTHOR" --max-turns "$MAX_TURNS" \
     --context-mode read-only --allow-real-agents \
     "${AGENT_ARGS[@]+"${AGENT_ARGS[@]}"}")
   ```
   Attendre la fin du processus. **Son code de retour ne décide rien** : `run` rend 0 aussi quand le budget est atteint.
6. Lire l'issue : `(cd "$COCKPIT" && bin/ai-debate status "$DID" --json)`, avec `jq`. Exiger `.contract == 1` (sinon cas D `error`). L'issue se lit par `.outcome` uniquement.

### 6. Lire l'issue

Table exhaustive, par `.outcome` :

| `outcome` | Suite |
|---|---|
| `consensus_auto` | étape 7, après les contrôles listés ci-dessous |
| `human_required` | cas D ; la demande est dans `.question` et `.escalation` |
| `blocked` | cas D ; `.escalation` ou `.stop_reason` |
| `agent_unavailable` | cas D ; `.unavailable` (`agent`, `cause`, `kind`, `remediation`) ; relancer le même `run` après remédiation reprend au même tour |
| `in_progress`, `awaiting_judge` | cas D « budget de tours épuisé » (`debate.max_turns`) |
| `error` | cas D ; `.error_reason` |
| `pending_rebase` | cas D ; un pending de conflit de hash est à intégrer à la main |
| `not_started`, `human_arbitrated`, toute autre valeur | cas D ; jamais traité comme un consensus |

Contrôles avant d'accepter `consensus_auto` : `.arbitration == "auto"`, `.grid_version` non vide, `.scores` non vide, `.escalation` vide, `.error_reason` vide, aucune entrée de score `A…` différente de `ok`. Un manquement : cas D. Lire ensuite la section `## Décision automatique` de la discussion (désaccords résiduels compris) :

```bash
awk '/^## Décision automatique/{f=1;next} /^## /{f=0} f' "$COCKPIT/<chemin NEW>"
```

Des désaccords résiduels qui touchent un critère A : cas D. Des corrections acceptées pendant le débat et pas encore faites : « Ronde de correction ».

#### Ronde de correction

Un constat est corrigeable sans humain quand c'est un défaut de code **prouvé**, dans le périmètre de la fiche, sans choix produit ni changement de contrat (sinon cas D). Le corriger modifie le delta : la discussion en cours ne vaut plus pour lui. Reprendre à l'étape 4 puis ouvrir une **nouvelle** discussion (étape 5), avec la précédente citée dans `context.md`. Une seule ronde de correction par run : si la seconde revue demande encore une correction, cas D (« la revue ne converge pas sur un delta stable »).

### 7. Preuve, ship, commit, push, PR (`consensus_auto`)

1. **Delta inchangé** : `bash .ai/scripts/delta-fingerprint.sh --staged` doit rendre `FP`. Sinon, ou en cas d'erreur : cas D (delta modifié pendant la revue).
2. **Exporter la preuve** dans `.docs/features/<scope>/<id>/review/<AAAA-MM-JJ>-<8 premiers caractères hexadécimaux de FP>.md` (créer le dossier ; `date +%F` pour la date). En-tête puis corps :
   ```text
   ---
   delta: <FP>
   base: <BASE_SHA>
   head: HEAD
   reviewer: debate
   verdict: go                      (go avec réserves si la décision liste des désaccords résiduels)
   source: ai-debate <DID>
   mode: staged
   ---
   ```
   Corps : version de la grille, scores (`.scores`), `.stop_reason`, la section `## Décision automatique` copiée telle quelle, l'identifiant et le chemin de la discussion. **Ne jamais reformuler, tronquer ni réécrire** le texte de la décision automatique. Une ligne du corps qui commence par `VERDICT:` doit s'accorder avec l'en-tête ; une contradiction entre l'issue (`consensus_auto`) et le texte, ou un retour `invalid` de `check-review-evidence.sh` (`verdict-contradictoire`, `verdict-illisible`), est un cas D « verdict contradictoire ». Aucune valeur de secret (le diff a déjà été scanné). Puis `git -C "$WT" add` de ce fichier.
3. **Entrée de worklog** (« aic-dev : PR ouverte ») : étape, discussion, preuve. Sans URL de PR, qui n'existe pas encore. Le worklog est exclu de l'empreinte.
4. **`aic-ship`** : dérouler les étapes 1 à 7 du workflow du skill `aic-ship` (`.claude/skills/aic-ship/workflow.md` ou `.agents/skills/aic-ship/workflow.md`) : checks, `check-review-evidence.sh <scope/id> --staged --require-delta`, non-régression rejouée, verdict. `NO-GO` : si le correctif modifie le delta, ronde de correction (une seule) ; sinon cas D. L'étape 8 d'`aic-ship` (attendre confirmation) est satisfaite par le `go` donné sur la proposition `Exécution : aic-dev` ; l'étape 9 (revérification de la preuve juste avant le commit, liste du périmètre prévu) s'applique telle quelle.
5. **Commit puis push**, en s'arrêtant au premier échec (chaque commande est exécutée seule, sans pipe, et son code est lu) :
   ```bash
   git -C "$WT" diff --cached --name-only > "$TMP/perimetre.txt"
   printf '%s\n' "<message de commit en français, type choisi par intention (.ai/index.md)>" > "$TMP/commit-msg.txt"
   git -C "$WT" commit -F "$TMP/commit-msg.txt"; rc=$?
   ```
   Le message passe par un fichier : un heredoc placé après un pipe part dans le mauvais processus. `rc` non nul (hook refusé, fiche, fraîcheur) : STOP, cas D `commit-refuse` (rien n'est commité), jamais `--no-verify`, jamais un second commit pour contourner. Sinon :
   ```bash
   EXPECTED_HEAD="$(git -C "$WT" rev-parse HEAD)"
   bash .ai/scripts/check-commit-perimeter.sh --expected "$TMP/perimetre.txt" --commit HEAD
   ```
   (depuis le worktree). Avant le push, contrôler **explicitement** : `git -C "$WT" rev-parse HEAD` vaut `EXPECTED_HEAD`, et `git -C "$WT" rev-parse --abbrev-ref HEAD` vaut `aic/<scope>-<id>` ; sinon STOP. Base avancée : `git fetch origin`, puis si `git diff --name-only $BASE_SHA origin/<base>` recoupe le delta, cas D (conflit de rebase potentiel) ; ne jamais rebaser ni fusionner la base sans accord.
   ```bash
   git -C "$WT" push -u origin "aic/<scope>-<id>"; rc=$?
   ```
   Jamais `--force`, jamais une autre référence que cette branche. `rc` non nul : STOP, cas D `push-refuse`. Le commit est celui du run et n'est pas poussé : remettre le travail dans l'index par `git -C "$WT" reset --soft "$BASE_SHA"` pour que la reprise retrouve le worktree sans commit.
6. **Description de PR** (fichier hors worktree `<repo>.worktrees/aic-<scope>-<id>.pr.md`), contrat : lien de la discussion (identifiant, chemin dans le cockpit) ; version de grille et scores ; risk ledger (`.ai/quality/QUALITY_GATE.md`, § Risk Ledger) ; preuves avec commandes et périmètre (gate, ligne `BASELINE`, ligne `REVIEW_EVIDENCE`, fichier de preuve) ; section **« Régressions hors cadrage »** (fichiers hors `touches` et justification, différences des surfaces partagées, lecteurs vérifiés) ; fiche et worklog touchés. Si l'hébergeur plafonne la description (Azure DevOps : 4 000 caractères), condenser et renvoyer vers le fichier de preuve versionné de la branche.
7. **Ouvrir la PR**, jamais en la mergeant :
   - `delivery.pr_create_cmd` configurée : l'exécuter depuis le worktree, dans un `bash -c`, avec ces variables d'environnement : `AIC_PR_BRANCH` (`aic/<scope>-<id>`), `AIC_PR_BASE` (la base), `AIC_PR_TITLE`, `AIC_PR_BODY_FILE` (le fichier de l'étape 6). Exemple de valeur : `gh pr create --base "$AIC_PR_BASE" --head "$AIC_PR_BRANCH" --title "$AIC_PR_TITLE" --body-file "$AIC_PR_BODY_FILE"`. Un code non nul : STOP, la branche est poussée, nommer l'action humaine.
   - Sans commande configurée, ou mécanisme inconnu : ne **jamais supposer `gh`**. S'arrêter avec la branche poussée, le fichier de description prêt, et l'action humaine nommée : « ouvrir une PR de `aic/<scope>-<id>` vers `<base>`, titre `<…>`, description = `<fichier>` ».
8. Rapport final : URL de la PR (ou chemin du fichier de description et action humaine), fiche, discussion, scores, `BASELINE` et `REVIEW_EVIDENCE`. Rien d'autre à faire : le merge est humain.

### 8. Cas D : dossier de décision

La liste est fermée ; aucune décision n'est prise par un agent ni par l'écoulement d'un délai. Cas D :

- risk ledger coché (breaking change, migration de données, sécurité/auth/tenancy, compatibilité arrière) ;
- contrat partagé ou public à changer sans que la fiche le demande ; passage cross-scope ;
- choix produit : plusieurs directions plausibles, aucune ne domine ;
- la grille ne tranche pas : critère A rouge après la ronde de correction, budget de tours épuisé, issue du débat autre que `consensus_auto`, verdict contradictoire, `BASELINE` `regression` ou `inconclusive` non levé ;
- secret dans le delta, lot trop volumineux pour une revue autonome (plus de 120 000 octets de diff) ;
- agent indisponible de façon structurelle, conflit de rebase sur une surface partagée, commit ou push refusé, reprise impossible ;
- merge, push sur la branche d'intégration, publication : jamais dans un run.

Procédure d'arrêt. **En cas D, rien n'est commité, rien n'est poussé, aucune PR n'est ouverte** (ni brouillon ni commit de sauvegarde) :

1. **Conserver le travail dans le worktree.** S'il porte un delta, l'indexer (`git -C "$WT" add -A`) et le laisser tel quel, sans commit. Les commandes d'état de `git` restent la preuve de ce qui est conservé.
2. **Écrire le dossier** `.docs/features/<scope>/<id>/decision-requise.md`, forme du contrat de restitution (`.ai/agent/response-style.md`) : date ; étape arrêtée et cas D (motif) ; **base figée** (`BASE_SHA`), branche, worktree ; **l'enjeu** ; **les options viables et leurs conséquences** ; **une recommandation** ; **une seule question** ; liens : identifiant et chemin de la discussion du cockpit, lignes `BASELINE` et `REVIEW_EVIDENCE`, fichiers de preuve. Aucune valeur de secret : un cas « secret dans le delta » nomme les fichiers et le nombre de correspondances, jamais leur contenu.
3. **Fiche** : `progress.blockers` renseigné (une ligne : date, la question en une phrase, identifiant de la discussion), `resume_hint` (« répondre à la question de `decision-requise.md`, puis `/aic-dev --resume <scope/id>` depuis le worktree `<repo>.worktrees/aic-<scope>-<id>` »), entrée de worklog « aic-dev : arrêt (cas D) » avec l'étape arrêtée, l'`outcome`, la discussion, `BASE_SHA` et la question.
4. **La discussion reste garée** sur la même question (ne pas la clore, ne pas arbitrer à la place de l'humain).
5. **Rapport de fin de run** : résultat d'abord (arrêt en cas D, aucune PR, travail conservé dans le worktree), le **chemin de `decision-requise.md`**, puis la même question unique avec « Modèle conseillé pour la suite : … ». Sans réponse, rien ne se décide ; `aic-status` montre la fiche bloquée.

## LOT

Plusieurs fiches : un run par fiche, une PR par fiche, dans l'ordre des `depends_on` et contrat-first ; la proposition est une table (une ligne par fiche avec son mode d'exécution) et un seul `go` la valide. Jamais en parallèle sur un même dépôt sans worktrees séparés à write-sets disjoints. Un cas D sur une fiche n'arrête pas les fiches indépendantes ; il bloque celles qui en dépendent.

## REPRISE

`/aic-dev --resume <scope/id>` reprend un run arrêté en cas D, sans refaire le développement. Rien n'ayant été commité ni poussé, la reprise s'appuie sur le worktree conservé.

1. Retrouver le contexte : worktree `<repo>.worktrees/aic-<scope>-<id>`, `decision-requise.md`, fichier d'état, `progress.blockers` et `resume_hint`, dernière entrée « aic-dev » du worklog. Worktree absent : cas D « reprise impossible » (rien n'a été poussé, relancer un run depuis le début).
2. **Base figée** : relire `BASE_SHA` (worklog et `decision-requise.md`) et vérifier qu'aucun commit n'a été fait sur la branche depuis : `git -C "$WT" rev-parse HEAD` doit valoir `BASE_SHA`. Sinon cas D « reprise impossible » : un delta déjà commité ne se relit pas comme l'ensemble du changement.
3. Exiger la réponse de l'humain à la question du dossier (dans le chat). Sans réponse : le dire et s'arrêter ; aucun délai ne tranche. Une réponse qui désigne les correspondances d'un cas « secret dans le delta » comme faux positifs lève ce cas (à écrire dans le worklog) ; sinon retirer le secret du delta.
4. Appliquer la décision au delta (code, fiche) si elle en demande une, puis **supprimer `decision-requise.md`** (sa trace reste dans le worklog : il ne doit pas entrer dans la PR) et vider `progress.blockers`.
5. **Restager tout le travail** (`git -C "$WT" add -A`) et **recalculer l'empreinte sur l'ensemble du changement** (`delta-fingerprint.sh --staged`). Toute nouvelle revue porte sur ce delta complet. Reprendre selon la cause :
   - `agent_unavailable` ou budget épuisé, et empreinte identique à celle du fichier d'état : repasser la sonde, relancer le même `run <DID>` (mêmes arguments ; nombre de tours donné par l'humain pour un budget épuisé) ;
   - delta modifié, ou tout autre cas : rejouer à partir de l'étape 4 (gate, contrôles de taille et de secrets) avec une **nouvelle** discussion dont `context.md` cite la décision humaine et l'ancienne discussion ;
   - échec de gate, de commit ou de push : rejouer cette étape.

## NON-NEGOTIABLE RULES

- Jamais de merge, jamais d'auto-complete, jamais de push sur la branche d'intégration, jamais de `--force` ni de `--no-verify`. En cas D : ni commit, ni push, ni PR.
- Le `go` n'est jamais détecté lexicalement : il valide la proposition qui le précède, mode d'exécution compris, et vaut accord pour le commit, le push et la PR **de ce run** uniquement.
- Sans cockpit joignable, contrat `ai-debate-contract 1` et deux agents sondés : pas de revue autonome, la proposition dit « en session » avec la raison. Aucun mode dégradé à un seul agent.
- L'issue du débat se lit par `status --json`, champ `outcome` ; le code de retour de `run` ne vaut rien. Une sortie vide, tronquée ou en erreur ne vaut jamais `go`.
- Une preuve ne vaut que pour l'empreinte exacte qu'elle porte : toute modification du delta après la revue impose de refaire gate et revue (une seule ronde de correction par run).
- Les décisions de la liste D ne sont jamais prises par un agent.
- Un seul scope primaire par run ; cross-scope : HANDOFF et cas D.
- `aic-dev-plan`, `aic-review` et `aic-ship` gardent leur contrat et restent invocables seuls.
- Ne jamais supposer `gh` (ni un autre hébergeur) : la PR s'ouvre par `delivery.pr_create_cmd`, sinon par un humain.
- Aucune valeur de secret ni donnée client dans une discussion, une preuve ou une PR.

## RESTITUTION

Résultat d'abord : URL de la PR ou action humaine nommée, ou arrêt en cas D avec le chemin de `decision-requise.md` et sa question unique. Puis ce qui sert l'objectif : fiche et étape, discussion et scores, lignes `BASELINE` et `REVIEW_EVIDENCE`, points de vigilance. Mots courants et précis, selon `.ai/agent/response-style.md` (le charger avant la clôture).
