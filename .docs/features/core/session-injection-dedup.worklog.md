# Worklog — core/session-injection-dedup

> Journal append-only. Ne jamais réécrire l'historique ; ajouter en bas.

## 2026-08-20 — création + livraison de la dédup par session

- **Constat d'origine** (analyse des transcripts, session `670708a8`, 2529 tours, 197M tokens effectifs) : le poste « reminders & hooks » pèse 46,3 % du coût total, devant les lectures de code. `features-for-path.sh`, câblé en `PreToolUse Write|Edit|MultiEdit`, produit 248 injections de fiches pour seulement **48 payloads distincts** (~87 % de duplication, ~404 500 tokens de doublon). Pire cas : un payload de 2 589 tokens réinjecté 70 fois.
- **Cause** : `seen_feature_key` (`.ai/scripts/features-for-path.sh:108`) ne déduplique qu'à l'intérieur d'un seul appel du script. Aucune mémoire entre appels d'une même session.
- **Vérification préalable de l'API hook** (aucune supposition) : `session_id` n'était utilisé nulle part dans le repo et non documenté. Capture d'un vrai payload `PreToolUse` en instrumentant temporairement le script puis en déclenchant un `Write` réel → le payload expose bien `session_id`, ainsi que `transcript_path`, `cwd`, `prompt_id`, `permission_mode`, `effort`, `hook_event_name`, `tool_name`, `tool_input`, `tool_use_id`. Script restauré à l'identique après capture (`diff` vérifié).
- **Recherche de couverture existante** : `core/graph-aware-injection` porte `AI_CONTEXT_FOCUS` sur `pre-turn-reminder.sh` (autre script, autre variable) ; `quality/features-for-path-ranking-and-matcher-correctness` porte le ranking et le matcher du même script, pas le budget d'injection. Aucune fiche ne couvrait la dédup inter-appels → nouvelle fiche `core/session-injection-dedup`.
- **Implémentation** : marqueur vide par `(session_id, scope/id, mtime)` sous `.ai/.session-injected-docs/<session>/`, aligné sur la convention des états volatils `.ai/.session-*` déjà gitignorés. Corps injecté une fois, puis rappel court actionnable. Purge best-effort des sessions > 2 jours au premier appel de chaque session. Opt-out `AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0`.
- **Effet de bord identifié à la première mesure** : l'appel 2 n'avait quasiment pas diminué (10648 → 10590 caractères) parce que le budget libéré par les rappels était immédiatement consommé par des fiches `depends_on` plus profondes, jamais injectées jusque-là. Vérifié que ce n'est pas une fuite mais un transitoire : la clôture atteignable s'épuise en 3 appels, puis la sortie s'effondre à 1846 caractères et y reste. Décision assumée de ne pas brider artificiellement le budget libéré (le volume total converge vers la taille du mesh atteignable au lieu de répéter le même payload).
- **Gain re-mesuré** (taille du `additionalContext`, path `.ai/scripts/features-for-path.sh`, 7 fiches dans la clôture) : avec dédup 10648 → 10590 → 4895 → 1846 ; sans dédup (opt-out) 10648 constant. Régime stable **−82,7 % par appel**.
- **Tests** : `tests/unit/test-features-for-path-session-dedup.sh` créé, 9 assertions vertes (corps puis rappel, isolation entre sessions, invalidation `mtime`, opt-out, mode CLI non dédupliqué et stable, état non inscriptible → fallback sans erreur).
- **Miroir template** : `template/.ai/scripts/features-for-path.sh.jinja` et `template/.ai/.gitignore` alignés (`diff` byte-identique pour le script ; aucune séquence hostile Jinja `{{`/`{%`/`{#` introduite, aucun `${#`).
- **Dogfood** : `.ai/.session-injected-docs` déclaré volatile dans `dogfood-runtime-lib.sh` (tableau `DOGFOOD_VOLATILE_AI_FILES` + `dogfood_is_ai_runtime_extra_ignored`), sinon `check-dogfood-drift.sh` remontait les marqueurs en `extra-runtime`. `check-dogfood-drift.sh` repasse ✅.
- **Risque restant** : après une compaction de contexte, le marqueur survit alors que le corps a disparu du contexte. Mitigé par un rappel actionnable (chemin + « relis-la si la décision en dépend »), pas supprimé — le hook ne reçoit aucun signal de compaction. Pas de TTL ajouté : ce serait un seuil arbitraire non mesuré.
- **Phase** : review. Prochaine étape : observer le comportement sur une vraie session longue et multi-paths, le gain publié étant mesuré sur des appels répétés sur un seul path.

## 2026-08-20 — échéance de relecture posée (2026-09-03)

- La feature reste en `phase: review` volontairement : le gain publié (−82,7 % en régime stable) est mesuré sur des appels répétés sur un **seul** path, pas sur une session longue multi-paths.
- Échéance adossée au mécanisme existant plutôt qu'à un rappel externe : `resume-features.sh` fait ressortir la fiche en `STALE` dès que `progress.updated` dépasse `stale_after_days` (défaut 14) — soit le **2026-09-03**. Aucun nouveau dispositif de suivi créé.
- Critère de passage `review` → `done` écrit dans `resume_hint` et dans la section Risques : (1) re-mesurer défaut contre `AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0` sur une session longue multi-paths ; (2) `done` si le gain tient et si aucune perte de corps après compaction n'a gêné ; (3) sinon documenter le cas et arbitrer un TTL de réinjection.

## 2026-08-21 — vocabulaire métier ajouté après retour d'usage

- La fiche avait été créée avant `core/feature-intent-retrieval`, puis retouchée après sa livraison sans renseigner `keywords` : la chronologie « première feature créée après » était inexacte, mais le trou d'adoption à la première touche réelle est confirmé.
- Ajout des formulations « coût du contexte », « doublon d'injection », « budget de tokens » et « réinjection répétée » afin que la fiche soit retrouvée sans connaître son id technique.
- Validation prévue : reconstruction de l'index puis recherche `coût contexte doublon budget tokens` ; la fiche doit sortir en tête.

## 2026-08-21 — durcissement des identifiants de session réservés

- Constat reproduit avant correction avec le sanitizer courant : `.` reste la racine
  `.ai/.session-injected-docs`, tandis que `..` se résout vers `.ai/`. Un marqueur de la session
  `..` peut donc sortir du répertoire d'état prévu.
- Décision : conserver la whitelist et la borne de 120 caractères, mais préfixer uniquement les
  résultats réservés `.` et `..` par `_`. Les identifiants ordinaires et leurs marqueurs existants
  ne changent pas.
- Régression ajoutée avant le correctif : les deux sessions doivent rester distinctes, se dédupliquer
  normalement, créer leurs sous-dossiers `_.` / `_..` et ne laisser aucun marqueur à la racine de
  `.session-injected-docs` ni dans `.ai/`.
- Validation prévue : test unitaire discriminant, syntaxe Bash 3.2, miroir Copier puis drift dogfood.

## 2026-08-21 — validation du confinement

- Le test enrichi échoue sur l'implémentation précédente avec
  `FAIL: sous-dossier attendu pour la session . absent`, après avoir prouvé que `.` et `..`
  réutilisent respectivement la racine d'état et `.ai/`.
- `sanitize_state_token` préfixe maintenant uniquement `.` et `..` ; runtime et miroir Jinja sont
  alignés. Les sessions produisent `_.` et `_..` sous `.session-injected-docs`.
- `bash tests/unit/test-features-for-path-session-dedup.sh` : PASS, dont les deux sessions
  distinctes, leur dédup, et l'absence de marqueur à la racine d'état ou dans `.ai/`.
- `bash -n` sur runtime, miroir et test, puis
  `tests/unit/test-features-for-path-relevance-ranking.sh` : PASS.
- Risque restant : aucun changement pour les identifiants ordinaires ; la re-mesure longue durée
  déjà planifiée au 2026-09-03 reste nécessaire avant de clore la feature entière.
- Next : drift dogfood et quality gate dans la clôture pré-tag.

## 2026-08-21 — invalidation mtime réparée sous GNU/Linux

- Constat discriminant dans la suite Ubuntu de la PR : après `touch` de la fiche, `test-features-for-path-session-dedup.sh` recevait encore le rappel court au lieu du corps.
- Cause : `stat -f %m` était essayé avant `stat -c %Y`. Sous GNU, cette commande réussit mais renvoie un rapport de système de fichiers stable ; la clé `(fiche, mtime)` ne variait donc jamais après modification.
- Correction : priorité à `stat -c %Y`, fallback `stat -f %m` pour BSD/macOS, dans la clé de dédup et dans la télémétrie `index_mtime`. Runtime et miroir Copier restent identiques.
- Validation prévue : test de dédup ciblé, ranking adjacent, shellcheck, drift dogfood, puis suite Ubuntu complète.

## 2026-08-25 — adaptation au manifeste de fraîcheur

- `features-for-path` utilise le helper strict de fraîcheur avant de snapshotter l'index. Le ranking
  et la déduplication par session restent inchangés.
- La fixture écrit le nouveau manifeste de chemins dans `.feature-index.checked` afin d'éviter un
  rebuild hors sujet ; `test-features-for-path-session-dedup.sh` PASS.

## 2026-09-22 — re-mesure multi-chemins (échéance de relecture du 2026-09-03)

- Protocole : 12 éditions simulées via le hook `PreToolUse` (payload JSON sur stdin, `session_id` dédié) sur 9 chemins distincts de `.ai/` (`features-for-path.sh`, `build-feature-index.sh`, `index.md`, `check-features.sh`, `pre-turn-reminder.sh`, `quality-gate.sh`, `features-search.sh`, trois chemins répétés), défaut vs `AI_CONTEXT_FEATURE_DOC_SESSION_DEDUP=0`.
- Résultat : OFF 132 192 caractères cumulés (~33 k tokens), ON 66 938 (~16,7 k) → **−49,4 %**. Par appel (ON) : 11157 11170 10882 4758 8147 2230 1578 1578 5865 5702 2230 1641.
- Lecture : le −82,7 % d'origine ne vaut que par appel sur un chemin répété. Les trois premiers appels paient plein tarif parce que le budget libéré par un rappel court est aussitôt rempli par les fiches suivantes de la clôture `depends_on` ; sur la clôture de `features-for-path.sh`, 63 % des caractères (83 750 / 133 402) sont des fiches `status: done`. Régime stable ≈ 1 600–2 200 caractères par édition.
- Compaction : 2 sessions sur 35 dans ce dépôt (9/157 côté bob-cadrage) atteignent l'auto-compact ; le transcript ne rétrécit pas, la compaction est appendue (`compact_boundary`) et des hooks natifs `PreCompact`/`PostCompact` existent. Aucun cas de gêne remonté ; la décision « pas de TTL » tient.
- Non traité : aplatir la rampe (pointeur plutôt que corps pour les `depends_on` en `done`) — gain limité aux trois premiers appels, hors périmètre sauf cas réel.
- HANDOFF core → workflow : cross-ref et historique de `workflow/agent-behavior` alignés sur la re-mesure ; ligne « Contexte affiché » du registre `2026-09-12-cout-execution-agents` réalignée sur son `active_question`.
- Portée de la mesure de compaction : **Claude Code uniquement**. Côté Codex (`~/.codex/sessions`, 647 sessions) : 339 (52 %) contiennent au moins une compaction (`type: compacted`, `replacement_history`), 490 au total, max 14 dans une session — là, c'est le régime, pas la queue. Codex n'a pas d'injection `PreToolUse`, donc aucun marqueur de dédup à réconcilier après compaction ; son levier est le prompt de compaction (`compact_prompt` / `experimental_compact_prompt_file`, override complet), hors de cette fiche.

## 2026-10-17 — Déduplication fondée sur le contenu

- Constat : la clé `mtime` ne voyait pas une modification dans la même seconde, tenait pour vu en entier un extrait tronqué par le budget, et réinjectait une fiche seulement touchée.
- Changement : mémoire du dernier extrait brut par fiche et par session ; comparaison du début du fichier sur la longueur de la mémoire ; verrou par répertoire et écriture atomique.
- Validation : `test-features-for-path-session-dedup.sh` (32 cas, trois répétitions vertes).
- Revue 7305c4b8 (go avec réserves) traitée : décision prise sous verrou (un seul corps pour deux appels simultanés), reprise d'un verrou de plus de 10 secondes, réinjections vérifiées par leur contenu, latence re-mesurée (331/460 ms contre 340/475 ms).
- Revue a1377b47 (bloquée) traitée : recherche de réutilisation du verrou consignée en Décisions (verrou commun écarté : il efface le piège `EXIT` du crochet et attend jusqu'à la limite de 3 s) ; test des appels simultanés vérifiant codes retour, un corps et un rappel ; ancienne décision « fichier marqueur » marquée remplacée.
- Revue 43842d12 (go avec réserves) traitée : un verrou ancien impossible à retirer n'entraîne plus de boucle infinie (les essais sont épuisés, injection complète) ; test dédié ; état de reprise de la fiche actualisé.

## 2026-11-17 — Allègement du coût de contexte

- Réutilisation : `sanitize_state_token` déplacée dans `_lib.sh` pour servir aussi le rappel par tour ; comportement de la dédup des fiches inchangé.
- Cadrage : `.docs/frames/2026-11-17-allegement-cout-contexte.md`.

## 2026-11-27 — traversée par workflow/knowledge-business-rule-links

- toute la sortie du contexte injecté respecte `AI_CONTEXT_FEATURE_DOC_MAX_CHARS` : introduction et note de troncature (retirées du budget au départ), en-tête de chaque fiche, lignes de règles de `--with-docs`, marqueur de troncature et rappel « fiche déjà injectée » (omis s'il ne tient plus) ; les règles qui ne tiennent pas sont remplacées par un marqueur « N règle(s) liée(s) non affichée(s) par budget ». Effet sur le rappel du hook : environ 210 octets de moins pour les extraits (introduction et note), et l'extrait d'une fiche en limite de budget raccourci de la taille de son en-tête. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec l'ancien script). La mémoire de dédup porte toujours sur l'extrait seul.

## 2026-12-09 — Sortie du hook ramenée sous le seuil de Claude Code

- Constat (67 sessions nées depuis le 2026-11-23) : 58 injections avec corps de fiche sur 115 remplacées par Claude Code par un aperçu de 2 Ko ; seuil mesuré à 10 000 caractères (plus grande sortie reçue entière : 9 999 ; plus petite remplacée : 10 001). Environ 584 rappels « fiche déjà injectée » sur 705 visaient une fiche restée hors de l'aperçu.
- Cause : `AI_CONTEXT_FEATURE_DOC_MAX_CHARS` (10 000 octets) bornait le contexte injecté seul ; l'en-tête et la liste des fiches s'y ajoutaient. La mémoire de session était écrite sans savoir que la sortie serait remplacée.
- Remède : en mode hook, budget ramené à la place restante sous `hook_output_cap` (9 500 octets, comptés en octets donc valables en caractères) ; mode CLI inchangé ; miroir jinja identique.
- Défauts semblables cherchés : aucun autre hook du projet tronqué sur la période (rappel par tour, incitation à consolider, contrôle avant commit, séquence de fin). Risque voisin non observé : le rappel par tour en mode focus n'a pas de borne sous ce seuil.
- Contrôles : `test-features-for-path-hook-output-cap.sh` (échec avant correction à 10 173 octets, vert après), `test-features-for-path-session-dedup.sh`, `test-features-for-path-relevance-ranking.sh`, `test-context-relevance.sh`, `test-knowledge-neighbor-repos.sh`, `test-hook-index-bounded-refresh.sh`, `check-dogfood-drift.sh`, `check-feature-docs.sh --strict` : tous verts. Suite complète non lancée.
- Effet de coût attendu : les injections auparavant réduites à 2 Ko arrivent désormais entières (jusqu'à 9,5 Ko) ; la part de ce poste monte, en échange de fiches réellement reçues.
- Relecture du 2026-12-09 (preuve `review/2026-12-09-6349fb13.md`, non croisée : le modèle Codex configuré pour ce niveau a été refusé) : verdict go, deux remarques vérifiées puis corrigées. (1) La fiche disait encore le budget « inchangé » à côté du nouvel invariant : phrase reformulée, en-tête du script complété. (2) Le contrôle « valeur numérique » existait deux fois : il est fait une seule fois, à la lecture des deux variables.

- 2026-12-16 — surface traversée : `features-for-path.sh` lance moins de programmes (126 → 37 par appel, 53 sous Bash 3.2) pour une sortie identique à l'octet près ; le plafond de 9 500 octets est conservé. Détail et preuves : fiche `core/hooks-sans-sous-processus`.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/features-for-path.sh`, `template/.ai/scripts/features-for-path.sh.jinja`, `tests/unit/test-features-for-path-session-dedup.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-19 — règles contradictoires

- Sujet 3 (`docs/audit/2026-12-19-inventaire-regles.md`) : l'en-tête injecté par `.ai/scripts/features-for-path.sh` (+ miroir) demande une trace au journal, ou dans l'Historique d'une fiche close. Déduplication et budget inchangés.

## 2026-12-25 — extrait utile au lieu du début du fichier (demande de Huy, « améliorer la détection des features »)

- Constat : sur 73 injections, le frontmatter occupait 57 % de l'extrait (médiane) ; souvent, ni les invariants ni les décisions n'arrivaient jusqu'au modèle.
- `feature_text_to` compose l'extrait sans sous-processus : état et reprise en une ligne, puis Résumé, Invariants et Décisions, puis le reste du corps. Budgets inchangés.
- La mémoire de session compare désormais ce texte, et non le début du fichier. Une retouche du seul frontmatter (chemins, mots-clés) ne réinjecte plus la fiche ; un changement d'état ou de reprise la réinjecte.
- Durée du hook inchangée sous Linux (0,24 s contre 0,26 s) ; Mac et Windows non mesurés.
- Relecture par un second agent (Claude, pas de relecture croisée possible ici) : « go avec réserves », cinq constats corrigés et testés dans le lot, dont un titre de section placé dans un bloc de code, pris pour la vraie section.

## 2026-12-27 — test du verrou bloqué compté en plus d'un appel ordinaire

- Sur le Mac de GitHub, l'appel borné prenait 4 secondes pour une limite de 3 : la machine était lente, la borne du verrou inchangée. Le test mesure
  d'abord un appel ordinaire et accepte 3 secondes de plus. Aucun changement du hook.
## 2026-12-27 — traversée par `core/hooks-sans-sous-processus`, grand maillage

- `features-for-path.sh` : table des dépendances limitée aux fiches retenues, blocs de code comptés ligne par ligne ; mémoire de session et sortie inchangées (18 chemins sur 745 fiches, octet pour octet).

## 2026-12-27 — attente d'un verrou bornée en temps

- Sur un Mac chargé de GitHub, un verrou impossible à retirer retenait le rappel 4 s, plus que les 3 s accordées au hook :
  l'attente était comptée en essais, 25, et chaque essai lance plusieurs programmes. Elle s'arrête maintenant aussi après 2 s au
  plus. Une première correction avait seulement assoupli la limite du test ; celle-ci traite la cause.
- Mesuré avec des programmes ralentis de 60 ms, sous Bash 5.2 et 3.2 : 7,0 s avant, environ 2 s après. Test de la fiche inchangé.

## 2026-12-27 — attente d'un verrou bornée seulement en temps

- Sur Ubuntu, un contrôle GitHub a vu deux appels simultanés injecter chacun la fiche. L'attente gardait aussi la limite de
  25 essais, soit 0,7 s mesurée sur une machine rapide : un détenteur ralenti plus longtemps suffisait.
- L'attente dure maintenant entre 1 et 2 s, quelle que soit la vitesse de la machine, et reste sous les 3 s accordées au hook.
  Le détenteur ne lance plus `mktemp` : il garde le verrou moins longtemps.
- Nouveau cas de test, un verrou rendu au bout d'une seconde : rouge avant, vert après.
- Les deux cas d'appels simultanés donnent 60 s d'attente à leur copie du script : ils éprouvent l'exclusion, pas la vitesse de la
  machine. Idée reprise de la demande consacrée à Windows ; ils échouent toujours si le verrou est neutralisé.

## 2026-12-28 — verrou par fichier (`quality/index-lock-contract`)

- `feature_seen_lock` prend le verrou avec `_aic_lock_take`. Nouveau cas de test avec un `mkdir` qui répond toujours « réussi ».
- Rejoué avec le `mkdir` d'Ubuntu 26.04 et des appels simultanés : un double envoi avec l'ancien code, aucun avec le nouveau.
