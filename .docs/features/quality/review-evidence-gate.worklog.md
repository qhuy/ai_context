# Worklog — quality/review-evidence-gate

## 2026-10-09 — champs model et effort tolérés (traversée par workflow/aic-dev-skill)

- `adverse-review.sh` écrit désormais `model:` et `effort:` dans l'en-tête de preuve. `check-review-evidence.sh` les tolérait déjà (lecture par clé) : aucun changement du contrôle.
- `tests/unit/test-check-review-evidence.sh` ajoute un cas de garde : preuve avec `crossed`, `model`, `effort` → `ok`.

## 2026-10-06 — preuve risky adverse croisée

- `check-review-evidence.sh` accepte une preuve `source: adverse-review`, `level: risky` uniquement si `crossed: yes` ou si `review_note` commence par « revue non croisée » ; une preuve sans les deux reste `insufficient`.
- Les contrats de revue et de gate, ainsi que leurs miroirs, décrivent les deux cas.
- Validation positive et négative portée par `test-check-review-evidence.sh`.

## 2026-10-06 — preuve risky non croisée

- Intent : aligner le plancher sur la décision 19 de bob-cadrage, sans rendre le niveau `risky` dépendant de deux fournisseurs.
- Fichiers/surfaces : `check-review-evidence.sh`, `QUALITY_GATE.md`, workflows `aic-ship`, tests et miroirs.
- Décision : une preuve `source: adverse-review`, `level: risky` est admise uniquement avec `review_note: revue non croisée`; les autres preuves adverse `risky` restent `insufficient`.
- Validation : cas positif/négatif dans `test-check-review-evidence.sh`, suite complète et smoke prévus.

## 2026-10-04 — création
- Feature créée via `.ai/workflows/feature-new.md` en autopilote (mandat de Huy sur le chantier aic-dev).
- Scope : quality
- Intent initial : plancher qualité commun — revue liée au delta et non-régression hors cadrage.
- Solde le HANDOFF de `core/aic-review-application-skill` (intégration bloquante de la revue dans `aic-ship` et `feature-done`).
- `touches` laissé vide en phase spec : les scripts n'existent pas encore (`check-features` exige des globs résolus) ; à remplir à leur création.

## 2026-10-04 — implémentation
- Scripts créés (source `template/.ai/scripts/*.sh.jinja`, rendu par `dogfood-update.sh --apply`) : `delta-fingerprint.sh`, `check-review-evidence.sh`, `check-baseline-regression.sh`.
- `adverse-review.sh` : `delta=` inséré entre `integrite=` et `out=` ; avec `--out`, en-tête de preuve (`---` … `---`) puis la revue ; replis `perimetre-indisponible` / `delta-vide` si l'empreinte échoue ou ne porte que sur des preuves.
- `aic.sh ship [<scope/id>]` : lignes « revue du delta » et « non-régression » (`--plan`, jamais de rejeu), code retour toujours 0.
- Textes : `aic-ship` (étapes 4 et 5 bloquantes, deux miroirs), `aic-review` (dépôt de la preuve, deux miroirs), `feature-done` (Phase 3 + règle), `quality-gate` (Phase 3 bis + tableau), `QUALITY_GATE` (tableau auto/humain + evidence 5 et 6). Aucun `--strict` repo-wide ajouté (`test-quality-gate-adoption-mode.sh` vert).
- Tests : `test-delta-fingerprint.sh`, `test-check-review-evidence.sh`, `test-check-baseline-regression.sh` (nommés dans `touches`), `test-adverse-review.sh` étendu (`delta=`, en-tête, `out=` dernier champ), smoke : bloc `[0s4/28]` et assertions du rapport `ship`.
- Piège rencontré : un premier jet d'empreinte distinguait fichiers non suivis et fichiers stagés (la même matière donnait deux empreintes, donc `git add` périmait la revue) ; remplacé par l'index temporaire. Les preuves de revue sont exclues de l'empreinte, sinon les stager la périmerait.
- Traces dans les fiches couvrantes (toutes `done`, donc ligne d'historique dans la fiche, worklog scellé) : `core/aic-review-adverse-ai`, `core/aic-review-application-skill`, `core/aic-surface-canonical`, `workflow/intentional-skills`, `quality/gate-strict-perimeter`, `quality/doc-freshness`, `quality/agent-config-validation`, `quality/read-only-checks-contract`, `quality/smoke-test`, `core/feature-index-cache` (contrôle `check-feature-freshness.sh --staged --strict` simulé par index temporaire : exige toutes les fiches couvrantes, pas une par fichier).
- Non fait volontairement : CHANGELOG, MIGRATION, PROJECT_STATE (release v1.8.0 = étape séparée). Propositions :
  - CHANGELOG, section Ajouté : « **quality/review-evidence-gate** — `aic-ship` refuse `GO` sans preuve de revue rattachée à l'empreinte exacte du delta (`delta-fingerprint.sh`, `check-review-evidence.sh`) et la quality gate rejoue la suite complète sur la base et la branche (`check-baseline-regression.sh`, clé optionnelle `quality.full_test_cmd`). » ; section Modifié : « `adverse-review.sh` : champ `delta=` avant `out=` et en-tête de preuve dans le fichier `--out`. `aic.sh ship` affiche l'état de la preuve de revue et de la non-régression. »
  - MIGRATION `## v1.7 → v1.8` : « Aucune migration de données. Pour activer la non-régression, poser `quality.full_test_cmd: '<commande de la suite complète>'` dans `.ai/project/config.yml` (entre apostrophes ; la commande doit restaurer ses dépendances). Sans cette clé, le contrôle est `skipped`. Sans preuve de revue déposée dans `<docs_root>/features/<scope>/<id>/review/`, `aic-ship` rend `NO-GO`. »

## 2026-10-04 — corrections après revue croisée
Revue croisée Codex : `blocked`, huit constats vérifiés et endossés ; corrigés dans le même worktree (template d'abord, puis `dogfood-update.sh --apply`).
- BLOCKER 1 — `delta-fingerprint.sh` : toute commande git en échec (réf inexistante, `git diff`, `git add`, copie d'index), `tf status` en échec ou provider sans périmètre rend `DELTA: error reason=…` (code 1), jamais `DELTA: empty`. `check-review-evidence.sh` répond `REVIEW_EVIDENCE: error reason=empreinte-indisponible` (code 1 ; 0 avec `--warn`).
- BLOCKER 2 — exclusion limitée à `<docs_root>/features/<scope>/<id>/review/<nom>.md` à profondeur exacte (pathspec `:(exclude,glob)` côté git, découpage en segments côté bash). Du code, un `.md` plus profond ou un `.log` sous `review/` compte. `adverse-review.sh` n'écrit plus de `.log` à côté d'une preuve (il serait entré dans le delta).
- BLOCKER 3 — `_read_yaml_scalar` corrigé à la racine (`_lib.sh` + miroir) : valeur entre guillemets lue jusqu'au guillemet fermant, commentaire retiré seulement après un espace hors guillemets. Nouveau `tests/unit/test-read-yaml-scalar.sh` (17 valeurs de lecteurs existants comparées à l'ancienne implémentation figée). Trace dans `core/aic-shell-frontmatter-scalar`.
- MAJOR 4 — `check-baseline-regression.sh` : verdict `inconclusive` (code 1) si la suite n'a pas réellement tourné (126/127, signal, worktree de base non créé, tmp indisponible) ; `preexisting` seulement si les deux côtés ont exécuté et échoué. `aic-ship`, `quality-gate`, `QUALITY_GATE` et `feature-done` traitent `inconclusive` en NO-GO ; la commande doit restaurer ses dépendances.
- MAJOR 5 — preuve : six champs exigés (`base`/`head` vides mais présents), verdict ∈ {go, go avec réserves, blocked}, source non vide, corps non vide ; `invalid file=… reason=…` si le corps contient une ligne `VERDICT:` contradictoire. La preuve la plus récente portant l'empreinte courante décide, sans repli sur une plus ancienne.
- MAJOR 6 — worklogs `<docs_root>/features/**/*.worklog.md` exclus de l'empreinte. `feature-done` : Phase 4 frontmatter, Phase 5 preuve de revue (la Phase 3 bis du gate lui est reportée), Phase 6 scellage citant le fichier de preuve. `aic-ship` reste valide après le scellement.
- MAJOR 7 — `git -c core.hooksPath=/dev/null` pour le `git add -A` de l'index temporaire et pour le `git worktree add` de la base. Test : un hook `post-index-change` / `post-checkout` de sonde ne se déclenche pas (et se déclenche bien sur un `git add` réel).
- MAJOR 8 — suite lancée en arrière-plan sous `wait`, `trap … INT TERM HUP` : arbre de la suite tué, worktree supprimé, sortie 130/143/129. Test : SIGTERM et SIGINT pendant la suite de base, worktree et processus absents ensuite.
- Tests mis à jour ou ajoutés pour chaque point (`test-delta-fingerprint`, `test-check-review-evidence`, `test-check-baseline-regression`, `test-read-yaml-scalar`) ; smoke : le nouveau test rejoint le bloc `[0s4/28]`.

## 2026-10-04 — corrections après revue croisée (seconde passe)
Deux blockers restants, corrigés dans le même worktree (template d'abord, puis `dogfood-update.sh --apply`).
- Verdict du corps : `check-review-evidence.sh` analyse chaque ligne qui commence par `VERDICT:` (casse et espaces tolérés, `*`, `_`, `>` devant) ; jeton lu avant ` —`, ` -`, `:` ou `(`, normalisé. Déclaration divergente ⇒ `invalid reason=verdict-contradictoire` ; inconnue, vide ou `go-ish` ⇒ `verdict-illisible`. La première version ne retenait que la dernière déclaration et ignorait `VERDICT: blocked — raison`.
- `--require-delta` : delta vide ⇒ `missing reason=delta-vide-interdit` (code 1, 0 avec `--warn`). `feature-done` Phase 5 : `check-review-evidence.sh <scope/id> --require-delta` en mode par défaut, sans `--staged` ; `aic-ship` : `--staged --require-delta` ; `quality-gate` Phase 3 bis mentionne l'option. Miroirs Copier rendus.
- Tests ajoutés dans `test-check-review-evidence.sh` : `VERDICT: blocked — raison`, `(raison)`, ` - raison`, deux déclarations (dernière `go`, première `go`), `**VERDICT: go avec réserves**` (accepté et refusé selon l'en-tête), citation `>`, casse, verdict inconnu / vide / `go-ish`, « Verdict global : … » ignoré ; clôture sans fichier indexé, même matière indexée, fiche modifiée après indexation, delta vide avec `--require-delta`.

## 2026-10-04 — troisième passe de revue croisée
- Codex (troisième passe, effort medium) : verdicts contradictoires et index vide fermés ; un dernier
  constat majeur — `aic-ship` vérifiait la preuve avant la suite complète, qui tourne dans le dépôt et
  peut régénérer ou indexer un fichier déjà relu, puis donnait `GO`. Corrigé en session dans les deux
  miroirs du workflow `aic-ship` : revérification de la preuve après la suite (nouvelle étape 6) et une
  dernière fois juste avant le commit (étape 9) ; rendu par `dogfood-update.sh --apply`.

## 2026-10-04 — DONE

### Evidence
- Tests : `bash tests/smoke-test.sh` ✅ ; `for t in tests/unit/*.sh` ✅ (79) ; shellcheck `-S error` ✅
- CI GitHub PR #4 : check et smoke-test verts sur ubuntu et macos (Windows : `yq` absent du runner, non bloquant)
- Revue croisée Codex en trois passes, 13 constats fermés (`review-evidence-gate/revues-croisees/`)

### Livraison
- Commit `c9e4e84`, PR qhuy/ai_context#4 mergée (`19ca55d`) ; publiée en v1.8.0.

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

Extension par `quality/review-depth-by-risk` : `delta-fingerprint.sh --list` (même lecture du delta, un fichier par ligne avec son volume, sortie par défaut inchangée) ; `check-review-evidence.sh` exige une `source` admise et un `level:` couvrant le niveau de `review-level.sh` (issue `insufficient`, `--min-level`, `error reason=niveau-indisponible`, `invalid reason=level-invalide` ; les autres issues et la ligne `ok` sont inchangées). Les preuves de la v1.8.0 sans `level:` valent `trivial`. Tests : `test-delta-fingerprint.sh`, `test-check-review-evidence.sh` étendus.

## 2026-10-04 — empreinte en mode « fiches hors VCS »

Constaté au déploiement v1.9.0 sur fxp/sdk (`.docs/` dans `.gitignore`) : `git add -A -- . ':(exclude,glob).docs/…'` sort en code 1 (« paths are ignored »), donc `DELTA: error reason=git-add-en-echec` et `review-level.sh` en `error reason=delta-illisible`. Correctif : l'ajout sur l'index temporaire se fait sans exclusion, le diff garde les exclusions (empreinte inchangée ailleurs). Test « hors VCS » ajouté à `test-delta-fingerprint.sh`, rouge sans le correctif.

Revue par débat (AI Debate 0032, grille v2) : `human_required` après cinq tours. Objection retenue : retirer les exclusions de l'ajout fait passer preuves et worklogs par les filtres git (`clean` obligatoire en échec ⇒ nouvelle cause de `git-add-en-echec`). Correctif refait : exclusions conservées à l'ajout, premier caractère du dossier en classe (`[.]docs/…`), forme qui ne déclenche pas le refus « paths are ignored » (constaté sur git 2.54 : refus seulement quand tout `<docs_root>/` est ignoré, jamais pour un ignore partiel). Tests ajoutés : fichiers suivis sous le dossier ignoré (fiche comptée, preuve et worklog exclus), filtre obligatoire en échec sur fichiers exclus (empreinte et `--list` rendues) et sur le code (erreur, jamais vide). Les trois versions sont discriminées : l'originale échoue en hors VCS, le premier correctif sur le filtre.

Seconde discussion (AI Debate 0033) : `human_required` après cinq tours, deux constats retenus. (1) La forme en classe appliquée à un `docs_root` non canonique perdait les exclusions (`./.docs`) ou faisait échouer git (`.//.docs`, code 128) : elle n'est plus appliquée qu'à un chemin canonique, toute autre écriture garde le motif du diff octet pour octet. (2) L'empreinte redevenue calculable réactivait `--reuse` hors VCS, alors que les fiches sont hors empreinte : `check-baseline-regression.sh` ne construit plus de clé quand le dossier des fiches est ignoré (`git check-ignore`, sondé sur `.docs/features/`, `./.docs/features/`, `.docs//features/` et dossier absent). Tests ajoutés (variantes de `docs_root`, `docs` ordinaire et hors VCS, cache hors VCS avec le contre-exemple de Codex) ; ils échouent avec la version relue en 0033. Fiches mises à jour : invariants et historique ici, `--reuse` dans `workflow/aic-dev-skill`.

Troisième discussion (AI Debate 0034) : arrêt au tour 2, deux constats retenus. (1) Cas mixte : une fiche suivie (ajout forcé) sous le dossier ignoré fait répondre `git check-ignore` « non ignoré » ; la garde du cache passe en `--no-index` (règle d'ignore seule), test ajouté (nouvel enfant ignoré, pas de `reused=`), rouge sans `--no-index`. (2) Le correctif du contrôle de dérive (mémoire `.ai/.baseline-results` signalée en trop) relève du scope `core` : retiré de ce delta, livré à part sous `core/dogfood-runtime-sync`. En attendant, toute exécution de la suite dans ce dépôt doit se faire sans `.ai/.baseline-results` présent (sinon `test-dogfood-drift-extra.sh` échoue, défaut antérieur à ce delta).

Quatrième discussion (AI Debate 0035) : `human_required` au tour 6 sur une seule réserve, R1 : une racine `docs_root` absolue Windows (`C:/repo/.docs`) passait la garde « canonique » et prenait la forme en classe (`[C]:/…`), sans preuve d'équivalence. Les deux agents s'accordent sur une v5 : `*:*` rejoint les formes qui gardent le motif littéral ; test de branche avec un dossier réellement nommé `C:` et ignoré (erreur explicite, comme la base ; rouge avec la v4) ; test R2 (preuve et worklog suivis sous dossier ignoré, filtre obligatoire en échec : empreinte et `--list` rendues) ; réserve de la fiche et du changelog étendue aux racines contenant `:`. Base de travail remise sur `origin/main` après la PR qhuy/ai_context#8 (contrôle de dérive, scope `core`), ce qui retire le contournement « supprimer `.ai/.baseline-results` avant la suite ».

## 2026-10-04 — aic-dev : PR ouverte (empreinte hors VCS et cache de non-régression)

Niveau de revue `risky` (raisons : `gate` sur `delta-fingerprint.sh` et `check-baseline-regression.sh` et leurs miroirs, `contract` sur cette fiche). Cinq débats AI Debate : 0032 à 0035 arrêtés en `human_required` (constats corrigés, chacun couvert par un test rouge sur la version précédente), **0036 en `consensus_auto`**, grille v2, critères A tous `ok`, verdict `go avec réserves`. Preuve : `review/2026-10-04-885354f2.md`, discussion complète à côté. Validation : suite unitaire 80/80 deux fois (avant et après la non-régression, mémoire locale présente), shellcheck `-S error`, contrôle de dérive, non-régression `ok`.

À vérifier avant merge :

- [x] Les racines non canoniques ou contenant `:`, lorsqu'elles sont ignorées, conservent l'erreur explicite documentée. (réserve acceptée : comportement de la base, documenté en fiche et changelog)
- [x] L'ignore partiel des fiches reste une limite préexistante du cache. (réserve acceptée : antérieure au delta)
- [x] Le test `C:` ne valide pas Windows réel et n'asserte pas son code retour. (réserve acceptée : CI Windows indisponible, facturation GitHub)
- [ ] La documentation de `--reuse` omet encore l'exception des fiches ignorées dans l'aide du script, son miroir, `dev.md` et `aic-ship`. (suite à traiter dans un lot du scope `workflow` ; comportement fail-safe, la suite est rejouée)

## 2026-10-04 — révision aic-dev : préconditions et non-régression (feature voisine)
- `workflow/aic-dev-skill` : `check-baseline-regression.sh` (et miroir template) : toute ligne `BASELINE: skipped` porte `code=present|absent|unknown` (`repo_code_presence`) ; contrat de la fiche mis à jour ; tests ajoutés à `test-check-baseline-regression.sh` (9 cas, rouges avant).

## 2026-10-05 — couverture incidente (`quality/gate-rapide`)

`tests/unit/test-check-baseline-regression.sh` : le cas SIGINT était vide (bash lance une commande asynchrone avec SIGINT ignoré : le script finissait seul après `sleep 60`). Le script est lancé par `perl` qui rétablit la disposition par défaut (même PID), et une assertion exige l'arrêt sur le signal (143 / 130). Le test passe de 69 s à 9 s ; `check-baseline-regression.sh` et le contrat `BASELINE:` sont inchangés. Le journal de branche montre désormais les tests exécutés (`full_test_cmd` du dépôt : `tests/run-unit-tests.sh`).

## 2026-10-05 — aic-dev : ronde de correction dans la même discussion (feature voisine)
- `workflow/aic-dev-skill` : `check-baseline-regression.sh` : l'aide nomme l'exception « fiches ignorées » de `--reuse` (dossier des fiches ignoré par git ⇒ ni mémorisation ni réutilisation, jamais de `reused=`) et s'affiche jusqu'à la fin de l'en-tête (coupée à la ligne 50 auparavant). Comportement du script inchangé ; `check-review-evidence.sh` inchangé (la discussion exportée après `add-context` n'a pas de `delta:` d'en-tête, elle reste ignorée).

## 2026-10-17 — Réouverture : phase A des états de fin de tâche

- Contexte : le pilote d'octobre montre des contrôles de livraison lancés hors livraison (deux échecs après une réponse correcte) ; la consigne « Avant DONE » ne distinguait ni lecture, ni modification, ni livraison. Mandat validé par le mainteneur, deux relectures adverses Codex intégrées : un avertissement ne vaut pas protection, donc les modifications gardent la validation complète.
- Reprise par Claude du lot A0 depuis la sauvegarde locale `sauvegarde/codex-fiabilite-2026-10-17`, sur une branche neuve depuis main ; les changements des autres lots (séparateur `--` de la recherche, intégrité de la revue dans `dev.md`) sont exclus.
- Écart assumé par rapport à Codex : « Lecture terminée » se définit par l'absence d'écriture (édition ou commande, tests et scripts compris), pas par une comparaison du contenu au début et à la fin ; le doute renvoie à la validation complète. Rappel et consignes d'entrée raccourcis : le rappel est injecté à chaque message.
- Seconde revue (e82624a4, bloquée) traitée : phase A inscrite dans les sections de contrat de la fiche et dans `workflow/git-hooks` ; « Lecture terminée » redéfinie par l'absence de modification durable du dépôt (caches et temporaires des commandes de lecture exclus), sinon une lecture qui reconstruit un cache serait classée modification ; espaces terminaux des champs vides des preuves retirés. Constat « preuve du delta courant absente » écarté : la passe suivante la produit.

## 2026-10-17 — Lot Q0 : preuves de non-régression fiables

- Repris de la sauvegarde Codex après relecture : cache de non-régression étendu aux preuves et journaux, désactivé si des fichiers ignorés sous les fiches échappent à l'empreinte ; niveau de revue étendu aux fichiers qui pilotent un GO (gates d'arrêt, configuration, workflows GitHub, consignes d'entrée) ; six suites de tests rendues sûres si `mktemp` échoue (contrôlées par le test dédié).
- Écarté vers le lot cœur : les cas TFVC Windows de `test-vcs-provider.sh`, qui exigent la correction de `_vcs.sh` (insensibilité à la casse).
- Constat mineur de la revue cb56677f traité : six suites sont contrôlées par `test-temp-fixtures-fail-closed.sh`, pas neuf. Reste ouvert (mineur) : l'aide de `review-level.sh` s'arrête à la ligne 52 et omet la fin du contrat de configuration.

## 2026-11-23 — Lot 1 de quality/allegement-regles-fin-de-tache : réutilisation et non-relance

- La gate (`quality-gate.md`, Phase 3 bis) et `feature-done.md` lancent `check-baseline-regression.sh --reuse` ; la gate écrit les limites de `--reuse` (clé sans environnement ni versions d'outils, `inconclusive` et `skipped` jamais mémorisés, exception « fiches ignorées »). Le script n'est pas modifié.
- `inconclusive reason=base-non-creee` : dit une fois avec `branch_log=`, pas de relance tant que ni le delta ni l'environnement n'ont changé ; reste ❌ / NO-GO / STOP. Même exception dans `QUALITY_GATE.md`, `aic-ship` (étape 5) et `dev.md` (étape 4.2). `skipped reason=base-introuvable` nommé à part dans la gate.
- `tests/unit/test-task-completion-states.sh` étendu pour verrouiller ces consignes sur les surfaces et leurs gabarits. Détail et décisions : [quality/allegement-regles-fin-de-tache](allegement-regles-fin-de-tache.md).

## 2026-11-23 — Lot 2 de quality/allegement-regles-fin-de-tache : définition unique des états

- `tests/unit/test-task-completion-states.sh` vérifie désormais que la définition complète des trois états n'existe que dans `quality-gate.md` (et son gabarit), qu'elle porte « seul état », « accord humain » et « docs impactées », et que `index.md`, `QUALITY_GATE.md` et `evidence-discipline.md` y renvoient. Les ancrages des surfaces toujours chargées restent vérifiés. Détail : [quality/allegement-regles-fin-de-tache](allegement-regles-fin-de-tache.md).

## 2026-11-23 — gate proportionnée (`quality/allegement-regles-fin-de-tache`, lot 4, surface traversée)

- Décision du 2026-10-17 (validation complète après toute modification, même sans commit) **marquée remplacée**, non effacée, dans les Décisions et l'Historique ; `resume_hint` mis à jour. `tests/unit/test-task-completion-states.sh` verrouille la nouvelle règle : « sans suite complète » et « suite complète comprise » sur les treize surfaces, séparation par état sur les surfaces d'une ligne, liste des cinq protections et leurs contrôles dans la gate, point 6 réservé et point 3 conservé dans `QUALITY_GATE.md`. Vu rouge sur l'ancienne ligne d'`AGENTS.md` et sur une protection retirée. Expérience accordée par Huy le 2026-11-23 (« lance le lot 4 après la fusion ») : « Modification vérifiée » ne lance plus la suite complète, « Prêt à livrer » la garde. Détail, retour en arrière et protocole de mesure dans la fiche porteuse.

## 2026-11-24 — liste de la gate proportionnée réduite (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Décision de Huy du 2026-11-24 après la mesure du lot 4 (« go, on garde et on réduit la liste ») : en « Modification vérifiée », la gate ne demande plus à l'agent que les tests du périmètre touché et la décision d'impact doc ; les autres protections sont nommées avec ce qui les garantit, et `aic-ship` lance désormais `check-dogfood-drift.sh` et `check-text-hygiene.sh` dans le dépôt source. `tests/unit/test-task-completion-states.sh` adapté : deux actions de l'agent, protections retirées absentes de sa liste et nommées avec leurs garants, preuve de revue réservée à « Prêt à livrer ». Contrôles négatifs rouges. Historique de la fiche complété. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — gate : garant `aic-ship` reformulé (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

La gate (et son gabarit) dit désormais que `aic-ship` applique les mêmes Phases 1 à 3 qu'elle ; CHANGELOG du lot 4b mis à jour en conséquence. Aucun script modifié. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — verdict « non abouti » (`workflow/aic-dev-chantier-autonome`, lot 5, passage de relais)

HANDOFF depuis la fiche porteuse (décision 4 de celle-ci) : `check-review-evidence.sh` et son gabarit admettent
le verdict `non abouti` (en-tête et lignes `VERDICT:` du corps). Accepté seulement si l'option de chantier
autonome est allumée (`AI_CONTEXT_DEV_UNATTENDED=1`, lue par `_dev_unattended_label`, désormais dans `_lib.sh`)
et pour une PR en brouillon (`AIC_PR_DRAFT=1`) ; sinon `REVIEW_EVIDENCE: not-converged file=… reason=
option-eteinte|pr-non-brouillon`, code 1. Niveau, source et verdicts du corps restent contrôlés. Contrat de cette
fiche mis à jour ; tests : `tests/unit/test-check-review-evidence.sh` (cas « non abouti »).

## 2026-11-24 — test des états de fin de tâche : option de chantier autonome (surface traversée)

`tests/unit/test-task-completion-states.sh` gagne des contrôles option active (I-11 de l'inventaire de
`workflow/aic-dev-chantier-autonome`, lot 6) : l'accord humain avant commit ou PR est donné au lancement du
chantier, pour ses branches et PR seulement, jamais pour une fusion ni la clôture d'une fiche. Contrôles
existants inchangés ; cette fiche n'évolue pas.

## 2026-12-09 — verdict du corps en gras suivi d'une phrase

Symptôme : `check-review-evidence.sh workflow/knowledge-reference-repo-routing --staged --require-delta` rendait
`invalid reason=verdict-illisible` sur deux preuves dont le corps porte « **Verdict : go avec réserves.** phrase… ».
Cause : `body_verdicts` lisait « go avec réserves.** phrase… » sans couper ni au point ni au gras fermant.
Correction (`.ai/scripts/check-review-evidence.sh` et son modèle, identiques) : le marqueur d'emphase collé
devant `VERDICT` (`**`, `__`, `*`, `_`), s'il n'est pas déjà fermé avant le jeton, termine la déclaration à sa
fermeture, seulement si cette fermeture est collée au jeton (`go**`, pas `go **`). Restent refusés : deux jetons
dans le gras, gras non fermé, fermeture précédée d'une espace, italique ouvert dans la ligne, puce suivie
d'italique, phrase sans emphase.
Tests : 29 cas ajoutés à `tests/unit/test-check-review-evidence.sh` ; avec l'ancien script, 4 de ces cas et
1 vérification de raison échouent.
Revue adverse non croisée (Claude Opus, Codex sans crédits) sur l'empreinte e3ba51f4 : go avec réserves. Constat
mineur corrigé dans cette ronde : la première version coupait aussi à un marqueur précédé d'une espace, ce qui
acceptait `**Verdict : go ** blocked` et `*VERDICT: go *mais* blocked` ; deux cas ajoutés. Deux notes corrigées :
libellé d'un cas et décompte ci-dessus. Piège relevé : le test crée des dépôts temporaires et hérite de
`GIT_INDEX_FILE` ; le lancer avec `env -u GIT_INDEX_FILE` quand un index isolé est exporté.
Revue de vérification (empreinte 2c93d3a4, preuve `review-evidence-gate/review/2026-12-09-2c93d3a4.md`) : go
avec réserves, trois constats levés, un nouveau de la même famille (« révélé par la correction ») : un marqueur
collé au mot suivant (`**Verdict : go**blocked`) passait encore pour une fermeture. Seconde ronde accordée par Huy
le même jour (« go, option 1 ») au-delà de la ronde unique : la fermeture doit aussi être suivie de la fin de
ligne, d'une espace ou d'une ponctuation autre que `*` et `_`. Trois cas ajoutés (collé au mot suivant,
soulignement au milieu d'un mot, marqueurs dépareillés), qui échouent avec la version de la première ronde.
Troisième revue (empreinte 0271da7a, preuve `review-evidence-gate/review/2026-12-09-0271da7a.md`) : go avec
réserves, constat précédent levé, un nouveau de la même famille : toute ponctuation après la fermeture était
admise (`**Verdict : go**-ish` lu « go »), avec une classe dépendante de la langue du poste. Décision de Huy le
même jour (« analyse, et vois pour corriger en 1 passe ») : clore la famille d'un coup. La règle devient une
liste fermée de ce qui vaut fermeture : marqueur collé au jeton, partie lue sans `*` ni `_`, puis fin de ligne,
espace, ou signes `. , ; : ! ? )` suivis d'une espace ou de la fin de ligne ; caractères listés un à un. Sept cas
ajoutés. Vérification par balayage hors dépôt : 18 837 lignes générées (9 ouvertures × 13 jetons × 7 fermetures
× 23 suites), ancien et nouveau lecteur comparés ; aucune ligne acceptée par l'ancien ne change, résultat
identique sous `LC_ALL=C` et `en_US.UTF-8`, et les 300 lignes nouvellement acceptées ont toutes la même marque
ouvrante et fermante suivie d'une fin admise. Le balayage a révélé un cas que les revues n'avaient pas vu
(`*Verdict : blocked_* x`), fermé par l'interdiction de `*` et `_` dans la partie lue.
Quatrième revue (empreinte cbc543c8, preuve `review-evidence-gate/review/2026-12-09-cbc543c8.md`) : go avec
réserves, constats précédents levés, un constat majeur non bloquant : une espace seule après la fermeture
suffisait (`**Verdict : go** avec réserves` lu « go »). Règle « corriger un défaut » appliquée : arrêt des
exceptions successives et reprise depuis le problème de départ. Règle finale, qui remplace les listes des rondes
précédentes : l'emphase seule ne termine jamais un verdict, c'est le point qui le fait ; la fermeture ne compte
que si un point la précède ou la suit immédiatement, ou en fin de ligne ; toute autre forme reste au découpage
d'origine (`**Verdict : go** — raison` vaut toujours `go`). Six cas modifiés ou ajoutés (29 au total ; avec
l'ancien script, 4 de ces cas et 1 vérification de raison échouent, recompté par exécution). Balayage hors
dépôt refait : 28 314 lignes (9 ouvertures × 16 jetons × 7 fermetures × 29 suites, dédoublonnées), comparées à
une règle de référence écrite à part en Python : aucune ligne acceptée par l'ancien lecteur ne change, aucune
ligne acceptée ou refusée à tort, 110 lignes nouvellement acceptées, toutes conformes. Écart préexistant relevé,
hors de ce lot : 9 lignes « go … x » (espace puis points de suspension) sont lues `go` sous `LC_ALL=C` et
illisibles en UTF-8, à l'identique avec l'ancien lecteur (séparateur `[-–]` du découpage d'origine).

## 2026-12-15 — signaux d'une suite verte recopiés (porteur `quality/gate-rapide`)

- `check-baseline-regression.sh` (et son gabarit) : sur `BASELINE: ok reason=suite-verte` réellement jouée, les lignes `SLOW …` et `DOCKER_LEFTOVERS: …` du journal de la suite sont recopiées après `branch_log=`. Première ligne, code de retour et mémoire `--reuse` inchangés ; un résultat réutilisé ne les rejoue pas. Test : `tests/unit/test-check-baseline-regression.sh` (bloc « signaux »).

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-check-baseline-regression.sh`, `tests/unit/test-check-review-evidence.sh`, `tests/unit/test-delta-fingerprint.sh`, `tests/unit/test-review-evidence-ci.sh`, `tests/unit/test-task-completion-states.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-20 — surface traversée : contrôles structurels en une commande

- Porteur `core/aic-surface-canonical` : `aic.sh ship` imprime le tableau des contrôles structurels ; ses lignes « revue du delta » et « non-régression » et son code 0 sont inchangés. `quality-gate.md` précise que ces deux lignes ne remplacent pas les Phases 3 et 3 bis.

## 2026-12-20 — invariant du code de retour de `aic.sh ship`

- Porteur `core/aic-surface-canonical` : la commande rend 1 si un contrôle structurel bloquant échoue. Les états de la preuve de revue et de la non-régression ne changent toujours pas ce code ; la Phase 3 bis garde leur refus.

## 2026-12-20 — contre-avis sur une décision, lot 1 livré par `core`

- HANDOFF vers `core/aic-review-adverse-ai` (cadrage `2026-12-20-contre-avis-decisions-structurantes`) :
  `adverse-review.sh --decision=<fichier>#D1` dépose un avis lié à l'empreinte de la proposition.
- Ce fichier n'est pas une preuve de revue du delta : son en-tête n'a pas de `delta:`. `check-review-evidence.sh` est
  inchangé.
- Reste pour le lot 2, ici : vérifier en signalant, avec les fonctions `decision_*` de `_lib.sh` ; déplacer
  `header_field` dans `_lib.sh` à ce moment.

## 2026-12-20 — barrière au commit, lot 1, partie commit

- Livré : `check-delivery-barrier.sh` (`check`, `post-commit`, `report`), son miroir, son appel en fin de
  `check-commit-features.sh` et dans `post-commit`, le test `test-check-delivery-barrier.sh`. Réglage laissé à « signale ».
- Rouge avant le code : 61 vérifications du test échouaient sans le script ; toutes vertes après.
- Limites : une preuve est lue sur le disque, comme par `commit-msg` ; un `post-commit` antérieur à ce lot, dans une copie
  qui pointe vers d'autres hooks, ne trace pas les commits non contrôlés ; `--no-verify` reste possible, il est seulement visible.
- Nettoyage : blocage de `quality/doc-freshness` levé (fichier modifiable, copies identiques) ; condition de départ de
  `core/starter-local-accounts` sortie du champ des blocages.
- HANDOFF — from_scope: quality ; to_scope: workflow (`git-hooks`), core (`features-out-of-vcs`, `dogfood-runtime-sync`,
  `starter-local-accounts`) ; status: accepté (demande du lot) ; files_touched: `post-commit`, README des hooks, fiches ;
  risks: aucun refus activé.
- Reste pour la partie suivante : plage (`--base/--head`, base d'une branche nouvelle), `pre-push` réduit à un appel de
  script, suite lue sans lancement avec une clé par arbre, `aic.sh ship`, lignes `etape=envoi` du journal et leur seuil de 20.
- Relecture croisée, ronde 1 (`2026-12-20-e6951c25.md`, `blocked`) : une panne de lecture des fiches passait pour « aucun
  blocage », donc pour un passage sous « refuse ». Corrigé pour toute la famille (recherche Git dans l'index et dans HEAD,
  lecture des chemins couverts, fiche illisible dans HEAD). `report --detail` nomme les commits non contrôlés, et un
  réglage inconnu se dit aussi après un commit non contrôlé. Chaque cas a son test, rouge avant la correction.
- Relecture croisée, ronde 2 (`2026-12-20-f60b4da5.md`, `go avec réserves`), dernière ronde du lot. Réserves gardées pour
  la partie suivante : (1) en mode « fiches hors VCS », l'état d'avant est lu sur le même disque que l'état d'après, donc
  un blocage inscrit par le commit le signale ; à corriger avant tout « refuse » dans ce mode ; (2) un reçu laissé par un
  commit abandonné après le contrôle couvre un nouvel essai `--no-verify` du même contenu et du même parent ; (3) la
  section rollback de `core/features-out-of-vcs` dit encore que `post-commit` sort aussitôt sans ce mode.

## 2026-12-20 — barrière au commit, lot 1, partie envoi

- Livré : plage (`check --base/--head`, `check --envoi`, `pre-push`), appel par `.githooks/pre-push` et `aic.sh ship`, verdict
  de suite par arbre (`check-baseline-regression.sh --lookup`), lignes `etape=envoi`, relevé des envois et des trois moments de
  D2, `--evidence-root` de `check-review-evidence.sh`. Test `test-delivery-barrier-push.sh`. Réglage laissé à « signale ».
- Réserves de `2026-12-20-f60b4da5.md` levées, les deux premières rouges avant le code : (1) blocages du dernier commit
  enregistrés par `docs-baseline.sh --write` en mode « fiches hors VCS » ; (2) reçu lié à la commande Git qui l'a écrit ;
  (3) retour arrière de `core/features-out-of-vcs` corrigé.
- Rouge avant le code : le nouveau test, joué sur l'ancien code sans s'arrêter, donne 86 vérifications en échec.
- Limites : une copie dont les hooks désignent un dossier sans ce `pre-push` n'a pas la barrière à l'envoi ; `git push
  --no-verify` ne laisse aucune trace ; ce que le serveur possède est lu dans les références suivies, donc au dernier
  `git fetch` ; un envoi rejeté ensuite par le serveur est compté.
- Relecture croisée, ronde 1 (`2026-12-20-e8bcef93.md`, `go avec réserves`) : sans `ps`, le reçu d'un commit abandonné était
  encore accepté. Corrigé par l'horodatage du fichier de message ; cas de test rouge avant la correction. Git pour Windows :
  Hypothèse, non essayé sur un vrai poste.
- HANDOFF — from_scope: quality ; to_scope: workflow (`git-hooks`), core (`features-out-of-vcs`, `aic-surface-canonical`,
  `dogfood-runtime-sync`) ; status: accepté (demande du lot) ; files_touched: `pre-push`, README des hooks, `docs-baseline.sh`,
  `aic.sh`, fiches ; risks: aucun refus activé.
- Relecture croisée, ronde 2 (`2026-12-20-db1a06b6.md`, `go avec réserves`), dernière ronde du lot : les réserves précédentes
  sont levées. Deux réserves nouvelles, sans effet en mode « signale », à corriger avant tout « refuse » : (1) dans le relevé,
  un envoi refusé plusieurs fois, ou refusé puis accepté, compte chaque refus à part au lieu de son dernier état ;
  (2) `pre-push` lit le réglage par `_lib.sh` : si ce fichier est lui-même cassé, une panne laisse passer l'envoi.

## 2026-12-20 — lecteur de configuration : une lecture qui échoue ne passe plus pour « pas de réglage »

- Décision. Question du pilote : « Je corrige d'abord le lecteur de configuration, dans un lot à part ? », avec la
  conséquence annoncée : « Un lot à part corrige le lecteur : il dit quand il n'a pas pu lire. Si la barrière est en panne
  et que son réglage est illisible, l'envoi est refusé, même pour un projet réglé sur « signale », avec un message qui dit
  comment passer. » et l'avertissement : « Ce lot traverse trois périmètres : le lecteur commun, la barrière et le hook
  d'envoi. La règle du dépôt exige ton accord pour cela ; ton oui le vaudra. » Réponse du mainteneur, ses mots : « Oui, le
  lecteur d'abord ». La traversée de périmètres (`core` pour `_lib.sh`, `quality` pour la barrière et son appel au commit,
  `workflow` pour `.githooks/pre-push`) est confirmée par un humain pour ce lot.
- Choix du pilote, réversible : la même règle vaut au commit, par cohérence avec l'envoi.
- Cause prouvée : `project_config_scalar` finissait par `printf '%s\n' "$value"` sans regarder ses lecteurs ;
  `_config_file_has_key` rendait 1 pour « clé absente » comme pour un fichier illisible. Reproduction avant le code, réglage
  `refuse` : fichier en mode 000, `awk` en panne, dossier à la place du fichier, tous `rc=0 value=<>` ; un fichier illisible
  retombait même sur `.ai/config.yml`. Constat P1 de la preuve TFVC `2026-12-20-b92eccc2.md` et réserve (2) de la ronde 2
  de l'envoi.
- Livré : `_config_file_has_key` (code 2), `project_config_has`, `project_config_scalar`, `project_config_list` (code 2,
  rien sur la sortie standard, ligne d'erreur qui nomme le fichier) ; `read_mode` de la barrière (panne, code 1) ;
  `check-commit-features.sh` et `.githooks/pre-push` refusent quand la barrière est en panne et que le réglage ne se lit
  pas. Miroirs `template/`, `CHANGELOG.md`, `MIGRATION.md`, README des hooks.
- Rouge avant le code : `test-read-yaml-scalar.sh` (7 vérifications en échec), `test-check-delivery-barrier.sh` (« réglage
  illisible : code de panne attendu, reçu 0 »), `test-delivery-barrier-push.sh` (« envoi accepté : git push origin
  panne-cassée »). L'échec est provoqué par un dossier à la place du fichier et par un `awk` en panne, valables sous root.
- Attente existante changée, une seule : `test-pre-push-base-branch.sh` installait le hook sans `.ai/scripts/`, et chaque
  envoi passait par « barrière absente, lecteur absent ». La fixture reçoit `_lib.sh`, comme tout projet installé ; ses
  attentes ne changent pas. Un cas final vérifie le refus sans `_lib.sh`, rouge sur l'ancien hook (« lecteur absent :
  accepté »).
- Appelants : 49 appels réels (pilote : 40 par recherche brute) ; 11 s'arrêtent, refusent ou propagent ; 0 toléré exprès ;
  38 masqués par la forme de l'appel. Masqués du côté permissif d'une protection, non modifiés (hors des trois
  périmètres), à suivre à part : `check-commit-features.sh:126` (`delivery.required_commit_trailers`), `review-level.sh`
  lignes 103 à 117 (`review.*`), `knowledge.sh:1403` et `1407` (`links_strict`, `copies_strict`), `_lib.sh`
  `freshness_shared_exact_policy` (`freshness.shared_exact_policy`).
- Lot TFVC (en pause) : son hook doit lire le réglage par `project_config_scalar` dans une affectation seule, traiter un
  code non nul comme un refus (`deny`), et ne jamais le lire autrement.
- HANDOFF — from_scope: quality ; to_scope: core (`_lib.sh`, lecteur sans fiche de contrat, dette décrite dans Contrats),
  workflow (`git-hooks`, `.githooks/pre-push` et son README) ; status: accepté (traversée confirmée par le mainteneur) ;
  files_touched: `_lib.sh`, `check-delivery-barrier.sh`, `check-commit-features.sh`, `.githooks/pre-push`, leurs miroirs,
  tests ; risks: un commit ou un envoi peut être refusé quand le réglage ne se lit pas.

## 2026-12-20 — barrière avant un archivage TFVC (lot 3, partie TFVC)

- Livré : `check-delivery-barrier.sh` juge les changements en attente sous TFVC (`check --staged`, nouvelle commande
  `pre-checkin`) au lieu de rendre `skipped` ; un seul `tf status` partagé par les contrôles (`AI_CONTEXT_TFVC_STATUS_FILE`
  dans `_vcs.sh`) ; suite dite « non mesurée » ; journal `.ai/.barriere.journal`, relevé `BARRIERE_ARCHIVAGES` par
  empreinte. Hook `tfvc-checkin-guard.sh` (PreToolUse `Bash|PowerShell`, délai 120 s, limite interne 90 s), rendu avec
  `.ai/.tfignore` pour `vcs_provider` `tfvc` ou `auto`. `aic.sh ship` passe `--staged` sous TFVC. Réglage laissé à « signale ».
- Ancienneté d'un blocage : l'état du serveur n'est pas lu. Fiche bloquée hors des changements : blocage antérieur,
  refusé sous « refuse » ; fiche dans les changements : nature `non-date`, signalée, jamais refusée.
- Rien de vu sous le dossier du projet au moment d'un archivage (rien en attente, autre dossier, chemin écrit autrement
  par `tf status`) : traité comme une panne, signalé et refusé sous « refuse », à la demande du pilote. Refus à tort
  possible : archivage d'un autre workspace depuis cette session, projet ouvert par un lien symbolique ; le message
  dit quoi faire.
- Canal du signal, prouvé par un essai réel (Claude Code 2.1.332, faux `tf`) et par la documentation des hooks :
  `systemMessage` montré à l'utilisateur, `additionalContext` lu par l'agent avec le résultat, donc après l'archivage ;
  sous « refuse », raison du `deny` lue par l'agent, archivage non fait.
- Réserves de `2026-12-20-db1a06b6.md`, rouges avant le code : (1) levée : un envoi, et de même un commit, retenté
  compte une fois selon son dernier état ; (2) non levée : la barrière rendait `skipped` et un succès quand `_lib.sh`
  était cassé, elle s'arrête maintenant en erreur et la panne est dite ; mais `pre-push` et le hook TFVC ne lisent
  toujours pas le réglage dans ce cas (voir la décision du même jour, plus bas).
- Rouge avant le code : test TFVC sur l'ancien code, 115 lignes en échec ; test d'envoi, 12. Le test hors Git de
  `test-check-delivery-barrier.sh` passe de `tfvc` à `none`, attentes inchangées : sous TFVC, la barrière juge désormais.
- Durées mesurées : commande ordinaire 3,0 ms, comme un bash vide ; commande proche (`tf status && git commit -m ci`)
  7,6 ms ; archivage environ 1,1 s avec un faux `tf` instantané, plus la durée d'un vrai `tf status`.
- Limites : Codex, Visual Studio et un terminal (couverts seulement si l'on lance `aic.sh ship` ; le contrôle de fin de tour ne lance pas la barrière) ;
  script, alias, variable ou heredoc donné à un interpréteur ; archivage partiel jugé sur l'ensemble ; suite non mesurée ;
  le relevé ne voit ni la réussite d'un archivage, ni ceux faits hors de Claude ; hook supprimé du projet : Claude laisse
  passer. Aucun vrai serveur ni poste Windows essayé.
- HANDOFF — from_scope: quality ; to_scope: core (`vcs-provider-abstraction`, `aic-surface-canonical`,
  `dogfood-runtime-sync`, `template-engine`, `starter-engine`) ; status: accepté (demande du lot) ;
  files_touched: `_vcs.sh`, `aic.sh`, `copier.yml`, `.claude/settings.json` du gabarit, README ;
  risks: aucun refus activé par défaut.
- Correction trouvée en route, dans `core/vcs-provider-abstraction` : sous Git Bash et Cygwin, la racine `/c/Work/Repo`
  ne relativisait pas les chemins `C:\Work\Repo\…` de `tf status`, donc aucun changement en attente n'était vu (fraîcheur
  ouverte sous Windows). Cas ajoutés à `test-vcs-provider.sh`, rouges avant la correction (8 échecs).
- Relecture croisée, ronde 1 (`2026-12-20-34f7c8ef.md`, `blocked`), quatre constats corrigés : (1) contrat et validation de
  la fiche mis au niveau du comportement TFVC ; (2) détection automatique sans `tf` dans le `PATH` : `pre-checkin` sortait
  en silence, donc un `tf` lancé par son chemin passait sous « refuse » ; c'est maintenant une panne (code 3), signalée,
  refusée sous « refuse » ; (3) la lecture du réglage recopiée dans `pre-push` et le hook TFVC est remplacée par un seul
  lecteur sans `_lib.sh`, `delivery-barrier-setting.sh`, qui reprend le programme de `_read_yaml_scalar` et la précédence
  de `project_config_scalar` ; le test compare les deux sur dix valeurs et trois emplacements ; lecteur en panne : « refuse »
  (réutilisation, `.ai/rules/utility-reuse.md` : `project_config_scalar` exige `_lib.sh`, qu'il s'agit justement de ne pas
  charger) ; (4) le README ne prétend plus que le contrôle de fin de tour couvre Codex. Cas (2) et lecteur en panne rouges
  sur le code d'avant la correction (5 échecs), verts après.
- Relecture croisée, ronde 2 (`2026-12-20-d5a2e61f.md`, `blocked`) : (1) le lecteur `delivery-barrier-setting.sh` rendait
  toujours le code 0, même si `awk` échouait ; (2) fiche de contrat exigée pour ce lecteur partagé ; (3) espaces finaux
  dans la preuve de la ronde 1, venus du texte du relecteur : preuve laissée telle quelle, défaut de l'outil suivi par le
  pilote. Troisième ronde accordée par le pilote, en simplifiant : le lecteur est supprimé. Seulement quand la barrière
  est en panne, `pre-push` et `tfvc-checkin-guard.sh` lisent le réglage par `project_config_scalar` si `_lib.sh` se
  charge ; sinon, sans rien analyser, un fichier de configuration qui déclare `barrier: refuse` (recherche de motif), ou
  illisible, vaut refus ; fichier absent : pas une erreur. Limite assumée : dans ce seul cas de double panne, la priorité
  de `.ai/project/config.yml` sur `.ai/config.yml` n'est pas respectée ; le doute profite au refus. Cas rouges sur le code
  de la ronde 2 (7 échecs : panne de bibliothèque tue, configuration illisible acceptée, envoi accepté), verts après.
- Décision du mainteneur, 2026-12-20. Question du pilote : « Je sors du lot TFVC le défaut qui bloque ses relectures ? »
  Réponse : « Oui, sors-le ». La lecture de secours du réglage (fonction `barrier_setting` recopiée dans `pre-push` et
  dans `tfvc-checkin-guard.sh`, cas de test associés, phrases du README des hooks, du CHANGELOG et de la trace
  `workflow/git-hooks`) est retirée du lot ; `pre-push` et son miroir reviennent à leur état d'avant le lot ; le hook
  TFVC lit le réglage comme `pre-push`, par `_lib.sh` puis `project_config_scalar`. Gardé : la barrière s'arrête en
  erreur quand `_lib.sh` ne se charge pas ou est incomplet, vérifié par `test-delivery-barrier-push.sh` (rouge sans ce
  changement : « _lib.sh cassée : panne tue »). La réserve 1 reste levée ; la réserve 2 ne l'est pas.
- Limite connue : sous `delivery.barrier: refuse`, si `_lib.sh` est cassé, `pre-push` comme le hook TFVC ne lisent pas
  le réglage et laissent passer l'envoi ou l'archivage. Suivie à part par le pilote du chantier : lecteur commun de
  configuration, avant tout réglage refuse.
- Relecture croisée unique de la reprise (`2026-12-20-b92eccc2.md`, `blocked`) : P1 est la réserve 2, hors du lot ; deux
  constats propres au lot corrigés à la demande du pilote, cas rouges avant le code (13 échecs), verts après.
  (N1) Une panne de l'analyse de la commande valait « pas d'archivage » : le hook sortait en silence, même sous
  « refuse ». L'analyse passe maintenant par un tube au lieu d'un fichier temporaire, et rend « archivage », « rien »
  ou une panne ; une panne, comme un dossier du projet introuvable, rejoint le chemin de panne de la barrière
  (signalée, refusée sous « refuse »). Essais : `awk` de l'analyse en échec, dossier temporaire fermé.
  (N2) `sudo -u build`, `env -u X`, `timeout -s TERM 60` cachaient `tf checkin`. Règle : après un mot de préfixe,
  tout mot jusqu'à `tf` ou un interpréteur est pris pour une option ; dans le doute, l'archivage est reconnu
  (`timeout 60 echo tf checkin` est signalé à tort). Chaque préfixe annoncé par l'en-tête du hook a son cas de test ;
  aucun des cas négatifs existants n'a basculé.
- Preuves `34f7c8ef`, `d5a2e61f`, `e4954c6b` et `b92eccc2` : espaces et tabulations de fin de ligne retirés, retour à
  la ligne final ajouté, aucun autre caractère changé (constat P3) ; `git diff --cached --check` rend 0.
- Lot reposé sur le lecteur de configuration livré (`5d8a38ff`, décision du mainteneur : « Oui, le lecteur d'abord »).
  Le hook TFVC adopte son contrat : quand la barrière est en panne, le réglage est lu par `project_config_scalar` dans
  une affectation seule, sans masquer la sortie d'erreur, et son code est regardé. Réglage illisible (fichier de
  configuration illisible, `_lib.sh` absent ou cassé, y compris avec l'analyse de la commande en panne) : archivage
  refusé quel que soit le réglage, la raison du refus reprend la ligne `configuration illisible : …` et dit quoi réparer ;
  aucun passage n'est annoncé, faute d'en avoir un vrai depuis Claude. `pre-checkin` finit en panne (code 1) sur un
  réglage illisible, déjà vrai sur la base. Cas rouges avant le code (16 échecs), verts après. Pour le hook TFVC, la
  réserve 2 n'est plus ouverte, et la limite connue de l'en-tête est retirée.
- Conflits de la pose, deux apports gardés : en-tête de la barrière ; test d'envoi, où le cas « `_lib.sh` en panne avec
  la vraie barrière » attend désormais un refus (le réglage ne se lit pas) et vérifie toujours que la panne est dite ;
  `MIGRATION.md`, fiche, journal et journal de `core/starter-proof-and-docs`.

## 2026-12-21 — guide de migration TFVC : réserve de la relecture `2026-12-20-15891b0f.md`

- `MIGRATION.md`, entrée « Projet TFVC » : la panne de l'analyse de la commande était rangée parmi les causes d'un réglage
  illisible, donc d'un refus même sous `signale`. Corrigé d'après le hook et les cas de `test-delivery-barrier-tfvc.sh` :
  réglage illisible (fichier de configuration illisible, `_lib.sh` absent ou cassé) : refus quel que soit le réglage ;
  panne de l'analyse seule, réglage lisible : dite, l'archivage continue sous `signale`, refusé sous `refuse`. Recherche
  de la même erreur dans `CHANGELOG.md`, les README, la fiche, son journal et l'en-tête du hook : aucune autre (ils
  décrivent le cas combiné, qui est juste). Aucun script ni test modifié.

## 2026-12-21 13:52 — Traversée par le lot de la règle de fraîcheur (`quality/doc-freshness`)

- Au commit, `check-feature-freshness.sh --staged --strict` tourne avant la barrière. Depuis ce lot, un fichier de configuration illisible arrête la fraîcheur (code 1) : avec `.ai/project/config.yml` illisible, le commit est refusé par la fraîcheur, et la phrase de la barrière n'apparaît plus. Décision du pilote : `tests/unit/test-check-delivery-barrier.sh` est adapté, aucune assertion retirée sans remplaçante. Montage actuel (fichier du projet illisible) : commit refusé, sortie qui nomme `.ai/project/config.yml`. Second montage, `common_unreadable_mode` (fichier du projet lisible qui déclare `freshness.shared_exact_policy: primary`, fichier commun `.ai/config.yml` illisible) : la fraîcheur lit son réglage, la barrière non ; la phrase `réglage delivery.barrier illisible ; commit refusé` et le rappel `git commit --no-verify` y restent exigés, dans les blocs « Réglage illisible » et « Barrière absente ou cassée ». Aucun script de la barrière modifié.
- Pages qui disent ce que fait le commit quand le réglage de la barrière ne se lit pas (`git grep`, hors journaux, preuves et tests, 2026-12-21 vers 13 h 50 UTC) :

| Page | Ligne | État |
|---|---|---|
| `review-evidence-gate.md` (Décisions, « le doute refuse ») | 244-250 | toujours vraie : le commit est refusé |
| `review-evidence-gate.md` (Contrats, `delivery.barrier`) | 345-348 | toujours vraie : le commit est refusé |
| `review-evidence-gate.md` (Historique, 2026-12-20) | 437-439 | entrée datée, non réécrite |
| `check-commit-features.sh` et miroir | 345 | toujours vraie : message émis quand la fraîcheur a passé |
| `check-delivery-barrier.sh` et miroir | 170, 175 | toujours vraie (la barrière elle-même) |
| `.githooks/pre-push` et miroir | 47 | toujours vraie (envoi, la fraîcheur n'y tourne pas avant) |
| `tfvc-checkin-guard.sh` et miroir | 225, 227 | autre périmètre, toujours vraie (archivage) |
| `knowledge.sh` et miroir | 293 | autre barrière (`check-links --gate`), sans rapport |
| `MIGRATION.md` | 79 | autre périmètre, toujours vraie : « refuse » reste vrai au commit |
| `workflow/required-commit-trailers.md` (Historique) | 119 | entrée datée, non réécrite |

- Aucune page à aligner.

## 2026-12-22 — Lot 2 du registre des relectures : la barrière atteste la preuve qui décide

- Demande du pilote (décision du mainteneur du 2026-12-22, « arrêter les raccourcis ») ; HANDOFF reçu de
  `core/aic-shell-review-evidence-deposit` (format du registre, `review_registry_file`,
  `review_evidence_decisive_fingerprint`). `depends_on` ajouté.
- Cause : une preuve « blocked » retouchée sur ses deux lignes, ou inventée, passe `check-review-evidence.sh`, qui ne voit
  que le fichier. Règle attendue : preuve acceptée et `source: adverse-review` ⇒ une ligne du registre de même `delta=` et
  de même `preuve=` ; sinon signalée ; jamais un refus ; débat et session déclaratifs.
- Solution la plus simple retenue : la barrière seule. `read_evidence` connaît déjà le fichier aux trois passages (commit,
  envoi, archivage TFVC) ; `check-review-evidence.sh`, sa ligne `REVIEW_EVIDENCE:` (lue ailleurs, `verdict=` à espaces) et
  `review-evidence.yml` (machine sans registre) restent intacts, donc ni échec ni bruit en intégration continue.
- Dépendants relus : `check-commit-features.sh`, `.githooks/pre-push`, `tfvc-checkin-guard.sh` et `aic.sh ship` ne lisent
  que le code et affichent la sortie ; `report` seul lit le journal. Un nouveau champ en fin de ligne ne change pas la
  lecture par `field()`.
- Envoi : les preuves sont recopiées (`git show` ou `cp`) dans un dossier temporaire ; l'empreinte porte sur le contenu,
  vérifié par le test « plage relue en entier » (`attestation=attestee` après recopie).
- Tests rouges sur la barrière d'avant (copie jetable, `AIC_TEST_CONTINUE=1`) : `attestée : non dit` (commit),
  `preuve recopiée avant contrôle : attestation perdue` (envoi), cinq échecs TFVC. Verts après.
- Isolement : les trois tests de la barrière et `test-check-review-evidence.sh` posent un registre et un `XDG_STATE_HOME`
  jetables ; `tests/run-unit-tests.sh` (`quality/gate-rapide`) en pose un pour toute la suite, ce qui couvre
  `tests/unit/test-aic-dev-export-evidence.sh` sans le toucher. Mesuré : l'ancien `test-check-review-evidence.sh`, lancé
  avec un `XDG_STATE_HOME` détourné, y écrivait une ligne ; le nouveau n'y crée rien.
- Coût : 23 ms par attestation (50 appels, registre de 301 lignes) ; `check --staged` entier : bruit de mesure (780 à 860 ms
  avant comme après).
- Codex : sous son profil intégré `:workspace` (`codex sandbox -P :workspace`, CLI 0.154.0), écrire hors du dossier de
  travail est refusé, dans le dossier accepté (mesuré sur un dossier voisin du dossier utilisateur, pas sur
  `~/.local/state` lui-même). Hypothèse restante : que Codex hôte lance ses commandes avec ce profil par défaut.
- Réserve de la relecture `2026-12-22-5df81e29.md` (major, juste) : le libellé « telle que déposée » promettait toute la
  preuve, alors que l'empreinte ne couvre que l'en-tête et les lignes `VERDICT` (voulu : un chemin retiré du texte ne doit
  pas faire perdre l'attestation). Décision du pilote : option 1, corriger la formulation, `_lib.sh` intact. Libellés,
  aide, commentaires, MIGRATION, CHANGELOG et fiche disent désormais « en-tête et verdict … ; le texte des constats n'est
  pas vérifié ». Le cas « chemin retiré, fichier renommé » remplace aussi un constat entier du corps et exige ce libellé :
  rouge avec l'ancien message, vert avec le nouveau. Recherche des autres promesses trop larges : `rg` sur « telle que
  déposée », « modifiée depuis », « retouchée depuis » dans le script, les notes de version, la fiche et les tests.

## 2026-12-22 — Lot 2 : champs d'en-tête en double et relevé (réserves de `2026-12-22-afeb5e51.md`)

- Réserve 1 (major), reproduite par le pilote sur `c5807e85` : `source: session` ajouté sous `source: adverse-review`
  donnait « passe », « déclarative ». Cause : deux lecteurs du même en-tête. `header_field` (`check-review-evidence.sh`)
  garde la première occurrence et sa valeur entière ; `attest_evidence` gardait la dernière et son premier mot.
  Correction : une fonction `header_value` dans la barrière, copie exacte de `header_field`, pour `source` et `delta` ;
  le premier mot de la source est pris ensuite, comme `source_word`. `check-review-evidence.sh` et `_lib.sh` intacts.
- Même famille : `read_evidence` lisait `level` par `sed` et mettait bout à bout toutes les occurrences (`riskytrivial`
  pour `level: risky` puis `level: trivial`, mesuré) ; il passe par `header_value`. Seul autre lecteur dans la barrière :
  la présélection à l'envoi (`delta: <empreinte>` cherché dans tout le fichier), qui élargit les candidates sans juger ;
  `check-review-evidence.sh` lit ensuite l'en-tête. Laissée telle quelle.
- Réserve 2 (minor) : `report` comptait l'attestation sur toute ligne ; il ne compte plus que `relecture=ok`. Couvert par
  le relevé TFVC (anciennes lignes `ok`, `missing`, `delta-vide` : 2 comptées sur 5) et par celui du commit (premier commit
  exclu : 2 au lieu de 3).
- Réserve 3 (liens d'une preuve déposée) : sans suite, une preuve déposée ne se retouche pas.
- Tests rouges sur `c5807e85` : « source en double (adverse-review puis session) : passée pour déclarative » (commit),
  « relevé : anciennes lignes missing ou delta-vide comptées comme relectures valides » (TFVC). Verts après, avec les
  deux ordres de `source` et un `level` en double.
- Relecture `2026-12-22-29b99c74.md` : « blocked », copie locale de `header_field` (`header_value`) contraire à
  `.ai/rules/utility-reuse.md`. Décision du pilote : supprimer la seconde lecture de l'en-tête (Décisions, 2026-12-22).
  `header_value` retiré ; exemption du registre seulement pour une unique ligne `source:` `ai-debate` ou `session`, lue
  par le `sed` existant ; recherche au registre par `preuve=` seul (raisonnement vérifié : `delta:` est une ligne de
  l'en-tête, donc de l'empreinte ; deux preuves de même empreinte ont le même delta) ; `level` : première ligne du `sed`.
  Tests ajoutés : source inconnue après `adverse-review`, `delta:` en double, tous deux signalés. Sous une charge de 76 sur
  le poste, un passage de `test-delivery-barrier-tfvc.sh` a échoué une fois (« hook : sortie d'erreur sur : tf checkin ») ;
  relancé seul, vert.

## 2026-12-25 — preuves et entrées automatiques anciennes retirées

- Demande du mainteneur du 2026-12-25 (« Ok, on attaque tes préconisations »), lot « allègement rapide ». Premier passage d'`alleger-journaux.py --appliquer` : 282 preuves sur 431 (1 503 Ko) et 534 entrées
  « — auto » dans 61 journaux (67 Ko). Les 149 preuves gardées ont moins de quatorze jours, sont citées ou valident une règle métier.
- Test : `tests/unit/test-alleger-journaux.sh`.
- Relecture par un second agent (Claude ; Codex indisponible ici, pas de preuve croisée déposée) : « bloqué ». La première
  version retirait aussi le texte écrit à la main sous une entrée automatique, dans quatre journaux. Une entrée complétée
  est désormais gardée entière, les journaux sont repartis de `HEAD` et le test couvre ce cas.

## 2026-12-26 — état sans-module

- `check-review-evidence.sh` répond `sans-module` (code 0) quand le module `relectures` n'est pas installé ; la barrière et `commit-msg` le reconnaissent. Sous `delivery.barrier: refuse`, l'absence reste un manque. Avec le module, rien ne change (`core/noyau-et-modules`).

## 2026-12-27 — message parasite du contrôle TFVC et script d'allègement

- **Message « Terminated » avec Bash 3.2** : vu une fois lors de l'essai sur un Mac. Cause reproduite : la minuterie arrêtée par
  `kill` n'était pas attendue, et Bash 3.2 annonce sa fin quand il la constate avant de sortir (15 fois sur 30 dans un essai
  isolé, 0 sur 30 avec `wait`). Le verdict du contrôle n'était pas touché. Le test, qui refuse toute sortie d'erreur, joue le hook
  dix fois de plus ; l'ancien code peut encore le passer par chance.
- **`alleger-journaux.py` retirait des entrées complétées à la main** : un mot seul ajouté en liste, une ligne « Bascule phase »
  rédigée, un titre écrit à la main finissant par « — auto », ou une entrée vide. Reproduit par le test. Une entrée n'est
  maintenant retirée que si elle a exactement la forme écrite par `auto-worklog-flush.sh` et si l'historique Git connaît chaque
  fichier listé. Dans un clone partiel, l'entrée est donc gardée.
- L'étape 0 de `RELEASE.md` relancée : rien à retirer dans ce dépôt, avec l'ancien script comme avec le nouveau.
- Une bascule de phase n'a jamais été écrite sous un titre « — auto » (historique cherché) : le cas a été retiré du modèle reconnu.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- `tfvc-checkin-guard.sh` lit `jq` sans retour chariot : le nom de l'outil n'était pas reconnu et un archivage passait sans contrôle.
- tests adaptés à Git Bash, mêmes vérifications ailleurs : `test-check-baseline-regression.sh`, `test-delivery-barrier-tfvc.sh`, `test-read-yaml-scalar.sh`.

## 2026-12-28 — quatre gestes notés avant une commande de Claude

- Demande : lot 1 du cadrage du même jour, choix du mainteneur « Signaler d'abord ».
- `check-commit-features.sh` (et son miroir) : le lecteur de commandes gagne un mode « gestes » qui garde les mots
  entiers, suit `cd`, `git -C` et les sous-shells, passe les heredocs et les corps de fonction. Sous-commande `geste`
  ajoutée à `check-delivery-barrier.sh` pour le journal et le réglage.
- Essais : tests du périmètre et test de fumée verts ; essai réel sur un projet généré (quatre lignes attendues, aucune
  sortie, codes 0). `test-noyau-et-modules.sh` a échoué une fois pendant la copie d'un dépôt d'essai (objets Git
  disparus), vert avec le ménage automatique de Git coupé.
- Non fait : aucun refus, pas de suite complète, aucun commit ; Windows non essayé ; aucune relecture croisée.

## 2026-12-28 — deux défauts trouvés par la relecture croisée, corrigés

- Cause commune : le lecteur gardait pour toute la commande un état qui ne vaut que pour une partie. Un `checkout` ou
  `switch` coupait le jugement de tout envoi forcé sans nom de branche ; une affectation de `HOME`, `XDG_CONFIG_HOME` ou
  `GIT_CONFIG_GLOBAL` rendait « détourné » tout `git config --global` suivant.
- Défauts semblables trouvés et corrigés : environnement exporté dans un sous-shell qui en sortait ; pile de `pushd`
  partagée entre sous-shells ; `export GIT_DIR=…` ignoré, donc geste noté à tort.
- Essais : cas ajoutés à `test-check-delivery-barrier.sh`, rouges avant ; tests de la barrière (commit, envoi, TFVC) et
  de la pertinence verts.
- Journal de la barrière de ce poste : les trois lignes du 2026-12-28 à 10:56 UTC (commit `c72b459c` « essai », deux
  gestes) viennent d'un essai lancé par erreur dans la copie de travail, commit annulé avec l'accord du mainteneur. À
  écarter de la mesure.

## 2026-12-28 — relecture de vérification : deux défauts levés, quatre ouverts, non corrigés

- Verdict : go avec réserves (`review/2026-12-28-01042889.md`). Reproduits dans un projet jetable :
  `(git switch autre); git push -f` n'est pas noté et un environnement non exporté hérité par un sous-shell est noté à
  tort ; un heredoc dont la marque commence par un chiffre fait noter son texte ; `touch` d'un réglage n'est pas vu ;
  `git push --prune` n'est pas vu.
- Arrêt voulu : le premier est de la même famille que la correction précédente (état gardé hors de sa portée). Choix
  laissé au mainteneur avant toute nouvelle correction.

## 2026-12-28 — limites nommées, lecteur inchangé

- Choix du mainteneur, mot pour mot : « Nommer les limites — Les quatre cas sont écrits comme limites ; lecteur
  inchangé ; une dernière relecture ».
- Décision : les quatre défauts restants sont écrits comme limites, le lecteur reste inchangé — en mode « signale » ils
  faussent une mesure et ne bloquent personne — des gestes manquent au journal ou y sont notés à tort, et la mesure qui
  déciderait d'un refus serait faussée.
- Documentation seule : `MIGRATION.md`, cette fiche. Pas de suite complète sur le poste : la règle du dépôt la place sur
  GitHub, à la demande de fusion (`.ai/project/index.md`, 2026-12-27).

## 2026-12-28 — deux formes de plus nommées, cadrage corrigé

- Choix du mainteneur, mot pour mot : « Corriger d'abord — Corriger le cadrage et nommer les deux formes ; une relecture
  de plus ».
- Décision : les deux formes rejoignent les limites, lecteur inchangé — le contrôle ne refuse rien — la mesure au journal
  reste incomplète ou gonflée.
- Vérifié dans un projet jetable : `git commit -n` manque au journal quand aucune option n'est précédée d'une espace
  (tabulation, fin de ligne échappée) ; un envoi forcé vers `file://…` est noté à tort.
- Cadrage corrigé par la session de pilotage ; `MIGRATION.md` précise que rien n'est refusé, même sous « refuse ».
  Aucun script ni test modifié.

## 2026-12-29 — trois formes de plus nommées, phrases sur Codex réécrites

- Choix du mainteneur, mot pour mot : « Préparer le lot 0 — Documentation seule : trois phrases périmées sur Codex et
  trois formes à nommer ».
- Décision : les trois formes rejoignent les limites, lecteur inchangé — le contrôle ne refuse rien — la mesure au journal
  reste incomplète.
- Vérifié dans un dépôt jetable, onze commandes : `command -p git commit --no-verify`, `command -p git push --no-verify`,
  `git --config-env=core.hooksPath=<variable> …` (avec `=` ou une espace) et `git switch --conflict merge main && git push -f`
  ne laissent aucune ligne au journal ; les quatre formes témoins voisines en laissent une. Journal du vrai dépôt inchangé.
- Erreur de ce premier essai, relevée par la relecture croisée (`review/2026-12-29-73613a07.md`, Codex, `go avec
  réserves`) : le dépôt jetable était sur `main`, donc `git checkout --conflict merge main && git push -f` y était noté
  sans que le changement de branche soit lu. Rejoué depuis une branche `autre`, neuf commandes : `git push -f` seul
  n'est pas noté ; après `git switch main` ou `git checkout main`, il l'est ; après `git switch --conflict merge main`
  ou `git checkout --conflict merge main`, il ne l'est pas ; après `--conflict=merge`, il l'est pour les deux commandes ;
  `command git commit --no-verify` et `command git push --no-verify` sont notés. Git 2.54.0 accepte les deux écritures
  comme un changement de branche. Cause lue dans `check-commit-features.sh` (`judge_switch`) : `checkout` suivi de deux
  noms est lu comme une restauration de fichiers. Phrase corrigée dans `MIGRATION.md`, la fiche et le cadrage.
- Phrases sur Codex : `tfvc-checkin-guard.sh` et sa copie du gabarit (commentaire seul), `README_AI_CONTEXT.md` et sa
  copie, `MIGRATION.md`, fiche `workflow/agent-behavior`.
- Essai réel de Codex, condition du cadrage, fait le même jour sur le choix du mainteneur, mot pour mot :
  « Essai Codex d'abord — Un lancement de Codex en dossier jetable, confiance des hooks levée ; puis j'ajuste ».
  Codex 0.154.0, `codex exec`, dossier jetable : le hook avant commande est appelé avant chaque commande shell
  (`tool_name: Bash`, commande dans `tool_input.command`) ; son code 2 refuse la commande, qui ne démarre pas. Détail
  au cadrage, « Essai réel de Codex ». Rien d'enregistré dans le réglage Codex du poste.
- Aucun script ni test modifié hors ce commentaire. Le suivi de la fiche note la livraison du lot 1 dans main.
- Relectures croisées (Codex, `gpt-6-astra`, effort `high`, niveau exigé `risky`) : `review/2026-12-29-73613a07.md`,
  `go avec réserves` (la réserve ci-dessus, corrigée) ; puis `review/2026-12-29-2d4d23f9.md`, `go`, aucun nouveau
  constat. Une seule ronde de correction.

## 2026-12-29 09:32 — auto
- Fichiers modifiés :
  - .ai/scripts/tfvc-checkin-guard.sh
  - template/.ai/scripts/tfvc-checkin-guard.sh.jinja
