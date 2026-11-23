# Worklog — workflow/evidence-discipline

## 2026-07-06 — création (cadrage aic-frame, commit ①)
- Feature créée après cadrage `aic-frame` niveau high (demande utilisateur : « éliminer les suppositions, tout fonctionnement supposé doit avoir des preuves »).
- Scope : workflow. Route : feature, confirmée par l'utilisateur (« go »).
- Livré dans ce commit : contrat transverse `.ai/workflows/evidence-discipline.md` (+ miroir jinja identique) — trois étiquettes (Prouvé / Hypothèse / À vérifier), interdit de l'affirmation nue, application graduée selon l'enjeu, précédents internes, limites d'enforcement assumées.
- Décisions : hard rule Pack A plutôt que posture on-demand (l'invariant de `workflow/agent-behavior` reste intact — c'est une hard rule, pas du style) ; pas de gate mécanique de véracité (impossible en bash, LLM-juge interdit).
- Validation : `check-feature-docs --strict workflow/evidence-discipline` + `check-features` au commit.
- Next : commit ② — hard rule FR/EN dans reminder + AGENTS.md condensé à 15 lignes.

## 2026-07-06 — hard rule Pack A (commit ②)
- Intent : rendre la discipline effective par défaut — injectée à chaque tour (Claude, Codex via enable_codex_hooks) et lue nativement (Cursor/Copilot via AGENTS.md).
- Fichiers/surfaces : `.ai/reminder.md` (+ `template/.ai/reminder.md.jinja`, variantes FR et EN), `AGENTS.md` (+ `template/AGENTS.md.jinja`) — paragraphe « Shim lean » condensé de 2 lignes à 1 pour rester à 15 lignes pile (limite check-shims), hard rule courte ajoutée.
- Mesures (preuves) : reminder statique = 560 chars (~140-186 tokens) après ajout ; AGENTS.md = 15 lignes ; Pack A index = 87 mots (inchangé) — `measure-context-size.sh` et `check-shims` exécutés ce jour.
- Validation : `check-shims` PASS ; `test-agents-md-self-sufficient` PASS ; `check-dogfood-drift` PASS ; smoke complet au commit.
- Next : commit ③ — wiring NON-NEGOTIABLE des 4 skills d'analyse.

## 2026-07-06 — wiring des skills d'analyse (commit ③)
- Intent : enforcement structurel — les quatre skills qui produisent des analyses portent la règle dans leurs règles non négociables.
- Fichiers/surfaces : `workflow.md` de `aic-review`, `aic-diagnose`, `aic-pilot`, `aic-frame` — 16 fichiers (Claude + Codex, racine + template), ligne identique insérée (aucune variable jinja dedans ; les variantes docs_root des templates sont intactes).
- Preuves : parité Claude/Codex vérifiée par diff sur les 4 skills ; `check-dogfood-drift` PASS (rendu template == racine).
- Validation : smoke complet au commit.
- Next : commit ④ — CHANGELOG + clôture avec preuve.

## 2026-07-06 — done (commit ④)
- Intent : clôturer avec preuve et tracer au CHANGELOG.
- Validation (exécutée ce jour) : `check-shims` PASS (AGENTS.md 15 lignes, auto-suffisant, Pack A 87 mots) ; `test-agents-md-self-sufficient` PASS ; `check-feature-docs --strict workflow/evidence-discipline` PASS ; `check-features` PASS ; `check-dogfood-drift` PASS ; smoke complet PASS ×3 (un par commit) ; `measure-context-size` : reminder statique 560 chars.
- Limite assumée (documentée au contrat) : discipline outillée, pas garantie machine — aucun gate de véracité possible.
- Next : phase 2 éventuelle — exiger l'evidence des analyses dans QUALITY_GATE.md avant review.

## 2026-08-08 — diagnostic R3 : § « Chiffres publiés » (Fix A)
- Intent : traiter la persistance des suppositions malgré la règle injectée à chaque tour (item R3 du pilot `2026-08-07-retour-ux-restitution`).
- Diagnostic : la règle interdisait l'affirmation nue mais laissait trois trous — pas d'exigence de **re-mesure** après la dernière édition, pas de **contexte** d'exécution publié, pas de re-exécution d'un chiffre **hérité**. Les deux exhibits du 2026-08-08 passaient par ces trous sans enfreindre la lettre : Codex a publié « mesure reproductible : 535 → 674, +139 » (irreproductible sur le repo source) ; Claude a publié « AGENTS.md : 28 lignes » depuis une mesure périmée (réel : 27).
- Surfaces : `.ai/workflows/evidence-discipline.md` (+ miroir) § Chiffres publiés ; `.ai/reminder.md` (+ miroir FR/EN) hard rule étendue de 50 caractères ; `.ai/agent/response-style.md` (+ miroir) § Précision technique. Aucun impact sur le bloc `AIC-RESTITUTION-CONDENSE` (section distincte) — parité des trois rendus intacte.
- Mesure, re-exécutée APRÈS la dernière édition (règle appliquée à elle-même), sur le repo source : `bash .ai/scripts/measure-context-size.sh` → statique **759** caractères (contre 706 avant ce fix, soit +53) ; `grep '^- Aucune supposition' .ai/reminder.md | wc -c` → **206** ; `wc -c .ai/reminder.md` → **760**.
- Validation : `check-shims`, `check-dogfood-drift`, `check-agent-config`, `check-features`, `test-dogfood-drift-extra`, `test-agents-md-self-sufficient`, `check-feature-docs --strict` (×3 fiches), freshness worktree — PASS ; smoke complet PASS.
- Limite inchangée : enforcement comportemental, aucun gate de véracité possible (hooks LLM-juges interdits par `workflow/codex-hooks-parity`).
- Next : observer si la classe « chiffre faux » réapparaît ; le cas échéant, envisager un nudge à l'écriture des artefacts durables (précédent : `fiche-consolidation-nudge`).

## 2026-09-12 — C7 : réutilisation d'une preuve

- Origine : item C7 du registre `.docs/pilots/2026-09-12-cout-execution-agents.md`. Le contrat exigeait de produire et de re-mesurer une preuve, jamais de savoir quand une preuve déjà obtenue reste valable — d'où des vérifications rejouées par principe, à coût plein.
- Édit runtime : `.ai/workflows/evidence-discipline.md` — § « Réutilisation d'une preuve » inséré entre « Chiffres publiés » et « Application », sous forme de table à trois exigences (périmètre nommé ; invalidation explicite dès qu'un chemin couvert change, le doute valant invalidation ; jamais pour un DONE, où la quality gate se rejoue). La règle de provenance reste explicitement applicable à une preuve héritée d'un autre agent. 44 → 63 lignes.
- Miroir template : `template/.ai/workflows/evidence-discipline.md.jinja`, même patch.
- Ni `.ai/reminder.md` ni `AGENTS.md` ne changent pour cet item : la réutilisation est une règle de contrat, pas une hard rule par tour.
- Écarté et tracé : un cache mécanique de résultats de checks — mesuré sans intérêt dans ce dépôt (`aic ship` : 23 s, 2 738 caractères de sortie), et un cache faux est plus dangereux qu'une re-exécution lente.
- Contrôles exécutés depuis la racine, codes capturés séparément (tous 0) : `check-shims.sh`, `check-dogfood-drift.sh`, `check-ai-references.sh`.

## 2026-09-12 — réutilisation au DONE précisée, registre à trois champs

- Rétrospective Stade : le gate final (`quality-r31-final-20260912.md`, 08:25) a réutilisé build et tests R27/R28 pour un DONE, en mode économe demandé par l'utilisateur ; la ligne « Pas pour un DONE : la quality gate se rejoue » (08:38, absente de la copie v1.4.0 du consommateur) pouvait se lire comme l'interdiction de cette pratique.
- Édit runtime + template : la ligne distingue les checks déterministes de la gate (toujours rejoués) des preuves d'exécution antérieures (réutilisables au DONE si périmètre nommé et non invalidé, citées avec périmètre, date, commande). Ajout : une preuve réutilisée se consigne avec trois champs — ce qu'elle prouve, le périmètre couvert, ce qui l'invalide — et se relit après reprise ou compaction plutôt que d'être rejouée par principe.
- Aucune nouvelle hard rule par tour ; contrat seulement.

## 2026-09-12 — registre de reprise et nature de la preuve

- Ce qui change : `.ai/workflows/evidence-discipline.md` (+ miroir template) gagne un § « Registre de reprise » (juste après « Réutilisation d'une preuve ») décrivant l'emplacement `.docs/features/<scope>/<id>/checkpoint.md`, ses dix champs (scope/lot, référence de comparaison, preuves avec périmètre/date/fichiers modifiés/état, services et URL, tenant/profil, fixtures et preuve de nettoyage, blocages, prochaine action) et son statut de repère (pas une preuve) ; et un § « Nature de la preuve » (juste avant « Application ») distinguant quatre sources — interface observée, réponse d'API, état persisté, code lu — avec la règle qu'une écriture se prouve par au moins deux sources dont l'état persisté. `.ai/workflows/feature-resume.md` (+ miroir) Phase 3 lit désormais le checkpoint avant la fin du worklog quand il existe, et revérifie l'état réel avant de réutiliser une ligne du registre.
- Pourquoi : rétro Stade menée dans bob-cadrage — duplication du stade 16 réussie en base malgré un crash React côté interface (`ticketing.apps/docs/reference/migration/ticketing-settings-stadiums/runtime-admin-sts-alignment-20260911.md:65-76`), ce que seule une lecture d'état persisté aurait révélé après l'échec d'interface ; et reprise Stade reconstruite péniblement depuis trois JSON de fixtures dispersés faute d'un registre unique désignant leur emplacement et leur preuve de nettoyage.
- Validation : `check-dogfood-drift.sh`, `check-ai-references.sh`, `check-feature-docs.sh --strict workflow/evidence-discipline`, `check-features.sh --no-write`, `check-shims.sh`, `git diff --check` — résultats consignés dans la restitution de session (tous 0 sauf mention contraire).

## 2026-11-23 — états de fin de tâche : renvoi à la définition de référence

- Le paragraphe « Les états de fin de tâche restent distincts » ne recopie plus la définition de « Lecture terminée » : il la résume et renvoie à `.ai/workflows/quality-gate.md`. Sens inchangé. Origine : lot 2 de [quality/allegement-regles-fin-de-tache](../quality/allegement-regles-fin-de-tache.md).

## 2026-11-23 — gate proportionnée (`quality/allegement-regles-fin-de-tache`, lot 4, surface traversée)

- `evidence-discipline.md` et son gabarit : « Modification vérifiée » exige la gate sans suite complète, « Prêt à livrer » la validation complète, suite complète comprise ; la ligne « Validation complète à rejouer », renommée « Gate à rejouer selon l'état », et le précédent « Quality gate » le disent aussi. Règle de réutilisation d'une preuve inchangée. Expérience accordée par Huy le 2026-11-23 (« lance le lot 4 après la fusion ») : « Modification vérifiée » ne lance plus la suite complète, « Prêt à livrer » la garde. Détail, retour en arrière et protocole de mesure dans la fiche porteuse.

## 2026-11-24 — liste de la gate proportionnée réduite (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Décision de Huy du 2026-11-24 après la mesure du lot 4 (« go, on garde et on réduit la liste ») : en « Modification vérifiée », la gate ne demande plus à l'agent que les tests du périmètre touché et la décision d'impact doc ; les autres protections sont nommées avec ce qui les garantit, et `aic-ship` lance désormais `check-dogfood-drift.sh` et `check-text-hygiene.sh` dans le dépôt source. `evidence-discipline.md` et son gabarit : « Modification vérifiée » rejoue les contrôles de la gate proportionnée, « Prêt à livrer » ceux de la validation complète. Détail : fiche porteuse, section Lot 4b.
