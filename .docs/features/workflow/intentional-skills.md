---
id: intentional-skills
scope: workflow
title: Skills intentionnels pour cadrage, documentation, status, review et ship
status: done
depends_on:
  - workflow/claude-skills
  - workflow/agent-behavior
touches:
  - .ai/workflows/**
  - template/.ai/workflows/**
  - .claude/skills/aic-status/**
  - .claude/skills/aic/**
  - .claude/skills/aic-document-feature/**
  - .claude/skills/aic-review/**
  - .claude/skills/aic-ship/**
  - template/.claude/skills/aic-status/**
  - template/.claude/skills/aic/**
  - template/.claude/skills/aic-document-feature/**
  - template/.claude/skills/aic-review/**
  - template/.claude/skills/aic-ship/**
  - .agents/skills/aic/**
  - .agents/skills/aic-document-feature/**
  - .agents/skills/aic-ship/**
  - template/.agents/skills/aic/**
  - template/.agents/skills/aic-document-feature/**
  - template/.agents/skills/aic-ship/**
  - .ai/scripts/check-skills-parity.sh
  - template/.ai/scripts/check-skills-parity.sh.jinja
touches_shared:
  - .ai/index.md
  - template/.ai/index.md.jinja
  - .claude/skills/aic-frame/**
  - template/.claude/skills/aic-frame/**
  - .agents/skills/aic-frame/**
  - template/.agents/skills/aic-frame/**
  - template/README_AI_CONTEXT.md.jinja
  - README_AI_CONTEXT.md
  - copier.yml
  - README.md
  - PROJECT_STATE.md
  - CHANGELOG.md
  - tests/smoke-test.sh
progress:
  phase: done
  step: "surface intentionnelle réduite et clôturée avec preuve : 6 wrappers retirés (P3), parité stricte Claude/Codex, CHANGELOG tracé"
  blockers: []
  resume_hint: "aucune action immédiate ; rouvrir seulement si la surface publique ou le trigger aic-frame changent"
  updated: 2026-07-07
type: feature
keywords:
  - wrappers Codex retirés
  - aic-feature-new introuvable
  - primitives procédurales internes
  - diagnostiquer une feature
  - parité stricte Claude Codex
  - trigger déterministe quality gate
  - surface publique réduite
  - vocabulaire utilisateur plutôt que primitives
---

# Skills intentionnels

## Résumé

La surface utilisateur recommandée expose des intentions lisibles (`frame`, `status`, `diagnose`, `document-feature`, `review`, `ship`) et garde les primitives du feature mesh comme procédures internes ou fallback explicite.

## Objectif

Réduire la friction des skills Claude en exposant des intentions utilisateur plutôt que les primitives internes du feature mesh.

Le vocabulaire utilisateur devient :

- cadrer ;
- documenter une feature ;
- voir le status ;
- diagnostiquer ;
- review ;
- ship.

Les primitives procédurales vivent sous `.ai/workflows/`. Elles restent disponibles pour Claude et Codex, mais ne sont plus exposées comme skills Claude invocables par l'utilisateur.

## Périmètre

### Inclus

- Skills publics intentionnels Claude/Codex, surface identique entre les deux agents.
- Procédures internes `.ai/workflows/*` consommées juste-à-temps par ces skills (pas de wrapper séparé à invoquer).
- Surface CLI `aic.sh` pour les agents non hookés.

### Hors périmètre

- Modifier les hooks d'auto-progression.
- Changer le modèle de frontmatter feature.
- Ajouter un nouveau scope métier.

## Comportement attendu

- Les messages suivent `workflow/agent-behavior` selon leur intention ; une question à la fois avec explication et modèle conseillé. Les champs requis des rapports, fiches et plans sont conservés dans les artefacts, sans imposer leur affichage intégral dans chaque réponse.
- `/aic-frame` cadre une tâche/feature : objectif, position, spécificités métier, spécificités techniques, plan, validation, points à confirmer.
- `/aic-status` reprend le contexte : features en cours, blockers, stale, delta courant, prochaine action.
- `/aic-document-feature` documente une fiche du mesh : init/update/audit/handoff/done-check, sans logique projet spécifique.
- `/aic-review` analyse le delta : risques, features directes/liées, doc/freshness, checks.
- `/aic-ship` prépare la sortie : quality gate, freshness staged, evidence, risques, commit proposé.
- Son verdict et la description de PR reprennent les lignes
  `CO-OWNER-UNTRACED:` sous « Fiches co-propriétaires non tracées, à confirmer »
  avec la consigne de vérifier les comportements concernés. Ce signal de
  fraîcheur reste non bloquant. Sans ligne, aucune rubrique ni mention vide.
- `.ai/workflows/*` porte les procédures internes : création/reprise/update/handoff/audit/gate/done/guardrails.
- Relais de session longue (`feature-handoff.md`) : à l'alerte de taille, l'agent finit la réponse par un prompt de reprise autonome ; tant qu'une commande de fond, un agent délégué, une session lancée ou une relecture tourne, il attend sa fin et rend le verdict avant ce prompt.

## Invariants

- Pack A reste lean : aucun skill, workflow ou fichier `.ai/agent/*` n'est chargé par défaut.
- Les workflows canoniques restent sous `.ai/workflows/`, consommés en interne par les skills — jamais exposés comme skills séparés.
- `/aic done` ne peut pas contourner la quality gate ni l'evidence build/tests/docs.
- Claude et Codex exposent exactement la même surface de skills (parité stricte, plus de wrapper Codex-only).

## Contrats

- Aucun de ces skills ne doit élargir Pack A ; les procédures et skills restent on-demand.
- `/aic-frame` ne code pas et ne crée pas de fiche sans confirmation.
- `/aic-ship` ne commit/push jamais sans confirmation explicite.
- Les équivalents Codex restent en langage naturel : "cadre cette feature", "montre le status", "review le delta", "prépare le ship".
- Claude et Codex s'appuient sur les mêmes procédures internes `.ai/workflows/`, sans dupliquer de logique dans les shims.

## Décisions

- **2026-10-05, HANDOFF quality/doc-freshness autorisé par la demande** : capture
  de stdout/stderr et du code de retour, puis reprise littérale du signal dans
  les contrats de livraison. Les miroirs Claude/Codex distribuent la même règle.
  La copie runtime `.agents` est protégée en lecture seule dans cette session :
  patch préparé, parité réelle signalée rouge tant qu'il n'est pas appliqué.

- **2026-07-07 (P3)** : retirer les 6 wrappers Codex procéduraux (`aic-feature-new`, `aic-feature-done`, `aic-feature-handoff`, `aic-feature-resume`, `aic-feature-update`, `aic-quality-gate`). Ils ne faisaient que citer leur workflow canonique et rediriger (garde-fou STOP+redirect) — aucun canal ne les invoquait en dehors d'eux-mêmes, et les 14 workflows de `.ai/workflows/` restent la source de vérité, déjà consommés en interne par les skills intentionnels. Zéro perte de capacité : les procédures restent disponibles pour Claude et Codex via lecture directe des workflows.
- Aligner `/aic done` sur `.ai/workflows/feature-done.md` au lieu de patcher `status: done` directement.
- Rendre les lectures de `aic-frame` juste-à-temps : `.ai/agent/*` et `QUALITY_GATE` ne sont chargés que si le risque ou l'intention le justifie.
- Utiliser `aic-document-feature` comme point d'entrée documentaire générique, sans logique projet spécifique.
- Trigger déterministe pour `aic-frame` : `QUALITY_GATE.md` chargé seulement si `progress.phase` ∈ {review, done}, ou intention nommée (ship / done / review / quality-gate), ou change touchant contrat (API, schema), sécurité, CI, doc canonique.
- Descriptions publiques (`aic-ship`, `aic-status`) enrichies avec les mots-clés d'intention associés. Pour `aic-ship` : la description référence `.ai/workflows/quality-gate.md` (backend réel, gate avant `feature-done`).

## Validation

- `bash .ai/scripts/check-shims.sh`
- `bash .ai/scripts/check-dogfood-drift.sh`
- `bash .ai/scripts/check-features.sh`
- `bash .ai/scripts/check-feature-docs.sh --strict workflow/intentional-skills`
- `bash tests/unit/test-pre-turn-reminder-session.sh` : exception de « Relais de session longue » présente dans `feature-handoff.md` et son miroir (2026-12-02).
- `bash tests/smoke-test.sh`

Preuve de clôture 2026-07-03 :

- Dépendances `workflow/claude-skills` et `workflow/agent-behavior` clôturées.
- `bash .ai/scripts/check-feature-docs.sh --strict workflow/intentional-skills` PASS.
- `bash .ai/scripts/check-shims.sh` PASS.
- `bash .ai/scripts/check-dogfood-drift.sh` PASS.
- `bash .ai/scripts/check-features.sh --no-write` PASS.
- `bash tests/smoke-test.sh` PASS.

Preuve de clôture 2026-07-07 (P3, retrait des 6 wrappers) :

- Recherche de complétude (`rg` ciblé, hors smoke-test/CHANGELOG/docs historiques datées) : zéro référence résiduelle aux 6 wrappers retirés.
- `bash .ai/scripts/check-shims.sh` PASS.
- `bash .ai/scripts/check-features.sh --no-write` PASS (2 fiches voisines corrigées : `feature-new-approval-step`, `feature-granularity`).
- `bash .ai/scripts/check-feature-docs.sh --strict workflow/intentional-skills` PASS.
- `bash .ai/scripts/check-dogfood-drift.sh` PASS.
- `shellcheck -S error tests/smoke-test.sh` silencieux (0 erreur).
- `bash tests/smoke-test.sh` PASS ×2 (un par commit).

## Cross-refs

- `workflow/claude-skills` : catalogue public vs interne.
- `workflow/agent-behavior` : posture attendue, prise de position, prochaine action.

## Historique / décisions

- 2026-12-02 (demande de Huy, lot `workflow/agent-behavior` et `workflow/subagent-contract`) : « Relais de session longue » de `feature-handoff.md` (+ miroir) gagne une exception : tant qu'une commande de fond, un agent, une session lancée ou une relecture tourne, l'agent attend sa fin et rend le verdict avant de proposer le relais.
- 2026-11-17 : la section « Relais de session longue » de `feature-handoff.md` exige un prompt de reprise autonome dès l'alerte de taille (sans changement des skills).
- 2026-11-17 : `feature-handoff.md` gagne la section « Relais de session longue » (procédure d'alerte de taille de session) ; contrat des skills inchangé.
- 2026-10-04 — onzième skill intentionnel `aic-dev` (wrapper mince vers `.ai/workflows/dev.md`, deux miroirs Claude/Codex, modèle `aic-dev-plan`) et nouveau workflow interne `dev`. Il reste déclenchable par intention (pas de `disable-model-invocation` : le `go` sur une proposition `Exécution : aic-dev` doit pouvoir le lancer ; l'exception de parité reste réservée à `aic` et `aic-onboard`). Cadrage et contrat : `workflow/aic-dev-skill`.
- 2026-09-24 — `.ai/workflows/subagent-contract.md` (+ miroir) gagne la section « Retour et tri » (verdict par retour d'agent, continuer avant de relancer) et une identité enrichie (sujet, modèle, niveau) ; aucun changement des skills eux-mêmes. Fond porté par `workflow/subagent-contract`.
- 2026-09-23 — `.ai/workflows/subagent-contract.md` (+ miroir) gagne la section « Identité des agents » (emoji et poste fixes, numérotation, ligne `Agent:` en tête de sortie) ; aucun changement des skills eux-mêmes. Fond porté par `workflow/subagent-contract`.
- 2026-09-23 (HANDOFF au strict nécessaire documentaire, lot piste 4) : politique d'invocation précisée — seuls `aic` et `aic-onboard` sont réservés à l'utilisateur (`disable-model-invocation: true`, effets d'écriture) ; `aic-frame`, `aic-review`, `aic-status`, `aic-ship`, `aic-document-feature`, `aic-diagnose`, `aic-pilot`, `aic-dev-plan` restent déclenchables par intention, c'est le contrat de cette fiche ; `check-skills-parity.sh` ne tolère le marqueur que sur ces deux fichiers. Ligne dans la fiche, worklog scellé.
- 2026-09-22 (HANDOFF core → workflow au strict nécessaire documentaire, lot workflow/auto-worklog « garde scellement ») : `.ai/workflows/feature-update.md` (+jinja) et `.ai/workflows/feature-done.md` (+jinja) ; `check-ai-references.sh` vert. Ligne dans la fiche, worklog scellé.
- 2026-05-03 : création des skills intentionnels `/aic-frame`, `/aic-status`, `/aic-review`, `/aic-ship`. Décision initiale : ne plus présenter les primitives procédurales comme UX recommandée.
- 2026-05-03 : retrait des primitives procédurales de `.claude/skills/` et déplacement sous `.ai/workflows/` pour préserver la logique interne tout en gardant la parité Claude/Codex.
- 2026-05-03 : `README_AI_CONTEXT.md` et son template ajoutent un workflow quotidien orienté intention : `status`, chargement du contexte pour un chemin, `review`, `doctor/check`. Objectif : rendre l'UX Codex explicite sans ajouter de skill procédural.
- 2026-05-03 : workflow quotidien étendu avec `mission`, `document-delta`, `repair` et `ship-report`. Objectif : proposer une surface naturelle Claude/Codex sans réintroduire les skills procéduraux.
- 2026-05-03 : `ai-context.sh` ajoute les commandes intentionnelles `product-status`, `product-portfolio` et `product-review` pour piloter les initiatives sans nouveau skill obligatoire.
- 2026-05-04 : ajout de l'intention `first-run` pour guider le premier usage après scaffold sans obliger Claude/Codex à invoquer un skill procédural.
- 2026-05-04 : ajout des intentions CLI `repair-copier-metadata` et `template-diff` pour rendre le cycle update Copier pilotable en langage naturel, sans nouveau skill utilisateur.
- 2026-05-04 : lean Codex confirmé : `.ai/index.md` garde les intentions comme vocabulaire d'usage, mais ne charge plus quality gate, `.ai/agent/*` ni workflows au démarrage.
- 2026-05-04 : `ai-context.sh check-docs` devient l'intention CLI pour vérifier la fiche "bible feature". Les workflows `feature-new`, `quality-gate` et `feature-done` documentent le strict ciblé avant DONE.
- 2026-05-06 : ajout de `/aic-document-feature` côté Claude et Codex. Le skill reste générique `ai_context`, documente le mesh feature et laisse `legacy` comme scope custom activable par les repos consommateurs.
- 2026-05-06 : resserrage post-audit skills. `/aic done` délègue désormais à `feature-done`, `aic-frame` charge `.ai/agent/*` et `QUALITY_GATE` seulement on-demand, et les primitives Codex `aic-feature-*` / `aic-quality-gate` sont explicitement marquées internes/fallback.
- 2026-05-06 (round 4) : cross-check Claude/Codex sur 4 rounds, application du plan consolidé. Garde-fous comportementaux ajoutés dans les 6 wrappers Codex (runtime + template) avec règle STOP+redirect sur matching lexical implicite. Trigger `aic-frame` rendu déterministe (phase + intention + type-change). Descriptions `aic-ship` (couvre done/clôture/livraison) et `aic-status` (couvre status/reprise/phase/état) enrichies sans rompre la chaîne intention publique → workflow canonique.
- 2026-06-02 : correction du wording `aic-ship` — la description référence désormais `.ai/workflows/quality-gate.md` (backend réel, gate avant `feature-done`) au lieu de `feature-done.md`. Appliqué aux 4 surfaces (runtime + template, Claude + Codex) ; `touches` étendu à `.agents/skills/aic-ship/**` (+ template). Cross-scope `core` (dogfood-runtime-sync, codex-skills-install, aic-surface-canonical, template-engine) → freshness propagée.
- 2026-07-03 : DONE. Surface intentionnelle livrée ; les primitives restent internes/fallback et Pack A reste lean.
- 2026-07-07 (P3, réouverture) : les 6 wrappers Codex `aic-feature-*`/`aic-quality-gate` sont retirés (racine + template). Ils étaient déjà catalogués « internes/fallback » sans aucune référence externe hors smoke-test et docs historiques — surface pure, zéro capacité perdue. `.ai/workflows/*` (14 procédures) reste la source canonique, consommée en interne par les skills intentionnels ; `copier.yml` (`_message_after_copy`) et `tests/smoke-test.sh` alignés. Parité Claude/Codex désormais stricte (même liste de skills).
- 2026-08-06 (fix de périmètre) : le contrat de parité porte explicitement sur les **skills publics livrés par le template** — namespace réservé `aic` / `aic-*` — et non sur l'arbre `.claude/skills` entier. L'implémentation v1.0.0 de `check-skills-parity`/`check-shims [5/5]` parcourait les arbres complets et transformait tout skill projet d'un consommateur en divergence bloquante (mesuré : 311 divergences, `doctor` rouge sur un repo sain). Les trois contournements possibles côté consommateur étaient tous mauvais — dupliquer les skills projet vers `.agents/skills` (recrée la dérive que le check existe pour empêcher), retirer `codex` de `agents` (supprime `.agents/**` en entier), maintenir une liste d'exclusion à la main (toil récurrent) — d'où la correction côté template. Conséquence assumée : un skill projet nommé `aic-*` entre dans le namespace réservé et redevient soumis à la parité (documenté dans `docs/upgrading.md`).
- 2026-08-07 (chantier restitution, pilot `2026-08-07-retour-ux-restitution`, lot 1) : `aic-ship` charge désormais `.ai/agent/response-style.md` à l'étape 1 — la restitution du verdict suit le contrat de restitution. Appliqué aux 4 surfaces ship (runtime + template, Claude + Codex) ; le contrat lui-même est porté par `workflow/agent-behavior`.
- 2026-09-07 : `document-feature` délègue à la séquence de recherche commune avant de proposer une fiche ; `aic-frame` reprend la même règle sur ses quatre copies. Aucun nouveau skill public ni chargement du Pack A.
- 2026-10-04 (traversée par `quality/review-evidence-gate`) : `aic-ship` (2 miroirs template + rendu) gagne deux étapes bloquantes — `check-review-evidence.sh` (`missing`/`stale`/`blocked` ⇒ `NO-GO` nommant l'action) et `check-baseline-regression.sh` (`regression` ⇒ `NO-GO`) — ; `feature-done` exige la preuve de revue et la non-régression en Phase 3. Aucun nouveau skill. Ligne dans la fiche, worklog scellé.
- 2026-10-17 (lot C0, reprise par Claude du travail Codex) : compétence `aic-ship` alignée sur la quality gate : `risky` admet le débat, une passe adverse croisée (`crossed: yes`) ou le repli non croisé tracé ; signalement de l'intégrité `modifiee` ou `inconnue` ; mention du cache de non-régression désactivé quand des fichiers ignorés échappent à l'empreinte (lot Q0).
- 2026-11-24 (traversée par `workflow/aic-dev-chantier-autonome`, lot 6) : `aic-ship` (`workflow.md`, 4 copies) écrit son exception à côté de « jamais sans confirmation explicite » : le `go` d'`aic-dev` et, option de chantier autonome, le lancement du chantier valent cette confirmation pour la branche et la PR du run, jamais pour une fusion (I-12 de l'inventaire). `SKILL.md` inchangé. Aucun nouveau skill.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 1) : `document-feature`, `feature-new`, `feature-update`, `feature-done`, `feature-audit` et le skill `aic-document-feature` (runtime, `.agents`, miroirs template) gagnent un renvoi d'une ligne vers `.ai/workflows/business-knowledge.md` au moment d'écrire, changer, livrer ou auditer une règle métier. Aucun nouveau skill ; contrat de cette fiche inchangé.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 3) : le skill `aic-status` (4 copies) restitue, seulement s'il y en a, les liens cassés (`knowledge check-links`) et les propositions de changement de règle en cours ; lecture seule.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot final) : la commande `aic-status` des propositions en cours s'arrête en code non nul si l'index ne se construit pas (« vérification indisponible ») et ignore les listes vides.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, correction après relecture Codex de la pile v1.21) : les quatre copies d'`aic-status` excluent des propositions en cours les fiches `done`, `deprecated` et `archived` (avant : `done` seul), comme `knowledge.sh` ; deux cas ajoutés à `test-business-knowledge-pointers.sh`.
- 2026-11-27 (traversée par `workflow/knowledge-rule-copy-campaign`, lot 2) : les quatre copies d'`aic-status` gagnent un point 6, d'une ligne, qui signale une campagne de reprise active (registre `reprise`, divergences ouvertes) et renvoie au guide des règles métier ; lecture seule inchangée.
- 2026-11-30 (traversée par `workflow/knowledge-rule-planned-then-verified`, lot 2), HANDOFF explicite : `feature-done.md`, Phase 3, gagne une ligne : `applies_unverified` (règle appliquée encore `planned`) arrête la clôture jusqu'à la vérification de la règle.
- 2026-12-03 (traversée par `workflow/knowledge-reference-extraction`) : `.ai/workflows/business-knowledge.md` et son miroir gagnent une sous-section documentaire « Rédaction » des références ; aucun comportement de cette fiche ne change.
- 2026-12-07 (traversée par `workflow/decision-trace-format`) : les modèles d'entrée du journal de bord de `feature-update.md` et de `document-feature.md` (et leurs copies du modèle) imposent la forme « Décision : ce qui est décidé — raison — coût si elle est fausse » à la place de la ligne libre ; phases et règles de la procédure inchangées.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `.ai/workflows/feature-done.md`, `.ai/workflows/feature-update.md`. Comportement propre à cette fiche inchangé.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : la déclaration à la clôture se lit au code de retour (0, 10, 11) ; cet appel explicite est le seul qui porte l'exigence de clôture.
- 2026-12-28 (traversée par `workflow/knowledge-business-rule-links`) : `feature-new`, `feature-update`, `feature-done` et `feature-handoff` raccourcis, mêmes arrêts et mêmes contrôles.
