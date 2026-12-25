---
id: codex-hooks-parity
scope: workflow
title: Pilote hooks Codex déterministes
status: done
depends_on:
  - workflow/git-hooks
  - workflow/subagent-contract
touches:
  - .ai/rules/workflow.md
  - template/.ai/rules/workflow.md.jinja
  - .ai/workflows/codex-hooks-parity.md
  - template/.ai/workflows/codex-hooks-parity.md.jinja
  - template/.codex/hooks.json.jinja
  - examples/fullstack-fr.yml
touches_shared:
  - README.md
  - README_AI_CONTEXT.md
  - template/README_AI_CONTEXT.md.jinja
  - copier.yml
  - tests/smoke-test.sh
  - .ai/scripts/stop-doc-gate.sh
  - template/.ai/scripts/stop-doc-gate.sh.jinja
product: {}
keywords:
  - .codex/hooks.json générés par défaut
  - enable_codex_hooks=false pour désactiver
  - trust prompt au premier lancement
  - pas de canal d'injection par édition
  - auto-worklog non validé côté Codex
  - gate de fraîcheur en fin de tour
  - jamais existé dans le dogfood
external_refs:
  codex_hooks: "https://developers.openai.com/codex/hooks"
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
  phase: done
  step: "hooks Codex natifs générés par défaut depuis 2026-08-07 (opt-out enable_codex_hooks=false) ; contrat vérifié sur la doc officielle, README/message alignés"
  blockers: []
  resume_hint: "aucune action immédiate ; rouvrir si l'API hooks Codex change, pour une validation live CLI, ou pour l'auto-worklog Codex (payload apply_patch à valider)"
  updated: 2026-08-07
type: feature
---

# Pilote hooks Codex déterministes

## Résumé

Décrire comment ajouter des hooks Codex comme garde-fous déterministes et non LLM, générés par défaut quand `codex` est sélectionné (opt-out `enable_codex_hooks=false` depuis la révision restitution 2026-08-07), sans remplacer les hooks Git ni les checks existants.

## Objectif

Codex expose une surface de hooks en évolution. ai_context doit pouvoir l'exploiter quand elle apporte une protection vérifiable, tout en évitant les garanties fantômes ou l'injection de contexte non fiable.

## Périmètre

### Inclus

- Cadrer les hooks Codex autorisés pour un projet ai_context.
- Limiter le pilote au reminder borné par tour, au gate de fraîcheur fin de turn, aux commandes destructives, au commit et aux checks feature mesh.
- Documenter que les hooks Git restent la garantie stable cross-agent.
- Générer par défaut la configuration `.codex/hooks.json` conforme au contrat quand `codex` est sélectionné, avec opt-out explicite (`enable_codex_hooks=false`).

### Hors périmètre

- Injection de contexte par édition (équivalent `features-for-path.sh`) : la sortie PreToolUse documentée côté Codex n'offre aucun canal `additionalContext` et l'outil d'édition est `apply_patch`.
- Auto-worklog côté Codex : le payload PostToolUse `apply_patch` n'est pas validé pour `auto-worklog-log.sh`.
- Utiliser Auto-review, prompt hooks ou un agent LLM comme gate.
- Rendre Codex obligatoire pour les projets scaffoldés.
- Modifier Pack A.

### Granularité / nommage

Cette fiche couvre la parité de garde-fous Codex. Les scripts quality qui valident les configs agents sont documentés dans `quality/agent-config-validation`.

## Invariants

- Les hooks Codex sont générés par défaut quand `codex` est sélectionné ; l'opt-out `enable_codex_hooks=false` et le trust prompt Codex restent les deux contrôles explicites.
- Les hooks Codex ne sont pas la source de vérité de non-régression.
- Aucun hook Codex ne doit charger de contexte lourd par défaut.
- Tout hook doit être déterministe, testable et non interactif.

## Décisions

- Depuis le 2026-08-07, la config `.codex/hooks.json` est générée par défaut (`enable_codex_hooks: true`) quand `codex` est sélectionné ; `false` l'exclut. Cette décision remplace l'opt-in introduit le 2026-07-06, sans modifier les réponses Copier déjà enregistrées dans les projets existants.
- Format retenu : `hooks.json` (sidecar JSON) plutôt que `[hooks]` dans `config.toml` — validable par le `jq` déjà requis, schéma quasi identique à `.claude/settings.json`, pas de collision avec un éventuel `config.toml` du consommateur.
- `stop-doc-gate.sh` est réutilisé tel quel sur l'événement `Stop` : contrat vérifié identique à Claude (doc officielle 2026-07-06, `stop_hook_active` + `decision:block`). Le primitive brut `check-feature-freshness.sh --worktree --strict` ne doit PAS être branché sur `Stop` (exit 1 = non bloquant côté Codex).
- L'injection bornée du reminder par tour est adoptée (`pre-turn-reminder.sh --format=text` sur `UserPromptSubmit`, stdout = contexte documenté) ; l'injection par édition reste rejetée (aucun canal documenté).
- Documenter le pilote dans `.ai/workflows/` et valider toute config via `check-agent-config.sh` (validation stricte livrée par `quality/agent-config-validation`).

## Comportement attendu

Un projet scaffoldé avec `codex` reçoit par défaut `.codex/hooks.json` : reminder borné injecté à chaque tour (`UserPromptSubmit`) et gate de fraîcheur documentaire en fin de turn (`Stop`, bloquant via `decision:block`, échappatoire `AIC_DOC_GATE=off`). `enable_codex_hooks=false` exclut cette couche. Codex ne charge les hooks qu'après trust de la couche projet ; s'ils ne s'exécutent pas, les hooks Git (`commit-msg`) et la CI restent les protections principales. Un projet peut aussi ajouter des hooks locaux (commande dangereuse, commit) dans le cadre du contrat.

## Contrats

- Hook autorisé : commande shell déterministe, timeout explicite, script versionné sous `.ai/scripts/`.
- Hook interdit : appel LLM, Auto-review, téléchargement réseau non nécessaire, mutation hors repo, injection de contexte non bornée.
- Sortie attendue : message court, code retour explicite, aucune écriture de fichier sauf trace runtime ignorée.

## Validation

- Vérifier la documentation : `bash .ai/scripts/check-feature-docs.sh --strict workflow/codex-hooks-parity`.
- Vérifier les hooks futurs : `bash .ai/scripts/check-agent-config.sh`.
- Garder la protection stable : `bash .ai/scripts/check-commit-features.sh` et hooks Git.

Preuve de clôture 2026-07-03 :

- Dépendance `workflow/git-hooks` clôturée dans le même change ; `workflow/subagent-contract` déjà clôturée.
- `bash .ai/scripts/check-feature-docs.sh --strict workflow/codex-hooks-parity` PASS.
- `bash .ai/scripts/check-agent-config.sh` PASS.
- `bash .ai/scripts/check-features.sh --no-write` PASS.
- `bash tests/smoke-test.sh` PASS.

Preuve de clôture 2026-07-06 (génération opt-in livrée) :

- `bash tests/smoke-test.sh` PASS (dont étape [28d/28] : opt-in respecté, hooks.json conforme, check-agent-config PASS sur scaffold).
- `bash tests/unit/test-check-agent-config.sh` PASS (validation stricte hooks.json Codex).
- `bash .ai/scripts/check-agent-config.sh`, `check-features.sh --no-write`, `check-feature-docs.sh --strict workflow/codex-hooks-parity`, `check-shims.sh`, `check-dogfood-drift.sh` PASS.
- `shellcheck -S error` PASS sur les scripts modifiés.
- Limite assumée : aucune exécution live par le CLI Codex en CI — le résultat reste un pilote, la garantie de non-régression reste hooks Git + CI.

## Risques

- Une API hooks Codex mouvante peut rendre une config obsolète.
- Un hook fail-open peut donner une illusion de protection.
- Un hook trop intrusif peut bloquer des agents non Codex.

## Cross-refs

`workflow/git-hooks` reste le point de convergence universel. `workflow/subagent-contract` fixe les règles quand un hook ou une tâche déclenche du travail délégué.

`workflow/stop-turn-doc-gate` : le gate Stop de fraîcheur (`stop-doc-gate.sh`) parle le protocole `decision:block` partagé Claude/Codex ; il est câblé par défaut côté Claude (`stop-sequence.sh`) et, depuis le 2026-08-07, côté Codex via `.codex/hooks.json` (`enable_codex_hooks=false` pour l'opt-out). Le warn orphelins reste un canal Claude (ignoré par Codex). Garantie universelle = `commit-msg --staged --strict` ; le primitive agnostique `check-feature-freshness.sh --worktree --strict` sert à la CI et aux agents sans protocole de hook — jamais branché brut sur `Stop` (non bloquant).

## Historique / décisions

- 2026-05-12 : création suite à la veille officielle OpenAI Codex hooks.
- 2026-08-07 (chantier restitution, pilot `2026-08-07-retour-ux-restitution`, R5 validé utilisateur) : **`.codex/hooks.json` généré par défaut** dès que `codex` est sélectionné — `enable_codex_hooks` passe à `default: true` (opt-out conservé). Révision de la décision « jamais par défaut » du 2026-07-06, écrite quand le contrat était un pilote : le retour UX réel a prouvé que l'opt-in non découvert privait Codex du reminder par tour (règle « aucune supposition », ancre restitution) et du gate Stop, cassant silencieusement la parité — l'utilisateur n'avait jamais su que l'option existait. Le consentement reste au bon endroit : trust prompt Codex sur `.codex/` au premier lancement. Alignés : contrat parity (runtime + template), `.ai/rules/workflow.md` (×2), copier.yml (défaut + help), smoke `[28d/28]` inversé (défaut ⇒ hooks présents + conformes sur le scaffold principal ; opt-out ⇒ absents), docs/variables.md, README.md, README_AI_CONTEXT.md (×2), examples/fullstack-fr.yml. Projets existants : non affectés par le flip (réponses copier enregistrées) — activer via `copier update` en répondant `true` ou `--data enable_codex_hooks=true`.
- 2026-08-07 (correction post-review) : les sections normatives encore formulées selon l'ancien opt-in sont alignées sur le défaut `true` ; les passages datés de 2026-06/07 restent historiques. `examples/fullstack-fr.yml` est ajouté à `touches_shared` pour que son propriétaire soit résolu par `features-for-path.sh`.
- 2026-08-08 (diagnostic R3, Fix B) : le repo source **consomme enfin ses propres hooks Codex** — `.codex/hooks.json` est versionné au runtime (dogfood porté par `core/dogfood-runtime-sync`, qui gagne `.codex/**` en `touches` et la comparaison `compare_tree`). Constat déclencheur : `.codex/` n'avait **jamais** existé ici (ni worktree, ni historique git), donc Codex travaillait sur ce repo sans reminder par tour ni gate Stop pendant que Claude les avait — asymétrie retenue comme amplificateur causal du diagnostic R3. Depuis le flip du 2026-08-07, le rendu minimal produisait déjà ce fichier : l'écart runtime/rendu était réel mais invisible faute de comparaison sur `.codex`. Le contrat lui-même (événements, timeouts, trust model, fallback) est inchangé.
- 2026-07-06 : réouverture (chantier P1 d'ANALYSE.md). API hooks Codex vérifiée sur la doc officielle : repo-level `<repo>/.codex/hooks.json` supporté (trust model), événement `Stop` au contrat identique à Claude, stdout `UserPromptSubmit` injecté comme contexte, PAS de canal d'injection PreToolUse. Génération opt-in de `.codex/hooks.json` (reminder + gate), contrat corrigé (l'ancien exemple TOML `[hooks.Stop]` sur le primitive brut était non bloquant), `stop-doc-gate.sh` requalifié protocole partagé Claude/Codex, étape smoke `[28d/28]`. Validation stricte des configs portée par `quality/agent-config-validation`.
- 2026-06-26 : ajout de la recette « Parité fraîcheur fin de turn » (workflow/stop-turn-doc-gate). Le gate Stop étant Claude-only, on documente la parité Codex à deux niveaux — `commit-msg --staged --strict` universel (toujours actif) + hook Codex opt-in appelant le primitive `check-feature-freshness.sh --worktree --strict`. Surface Codex `Stop` (config.toml `[hooks]`) notée « à valider » ; aucun `.codex/` livré par défaut (décision inchangée).
- 2026-07-03 : DONE. Pilote documenté seulement ; aucune config `.codex/` livrée par défaut.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.ai/rules/workflow.md` (et miroirs du modèle) reformulés — la consigne ambiguë « Avant DONE » devient trois états de fin de tâche (Lecture terminée, Modification vérifiée, Prêt à livrer) ; contrat propre à cette fiche inchangé.
- 2026-12-20 (traversée par `core/aic-surface-canonical`, contrôles des règles) : l'anti-exemple JSON d'un hook `Stop` sur `check-feature-freshness.sh` quitte la procédure (et miroir), `check-agent-config.sh` le refuse ; la mise en garde et l'explication du cas TOML, non contrôlé, restent.
- 2026-12-25 (demande de Huy, « réparer les vérifications », porté par `workflow/stop-turn-doc-gate`) : délai du hook `Stop` Codex porté de 20 à 120 s, comme côté Claude, pour les tests rapides facultatifs de fin de tour.
