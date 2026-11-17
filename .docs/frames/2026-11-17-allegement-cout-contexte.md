---
frame_id: "2026-11-17-allegement-cout-contexte"
status: "done"
scope_probable: "core"
route: "feature"
level: "high"
evidence: "Journaux locaux ~/.claude/projects/-Users-huy-Documents-dev-bob-cadrage/*.jsonl (re-mesurés le 2026-11-17) ; .ai/scripts/_lib.sh (invoke_readonly_agent) ; .ai/scripts/adverse-review.sh ; .ai/scripts/pre-turn-reminder.sh ; preuves de revue .docs/features/**/review/*.md de bob-cadrage (lecture seule)."
next_hint: "Défaut de context.reminder_session_dedup tranché : false. Mesure en direct faite (−65,5 %). Reste l'accord de Huy pour commit et version MINOR."
created_at: "2026-11-17"
updated_at: "2026-11-17"
---

# Frame 2026-11-17 — Allègement du coût de contexte imposé aux dépôts outillés

## Intention

Huy a mesuré sa consommation Claude Code du 16/11 au 17/11 midi : 122 sessions, 4 123 requêtes, 673,6 M de jetons relus depuis le cache. Le coût vient de contextes longs relus à chaque requête. Question : quelle part est imposée par le modèle `ai_context`, et que peut-on y réduire sans retirer une règle utile ?

## Niveau de cadrage

Niveau : `high` — surface runtime et template, contrat agentique, scripts de hook. Trace durable demandée.

## Mesure par levier (qui porte quoi)

| # | Constat | Part du modèle | Part de l'outillé / personnelle | Preuve |
|---|---|---|---|---|
| 1 | Démarrage à 90–100 k jetons | Faible : `AGENTS.md` 2 390 o + `CLAUDE.md` 179 o + style de sortie 1 598 o + 11 descriptions de skills (≈ 4 ko de frontmatter) + `index.md` 7 038 o lu à la demande, soit environ 4–5 k jetons. Mémoire du 2026-08 : surcoût fixe ≈ 2,6 k. | Instructions système 13,5 k, outils 17,7 k, connecteurs 17 k, mémoire 6,8 k : Claude Code et configuration personnelle. | `wc -c` sur les fichiers ; mesure de Huy |
| 1b | Rappel injecté à chaque message | **Oui.** `.ai/reminder.md` 1 973 o + inventaire des fiches + ligne aic-dev ≈ 2,5–3,3 ko par message, qui s'empile dans l'historique. Dans bob-cadrage : 5 393 injections sur 397 sessions, 2 532 caractères en moyenne ; médiane 6 messages par session, mais la plus longue en cumule des centaines. | Le nombre de messages dépend de l'usage. | `pre-turn-reminder.sh` ; script d'analyse des journaux |
| 2 | Sessions longues (moitié des requêtes > 147 k) | **Aucune règle de seuil ni de relais n'existait** (`rg` « compact / relais » dans `.ai` : rien d'applicable). | Compaction automatique, choix du modèle à grande fenêtre (pics à 510–632 k), durée des sessions : réglages personnels. | `rg` sur `.ai/` |
| 3 | ~25 relectures adverses à 43–64 k | **Oui pour le coût de démarrage** : `adverse-review.sh` lance `claude -p` (`_lib.sh:1678`) qui chargeait tous les connecteurs, skills et outils. Sur 38 sessions de relecture Claude retrouvées dans bob-cadrage : première requête médiane **61 709** jetons (min 51 717, max 67 517). | **Pourquoi Claude et pas Codex** : sur 49 preuves de revue de bob-cadrage, 29 sont relues par Claude, dont 18 portent « revue non croisée — codex indisponible : erreur-appel ». C'est un échec de l'appel Codex (configuration personnelle : modèle Codex refusé par le CLI, voir mémoire « Modèle Codex par défaut refusé »), pas une règle du modèle. 9 autres sont des revues « non croisées » sans cause d'échec notée (hypothèse : choix `--adverse=self`). | `awk` sur les en-têtes des preuves |
| 4 | Lots des routines sans surveillance | **Aucune trace dans le modèle** : `rg -il "routine\|scheduled\|cron\|sans surveillance"` ne trouve rien d'applicable dans `.ai/` ni `.claude/` ; le découpage vient de la configuration locale du dépôt outillé ou des tâches planifiées. Non modifié ici. | Dépôt outillé / tâches planifiées de Huy | `rg` |

## Choix retenus (réalisés dans ce lot)

1. **Relecture adverse allégée** (`invoke_readonly_agent`, `_lib.sh`, miroir template) : ajout de `--strict-mcp-config --disable-slash-commands --tools "Read,Grep,Glob,Bash"`. Le reviewer n'a besoin que de lire et de lancer `git diff` / `git status`. La lecture seule est inchangée : `--permission-mode plan`, hooks coupés et liste `--allowedTools` identique. Aucune règle de revue, aucun module lu, aucun niveau de revue n'est touché. Gain mesuré en direct : 46 749 → 16 106 jetons à la première requête (−65,5 %), plus que prévu (outils et connecteurs différés pesaient davantage).
2. **Garde-fou de taille de session** (`pre-turn-reminder.sh`, `context.session_warn_tokens`, 250 000 par défaut, 0 = désactivé) : le hook lit `transcript_path`, somme l'entrée, le cache lu et le cache écrit de la dernière requête (300 dernières lignes seulement) et ajoute une ligne d'alerte au franchissement du seuil, puis à chaque palier de 50 000. Coût nul sous le seuil. Procédure de relais : section « Relais de session longue » de `.ai/workflows/feature-handoff.md` (finir l'étape, puis terminer la réponse par un prompt de reprise autonome dans un bloc à copier, mis à jour aux paliers suivants ; ouverture de la session neuve proposée seulement sur accord, jamais sans accord). Correction du 2026-11-17 demandée par Huy : l'alerte n'attend plus un « point d'arrêt naturel ».
3. **Rappel par tour dédupliqué, opt-in** (`context.reminder_session_dedup`, défaut `false`) : texte complet au premier tour puis tous les `context.reminder_full_every` tours (10) ou dès qu'il change ; ligne courte de 290 caractères entre-temps. Désactivé par défaut car il retire un rappel répété, ce que la mission « maîtrise avant coût » interdit de faire sans arbitrage humain.
4. `sanitize_state_token` déplacée dans `_lib.sh` (réutilisation, règle `utility-reuse`) au lieu d'être dupliquée.

## Gains chiffrés

| Levier | Avant | Après | Statut |
|---|---|---|---|
| Rappel par tour (dédup activée), tour court | 2 947 caractères | 290 caractères | Mesuré (`tests/unit/test-pre-turn-reminder-session.sh`, hook réel) |
| Rappel sur une session de 140 messages | ≈ 412 000 caractères injectés | ≈ 77 800 (14 complets + 126 courts), **−81 %** | Calcul sur les tailles mesurées |
| Alerte de taille | rien | 1 ligne de ~300 caractères par palier ≥ 250 k | Testé |
| Démarrage d'une relecture Claude (1ʳᵉ requête, sonnet, depuis ce dépôt, 2026-11-17 14:34) | 46 749 jetons (deux mesures : 46 749 et 46 745) | **16 106**, soit **−65,5 %** | Mesuré en direct (`claude -p "Réponds juste: ok"`, options de `_lib.sh` avec/sans `--strict-mcp-config --disable-slash-commands --tools Read,Grep,Glob,Bash`). La médiane de 61 709 des revues réelles de bob-cadrage est plus haute (mémoire et consignes propres à ce dépôt) ; le gain absolu devrait être au moins du même ordre (≈ 30 k), à confirmer sur une vraie revue. |

## Non-objectifs

- Retirer des règles, des modules de revue, des skills ou le style de sortie (les 11 descriptions de skills ≈ 1 k jetons : gain trop faible pour le risque).
- Réduire le nombre de relectures adverses : la règle « une revue, une ronde de correction, puis arrêt humain » existe déjà (`aic-review/workflow.md`) ; le nombre observé s'explique par le repli Codex en échec (2 appels par revue) et par les niveaux `risky` (20 preuves).
- Toucher au dépôt bob-cadrage ou aux routines locales.

## À arbitrer par Huy

1. Défaut de `context.reminder_session_dedup` : `false` (sûr, gain nul tant qu'on ne l'active pas) ou `true` (−81 % sur sessions longues, rappel répété retiré).
2. Le seuil 250 000 : adapté à une fenêtre de 1 M ? Le réglage de compaction automatique et du modèle reste personnel.
3. Codex « indisponible : erreur-appel » (18 revues sur 49) : corriger le modèle Codex configuré dans bob-cadrage (`debate.review_*`, voir `docs/variables.md`) évite un appel raté puis un second appel Claude par revue.

## À reporter dans les dépôts outillés

- `copier update` pour recevoir les scripts, les clés `context.*` et la procédure de relais (la version de bob-cadrage est `v1.16.0`).
- Activer au besoin `context.reminder_session_dedup: true` dans `.ai/project/config.yml`.
- Vérifier la configuration Codex du dépôt (point 3 ci-dessus).

## Handoff

Scope primaire : `core` (scripts runtime). Surfaces touchant `workflow` : `pre-turn-reminder.sh` (fiche `workflow/pre-turn-reminder`, done, ligne d'historique ajoutée) et `feature-handoff.md` (fiche `workflow/intentional-skills`). Demande utilisateur explicite de traiter l'ensemble dans ce lot.
