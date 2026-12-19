---
id: evidence-discipline
scope: workflow
title: Discipline de preuve — aucune affirmation sans source ni étiquette
status: done
type: contract
description: "Éliminer les suppositions des sorties d'agent : toute affirmation de fonctionnement est prouvée (code lu, commande exécutée, doc citée) ou explicitement étiquetée Hypothèse / À vérifier."
depends_on:
  - workflow/agent-behavior
  - workflow/pre-turn-reminder
touches:
  - .ai/workflows/evidence-discipline.md
  - template/.ai/workflows/evidence-discipline.md.jinja
  - .docs/features/workflow/evidence-discipline.md
  - .docs/features/workflow/evidence-discipline.worklog.md
  - .ai/workflows/feature-resume.md
  - template/.ai/workflows/feature-resume.md.jinja
touches_shared:
  - .ai/reminder.md
  - template/.ai/reminder.md.jinja
  - AGENTS.md
  - template/AGENTS.md.jinja
  - .claude/skills/aic-review/**
  - .claude/skills/aic-diagnose/**
  - .claude/skills/aic-pilot/**
  - .claude/skills/aic-frame/**
  - .agents/skills/aic-review/**
  - .agents/skills/aic-diagnose/**
  - .agents/skills/aic-pilot/**
  - .agents/skills/aic-frame/**
  - template/.claude/skills/aic-review/**
  - template/.claude/skills/aic-diagnose/**
  - template/.claude/skills/aic-pilot/**
  - template/.claude/skills/aic-frame/**
  - template/.agents/skills/aic-review/**
  - template/.agents/skills/aic-diagnose/**
  - template/.agents/skills/aic-pilot/**
  - template/.agents/skills/aic-frame/**
  - CHANGELOG.md
product: {}
keywords:
  - étiquette hypothèse à vérifier
  - affirmation nue interdite
  - chiffre publié re-mesuré
  - fraîcheur d'un chiffre
  - supposition interdite
  - gate mécanique de véracité
  - code lu commande exécutée
  - AGENTS.md règle non négociable
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: false
    observability: false
progress:
  phase: done
  step: "discipline de preuve livrée : contrat (dont § Chiffres publiés et § Réutilisation d'une preuve, précisé le 2026-09-12 : gate rejouée, preuves d'exécution réutilisables au DONE, registre à trois champs) + hard rule Pack A (FR/EN) + wiring des 4 skills d'analyse"
  blockers: []
  resume_hint: "aucune action immédiate ; phase 2 éventuelle = evidence des analyses dans QUALITY_GATE.md ; preuve live attendue d'une preuve réutilisée avec son périmètre puis invalidée par un changement (registre pilot 2026-09-12-cout-execution-agents, item C7)"
  updated: 2026-09-12
---

# Discipline de preuve — aucune affirmation sans source ni étiquette

## Résumé

Les agents ont tendance à « supposer » des fonctionnements pendant les analyses.
Cette feature introduit une exigence transverse : toute affirmation de
fonctionnement est **Prouvée** (fichier:ligne, commande exécutée, doc officielle,
mesure) ou explicitement étiquetée **Hypothèse** / **À vérifier**. L'affirmation
nue est interdite.

## Objectif

Rendre les analyses d'agent fiables par construction : l'utilisateur doit pouvoir
distinguer d'un coup d'œil le prouvé du supposé, et une supposition ne doit jamais
se déguiser en fait. La discipline existait par fragments (table des incertitudes
d'`aic-frame`, colonne `evidence` du registre natif, evidence build/tests avant
DONE) ; cette feature la généralise à toute sortie d'agent.

## Périmètre

### Inclus

- Le contrat transverse `.ai/workflows/evidence-discipline.md` : les trois étiquettes, leurs exigences, l'interdit de l'affirmation nue.
- Une hard rule dense injectée à chaque tour (`.ai/reminder.md`, FR + EN) et portée par `AGENTS.md` (tous agents, y compris lecture native Cursor/Copilot).
- Le wiring dans les règles non négociables des quatre skills d'analyse : `aic-review`, `aic-diagnose`, `aic-pilot`, `aic-frame` (Claude + Codex + miroirs template).

### Hors périmètre

- Tout gate mécanique de véracité : un script ne peut pas vérifier qu'une affirmation est vraie, et les hooks LLM-juges sont interdits (`workflow/codex-hooks-parity`).
- La couche posture on-demand (`.ai/agent/*`) : la règle est une hard rule, pas un conseil de style ; l'invariant de `workflow/agent-behavior` (rien de comportemental on-demand dans le Pack A) n'est pas remis en cause.
- L'extension à `QUALITY_GATE.md` (evidence des analyses avant review) : phase ultérieure éventuelle.

### Granularité / nommage

Une fiche pour le contrat de preuve transverse. Les formats de sortie détaillés
restent portés par les fiches des skills (`workflow/intentional-skills`,
`workflow/claude-skills`).

## Invariants

- Le Pack A reste lean : la hard rule tient en une ligne dans le reminder et `AGENTS.md` reste sous sa borne `check-shims` (30 lignes depuis le chantier restitution du 2026-08-07 ; 15 pour les shims dérivés).
- La règle est identique pour tous les agents ; seul le canal diffère (reminder par tour pour Claude/Codex, `AGENTS.md` pour tous).
- L'étiquette Hypothèse est une soupape, pas une échappatoire : une hypothèse qui peut changer la décision, la route ou le DONE devient bloquante (règle héritée d'`aic-frame`).
- Aucune promesse de garantie mécanique : l'enforcement est comportemental et structurel, et documenté comme tel.

## Décisions

- **2026-09-12 — Réutilisation d'une preuve (item C7 du registre `.docs/pilots/2026-09-12-cout-execution-agents.md`)** : le contrat exigeait de produire et de re-mesurer une preuve, jamais de savoir quand une preuve déjà obtenue reste valable — d'où des vérifications rejouées par principe, à coût plein. Règle ajoutée : une preuve d'exécution reste valable tant que le delta qu'elle couvre n'a pas bougé, sous trois conditions — périmètre nommé (chemins, commit), invalidation explicite dès qu'un de ces chemins change (le doute vaut invalidation), et exclusion du DONE où la quality gate se rejoue toujours. Écarté : un cache mécanique de résultats de checks — mesuré sans intérêt dans ce dépôt (`aic ship` : 23 s, 2 738 caractères de sortie), et un cache faux est plus dangereux qu'une re-exécution lente.

- La règle vit dans les hard rules (reminder + AGENTS.md), pas dans `.ai/agent/posture.md` : une règle on-demand ne changerait pas le comportement par défaut, or c'est précisément le comportement par défaut qui est en cause.
- `AGENTS.md` reste à 15 lignes en condensant le paragraphe « Shim lean » (2 lignes → 1) plutôt qu'en montant la limite `MAX_LINES` de `check-shims` — le contrat lean est préservé.
- Trois étiquettes seulement (Prouvé / Hypothèse / À vérifier), calquées sur le précédent FAIT/INTERPRÉTATION/OPINION d'ANALYSE.md mais orientées action.
- Le wiring des skills passe par leurs sections NON-NEGOTIABLE (une ligne par skill, pointant le contrat), pas par une réécriture des formats de sortie.

## Comportement attendu

Un agent qui analyse, review, diagnostique ou cadre étiquette chaque affirmation
de fonctionnement : source citée si prouvée, « Hypothèse — à vérifier via X »
sinon. En exploration, les hypothèses étiquetées sont acceptables ; près d'une
décision ou d'un DONE, elles doivent être converties en preuves ou en blocages
explicites. Un agent sans injection par tour (Gemini) reçoit la règle via
`AGENTS.md` uniquement — fiabilité moindre, assumée.

## Contrats

- Contrat canonique : `.ai/workflows/evidence-discipline.md` (+ miroir template), § « Chiffres publiés » inclus (fraîcheur, contexte, provenance).
- Hard rule (reminder FR) : « Aucune supposition : tout fonctionnement affirmé est prouvé (code lu, commande exécutée, doc citée) ou marqué “Hypothèse — à vérifier”. »
- Hard rule (reminder EN) : « No assumptions: any claimed behavior is proven (code read, command run, doc cited) or flagged “Hypothesis — to verify”. »
- Skills d'analyse : une règle non négociable référençant le contrat.

## Validation

- `bash .ai/scripts/check-shims.sh` — AGENTS.md sous sa borne (30 lignes), auto-suffisant, Pack A lean.
- `bash .ai/scripts/check-feature-docs.sh --strict workflow/evidence-discipline`.
- `bash tests/unit/test-agents-md-self-sufficient.sh` — hard rules inline préservées.
- `bash tests/smoke-test.sh` — étapes reminder ([3/28], i18n [23/28]) avec la nouvelle ligne FR/EN.
- `bash .ai/scripts/measure-context-size.sh` — coût par tour mesuré avant/après (impact attendu ≈ +90 caractères).
- `bash .ai/scripts/check-dogfood-drift.sh` — parité runtime/template.

## Risques

- Règle comportementale : efficacité réelle non garantie à 100 % — assumé, documenté dans le contrat (« discipline outillée, pas garantie machine »).
- Paralysie d'analyse si la règle est lue comme « tout prouver » : l'étiquette Hypothèse est la soupape explicite.
- Dérive de la ligne dense du reminder au fil des éditions : le contrat canonique reste la référence, la ligne ne fait que pointer la discipline.

## Cross-refs

- `workflow/agent-behavior` : la couche posture reste on-demand ; cette fiche place la règle au niveau hard rule sans violer l'invariant de non-gonflement du Pack A.
- `workflow/pre-turn-reminder` : canal d'injection par tour de la hard rule.
- `workflow/codex-hooks-parity` : le reminder atteint aussi Codex via `enable_codex_hooks` ; les gates LLM restent interdits.
- `workflow/intentional-skills` : possède les skills d'analyse dont les règles non négociables sont étendues.

## Historique / décisions

- 2026-09-12 — **Registre de reprise et nature de la preuve** : Registre de reprise (emplacement, dix champs, repère pas preuve) et nature de la preuve (quatre sources) ajoutés à partir de la rétro Stade menée dans bob-cadrage : duplication du stade 16 réussie en base malgré un crash React (`ticketing.apps/docs/reference/migration/ticketing-settings-stadiums/runtime-admin-sts-alignment-20260911.md:65-76`) ; reprise Stade reconstruite depuis trois JSON de fixtures dispersés. `feature-resume` lit le registre avant le worklog.

- 2026-09-12 — **Réutilisation d'une preuve** : `.ai/workflows/evidence-discipline.md` gagne un § « Réutilisation d'une preuve » (table à trois exigences) entre « Chiffres publiés » et « Application », 44 → 63 lignes avec son miroir template. La règle de provenance est explicitement maintenue pour une preuve héritée. Ni le reminder ni `AGENTS.md` ne changent : la réutilisation est une règle de contrat, pas une hard rule par tour. `check-shims.sh`, `check-dogfood-drift.sh` et `check-ai-references.sh` PASS.

- 2026-07-06 (clôture) : livré en 4 commits — contrat, hard rule Pack A (AGENTS.md maintenu à 15 lignes par condensation, reminder 560 chars mesurés), wiring des 4 skills (16 fichiers, parité Claude/Codex vérifiée par diff), docs. Preuves : check-shims PASS, test-agents-md-self-sufficient PASS, check-feature-docs --strict PASS, check-dogfood-drift PASS, smoke complet PASS (étapes [3/28] et i18n [23/28] incluses), measure-context-size exécuté.

- 2026-08-08 (**diagnostic R3**, pilot `2026-08-07-retour-ux-restitution`) : le contrat gagne un § **« Chiffres publiés »** (fraîcheur / contexte / provenance) et la hard rule du reminder est étendue de 50 caractères (« un chiffre publié est re-mesuré, jamais recopié », FR + EN). Cause diagnostiquée : la règle interdisait l'affirmation nue mais n'exigeait ni de **re-mesurer** après la dernière édition, ni de publier le **contexte** d'exécution, ni de re-exécuter un chiffre **hérité** — trois trous par lesquels les deux agents sont passés le même jour. Exhibits : Codex a publié « mesure reproductible : 535 → 674, +139 » (non reproductible sur le repo source, réel 560 → 706, +146) ; Claude a publié « AGENTS.md : 28 lignes » par arithmétique mentale sur une mesure périmée (réel : 27). Aucun des deux n'enfreignait la lettre de la règle d'alors. Volet correspondant ajouté à `response-style.md` § Précision technique (+ miroir). L'enforcement reste comportemental — limite déjà documentée, inchangée.
- 2026-07-06 : création après cadrage `aic-frame` (niveau high, demande utilisateur « primordiale » : éliminer les suppositions). Décisions clés : hard rule dans le Pack A plutôt que posture on-demand ; AGENTS.md condensé plutôt que limite montée ; trois étiquettes orientées action ; enforcement honnêtement décrit comme comportemental + structurel, jamais mécanique.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.ai/workflows/evidence-discipline.md` (et miroirs du modèle) reformulés — la consigne ambiguë « Avant DONE » devient trois états de fin de tâche (Lecture terminée, Modification vérifiée, Prêt à livrer) ; contrat propre à cette fiche inchangé.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `.ai/workflows/feature-resume.md`. Comportement propre à cette fiche inchangé.
- 2026-12-19 (règles contradictoires, sujet 4, `docs/audit/2026-12-19-inventaire-regles.md`) : `.ai/workflows/feature-resume.md` et son miroir ne demandent plus « Je reprends ici, d'accord ? » quand la reprise est sans ambiguïté ; l'agent résume l'état puis avance. Les questions restent dues à plusieurs candidats, quand tout est bloqué, au-delà de 14 jours ou si le journal contredit la phase. Contrat propre à cette fiche inchangé.
