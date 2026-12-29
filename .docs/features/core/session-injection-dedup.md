---
id: session-injection-dedup
scope: core
title: Dédup par session du corps des fiches injectées en hook
keywords:
  - coût du contexte injecté
  - doublon d'injection de fiches
  - budget de tokens des hooks
  - réinjection répétée par session
status: active
type: feature
description: "Le corps d'une fiche n'est injecté qu'une fois par session ; les appels suivants n'émettent qu'un rappel court."
depends_on:
  - core/feature-mesh
  - core/feature-index-cache
  - core/aic-shell-detached-index-refresh
touches:
  - .ai/scripts/features-for-path.sh
  - template/.ai/scripts/features-for-path.sh.jinja
  - tests/unit/test-features-for-path-session-dedup.sh
  - tests/unit/test-features-for-path-hook-output-cap.sh
  - .docs/features/core/session-injection-dedup.md
  - .docs/features/core/session-injection-dedup.worklog.md
touches_shared:
  - .ai/.gitignore
  - template/.ai/.gitignore
  - .ai/scripts/dogfood-runtime-lib.sh
product: {}
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
progress:
  phase: review
  step: "déduplication fondée sur le contenu : mémoire du dernier extrait injecté, comparaison du début de la fiche, décision sous verrou par fiche et par session ; tests verts (budgets, modification à date égale, fiche raccourcie, simultanéité, verrous orphelins)"
  blockers: []
  resume_hint: "Déduplication par contenu livrée le 2026-10-17 (lot dédié après la reprise du travail Codex). Vérifier en usage réel qu'aucune fiche modifiée n'est tenue pour vue ; latence re-mesurée équivalente (331/460 ms)."
  updated: 2026-10-17
---

# Dédup par session du corps des fiches injectées en hook

## Résumé

En hook `PreToolUse`, `features-for-path.sh` réinjectait le corps entier des mêmes fiches à chaque édition d'un path couvert. Cette feature mémorise par `(session_id, fiche)` le dernier extrait injecté (marqueur daté `(session_id, fiche, mtime)` jusqu'au 2026-10-17) : le corps part une seule fois par session, les appels suivants n'émettent qu'un rappel court avec le chemin de la fiche.

## Objectif

La déduplication existante (`seen_feature_key`) ne vaut qu'à l'intérieur d'un seul appel du script. Il n'existait aucune mémoire entre appels d'une même session, donc chaque édition repayait l'intégralité des fiches concernées.

Mesure sur la session `670708a8` (2529 tours) : 248 injections de fiches pour seulement 48 payloads distincts, soit ~87 % de duplication. Chaque doublon reste résident dans le contexte et est relu à chaque tour suivant, ce qui en fait le premier poste de coût de la session.

## Périmètre

### Inclus

- Un état volatile par session sous `.ai/.session-injected-docs/<session_id>/`, un fichier par fiche contenant le dernier extrait réellement injecté (avant le 2026-10-17 : un marqueur vide par `(fiche, mtime)`).
- La lecture de `session_id` depuis le JSON stdin du hook `PreToolUse`.
- Le remplacement du corps par un rappel court (`clé`, chemin, « déjà injectée plus haut dans cette session ») quand la mémoire de la session est validée par le contenu : le texte utile de la fiche (état, reprise, Résumé, Invariants, Décisions, puis le reste du corps, sans le frontmatter) commence toujours par l'extrait mémorisé et l'extrait courant en est un préfixe ; la simple existence du fichier d'état ne suffit pas.
- La réinjection automatique quand le contenu déjà injecté change : le fichier ne commence plus exactement par l'extrait mémorisé (modification ou troncature, quelle que soit la date), ou l'extrait demandé est plus long que la mémoire.
- La purge best-effort des dossiers de sessions mortes (> 2 jours), au premier appel de chaque session.
- L'opt-out `AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0`.

### Hors périmètre

- Le mode CLI (`--with-docs`) : sans `session_id`, la dédup est inactive et le corps reste complet. C'est ce que consomment les skills `aic-pilot` et `aic-review` (`.agents/skills/*/workflow.md`), qui gardent donc des fiches entières.
- Les hooks Codex : le seul câblage en hook du script est `PreToolUse` dans `.claude/settings.json` ; `.codex/` ne l'appelle pas.
- Le ranking et le matcher de `features-for-path.sh` : inchangés, portés par `quality/features-for-path-ranking-and-matcher-correctness`.
- La liste des features concernées (bloc `⚠️ Features concernées`) : toujours injectée en entier, elle est courte et sert d'ancrage.
- Le tracker de pertinence : les évènements `inject` restent loggés à l'identique, la feature reste comptée comme injectée.
- `pre-turn-reminder.sh` et `AI_CONTEXT_FOCUS` : autre mécanisme, porté par `core/graph-aware-injection`.

## Invariants

- Le corps d'une fiche donnée n'est injecté qu'une fois par `session_id`, tant que la fiche n'est pas modifiée.
- Une fiche modifiée dans sa partie déjà injectée, ou raccourcie, est réinjectée dans la même session, même à date et taille égales ; un simple changement de date sans modification du contenu ne la réinjecte pas.
- Un extrait plus court (budget réduit) dont le contenu est un préfixe de la mémoire, sur un fichier inchangé, est déjà vu ; la mémoire n'est jamais remplacée par un extrait plus court qu'elle couvre.
- Deux sessions différentes ne partagent jamais d'état.
- Un `session_id` littéral `.` ou `..` reste un composant ordinaire sous `.session-injected-docs` : il ne peut ni fusionner avec la racine d'état ni remonter dans `.ai/`.
- Une fiche dédupliquée reste visible en sortie : jamais de disparition silencieuse, toujours chemin + invitation à relire.
- Sans `session_id` (mode CLI), le comportement historique est strictement conservé.
- Tout échec de l'état (dossier non créable, non inscriptible, illisible) retombe silencieusement sur l'injection complète, sans erreur et sans `exit` non nul.
- Les bornes existantes restent actives : `AI_CONTEXT_INJECT_FEATURE_DOCS`, `AI_CONTEXT_FEATURE_DOC_MAX_CHARS`, `AI_CONTEXT_FEATURE_DOC_PER_DOC_CHARS`. Seule exception, depuis le 2026-12-09 : en mode hook, le budget total est en plus plafonné (invariant suivant).
- En mode hook, la sortie entière (en-tête, liste des fiches et contexte injecté) reste sous 9 500 octets, quel que soit `AI_CONTEXT_FEATURE_DOC_MAX_CHARS` : au-delà de 10 000 caractères, Claude Code remplace la sortie d'un hook par un aperçu de 2 Ko, et une fiche mémorisée comme injectée n'aurait pas été reçue. Le mode CLI garde le budget configuré.

## Décisions

- **État sous `.ai/` plutôt que `${TMPDIR}`** : aligné sur la convention déjà en place pour les états volatils de session (`.session-edits.log`, `.context-relevance.jsonl`), gitignoré, et naturellement isolé par worktree. Débogable, contrairement à un chemin temporaire opaque.
- ~~**Un fichier marqueur par fiche plutôt qu'un log unique**~~ remplacé le 2026-10-17 : un fichier d'état par fiche et par session contient le dernier extrait injecté ; la décision « corps ou rappel » et l'écriture se font sous un verrou par fiche, l'écriture par fichier temporaire puis `mv`.
- **Verrou local plutôt que le verrou commun (2026-10-17, `.ai/rules/utility-reuse.md`)** : recherche `rg -n 'mkdir "\$.*lock' .ai/scripts` et `features-search.sh -- verrou`. Candidats : `with_index_lock` (`.ai/scripts/_lib.sh:1383`, contrat de la fiche `quality/index-lock-contract`) et `with_context_relevance_lock` (`.ai/scripts/context-relevance-log.sh:10`, privé à son script) ; la recherche par intention renvoie aussi `core/feature-index-cache`, qui utilise le verrou commun pour l'index. Choix : **créer** `feature_seen_lock`, privé à `features-for-path.sh` (seul appelant, racine canonique `.ai/scripts`), car `with_index_lock` remplace puis efface le piège `EXIT` de l'appelant alors que ce crochet dépend de `trap cleanup_index_snapshot EXIT`, attend jusqu'à 3 secondes, soit toute la limite du crochet (`timeout: 3`), et verrouille un chemin global unique au lieu d'un verrou par session et par fiche. Généraliser une primitive commune sans piège serait l'étape suivante si un second appelant apparaît.
- ~~**`mtime` dans la clé du marqueur**~~ remplacé le 2026-10-17 par **la comparaison du contenu** : la date ne voyait ni une modification dans la même seconde ni un extrait tronqué par le budget, et réinjectait une fiche seulement touchée. Le fichier est relu sur la longueur de la mémoire (au plus `AI_CONTEXT_FEATURE_DOC_PER_DOC_CHARS` octets), ce qui coûte une lecture courte de plus par fiche déjà vue.
- **Verrou par fichier (2026-12-28)** : `feature_seen_lock` garde sa boucle d'attente mais prend le verrou avec `_aic_lock_take` de `_lib.sh`, car le `mkdir` d'Ubuntu 26.04 peut servir deux appels simultanés, et le corps partait alors deux fois.
- **Le budget libéré n'est pas contraint artificiellement** : quand une fiche déjà vue libère de la place, les fiches `depends_on` plus profondes peuvent enfin être injectées. Ce n'est pas une fuite : le volume total converge vers la taille du mesh atteignable (borné) au lieu de répéter le même payload. Mesuré : convergence en 3 appels, puis régime stable à un rappel court par fiche.
- **Le rappel reste actionnable** (chemin complet + « relis-la si la décision en dépend ») : après une compaction de contexte, le corps injecté plus haut peut avoir disparu ; l'agent doit pouvoir rouvrir la fiche seul.
- **Pas de TTL de réinjection** : ce serait un seuil arbitraire non mesuré. Le rappel actionnable couvre le cas de la compaction.
- **Dédup active par défaut**, opt-out explicite : le coût du doublon est mesuré et systématique, l'inverse serait de laisser la régression en place par défaut.

## Comportement attendu

Dans une session Claude, à chaque `Write`/`Edit`/`MultiEdit` sur un path couvert par des `touches:` :

- Premier appel touchant une fiche : corps injecté (borné comme avant), extrait mémorisé pour la session.
- Appels suivants : `--- <scope>/<id> (<chemin>) — fiche déjà injectée plus haut dans cette session ; relis-la si la décision en dépend ---`.
- Après modification de la fiche : corps réinjecté une fois, puis rappel court à nouveau.
- Nouvelle session : état vierge, corps réinjecté.

## Contrats

- Lit `.session_id` du payload `PreToolUse` (vérifié : le payload expose `session_id`, `transcript_path`, `cwd`, `prompt_id`, `hook_event_name`, `tool_name`, `tool_input`, `tool_use_id`).
- Écrit sous `.ai/.session-injected-docs/<session_id sanitisé>/<scope>_<id>.seen` — dernier extrait injecté, brut, gitignoré ; écrit sous verrou (`<…>.seen.lock`, répertoire créé atomiquement) puis par fichier temporaire et `mv`. Sans verrou obtenu après environ une seconde, la mémoire n'est pas modifiée.
- `session_id` et clés sont sanitisés (`[:alnum:]._-`, tronqués à 120 caractères) avant usage comme chemin. Les résultats réservés `.` et `..` sont préfixés par `_` avant toute construction de chemin.
- Nouvelle borne documentée en tête de script : `AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0`.
- `.ai/.session-injected-docs` est déclaré volatile dans `dogfood-runtime-lib.sh` (exclusion rsync + `dogfood_is_ai_runtime_extra_ignored`), sinon `check-dogfood-drift.sh` le signale en `extra-runtime`.

## Validation

Couvert par `tests/unit/test-features-for-path-session-dedup.sh` :

- premier appel = corps, second appel = rappel court ;
- session différente = corps réinjecté ;
- contenu modifié ou raccourci dans la partie injectée = corps réinjecté, puis rappel à nouveau ; date seule changée = rappel ; extrait plus court sur fichier inchangé = rappel ; extrait plus long = réinjecté ;
- `AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0` = injection complète ;
- mode CLI `--with-docs` = jamais dédupliqué, stable sur deux appels ;
- état non inscriptible = fallback injection complète, sans erreur.
- sessions littérales `.` et `..` = états distincts confinés sous `.session-injected-docs`, sans état à sa racine ni dans `.ai/`.
- appels simultanés de même budget dans une session neuve = un seul corps, un rappel, deux succès ;
- appels simultanés de budgets différents, une session neuve par course = l'appel complet injecte tout, l'appel court donne son corps ou un rappel, la mémoire finit égale à l'extrait complet, aucun verrou résiduel ;
- verrou orphelin ancien = repris, injection et mémoire normales ; verrou impossible à retirer = injection complète en temps borné.
- verrou récent tenu par un autre appel = injection complète, mémoire non écrite, verrou laissé à son détenteur (cas déterministe : il échoue à chaque exécution si le verrou n'est plus respecté).

Gain mesuré sur `.ai/scripts/features-for-path.sh` (7 fiches dans la clôture `depends_on`), taille du `additionalContext` du hook :

| appel | avec dédup | sans dédup (opt-out) |
|---|---|---|
| 1 | 10648 | 10648 |
| 2 | 10590 | 10648 |
| 3 | 4895 | 10648 |
| 4 | 1846 | 10648 |

Régime stable : 1846 contre 10648 caractères, soit **−82,7 % par appel**, atteint au 4ᵉ appel.

Latence du hook (le câblage `.claude/settings.json` impose un `timeout: 3` secondes) : 306 à 364 ms avec dédup contre 266 ms sans, soit +40 à +100 ms pour les `stat`/`tr`/`cut` supplémentaires. Large marge sous la borne.

Re-mesure du 2026-10-17 après passage à la comparaison par contenu, sur ce dépôt, appel `PreToolUse` sur `.ai/scripts/features-for-path.sh`, médianes de cinq séries de quatre appels : premier appel 340 ms avant, 331 ms après ; appels suivants 475 ms avant, 460 ms après. Différence non significative ; la lecture courte du début de la fiche et le verrou ne se voient pas.

## Risques

- **Compaction de contexte** : si le contexte est compacté après l'injection du corps, la mémoire de session survit alors que le corps a disparu ; l'agent ne reçoit plus qu'un rappel. Mitigé par un rappel actionnable (chemin + consigne de relecture), pas supprimé. Le hook ne reçoit aucun signal de compaction.
- **Transitoire de 3 appels** : le budget libéré est d'abord consommé par les fiches `depends_on` profondes avant que la sortie ne s'effondre. Comportement mesuré et borné, pas un état permanent.
- **Sémantique du tracker de pertinence** : une fiche « injectée » peut désormais n'être qu'un rappel. Les évènements `inject` sont volontairement inchangés pour ne pas déplacer le ranking ; à revoir si les pénalités deviennent bruitées.
- À revalider sur une vraie session longue : le gain publié ici est mesuré sur des appels répétés sur un seul path. Sur une session multi-paths, chaque nouveau path apporte ses propres fiches de tête, donc la convergence sera plus lente que les 3 appels mesurés.

**Échéance de relecture : 2026-09-03** (la fiche ressort en `STALE` d'elle-même via `resume-features.sh`, seuil `stale_after_days` par défaut à 14 jours). Critère de passage `review` → `done` :

1. re-mesurer le régime stable sur une session longue multi-paths, défaut contre `AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0` ;
2. si le gain tient et qu'aucune perte de corps après compaction n'a gêné le travail → `done` ;
3. sinon documenter le cas observé dans le worklog et arbitrer un TTL de réinjection (explicitement écarté à la livraison faute de seuil mesuré).

## Cross-refs

- `core/feature-mesh` : source des `touches:`/`depends_on` qui déterminent les fiches candidates.
- `core/feature-index-cache` : l'index `.ai/.feature-index.json` d'où sont résolus chemin et dépendances.
- `core/graph-aware-injection` : autre levier de réduction d'injection (`AI_CONTEXT_FOCUS`), appliqué à `pre-turn-reminder.sh`. Complémentaire, aucun recouvrement de variable.
- `quality/features-for-path-ranking-and-matcher-correctness` : couvre le ranking et le matcher du même script ; contrat non modifié ici.
- `quality/context-relevance-tracker` : consomme les évènements `inject` de ce script.
- `core/dogfood-runtime-sync` : impose le miroir `template/*.jinja` et l'exclusion du nouvel état volatile.

## Historique / décisions

- 2026-12-09 : correction — la sortie du hook dépassait le seuil de Claude Code. Cause prouvée sur les sessions du 23 novembre au 9 décembre : le budget de 10 000 octets ne couvrait que le contexte injecté, pas l'en-tête ni la liste des fiches, et Claude Code remplace par un aperçu de 2 Ko toute sortie de hook de plus de 10 000 caractères (9 999 passent, 10 001 sont remplacés). 58 injections sur 115 arrivaient tronquées, et environ 584 rappels « fiche déjà injectée » sur 705 visaient une fiche jamais reçue. Remède : en mode hook, le budget des fiches est ramené à la place restante sous `hook_output_cap` (9 500 octets) ; mode CLI inchangé. Aucun autre hook du projet n'a été tronqué sur la période. Test : `tests/unit/test-features-for-path-hook-output-cap.sh` (échec avant correction à 10 173 octets, 7 cas verts après). Limite : les mémoires écrites avant la correction restent fausses dans les sessions déjà ouvertes.
- 2026-11-17 : `sanitize_state_token` déplacée de `features-for-path.sh` vers `_lib.sh` (réutilisée par `session_state_dir` pour le rappel par tour, voir `workflow/pre-turn-reminder`) ; comportement inchangé, 32 cas du test de dédup verts.
- 2026-09-22 : re-mesure multi-chemins à l'échéance de relecture — −49,4 % (12 éditions, 9 chemins), contre −82,7 % par appel sur chemin répété ; rampe des trois premiers appels expliquée par la clôture `depends_on` (63 % de fiches `done`) ; 2/35 sessions atteignent l'auto-compact, aucun cas de gêne remonté, décision « pas de TTL » maintenue. Détail dans le worklog.
- 2026-08-21 : correction pré-release Linux — GNU `stat -f %m` réussissait en renvoyant un rapport de système de fichiers, donc le marqueur de dédup ne changeait pas après édition d'une fiche et empêchait sa réinjection. Les deux lectures d'horodatage essaient désormais la forme GNU `stat -c %Y` avant le fallback BSD/macOS ; le miroir Copier est aligné.
- 2026-08-21 : durcissement du composant de chemin après audit pré-tag. La whitelist autorisait littéralement `.` et `..` ; le second résolvait le dossier de session vers `.ai/`. Les deux valeurs réservées sont désormais préfixées par `_`, sans changer les tokens ordinaires ni le format des marqueurs existants.
- 2026-08-20 : création. Mesure d'origine : 46,3 % du coût de la session `670708a8` en reminders/hooks, dont ~404 500 tokens de pur doublon d'injection de fiches (87 % de duplication sur 248 injections). Dédup par `(session_id, fiche, mtime)` livrée, gain re-mesuré −82,7 % par appel en régime stable.
- 2026-10-17 (lot dédié, après la reprise du travail Codex) : déduplication fondée sur le contenu. Une première version par empreinte (Codex) puis par préfixe (Claude) n'avait pas convergé en revue : fiche raccourcie tenue pour vue, appels simultanés. Règle retenue : déjà vu si le fichier commence toujours exactement par l'extrait mémorisé et si l'extrait demandé en est un préfixe ; écriture sous verrou, jamais d'extrait plus court qui remplacerait une mémoire encore valide. Test étendu : budgets variables, modification à date et taille égales, fiche raccourcie, cinq paires d'appels simultanés.
- 2026-10-17 (réserves de la revue `181198ae`) : test concurrent à budgets différents renforcé (session neuve par course, codes retour et sorties vérifiés séparément, mémoire comparée octet par octet à l'extrait complet) ; une mutation qui retire le verrou le fait échouer 5 fois sur 6 ; un cas déterministe « verrou tenu » échoue à chaque exécution sous cette mutation (6 sur 6, cas isolé), réserve de la revue `c9d5c6b0` ; sa sortie est capturée sur sa propre ligne pour qu'un code retour non nul arrête le test (mutation « code 3 sans verrou » détectée, cas isolé), réserve de la revue `2b9b487e`. Contrat et validation alignés : la mémoire est validée par le contenu, plus de « marqueur ».
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, correctif des hooks qui dépassent leur délai) : `features-for-path.sh` (+ jinja) : reconstruction d'index détachée et bornée à 1 s ; logique de déduplication inchangée. Contrôles : `test-hook-index-bounded-refresh.sh`, mesure avant/après sur copie de bob-cadrage.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, relecture ciblée) : le hook n'utilise l'ancien index que s'il passe `feature_index_is_usable` (JSON conforme) ; sinon état « en cours de construction ». Logique de ce périmètre inchangée. Test : `test-hook-index-bounded-refresh.sh`.
- 2026-12-01 (traversée par `core/feature-index-cache`, finalisation v1.27.0) : la fixture qui fabrique l'index à la main y inscrit désormais l'empreinte du contenu des fiches (`mesh_digest`, calculée par `feature_mesh_digest_from_witness`), comme un build réussi ; sans elle, l'index serait jugé périmé et reconstruit par un script absent de la fixture.
- 2026-12-29 (traversée par `core/hooks-sans-sous-processus`, réponse avant le journal) : le journal de pertinence s'écrit après la réponse ; déduplication inchangée. `test-features-for-path-session-dedup.sh` et `test-features-for-path-hook-output-cap.sh` coupent ce journal, qui croiserait leur nettoyage.
- 2026-12-29 (traversée par `core/hooks-sans-sous-processus`, nettoyage sous Windows) : journal de pertinence coupé, le rappel ne lance plus rien après sa réponse ; `test-features-for-path-session-dedup.sh` ne pouvait pas effacer son dossier sous Windows. Déduplication inchangée.
