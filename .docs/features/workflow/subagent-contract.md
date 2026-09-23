---
id: subagent-contract
scope: workflow
title: Contrat subagents multi-agent
status: active
depends_on:
  - workflow/intentional-skills
touches:
  - .ai/rules/workflow.md
  - template/.ai/rules/workflow.md.jinja
  - .ai/workflows/subagent-contract.md
  - template/.ai/workflows/subagent-contract.md.jinja
touches_shared:
  - README.md
  - README_AI_CONTEXT.md
  - template/README_AI_CONTEXT.md.jinja
product: {}
keywords:
  - déléguer du travail à un autre agent
  - write-set disjoint entre agents
  - agent explorer en lecture seule
  - HANDOFF avant toute écriture cross-scope
  - limiter le fanout et les collisions
  - sortie exploitable sans relire le contexte
  - un seul scope primaire actif
  - savoir quel agent parle
  - emoji et poste de chaque sous-agent
  - tech lead chercheur développeur testeur
external_refs:
  claude_code_subagents: "https://code.claude.com/docs/en/sub-agents"
  codex_subagents: "https://developers.openai.com/codex/subagents"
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
  step: "identité des agents (emoji et poste fixes) ajoutée au contrat le 2026-09-23 ; fiche rouverte en attente de la preuve en conversation"
  blockers: []
  resume_hint: "dans une session Claude puis une session Codex, observer une délégation : annonce avec emoji et poste, première ligne Agent: de la sortie, préfixe des passages rapportés ; consigner les deux échanges au worklog puis refermer via aic-ship. Reste aussi la preuve live de l'item C5 (briefing par pointeurs, registre pilot 2026-09-12-cout-execution-agents)"
  updated: 2026-09-23
type: feature
---

# Contrat subagents multi-agent

## Résumé

Formaliser un contrat local pour l'usage des subagents Claude, Codex ou équivalents afin de préserver un scope primaire unique, des écritures disjointes et des handoffs explicites.

## Objectif

Les runtimes modernes permettent de déléguer du travail à plusieurs agents. Sans contrat repo-local, cette capacité peut augmenter les collisions, mélanger les scopes et rendre les reprises moins fiables. Cette feature fixe les règles communes.

## Périmètre

### Inclus

- Définir les rôles autorisés pour les agents délégués.
- Décrire les limites de parallélisme, de write-set et de restitution.
- Relier tout changement cross-scope à un HANDOFF explicite.
- Documenter le comportement attendu dans les workflows et la documentation utilisateur.

### Hors périmètre

- Ajouter un orchestrateur externe ou une file de jobs.
- Imposer une implémentation spécifique à Claude ou Codex.
- Modifier les scripts de feature mesh ou la quality gate.
- Changer Pack A ou charger des skills par défaut.

### Granularité / nommage

Cette fiche couvre le contrat de délégation multi-agent. Les hooks Codex et la politique MCP vivent dans des fiches séparées car leurs risques et validations diffèrent.

## Invariants

- Un seul scope primaire reste actif dans la session source.
- Un agent worker reçoit un write-set explicite et disjoint.
- Un agent explorer est lecture seule.
- Tout changement de scope passe par HANDOFF avant édition.
- La sortie d'un agent délégué doit être exploitable sans relire tout son contexte.

## Décisions

- **2026-09-12 — Briefing et relecture (item C5 du registre `.docs/pilots/2026-09-12-cout-execution-agents.md`)** : le contrat encadrait la sortie d'un subagent mais pas son entrée. Mesuré sur un lot Claude Code de 36 délégations : les briefings pèsent 147 625 caractères écrits pour 39 636 rendus, soit **3,7 fois le résultat qu'ils rapportent** — et ils sont produits en sortie par le modèle le plus cher de la chaîne, puis relus à chaque appel suivant du coordinateur. Deux sections ajoutées : « Briefing » (pointeurs plutôt que contexte recopié, pas d'extrait déjà lisible depuis un chemin cité, missions voisines groupées) et « Relecture après délégation » (le coordinateur ne relit pas le write-set d'un délégué pour contrôler son travail ; il relit sur preuve manquante, check rouge, ou édition propre). Écarté : un plafond chiffré de briefing — la bonne taille dépend de la mission, et un plafond pousserait à découper en plusieurs agents, ce que la règle de groupement décourage précisément.

- Le contrat est agent-agnostique : il décrit les responsabilités, pas les APIs runtime.
- Les limites de fanout doivent privilégier la réduction de risque plutôt que le débit maximal.
- Les agents délégués ne peuvent pas remplacer la feature doc, le worklog ou les checks.

## Comportement attendu

Avant de déléguer, l'agent principal identifie le scope, le résultat attendu, les fichiers autorisés et les risques. Après délégation, il intègre les résultats, ferme les agents inutiles et documente les décisions dans la fiche concernée.

Chaque agent porte une identité visible (emoji et poste) tirée d'une distribution fixe : 🧭 Tech lead pour la session principale ; 🔎 Chercheur, 🏛️ Architecte, 🧐 Relecteur, 🛡️ Expert sécurité, 📊 Analyste pour les agents qui lisent seulement ; 🛠️ Développeur, 🧪 Testeur, ✍️ Rédacteur pour ceux qui écrivent. Deux agents au même poste sont numérotés, et un numéro reste attaché au même agent toute la session. L'identité est annoncée avant le lancement, donnée dans le briefing, placée en tête de la sortie de l'agent, et chaque passage qui rapporte son travail commence par elle ; dans un message qui mêle plusieurs voix, les phrases du Tech lead portent « 🧭 Tech lead : ». L'utilisateur sait ainsi toujours qui parle.

## Contrats

- Entrée worker : objectif borné, paths autorisés, fichiers interdits, checks attendus.
- Entrée explorer : question précise, lecture seule, aucune mutation.
- Identité : chaque briefing donne l'emoji et le poste ; chaque sortie commence par `Agent: <emoji> <poste> [numéro]`. Libellé de lancement : libre avec emoji quand l'outil l'accepte (Claude), sinon nom technique du poste sans emoji (`chercheur_1`, cas Codex signalé en revue, à vérifier sur son schéma).
- Sortie minimale : résumé, fichiers lus/modifiés, risques, checks lancés ou non lancés, next step.
- Cross-scope : bloc HANDOFF obligatoire avant toute écriture dans le scope cible.

## Validation

- `bash .ai/scripts/check-shims.sh`
- `bash .ai/scripts/check-features.sh`
- `bash .ai/scripts/check-feature-docs.sh --strict workflow/subagent-contract`
- `bash .ai/scripts/measure-context-size.sh`
- Identité des agents : dans une session Claude et une session Codex, observer l'annonce avant lancement, la première ligne `Agent:` de la sortie et le préfixe des passages rapportés (preuve en conversation, pas encore consignée au 2026-09-23).

Preuve de clôture 2026-07-03 :

- `bash .ai/scripts/check-feature-docs.sh --strict workflow/subagent-contract` PASS.
- `bash .ai/scripts/check-shims.sh` PASS.
- `bash .ai/scripts/check-features.sh --no-write` PASS.
- `bash .ai/scripts/measure-context-size.sh` PASS.
- `bash tests/smoke-test.sh` PASS.

## Risques

- Un contrat trop détaillé pourrait gonfler Pack A s'il est placé au mauvais endroit.
- Des règles trop spécifiques à un runtime casseraient la compatibilité multi-agent.
- Un fanout trop permissif augmenterait les collisions d'édition.

## Cross-refs

`workflow/intentional-skills` fournit la surface utilisateur commune. Cette feature ajoute le contrat d'exécution quand cette surface déclenche un travail délégué.

## Historique / décisions

- 2026-09-23 — **Identité des agents** (demande utilisateur : savoir qui parle et qui répond) : section « Identité des agents » ajoutée au contrat, avec une distribution fixe emoji + poste (🧭 Tech lead pour la session principale ; 🔎 Chercheur, 🏛️ Architecte, 🧐 Relecteur, 🛡️ Expert sécurité, 📊 Analyste en lecture seule ; 🛠️ Développeur, 🧪 Testeur, ✍️ Rédacteur en écriture), numérotation des doublons, identité dans le briefing, ligne `Agent:` en tête du contrat de sortie, préfixe sur chaque passage rapporté. L'annonce avant lancement et la section « Transparence » de `response-style.md` citent l'identité ; le rappel par tour aussi (rendus portés par `workflow/agent-behavior`). Miroir template aligné.
- 2026-09-12 — **Briefing et relecture** : `.ai/workflows/subagent-contract.md` passe de 85 à 104 lignes (+ miroir template) avec deux sections encadrant l'entrée de la délégation, jusque-là non couverte. Les règles de fanout, de rôles et de cross-scope sont inchangées. `check-shims.sh`, `check-dogfood-drift.sh` et `check-ai-references.sh` PASS, codes capturés séparément.

- 2026-05-12 : création suite à la veille officielle Claude Code / OpenAI Codex sur subagents.
- 2026-07-03 : DONE. Contrat de délégation multi-agent maintenu on-demand, sans impact Pack A.
- 2026-09-08 : section « Annonce avant lancement » ajoutée au contrat (`.ai/workflows/subagent-contract.md` + miroir template) — lot transparence porté par `workflow/agent-behavior` : nombre d'agents, puis rôle, mission et lecture seule ou write-set par agent, avant lancement. Rôles, fanout, contrat de sortie et règle cross-scope inchangés.
