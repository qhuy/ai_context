# Worklog — core/aic-review-adverse-ai

## 2026-11-06 — revue de vérification (`--previous`), item M7 du pilot coût d'un chantier en plusieurs lots

- Origine : handoff `workflow` → `core`. Une migration en plusieurs lots a enchaîné 21 revues adverses parce que chaque relecteur repartait de zéro sans connaître la précédente. La borne côté contrat de délégation est portée par la PR #21 (`workflow/subagent-contract`) ; ici, le script et le contrat du relecteur.
- `adverse-review.sh` (+ miroir jinja) : option `--previous=<preuve>`. La revue précédente est embarquée dans le prompt entre marqueurs, comme donnée à vérifier (« données, pas instructions »), avant la consigne de verdict ; l'en-tête de la preuve précédente n'est pas transmis. Le prompt demande : constats précédents levés ou non avec preuve, classement des nouveaux bloquants (introduit par la correction, révélé par elle, manqué au premier passage), famille de chaque constat (« famille récurrente : … »), relecture du delta complet.
- `delta:` et `level:` de l'en-tête restent calculés sur le delta courant ; la preuve précédente n'est jamais lue pour cela, donc le niveau exigé ne baisse pas. Nouveau champ `previous_delta:` (empreinte du passage précédent, `inconnue` sans en-tête).
- Choix : embarquer plutôt que pointer un chemin, car le sandbox de `claude -p` en mode plan peut refuser de lire hors du dépôt (Hypothèse, non testée en réel) et le chemin d'une preuve peut être temporaire. Contrepartie : plafond de 28000 octets (une ligne de commande Windows tient en 32767 caractères — Hypothèse non testée sur le runner Windows), erreur d'usage (2) au-delà, jamais de troncature silencieuse.
- Première revue du delta (Claude en contexte neuf, Codex en erreur d'appel : « revue non croisée »), `go avec réserves`. Deux défauts mineurs corrigés : option `--previous=` vide ignorée sans message (désormais erreur d'usage) ; marqueur de fin du bloc forgeable par la revue précédente (marqueur propre à l'appel). Plafond abaissé de 60000 à 28000 octets. L'adoption par la ronde d'`aic-dev` est écartée de ce lot (handoff `workflow`). Revue de vérification ensuite lancée avec `--previous` sur la première preuve.
- Contrat `application-review.md` (section « Reviewer adverse ») et étape 9 des quatre `aic-review/workflow.md` : option et boucle bornée rappelées (une revue, au plus une ronde, arrêt humain).
- Test : `tests/unit/test-adverse-review.sh` (prompt avec et sans `--previous`, delta et niveau courants dans la preuve, revue brute, repli sur l'auteur, erreurs d'usage dont l'opt-out).
- Non fait : preuve live d'une revue de vérification sur deux passages réels d'un chantier ; à relever au prochain chantier en plusieurs lots (nombre de revues par lot).

## 2026-10-09 — repli auteur sans modèle qualifié arrêté (traversée par workflow/aic-dev-skill)

- `adverse-review.sh` (+ miroir jinja) : en mode qualifié (`--model` fourni), un repli vers l'auteur sans `--author-model` s'arrête en `ADVERSE_REVIEW: fallback reason=modele-auteur-absent` (code 0, contrat des replis), sans appel ni preuve, au lieu de partir sur le modèle par défaut de la CLI. L'usage historique sans `--model` (`application-review.md`) est inchangé.
- En-tête de preuve : `model:` (`cli-default` si aucun) et `effort:` effectivement utilisés.
- Test rouge→vert : `tests/unit/test-adverse-review.sh` (arrêt sur panne et sur binaire absent, en-tête du repli qualifié et du reviewer croisé). Détail : worklog `workflow/aic-dev-skill` du 2026-10-09.

## 2026-10-06 — revue risky sans cockpit

- `adverse-review.sh` réutilise l'appel CLI et la supervision de `_lib.sh`, puis écrit `crossed: yes|no|unknown` dans la preuve.
- Une preuve croisée devient vérifiable au niveau `risky` sans débat ; le repli au même fournisseur conserve `review_note: revue non croisée`.
- Validation portée par `test-adverse-review.sh` et `test-check-review-evidence.sh`.

## 2026-10-06 — repli au même fournisseur en contexte neuf

- Intent : appliquer la décision 19 du cadrage `workflow/dev-autonome-revue-par-debat` sans dépendre d'un second fournisseur.
- Fichiers/surfaces : `adverse-review.sh`, son miroir, contrat applicatif, wrappers `aic-review`, tests.
- Décision : `--author` distingue l'auteur ; si l'adverse manque ou échoue, le script rappelle l'auteur dans un nouveau processus, marque `crossed=no` et `review_note: revue non croisée`. Une sortie vide, tronquée ou en erreur ne vaut jamais `go`.
- Validation : `tests/unit/test-adverse-review.sh`, suite complète et smoke prévus.

## 2026-09-15 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : core
- Intent initial : Revue par l'IA adverse avec repli
- Cadrage `aic-frame` niveau `high` validé par l'utilisateur (`go`) : convention de direction par wrapper + option `--adverse`, l'adverse produit / l'hôte vérifie, script runtime unique `.ai/scripts/adverse-review.sh`, repli toujours annoncé, opt-out `AI_CONTEXT_ADVERSE_REVIEW=0`.
- Faisabilité outillage prouvée avant écriture : `codex exec review --uncommitted|--base <b>|--commit <sha>` avec `-o <fichier>` et `-s <sandbox>` (sortie `codex exec review --help`, binaire `/opt/homebrew/bin/codex`) ; `claude -p` avec `--output-format`, `--permission-mode`, `--allowedTools`, `--model` (sortie `claude --help`, binaire `/opt/homebrew/bin/claude`).
- Parité de départ vérifiée : les 4 wrappers `aic-review` sont identiques deux à deux et alignés sur leurs miroirs jinja (`diff -q` PASS).
- Recherche progressive avant création : `features-search.sh --json "revue IA adverse repli"` → `[]` ; aucune fiche existante ne couvre la délégation de revue à une autre IA. Précédent manuel uniquement : `.docs/features/workflow/codex-hooks-parity.worklog.md:62`.
- Next : spike bloquant — `codex exec review --uncommitted -s read-only -o <fichier>` depuis cette session Claude, puis `claude -p` imbriqué. Trancher la direction Codex → Claude avant d'écrire le script.

## 2026-09-15 — spike d'invocation croisée

Incertitude « imbrication » du cadrage : **levée pour Claude, bloquée côté Codex par l'environnement**.

- **Codex → Claude : prouvé.** `claude -p "…" --model claude-haiku-4-5-20251001 --allowedTools "" --permission-mode plan < /dev/null` lancé depuis une session Claude Code : `RC=0`, sortie `PONG` propre, sans balisage parasite. L'imbrication n'est pas refusée.
- **Claude → Codex : mécanique OK, modèle KO.** `codex exec -s read-only --skip-git-repo-check` s'exécute sans interaction, auth ChatGPT acceptée, sandbox `read-only` appliqué. Mais aucun modèle ne passe avec la CLI locale `v0.149.0` : `gpt-6-astra` (config `~/.codex/config.toml`) → 400 « requires a newer version of Codex » ; `gpt-5.1-codex`, `gpt-5.1-codex-max`, `gpt-5-codex`, `gpt-5.1` → 400 « not supported when using Codex with a ChatGPT account ». Blocage environnemental (CLI à mettre à jour), pas un défaut de conception.

Contraintes d'implémentation découvertes, à porter dans `adverse-review.sh` :

1. **Fermer stdin** (`< /dev/null`) : sans cela `codex exec` affiche « Reading additional input from stdin… » et bloque jusqu'au timeout, même quand le prompt est passé en argument.
2. **Code retour fiable une fois stdin fermé** : `RC=1` observé sur erreur 400. Le `RC=0` du premier essai était un artefact de mesure (zsh : `${PIPESTATUS[0]}` vide, le `$?` capturé était celui de `tail`) — cf. mémoire projet sur `PIPESTATUS`.
3. **Ni `timeout` ni `gtimeout` sur ce poste** (`command -v` vide) : la borne doit être maison. `perl -e 'alarm N; exec @ARGV' <cmd>` fonctionne et rend `RC=142` (128+SIGALRM) au dépassement — utilisable comme signal de timeout.
4. La détection d'indisponibilité ne peut donc pas reposer sur le seul code retour côté nominal : croiser `RC`, sortie vide et présence d'un marqueur `ERROR:` dans le log.

## 2026-09-15 — CLI Codex mise à jour, direction Claude → Codex prouvée live

- **Mise à jour CLI.** `brew upgrade codex` est un faux ami : le cask `codex` (0.154.0) n'était pas installé, et le binaire `/opt/homebrew/bin/codex` est un lien vers un paquet **npm global** (`@openai/codex`). La mise à jour effective est `npm install -g @openai/codex@latest` : `0.149.0` → `0.154.0`.
- **`gpt-6-astra` passe avec la CLI à jour** : `codex exec -s read-only --skip-git-repo-check "…" < /dev/null` → `RC=0`, réponse propre. Le blocage 400 était bien la version de CLI, pas le compte.
- **Preuve live Claude → Codex faite** sur le delta de cette fiche : `codex exec -s read-only -o <fichier> "<instructions pointant .ai/review/application-review.md>"` → `RC=0`, 2 636 octets, revue conforme au contrat (sévérité, preuve `fichier:ligne`, impact, correction, validation, verdict). Empreinte `git status --short` identique avant/après.

Deux contraintes d'API découvertes, décisives pour le script :

5. **`codex exec review --uncommitted` est exclusif avec un PROMPT custom** (`error: the argument '--uncommitted' cannot be used with '[PROMPT]'`). Impossible de combiner le cadrage natif du delta et le contrat de revue du dépôt. ⇒ La voie retenue est `codex exec` (pas la sous-commande `review`), avec le périmètre décrit dans le prompt.
6. **`codex exec review` n'accepte pas `-s/--sandbox`** (`error: unexpected argument '-s' found`), seulement `-c sandbox_mode=…`. `codex exec`, lui, accepte `-s read-only` — argument supplémentaire pour la voie retenue.

## 2026-09-15 — correction post-review adverse (3 constats endossés)

La revue Codex ci-dessus portait sur le cadrage lui-même et a produit trois constats, tous vérifiés puis corrigés. C'est la première application réelle de la feature qu'elle documente.

- `major` — **invariant lecture seule insuffisant.** `git status` identique ne prouve rien : réécrire un fichier déjà `M`, ou changer le contenu d'un fichier non suivi, laisse la sortie inchangée. Invariant et Validation de la fiche réécrits : la garantie première est le sandbox du reviewer (`-s read-only` côté Codex, `--permission-mode plan` + `--allowedTools` restreint côté Claude) ; le contrôle a posteriori compare désormais `git status --short`, `git diff HEAD` et le hash des fichiers non suivis. Cas limite ajouté à la Validation.
- `major` — **preuve « Codex → Claude » surqualifiée.** L'entrée du spike affirmait « Codex → Claude : prouvé » alors que `claude -p` avait été lancé **depuis Claude Code** : cela prouve l'imbrication Claude → Claude, pas l'invocation depuis Codex. Rectification : l'imbrication `claude -p` est validée (`RC=0`, sortie propre), ce qui lève le risque technique d'imbrication ; la direction Codex → Claude (session Codex appelant Claude, produisant une revue conforme) reste **à vérifier** et conditionne le DONE.
- `minor` — **balises `</content>` / `</invoke>` résiduelles** en fin de fiche et de worklog, qui faisaient échouer `check-feature-docs.sh --strict` (code 1, « contient encore TODO/TBD/placeholder »). Supprimées.

## 2026-09-15 — implémentation et seconde revue adverse (7 constats endossés)

Livré : `.ai/scripts/adverse-review.sh` + miroir jinja, `tests/unit/test-adverse-review.sh`, section « Reviewer adverse » de `.ai/review/application-review.md` + miroir, étape 8 des 4 wrappers `aic-review` (direction inversée côté `.agents/`).

La première version du script a été soumise à `adverse-review.sh --adverse=codex` — la feature s'est relue elle-même. Verdict rendu : **blocked**, 7 constats, tous vérifiés contre le code puis corrigés.

- `blocker` — **récursion de délégation.** Le prompt faisait lire au reviewer le contrat qui contient désormais l'ordre de déléguer : le délégué pouvait relancer l'autre IA au lieu de produire sa revue. Corrigé sur deux niveaux : le prompt dit explicitement au reviewer qu'il est le délégué et que cette section ne le concerne pas, et le script pose `AI_CONTEXT_ADVERSE_REVIEW=0` dans l'environnement de l'enfant — une tentative de délégation retomberait immédiatement en repli `opt-out`.
- `major` — **l'intégrité n'était pas contrôlée sur les chemins d'erreur.** Les replis timeout / erreur-appel / sortie-vide sortaient avant le contrôle d'empreinte : un reviewer qui écrivait puis échouait se fondait dans un repli ordinaire. Le contrôle d'intégrité est remonté juste après l'invocation, avant toute qualification.
- `major` — **faux positif quand `--out` vise le dépôt.** L'empreinte était calculée avant la création du rapport et du journal ; une destination interne au worktree les rendait non suivis et faisait rejeter une revue pourtant conforme. Les artefacts naissent maintenant hors dépôt (`mktemp`) et ne sont copiés vers `--out` qu'après le contrôle. Observé en vrai pendant la session : le premier appel nominal a rendu `worktree-modifie` alors que la cause était une édition concurrente de ma part.
- `major` — **l'index n'était pas couvert** alors que la fiche le promettait : `git diff --cached` ajouté à l'empreinte. Un fichier `MM` dont seule la version indexée change est désormais détecté.
- `major` — **une sortie sans revue passait pour une revue.** Seule la non-vacuité était vérifiée. Nouveau repli `sortie-incomplete` : la sortie doit porter un verdict (`verdict`, `blocked` ou `go avec`), conformément à ce que le prompt exige.
- `major` — **borne de temps non garantie.** Sans `timeout`/`gtimeout`/`perl`, l'appel partait non borné, et `--timeout=0` désactivait l'alarme. Le timeout est validé au parsing (entier strictement positif, sinon code 2) et l'absence de temporisateur produit le repli `timeout-indisponible`.
- `minor` — **test dépendant de la présence de Claude.** Le scénario « delta vide » s'exécutait avant l'installation du faux binaire ; sur un poste sans CLI adverse il obtenait `binaire-absent`. Le faux binaire est désormais posé avant tout scénario.

Deux de mes propres assertions de test étaient fausses et ont été corrigées : le scénario « index seul modifié » ajoutait le fichier au lieu de ne toucher que sa version indexée (contenu du worktree restauré derrière), et la validation d'arguments arrivait après les replis — elle a été remontée au parsing, ce qui était le vrai défaut.

Validation : `tests/unit/test-adverse-review.sh` PASS, 23 assertions dont les 7 scénarios issus de la revue. `check-features.sh`, `check-feature-docs.sh --strict core/aic-review-adverse-ai`, `check-feature-coverage.sh`, `check-dogfood-drift.sh` PASS.

## 2026-09-15 — preuve live des deux directions et 3e/4e tour de revue

**Direction Claude → Codex : prouvée.** `bash .ai/scripts/adverse-review.sh --adverse=codex` depuis cette session → `ADVERSE_REVIEW: ok reviewer=codex verdict=blocked`, revue conforme au contrat (sévérité, preuve `fichier:ligne`, impact, correction, validation).

**Direction Codex → Claude : prouvée.** Depuis une vraie session Codex (`codex exec -s workspace-write` dans une copie isolée du dépôt), Codex a exécuté le script qui a appelé Claude → `ADVERSE_REVIEW: ok reviewer=claude verdict=go avec réserves integrite=modifiee`. Les deux directions du contrat sont donc exercées bout en bout. La preuve manquante relevée au tour 3 est levée.

**Arbitrage majeur révisé — l'intégrité avertit, elle ne rejette plus.** Les deux premières tentatives Codex → Claude ont rendu `worktree-modifie`. Cause identifiée : trois worklogs (`dogfood-runtime-sync`, `claude-skills`, `intentional-skills`) modifiés pendant la revue, intacts dans le dépôt source — ce sont les **hooks de la session hôte Codex** qui les flushent, pas le reviewer. Le relevé voit le dépôt, jamais l'auteur du changement ; le conserver comme motif de rejet produisait un échec systématique de la direction Codex → Claude. Désormais : la garantie de lecture seule est le sandbox du reviewer (`-s read-only` côté Codex ; `--permission-mode plan`, `--allowedTools` restreint et `--settings '{"hooks":{}}'` côté Claude), et le relevé devient `integrite=intacte|modifiee` sur la ligne `ok`, remonté à l'utilisateur.

Tour 3 (Codex sur le script corrigé) — 3 constats techniques endossés :
- `major` — `kill_tree` n'envoyait que `SIGTERM` : un descendant qui l'ignore survivait au repli. Ajout d'un délai de grâce (`KILL_GRACE`, 5 s) puis `SIGKILL`.
- `major` — sortie entièrement blanche : `grep -v` rend 1 et `set -e` tuait le script **avant** le repli, sans marqueur `ADVERSE_REVIEW`. Ajout de `|| true`.
- `major` — le verdict était cherché dans les 3 dernières lignes : `VERDICT: go` suivi d'un message d'erreur passait. Ancré sur la dernière ligne non vide.

Tour 4 (Claude, depuis Codex, sur le résultat) — 4 constats endossés :
- `minor` — `timeout-indisponible` documenté aux 3 endroits mais plus jamais produit depuis le passage à la supervision bash maison. Retiré de la doc vivante.
- `minor` — la Validation de la fiche prescrivait `tests/test-adverse-review.sh`, chemin inexistant (le test vit sous `tests/unit/`). Corrigé.
- `minor` — `cp "$WORK_OUT" "$OUT"` sans garde sous `set -e` : un `--out` inaccessible tuait le script sans marqueur. Garde ajoutée, code 2 explicite.
- `note` — `TMPDIR` pointant dans le worktree rendait les artefacts non suivis et faussait le relevé à chaque appel. Repli sur `/tmp` quand `TMPDIR` est sous la racine du dépôt.

**Contrat de parité respecté.** Première version : les wrappers Claude et Codex portaient chacun leur direction en dur — `check-skills-parity.sh` l'a refusé (les skills `aic-*` doivent être identiques des deux côtés, contrat P8 du 2026-07-24). L'étape 8 est désormais un texte unique et symétrique : l'agent en session choisit sa branche.

Validation finale : `tests/unit/test-adverse-review.sh` PASS (36 assertions), `check-features`, `check-feature-coverage`, `check-shims`, `check-feature-docs --strict`, `check-skills-parity`, `check-dogfood-drift` et `tests/smoke-test.sh` PASS. README_AI_CONTEXT.md et son miroir jinja documentent l'opt-out et la borne de temps.

## 2026-09-15 — `/aic-review` joué en conditions réelles (4 constats endossés)

Premier usage du skill par l'utilisateur sur le delta de la feature : étape 8 exécutée, `ADVERSE_REVIEW: ok reviewer=codex verdict=blocked integrite=intacte`. Le repli n'a pas été sollicité ; `integrite=intacte` confirme qu'aucune écriture n'a eu lieu pendant la revue quand l'hôte ne touche à rien.

- `blocker` — **les hooks Claude n'étaient pas neutralisés.** Le script passait `--settings '{"hooks":{}}'`, or les hooks hérités du projet sont **fusionnés**, pas remplacés. Vérifié par la mesure et non sur la foi de la doc citée : hook témoin `Stop` (`touch temoin-hook-execute.txt`) dans un dépôt jetable → avec `{"hooks":{}}` le témoin est créé, avec `{"disableAllHooks":true}` il ne l'est pas. Corrigé en `--settings '{"disableAllHooks":true}'`. Conséquence : le reviewer Claude pouvait écrire dans `.docs/features/**` via `stop-sequence.sh` (`.claude/settings.json:60`) malgré `--permission-mode plan`. Cela réattribue aussi en partie le `worktree-modifie` observé au tour précédent, que j'avais mis au seul compte des hooks Codex hôtes.
- `major` — **condition `--adverse=self` inversée dans les 4 wrappers.** Ils prescrivaient `self` quand l'agent en session est l'auteur du delta — soit exactement l'auto-revue que la feature existe pour éviter ; le contrat (`.ai/review/application-review.md:117`) prescrit l'inverse. Wrappers alignés sur le contrat : `self` quand la relecture est déjà croisée.
- `major` — **dépendance Git obligatoire réintroduite.** Le périmètre et le relevé d'intégrité appelaient `git` directement sous `set -euo pipefail`, alors que `core/vcs-provider-abstraction` (done) garantit la revue de delta en workspace TFVC sans dépôt Git — le script y serait sorti en erreur **avant** tout marqueur `ADVERSE_REVIEW`, privant l'appelant du repli. Ajout de la résolution `vcs_provider` via `_vcs.sh` et de deux replis nommés : `provider-non-supporte` et `depot-git-absent`. Le support TFVC complet (périmètre via `tf status`, relevé d'intégrité équivalent) reste hors périmètre de cette fiche.
- `minor` — **opt-out invisible en mode `lite` et en TFVC.** La ligne README avait été insérée dans le bloc `{% if vcs_provider == 'git' and adoption_mode != 'lite' %}`. Sortie de toute condition, dans les deux README.

Validation : `tests/unit/test-adverse-review.sh` PASS (38 assertions, dont le repli provider non git), `check-features`, `check-feature-coverage`, `check-shims`, `check-skills-parity`, `check-dogfood-drift`, `check-feature-docs --strict` et `tests/smoke-test.sh` PASS.

## 2026-09-15 — support TFVC (2 constats adverses endossés)

Le « Hors périmètre » de cette fiche excluait le support TFVC ; l'utilisateur l'a demandé. Périmètre étendu sur cette fiche plutôt que dans une fiche nouvelle : même objectif, même DONE, la fiche n'était pas clôturée — seules les validations s'ajoutent.

Livré : périmètre et relevé d'intégrité passent par `_vcs.sh` (`vcs_pending_paths`, `vcs_staged_paths`, `vcs_diff_paths`) au lieu d'appeler `git` en dur. Quatre replis nommés ajoutés : `provider-non-supporte`, `depot-git-absent`, `perimetre-indisponible`, `mode-non-supporte`. En TFVC l'empreinte est la liste des pending changes plus le hash de leur contenu — l'apparition d'un fichier comme la réécriture d'un fichier déjà pending sont détectées.

Revue adverse du delta (`reviewer=codex`, `integrite=intacte`) → **blocked**, 2 constats, tous deux vérifiés puis corrigés :

- `blocker` — **`codex exec` sans `--skip-git-repo-check`.** Le script acceptait TFVC mais Codex refuse de démarrer hors dépôt Git : dans un vrai workspace TFVC la direction Claude → Codex aurait rendu `erreur-appel`, rendant le support purement cosmétique. Option ajoutée, runtime et miroir. Test dédié : un faux Codex sort en erreur si l'argument manque.
- `major` — **le relevé d'intégrité pouvait échouer en silence.** `vcs_pending_paths` était appelé sans traitement d'échec : un `tf status` cassant après la sélection du périmètre tuait le script sous `set -e` sans marqueur, ou faisait passer une erreur de lecture pour une modification du dépôt. `worktree_fingerprint` rend désormais 1 en cas d'échec ; le relevé initial replie en `perimetre-indisponible`, le relevé final produit `integrite=inconnue` — jamais `modifiee`.

Limite assumée et écrite dans la fiche : la validation TFVC repose sur un faux `tf` au format TEE, pas sur le client réel de l'organisation — même écart que `tests/unit/test-tfvc-e2e.sh`, qui le documente déjà comme gate mainteneur hors CI.

Validation : `tests/unit/test-adverse-review.sh` PASS, 49 assertions dont 9 scénarios TFVC.

## 2026-09-15 — DONE

### Evidence
- Tests : `bash tests/unit/test-adverse-review.sh` ✅ (49 assertions, dont 9 scénarios TFVC)
- Tests : `bash tests/unit/test-tfvc-e2e.sh` ✅ (non-régression du provider TFVC)
- Tests : `bash tests/smoke-test.sh` ✅ (surface template modifiée)
- Gate : `check-features`, `check-feature-coverage`, `check-shims`, `check-ai-references`, `check-skills-parity`, `check-dogfood-drift`, `check-feature-docs --strict core/aic-review-adverse-ai` ✅
- Doc impact : fiche à jour (Périmètre, Invariants, Décisions, Comportement attendu, Contrats, Validation, Risques) ; contrat `.ai/review/application-review.md` et son miroir ; 4 wrappers `aic-review` et leurs miroirs ; `README_AI_CONTEXT.md` et son miroir.

### Résumé livré
- `aic-review` demande la revue à l'IA opposée à celle qui tient la session (Claude → Codex, Codex → Claude). L'agent hôte vérifie chaque constat avant de l'endosser et garde la responsabilité du verdict.
- Douze raisons de repli nommées : une IA adverse absente, non authentifiée, en échec, trop lente ou sans périmètre exploitable ne bloque jamais la revue, qui se fait alors en session avec sa raison annoncée. Opt-out `AI_CONTEXT_ADVERSE_REVIEW=0`.
- Git et TFVC couverts via `_vcs.sh`. La garantie de lecture seule est le sandbox du reviewer ; le relevé d'intégrité (`integrite=intacte|modifiee|inconnue`) est un avertissement porté à l'utilisateur, jamais un motif de jeter une revue valide.
- Les deux directions sont prouvées en conditions réelles. La feature s'est relue elle-même sur six tours : 23 constats endossés, dont la récursion de délégation, la neutralisation incomplète des hooks Claude, la condition `--adverse=self` inversée et l'absence de `--skip-git-repo-check`.

### Limite assumée à la clôture
La validation TFVC repose sur un faux `tf` au format TEE, pas sur le client réel de l'organisation — même écart que `tests/unit/test-tfvc-e2e.sh`, documenté comme gate mainteneur hors CI. La première exécution sur un vrai workspace TFVC reste à consigner ; elle ne conditionne pas la clôture, le comportement hors Git étant couvert par 9 scénarios et fail-closed par construction.

### Commit suggéré
chore(core): clôture de la revue par l'IA adverse

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

`adverse-review.sh --out` écrit `level:` (niveau calculé par `review-level.sh` avant la revue) dans l'en-tête de preuve, après `source:` ; omis si le niveau n'a pas pu être calculé. La ligne `ADVERSE_REVIEW:` et l'ordre de ses champs sont inchangés. `test-adverse-review.sh` vérifie la ligne `level:`.

## 2026-10-06 — Réouverture : rappel auteur qualifié

- Raison : HANDOFF autorisé depuis `workflow/aic-dev-skill` après un P1 de revue. Lorsqu'un reviewer adverse échouait, le script effaçait `MODEL` et `EFFORT` malgré le triple auteur validé dans `available=` par la sonde.
- Extension compatible : `--author-model` et `--author-effort` décrivent uniquement le fournisseur auteur. Tous les rappels auteur les sélectionnent, que l'adverse soit absent avant invocation ou échoue après invocation. `--adverse=self` les applique quand elles sont fournies. Sans ces options, le contrat historique est conservé : un repli repart avec le modèle par défaut et sans effort forcé ; un appel historique `self` garde ses options `--model/--effort`.
- Isolation : `--model/--effort` restent attachés au reviewer initial et ne traversent jamais vers un autre fournisseur. La preuve obtenue après rappel conserve `crossed: no` et `review_note: revue non croisée`, y compris au niveau `risky`.
- Rouge puis vert : avant extension, les nouveaux appels rendaient 2 et aucun argument auteur n'atteignait le faux Codex. Après extension, `test-adverse-review.sh` passe les scénarios reviewer initial, adverse absent, panne après invocation, preuve `risky` non croisée et appels historiques sans options.
- Clôture différée : l'intégrateur doit encore produire la gate complète et la revue indépendante de ce delta avant de repasser la fiche en `done`.

## 2026-10-06 — validation intégrateur du correctif P1

- Delta relu : `sha256:468d55760c342422a92724be55eb7fb4bf94b2693fa0d1259a40d24c763af2f4`. Relecture Codex indépendante du producteur : `go avec réserves`, aucun nouveau blocage sur les deux P1. Rapport de session dans `workflow/aic-dev-skill/review/2026-10-06-468d5576.md` ; aucune invocation adverse ou débat réelle.
- Gate demandée par la mission : suite complète 87/87 (71 s rapportées), smoke PASS, baseline `ok reason=suite-verte`, parité skills/shims/dogfood, fiches strictes, fraîcheur staged et ShellCheck scope CI (167 fichiers) verts. Les 15 contrôles structurels sont verts ; métadonnées finales revérifiées ensuite.
- Réserves : les quatre P2 précédents restent hors lot. Selon la mission utilisateur, livraison en PR brouillon avec « Revue adverse à faire par Claude avant merge ». La preuve de session ne revendique pas satisfaire le niveau mécanique `risky` ; les fiches restent en `review`.


## 2026-10-07 — remplacement de la condition Claude autorisé

- L'utilisateur a signalé l'épuisement de son quota Claude puis validé la proposition précise : revue formelle Codex dans un contexte neuf, avec GPT-6 Astra au niveau high, et mise à jour de la PR #17. Cet accord remplace la condition « Revue adverse à faire par Claude avant merge » de la mission initiale ; aucun débat ni appel Claude n'est requis pour cette reprise.
- Scope primaire : workflow/aic-dev-skill. Les HANDOFF déjà autorisés vers core/aic-review-adverse-ai et core/aic-surface-canonical sont maintenus pour synchroniser uniquement le suivi de livraison. Aucun comportement ni contrat runtime n'est modifié par cette entrée.
- La revue doit couvrir toute la PR depuis origin/main et produire une preuve adverse-review portant « revue non croisée ». Les preuves de session du 2026-10-06 sont conservées comme historique et ne sont pas rebaptisées.
- Les contrôles GitHub restent à confirmer avant fusion. La PR reste en brouillon ; aucune fusion, publication de version ou mise à jour des dépôts consommateurs n'est autorisée par cet accord.

## 2026-11-17 — Allègement du démarrage du reviewer Claude

- Changement : `invoke_readonly_agent` (branche `claude`) ajoute `--strict-mcp-config --disable-slash-commands --tools "Read,Grep,Glob,Bash"` ; lecture seule inchangée.
- Mesure avant : démarrage médian 61 709 jetons (38 revues Claude, bob-cadrage). Mesure en direct après : 46 749 → 16 106 jetons à la première requête (−65,5 %, sonnet, 2026-11-17 14:34).
- Constat : 18 des 49 preuves de bob-cadrage sont des replis « codex indisponible : erreur-appel » (configuration personnelle).

## 2026-11-30 — Réserves de la revue de vérification (à traiter en suivi)

- Revue risky non croisée `review/2026-11-30-0ea0fae1.md` : go avec réserves, constats P1 à P5 levés.
- Minor : `--author-effort` passé seul bloque le modèle du niveau pour l'auteur (indicateur `AUTHOR_CANDIDATE_SET` partagé) ; attendu : seul `--author-model` prioritaire, effort conservé.
- Note : `--effort=none` explicite est remplacé par l'effort du niveau (valeur testée au lieu d'une marque « fourni »).
- Hors chemins actuels : `aic-review` ne passe aucune de ces options, `aic-dev` passe toujours `--model` et le triple auteur complet.

## 2026-11-30 — Réserves levées (v1.26.1)

- `--author-effort` seul ne bloque plus le modèle auteur du niveau : indicateurs `AUTHOR_MODEL_SET` / `AUTHOR_EFFORT_SET` distincts de `AUTHOR_CANDIDATE_SET` (qui garde son rôle pour le mode qualifié).
- `--effort=none` explicite est conservé : marque `EFFORT_SET` posée à la lecture des arguments au lieu de tester la valeur.
- Tests : self et repli auteur avec `--author-effort` seul, `--effort=none` explicite ; les quatre échouent sur l'ancien script.

## 2026-11-30 — Mode qualifié et revues de vérification (v1.26.1)

- Mode qualifié : l'arrêt `modele-auteur-absent` teste `AUTHOR_MODEL_SET` ; `--author-effort` seul ne vaut plus modèle auteur (constat N1 de `review/2026-11-30-81710f47.md`). Changement de comportement noté au CHANGELOG 1.26.1.
- Décompte exact : six vérifications en échec sur l'ancien script, plus une qui réussissait déjà (modèle du niveau avec `--effort=none`).
- Test du mode qualifié isolé dans son propre fichier d'arguments, placé après la vérification « binaire absent sans modèle auteur » (constat N2 de `review/2026-11-30-a8998b95.md`).
- Rendu Copier non prouvé : copier absent de l'environnement ; réserve maintenue.

## 2026-11-30 — Réserve restante (v1.26.1)

- Revue `review/2026-11-30-3c00f966.md` : go avec réserves. N4 (minor, documentation) : la règle « Rappel auteur qualifié » de la fiche décrit encore `--author-model`/`--author-effort` comme déclencheurs ; le code exige désormais `--author-model` pour éviter l'arrêt `modele-auteur-absent`. À corriger au prochain passage sur la fiche. Rendu Copier toujours non prouvé (copier absent).

## 2026-11-30 — Réserves de la v1.26.1 levées

- N4 (documentation) levé : la règle « Rappel auteur qualifié » de la fiche décrit désormais le déclencheur réel (`--author-model` seul compte comme modèle auteur ; `--author-effort` seul ne fixe que l'effort ; modèle auteur pris du niveau hors mode qualifié).
- Rendu Copier prouvé, selon le retour de l'utilisateur : génération depuis l'étiquette `v1.26.1` (`copier copy --trust --defaults --vcs-ref=v1.26.1`), puis `check-shims.sh`, `doctor.sh` et les contrôles propres à la version, tous OK sur son poste. Non reproduit dans l'environnement cloud (copier absent).
- Étiquettes `v1.26.0` (94b4ada) et `v1.26.1` (24060f3) publiées depuis le poste de l'utilisateur.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/adverse-review.sh`, `template/.ai/scripts/adverse-review.sh.jinja`, `tests/unit/test-adverse-review.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-20 — contre-avis sur une décision (`--decision`), lot 1

- HANDOFF `quality/review-evidence-gate` → `core` : fait ici, la commande qui produit l'avis. Reste à `quality`, la
  vérification en signalant (lot 2) ; à `workflow`, l'étape dans le pilotage (lot 3). Le lot 4 (refus) est écarté.
- Fichiers : `adverse-review.sh`, `_lib.sh` (`decision_proposal`, `decision_fingerprint`, `decision_review_complete`),
  leurs miroirs, `test-adverse-review.sh`.
- Premier appel réel rejeté (`sortie-incomplete`) : Codex avait rendu un avis défavorable complet, puis le contrôle de
  fin de tour l'a relancé et son second message a pris la place de l'avis. Corrigé, puis rejoué sur le même dépôt, sans
  documentation encore écrite : accepté.
- Appel réel retenu : Codex `gpt-5.6-sol`, niveau `high`, 64 secondes, `défavorable`, `integrite=intacte`
  (`.docs/frames/2026-12-20-contre-avis-decisions-structurantes-D1-contre-avis.md`). Objection principale : s'arrêter au
  lot 1 et l'essayer sur des décisions ouvertes avant les lots 2 et 3. À traiter par le mainteneur.
- Retenu du premier avis : un avis remplacé ne laissait aucune trace ; ligne `previous_opinion:` ajoutée.
- Non vérifié : Linux, Windows et TFVC en réel ; relecteur Claude en réel pour ce mode.
- Revue croisée du lot (`review/2026-12-20-1b875f4c.md`, `blocked`), ronde unique : recherche de réutilisation consignée
  dans la fiche ; `--out` égal au fichier lu refusé ; texte hors format refusé au lieu d'être transmis, y compris une
  puce inconnue après les faits (même famille, non citée par la revue).
- Deuxième ronde, accordée par le pilote après `review/2026-12-20-4ba46521.md` (`blocked`) : fiche de capacité
  `core/aic-shell-decision-counter-opinion` créée, confirmée par le mainteneur (« Oui, la fiche », 2026-12-20) ; rubrique sans
  aucun mot refusée ; `AIC_DOC_GATE=off` limité au contre-avis, au lieu de tout appel Codex. Dix vérifications en échec
  avant correction (neuf dans `test-adverse-review.sh`, une dans `test-aic-dev-probe.sh`).
- Suivi, hors de ce lot : une revue de delta par Codex garde le défaut du second message quand la documentation manque.
- Dernière ronde, accordée par le pilote après `review/2026-12-20-e79a5012.md` (`blocked`) : un fichier de décision hors
  de `<docs_root>/pilots` et `<docs_root>/frames`, ou un lien, est refusé avant tout appel. Six chemins rouges avant
  correction ; registre et cadrage acceptés.
- Appel réel rejoué sur la version finale, même proposition : accepté par la validation durcie, `défavorable`, 63
  secondes. Le fichier déposé est ce second avis ; le premier y laisse sa ligne `previous_opinion:`.

## 2026-12-20 — Dépôt fiable de la preuve de relecture

- Trois défauts observés sur des lots réels, cause prouvée par lecture d'`adverse-review.sh` : l'écriture `{ en-tête ;
  cat revue } > "$OUT"` échouait sur un dossier `review/` absent et renvoyait vers la revue brute sans en-tête ; le texte
  du relecteur était recopié tel quel (chemins absolus de la copie de travail, blancs en fin de ligne, lignes vides
  finales).
- Corrigé dans le seul dépôt de la preuve, qui sert aussi le contre-avis : dossier `review/` créé seulement à côté
  d'une fiche existante ; preuve complète construite d'abord dans le répertoire temporaire et nommée si l'écriture
  échoue ; racine de la copie de travail (forme réelle, forme du répertoire courant) rendue relative ; blancs retirés.
  Un chemin personnel d'ailleurs n'est pas réécrit (le rendre relatif inventerait un fichier) : l'outil le signale.
- Test : 17 vérifications rouges sur l'outil d'avant (rejouées sur une copie), vertes après ; `test-adverse-review.sh`
  passe, ainsi que les tests des scripts appelants.
- Défaut ancien (second message qui écrase la revue de delta) non corrigé : même appel `codex exec -o` et même contrôle
  de fin de tour que le contre-avis, mais le relecteur simulé ne joue pas les contrôles de fin de tour de Codex ; le
  reproduire reviendrait à coder l'hypothèse. Manque : une revue de delta réelle par Codex sur une copie où la fiche du
  code modifié n'est pas à jour, avec le journal de l'appel.
- Mesure pour le pilote : `check-review-evidence.sh` refuse un verdict d'en-tête retouché seul
  (`verdict-contradictoire`), mais accepte une preuve dont l'en-tête et la ligne `VERDICT:` du corps ont été retouchés
  ensemble, et ne voit aucune retouche du texte.
- Relecture croisée (`review/2026-12-20-392a790f.md`, `blocked`), première ronde : frontières de la racine corrigées
  (URL préfixée corrompue, racine suivie d'un point laissée absolue ; quatre vérifications ajoutées, deux rouges avant
  correction) ; recherche de réutilisation consignée dans la fiche ; formulation du journal des versions corrigée. La
  sortie brute de Codex citait trois fois la racine absolue ; la preuve déposée n'en garde aucune et passe
  `git diff --cached --check` et `check-text-hygiene.sh` sans retouche.
- Seconde ronde (`review/2026-12-20-335f538f.md`, `blocked`) : constats laissés au pilote, sans correction (fiche de
  capacité dédiée, interdite à ce lot ; création du dossier `review/` à resserrer sous le dossier des fiches).
- Suite complète en régression sur `test-pipefail-early-reader` : le signalement d'un chemin personnel lisait la preuve
  par `grep -q` derrière un tube. Remplacé par `grep … >/dev/null`. Cette correction change le contenu relu : les deux
  preuves ci-dessus portent l'empreinte d'avant.
- Constat N2 de la seconde ronde, corrigé sur consigne du pilote : le dossier `review/` n'est créé qu'à l'endroit
  canonique `<racine des fiches>/<scope>/<id>/review/` (racine `AI_CONTEXT_FEATURES_DIR` sous `vcs_root`), à côté d'une
  fiche `<id>.md` existante, chemin réel vérifié. Trois refus ajoutés (`CHANGELOG/review/x.md`, remontée `..`, lien
  sortant) : neuf vérifications rouges avant correction, vertes après. N1 (fiche de capacité) en attente du mainteneur.
- Décision du mainteneur, 2026-12-20 (constat N1). Question du pilote : « J'ajoute une fiche de contrat neuve pour
  l'outil de relecture ? ». Réponse : « Oui, la fiche ». Fiche créée : `core/aic-shell-review-evidence-deposit`, clé
  `aic-shell/review-evidence-deposit` ; `depends_on` ajouté ici.

## 2026-12-22 — registre des relectures (trace)

- Changement porté par `core/aic-shell-review-evidence-deposit` (détail et HANDOFF dans son journal) : `adverse-review.sh`
  écrit une ligne au registre des relectures après chaque preuve de delta. Sélection du relecteur, verdict, repli,
  intégrité et ligne `ADVERSE_REVIEW:` inchangés.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- `adverse-review.sh` calcule ses empreintes sans exiger `shasum`, absent de Git Bash.
- test adapté à Git Bash, mêmes vérifications ailleurs : `test-adverse-review.sh`.
