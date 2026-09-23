---
id: claude-skills
scope: workflow
title: Skills /aic* publics + procédures internes
status: done
depends_on:
  - core/feature-mesh
  - workflow/auto-worklog
touches:
  - .claude/skills/**
  - template/.claude/skills/**
touches_shared:
  - .ai/workflows/feature-new.md
  - .ai/workflows/feature-resume.md
  - .ai/workflows/feature-update.md
  - .ai/workflows/feature-handoff.md
  - .ai/workflows/feature-audit.md
  - .ai/workflows/document-feature.md
  - .ai/workflows/quality-gate.md
  - .ai/workflows/feature-done.md
  - .ai/workflows/project-guardrails.md
  - .ai/workflows/project-overlay-sync.md
  - template/.ai/workflows/feature-new.md.jinja
  - template/.ai/workflows/feature-resume.md.jinja
  - template/.ai/workflows/feature-update.md.jinja
  - template/.ai/workflows/feature-handoff.md.jinja
  - template/.ai/workflows/feature-audit.md.jinja
  - template/.ai/workflows/document-feature.md.jinja
  - template/.ai/workflows/quality-gate.md.jinja
  - template/.ai/workflows/feature-done.md.jinja
  - template/.ai/workflows/project-guardrails.md.jinja
  - template/.ai/workflows/project-overlay-sync.md.jinja
progress:
  phase: done
  step: "skills Claude publics maintenus ; workflows internes suivis en surface partagée on-demand"
  blockers: []
  resume_hint: "aucune action immédiate ; rouvrir seulement si le catalogue public /aic* ou la frontière workflows internes change"
  updated: 2026-07-07
type: feature
keywords:
  - catalogue des commandes exposées
  - couple SKILL.md description courte
  - quand invoquer chaque commande
  - délégation obligatoire à feature-done
  - jamais invocable comme commande
  - surface minimale sans primitives
  - skills rédigés en anglais dette tracée
---

# Claude skills /aic*

## Résumé

Définit le catalogue des skills Claude `/aic*` (les seules intentions exposées à l'utilisateur) et les procédures internes déplacées sous `.ai/workflows/`. But : offrir une surface conversationnelle minimale côté Claude tout en partageant les étapes d'orchestration avec Codex, sans en faire du contexte obligatoire.

## Objectif

Exposer côté Claude uniquement les intentions lisibles, et déplacer les étapes internes du mesh dans `.ai/workflows/` pour qu'elles soient partagées par Claude et Codex.

## Périmètre

### Inclus

- Le catalogue des skills publics `/aic*` : `/aic`, `/aic-onboard`, `/aic-frame`, `/aic-status`, `/aic-diagnose`, `/aic-document-feature`, `/aic-review`, `/aic-ship` (`SKILL.md` + `workflow.md` sous `template/.claude/skills/**`).
- Les procédures internes sous `template/.ai/workflows/**` : `feature-new`, `feature-resume`, `feature-update`, `feature-handoff`, `feature-audit`, `document-feature`, `quality-gate`, `feature-done`, `project-guardrails`.
- Le routage skill public → procédure interne (quel skill invoque quel workflow).

### Hors périmètre

- L'auto-progression invisible (hook Stop + pre-commit), portée par `workflow/conversational-skills`.
- Le logging des éditions, porté par `workflow/auto-worklog`.
- Le contenu et la logique des checks invoqués par `quality-gate` (portés par leurs features respectives).
- L'inclusion de `.claude/skills/**` ou `.ai/workflows/**` dans le contexte obligatoire Codex (explicitement hors Pack A, voir `context-ignore.md`).

## Invariants

- Tout skill public Claude possède un `SKILL.md` (description courte) **et** un `workflow.md` (procédure d'orchestration).
- Les procédures internes restent sous `.ai/workflows/` et ne sont **jamais** invocables comme commandes Claude.
- Aucun skill ne contourne `auto-worklog` : ils déclenchent des éditions, le hook se charge du log.
- `/aic done` et `/aic force done` délèguent à `feature-done` ; aucun skill ne patche directement `status: done`.
- `.claude/skills/**` et `.ai/workflows/**` restent disponibles mais hors contexte Codex obligatoire.

## Décisions

- Surface utilisateur **minimale** : on n'expose que des intentions lisibles, pas les primitives procédurales du mesh — l'utilisateur n'a pas à connaître les étapes internes.
- Les primitives (`feature-*`, `quality-gate`) sont **déplacées**, pas supprimées : elles deviennent des procédures internes partagées Claude/Codex sous `.ai/workflows/`.
- `/aic` est le **point d'entrée conversationnel unique** pour corriger ou forcer l'auto-progression quand elle se trompe.
- Les skills restent rédigés en **anglais** (dette tracée) tandis que les reminders pre-turn sont i18n FR/EN.

## Comportement attendu

### Skills exposés (invocation utilisateur attendue)

| Skill | Rôle | Quand l'invoquer |
|---|---|---|
| `/aic` | Override conversationnel de l'auto-progression (`/aic <phrase>`, `/aic undo`) | Quand l'auto-progression se trompe ou pour cas exceptionnels |
| `/aic-onboard` | Peuple/maintient/migre l'overlay projet `.ai/project` comme registre de scopes (init/sync/migrate) | Sur un projet sans overlay, ou overlay incomplet/ancien à enrichir ou migrer |
| `/aic-frame` | Cadrage : objectif, position, métier, technique, plan, validation | Avant une feature ou une décision insuffisamment cadrée |
| `/aic-status` | État actionnable : en cours, blockers, stale, delta, prochaine reprise | Début de session ou reprise après interruption |
| `/aic-diagnose` | Diagnostic du bottleneck principal | Quand ça bloque, quand la demande est floue ou contradictoire |
| `/aic-document-feature` | Documentation feature : init/update/audit/handoff/done-check | Quand la fiche feature doit être créée, alignée ou vérifiée sans implémenter |
| `/aic-review` | Review du delta courant : risques, features, doc, checks | Avant review humaine, PR ou correction de findings |
| `/aic-ship` | Gate de sortie : freshness, quality gate, evidence, commit proposé | Avant commit, PR ou push |

### Procédures internes (`.ai/workflows/`, non exposées comme skills Claude)

| Procédure | Rôle | Invocateur |
|---|---|---|
| `feature-new` | Créer fiche + worklog | `/aic-frame` après confirmation ou `/aic` sur intent explicite |
| `feature-resume` | Buckets EN COURS / BLOQUÉES / STALE / À FAIRE | Backend de `/aic-status` |
| `feature-update` | Bump `progress` (phase/step/blockers/resume_hint) | `/aic` sur intent « blocked / pause / j'attends » |
| `feature-handoff` | Passation inter-scope | `/aic handoff vers X` ou détection auto cross-scope |
| `feature-audit` | Rétro-doc / re-sync d'une fiche vs code réel | Backend ponctuel de `/aic-review` ou maintenance mesh |
| `document-feature` | Documentation complète d'une fiche feature | Backend de `/aic-document-feature`, partagé avec Codex |
| `quality-gate` | Check go/no-go déterministe | Backend de `/aic-ship` |
| `feature-done` | Clôture (quality gate + evidence + status done) | `/aic done`, `/aic force done` ou auto-progression V2 (pas encore implémentée) |
| `project-guardrails` | Non-goals + glossaire métier | `/aic-frame` quand un cadrage projet est nécessaire |

## Contrats

- Chaque skill public Claude : `SKILL.md` (description courte) + `workflow.md` (procédure d'orchestration).
- Les procédures internes vivent sous `.ai/workflows/` et ne sont pas invocables comme commandes Claude.
- Aucun skill ne contourne `auto-worklog` : ils déclenchent des éditions, le hook s'en charge.
- `quality-gate` invoque `check-shims` + `check-features` + `check-feature-coverage` + `measure-context-size`.

## Validation

- Chaque skill public sous `template/.claude/skills/**` expose bien un couple `SKILL.md` + `workflow.md`.
- Les procédures listées existent sous `template/.ai/workflows/**` et ne sont déclarées nulle part comme commandes Claude invocables.
- `_message_after_copy` (README) et `.ai/index.md` n'annoncent que les skills publics, jamais les procédures internes.
- Le smoke-test du template rend `.claude/skills/**` et `.ai/workflows/**` sans erreur Jinja.
- `context-ignore.md` documente l'exclusion de `.claude/skills/**` et `.ai/workflows/**` du Pack A.

Preuve de clôture 2026-07-03 :

- `bash .ai/scripts/check-shims.sh` PASS.
- `bash .ai/scripts/check-dogfood-drift.sh` PASS.
- `bash .ai/scripts/check-feature-docs.sh --strict workflow/claude-skills` PASS.
- `bash .ai/scripts/check-features.sh --no-write` PASS.
- `bash tests/smoke-test.sh` PASS.

## Cross-refs

- **`workflow/conversational-skills`** : fiche pilote de la bascule v3. Définit le contrat d'UX « 0 skill par défaut » dont cette fiche est la réalisation côté catalogue Claude.
- **`workflow/auto-worklog`** : brique hook invisible — les skills déclenchent des éditions, lui se charge de les logger.
- **`workflow/pre-turn-reminder`** : l'autre part visible du système (mais côté contexte injecté, pas invocation explicite).

## Historique / décisions

- 2026-09-23 (HANDOFF au strict nécessaire documentaire, lot piste 4 de `workflow/project-overlay-onboarding`) : `aic-onboard/SKILL.md` (Claude + jinja) porte `disable-model-invocation: true` ; les autres skills `aic-*` restent invocables par intention. Ligne dans la fiche, worklog scellé.
- v0.5 : 6 skills figés. Renoncement à un skill `/aic-feature-archive` (couvert par `/aic-feature-done` + édition manuelle status).
- v0.8 : reminders côté pre-turn i18n FR/EN. Skills restent en anglais (dette tracée).
- **2026-04-24** — Réouverture (phase=implement). Catalogue refondu : passage de 6 skills exposés à **3 exposés + 4 internes**. Origine : `workflow/conversational-skills` v3 (auto-progression invisible via hook Stop + pre-commit). Les skills internes ne disparaissent pas — ils restent au même emplacement, juste cachés de la surface utilisateur (`_message_after_copy`, `AGENTS.md → .ai/index.md`). Le nouveau skill `/aic` (override) rejoint le catalogue comme point d'entrée conversationnel unique quand l'auto-progression doit être corrigée. Aucune suppression de fichier ; uniquement redéclaration du rôle.
- **2026-04-28** — Catalogue passe à **9 skills** (5 exposés + 4 internes). Ajout de `/aic-project-guardrails` (voir `workflow/project-guardrails`) qui cadre les non-goals + glossaire métier dans `.ai/guardrails.md` — comble le trou « contexte général projet » que ne couvraient ni les rules ni le feature mesh. Resynchronisation de la table avec la réalité : `/aic-feature-audit` était déjà exposé dans `README.md` (`_message_after_copy`) mais absent de cette fiche — ajouté pour cohérence.
- **2026-05-03** — Refonte UX : ajout de `/aic-frame`, `/aic-status`, `/aic-review`, `/aic-ship` et repositionnement des skills `aic-feature-*` + `aic-quality-gate` comme primitives internes/fallback. Motivation : éviter une surface procédurale qui force l'utilisateur à connaître les étapes du mesh.
- **2026-05-03** — Migration : suppression des skills procéduraux de `.claude/skills/` et déplacement des workflows sous `.ai/workflows/`. Objectif : ne plus exposer les primitives tout en conservant une procédure partagée Claude/Codex.
- **2026-05-04** — Lean Codex : `.claude/skills/**` et `.ai/workflows/**` restent disponibles mais explicitement hors Pack A. `context-ignore.md` documente cette exclusion pour les agents non-Claude.
- **2026-05-04** — Les workflows internes référencent désormais `check-feature-docs.sh` et son strict ciblé. La surface skill publique ne change pas : l'usage reste intentionnel via `/aic-frame`, `/aic-review` et `/aic-ship`.
- **2026-05-06** — Ajout de `/aic-document-feature` comme skill public Claude. Il pointe vers `.ai/workflows/document-feature.md` et reste générique, avec `legacy` documenté comme scope custom non scaffoldé.
- **2026-05-06** — Alignement sécurité : `/aic done` et `/aic force done` délèguent à `feature-done` au lieu de patcher directement `status: done`, afin de préserver quality gate, build/tests et docs strictes.
- **2026-06-19** — Ajout de `/aic-onboard` au catalogue public (8ᵉ skill exposé). Peuple/maintient/migre l'overlay projet `.ai/project` comme registre de scopes ; pointe vers la procédure interne `.ai/workflows/project-overlay-sync.md`. Voir `workflow/project-overlay-onboarding` et `core/project-overlay-scope-registry`.
- **2026-07-03** — DONE. Catalogue public et workflows internes validés ; ils restent disponibles on-demand et exclus du contexte obligatoire Codex.
- **2026-07-07** — Mesh audit : `touches:` resserré sur `.claude/skills/**`; les workflows internes listés passent en `touches_shared` pour éviter qu'un changement de procédure sans changement de catalogue réouvre artificiellement cette fiche.
