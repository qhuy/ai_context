---
id: pre-turn-reminder
scope: workflow
title: Injection contextuelle au début de chaque tour Claude/Codex
status: done
depends_on:
  - core/feature-index-cache
  - core/graph-aware-injection
  - core/aic-shell-detached-index-refresh
touches:
  - .ai/scripts/pre-turn-reminder.sh
  - template/.ai/scripts/pre-turn-reminder.sh.jinja
  - template/.ai/reminder.md.jinja
  - tests/unit/test-context-config-keys.sh
  - tests/unit/test-pre-turn-reminder-compact.sh
  - tests/unit/test-pre-turn-reminder-session.sh
  - .ai/scripts/measure-context-size.sh
  - template/.ai/scripts/measure-context-size.sh.jinja
touches_shared:
  - template/.ai/scripts/features-for-path.sh.jinja
progress:
  phase: done
  step: "inventaire global limité à 20 et équilibré par scope en round-robin"
  blockers: []
  resume_hint: "feature clôturée ; préserver la borne et la représentation multi-scope"
  updated: 2026-08-26
type: feature
keywords:
  - rappel n'affiche pas une feature
  - filtrer par statut actif
  - focus sur un scope précis
  - format de sortie JSON
  - langue du rappel selon commit_language
  - coût en tokens par prompt
  - fiches injectées via features-for-path.sh
---

# Pre-turn reminder

## Résumé

Hook `UserPromptSubmit` partagé par Claude et Codex qui injecte automatiquement le contexte juste-à-temps avant chaque prompt (règles, inventaire des features actives, `reminder.md`), complété côté Claude par `features-for-path.sh` en `PreToolUse` qui pousse les fiches concernées par le path édité et leurs `depends_on`. Objectif : que l'agent reçoive le bon contexte sans le deviner ni le recharger manuellement, sans charger tout le graphe à chaque tour.

## Objectif

À chaque prompt utilisateur Claude ou Codex doté des hooks projet, injecter automatiquement (`UserPromptSubmit`) le contexte global strictement utile : règles + inventaire des features actives + `reminder.md`. Le graphe détaillé reste juste-à-temps via `features-for-path.sh` côté Claude quand un path est connu.

## Périmètre

### Inclus

- Le hook `UserPromptSubmit` (`pre-turn-reminder.sh`) : assemblage règles + inventaire features `active` + `reminder.md`.
- L'injection `PreToolUse` (`features-for-path.sh`) : fiches directes liées au path édité + leurs `depends_on`, avec budget borné.
- Le filtrage par status, le focus (`AI_CONTEXT_FOCUS`), le format de sortie (`AI_CONTEXT_OUTPUT`) et l'i18n du `reminder.md` (FR/EN).

### Hors périmètre

- La construction et la mise en cache de l'index (portée par `core/feature-index-cache`).
- La logique de sélection par graphe / focus elle-même (portée par `core/graph-aware-injection`).
- La capture des éditions (`auto-worklog`) et la validation au commit (`git-hooks`).

## Comportement attendu

- Sortie : bloc texte injecté avant le prompt utilisateur.
- Filtrage : status `active` par défaut (override : `AI_CONTEXT_SHOW_ALL_STATUS=1`).
- Focus : `AI_CONTEXT_FOCUS=<scope|id>` réduit l'inventaire (cf. `graph-aware-injection`).
- Sans focus : les fiches visibles sont triées par scope/id puis sélectionnées en round-robin entre
  scopes, sous une limite globale de 20. Le rendu final reste regroupé par scope et sans titres.
- Format : texte ou JSON selon `AI_CONTEXT_OUTPUT` (couvert par smoke-test).
- i18n : reminder FR/EN selon `commit_language`.
- Avant écriture Claude : `features-for-path.sh` injecte les fiches directes liées au path + leurs `depends_on`, avec budget borné, sans gonfler le reminder par tour.
- Dédup par session (Claude et Codex) : le texte complet part au premier tour d'une session, puis une ligne courte de rappel ; texte complet à nouveau tous les `context.reminder_full_every` tours (10) ou dès qu'il change. L'identité de session vient du JSON reçu sur stdin, en `--format=json` (Claude) comme en `--format=text` (Codex). Sans identité (appel CLI, stdin terminal ou vide) : texte complet.
- L'alerte de taille de session demande de finir l'étape en cours puis la réponse par un prompt de reprise autonome ; si un processus de fond, un agent ou une relecture tourne encore, l'agent attend sa fin et rend le verdict avant ce prompt (exception de « Relais de session longue », `.ai/workflows/feature-handoff.md`). Jamais de changement de session sans accord.
- Garde-fou de taille (`context.session_warn_tokens`) : actif sous Claude ; inerte sous Codex, dont le journal n'a pas le format lu (`session_context_tokens` rend 0).

## Invariants

- L'injection reste read-only : aucun appel réseau, aucune écriture hors rebuild de l'index (détaché) si absent ou périmé et hors état local de session sous `.ai/.session-injected-docs/<session>/` (`pre-turn.state` pour la dédup, `ctx-band` pour le garde-fou de taille), écrit seulement quand une identité de session est reçue ; ces écritures échouent en silence sans bloquer le rappel.
- Seules les features `active` sont inventoriées par défaut (sauf override `AI_CONTEXT_SHOW_ALL_STATUS=1`).
- Le coût tokens par prompt reste borné : le `reminder.md` ne grossit pas avec le mesh, les reverse deps ne sont pas injectées à chaque tour, et `features-for-path.sh` respecte un budget plafonné (fiches directes + `depends_on` uniquement).
- La limite globale sans focus ne peut pas être consommée par le seul premier scope tant qu'un autre
  scope visible contient au moins une fiche.
- La langue du `reminder.md` suit `commit_language` (FR/EN), sans divergence entre les deux variantes.

## Contrats

- Latence cible : < 200 ms sur mesh < 100 features.
- Si index manquant : reconstruction détachée du hook (délai 5 s, jamais de build synchrone), état explicite « index en cours de construction » pour ce tour, inventaire injecté dès le tour suivant. Si l'index existe mais est périmé : ancien index utilisé pendant la reconstruction détachée.
- Aucun appel réseau.
- **Configuration `context.*` (contrat v1.0)** — précédence explicite, du plus fort au plus faible :
  - statuts visibles : `AI_CONTEXT_SHOW_ALL_STATUS=1` > `.ai/config.yml` `context.show_statuses` > défaut `[active, draft, "?"]`. Une liste vide est ignorée (retour au défaut) : la config ne peut pas masquer tout le mesh par accident.
  - focus : `--focus=<scope>` > `AI_CONTEXT_FOCUS` > `context.default_focus` > aucun focus.
  - seuil de warning : `context.max_tokens_warn` (0 = désactivé).
  - dédup du rappel : `AI_CONTEXT_REMINDER_SESSION_DEDUP` (0|1) > `.ai/config.yml` `context.reminder_session_dedup` > défaut `true` (depuis le 2026-11-22 ; `false` auparavant).
  Lecture via `yq` uniquement : sans `yq` ou sans clé, retour silencieux au défaut — aucun parseur YAML supplémentaire n'est introduit.

## Décisions

- Deux hooks distincts plutôt qu'un seul : `UserPromptSubmit` porte le contexte global (règles + inventaire), `PreToolUse` porte le contexte ciblé sur le path édité. Cela évite de tout charger à chaque prompt.
- `features-for-path.sh` est passé d'un simple **rappel de liste** à une **injection juste-à-temps bornée** des fiches concernées et de leurs dépendances, pour rester aligné sur la règle "contexte juste-à-temps" sans gonfler le reminder.
- Les dépendances inverses ne sont plus injectées par défaut dans `UserPromptSubmit` : elles dominaient le coût par tour et sont remplacées par l'injection JIT des fiches directes + `depends_on` dès qu'un path est connu.
- Le filtrage `active` est le défaut assumé ; voir tout le mesh est un opt-in explicite (`AI_CONTEXT_SHOW_ALL_STATUS`), et le défaut est surchargeable durablement par `context.show_statuses` depuis v1.0.
- Dédup du rappel active par défaut (arbitrage de Huy, 2026-11-22) : le rappel répété coûtait 2 947 caractères par tour court contre 290 en dédup (−81 % sur 140 tours, mesure du 2026-11-17) ; le texte complet revient tous les 10 tours et à chaque changement, ce qui garde les règles dures présentes.
- Le focus (`AI_CONTEXT_FOCUS`) délègue la réduction de l'inventaire à `graph-aware-injection` plutôt que de dupliquer la logique de graphe ici.
- Le round-robin porte sur une liste d'abord triée par scope puis par id : la représentation est
  équilibrée sans aléa, reproductible et indépendante de l'ordre du JSON d'entrée.

## Validation

- Smoke-test : couvre les deux formats de sortie (`AI_CONTEXT_OUTPUT` texte/JSON) du hook.
- Vérification manuelle du filtrage status (`active` par défaut vs `AI_CONTEXT_SHOW_ALL_STATUS=1`) et du focus (`AI_CONTEXT_FOCUS=<scope|id>`).
- Contrôle que `features-for-path.sh` injecte bien les fiches directes du path + leurs `depends_on` en `PreToolUse`, sans dépasser le budget.
- i18n : `reminder.md` rendu en FR et EN selon `commit_language`.
- Rebuild auto : suppression de l'index puis prompt → état explicite « en cours de construction » sous le délai du hook ; la reconstruction détachée publie l'index ; le prompt suivant injecte l'inventaire (`tests/unit/test-hook-index-bounded-refresh.sh`).
- Coût : `measure-context-size.sh` doit montrer `reverse_deps chars=0` par défaut.
- Dédup : `tests/unit/test-pre-turn-reminder-session.sh` couvre complet/court/complet, isolation des sessions, coupure par variable et par `context.reminder_session_dedup: false`, mode CLI, format texte de Codex et défaut actif.
- Relais après la fin des processus (2026-12-02) : `tests/unit/test-pre-turn-reminder-session.sh` vérifie la phrase de l'alerte et l'exception de `feature-handoff.md` et de son miroir.
- Compacité multi-scope : `tests/unit/test-pre-turn-reminder-compact.sh` construit
  `32 back / 57 front / 4 product / 7 security`, exige 20 fiches au total, les quatre scopes et la
  répartition déterministe `6 / 5 / 4 / 5`, puis vérifie le focus détaillé.

## Cross-refs

Première brique du flux invisible. Complétée par `features-for-path` en `PreToolUse`, puis `auto-worklog` (capture les éditions) et `git-hooks` (valide au commit).

## Historique / décisions

- 2026-12-25 (demande de Huy, « réparer les vérifications ») : une ligne signale les hooks Git livrés mais inactifs (`core.hooksPath` vide et aucun `commit-msg` installé), avec la commande d'activation. Cas constaté : chaque copie neuve d'une session distante. Le réglage n'est pas modifié à la place de l'utilisateur ; un autre gestionnaire de hooks n'est pas signalé. Aucun texte ajouté quand les hooks sont actifs. Test : `test-pre-turn-reminder-session.sh`.
- 2026-12-02 (demande de Huy, lot `workflow/agent-behavior` et `workflow/subagent-contract`) : l'alerte de taille de session ajoute qu'un processus de fond, un agent ou une relecture encore en cours se termine, avec son verdict, avant le prompt de reprise ; aligné sur l'exception de « Relais de session longue » ; `tests/unit/test-pre-turn-reminder-session.sh` vérifie la nouvelle phrase.
- 2026-11-22 : dédup du rappel active par défaut et étendue à Codex (`--format=text` lit aussi le JSON du hook ; codex-cli 0.154.0 exige `session_id` et `transcript_path` dans `user-prompt-submit.command.input`). Détail : worklog.
- 2026-11-17 (correction demandée par Huy) : l'alerte de taille ne renvoie plus à un « point d'arrêt naturel » ; elle demande de finir la réponse par un prompt de reprise autonome dans un bloc à copier (contenu dans `feature-handoff.md`, § Relais de session longue), renouvelé aux paliers suivants ; ouverture d'une session neuve seulement sur accord. Test : `tests/unit/test-pre-turn-reminder-session.sh`.
- 2026-11-17 : allègement du coût de session (cadrage `.docs/frames/2026-11-17-allegement-cout-contexte.md`). Le hook lit désormais `session_id` et `transcript_path` : (1) garde-fou de taille, une ligne d'alerte quand le contexte dépasse `context.session_warn_tokens` (250 000), puis par palier de 50 000 ; (2) dédup du rappel par tour, opt-in (`context.reminder_session_dedup`, défaut `false`) : texte complet au 1er tour puis tous les 10 tours, ligne courte entre-temps. Mesure : 2 947 → 290 caractères par tour court (−90 %), −81 % sur 140 tours. Test : `tests/unit/test-pre-turn-reminder-session.sh`. Défaut de la dédup à arbitrer par l'humain (retire un rappel répété, mission « maîtrise avant coût »).
- 2026-09-23 — Rappel par tour : la ligne « Restitution » intègre la règle de langage imposé (langue humaine simple et claire, sans exception) et la ligne « Transparence » s'étend à l'identité des sous-agents (emoji et poste), en français et en anglais dans `template/.ai/reminder.md.jinja` ; toujours 9 puces ; 1232 → 1464 octets (`wc -c`), 1185 → 1413 caractères (`wc -m` en locale UTF-8), `test-pre-turn-reminder-compact.sh` rc 0. Fond porté par `workflow/agent-behavior` et `workflow/subagent-contract`.
- 2026-08-26 — la tranche lexicographique globale de v1.1.2 pouvait réserver les 20 places au
  scope `back`. Elle est remplacée par une sélection round-robin déterministe avant regroupement :
  une fiche de chaque scope par tour, jusqu'à la limite. Sur la fixture 100 fiches répartie sur
  quatre scopes, le mode global reste compact à `1575` caractères.

- 2026-08-25 — l'inventaire sans focus est plafonné à 20 ids, groupé par scope et sans titres ;
  `test-pre-turn-reminder-compact.sh` verrouille la borne sur 100 fiches actives et conserve le
  détail des titres avec focus explicite. Correctif porté par `core/feature-intent-retrieval`.

- 2026-07-24 (v1.0, chantier B9 du gel P16) : **`context.show_statuses` et `context.default_focus` deviennent réellement lues**. Ces deux clés étaient scaffoldées dans `.ai/config.yml` depuis v0.10 sans aucun lecteur (`PROJECT_STATE` les listait en roadmap `🚧`) — la review Codex round 3 a relevé qu'on ne pouvait pas les geler dans le contrat v1.0 en les déclarant « actives ». Deux issues possibles : implémenter, ou retirer comme l'avait fait v0.12 pour `auto_transitions.implement_to_review`/`review_to_done`. **Implémentation retenue** : le précédent v0.12 concernait des clés sans sémantique définie (« informatif », aucune heuristique), alors qu'ici le comportement existe déjà via les env vars et que `context.max_tokens_warn` de la même section est déjà lu par `read_config`. Coût mesuré avant décision : ~10 lignes, lecture `yq` seule (aucun parseur YAML ajouté, donc hors moratoire bash). Précédence env var > config > défaut, avec garde sur la liste vide pour qu'une config ne puisse pas masquer tout le mesh. `tests/unit/test-context-config-keys.sh` (7 assertions) branché en `[0q3/28]`.
- v0.6 : filtre status active.
- v0.8 : i18n.
- v0.9 : graph-aware focus.
- 2026-05-03 : freshness documentaire rafraîchie après dogfood ; aucun changement de format ou de budget d'injection.
- 2026-05-03 : `features-for-path.sh` passe de rappel de liste à injection juste-à-temps bornée des fiches concernées et de leurs dépendances. Le reminder reste inchangé pour préserver le coût tokens par prompt.
- 2026-07-02 : R1 tokens — sortie des dépendances inverses du hook `UserPromptSubmit`. Le reminder global reste limité à règles + inventaire ; `features-for-path.sh --with-docs` conserve l'injection JIT des fiches directes et de leurs `depends_on`.
- 2026-07-03 : clôture DONE R1 ; `measure-context-size.sh` confirme `reverse_deps chars=0` et un budget estimé sous la cible.
- 2026-08-08 (diagnostic R3, Fix A) : la hard rule « Aucune supposition » du reminder est étendue de 50 caractères (FR + EN dans le miroir) — « un chiffre publié est re-mesuré, jamais recopié ». Le contrat détaillé reste dans `workflow/evidence-discipline` § « Chiffres publiés » ; le reminder ne porte que le rappel. Coût re-mesuré après l'édition (règle appliquée à elle-même) : voir le worklog.
- 2026-08-07 (chantier restitution, pilot `2026-08-07-retour-ux-restitution`) : le reminder gagne **une ligne d'ancre restitution** (fr + en dans le miroir template) — résultat d'abord, synthèse, données sourcées, clôture fait/vérifié/risques/suite, pointeur `.ai/agent/response-style.md`. Coût mesuré : +146 caractères statiques (`measure-context-size.sh` : 560 → 706), soit ~37–49 tokens/tour ; c'est la première extension du reminder depuis la décision « reminder inchangé » de 2026-05-03, révisée par ce chantier.
- 2026-09-08 (lot transparence, `workflow/agent-behavior`) : le reminder gagne une ligne « Transparence » (FR + EN dans le miroir) — annonce en une ligne du contexte chargé et des sous-agents lancés, écart règle/instruction annoncé, arbitré et tracé. Coût re-mesuré après l'édition : statique 904 → 1099 octets (`wc -c`), `measure-context-size.sh` 1411 → 1606 caractères par tour, estimation 401–535 tokens ; `test-pre-turn-reminder-compact.sh` PASS (1829 < 3500).
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.ai/reminder.md` (et miroirs du modèle) reformulés — la consigne ambiguë « Avant DONE » devient trois états de fin de tâche (Lecture terminée, Modification vérifiée, Prêt à livrer) ; contrat propre à cette fiche inchangé.
- 2026-10-17 (lot C0, reprise par Claude du travail Codex) : la ligne « Retrouver une fiche masquée » et le rappel du modèle emploient `features-search.sh -- <mots>`.
- 2026-10-18 (lot sources des réponses, `workflow/agent-behavior`) : la ligne « Transparence » (FR + EN dans le miroir) ajoute qu'une réponse fondée sur le projet porte une ligne « Sources : » (fiches, code, commandes réellement utilisés), en fin de réponse ou juste avant une fin imposée comme `VERDICT:` ; injection par tour 2 763 → 2 945 octets (+174 caractères UTF-8 sur `reminder.md`).
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, correctif des hooks qui dépassent leur délai) : `pre-turn-reminder.sh` (+ jinja) : reconstruction d'index détachée et bornée à 1 s, ancien index utilisé en attendant ; contenu du rappel inchangé. Contrôles : `test-hook-index-bounded-refresh.sh`, mesure avant/après sur copie de bob-cadrage.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, relecture ciblée) : le hook n'utilise l'ancien index que s'il passe `feature_index_is_usable` (JSON conforme) ; sinon état « en cours de construction ». Logique de ce périmètre inchangée. Test : `test-hook-index-bounded-refresh.sh`.
- 2026-12-19 (règles contradictoires, sujet 1, `docs/audit/2026-12-19-inventaire-regles.md`) : le rappel court et le rappel complet du modèle (FR + EN) disent « un scope par tâche » au lieu de « par tour », comme `AGENTS.md`, `.ai/index.md` et `GLOSSARY.md`. Aucun changement de mécanisme. Test : `test-pre-turn-reminder-session.sh`.
- 2026-12-25 (suite) : le hook installé est cherché là où Git le trouve (`git rev-parse --git-path`), car dans une copie de travail liée `.git` est un fichier : l'alerte y était fausse.
- 2026-12-25 (demande de Huy, « améliorer la détection des features ») : en hook, le rappel cite jusqu'à trois fiches proches de la demande (`context.prompt_candidates`, `0` pour couper). L'inventaire ne donne que des noms et s'arrête à vingt fiches actives ; une fiche close n'y figure jamais. Garde-fous : deux mots trouvés au moins, score minimal de 1,6 réglé sur l'historique de ce dépôt, une seule citation par session, silence pour une commande ou un message technique. Le texte est ajouté après la déduplication, qu'il ne casse donc pas. Test : `test-features-near.sh`.
- 2026-12-25 (fix, porteur `core/feature-intent-retrieval`) : sous Bash 3.2 (macOS), une `_features-near.sh` abîmée rendait le rappel vide avec le code 2 ; le fichier est chargé entre `set +e` et `set -e`, le rappel continue sans les fiches proches.
