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
  - .ai/workflows/subagent-lots.md
  - template/.ai/workflows/subagent-lots.md.jinja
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
  - tri après retour des agents
  - suffisant à continuer bloqué
  - continuer un agent plutôt que le relancer
  - retour des agents au fil de l'eau
  - quand relancer un agent neuf plutôt que le continuer
  - chantier en plusieurs lots trop cher en jetons
  - revues adverses en série sur un même lot
  - même famille de constats qui revient
  - lot de tête avant les lots parallèles
  - coordinateur qui arbitre au lieu de tout faire
  - lancer la suite complète avant de rendre la main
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
  step: "règles « Reprendre ou relancer un agent » et « Chantier en plusieurs lots » ajoutées le 2026-11-06 (pilot 2026-11-06-cout-chantier-multi-lots) ; plafond d'historique d'environ 250 000 jetons (repère estimatif 25ᵉ à 58ᵉ appel, une seule session), modèle fixé au lancement et verdicts du parcours de revue recopiés ajoutés le 2026-12-02 ; preuves live encore attendues pour l'identité, le tri et le chantier en plusieurs lots"
  blockers: []
  resume_hint: "dans une session Claude puis une session Codex, observer une délégation complète : annonce avec l'identité (emoji, poste, sujet, modèle et niveau s'ils sont connus), première ligne Agent: de la sortie, retour rapporté dès la fin de l'agent avec le nombre d'agents restants, ligne de tri (suffisant, à continuer, bloqué), un retour jugé insuffisant suivi de la continuation du même agent, préfixe des passages rapportés ; vérifier côté Codex la notification de fin et la continuation d'un agent ouvert ; consigner les deux échanges au worklog puis refermer via aic-ship. Pour le contrat de retour de lot du 2026-12-02 : observer un lot réel qui recopie les verdicts de son parcours (débat ou revue adverse) et un agent qui rend la main avant environ 250 000 jetons, et re-mesurer ce plafond sur une seconde session. Reste aussi la preuve live de l'item C5 (briefing par pointeurs, registre pilot 2026-09-12-cout-execution-agents) et, sur le prochain chantier en plusieurs lots, la mesure du pilot 2026-11-06-cout-chantier-multi-lots : revues par lot, reprises d'agent, consommation des agents de code avec aic usage-claude"
  updated: 2026-12-28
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

- **2026-12-02 — Revirement : plafond chiffré d'historique, modèle fixé au lancement, retour de lot avec les verdicts de son parcours (registre `.docs/pilots/2026-09-12-cout-execution-agents.md`, mesure du 2026-12-02)** : la décision du 2026-11-06 écartait un seuil chiffré en jetons, au motif que la taille de contexte n'est pas observable partout. Mesuré le 2026-12-02 sur une session Claude Code de bob-cadrage (1 session Opus, 30 sous-agents Sonnet), la relecture de l'historique fait 66 % du coût pondéré des agents et 14 agents sur 30 ont dépassé 250 000 jetons : le plafond d'environ 250 000 jetons est donc adopté (au-delà, session neuve avec texte de reprise, ou `PARTIAL` puis agent neuf). Quand l'outil n'affiche pas la taille, il n'existe pas de mesure fiable : le plafond a été franchi entre le 25ᵉ et le 58ᵉ appel (médiane au 38ᵉ), repère estimatif tiré d'une seule session, et dans le doute l'agent rend la main à la fin de l'étape en cours. Le modèle et le niveau se fixent au lancement d'une session séparée (sans réglage, elle hérite de ceux du coordinateur). Le retour de lot recopie les lignes de verdict de son parcours : `BASELINE:` pour tout lot qui écrit du code, `REVIEW_EVIDENCE:` dans les deux parcours, `ADVERSE_REVIEW:` seulement pour la revue adverse, et pour le débat l'issue `consensus_auto` (`.ai/workflows/dev.md`, étape 6) avec la preuve `source: ai-debate` que `REVIEW_EVIDENCE:` valide ; sans la preuve de son parcours, le retour est 🔁 à continuer. La note de retour d'une session séparée s'ouvre par le verdict et le chemin du fichier de suivi. Valeurs valables à l'heure de la mesure : la session mesurée appartient à un autre dépôt et peut encore grandir.

- **2026-11-06 — Reprise d'agent et chantier en plusieurs lots (pilot `.docs/pilots/2026-11-06-cout-chantier-multi-lots.md`)** : une migration réelle en quatre lots a consommé environ 3,2 millions de jetons pour ses seuls agents de code (chiffres rapportés par les agents, lectures de cache probablement comprises) et 21 revues adverses. Ce contrat y contribuait : « Continuer avant de relancer » n'avait aucune limite, alors qu'un agent continué relit tout son historique à chaque appel. Remplacé par « Reprendre ou relancer un agent » : continuer seulement juste après le retour, sur sa propre mission, sur des fichiers déjà lus et au plus deux fois ; sinon agent neuf avec brief court (worktree, chemin de la revue, constats par numéro). Nouvelle section « Chantier en plusieurs lots » : le lot porte sa boucle et rend un retour court ; le coordinateur arbitre et confie fusion sans conflit, gates, recette et PR ; lot de tête avant le parallèle quand un besoin est partagé ; une revue par lot au moyen qu'exige son niveau (débat `risky` conservé), `go avec réserves` livre, une ronde puis arrêt humain ; famille de constats récurrente traitée par sa cause commune ; suite complète lancée par le worker avant `DONE`. Placé ici plutôt que dans une nouvelle fiche : B0 gèle les nouvelles fiches `workflow/*` (`.ai/guardrails.md`), et ce contrat est lu au moment de déléguer, donc à chaque étape du chantier. Écarté : seuil chiffré en jetons (taille de contexte non observable partout ; revu le 2026-12-02, voir la décision datée plus haut), une seule revue sans exception, conflits de fusion confiés à un agent léger, sessions séparées imposées, interdiction du parallélisme. La revue de vérification dans `adverse-review.sh` relève du scope `core` et part en handoff.

- **2026-09-12 — Briefing et relecture (item C5 du registre `.docs/pilots/2026-09-12-cout-execution-agents.md`)** : le contrat encadrait la sortie d'un subagent mais pas son entrée. Mesuré sur un lot Claude Code de 36 délégations : les briefings pèsent 147 625 caractères écrits pour 39 636 rendus, soit **3,7 fois le résultat qu'ils rapportent** — et ils sont produits en sortie par le modèle le plus cher de la chaîne, puis relus à chaque appel suivant du coordinateur. Deux sections ajoutées : « Briefing » (pointeurs plutôt que contexte recopié, pas d'extrait déjà lisible depuis un chemin cité, missions voisines groupées) et « Relecture après délégation » (le coordinateur ne relit pas le write-set d'un délégué pour contrôler son travail ; il relit sur preuve manquante, check rouge, ou édition propre). Écarté : un plafond chiffré de briefing — la bonne taille dépend de la mission, et un plafond pousserait à découper en plusieurs agents, ce que la règle de groupement décourage précisément.

- Le contrat est agent-agnostique : il décrit les responsabilités, pas les APIs runtime.
- Les limites de fanout doivent privilégier la réduction de risque plutôt que le débit maximal.
- Les agents délégués ne peuvent pas remplacer la feature doc, le worklog ou les checks.

## Comportement attendu

Avant de déléguer, l'agent principal identifie le scope, le résultat attendu, les fichiers autorisés et les risques. Après délégation, il intègre les résultats, ferme les agents inutiles et documente les décisions dans la fiche concernée.

Chaque agent porte une identité visible (emoji et poste) tirée d'une distribution fixe : 🧭 Tech lead pour la session principale ; 🔎 Chercheur, 🏛️ Architecte, 🧐 Relecteur, 🛡️ Expert sécurité, 📊 Analyste pour les agents qui lisent seulement ; 🛠️ Développeur, 🧪 Testeur, ✍️ Rédacteur pour ceux qui écrivent. L'identité complète ajoute le sujet (obligatoire), puis le modèle et le niveau réellement demandés, seulement s'ils sont connus (« 🔎 Chercheur (pages, Sonnet 5, niveau moyen) ») ; le sujet distingue deux agents au même poste, un numéro ne s'ajoute que si le sujet est aussi partagé. L'identité est annoncée avant le lancement, donnée dans le briefing, placée en tête de la sortie de l'agent, et chaque passage qui rapporte son travail commence par elle ; dans un message qui mêle plusieurs voix, les phrases du Tech lead portent « 🧭 Tech lead : ». L'utilisateur sait ainsi toujours qui parle.

Chaque retour d'agent est rapporté dès que l'outil prévient le coordinateur, avec le nombre d'agents encore en cours, puis trié en une ligne : ✅ suffisant (avec la raison), 🔁 à continuer (avec les cibles), ⛔ bloqué (avec ce qui manque). Le coordinateur n'agit sur un sujet qu'après son ✅. Il continue un agent existant seulement juste après son retour, sur sa propre mission, sur des fichiers déjà lus et au plus deux fois ; une autre étape après `DONE` (correction de revue, par exemple), une troisième reprise ou une suite après une longue attente part dans un agent neuf avec un brief court. Le verdict du coordinateur prime sur l'état annoncé par l'agent, et un agent n'est fermé qu'après son ✅. Le tri s'applique même à un agent unique et ne change pas le nombre d'agents autorisé.

Dans un chantier en plusieurs lots, chaque lot enchaîne code, tests ciblés, suite complète, une revue au moyen qu'exige son niveau (débat ou revue adverse, avec leurs conditions d'arrêt respectives), au plus une ronde de correction et PR prête, puis rend un retour court (verdict, branche ou PR, une ligne par famille de constats, réserves). Le retour recopie les lignes de verdict de son parcours de revue (`BASELINE:` pour un lot qui écrit du code ; `REVIEW_EVIDENCE:` dans les deux parcours ; `ADVERSE_REVIEW:` seulement pour la revue adverse ; pour le débat, l'issue `consensus_auto` et la preuve `source: ai-debate`) ; sans la preuve de son parcours il est 🔁 à continuer. Le coordinateur arbitre l'ordre, les causes communes, les conflits de conception et le `go`, et confie le travail mécanique au barreau le plus bas qui tient.

Quand une session lancée rend la main ou attend l'utilisateur, le coordinateur lit son dernier message en entier, jamais le seul extrait de la note ; il transmet ce qu'elle a fait et prouvé, chaque demande mot pour mot quand c'est un texte à valider, sa proposition, puis son propre avis ; il pose la question dans sa session et fait suivre la réponse de l'utilisateur en citant ses mots.

Plafond d'historique : environ 250 000 jetons. Au-delà, le coordinateur ouvre une session neuve avec un texte de reprise ; un agent rend la main (`PARTIAL`) et un agent neuf reprend sur un brief court. Sans affichage de la taille, aucune mesure fiable n'existe : repère estimatif entre le 25ᵉ et le 58ᵉ appel (médiane au 38ᵉ, une seule session), et dans le doute l'agent rend la main à la fin de l'étape en cours. Le modèle et le niveau d'une session séparée se fixent à son lancement. Sa note de retour s'ouvre par le verdict et le chemin du fichier de suivi complet. Un besoin partagé par plusieurs lots est construit d'abord par un lot de tête ; une famille de constats qui revient dans deux revues est traitée par sa cause commune.

## Contrats

- Entrée worker : objectif borné, paths autorisés, fichiers interdits, checks attendus.
- Entrée explorer : question précise, lecture seule, aucune mutation.
- Identité : chaque briefing donne l'identité complète ; chaque sortie commence par `Agent: <emoji> <poste> (<sujet>[, <modèle>][, <niveau>])`, modèle et niveau seulement s'ils sont connus. Libellé de lancement : libre avec emoji quand l'outil l'accepte (Claude), sinon nom technique du poste et du sujet, sans emoji ni accents, espaces remplacés par des soulignés, suffixe `_2` en cas de doublon (`chercheur_pages`, cas Codex signalé en revue, à vérifier sur son schéma).
- Tri : une ligne de verdict par retour (✅ suffisant, 🔁 à continuer, ⛔ bloqué) avec sa raison, sans résumé du retour ; un 🔁 continue l'agent existant seulement dans les conditions de « Reprendre ou relancer un agent », sinon un agent neuf reçoit un brief court.
- Sortie minimale : résumé, fichiers lus/modifiés, risques, checks lancés ou non lancés, next step.
- Cross-scope : bloc HANDOFF obligatoire avant toute écriture dans le scope cible.
- Chantier en plusieurs lots : retour de lot court ; ligne `BASELINE:` de `check-baseline-regression.sh` dans `Checks:` d'un worker qui écrit du code, ou `skipped` avec sa raison ; lignes de verdict du parcours de revue recopiées (`REVIEW_EVIDENCE:` dans les deux parcours, `ADVERSE_REVIEW:` pour la revue adverse seulement, `consensus_auto` et preuve `ai-debate` pour le débat), faute de quoi 🔁 à continuer ; plafond d'historique d'environ 250 000 jetons ; modèle et niveau fixés au lancement d'une session séparée ; note de retour ouverte par le verdict et le chemin du suivi ; second `blocked` d'une revue rendu à l'humain.

## Validation

- `bash .ai/scripts/check-shims.sh`
- `bash .ai/scripts/check-features.sh`
- `bash .ai/scripts/check-feature-docs.sh --strict workflow/subagent-contract`
- `bash .ai/scripts/measure-context-size.sh`
- Identité des agents : dans une session Claude et une session Codex, observer l'annonce avant lancement, la première ligne `Agent:` de la sortie, le préfixe des passages rapportés, le retour au fil de l'eau et le tri de chaque retour, dont un 🔁 qui continue l'agent existant (preuve en conversation, pas encore consignée au 2026-09-23).

Preuve de clôture 2026-07-03 :

- `bash .ai/scripts/check-feature-docs.sh --strict workflow/subagent-contract` PASS.
- `bash .ai/scripts/check-shims.sh` PASS.
- `bash .ai/scripts/check-features.sh --no-write` PASS.
- `bash .ai/scripts/measure-context-size.sh` PASS.
- `bash tests/smoke-test.sh` PASS.

- Contrat de retour et plafond (2026-12-02) : `bash tests/unit/test-aic-dev-workflow-contract.sh` vérifie le texte du contrat pour les trois cas (parcours débat, parcours revue adverse, preuve manquante) ; l'application réelle sur un lot vivant reste à observer, et le plafond est à re-mesurer au-delà de la session unique mesurée.
- Relais complet par le coordinateur (2026-12-02) : `bash tests/unit/test-aic-dev-workflow-contract.sh` vérifie, dans le contrat et son miroir, les quatre éléments du relais (message entier lu, demandes mot pour mot, avis distinct du coordinateur, réponse de l'utilisateur citée). Scénario à observer sur un échange réel : une session lancée demande de valider un message de commit ; le coordinateur cite ce message sans altération, donne son avis à part, pose la question, puis renvoie la réponse de l'utilisateur entre guillemets.
- Chantier en plusieurs lots : sur le prochain chantier réel, relever par lot le nombre de revues, de reprises d'agent et de cycles rouverts par la suite complète, et la consommation des agents de code avec `aic usage-claude` ; comparer au pilot `2026-11-06-cout-chantier-multi-lots`.

## Risques

- Un contrat trop détaillé pourrait gonfler Pack A s'il est placé au mauvais endroit.
- Des règles trop spécifiques à un runtime casseraient la compatibilité multi-agent.
- Un fanout trop permissif augmenterait les collisions d'édition.

## Cross-refs

`workflow/intentional-skills` fournit la surface utilisateur commune. Cette feature ajoute le contrat d'exécution quand cette surface déclenche un travail délégué.

## Historique / décisions

- 2026-12-02 — **Relais complet par le coordinateur, preuve recalculable des repères de délégation** (demande de l'utilisateur du 2026-12-02 et réserves 1 et 3 de la relecture croisée de Codex sur la demande de fusion 65) : `.ai/workflows/subagent-contract.md` (+ miroir), « Sessions séparées », gagne le relais complet (message entier lu, demandes transmises mot pour mot, avis du coordinateur, réponse de l'utilisateur citée). L'entrée d'historique précédente distingue désormais les deux parcours de revue, comme le contrat. Les repères de 75 000, 90 000 et 250 000 jetons se recalculent depuis le dépôt : extrait chiffré sans texte et commandes dans `.docs/pilots/2026-12-02-extrait-mesure-delegation.md`, toutes les valeurs retrouvées (écart d'une unité d'arrondi sur le démarrage d'un sous-agent). Aucun script ajouté ni étendu : `usage-report.sh` appartient à d'autres domaines.
- 2026-12-28 — **Contrat raccourci, lots en annexe** (plan 3.1 accepté par Huy) : 2 972 mots ramenés à 1 004, et « Chantier en plusieurs lots » déplacé tel quel dans `.ai/workflows/subagent-lots.md`, même module `contrats` (977 mots, lus seulement pour un chantier réparti). Les huit règles d'identité en font quatre. Mesures sorties du contrat et gardées ici : un briefing pesait 3,7 fois le résultat rapporté (36 délégations, 2026-09-12) ; relecture de leur propre historique, 66 % du coût pondéré des agents (bob-cadrage, 2026-12-02, 30 agents, 14 au-delà de 250 000 jetons) ; plafond franchi entre le 25ᵉ et le 58ᵉ appel, repère d'une seule session.
- 2026-12-02 — **Plafond d'historique, modèle fixé, retour avec verdicts** (décisions validées le 2026-12-02, mesure sur une session Claude Code de bob-cadrage : 1 session Opus, 30 sous-agents Sonnet) : `.ai/workflows/subagent-contract.md` (et miroir) gagne le plafond d'environ 250 000 jetons d'historique dans « Reprendre ou relancer un agent » (rappelé dans « Chantier en plusieurs lots » ; au-delà, session neuve avec texte de reprise ou `PARTIAL` et agent neuf ; preuve : la relecture de l'historique fait 66 % du coût pondéré des agents, 14 agents sur 30 ont dépassé le seuil ; Hypothèse à re-mesurer, une seule session), l'obligation de fixer le modèle et le niveau à chaque lancement d'une session séparée (sans réglage, elle hérite de ceux du coordinateur), le retour de lot qui recopie la ligne `BASELINE:` et les lignes de verdict de son parcours de revue (`REVIEW_EVIDENCE:` dans les deux parcours ; `ADVERSE_REVIEW:` pour la revue adverse seulement ; `consensus_auto` et la preuve `ai-debate` pour le débat ; sinon 🔁 à continuer, jamais un accord de commit ; distinction précisée le 2026-12-02 après la relecture croisée de Codex) et la note de session séparée qui s'ouvre par le verdict et le chemin du suivi complet. Le ratio 3,7 fois du briefing est laissé daté, non re-mesuré. Registre : `.docs/pilots/2026-09-12-cout-execution-agents.md`.
- 2026-11-06 — **Reprise d'agent et chantier en plusieurs lots** : `.ai/workflows/subagent-contract.md` (et miroir template) remplace « Continuer avant de relancer » par « Reprendre ou relancer un agent » et ajoute « Chantier en plusieurs lots » ainsi qu'une limite de fanout sur les besoins partagés ; rappels dans `.ai/rules/workflow.md`, dans la frontière de délégation de `.ai/agent/response-style.md` (porteur `workflow/agent-behavior`) et dans la section « Lot » de `.ai/workflows/dev-annexe.md` (porteur `workflow/aic-dev-skill`). Diagnostic cause par cause et handoffs dans `.docs/pilots/2026-11-06-cout-chantier-multi-lots.md`.
- 2026-09-24 — **Précisions après revue croisée Codex (go avec réserves)** : sujet obligatoire, modèle et niveau seulement s'ils sont connus (champs optionnels marqués dans la ligne `Agent:`) ; briefing aligné sur l'identité complète ; nom technique normalisé (minuscules sans accents, soulignés, suffixe `_2` en cas de doublon) ; le verdict du coordinateur prime sur l'état annoncé par l'agent ; un agent n'est fermé qu'après son ✅ ; consigne de reprise étendue au tri et à la continuation.
- 2026-09-24 — **Tri des retours et identité enrichie** (inspiré d'un système de « scouting » d'agents partagé par l'utilisateur, proposition revue puis corrigée en session) : nouvelle section « Retour et tri » du contrat (retour au fil de l'eau, verdict ✅/🔁/⛔ par retour, action sujet par sujet, continuer avant de relancer) ; identité complétée par le sujet, le modèle et le niveau, le sujet remplaçant le numéro. Écarté : phase de reconnaissance à plusieurs agents imposée (contredit « 0 ou 1 par défaut »), deux emojis par identité, blocage de toute action jusqu'au dernier ✅, préfixe 💭 sur chaque remarque du coordinateur.
- 2026-09-23 — **Identité des agents** (demande utilisateur : savoir qui parle et qui répond) : section « Identité des agents » ajoutée au contrat, avec une distribution fixe emoji + poste (🧭 Tech lead pour la session principale ; 🔎 Chercheur, 🏛️ Architecte, 🧐 Relecteur, 🛡️ Expert sécurité, 📊 Analyste en lecture seule ; 🛠️ Développeur, 🧪 Testeur, ✍️ Rédacteur en écriture), numérotation des doublons, identité dans le briefing, ligne `Agent:` en tête du contrat de sortie, préfixe sur chaque passage rapporté. L'annonce avant lancement et la section « Transparence » de `response-style.md` citent l'identité ; le rappel par tour aussi (rendus portés par `workflow/agent-behavior`). Miroir template aligné.
- 2026-09-12 — **Briefing et relecture** : `.ai/workflows/subagent-contract.md` passe de 85 à 104 lignes (+ miroir template) avec deux sections encadrant l'entrée de la délégation, jusque-là non couverte. Les règles de fanout, de rôles et de cross-scope sont inchangées. `check-shims.sh`, `check-dogfood-drift.sh` et `check-ai-references.sh` PASS, codes capturés séparément.

- 2026-05-12 : création suite à la veille officielle Claude Code / OpenAI Codex sur subagents.
- 2026-07-03 : DONE. Contrat de délégation multi-agent maintenu on-demand, sans impact Pack A.
- 2026-09-08 : section « Annonce avant lancement » ajoutée au contrat (`.ai/workflows/subagent-contract.md` + miroir template) — lot transparence porté par `workflow/agent-behavior` : nombre d'agents, puis rôle, mission et lecture seule ou write-set par agent, avant lancement. Rôles, fanout, contrat de sortie et règle cross-scope inchangés.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.ai/rules/workflow.md` (et miroirs du modèle) reformulés — la consigne ambiguë « Avant DONE » devient trois états de fin de tâche (Lecture terminée, Modification vérifiée, Prêt à livrer) ; contrat propre à cette fiche inchangé.
