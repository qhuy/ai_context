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
  step: "frontière de délégation refondée sur trois grandeurs mesurées et échelle de niveaux de réflexion ajoutée à côté de l'échelle de modèles ; lot transparence en attente de preuve live R1/R4/R6"
  blockers: []
  resume_hint: "consigner deux transcripts Claude/Codex sur un même prompt montrant les annonces (R6), la lisibilité (R1/R4) et une recommandation de barreau inférieur depuis une session chère (registre pilot 2026-08-07-retour-ux-restitution) ; pour la frontière refondée, consigner une session où elle évite une délégation que l'ancienne règle aurait déclenchée et une où elle en déclenche une, et une délégation lancée un cran sous le niveau du coordinateur (registre pilot 2026-09-12-cout-execution-agents, items C1 et C2) ; puis aic-ship"
  updated: 2026-09-12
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
  - modèle le moins cher qui tient la tâche
  - échelle de coût des modèles
  - préférence Sonnet Opus Fable
  - préférence GPT Sol Astra
  - session ouverte sur un modèle cher
  - redescendre le modèle de session
  - mise à jour de la liste des modèles
  - frontière de délégation
  - délégation par défaut avant toute tâche
  - trois conditions rester en session
  - exploration multi-fichiers délègue par défaut
  - petites tâches en session courante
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
- L'**échelle de coût des modèles** (lot 2026-09-10) : section « Échelle de coût des modèles » de `response-style.md` (+ miroir template), table Claude / Codex ordonnée du moins cher au plus cher, et la règle de mise à jour à chaque nouvelle sortie de modèle.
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
- Chaque question adressée à l'utilisateur se termine par le modèle conseillé pour la suite, son niveau de réflexion et une raison courte. Si ce choix dépend d'une option, la condition est explicite. Le modèle recommandé est le **barreau le moins cher qui tient la tâche** selon l'échelle de coût de `response-style.md`, pas le modèle de session : « modèle courant » ne s'écrit que lorsque la session tourne déjà sur ce barreau ou plus bas et qu'aucune délégation n'est utile, sans inventer son nom ou son niveau.
- Le choix du modèle et du niveau des agents délégués est autorisé au barreau le moins cher qui tient la tâche, dans les limites des réglages disponibles et des choix explicites de l'utilisateur. Toute montée de barreau ou de niveau de réflexion est motivée dans la réponse par une raison nommée (ambiguïté, risque de casse, sécurité ou données, refactor traversant, décision produit, contrat public). Une session ouverte sur un barreau cher ne justifie pas d'y traiter tout le travail : l'agent propose alors la délégation vers un barreau inférieur, ou la redescente du modèle de session. Une recommandation n'est ni un lancement, ni un changement du modèle de la conversation en cours.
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
  - `template/.ai/agent/response-style.md.jinja` — porte la section balisée `<!-- BEGIN AIC-RESTITUTION-CONDENSE -->` … `<!-- END AIC-RESTITUTION-CONDENSE -->`, le volet précision technique, l'exemple avant/après et la table « Échelle de coût des modèles ».
- Output style Claude :
  - `template/.claude/output-styles/aic-restitution.md.jinja` (rendu `.claude/output-styles/aic-restitution.md`) — frontmatter `name`, `description`, `keep-coding-instructions: true` ; corps = condensé canonique. Activation via `outputStyle` dans `.claude/settings.json` (lot core, fiche `core/template-engine`).
- Skill Claude : `template/.claude/skills/aic-diagnose/SKILL.md.jinja` + `workflow.md.jinja`.
- Compatibilité Codex : condensé rendu dans AGENTS.md (fiche `core/agents-md-shim-canonical`) ; ancre par tour via `pre-turn-reminder.sh` (hook UserPromptSubmit Claude et Codex).
- Mesure contexte : `measure-context-size.sh` compte désormais le condensé et l'ancre — budget acté ci-dessus.
- Transparence : `template/.ai/agent/response-style.md.jinja` § « Transparence du contexte et des délégations » (hors bloc condensé, donc sans effet sur `check-shims`) ; `template/.ai/agent/initiative-contract.md.jinja` § « Conflit entre une règle et une instruction » ; `template/.ai/workflows/subagent-contract.md.jinja` § « Annonce avant lancement » (fiche propriétaire `workflow/subagent-contract`) ; ligne « Transparence » de `template/.ai/reminder.md.jinja` FR/EN (fiche propriétaire `workflow/pre-turn-reminder`, rendu runtime `core/dogfood-runtime-sync`).

## Décisions

- **2026-09-12 — Échelle des niveaux de réflexion** : origine, même audit (registre `.docs/pilots/2026-09-12-cout-execution-agents.md`, item C2). L'échelle du 2026-09-10 ne gouvernait que le modèle ; rien n'arbitrait le niveau, et la mesure montre le réglage haut partout — coordinateur **et** 36 délégués à `max` côté Claude, `high` global plus `ultra` sur 54 tours côté Codex. Règle retenue : une seconde table, même logique que les barreaux (le plus bas qui tient, montée sur raison nommée), **un agent délégué part un cran sous le coordinateur** et ne dépasse pas `high` sans raison nommée, `max`/`ultra` réservés aux cas où la correction compte plus que le coût. Niveaux inscrits d'après les valeurs réellement observées dans les transcripts des deux agents, pas d'après une documentation : Claude `low → medium → high → xhigh → max`, Codex `low → medium → high → xhigh → ultra` — l'ordre suit celui des noms. Écarté : un niveau imposé par type de tâche (le même travail change de niveau selon le risque, pas selon sa forme) ; une table par modèle (l'échelle sert à choisir, pas à cataloguer). Le condensé ne gagne pas de ligne : la ligne de délégation passe de « au barreau le moins cher qui tient » à « au barreau et au niveau les moins chers qui tiennent ». Révision routée sur la même veille que les barreaux (`workflow/ecosystem-usage-watch`), la phrase « source unique » couvrant désormais les deux tables.
- **2026-09-12 — Frontière de délégation fondée sur la mesure** : origine, audit du coût d'exécution demandé par le mainteneur sur le cas Bobv3 « Paramétrage > Séances » (registre `.docs/pilots/2026-09-12-cout-execution-agents.md`). La frontière du 2026-09-11 déclenchait sur le **type** de la tâche (« un fichier est écrit », « plusieurs fichiers lus »), critère qui ignore les deux grandeurs qui décident réellement du coût. Mesures retenues, lot Claude Code de 36 délégations : un briefing pèse **3,7×** le résultat qu'il rapporte (147 625 caractères écrits pour 39 636 rendus) et chaque agent lancé réécrit **22 936 tokens** de contexte de départ ; à l'inverse, chaque délégué a gardé **122 406 tokens** hors de la session. A/B sur une tâche de ~2 200 tokens de matière : la version en session coûte **4× moins** que la version déléguée. Règle retenue : arbitrer sur matière absorbée × appels restants × coût de coordination, regrouper plutôt que fragmenter, et ne plus faire de l'écriture d'un fichier un déclencheur à soi seul. Conservé du lot précédent : la vérification avant toute tâche, décorrélée des questions, et le régime de confirmation d'`initiative-contract.md`. Écarté : conserver le critère binaire (il force la délégation sur les micro-tâches, mesuré 4× plus cher) ; inscrire un seuil chiffré en tokens dans la règle (le seuil dépend du barreau du coordinateur et du nombre d'appels restants — les repères sont donnés datés, pas normatifs). Non traité ici, ouverts au registre : échelle d'effort (C2), bornage des sorties d'outils (C3), contrat de briefing (C5), mesure par lot (C6). Abandonnés sur mesure : dédoublonner le condensé (~0,06 $ par lot) et cacher les résultats de checks (`aic ship` : 23 s, 2 738 caractères).
- **2026-09-11 — Frontière de délégation** : origine, constat utilisateur sur un échange Codex (session GPT-6 Astra, quota 19 %) où l'utilisateur devait lui-même écrire la délégation vers un sous-agent moins cher — la règle existante ne se déclenchait qu'en fin de question (« Finir chaque question par… »), donc jamais sur un ordre direct (`git push`, `corrige ça`). Règle retenue : la vérification se fait avant toute tâche non triviale, indépendamment d'une question. Frontière objective à trois conditions cumulatives pour rester en session (aucun fichier écrit, résultat en une ou deux commandes, aucun arbitrage) ; sinon délégation par défaut au barreau le moins cher qui tient. L'exploration multi-fichiers délègue même quand elle semble courte : le levier retenu est le volume de contexte qui reste en session, pas seulement le tarif du modèle (précédent chiffré : `core/session-injection-dedup`, −82,7 % par appel en régime stable). Choix « mixte B » validé par l'utilisateur : délégation par défaut pour ce qui franchit la frontière, session courante conservée pour le reste — écarté : tout confirmer question par question (statu quo, ne corrige pas le trou) ; tout déléguer sans exception (coût d'orchestration disproportionné sur les micro-tâches). La délégation ainsi déclenchée suit le régime « Agir sans confirmation » déjà écrit dans `initiative-contract.md` (choix du modèle/niveau des délégués) : pas de confirmation supplémentaire par défaut, hors des cas déjà listés « Proposer puis attendre »/« Toujours demander confirmation ».
- **2026-09-10 — Lot échelle de coût** : origine, constat utilisateur — une session ouverte sur Fable 5.1 voyait l'agent traiter l'ensemble des tâches sur ce modèle, et la ligne « modèle courant » du contrat entérinait ce défaut. Règle retenue : recommander le barreau le moins cher qui tient la tâche, escalade seulement sur raison nommée, et proposition explicite de déléguer ou de redescendre le modèle de session quand la session tourne au-dessus du barreau visé. Ordre déclaré par le mainteneur : Claude `Sonnet 5 → Opus 5 → Fable 5.1`, Codex `GPT 5.6 Sol → GPT 6 Astra` — préférence produit, pas grille tarifaire mesurée. Emplacement de la table : dans `response-style.md` plutôt qu'un quatrième fichier `.ai/agent/`, pour garder deux sauts (condensé → contrat) au lieu de trois et un seul jeu de miroirs template. Le condensé porte le principe sans gagner de ligne ; le reminder par tour reste inchangé (règle qui ne se déclenche qu'aux questions, pas à chaque tour). Reprise dans cette fiche au titre de B0 (`.ai/guardrails.md`), même propriétaire de `.ai/agent/**`. Mise à jour de la table routée sur la veille `workflow/ecosystem-usage-watch`. Ordre confirmé contre les tarifs API first-party (skill `claude-api`) : Sonnet 5 `$2/$10` < Opus 5 `$5/$25` < Fable 5.1 `$10/$50`. **Plancher Claude = Sonnet 5** : Haiku 4.5 (`$1/$5`) est exclu, jugé trop faible pour le travail du dépôt — d'où la règle « un modèle moins cher ne gagne pas un barreau par son seul prix », qui empêche la veille de reproposer un barreau bon marché à chaque sortie sous le plancher. Aucun plancher déclaré côté Codex.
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
- Lot échelle de coût : `check-shims.sh` (condensé aligné sur les trois rendus après réécriture de la ligne modèle), `check-dogfood-drift.sh` (runtime `.ai/agent/*` = template sur les deux fichiers édités), `check-feature-docs.sh --strict workflow/agent-behavior`, `check-feature-freshness.sh`. Preuve live attendue : une session ouverte sur un barreau cher qui recommande explicitement un barreau inférieur pour l'étape suivante. Les contrôles structurels ne prouvent pas l'application en conversation.
- Lot frontière de délégation : `check-shims.sh` PASS (condensé aligné sur les six rendus après trim de la clause redondante + ajout d'une ligne) ; `check-dogfood-drift.sh` PASS (trois profils) ; `check-feature-docs.sh --strict workflow/agent-behavior` ; `check-feature-freshness.sh` (`--worktree` puis `--staged --strict` avant commit) ; `measure-context-size.sh` re-mesuré, injection par tour inchangée à 1606 caractères (reminder non touché). Budget condensé 1095 → 1251 caractères (11 → 12 lignes, marge 2 lignes avant `MAX_LINES_AGENTS=30`) ; contrat complet 11993 → 13909 caractères. Preuve live attendue : un ordre direct sans question (type `corrige ça`, `push`) suivi d'une délégation annoncée sans que l'utilisateur ait dû la demander. Les contrôles structurels ne prouvent pas l'application en conversation.

## Cross-refs

- `workflow/claude-skills` : conventions `SKILL.md.jinja` + `workflow.md.jinja`.
- `workflow/intentional-skills` : chargement du contrat complet par `aic-ship`/`aic-review` à la clôture.
- `workflow/codex-hooks-parity` : ancre par tour côté Codex (hook UserPromptSubmit, généré par défaut depuis la révision R5).
- `core/agents-md-shim-canonical`, `core/dogfood-runtime-sync`, `core/template-engine` : rendus consommateurs du condensé (lot core).
- `workflow/ecosystem-usage-watch` : canal de révision de la table « Échelle de coût des modèles » à chaque nouvelle sortie.
- Registres de pilotage : `.docs/pilots/2026-08-07-retour-ux-restitution.md` (restitution) et `.docs/pilots/2026-09-12-cout-execution-agents.md` (coût d'exécution, item C1).
- `core/session-injection-dedup` : précédent chiffré du levier « volume de contexte » dans la frontière de délégation — −82,7 % par appel sur un chemin répété (mesure d'origine 2026-08-20), −49,4 % en régime multi-chemins (re-mesure 2026-09-22, 12 éditions / 9 chemins).

## Historique / décisions

- 2026-09-22 — **Correction du précédent chiffré de la frontière et rejet d'un « cadre pour les messages »** : la re-mesure de `core/session-injection-dedup` en régime multi-chemins (12 éditions, 9 chemins) rend −49,4 % ; le −82,7 % cité le 2026-09-11 ne vaut que par appel sur un chemin répété — cross-ref alignée, entrées datées conservées. Une proposition à quatre axes (localité, bornage, briefing, signal de résidence dans le reminder) a été rejetée en revue adversariale (46 agents) : les trois premiers recopiaient la § « Frontière de délégation », `.ai/reminder.md` et `subagent-contract.md`, déjà livrés (registre 2026-09-12 : C1 à C7 livrés) ; le signal supposait un transcript qui rétrécit à la compaction (faux : `compact_boundary` appendu) et ignorait les tests de déterminisme du reminder. Mesure retenue : 6 % des sessions **Claude Code** atteignent l'auto-compact (2/35 ai_context, 9/157 bob-cadrage) — traité par habitude (bloc Compact instructions, statusLine), pas par règle. Côté Codex, 339/647 sessions (52 %) compactent, jusqu'à 14 fois — régime, pas queue : le levier y est le prompt de compaction (`compact_prompt`), non instruit ; le bloc `# Compact instructions` de `CLAUDE.md` est invisible pour Codex, qui lit `AGENTS.md`. HANDOFF core → workflow au strict nécessaire documentaire.
- 2026-09-12 — **Échelle des niveaux de réflexion** : la section « Échelle de coût des modèles » gagne une seconde table (niveaux Claude et Codex, valeurs observées en usage réel) et quatre règles — le plus bas qui tient, délégué un cran sous le coordinateur sans dépasser `high` sans raison, `max`/`ultra` réservés, et un repère daté sur le coût du raisonnement en sortie (lot Codex : 884 583 tokens de raisonnement pour 4 111 042 de sortie ; lot Claude : 36 délégués à `max` rendent 2 251 927 tokens contre 226 023 au coordinateur). La phrase « source unique de l'ordre de préférence » couvre désormais les deux tables, ce qui rattache la révision des niveaux à la veille `workflow/ecosystem-usage-watch`. Condensé sans ligne supplémentaire (12 lignes inchangées) : la ligne de délégation porte le niveau à côté du barreau. Budget re-mesuré après la dernière édition : condensé 1275 → 1293 caractères ; contrat complet 15087 → 16322 caractères, 249 → 270 lignes ; `AGENTS.md` 22 lignes non vides ; output style 18 lignes ; injection par tour inchangée à 1606 caractères. `check-shims.sh` et `check-dogfood-drift.sh` PASS, codes capturés séparément ; diff runtime/template limité à la ligne de titre.
- 2026-09-12 — **Frontière de délégation refondée sur la mesure** : la sous-section « Frontière de délégation » du contrat complet passe de trois conditions binaires à trois grandeurs (matière absorbée, appels restants, coût de coordination) suivies de quatre règles de décision, dont « regrouper plutôt que fragmenter » et « écrire un fichier ne suffit pas à déléguer » ; un encart daté porte les deux ordres de grandeur mesurés (briefing 3,7× le résultat, ~23 000 tokens rechargés par agent) avec consigne de les re-mesurer avant tout usage comme seuil. La ligne condensée est remplacée sans gagner de ligne (12 lignes inchangées) et la clause « session ouverte sur un barreau cher » perd son « par défaut » devenu incohérent. Budget re-mesuré après la dernière édition : condensé 1251 → 1275 caractères, 12 lignes ; contrat complet 13909 → 15087 caractères, 230 → 249 lignes ; `AGENTS.md` 22 lignes non vides (plafond `MAX_LINES_AGENTS=30`) ; output style 18 lignes ; injection par tour inchangée à 1606 caractères. `check-shims.sh` et `check-dogfood-drift.sh` PASS, codes capturés séparément ; diff runtime/template de `response-style.md` limité à la ligne de titre. HANDOFF workflow → core au strict nécessaire documentaire, patron `600a419`/`a9d5b0c`.
- 2026-09-11 — **Frontière de délégation** : le condensé gagne une ligne dédiée (trim de la clause redondante « viser le moins cher… déléguer plutôt que… » dans la ligne « Finir chaque question », son contenu repris et précisé dans la nouvelle ligne, propagée à l'identique sur les six rendus session/template ; 11 → 12 lignes, marge 2 lignes avant `MAX_LINES_AGENTS=30`) ; le contrat complet gagne la sous-section « Frontière de délégation » (trois conditions cumulatives pour rester en session, sinon délégation par défaut, régime de confirmation inchangé, exemple court) et reformule la clause « session ouverte sur un barreau cher » en délégation par défaut au lieu de simple proposition. `subagent-contract.md` et `initiative-contract.md` non touchés : leurs règles (autonomie/bornage de la tâche déléguée ; choix du modèle/niveau sans confirmation) restent valides sous la nouvelle frontière. HANDOFF workflow → core au strict nécessaire documentaire, patron `600a419`/`a9d5b0c` : entrée append-only dans `core/agents-md-shim-canonical`, `core/dogfood-runtime-sync` et `workflow/conversational-skills`.
- 2026-09-10 — **Fix condensé : modèle conseillé mal compris comme un changement du modèle de session** (constat remonté par un mainteneur consommateur, dépôts `bob-cadrage` et `fxp.accesscontrol`, overlay v1.3.3) : la ligne modèle du bloc `AIC-RESTITUTION-CONDENSE`, réécrite le jour même par le lot échelle de coût, ne portait ni la formule imposée « Modèle conseillé pour la suite : … » ni la clause « ne change jamais le modèle de la conversation en cours » du contrat complet (`response-style.md` § « Questions et choix du modèle ») — l'agent a donc écrit des constats de modèle courant au lieu d'une recommandation, jusqu'à ce que l'utilisateur demande explicitement lequel des deux modèles s'appliquait. Les deux éléments sont restaurés dans la ligne condensée, propagés à l'identique sur les six rendus (`.ai/agent/response-style.md`, `template/.ai/agent/response-style.md.jinja`, `AGENTS.md`, `template/AGENTS.md.jinja`, `.claude/output-styles/aic-restitution.md`, `template/.claude/output-styles/aic-restitution.md.jinja`), sans gagner de ligne (11 lignes inchangées, `check-shims.sh` PASS). Le contrat complet gagne une règle explicite sur ce que toute condensation future doit conserver mot pour mot, pour que la prochaine réécriture de cette ligne ne reperde pas la clause. HANDOFF workflow → core exécuté au strict nécessaire documentaire (entrées d'historique dans `core/agents-md-shim-canonical` et `core/dogfood-runtime-sync`) et vers `workflow/conversational-skills` pour `template/AGENTS.md.jinja`.
- 2026-09-10 — **Lot échelle de coût des modèles** : `response-style.md` § « Questions et choix du modèle » réordonnée et étendue (préférence au barreau le moins cher, raison nommée pour escalader, proposition de délégation ou de redescente du modèle de session, « modèle courant » restreint), nouvelle sous-section « Échelle de coût des modèles », exemple final rebasculé sur un modèle nommé ; `initiative-contract.md` aligné ; ligne modèle du condensé réécrite sans gagner de ligne et propagée aux trois rendus session ; six miroirs template mis à jour. `check-shims.sh` et `check-dogfood-drift.sh` PASS. Aucun commit dans ce lot.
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
