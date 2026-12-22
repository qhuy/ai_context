---
id: agents-md-shim-canonical
scope: core
title: Shims dérivés d'AGENTS.md (base canonique + imports)
status: done
type: feature
description: "AGENTS.md est la base de shim unique. CLAUDE.md reste un import @AGENTS.md (lecture native non confirmée) ; les shims Copilot/Cursor sont élagués et gemini déprécié en v1.0 (valeur conservée, aucun artefact) — opt-out gouverné par le registre natif, compat via enable_copilot_shim."
depends_on:
  - core/aic-surface-canonical
  - core/template-engine
  - product/readme-positioning
touches:
  - .docs/features/core/agents-md-shim-canonical.md
  - .docs/features/core/agents-md-shim-canonical.worklog.md
  - AGENTS.md
  - CLAUDE.md
  - template/AGENTS.md.jinja
  - template/CLAUDE.md.jinja
  - template/.github/copilot-instructions.md.jinja
  - .ai/scripts/check-shims.sh
  - template/.ai/scripts/check-shims.sh.jinja
  - tests/unit/test-check-shims-dynamic-agents.sh
  - tests/unit/test-check-shims-project-owned-skills.sh
touches_shared:
  - copier.yml
  - MIGRATION.md
  - docs/upgrading.md
  - CHANGELOG.md
keywords:
  - symlink rejeté fragile sous Windows
  - gemini déprécié mais conservé dans choices
  - retirer une valeur réinitialise toute la réponse
  - protocol-reminder.mdc retiré pour Cursor
  - enable_copilot_shim comme canal complémentaire
  - copier update casse le shim édité
  - trois blocs doivent rester strictement égaux
external_refs:
  frame: ".docs/frames/2026-06-28-audit-strategique-remediation.md"
  github: "https://github.com/anthropics/claude-code/issues/34235"
doc:
  level: full
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: true
    observability: false
progress:
  phase: done
  step: "parité du condensé activée par la source canonique ; disparition complète d'un bloc consommateur bloquée"
  blockers: []
  resume_hint: "aucune action core immédiate ; rouvrir seulement si le modèle de shims, .copier-answers.yml ou le registre natif évolue."
  updated: 2026-08-08
---

# Shims dérivés d'AGENTS.md (base canonique + imports)

## Résumé

Faire d'`AGENTS.md` la **base de shim unique** (contenu réel, déjà toujours rendue par Copier). Les shims spécifiques d'agent (`CLAUDE.md`, `GEMINI.md`, `.github/copilot-instructions.md`) cessent d'être des copies parallèles tailored et deviennent des **imports** (`@AGENTS.md` + 1-2 lignes agent-spécifiques), avec un **fallback tailored** quand un agent ne supporte pas l'import. Objectif : supprimer la dérive multi-shims et aligner ai_context sur le standard `AGENTS.md` (couche de gouvernance au-dessus, pas Nième format).

## Objectif

L'écosystème mi-2026 a convergé sur `AGENTS.md` (standard Linux Foundation, 30+ agents) + `import`/`symlink`, contre la duplication. ai_context maintient des shims parallèles taillés par agent qui pointent tous vers `.ai/index.md` — dérive à l'édition et dette nette si Claude Code finit par lire `AGENTS.md` nativement. Cette feature réduit le coût de maintenance à un seul fichier de contenu de shim et acte le positionnement « au-dessus d'AGENTS.md ».

## Périmètre

### Inclus

- `AGENTS.md` comme base de contenu de shim (déjà toujours rendue ; jamais exclue dans `copier.yml`).
- Conversion de `CLAUDE.md` (et des agents dont l'import est confirmé) en `@AGENTS.md` + lignes agent-spécifiques minimales (ex. pointeur `.claude/settings.json` pour Claude).
- Extension de `check-shims.sh` : valider la base + le modèle d'import pour **tous les agents activés** (lire la liste depuis `.copier-answers.yml`), pas seulement `AGENTS.md`+`CLAUDE.md` en dur.
- Veille avec **kill_criterion** : « si Claude Code lit `AGENTS.md` nativement (issue #34235), retirer le double-shim ».
- Migration downstream documentée (`copier update` change la forme des shims édités).

### Hors périmètre

- L'indirection `.ai/index.md` elle-même (grief audit « source non-native ») — chantier séparé ; `.ai/` reste la source de contenu (invariant `aic-surface-canonical`).
- Le **pitch** « couche au-dessus d'AGENTS.md » — porté par `product/readme-positioning` (HANDOFF).
- La génération conditionnelle par agent dans `copier.yml` — co-porté par `core/template-engine` (HANDOFF).
- L'extension de `check-dogfood-drift` aux profils non-défaut (cursor/gemini/copilot) — recoupe l'item A12 du frame.

### Granularité / nommage

Une fiche pour le **modèle de shim multi-agent**, distincte de `aic-surface-canonical` (taxonomie `aic-*`) et de `template-engine` (moteur Copier).

## Invariants

- `AGENTS.md` reste **toujours** présent (base universelle, jamais exclue).
- `.ai/index.md` reste la source de **contenu** ; les shims sont des **entrées**, pas du contenu dupliqué.
- Aucun shim livré ne doit être **non fonctionnel** : si un agent ne supporte pas l'import, fallback tailored minimal.
- Les shims restent **lean** (`check-shims` : 30 lignes maximum pour `AGENTS.md`, 15 pour chaque shim dérivé, `MAX_PACK_A_WORDS` inchangé).
- Parité runtime/template tenue (dogfood drift).

## Décisions

- **Import, pas symlink** (tranché 2026-06-28). Le symlink aplatirait le sur-mesure par agent (CLAUDE.md perd son pointeur `.claude/settings.json`) et est fragile sur Windows / au rendu Copier. L'import (`@AGENTS.md` + lignes agent) préserve le sur-mesure et reste un fichier normal portable.
- **Fallback tailored** pour tout agent sans support `@import` confirmé : ne jamais livrer un shim cassé.
- **Nouvelle fiche** plutôt qu'extension de `aic-surface-canonical` (tranché 2026-06-28) : contrat durable distinct.
- `AGENTS.md` comme base (et non `.ai/index.md` directement comme shim) : conserve l'invariant `.ai/` source de contenu tout en donnant une entrée que les 30+ agents lisent nativement.

## Comportement attendu

- `copier copy agents=[claude,codex]` → `AGENTS.md` (contenu réel) + `CLAUDE.md` (`@AGENTS.md` + pointeur Claude). Éditer le shim = éditer `AGENTS.md` seul.
- `check-shims.sh` valide : base présente, imports bien formés pour les agents activés, contraintes lean respectées.
- Codex : `AGENTS.md` est déjà sa surface — gain direct.
- Agent sans `@import` : shim tailored minimal, validé comme tel.
- La décision de rendre `CLAUDE.md` optionnel ne relève plus de cette fiche : elle est gardée par `core/agents-md-native-collapse-path` via `.ai/native-context-support.tsv`.

## Contrats

- **Entrée de shim canonique** : `AGENTS.md` (toujours rendue).
- **Shims dérivés** : `CLAUDE.md` = `@AGENTS.md` + lignes agent, OU tailored minimal en fallback ; `copilot-instructions.md` = canal opt-in de consignes spécifiques à Copilot (`enable_copilot_shim`, défaut false), en complément d'`AGENTS.md` lu nativement par le coding agent et Code Review. `GEMINI.md` n'est plus rendu depuis v1.0 : `gemini` est **déprécié** — la valeur reste dans `choices` (la retirer réinitialiserait la réponse `agents` entière au défaut chez un consommateur existant) mais ne génère plus aucun artefact. `check-shims` n'exige donc pas ce shim, tout en validant normalement un `GEMINI.md` résiduel pré-v1.0. Retrait de la valeur dans une version majeure ultérieure.
- **`check-shims`** : valide base + dérivés pour tous les agents de `.copier-answers.yml` ; un shim absent échoue SAUF si l'agent est `confirmed` au registre natif (skip explicite) ; un shim présent est validé normalement (lean, impératif, référence l'index). Dès que la source `.ai/agent/response-style.md` porte `AIC-RESTITUTION-CONDENSE`, le bloc devient obligatoire dans `AGENTS.md` et, pour Claude, dans l'output style ; les trois blocs doivent être strictement égaux. Les anciens scaffolds dont la source canonique ne porte aucun marqueur restent compatibles.
- **Downstream** : transition par phase — warning/migration documentée avant changement de défaut.

## Validation

- `bash .ai/scripts/check-shims.sh` (base + imports pour agents activés).
- `bash .ai/scripts/check-dogfood-drift.sh` (parité ; AGENTS.md+CLAUDE.md dogfoodés).
- `bash tests/smoke-test.sh` (rendu multi-agents).
- `bash .ai/scripts/measure-context-size.sh` (shims lean).
- `bash tests/unit/test-check-shims-dynamic-agents.sh` (agents `.copier-answers.yml` + fallback anciens scaffolds).
- Cas limites : agent sans `@import` → fallback tailored validé ; `copier update` downstream → conflit documenté ; Windows/CI → import = fichier normal (pas de symlink).
- **Gate amont (bloquant) avant tout code** : vérifier empiriquement le support `@import` par agent (Claude d'abord).

## Droits / accès

Non requis (`doc.requires.auth: false`). Aucun accès réseau/secret ; édition de fichiers repo-local uniquement.

## Données

Non requis (`doc.requires.data: false`). Données concernées : fichiers shim repo-local et `.copier-answers.yml` (lecture de la liste d'agents).

## UX

Non requis comme interface applicative (`doc.requires.ux: false`). L'« UX » concernée est l'expérience agent/mainteneur : un seul fichier de shim à éditer, shims fonctionnels par agent.

## Observabilité

Non requis (`doc.requires.observability: false`). Preuves attendues : sorties de `check-shims`, `check-dogfood-drift` et smoke multi-agents.

## Déploiement / rollback

- Release N : introduire `AGENTS.md` base + imports pour les agents confirmés, garder le tailored pour les non-confirmés ; documenter dans `MIGRATION.md` / `docs/upgrading.md`.
- Release N+1 : généraliser l'import aux agents dont le support s'est confirmé.
- Rollback : revenir au shim tailored (les deux formes restent valides pour `check-shims`).
- Vérifs post-déploiement : `check-shims`, `check-dogfood-drift`, smoke multi-agents verts.

## Risques

- Support `@import` **non garanti** hors Claude (Cursor/Gemini/Copilot) → fallback obligatoire.
- `copier update` casse les `CLAUDE.md` downstream édités → migration documentée.
- Si Claude Code lit `AGENTS.md` nativement (issue #34235), même le double-shim Claude devient inutile → kill_criterion surveillé par `core/agents-md-native-collapse-path`, pas par cette fiche.

## Cross-refs

- `core/aic-surface-canonical` : surface canonique `aic` + invariant « `.ai/` source unique » ; cette feature en dérive la stratégie de shim.
- `core/template-engine` : génération Copier conditionnelle des shims (HANDOFF).
- `product/readme-positioning` : pitch « couche au-dessus d'AGENTS.md » (HANDOFF, déjà rattaché A10/C1).
- `external_refs.github` : issue #34235 (support natif AGENTS.md dans Claude Code) = déclencheur du kill_criterion.

## Historique / décisions

- 2026-12-09 (traversée par `workflow/agent-behavior`, retour de Huy sur les corrections empilées) : `AGENTS.md` et sa copie du modèle voient la règle dure « Aucune supposition » prolongée d'une phrase sur les corrections, qui renvoie à `.ai/agent/posture.md` ; le fichier reste à 30 lignes, limite de `check-shims.sh` inchangée (3 174 → 3 387 octets, `wc -c AGENTS.md`). Le bloc de restitution et la structure du shim ne changent pas ; `check-shims.sh` PASS.
- 2026-12-02 — surface traversée : le déclencheur du contrat complet dans le bloc `AIC-RESTITUTION-CONDENSE` de `AGENTS.md` (et du modèle) s'étend au lancement d'un processus de fond (`workflow/agent-behavior`, 2 129 → 2 153 octets, accord de Huy) ; aucun changement de comportement de cette fiche.
- 2026-12-02 — surface traversée : le bloc `AIC-RESTITUTION-CONDENSE` de `AGENTS.md` (et du modèle) est réécrit par `workflow/agent-behavior` (plafond de structure, pas de récit, balises émojis), toujours en 30 lignes ; aucun changement de comportement de cette fiche.
- 2026-09-23 (HANDOFF workflow → core confirmé par l'utilisateur, rendu seulement) : la ligne de langage du condensé de restitution devient « Langage imposé, sans exception pour tout texte adressé à l'utilisateur… » dans `AGENTS.md` et `template/AGENTS.md.jinja` ; bloc identique à la source `.ai/agent/response-style.md`, `check-shims.sh` PASS. Fond porté par `workflow/agent-behavior`.
- 2026-08-21 : la preuve officielle du support `AGENTS.md` par Copilot Code Review remplace la formulation de compatibilité du 2026-07-06. `enable_copilot_shim` reste inchangé (`false` par défaut) mais désigne désormais explicitement un canal complémentaire de consignes propres à Copilot, pas un fallback nécessaire à la review.
- 2026-07-24 (v1.0, correction de trajectoire sur P4) : **`gemini` passe de « retiré » à « déprécié »** après un test d'upgrade qui a révélé le coût réel du retrait. Constat vérifié en trois manipulations (dont un contrôle avec réponses 100 % valides) : quand une réponse stockée sort de `choices`, Copier jette la réponse **entière** et applique le défaut. Un projet en `agents: [cursor, gemini]` devenait `[claude, codex]` — `cursor` silencieusement perdu, `claude` imposé, `.cursor/` supprimé. Le retrait de la valeur était donc une régression silencieuse pour tout consommateur concerné, pas une simple simplification. Nouvelle implémentation : la valeur reste dans `choices`, aucun artefact n'est rendu (`template/GEMINI.md.jinja` reste supprimé), `check-shims` n'exige plus le shim mais valide un résiduel, et le retrait est reporté à v2 — cohérent avec le niveau `deprecated` du contrat CLI défini le même jour. Re-vérifié après correction : réponse conservée, `.cursor` préservé, aucun `CLAUDE.md` imposé, `GEMINI.md` supprimé, zéro `.rej`.
- 2026-07-24 (v1.0, pilotage P16 Bloc A) : **`gemini` retiré des choix `agents`** sur décision utilisateur (« on n'utilise pas Gemini » ; Gemini CLI grand public arrêté par Google le 2026-06-18, seules les licences Enterprise/API payantes survivent). `template/GEMINI.md.jinja` supprimé, `_exclude` allégé, path triggers CI nettoyés. **Tolérance legacy conservée** dans `check-shims` (enum, détection, `shim_for_agent`) : un projet scaffoldé avant v1.0 garde `gemini` dans ses answers et son `GEMINI.md` doit rester validé, pas rejeté comme agent inconnu — `tests/unit/test-check-shims-dynamic-agents.sh` verrouille désormais explicitement ce comportement. Correctif de fond trouvé au passage : `aic.sh infer_agents_yaml` inférait `gemini` depuis un `GEMINI.md` résiduel et l'écrivait dans le `.copier-answers.yml` reconstruit par `repair-copier-metadata` — ce qui aurait fait échouer le `copier update` suivant (multiselect validé contre `choices`). Inférence retirée.
- 2026-07-06 : **shim Copilot opt-out** (chantier P2 d'ANALYSE.md). Le registre natif ayant confirmé la lecture d'AGENTS.md par le coding agent Copilot (`core/agents-md-native-collapse-path`), `.github/copilot-instructions.md` n'est plus généré par défaut — nouvelle question `enable_copilot_shim` (défaut `false`, compat pour Copilot Chat/review IDE qui lisent encore ce fichier). `check-shims.sh` consulte désormais `.ai/native-context-support.tsv` : un shim dédié absent est accepté seulement si l'agent est `confirmed` au registre (pending = requis, comportement historique) ; un shim présent reste validé normalement. CLAUDE.md/GEMINI.md inchangés (claude pending).

- 2026-07-06 (bis) : **shim Cursor redondant retiré**. `protocol-reminder.mdc` (alwaysApply, copie des hard rules d'AGENTS.md) n'est plus généré : Cursor lit `AGENTS.md` nativement (registre `confirmed`). Seuls les `.mdc` scopés par globs (back/front) restent — seule valeur ajoutée Cursor. `.cursor/` n'est plus créé quand aucun `.mdc` scopé ne s'applique (profil minimal). `docs/variables.md` et le README consommateur alignés.
- 2026-06-28 : création via `aic-frame` (item C1 du frame de remédiation `2026-06-28-audit-strategique-remediation`). Arbitrages tranchés : (a) nouvelle fiche dédiée ; (b) import `@AGENTS.md` + fallback tailored (symlink rejeté : aplatit le sur-mesure + fragile Windows). Gate d'implémentation : vérifier le support `@import` par agent AVANT tout code.
- 2026-06-29 : **import model livré** (dogfood + template). `AGENTS.md` neutralisé (« Shim lean Codex » → « Shim lean » = base agent-neutre) ; `CLAUDE.md` = ligne `> Tu DOIS lire .ai/index.md` (dégradation gracieuse + check-shims) + `@AGENTS.md` + pointeur `.claude/settings.json` (hard rules dé-dupliquées dans AGENTS.md) ; `GEMINI.md.jinja` = `@AGENTS.md` + ligne Gemini. **Cursor/Copilot laissés tailored** (fallback assumé : lisent AGENTS.md nativement, import non fiable). Vérifs : `check-shims` ✅ (AGENTS 15 l., CLAUDE 7 l.), `check-dogfood-drift` ✅ (parité), `tests/smoke-test.sh` ✅. Follow-up : check-shims dynamique par agents activés ; confirmation #34235.
- 2026-06-29 : **gate `@import` PASSÉ** (vérification 4 plateformes, sources docs officielles). Verdict par agent : **Claude Code** = `@path` import OK (récursif ≤5 hops), mais lecture native d'AGENTS.md non confirmée ; **Gemini CLI** = `@path` import OK (Memory Import Processor) ; **Cursor** = `@file` en `.mdc` non fiable MAIS lit AGENTS.md nativement (racine+nested) ; **Copilot** = pas d'import inline (lien Markdown only) MAIS lit AGENTS.md nativement (depuis 2025-08). Modèle retenu : AGENTS.md = **base neutre** ; `CLAUDE.md`/`GEMINI.md` = `@AGENTS.md` + lignes agent ; Cursor/Copilot = **pas de shim requis** (lecture native) ou tailored minimal. La décision future `CLAUDE.md` optionnel est transférée au registre natif.
- 2026-07-03 : **check-shims dynamique livré**. Le runtime et le template lisent `agents` depuis `.copier-answers.yml` quand il existe, puis exigent les shims dérivés correspondants (`CLAUDE.md`, `GEMINI.md`, `.github/copilot-instructions.md`) en plus d'`AGENTS.md`. Sans answers file (repo source dogfood ou anciens scaffolds), fallback sur les shims présents. Test ciblé : `tests/unit/test-check-shims-dynamic-agents.sh` couvre fallback, liste YAML bloc/inline, et échec si `gemini` est actif mais `GEMINI.md` manque.
- 2026-07-03 : **DONE** — follow-up #34235 transféré au registre natif de `core/agents-md-native-collapse-path`, docs migration déjà livrées, smoke et dogfood verts. Cette fiche reste propriétaire du modèle de shims et de `check-shims`.
- 2026-08-07 (chantier restitution, pilot `2026-08-07-retour-ux-restitution`, lot 2 + correction post-review) : **AGENTS.md porte le bloc condensé `AIC-RESTITUTION-CONDENSE`** (7 règles + marqueurs, source unique `.ai/agent/response-style.md`, contrat `workflow/agent-behavior`). La borne passe de 15 à 30 uniquement pour `AGENTS.md` (15 → 27 lignes mesurées) ; CLAUDE/GEMINI/Copilot restent à 15 et `MAX_PACK_A_WORDS` reste inchangé. `check-shims` compare mécaniquement les blocs d'AGENTS et de l'output style à la source canonique ; la compatibilité legacy dépend de l'absence de marqueur dans la source canonique, pas dans ses consommateurs.
- 2026-08-08 (fix post-review) : l'activation de la parité dépend désormais du marqueur dans la source canonique, jamais de sa présence dans `AGENTS.md`. Supprimer entièrement le bloc consommateur ne désactive plus le guard ; un test discriminant couvre la disparition simultanée du contenu et des deux marqueurs. Une source canonique legacy sans marqueur reste acceptée.
- 2026-08-06 (fix, remontée consommateur `ticketing.apps`) : `check-shims [5/5]` exigeait un pair sur l'autre arbre **et** un `workflow.md` pour *chaque* dossier de `.claude/skills`/`.agents/skills`. Sur un repo ayant 50 skills project-owned (`bmad-*`, `bobv3-*`) sans équivalent Codex voulu, le check échouait et `doctor` concluait « corriger les shims » alors que rien n'était cassé. Le périmètre est resserré au namespace réservé du template (`aic` / `aic-*`, cf. `core/aic-surface-canonical`) via `is_template_skill` ; les dossiers project-owned sont comptés et affichés, jamais bloquants. La parité et l'exigence `workflow.md` restent strictement bloquantes sur `aic`/`aic-*` (garde-fous : cas 3 et 4 de `tests/unit/test-check-shims-project-owned-skills.sh`, vérifié discriminant). Classement : PATCH.
- 2026-09-10 (HANDOFF workflow → core, lot échelle de coût des modèles de `workflow/agent-behavior`) : le bloc `AIC-RESTITUTION-CONDENSE` d'`AGENTS.md` et de `template/AGENTS.md.jinja` est réaligné sur la source canonique — une seule ligne réécrite (recommandation du modèle le moins cher qui tient la tâche), 11 lignes et marqueurs inchangés. Propagation mécanique du condensé : aucun contrat de shim, aucune hard rule et aucun mécanisme de parité modifiés ; `check-shims.sh` PASS.
- 2026-09-10 (HANDOFF workflow → core, fix `workflow/agent-behavior` — clarification modèle conseillé) : nouvelle réécriture de la même ligne du bloc `AIC-RESTITUTION-CONDENSE` d'`AGENTS.md` et de `template/AGENTS.md.jinja` : la réécriture précédente du jour avait perdu la formule imposée « Modèle conseillé pour la suite : … » et la clause « ne change jamais le modèle de la conversation en cours », rendant la recommandation lisible comme un changement du modèle de session. Les deux sont restaurées ; 11 lignes et marqueurs inchangés. Propagation mécanique : aucun contrat de shim, aucune hard rule et aucun mécanisme de parité modifiés ; `check-shims.sh` PASS.
- 2026-09-11 (HANDOFF workflow → core, lot frontière de délégation de `workflow/agent-behavior`) : le bloc `AIC-RESTITUTION-CONDENSE` d'`AGENTS.md` et de `template/AGENTS.md.jinja` est réaligné sur la source canonique — une ligne allégée, une ligne ajoutée (11 → 12 lignes, marge 2 lignes avant `MAX_LINES_AGENTS=30`). Propagation mécanique du condensé : aucun contrat de shim, aucune hard rule et aucun mécanisme de parité modifiés ; `check-shims.sh` PASS.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.github/copilot-instructions.md`, `AGENTS.md` (et miroirs du modèle) reformulés — la consigne ambiguë « Avant DONE » devient trois états de fin de tâche (Lecture terminée, Modification vérifiée, Prêt à livrer) ; contrat propre à cette fiche inchangé.
- 2026-12-20 — surface traversée par le lot « boucles qui écrivent » (porteuse : `core/feature-index-cache`) : la boucle des références de workflow des skills (`check-shims.sh` et miroir). Chaque boucle concernée lit désormais toute son entrée avant d'écrire : avec Bash 3.2, une boucle nourrie par `< <(…)` qui écrit dans un tube pendant que son processus enfant se termine perdait la ligne (« Interrupted system call »). Sortie, ordre et code de retour inchangés (comparés avant et après), autant de processus qu'avant ; cette fiche n'évolue pas. Détail et preuves : historique de `core/feature-index-cache`.
- 2026-12-22 — surface traversée : préparation de la version 2.0.0 (retrait de `gemini` reporté à une version majeure ultérieure) ; aucun changement de comportement de cette fiche.
