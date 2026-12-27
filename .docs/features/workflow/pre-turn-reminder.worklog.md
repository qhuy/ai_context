
## 2026-10-06 — proposition aic-dev sans cockpit

- Le rappel propose désormais `aic-dev` même sans `debate.cockpit_path`, puisque la sonde directe remplace cette dépendance.
- Le budget et l'unicité de la ligne restent couverts par `test-pre-turn-reminder-compact.sh` et `test-debate-config.sh`.

## 2026-05-07 — freshness
- Impact indirect : `template/.ai/scripts/features-for-path.sh.jinja` étendu (ranking
  top-K + matcher path-aware). Le hook PreToolUse Claude bénéficie du ranking sans
  changement de contrat externe.
- Validation : smoke-test PASS, copier copy direct PASS.

## 2026-05-07 — freshness
- Impact direct : `template/.ai/scripts/features-for-path.sh.jinja` étendu pour appeler `context-relevance-log.sh inject` à la fin (livraison Phase 2 #3). Le hook PreToolUse Claude bénéficie du tracker sans changement de contrat externe.
- Validation associée : copier copy direct PASS, 8 cas test-context-relevance PASS.

## 2026-07-02 — R1 : reverse deps sorties du UserPromptSubmit

- Changement : `pre-turn-reminder.sh` et son miroir `.jinja` n'injectent plus la section « Dépendances inverses » à chaque prompt utilisateur.
- Justification : la baseline `measure-context-size.sh` montrait `5326 chars` dont `3285` de reverse deps. Cette section croît avec les arêtes du mesh et dominait le coût par tour.
- Contrat conservé : l'injection JIT par `features-for-path.sh --with-docs` charge toujours la fiche directe liée au path et ses `depends_on`.
- Cross-scope documenté : runtime dogfoodé (`core/dogfood-runtime-sync`), co-owner template focus (`core/graph-aware-injection`) et smoke E2E (`quality/smoke-test`).

## 2026-07-02 — R1 validation

- Preuve coût : `measure-context-size.sh` passe de `5326 chars` (`reverse_deps=3285`) à `2039 chars` (`reverse_deps=0`), soit `tokens~=(509..679)`.
- Preuve runtime/template : `check-dogfood-drift.sh` PASS après miroir `template/*.jinja`.
- Preuve comportement : `tests/smoke-test.sh` PASS ; l'étape `[10/28]` vérifie absence de reverse deps dans le reminder et injection JIT de la fiche directe + `depends_on`.

## 2026-07-02 — couverture incidente R2 ranking tracker

- Surface partagée : `template/.ai/scripts/features-for-path.sh.jinja`, utilisée par le hook PreToolUse complémentaire du reminder.
- Changement porté par `quality/features-for-path-ranking-and-matcher-correctness` : pénalité de ranking issue du tracker local.
- Impact contrat pre-turn : aucun changement du hook `UserPromptSubmit`; le JIT conserve l'injection fiches directes + `depends_on`.

## 2026-07-03 — done
- Intent : clôturer R1 `workflow/pre-turn-reminder`.
- Fichiers/surfaces : `.docs/features/workflow/pre-turn-reminder.md`, `.docs/features/workflow/pre-turn-reminder.worklog.md`.
- Décision : statut `done`; l'implémentation `db79921` a déjà retiré les dépendances inverses du hook par tour et le JIT `features-for-path.sh --with-docs` reste le report du graphe quand un path est connu.
- Validation : `bash .ai/scripts/measure-context-size.sh` → `reverse_deps chars=0`, total courant `1516 chars`, tokens estimés `(379..505)` ; `bash tests/smoke-test.sh` PASS dans le tour courant, incluant l'étape `[10/28]` reminder sans reverse deps + JIT `depends_on`.
- Next : aucune action immédiate ; passer à R2 côté `quality/features-for-path-ranking-and-matcher-correctness`.

## 2026-07-06 — couverture incidente (workflow/evidence-discipline)
- `template/.ai/reminder.md.jinja` (+ rendu racine) : hard rule « aucune supposition » ajoutée aux variantes FR et EN. Aucun changement du mécanisme d'injection. Reminder statique mesuré à 560 chars. Validation portée par `workflow/evidence-discipline`.

## 2026-07-08 — couverture audit strict
- Surface couverte touchée dans le delta d'audit strict : `template/.ai/scripts/features-for-path.sh.jinja`.
- Rattachement documentaire pour le gate `check-feature-freshness --staged --strict`; aucun nouveau changement du contrat propre de cette fiche.
- Validation : gate ship relancée avant commit.

## 2026-07-16 — HANDOFF classification des fiches
- Propriété directe de `pre-turn-reminder.sh` conservée ; `features-for-path.sh` est reclassé en dépendance partagée.
- Le reminder ne reconstruit plus l'index JSON parce qu'un index/log réservé est plus récent qu'une fiche canonique.
- Validation : test discriminant `feature_docs_newer_than`, suite unitaire et smoke PASS.

## 2026-07-24 — v1.0 / B9 : clés context.* réellement lues
- Chantier B9 du gel v1.0 (review Codex round 3) : `context.show_statuses` et `context.default_focus` étaient scaffoldées sans lecteur — impossible de les geler comme « clés actives » du contrat.
- Décision : implémenter plutôt que retirer. Le précédent v0.12 (placeholders `auto_transitions.*` retirés) visait des clés sans sémantique ; ici le comportement existe via env vars et `context.max_tokens_warn` de la même section est déjà lu. Coût mesuré : ~10 lignes en `yq` seul, pas de nouveau parseur YAML (hors moratoire bash).
- `_lib.sh:visible_statuses_jq()` (+ miroir) lit `context.show_statuses` ; `pre-turn-reminder.sh` (+ miroir) lit `context.default_focus`. Précédence : env var > config > défaut. Garde : une liste vide retombe sur le défaut au lieu de masquer tout le mesh.
- Commentaires de `.ai/config.yml` (+ miroir) documentent la précédence pour le consommateur. Roadmap `PROJECT_STATE` passée de 🚧 à ✅.
- Validation : 7 assertions dans `tests/unit/test-context-config-keys.sh` (config appliquée, env var prioritaire, config absente, liste vide, clé absente, default_focus lu, env var focus prioritaire) — la lecture de `default_focus` est prouvée par le warn « focus ignoré » sur un scope inexistant, preuve discriminante. dogfood-drift + smoke complet PASS.

## 2026-08-07 — correction de mesure de l'ancre restitution
- Intent : remplacer l'estimation annoncée à ≤30 tokens par la mesure reproductible du delta réel.
- Fichiers/surfaces : fiche/worklog `workflow/pre-turn-reminder`; runtime reminder inchangé ; `tests/unit/test-context-config-keys.sh` rattaché à `touches:` (preuve B9 déjà documentée, auparavant orpheline).
- Décision : budget documenté à +146 caractères (`measure-context-size.sh` sur le repo source : statique 560 → 706), soit ~37–49 tokens/tour selon la formule du script. Le titre et le résumé reflètent le partage UserPromptSubmit Claude/Codex. (Valeurs 535→674/+139 de la première passe corrigées en review du 2026-08-08 : non reproductibles sur le repo source.)
- Validation (re-run review 2026-08-08) : `bash .ai/scripts/measure-context-size.sh` → statique 706, reverse_deps 0 ; `grep '^- Restitution' .ai/reminder.md | wc -c` → 146 ; smoke complet PASS.
- Next : réévaluer l'ancre seulement avec une preuve avant/après R1/R4.

## 2026-08-20 — impact core/feature-intent-retrieval

- L'inventaire affiche le titre de chaque feature visible (`- <id> (<status>) — <titre>`) au lieu
  du seul `id(status)` : la reconnaissance ne repose plus sur la proximité lexicale d'un id.
- La ligne de features masquées pointe vers `features-search.sh`, seul moyen d'atteindre les
  fiches `done` qui portent la connaissance capitalisée.
- Coût re-mesuré (`jq` sur `.ai/.feature-index.json`, 67 fiches) : inventaire 88 → 192 caractères
  pour les 2 features visibles ; 1989 → 6116 avec `AI_CONTEXT_SHOW_ALL_STATUS=1`, soit ~62
  caractères par feature affichée. `measure-context-size` total : 1368 caractères.

## 2026-08-25 — HANDOFF core/feature-intent-retrieval : rappel compact

- Sans focus, l'inventaire affiche au plus 20 ids/status groupés par scope et masque les titres ; la
  recherche intentionnelle est prescrite pour le reste.
- Avec focus explicite, le format détaillé et les titres restent disponibles sur la sélection
  graphe. La taille focalisée peut dépasser le rappel global compact : coût volontaire et local.
- La fraîcheur utilise le manifeste/snapshot strict et ignore l'ancien index si le rebuild échoue.
- Validation dédiée : `test-pre-turn-reminder-compact.sh` sur 100 fiches, puis smoke big-mesh.

## 2026-08-26 — HANDOFF core/feature-intent-retrieval : représentation équilibrée

- Fait : sans focus, le reminder trie scope/id, groupe par scope, puis sélectionne une fiche par
  groupe et par rang jusqu'à la limite globale de 20. Le rendu reste regroupé et compact ; le focus
  explicite conserve sa sélection graphe et ses titres.
- Vérifié : fixture `32 back / 57 front / 4 product / 7 security` — exactement 20 ids affichés,
  répartis `6 / 5 / 4 / 5`, les quatre scopes présents, résultat identique sur deux appels et 80
  omissions signalées. Taille globale mesurée : `1575` caractères.
- Risque restant : un scope épuisé cède naturellement ses tours aux scopes plus grands ; le quota
  n'est donc pas égal à la fin, mais chaque petit scope est intégralement représenté avant cela.
- Next : conserver cette preuve dans le gate du patch v1.1.3 ; aucun changement consommateur avant
  publication et confirmation.

## 2026-09-07 — couverture incidente (workflow/agent-behavior)

- L'ancre de restitution de `.ai/reminder.md` et de son template rappelle une réponse adaptée, sans clôture ni suite forcées.
- Le script d'injection, la sélection des features et les limites du reminder ne changent pas. Mesures et rendu suivis dans `workflow/agent-behavior`.

## 2026-09-12 — couverture incidente (item C3, registre coût d'exécution)

- La hard rule « Pas de full diffs. Pas de `grep -r`. » est étendue au bornage des sorties de commande avant lecture, runtime et miroir template. Le canal d'injection, son format et ses hooks sont inchangés.
- Coût re-mesuré après édition : 1606 → 1739 caractères par tour (`measure-context-size.sh`), plafond du smoke (5000) respecté.

## 2026-10-04 — couverture incidente (workflow/aic-dev-skill)

Le reminder gagne une ligne de nudge `aic-dev`, émise seulement quand `debate.cockpit_path` (ou `AI_CONTEXT_DEBATE_COCKPIT`) est configuré : lecture de config par `project_config_scalar`, aucun appel `vcs_*`, aucune lecture de stdin, erreur de lecture ignorée. L'inventaire, le focus et le plafond de 20 fiches ne changent pas ; budget tenu (`test-pre-turn-reminder-compact.sh` mesure le reminder avec le nudge, < 3500 caractères). Détail : `workflow/aic-dev-skill`.

## 2026-11-22 — dédup du rappel active par défaut, Claude et Codex

- Décision (arbitrage humain) : `context.reminder_session_dedup` passe à `true`. Le défaut `false` attendait l'arbitrage de Huy (cadrage `.docs/frames/2026-11-17-allegement-cout-contexte.md`, point 1 des décisions) ; le plan de reprise d'ecc validé par Huy le 2026-11-22 (« go en autopilot ») tranche pour `true`. Repli : `false` dans `.ai/config.yml` (clé lue par `read_config` dans ce fichier seulement) ou `AI_CONTEXT_REMINDER_SESSION_DEDUP=0`.
- Codex : le hook lisait `session_id` seulement en `--format=json`, donc jamais sous Codex (`.codex/hooks.json` appelle `--format=text`). Preuve que Codex fournit l'identité : schéma `user-prompt-submit.command.input` embarqué dans codex-cli 0.154.0, `session_id` et `transcript_path` dans `required`. Lecture désormais faite hors terminal dans les deux formats.
- Garde-fou de taille sous Codex : inerte. `session_context_tokens` attend le format de journal Claude ; sur un journal Codex réel (`rollout-*.jsonl`), il rend 0, donc aucune alerte, ni vraie ni fausse.
- `measure-context-size.sh` appelle le rappel avec `</dev/null` : la mesure ne consomme plus un stdin hérité.
- Mesures : latence du hook en `--format=text` avec JSON ≈ 0,1 s (3 essais) ; tests `test-pre-turn-reminder-session.sh` (deux cas ajoutés : Codex en texte, défaut actif), `test-pre-turn-reminder-compact.sh`, `test-context-config-keys.sh`, `test-surface-manifest.sh` verts.

## 2026-11-22 — invariant de lecture seule et migration

- Invariant corrigé : le hook écrit aussi l'état local de session sous `.ai/.session-injected-docs/<session>/` (`pre-turn.state`, `ctx-band`), en silence et seulement avec une identité de session (réserve N2 de la 3e relecture Codex).
- `MIGRATION.md` : section de la version suivante (rappel court après `copier update`, repli `context.reminder_session_dedup: false` dans `.ai/config.yml`).
- 4e relecture Codex (`review/2026-11-22-12144fd5.md`) : go avec réserves ; les quatre constats précédents sont levés. Réserve N3 traitée : espaces de fin de ligne retirés des deux preuves (`base:`, `head:`). Tests : `UNIT_TESTS: ok total=101 passed=101 failed=0`.

## 2026-11-23 — gate proportionnée (`quality/allegement-regles-fin-de-tache`, lot 4, surface traversée)

- `.ai/reminder.md` et `template/.ai/reminder.md.jinja` (français et anglais) : « Modification vérifiée » = gate sans suite complète ; « Prêt à livrer » = validation complète, suite complète comprise. Rappel rendu : 1 973 → 2 035 octets (`wc -c`). Expérience accordée par Huy le 2026-11-23 (« lance le lot 4 après la fusion ») : « Modification vérifiée » ne lance plus la suite complète, « Prêt à livrer » la garde. Détail, retour en arrière et protocole de mesure dans la fiche porteuse.

## 2026-11-24 — liste de la gate proportionnée réduite (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Décision de Huy du 2026-11-24 après la mesure du lot 4 (« go, on garde et on réduit la liste ») : en « Modification vérifiée », la gate ne demande plus à l'agent que les tests du périmètre touché et la décision d'impact doc ; les autres protections sont nommées avec ce qui les garantit, et `aic-ship` lance désormais `check-dogfood-drift.sh` et `check-text-hygiene.sh` dans le dépôt source. Rappel de tour (français et anglais, gabarit compris) : « gate proportionnée (tests du périmètre), sans suite complète » ; 2 035 → 2 074 octets. Détail : fiche porteuse, section Lot 4b.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-context-config-keys.sh`, `tests/unit/test-pre-turn-reminder-compact.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-26 — rappel sans le module contrats

- Le rappel de tour ne renvoie aux contrats d'agent que si leur module est installé ; avec tous les modules, son texte est inchangé (`core/noyau-et-modules`).

## 2026-12-26 — rappel sans le module lots

- La ligne « Lot cadré […] : proposer « Exécution : aic-dev » » n'est émise que si le module `lots` est installé : le noyau
  seul n'est plus poussé à chaque tour vers un outil absent. Lecture de `.ai/modules.tsv` par `module_installed`, sans
  sous-processus. Texte inchangé avec tous les modules (`core/noyau-et-modules`).
- Sans `_vcs.sh` (dépôt d'essai réduit), `module_installed` est inconnue : le module vaut alors installé et la ligne reste.
- L'alerte de session longue ne cite `.ai/workflows/feature-handoff.md` que si le module `procedures` est installé.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- tests adaptés à Git Bash, mêmes vérifications ailleurs : `test-context-config-keys.sh`, `test-pre-turn-reminder-session.sh`.

## 2026-12-27 — démarrer et répondre plus court

- (porteur `workflow/agent-behavior`) rappel de tour réduit de neuf lignes à sept, en français et en anglais ; la fiche avant `feat:` reste dans l'index et AGENTS.md.
