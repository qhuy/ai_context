# Workflow — aic-dev

**Goal** : mener une fiche cadrée de `spec` ou `implement` jusqu'à une PR ouverte : plan, implémentation, gate, revue proportionnée au risque, commit, push et PR. Un cas D rend la main sans commit, push ni PR ; le travail reste dans le worktree.

**Role** : exécutant autonome borné. Il applique `dev-plan`, `quality-gate` et `aic-ship`, ne décide jamais un cas D, ne merge jamais et ne pousse jamais sur la branche d'intégration. La grille A–D vit dans le cockpit, `.ai-debate/grids/v<debate.grid_version>.md` (défaut v3) : la lire là, sans la recopier.

Cette page porte le parcours nominal. Charger [l'annexe](dev-annexe.md) seulement pour un débat `risky`, une ronde, un cas D, un lot ou `--resume`. Option de chantier autonome (`AI_CONTEXT_DEV_UNATTENDED=1`, chantier lancé) : charger aussi [dev-chantier.md](dev-chantier.md), dont le classement des situations d'arrêt remplace les cas D, le `go` et les passages de relais de cette page, sans rien en retirer.

## INPUT

- `<scope>/<id>`, ou un lot décrit dans l'annexe.
- `--resume <scope/id>` : charger « Reprise » dans l'annexe.
- Déclenchement : un `go` sur une proposition portant `Exécution : aic-dev`. Jamais par détection d'un mot-clé ni sans proposition préalable ; sans fiche cadrée, STOP vers `aic-frame`.

## CONFIGURATION

`bash .ai/scripts/aic.sh dev` affiche la configuration sans lancer le run. Précédence : variable d'environnement, `.ai/project/config.yml`, `.ai/config.yml`.

| Clé | Variable | Rôle |
|---|---|---|
| `debate.cockpit_path` | `AI_CONTEXT_DEBATE_COCKPIT` | racine optionnelle du cockpit ; absent, vide ou introuvable : sonde CLI directe et pas de débat |
| `debate.codex_args` | `AI_CONTEXT_DEBATE_CODEX_ARGS` | arguments opaques de Codex ; vide explicite désactive la variable du cockpit |
| `debate.claude_args` | `AI_CONTEXT_DEBATE_CLAUDE_ARGS` | arguments opaques de Claude ; même règle |
| `debate.review_trivial` | — | candidats `agent|modèle|effort` ordonnés ; défaut `codex|gpt-5.6-luna|low`, puis `claude|sonnet|low` |
| `debate.review_standard` | — | défaut `codex|gpt-6-astra|medium`, puis `claude|sonnet|medium` |
| `debate.review_risky` | — | défaut `claude|opus|high`, puis `codex|gpt-6-astra|high` |
| `debate.max_turns` | — | budget par run, défaut 10 |
| `debate.max_iterations` | — | plafond par discussion, défaut 8, entier de 5 à 9999 ; illisible : erreur, jamais le défaut |
| `debate.timeout_seconds` | `AI_CONTEXT_DEBATE_TIMEOUT` | délai de chaque tour, défaut 900 |
| `debate.grid_version` | `AI_CONTEXT_DEBATE_GRID_VERSION` | grille, défaut 3 |
| `quality.full_test_cmd` | `AI_CONTEXT_FULL_TEST_CMD` | suite complète, exigée dans un dépôt de code |
| `delivery.pr_create_cmd` | — | commande d'ouverture de PR ; absente : action humaine |
| `delivery.pr_draft` | — | `true` seulement si cette commande ouvre une PR en brouillon quand `AIC_PR_DRAFT=1` ; exigé par `aic.sh dev launch` (chantier autonome) |

`review.risky_paths`, `review.trivial_max_lines` et `review.min_level` durcissent le niveau calculé par `review-level.sh` ; ils ne peuvent jamais l'abaisser. Tous les extraits et scripts s'exécutent sous bash, jamais par collage dans zsh. Le fichier d'état hors dépôt conserve au minimum `step`, `round`, `discussion`, `fingerprint`, `base`, `level` et `conventions` ; son contrat complet est dans l'annexe.

## PRÉCONDITIONS

Une seule précondition fausse produit `Exécution : en session (raison : <précondition>)` et rien ne démarre.

1. Dépôt git et mécanisme de PR possible ; TFVC ou `none` sont refusés.
2. `bash .ai/scripts/check-feature-docs.sh --strict <scope/id>` vert, phase `spec` ou `implement`, un seul scope primaire.
3. Fiche présente dans `origin/<base>` (`git cat-file -e origin/<base>:.docs/features/<scope>/<id>.md`). Vérifier 2 et 3 dans un worktree jetable créé depuis la base, jamais dans le checkout principal.
4. La présence et la santé du cockpit sont informatives à l'orientation. Valider `contract-version` exactement `ai-debate-contract 1`, la grille `v$GRID.md` et `debate_max_iterations .` seulement si le chemin débat est effectivement choisi après calcul du niveau et sonde de deux fournisseurs. Le contrat 1 couvre `new --max-iterations`, `status --json` et `add-context`. L'absence de cockpit ne bloque aucun niveau. Son absence ou son incompatibilité fait appeler directement les CLI par la sonde et une revue `risky` utilise le chemin adverse.
5. `bash .ai/scripts/aic-dev-probe.sh --level=<niveau estimé> --author="$AUTHOR"` rend 0 dès qu'un candidat répond et affiche le modèle retenu, le reviewer et la cause des refus précédents. Un second fournisseur est un bonus. Le code 40 signifie qu'aucun agent n'est disponible : cas D avec les remédiations exactes de la sonde. Quand la table du niveau est absente mais que `debate.codex_args` ou `debate.claude_args` existe, ces arguments opaques ne qualifient aucun modèle pour la revue adverse : code 40 dès cette précondition, avec ou sans cockpit, remédiation `configurer debate.review_<niveau>`, jamais remplacement silencieux par les candidats par défaut.
6. Aucun cas D connu d'avance ; charger la liste de l'annexe si un signal existe.
7. La branche `aic/<scope>-<id>` n'existe pas ; sinon reprendre.
8. `bash .ai/scripts/check-baseline-regression.sh --plan --base=origin/<base>` rend `planned`, ou `skipped … code=absent` pour un dépôt documentaire. `skipped` avec `code=present|unknown` interdit l'autonomie : raison « commande de suite complète absente » si `quality.full_test_cmd-absent`, sinon « non-régression non vérifiable ». `repo_code_presence` définit le code depuis `coverage` et les fichiers suivis ; `unknown` ne vaut jamais documentaire.

## NIVEAU DE REVUE

`bash .ai/scripts/review-level.sh --staged` calcule le plancher lié à l'empreinte du delta :

| Niveau | Quand | Preuve admise |
|---|---|---|
| `trivial` | petite documentation, aucun signal de risque | relecture `session`, adverse ou débat |
| `standard` | reste sans signal de risque, dont consignes d'agent | `adverse-review` ou débat |
| `risky` | gate/GO/push, sécurité, données, contrat, chemin configuré | débat AI Debate si le cockpit et deux fournisseurs répondent ; sinon revue adverse croisée, ou même agent marqué non croisé |

La proposition annonce une estimation et ses raisons. Le calcul sur le delta fait foi, peut monter et ne redescend jamais ; après correction, passer `--min-level=<niveau déjà exigé>`. `check-review-evidence.sh` refuse toute source ou tout niveau insuffisant ; une preuve sans `level:` vaut `trivial`.

## DÉROULÉ

Une étape inachevée n'est jamais sautée. Mettre `step` à jour après chaque étape. `AUTHOR` vaut `claude` ou `codex` selon l'exécutant. Le reviewer est l'autre fournisseur s'il répond ; sinon `AUTHOR` est rappelé dans un processus neuf, sans son historique, et la preuve/PR portent « revue non croisée ».

### 1. Worktree et branche

Exécuter `git fetch origin`, puis créer `aic/<scope>-<id>` depuis `origin/<base>` avec `git worktree add --no-track` ; sans `--no-track`, un push implicite viserait la base. Travailler uniquement dans ce worktree. Figer `BASE_SHA=HEAD` dans l'état et le premier worklog. Aucun commit avant l'étape 7.

### 2. Plan

Exécuter `dev-plan`. Pour chaque `touches`, lancer `features-for-path.sh <chemin> --with-docs` et lire les invariants voisins. Lire les règles présentes parmi `back.md`, `front.md`, `architecture.md`, `security.md`, `tech-*.md`, `stack-*.md`; inscrire leurs chemins, même si la liste est vide, dans `conventions=` et le worklog. Le producteur, le reviewer et le juge liront ces mêmes fichiers sans recopie. Worklog : surfaces, ordre, contrats, conventions, checks. Invariant contredit, `BLOQUER`, HANDOFF ou contrat inconnu : cas D.

### 3. Implémentation

- Traduire chaque comportement de `Comportement attendu` et chaque contrôle de `Validation` en tests automatisés avant le code ; constater le rouge attendu dans `$TMP/derived-tests-red.txt`, puis obtenir le vert. Tenir dans le worklog une table par comportement : `fichier::test` ou `non couvert : raison`.
- Suivre comportement, contrats et non-goals ; appliquer `utility-reuse.md` avant toute mécanique générique ; ne pas introduire de dépendance non prévue.
- Avant l'empreinte, mettre la fiche à jour (`touches`, décisions, phase `review`, bloqueurs vides, reprise sans URL), puis lancer `check-feature-docs --strict` et `check-feature-freshness --worktree --strict`. Régénérer les index si statut ou fiche change. Seul le worklog est hors empreinte.
- Aucun commit. Toute décision produit, risk ledger, contrat hors fiche, dépendance nouvelle ou cross-scope : cas D.

### 4. Gate et non-régression

1. Indexer le travail, appliquer `quality-gate.md` phases 1 à 3 et `check-feature-freshness.sh --staged --strict`. `REVIEW_EVIDENCE: missing` est normal ici. Rejouer si la fiche hors worklog change ; un worklog seul ne périme pas la revue.
2. Lancer `check-baseline-regression.sh --base=origin/<base>`, puis `--reuse` quand empreinte, commande de suite, HEAD et base sont identiques. `ok|preexisting` continuent, en nommant le rouge hérité. `skipped code=absent` continue avec note de PR ; `skipped code=present|unknown` est le cas D « non-régression non vérifiable sur un dépôt qui contient du code ». `regression|inconclusive` exige correction puis rejeu ; `inconclusive reason=base-non-creee` est un NO-GO dit une fois : ne pas relancer tant que ni le delta ni l'environnement n'ont changé, sinon cas D. Exception « fiches ignorées » : aucun résultat n'est mémorisé ni réutilisé.
3. Une gate rouge peut être corrigée une fois ; encore rouge : cas D « échecs répétés ». Conserver commandes, codes et sorties complètes.

### 5. Niveau puis revue

Restager après contrôle de `git status`, calculer `FP` par `delta-fingerprint.sh --staged` et le niveau par `review-level.sh --staged`. `empty`, `error` ou niveau incalculable : cas D.

- Rejouer `aic-dev-probe.sh --level="$LEVEL" --author="$AUTHOR"` sur le niveau réel. La sonde n'annonce que des triples qualifiés : des anciennes clés sans `debate.review_<niveau>` rendent 40 dès la précondition (`--for-adverse` reste accepté et équivaut). Un niveau réel plus élevé sans table est donc un cas D avec cette remédiation, jamais un appel adverse avec un modèle par défaut. Après configuration, reprendre la sonde ; une nouvelle sélection exige aussi le recalcul de l’empreinte et la gate si la configuration appartient au delta. Transmettre seulement le `reviewer=<agent:modèle:effort>` qualifié à `adverse-review.sh --author="$AUTHOR" --adverse=<agent> --model=<modèle> --effort=<effort>`. Extraire séparément de `available=` le triple du fournisseur `$AUTHOR` et ajouter `--author-model=<modèle-auteur> --author-effort=<effort-auteur>` ; ne jamais croiser les options entre fournisseurs. Sans triple auteur, un repli vers l'auteur s'arrête en `fallback reason=modele-auteur-absent` (cas D) au lieu de partir sur le modèle par défaut ; la preuve porte `model:` et `effort:` effectivement utilisés.
- Sur toute issue `ok` ou `fallback`, signaler à l’utilisateur `integrite=modifiee` ou `integrite=inconnue`, puis vérifier l’état du dépôt avant d’agir. Le relevé ne désigne pas l’auteur du changement ; un état inconnu ne vaut jamais intact.
- `trivial|standard` : lancer cette revue dans un contexte neuf avec `--staged --out="$TMP/export/proof.md"`. `ok` avec `go|go avec réserves` continue ; `blocked` passe par l'unique ronde. Si `crossed=no`, reprendre littéralement « revue non croisée » dans la PR. `fallback`, intégrité modifiée ou inconnue, ou delta changé : cas D ; sortie vide, tronquée ou en erreur ne vaut jamais `go`.
- `risky` : si `available=` contient Claude et Codex, valider alors le cockpit, son contrat, sa grille et son plafond. S'ils sont valides, charger « Débat risqué » dans l'annexe et transmettre les modèles/efforts à `aic-dev-debate-loop.sh`. Sinon, utiliser la revue adverse `risky` avec le `reviewer=` annoncé par la sonde : croisée si l'autre fournisseur répond (`crossed: yes` dans la preuve), sinon même agent dans un contexte neuf (`review_note: revue non croisée`, repris dans la PR). Sans cockpit exécutable, lancer la revue adverse avec le candidat annoncé. Avec un seul fournisseur, appliquer ce même repli non croisé. L'absence du second agent n'est jamais un arrêt.
- Option de chantier autonome (`AI_CONTEXT_DEV_UNATTENDED=1`) : les corrections « une fois » de cette procédure (gate, `blocked`, `NO-GO`) deviennent la boucle sans plafond de `dev-annexe.md`, « Ronde de correction ».

### 6. Lire l'issue `risky`

Appliquer les contrôles de statut et exiger `consensus_auto` seulement si un débat a réellement été lancé. Dans ce cas, `consensus_auto` continue après validation de `contract=1`, `arbitration=auto`, grille et scores non vides, aucune escalade/erreur, tous les scores A à `ok`, puis lecture littérale de `## Décision automatique`. `agent_unavailable` déclenche une sonde : un agent restant fait la revue adverse en contexte neuf, marquée « revue non croisée » ; aucun agent disponible devient le cas D avec sa remédiation exacte. `human_required` par plafond, `blocked`, `error`, `pending_rebase`, `not_started`, `human_arbitrated` ou valeur inconnue restent des cas D. `in_progress|awaiting_judge` avec `renvoi=1` ouvre l'unique ronde de correction ; sinon budget épuisé. Pour une revue adverse `risky`, `go|go avec réserves` passe directement à l'étape 7 sans lire de statut ni exiger `consensus_auto`; `blocked` ouvre la ronde adverse décrite dans l'annexe.

### 7. Preuve, ship, commit, push, PR

1. Recalculer l'empreinte staged et exiger `FP`.
2. Préparer toute preuve hors dépôt. Un débat `risky` porte `reviewer: debate`, `source: ai-debate <DID>` et `level: risky`. Une revue adverse croisée porte `source: adverse-review`, `level: <niveau>` et `crossed: yes`. Une revue à agent unique porte en plus `review_note: revue non croisée`. Toute sortie vide, tronquée, en erreur ou sans verdict final est refusée. Exporter par `aic-dev-export-evidence.sh --scope=<scope> --id=<id> --fingerprint="$FP" --proof=<preuve>`, où `FP` est la sortie telle quelle de `delta-fingerprint.sh --staged` (`sha256:<hex>`, la valeur de l'en-tête `delta:`). Après revue adverse `risky`, exporter la preuve seule, sans discussion. Après débat, joindre la discussion complète.
3. Worklog « aic-dev : PR ouverte » : étape, niveau et raisons, discussion/revue, preuve, puis « À vérifier avant merge » avec une case littérale par réserve, ou « aucune » ; pas encore d'URL.
4. Appliquer `aic-ship` étapes 1 à 7, dont `check-review-evidence --staged --require-delta` et la non-régression `--reuse` sur la même base. Son étape 8 est satisfaite par le `go`; son étape 9 reste obligatoire. `NO-GO` corrige une fois ou devient cas D.
5. Écrire le message français dans un fichier, commiter avec `git commit -F`, vérifier le périmètre, HEAD et branche, puis fetch. Recoupement entre base avancée et delta : cas D, sans rebase automatique. Pousser uniquement `aic/<scope>-<id>`, sans `--force`. Commit refusé : cas D sans contournement. Push refusé : cas D et `reset --soft "$BASE_SHA"` pour rendre le delta reprenable.
6. Description de PR hors worktree : niveau/raisons, discussion, grille/scores, risk ledger, commandes et résultats de gate, `BASELINE`, `REVIEW_EVIDENCE`, preuve, réserves, régressions hors cadrage et lecteurs vérifiés, fiche/worklog. Condenser sous la limite de l'hébergeur en renvoyant vers la preuve. Reprendre littéralement les lignes `CO-OWNER-UNTRACED:` du dernier contrôle de fraîcheur du delta livré (stdout et stderr conservés par `aic-ship`) sous « Fiches co-propriétaires non tracées, à confirmer », avec la consigne de vérifier les comportements concernés. Si aucune ligne n’est émise, ne rien écrire sur ce point, pas même une rubrique vide.
7. Exécuter `delivery.pr_create_cmd` sous bash avec `AIC_PR_BRANCH`, `AIC_PR_BASE`, `AIC_PR_TITLE`, `AIC_PR_BODY_FILE`. Sans commande ou en cas d'échec, garder branche poussée et description prête, puis nommer l'action humaine ; ne jamais supposer `gh`.
8. Après URL réelle seulement, l'ajouter au worklog dans un commit `docs(<scope>): consigne l'URL de la PR d'aic-dev` qui ne contient que ce worklog, puis pousser sans force. Un échec est rapporté, pas classé cas D.
9. Rapporter URL/action, fiche, discussion, scores, `BASELINE`, `REVIEW_EVIDENCE` et réserves. Le merge reste humain.

### 8. Cas D

Charger « Cas D » dans l'annexe : liste fermée, conservation sans commit/push/PR, dossier de décision et état de blocage hors dépôt, une seule question.

## NON-NEGOTIABLE RULES

- Jamais merge, auto-complete, push sur la base, `--force` ou `--no-verify`. Seul commit post-PR : URL dans le worklog.
- Le `go` valide la proposition et les commit/push/PR de ce run seulement.
- Un agent est le cas général ; deux agents sont un luxe. Aucun workflow ne dépend du second fournisseur. Seul « aucun agent disponible » arrête le run, avec remédiation exacte.
- Niveau jamais abaissé ; preuve liée à l'empreinte exacte ; delta modifié = gate et revue refaites, une seule ronde.
- Aucun agent ne tranche un cas D ; un scope primaire, cross-scope = HANDOFF et cas D.
- `aic-dev-plan`, `aic-review`, `aic-ship` restent invocables seuls. Aucun secret ni donnée client dans discussion, preuve ou PR.

## RESTITUTION

Résultat d'abord : URL/action humaine, ou cas D avec chemin hors dépôt et question unique. Puis fiche/étape, discussion/scores, `BASELINE`, `REVIEW_EVIDENCE`, vigilance. Charger `.ai/agent/response-style.md` avant clôture.
