# Worklog — workflow/intentional-skills

## 2026-10-06 — contrats aic-review et aic-ship à un agent

- Les workflows des skills expliquent qu'une revue `risky` préfère deux fournisseurs mais accepte une passe adverse du même fournisseur, en contexte neuf et marquée « revue non croisée ».
- Les gabarits Claude et Codex sont alignés ; les deux copies runtime Codex restent bloquées par les permissions du worktree.

## 2026-05-04 — freshness
- Impact direct : la surface intentionnelle `aic-frame/status/diagnose/review/ship` est aussi générée sous `.agents/skills/` pour Codex.
- Les workflows canoniques restent sous `.ai/workflows/`.
- Validation associée : smoke-test complet PASS.

## 2026-05-04 — freshness
- Impact documentaire : `.ai/workflows/feature-new.md` reçoit un check anti fourre-tout sans changer la mécanique des skills intentionnels.
- Changement porté par `workflow/feature-granularity`.
- Validation associée : quality gate `workflow/feature-granularity` PASS.

## 2026-05-04 — freshness
- Impact documentaire : `feature-new` devient explicitement validable avant écriture, sans changer les autres skills intentionnels.
- Changement porté par `workflow/feature-new-approval-step`.
- Validation associée : `check-features.sh` et `check-feature-docs.sh workflow/feature-new-approval-step` PASS.

## 2026-05-04 — freshness
- Impact template : `template/.ai/workflows/feature-new.md.jinja` propage la validation explicite avant écriture aux projets générés.
- Changement porté par `workflow/feature-new-approval-step`.
- Validation associée : `check-dogfood-drift.sh` PASS.
## 2026-05-05 — freshness
- Impact transversal : les messages de démarrage orientent les règles locales vers `.ai/project/index.md`.
- Validation associée : smoke-test PASS.

## 2026-05-06 — update
- Intent : ajouter `/aic-document-feature` comme intention explicite de documentation feature.
- Fichiers/surfaces : `.claude/skills/aic-document-feature/**`, `.agents/skills/aic-document-feature/**`, `.ai/workflows/document-feature.md`, README et smoke-test.
- Décision : `legacy` reste un scope custom documenté dans le workflow, non scaffoldé par défaut.
- Validation : dogfood + checks ciblés prévus.

## 2026-05-06 — freshness commit
- Impact couvert : wrappers runtime/template, workflow canonique, README, `copier.yml` et smoke-test.
- Aucun changement sur les autres skills intentionnels.
- Validation associée : `check-dogfood-drift.sh`, `check-shims.sh`, `check-ai-references.sh`, smoke-test PASS.
## 2026-05-06 — freshness
- Intent : documenter l'ajout de `aic-document-feature` dans la surface intentionnelle et le remplacement des anciens verbes CLI.
- Validation : couvert par `check-features` et `tests/smoke-test.sh`.

## 2026-05-06 21:57 — resserrage post-audit
- Intent : appliquer les préconisations validées après relecture des skills.
- Fichiers/surfaces : `aic`, `aic-frame`, wrappers Codex procéduraux, templates associés, fiche `workflow/intentional-skills`.
- Décisions : `/aic done` délègue à `feature-done`; `aic-frame` charge `.ai/agent/*` et `QUALITY_GATE` seulement on-demand; `aic-feature-*` et `aic-quality-gate` sont marqués internes/fallback.
- Validation : `check-shims`, `check-dogfood-drift`, `check-feature-docs --strict workflow/intentional-skills`, smoke-test à lancer.
- Next : vérifier dogfood et freshness sur le delta complet.

## 2026-05-06 22:30 — round 4 application (cross-check Claude/Codex)
- Intent : appliquer le plan consolidé après 4 rounds de cross-check Claude Opus 4.7 / Codex.
- Modifications :
  - 6 SKILL.md primitives Codex (runtime + template = 12 fichiers) : descriptions reformulées, préfixe "Primitive interne/fallback" déplacé en milieu pour préserver le matching de la phrase discriminante.
  - 6 workflow.md primitives Codex (runtime + template = 12 fichiers) : ajout d'une section "Invocation guard" en tête avec règle STOP+redirect sur sélection implicite (matching lexical), exécution autorisée seulement sur invocation explicite (nom littéral, chemin workflow canonique, ou instruction "utilise la primitive X").
  - 4 SKILL.md `aic-ship` (Claude + Codex + 2 templates) : descriptions enrichies avec "Couvre done / clôture / livraison ; s'appuie sur .ai/workflows/feature-done.md" — formulation stricte sans rappel primitive.
  - 4 SKILL.md `aic-status` (Claude + Codex + 2 templates) : descriptions enrichies avec "Couvre status / reprise / phase / état".
  - 4 workflow.md `aic-frame` (Claude + Codex + 2 templates) : trigger on-demand `QUALITY_GATE.md` rendu déterministe (`progress.phase` ∈ {review, done} OU intention nommée OU change touchant contrat/sécurité/CI/doc canonique). `.ai/agent/*` strictement on-demand sur demande explicite.
- Décisions consolidées :
  - Garde-fou comportemental dans body, pas seulement wording de description (apport Codex round 1).
  - Trigger déterministe sur phase + intention + type-change, pas `scope ∈ {core, quality}` (apport Codex round 2).
  - Chemin propre intention publique → workflow canonique, sans retour primitive (apport Codex round 2).
  - Formulation stricte « s'appuie sur » pour aic-ship, pas « appelle aic-feature-done » (précision utilisateur).
- Bash 3.2 confirmé en local (`/bin/bash 3.2.57 arm64-darwin25`) : critère P1 pour fiche Phase 2 `quality/features-for-path-ranking-and-matcher-correctness` (acceptance bloque livraison sur matcher correct multi-niveaux).
- Validation : check-shims, check-dogfood-drift, check-feature-docs --strict workflow/intentional-skills, smoke-test à exécuter immédiatement après cette entrée.
- Next : si PASS → bump phase → review et commit FR conventional. Si FAIL → diagnostiquer le check rouge.

## 2026-05-06 22:35 — validation round 4 PASS
- check-shims : PASS (shims OK, Pack A lean 87 mots, .ai/agent/* optionnel)
- check-dogfood-drift : PASS (runtime aligné avec rendu Copier minimal)
- check-feature-docs --strict workflow/intentional-skills : PASS
- check-features : PASS (toutes les fiches du mesh OK)
- tests/smoke-test.sh : PASS (pre-turn reminder 2264 chars ≤ 30000, AI_CONTEXT_FOCUS réduit, max_tokens_warn déclenché)
- Phase bumpée implement → review. Prêt à commit FR conventional.

## 2026-05-06 22:46 — auto
- Fichiers modifiés :
  - .agents/skills/aic-feature-done/SKILL.md
  - .agents/skills/aic-feature-done/workflow.md
  - .agents/skills/aic-feature-handoff/SKILL.md
  - .agents/skills/aic-feature-handoff/workflow.md
  - .agents/skills/aic-feature-new/SKILL.md
  - .agents/skills/aic-feature-new/workflow.md
  - .agents/skills/aic-feature-resume/SKILL.md
  - .agents/skills/aic-feature-resume/workflow.md
  - .agents/skills/aic-feature-update/SKILL.md
  - .agents/skills/aic-feature-update/workflow.md
  - .agents/skills/aic-frame/workflow.md
  - .agents/skills/aic-quality-gate/SKILL.md
  - .agents/skills/aic-quality-gate/workflow.md
  - .claude/skills/aic-frame/workflow.md
  - .claude/skills/aic-ship/SKILL.md
  - .claude/skills/aic-status/SKILL.md
  - template/.agents/skills/aic-feature-done/SKILL.md.jinja
  - template/.agents/skills/aic-feature-done/workflow.md.jinja
  - template/.agents/skills/aic-feature-handoff/SKILL.md.jinja
  - template/.agents/skills/aic-feature-handoff/workflow.md.jinja
  - template/.agents/skills/aic-feature-new/SKILL.md.jinja
  - template/.agents/skills/aic-feature-new/workflow.md.jinja
  - template/.agents/skills/aic-feature-resume/SKILL.md.jinja
  - template/.agents/skills/aic-feature-resume/workflow.md.jinja
  - template/.agents/skills/aic-feature-update/SKILL.md.jinja
  - template/.agents/skills/aic-feature-update/workflow.md.jinja
  - template/.agents/skills/aic-frame/workflow.md.jinja
  - template/.agents/skills/aic-quality-gate/SKILL.md.jinja
  - template/.agents/skills/aic-quality-gate/workflow.md.jinja
  - template/.claude/skills/aic-frame/workflow.md.jinja
  - template/.claude/skills/aic-ship/SKILL.md.jinja
  - template/.claude/skills/aic-status/SKILL.md.jinja

## 2026-05-08 — freshness
- Impact indirect : nettoyage drift README runtime/template + note mainteneur PROJECT_STATE (driver core/dogfood-runtime-sync).
- Aucun changement de contrat propre a cette feature.

## 2026-05-12 — README surface intentionnelle
- Impact : `README_AI_CONTEXT.md` et son template restent coherents avec la surface intentionnelle `aic-frame/status/diagnose/document-feature/review/ship`.
- Validation : `check-dogfood-drift.sh` PASS.

## 2026-05-12 — veille Claude/Codex
- Impact indirect : ajout de workflows on-demand `subagent-contract`, `codex-hooks-parity` et `mcp-policy` sans modifier les wrappers de skills intentionnels.
- Clarification README/runtime : ces contrats restent activables explicitement et compatibles multi-agent.
- Validation : `check-shims`, `check-features`, strict docs des nouvelles fiches et smoke-test PASS.

## 2026-06-01 12:33 — auto
- Fichiers modifiés :
  - copier.yml

## 2026-06-02 00:27 — auto
- Fichiers modifiés :
  - .agents/skills/aic/SKILL.md
  - .claude/skills/aic/SKILL.md
  - template/.agents/skills/aic/SKILL.md.jinja
  - template/.claude/skills/aic/SKILL.md.jinja

## 2026-06-02 10:13 — auto
- Fichiers modifiés :
  - .claude/skills/aic-ship/SKILL.md
  - template/.claude/skills/aic-ship/SKILL.md.jinja

## 2026-06-19 12:39 — auto
- Fichiers modifiés :
  - .ai/index.md
  - template/.ai/index.md.jinja

## 2026-06-19 14:53 — auto
- Fichiers modifiés :
  - template/.ai/workflows/project-overlay-sync.md.jinja
## 2026-06-26 11:43 — auto
- Fichiers modifiés :
  - .ai/workflows/quality-gate.md

## 2026-06-26 — couverture incidente (workflow/codex-hooks-parity)
- Édition de `.ai/workflows/codex-hooks-parity.md` (couvert par le glob `touches:` de cette feature) : ajout de la recette parité fraîcheur Codex. Aucun changement du contrat des skills intentionnels.

## 2026-06-26 15:03 — auto
- Fichiers modifiés :
  - .ai/workflows/codex-hooks-parity.md

## 2026-06-26 — couverture incidente (workflow/feature-consolidation-nudge)
- Surface partagée touchée (.claude/settings.json, jinjas template, ou .ai/workflows/feature-update.md) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-26 17:25 — auto
- Fichiers modifiés :
  - .ai/workflows/feature-update.md
  - template/.ai/workflows/feature-update.md.jinja

## 2026-06-28 20:34 — auto
- Fichiers modifiés :
  - .ai/workflows/quality-gate.md

## 2026-07-03 — done
- Intent : clôturer `intentional-skills` après clôture de `claude-skills` et `agent-behavior`.
- Fichiers/surfaces : `.docs/features/workflow/intentional-skills.md`, `.docs/features/workflow/intentional-skills.worklog.md`.
- Décision : statut `done`; surface publique intentionnelle stable, primitives Codex internes/fallback, trigger `aic-frame` inchangé.
- Validation : `bash .ai/scripts/check-feature-docs.sh --strict workflow/intentional-skills`; `bash .ai/scripts/check-shims.sh`; `bash .ai/scripts/check-dogfood-drift.sh`; `bash .ai/scripts/check-features.sh --no-write`; `bash tests/smoke-test.sh`.
- Next : aucune action immédiate.

## 2026-07-03 — freshness core/aic-review-application-skill
- Impact : les wrappers `aic-review` runtime/template chargent désormais `.ai/workflows/feature-audit.md` en lecture seule pour router rétro-doc/orphelins/resync.
- Décision : aucun changement de surface publique ; `aic-review` reste l'intention publique, `feature-audit` reste procédure interne.
- Validation portée par `core/aic-review-application-skill`.

## 2026-07-06 12:03 — auto
- Fichiers modifiés :
  - .ai/workflows/codex-hooks-parity.md

## 2026-07-06 14:33 — auto
- Fichiers modifiés :
  - .ai/workflows/codex-hooks-parity.md

## 2026-07-06 — couverture incidente (workflow/evidence-discipline)
- `aic-review` (+ `aic-pilot`, `aic-diagnose`, `aic-frame` en touches_shared) : une règle non négociable « discipline de preuve » ajoutée aux workflow.md (Claude/Codex + templates). Aucun changement des contrats de sortie. Validation portée par `workflow/evidence-discipline`.

## 2026-07-07 09:15 — auto
- Fichiers modifiés :
  - .ai/workflows/evidence-discipline.md

## 2026-07-07 — retrait des 6 wrappers Codex procéduraux (P3, commit ①)
- Intent : réduire la surface skills (chantier P3 d'ANALYSE.md) — les 6 wrappers `aic-feature-*`/`aic-quality-gate` ne faisaient que rediriger vers leur workflow canonique, sans aucune référence externe (vérifié : rg sur tout le repo hors smoke-test/CHANGELOG/docs historiques → zéro hit).
- Fichiers/surfaces : `.agents/skills/aic-feature-{new,done,handoff,resume,update}/**` et `aic-quality-gate/**` supprimés (+ miroirs `template/.agents/skills/...jinja`) ; `tests/smoke-test.sh` (étape [19/28] : assertion de présence → assertion d'absence, sur Claude ET Codex) ; `copier.yml` (`_message_after_copy` corrigé — j'avais d'abord écrit "bash .ai/scripts/aic.sh <verbe>" par supposition, vérifié que ces verbes n'existent PAS dans aic.sh (grep sur les case), corrigé pour dire que les skills intentionnels consomment déjà les workflows en interne, sans wrapper CLI dédié).
- Discipline de preuve appliquée concrètement : la 1re rédaction du message Copier affirmait un fonctionnement non vérifié (verbes aic.sh inexistants) — corrigé avant commit grâce à la règle evidence-discipline.
- Validation : smoke complet + check-shims + check-features + dogfood-drift au commit.
- Next : commit ② — cross-refs et docs si nécessaire.

## 2026-07-07 — clôture avec preuve (commit ②)
- Intent : tracer au CHANGELOG et clôturer avec la batterie complète.
- Validation (exécutée ce jour) : `check-shims` PASS ; `check-features --no-write` PASS (deux fiches voisines corrigées, `feature-new-approval-step` et `feature-granularity`, dont les touches référençaient un wrapper supprimé sans en être propriétaires) ; `check-feature-docs --strict workflow/intentional-skills` PASS ; `check-dogfood-drift` PASS ; `shellcheck -S error tests/smoke-test.sh` silencieux (0 erreur) ; smoke complet PASS ×2 (un par commit), étape [19/28] avec assertion d'absence Claude+Codex.
- Recherche de complétude : `rg` ciblé sur tout le repo (hors smoke-test/CHANGELOG/docs historiques datées) confirme zéro référence résiduelle aux 6 wrappers retirés.

## 2026-07-08 — couverture audit strict
- Surfaces couvertes touchées dans le delta d'audit strict : `.ai/index.md` et `template/.ai/index.md.jinja`.
- Rattachement documentaire pour le gate `check-feature-freshness --staged --strict`; aucun nouveau changement du contrat propre de cette fiche.
- Validation : gate ship relancée avant commit.

## 2026-07-24 — couverture incidente (pilotage P2b, recadré)
- `feature-update.md` (+ miroir) : la ligne « Procedure chain » citait `.ai/workflows/feature-handoff.md` comme étape active alors que le HANDOFF cross-scope est désormais le format inline de `.ai/rules/workflow.md` — corrigé. Prémisse initiale du registre (« supprimer feature-resume.md/feature-handoff.md, fusionner mcp-policy/subagent-contract/evidence-discipline ») invalidée après vérification : `mcp-policy.md`/`subagent-contract.md` sont activement routés depuis `.ai/rules/workflow.md` et `README_AI_CONTEXT.md` (pas morts) ; supprimer `feature-resume.md`/`feature-handoff.md` casserait des chaînes documentées dans `feature-done.md` et une fiche feature (`claude-skills.md`) qui les liste en `touches:` — aucune suppression, seule la référence obsolète est corrigée.

## 2026-08-06 19:05 — auto
- Fichiers modifiés :
  - .ai/workflows/quality-gate.md

## 2026-08-07 14:27 — auto
- Fichiers modifiés :
  - .ai/workflows/codex-hooks-parity.md
  - template/.ai/workflows/codex-hooks-parity.md.jinja

## 2026-08-10 10:38 — auto
- Fichiers modifiés :
  - .ai/workflows/evidence-discipline.md
  - template/.ai/workflows/evidence-discipline.md.jinja

## 2026-09-01 09:54 — auto
- Fichiers modifiés :
  - .ai/workflows/document-feature.md
  - .ai/workflows/feature-new.md
  - template/.ai/workflows/document-feature.md.jinja
  - template/.ai/workflows/feature-new.md.jinja

## 2026-09-01 11:44 — auto
- Fichiers modifiés :
  - .ai/workflows/feature-new.md
  - template/.ai/workflows/feature-new.md.jinja

## 2026-09-07 — HANDOFF depuis core/feature-intent-retrieval

- `document-feature` ne transforme plus directement une absence de match par path en proposition : il applique d'abord la recherche progressive commune.
- `aic-frame` porte la même règle sur Claude/Codex et runtime/template. Aucun skill public ajouté et Pack A inchangé.
- Validation ciblée : `test-context-retrieval-guidance.sh` PASS ; gate complète à exécuter dans le scope primaire core.

## 2026-09-07 — restitution commune, workflow/agent-behavior

- Les formats de message des workflows deviennent des repères adaptatifs ; les champs des plans, fiches et rapports restent disponibles dans les artefacts durables.
- Questionnement séquentiel et expliqué, vocabulaire courant, préconisation du modèle et accord go/OK repris du contrat commun. Aucun changement du catalogue public, des conditions de validation ou des permissions.
- Validation portée par workflow/agent-behavior : parité Claude/Codex, rendu Copier et gate documentaire.

## 2026-09-12 — aic-ship : contrôle du périmètre réel après commit

- Rétrospective Stade (ticketing.apps `140bb779c` → `969cce35c`) : le skill s'arrêtait à la proposition de commit ; rien ne comparait ensuite le périmètre stagé avant le commit et le périmètre commité après les hooks.
- Édit : étape 6 ajoutée aux quatre copies (`.claude/skills/aic-ship/workflow.md`, `.agents/skills/aic-ship/workflow.md`, miroirs `template/**/workflow.md.jinja`) — capture `git diff --cached --name-only` juste avant `git commit`, puis `bash .ai/scripts/check-commit-perimeter.sh --expected <liste> --commit HEAD` ; tout écart hors intention se corrige avant push, jamais en silence.
- Surface publique inchangée (aucun skill ajouté) ; script et test portés par `workflow/git-hooks`.

## 2026-09-15 11:49 — auto
- Fichiers modifiés :
  - .claude/skills/aic-review/workflow.md

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `.ai/workflows/dev-plan.md`, `template/.ai/workflows/dev-plan.md.jinja`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

`aic-ship`, `aic-review` et `feature-done.md` : le niveau de revue (`review-level.sh`) borne la preuve admise ; issue `insufficient` ajoutée aux NO-GO ; une relecture en session ne vaut preuve que pour un delta `trivial`. Aucun skill ajouté, aucune commande modifiée.

## 2026-10-05 — aic-dev : ronde de correction dans la même discussion (feature voisine)
- `workflow/aic-dev-skill` : workflow d'`aic-ship` (étape 5, quatre copies) : exception « fiches ignorées » de `--reuse` nommée. Contrat du skill inchangé.

## 2026-10-05 — Complément A1 : signal de co-propriété dans aic-ship

- HANDOFF depuis `quality/doc-freshness`, explicitement demandé : les lignes
  `CO-OWNER-UNTRACED:` sont conservées dans le verdict et la description de PR
  sous « Fiches co-propriétaires non tracées, à confirmer », sans rubrique vide.
- L'avertissement reste non bloquant, même en strict. Toute modification du
  delta exige une nouvelle capture, sans masquer le code retour du contrôle.
- Copie Claude et deux miroirs template modifiés. La copie runtime `.agents`
  est protégée en lecture seule ; son patch exact est livré dans
  `quality/doc-freshness/aic-ship-agents.patch`. Gate réelle et limite consignées
  dans le rapport de ce complément ; aucune validation verte fabriquée.

## 2026-11-23 — `aic-ship` étape 5 : non-relance de `base-non-creee`

- Les deux copies du workflow `aic-ship` (`.claude`, `.agents`) et leurs gabarits distinguent `inconclusive reason=base-non-creee` : NO-GO dit une fois avec `branch_log=`, sans relance tant que ni le delta ni l'environnement n'ont changé. Les autres `inconclusive` gardent l'action « rendre la suite exécutable ». Origine : lot 1 de [quality/allegement-regles-fin-de-tache](../quality/allegement-regles-fin-de-tache.md).

## 2026-11-24 — liste de la gate proportionnée réduite (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Décision de Huy du 2026-11-24 après la mesure du lot 4 (« go, on garde et on réduit la liste ») : en « Modification vérifiée », la gate ne demande plus à l'agent que les tests du périmètre touché et la décision d'impact doc ; les autres protections sont nommées avec ce qui les garantit, et `aic-ship` lance désormais `check-dogfood-drift.sh` et `check-text-hygiene.sh` dans le dépôt source. Gate et `QUALITY_GATE.md` modifiés ; `aic-ship` (quatre copies, parité Claude/Codex) reçoit les deux contrôles du dépôt source à l'étape 2 ; `feature-done` inchangé. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — `aic-ship` aligné sur la validation complète (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Étape 2 d'`aic-ship` (quatre copies identiques) : ajout de `check-skills-parity.sh`, `check-agent-config.sh` et `check-feature-docs.sh --strict <scope/id>` (fiche principale du delta), constat de la deuxième relecture Codex : ces protections, retirées de « Modification vérifiée », n'étaient pas garanties sur la voie `aic-ship`. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — `aic-ship` applique les Phases 1 à 3 de la gate (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Troisième relecture Codex : une liste partielle de contrôles dans `aic-ship` laissait passer des cas que la validation complète refuse (fiche `done` incomplète, orphelin en mode strict, blocages déclarés). L'étape 2 applique maintenant les Phases 1 à 3 de `.ai/workflows/quality-gate.md` avec `<scope/id>`, comme `feature-done` ; la liste ajoutée plus tôt le même jour est retirée (doublon). Les entrées précédentes du jour qui parlaient d'« alignement » sont dépassées par celle-ci.
