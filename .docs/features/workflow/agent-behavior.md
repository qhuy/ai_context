---
id: agent-behavior
scope: workflow
title: Couche comportementale agent légère
status: active
depends_on:
  - workflow/claude-skills
touches:
  - .ai/agent/**
  - .claude/skills/aic-diagnose/**
  - .claude/output-styles/**
  - template/.ai/agent/**
  - template/.claude/skills/aic-diagnose/**
  - template/.claude/output-styles/**
touches_shared:
  - .ai/index.md
  - template/.ai/index.md.jinja
  - AGENTS.md
  - template/AGENTS.md.jinja
  - .ai/reminder.md
  - template/.ai/reminder.md.jinja
  - copier.yml
  - README.md
  - .ai/workflows/subagent-contract.md
  - template/.ai/workflows/subagent-contract.md.jinja
progress:
  phase: review
  step: "lot transparence intégré (contrats agent, contrat subagents, ligne reminder FR/EN, templates) ; preuve live R1/R4/R6 restante"
  blockers: []
  resume_hint: "consigner deux transcripts Claude/Codex sur un même prompt montrant les annonces (R6) et la lisibilité (R1/R4) au registre pilot 2026-08-07-retour-ux-restitution, puis aic-ship"
  updated: 2026-09-08
type: feature
keywords:
  - contrat de restitution
  - condensé canonique de session
  - ancre par tour
  - réponses confuses sans synthèse
  - divergence Claude Codex
  - budget de tokens par canal
  - source unique response-style.md
  - modèle conseillé après chaque question
  - choix du modèle des agents délégués
  - questions une par une avec explication pour décider
  - vocabulaire compréhensible sans jargon
  - réponses adaptées au travail et économie de tokens
  - annonce du contexte chargé
  - règles et fiches chargées visibles
  - sous-agents lancés annoncés
  - conflit entre une règle et une instruction
  - arbre rules loaded
---

# Couche comportementale agent légère

## Résumé

Une couche de qualité comportementale (posture, contrat d'initiative, style de réponse) vit sous `.ai/agent/`. Depuis la révision 2026-08-07 (chantier restitution), le **contrat de restitution** opère en trois étages : un **condensé canonique** (~10 lignes, défini dans `response-style.md` entre marqueurs) rendu au niveau session pour tous les agents (output style Claude, bloc AGENTS.md côté shim), une ancre d'une ligne à chaque tour, puis le **contrat complet** chargé on-demand (diagnostic, style) et systématiquement près de la clôture (`aic-ship`, `aic-review`). `posture.md` et `initiative-contract.md` restent purement on-demand. Depuis le 2026-09-08, le contrat porte aussi les **annonces de transparence** — contexte chargé, workflow retenu, délégations, conflit règle/instruction — rappelées par une ligne du reminder à chaque tour.

## Objectif

Améliorer proactivité, écoute, diagnostic, prise de position et **qualité de restitution** sans transformer `ai_context` en prompt monolithique : condensé court en session, ancre courte par tour, détails consultés à la demande. La sobriété s'apprécie sur l'ensemble de l'échange, clarifications comprises ; une petite taille de texte ne prouve pas un coût nul ou une baisse de facturation.

Origine de la révision : retour UX utilisateur multi-projets (registre `.docs/pilots/2026-08-07-retour-ux-restitution.md`) — réponses confuses, sans synthèse, données imprécises, divergence Claude/Codex. Cause prouvée : la démotion de la couche hors Pack A (`ea1adac`, 2026-05-04) avait rendu le contrat de style inopérant en flux normal.

## Périmètre

### Inclus

- Les fichiers comportementaux sous `template/.ai/agent/` : `posture.md.jinja`, `initiative-contract.md.jinja`, `response-style.md.jinja`, et leur rendu dogfoodé `.ai/agent/*`.
- Le **condensé canonique de restitution** : section balisée de `response-style.md` (source unique), et son rendu output style `.claude/output-styles/` (+ miroir template).
- Le skill Claude `/aic-diagnose` (`SKILL.md.jinja` + `workflow.md.jinja`) et son rendu `.claude/skills/aic-diagnose/*`.
- La déclaration de la couche dans `.ai/index.md` : condensé au niveau session, complet on-demand.
- Les **annonces de transparence** (lot 2026-09-08) : section « Transparence du contexte et des délégations » de `response-style.md`, section « Conflit entre une règle et une instruction » d'`initiative-contract.md`, ligne « Transparence » du reminder FR/EN (surface partagée avec `workflow/pre-turn-reminder`), section « Annonce avant lancement » de `.ai/workflows/subagent-contract.md` (surface partagée avec `workflow/subagent-contract`).

### Hors périmètre

- Les **rendus consommateurs** du condensé portés par d'autres fiches : bloc AGENTS.md (`core/agents-md-shim-canonical`), ancre reminder (`core/dogfood-runtime-sync`), clé `outputStyle` de `.claude/settings.json` et défaut `enable_codex_hooks` (`core/template-engine`) — suivis en `touches_shared`, livrés au lot core du chantier.
- La logique procédurale des intentions `frame/status/diagnose/review/ship` (`.ai/workflows/`, feature `workflow/claude-skills`) ; le chargement du contrat complet par `aic-ship`/`aic-review` appartient à `workflow/intentional-skills`.
- Suites identifiées au cadrage du 2026-09-08, volontairement hors de ce lot : exploration parallèle lecture seule en cadrage et en plan avec agent principal non bloquant (contrat subagents, fanout) ; conventions Git portées par `aic-ship` (icône commit fait / commit proposé, URL de création de PR après push, section `Conflicts:` des commits de résolution, ancre `//TODO:` vers un ticket) ; mode autonome déclaré par l'utilisateur avec restitution des choix faits ; directive de relais dans l'en-tête du hook `features-for-path.sh` (scope core, HANDOFF) si la preuve live montre que la ligne reminder ne suffit pas. `.ai/rules/workflow.md` reste inchangé : il renvoie déjà au contrat subagents.

## Invariants

- Les règles comportementales **complètes** vivent dans `.ai/agent/` ; les shims racine et le reminder ne portent jamais que le **condensé canonique** (ou son ancre 1 ligne), jamais le contrat complet ni posture/initiative.
- Le condensé a une **source unique** : la section balisée `AIC-RESTITUTION-CONDENSE` de `response-style.md`. Les deux rendus session (`AGENTS.md`, output style Claude) doivent reprendre ce bloc à l'identique ; `check-shims.sh` bloque toute dérive. L'ancre du reminder est une projection sémantique volontairement plus courte, suivie par son budget propre.
- Budget : maintenir le condensé et l'ancre courts ; mesurer leur taille après édition. Les estimations historiques du chantier d'août restent dans le worklog et ne constituent ni une mesure du texte actuel, ni une garantie de coût de session.
- `posture.md` et `initiative-contract.md` restent hors Pack A, hors shims, hors reminder — on-demand strict.
- Parité Claude/Codex : même condensé au niveau session des deux côtés (output style / AGENTS.md), même ancre par tour (hook partagé), même contrat complet à la clôture (skills `.claude` et `.agents`).
- Une annonce de transparence ne cite que des fichiers réellement lus ou injectés par un hook, et n'apparaît que lorsqu'un chargement, un lancement ou un arbitrage nouveau survient dans le tour. Elle ne vaut jamais autorisation : le régime de confirmation d'`initiative-contract.md` reste inchangé.

## Comportement attendu

- Toute session démarre avec le condensé de restitution : vocabulaire courant, réponse proportionnée au besoin, preuves accessibles et questionnement séquentiel.
- Chaque tour porte une ancre d'une ligne rappelant le contrat (anti-dérive en session longue).
- Le contrat complet (`response-style.md`) distingue réponse simple, explication, décision, audit/revue, livraison et avancement. Ce sont des repères de rédaction ; les champs des artefacts durables et les critères de validation gardent leurs exigences propres.
- Le diagnostic charge posture/initiative quand le sujet le nécessite. Le contrat de style reste requis avant une clôture significative ; la gate garde les exigences communes de `.ai/index.md`. Les résultats de lecture encore à jour sont réutilisés.
- Chaque question adressée à l'utilisateur se termine par le modèle conseillé pour la suite, son niveau de réflexion et une raison courte. Si ce choix dépend d'une option, la condition est explicite. Sans délégation utile, la ligne indique le modèle courant, sans inventer son nom ou son niveau.
- Le choix du modèle et du niveau des agents délégués est autorisé selon difficulté, risque et coût attendu, dans les limites des réglages disponibles et des choix explicites de l'utilisateur. Une recommandation n'est ni un lancement, ni un changement du modèle de la conversation en cours.
- Le contexte transmis et le nombre de délégations restent proportionnés au travail. Le condensé est raccourci pour accueillir cette règle sans augmenter sa longueur ; aucune économie réelle de tokens n'est affirmée sans mesure.
- Une question expose l'enjeu, les conséquences des options viables et la recommandation motivée ; l'agent attend la réponse avant la suivante. Une information découvrable n'est pas renvoyée à l'utilisateur, et un fait manquant n'entraîne pas un faux questionnaire à choix multiples.
- Un accord non ambigu (« go », « OK ») valide le travail proposé et le modèle/niveau annoncés. L'agent les utilise sans redemander et sans élargir le périmètre autorisé. Tout changement de réglage déjà validé, y compris pour indisponibilité, exige de proposer le remplacement et d'attendre un nouvel accord.
- Les messages omettent les rubriques vides, le récapitulatif répétitif et la prochaine action artificielle. Les limites importantes et les preuves utiles restent visibles ; les rapports détaillés peuvent rester dans un artefact lié.
- Transparence : à la première lecture d'une fiche, d'une règle, d'un overlay ou d'un workflow dans le tour, l'agent annonce en une ligne le contexte chargé, y compris le cas négatif « aucune fiche ne couvre ce chemin » (signal de `touches:` manquant) et le cas « déjà chargée plus haut » (dédup par session). Au début d'un skill, il nomme le workflow retenu. Avant une délégation, il annonce le nombre d'agents et, pour chacun, rôle, mission et lecture seule ou write-set. Devant un conflit entre une règle et une instruction, il cite les deux, dit l'arbitrage et le trace dans la fiche couvrante, avec un `NOTE:` dans le code si l'écart y vit.
- Limite de parité connue : Codex n'a pas de hook PreToolUse (`.codex/hooks.json` : UserPromptSubmit et Stop seulement), donc l'annonce des fiches par chemin n'y est garantie que par les lectures explicites de l'agent ; la ligne reminder est identique des deux côtés.

## Contrats

- Fichiers agent :
  - `template/.ai/agent/posture.md.jinja`
  - `template/.ai/agent/initiative-contract.md.jinja`
  - `template/.ai/agent/response-style.md.jinja` — porte la section balisée `<!-- BEGIN AIC-RESTITUTION-CONDENSE -->` … `<!-- END AIC-RESTITUTION-CONDENSE -->`, le volet précision technique et l'exemple avant/après.
- Output style Claude :
  - `template/.claude/output-styles/aic-restitution.md.jinja` (rendu `.claude/output-styles/aic-restitution.md`) — frontmatter `name`, `description`, `keep-coding-instructions: true` ; corps = condensé canonique. Activation via `outputStyle` dans `.claude/settings.json` (lot core, fiche `core/template-engine`).
- Skill Claude : `template/.claude/skills/aic-diagnose/SKILL.md.jinja` + `workflow.md.jinja`.
- Compatibilité Codex : condensé rendu dans AGENTS.md (fiche `core/agents-md-shim-canonical`) ; ancre par tour via `pre-turn-reminder.sh` (hook UserPromptSubmit Claude et Codex).
- Mesure contexte : `measure-context-size.sh` compte désormais le condensé et l'ancre — budget acté ci-dessus.
- Transparence : `template/.ai/agent/response-style.md.jinja` § « Transparence du contexte et des délégations » (hors bloc condensé, donc sans effet sur `check-shims`) ; `template/.ai/agent/initiative-contract.md.jinja` § « Conflit entre une règle et une instruction » ; `template/.ai/workflows/subagent-contract.md.jinja` § « Annonce avant lancement » (fiche propriétaire `workflow/subagent-contract`) ; ligne « Transparence » de `template/.ai/reminder.md.jinja` FR/EN (fiche propriétaire `workflow/pre-turn-reminder`, rendu runtime `core/dogfood-runtime-sync`).

## Décisions

- **2026-09-08 — Lot transparence** : origine, analyse comparée d'un CLAUDE.md tiers (arbres « Rules loaded » et « agents dispatched », conflit de règle annoncé). Reprise dans cette fiche plutôt que nouvelle fiche : règle B0 du budget méta-process (`.ai/guardrails.md`) avec trois fiches workflow en review, et même objectif/DONE que la preuve live R1/R4 — les annonces rendent le contrat observable dans un transcript. Porteur par tour = une ligne du reminder ; condensé `AIC-RESTITUTION-CONDENSE` intact. `.ai/rules/workflow.md` exclu (cinq propriétaires directs, ex-aequo pour la fraîcheur) ; directive dans l'en-tête du hook `features-for-path.sh` différée (scope core, fiche `core/session-injection-dedup` en review). Registre pilot : item R6.
- **2026-09-07 — Refonte autorisée** : le « go » utilisateur déclenche l'application de la proposition d'audit, avec vocabulaire courant et sobriété. Implémentation confiée à GPT-5.6 Sol, réflexion High. Les gabarits conversationnels des workflows suivent le contrat commun ; contrôles et schémas d'artefacts inchangés.
- **2026-09-07 — Modèles délégués** : accord utilisateur sur le choix autonome du modèle et du niveau ; préconisation après chaque question, y compris sans délégation. Ajout ciblé au contrat, sans appliquer encore la refonte complète des formats proposée dans l'audit.
- Couche éclatée en trois fichiers séparés (posture / initiative / style), inchangé.
- **2026-08-07 — Révision des décisions de mai** : la démotion totale hors Pack A (`ea1adac`) avait éteint le contrat de restitution (aucun chargement en flux normal, styles natifs divergents Claude/Codex, retour UX négatif). Nouveau modèle : **condensé session + ancre par tour + complet on-demand**, au lieu de « tout on-demand » (mai) ou « tout en Pack A » (avant mai). Le coût est borné et mesuré ; la profondeur reste juste-à-temps.
- Pas de skill côté Codex : lecture naturelle de `.ai/agent/*`, inchangé.
- Surface Claude/Codex orientée intentions (`frame/status/diagnose/review/ship`), inchangé.

## Validation

- `check-shims.sh` : blocs `AIC-RESTITUTION-CONDENSE` d'`AGENTS.md` et de l'output style strictement égaux à la source canonique.
- `check-dogfood-drift.sh` : rendus runtime (`.ai/agent/*`, `.claude/output-styles/*`) alignés sur le template.
- `check-skills-parity.sh` : surfaces `.claude/skills` / `.agents/skills` alignées (chargement clôture inclus).
- `measure-context-size.sh` : mesure de l'injection par tour ; comparaison séparée du condensé et du contrat complet avant/après édition. Aucune assimilation entre caractères, estimation de tokens et facturation réelle.
- `check-feature-docs.sh --strict workflow/agent-behavior` : fiche cohérente.
- `smoke-test.sh` / `copier copy` : rendu Jinja sans erreur, output style généré quand `claude` est sélectionné.
- Preuve de bout en bout (registre pilot) : mêmes demandes dans Claude et Codex, réponses adaptées au besoin et questions expliquées une par une, vocabulaire courant et preuves accessibles — consignée au registre avant clôture du chantier.
- Lot modèles : relire les cas question avec délégation, sans délégation, option conditionnelle et modèle indisponible ; vérifier les copies du condensé, le rendu Copier et la fraîcheur documentaire. Les contrôles structurels ne prouvent pas l'application systématique sur des conversations réelles.
- Lot transparence : `check-shims.sh` (condensé intact), `check-dogfood-drift.sh` (runtime = template sur les quatre surfaces), `measure-context-size.sh` avant/après (reminder statique 904 → 1099 octets ; injection par tour 1411 → 1606 caractères, estimation 352–470 → 401–535 tokens), `tests/unit/test-pre-turn-reminder-compact.sh`, `check-feature-docs.sh --strict workflow/agent-behavior`, `check-feature-freshness.sh --worktree --strict`. Preuve live du lot : deux transcripts Claude/Codex sur un même prompt montrant les annonces, consignés au registre pilot (R6). DONE du lot = annonces observées + budget re-mesuré + contrôles verts ; les contrôles structurels ne prouvent pas l'application en conversation.

## Cross-refs

- `workflow/claude-skills` : conventions `SKILL.md.jinja` + `workflow.md.jinja`.
- `workflow/intentional-skills` : chargement du contrat complet par `aic-ship`/`aic-review` à la clôture.
- `workflow/codex-hooks-parity` : ancre par tour côté Codex (hook UserPromptSubmit, généré par défaut depuis la révision R5).
- `core/agents-md-shim-canonical`, `core/dogfood-runtime-sync`, `core/template-engine` : rendus consommateurs du condensé (lot core).
- Registre de pilotage : `.docs/pilots/2026-08-07-retour-ux-restitution.md`.

## Historique / décisions

- 2026-09-08 — **Lot transparence** (cadrage `aic-frame` niveau high, go utilisateur) : contrats `response-style.md` et `initiative-contract.md`, contrat subagents et reminder FR/EN étendus avec leurs miroirs ; `touches_shared` += `.ai/workflows/subagent-contract.md` (+ miroir). HANDOFF workflow → core pour le rendu runtime du reminder (`core/dogfood-runtime-sync`), confirmé au cadrage. Mesures et contrôles dans le worklog. Aucun commit dans ce lot ; preuve live R6 à consigner avec R1/R4.
- 2026-09-07 — Refonte complète appliquée avec GPT-5.6 Sol High : messages adaptés au besoin, vocabulaire courant, questions expliquées une par une, accord lié au modèle annoncé et réutilisation du contexte. Contrats, workflows et templates alignés ; contrôles documentaires, rendu Copier et smoke test complet PASS. La preuve de lisibilité en usage réel reste ouverte ; aucune économie facturée de tokens n'est déduite des mesures de texte.
- 2026-09-07 — Accord sur le choix des modèles délégués et la ligne de préconisation après chaque question. Contrats de style/initiative et copies session/template alignés ; HANDOFF de propagation vers les surfaces core consigné dans le worklog. Gate documentaire, test de parité et rendu Copier PASS dans le worktree ; aucune clôture du chantier de lisibilité antérieur.
- 2026-05-03 — Création de la couche comportementale en trois fichiers séparés et d'un skill `/aic-diagnose`. Décision : Pack A référence la couche, le reminder ne l'injecte pas.
- 2026-05-03 — Compatibilité Claude/Codex explicitée (skill vs lecture naturelle) ; dogfooding synchronisé ; `README.md` en `touches_shared` ; surface orientée intentions ; logique procédurale déplacée sous `.ai/workflows/`.
- 2026-05-03 — `response-style.md` : contrat de clôture de tâche adaptatif compact/structuré.
- 2026-05-04 — Lean Codex : `.ai/agent/*` sort du Pack A (`ea1adac`), couche disponible on-demand uniquement.
- 2026-07-03 — DONE. Couche confirmée on-demand ; aucune charge Pack A ni reminder.
- 2026-08-07 — **Réouverture (chantier restitution, pilot `2026-08-07-retour-ux-restitution`)** : le retour UX multi-projets prouve que le contrat on-demand n'est jamais chargé en flux normal (réponses confuses, divergence Claude/Codex, imprécision technique). Révision actée : condensé canonique session (output style Claude + bloc AGENTS.md) + ancre 1 ligne par tour + contrat complet chargé à la clôture par `aic-ship`/`aic-review`. Invariants, périmètre, budget contexte et validation réécrits en conséquence ; `touches` += `.claude/output-styles/**` (×2). Les invariants de mai (« jamais dans les shims », « reminder inchangé ») sont remplacés par la distinction condensé/complet.
- 2026-08-08 — **Diagnostic R3 (Fix A)** : le volet « Précision technique » de `response-style.md` (+ miroir) gagne la règle des chiffres publiés — re-mesure après la dernière édition, commande et contexte d'exécution publiés, chiffre hérité d'un autre agent re-exécuté et jamais recopié. Le contrat détaillé vit dans `workflow/evidence-discipline` § « Chiffres publiés » ; ce volet en est la projection côté style de réponse. Section hors bloc `AIC-RESTITUTION-CONDENSE` : aucun impact sur la parité des trois rendus.
- 2026-08-07 — **Correction post-review** : la source unique devient un invariant exécutable (`check-shims` compare les blocs balisés ; `check-dogfood-drift` couvre désormais `.claude/output-styles/**`). Budget corrigé depuis la mesure réelle du script sur le repo source : +146 caractères, statique 560 → 706, estimation ~37–49 tokens/tour. Phase normalisée à `review` ; lots 1+2 livrés, preuves R1/R4 et diagnostic R3 encore ouverts.
