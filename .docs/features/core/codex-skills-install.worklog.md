# Worklog — core/codex-skills-install

## 2026-10-06 — fraîcheur des skills Codex distribués

- Les gabarits `aic-review` et `aic-ship` décrivent le repli à un fournisseur en contexte neuf ; le mécanisme d'installation reste inchangé.
- Les copies runtime `.agents` n'ont pas pu être régénérées : le profil d'écriture du worktree les refuse.

## 2026-05-04 — création
- Feature créée par /aic-feature-new
- Scope : core
- Intent initial : Installer les skills Codex avec ai_context

## 2026-05-04 — implémentation
- Ajout de `.agents/skills/` au template quand `codex` est sélectionné.
- Ajout des wrappers `aic-*`, `aic-feature-*` et `aic-quality-gate`.
- Documentation README/CHANGELOG mise à jour.
- Validation : `check-shims`, `check-features`, `smoke-test` passent.

## 2026-05-04 16:37 CEST — DONE

### Evidence
- Build : non applicable (template/scripts shell)
- Tests : `bash tests/smoke-test.sh` OK
- Gate : `check-shims`, `check-ai-references`, `check-features`, `check-feature-docs --strict core/codex-skills-install`, `check-feature-coverage`, `measure-context-size` OK

### Résumé livré
- Installation conditionnelle de `.agents/skills/` quand `codex` est sélectionné.
- Wrappers Codex ajoutés pour `aic-*`, `aic-feature-*` et `aic-quality-gate`.
- Smoke-test étendu pour vérifier la génération des skills Codex.
- Documentation README et CHANGELOG mise à jour.

### Commit suggéré
feat(core): installer les skills Codex par défaut
## 2026-05-05 — freshness
- Impact documentaire : README et smoke-test mentionnent le nouvel overlay projet sans changer les wrappers Codex.
- Validation associée : smoke-test PASS.

## 2026-05-06 — alignement dogfood Codex/Claude
- Intent : aligner la surface de skills disponible localement pour Codex avec les skills intentionnels déjà présents côté Claude.
- Changement prévu : synchroniser `.agents/**` depuis le rendu Copier minimal et faire échouer `check-dogfood-drift.sh` en cas de divergence.

## 2026-05-06 — update
- Ajout du wrapper Codex `aic-document-feature`.
- Le skill délègue au workflow partagé `.ai/workflows/document-feature.md`.
- Validation prévue : smoke-test [19/28] et dogfood drift.

## 2026-05-06 — freshness commit
- Impact couvert : README, template Codex et smoke-test référencent le nouveau wrapper.
- Aucun changement sur le mécanisme d'installation Codex hors ajout du skill.
- Validation associée : `check-dogfood-drift.sh`, `check-shims.sh`, `check-ai-references.sh`, smoke-test PASS.
## 2026-05-06 — freshness
- Intent : tracer l'alignement README/CHANGELOG/smoke autour de la surface Codex `aic-*`, incluant `aic-document-feature`.
- Validation : couvert par `check-features` et `tests/smoke-test.sh`.

## 2026-05-06 — freshness README
- Intent : verifier que le README repositionné décrit correctement les skills Codex locaux `aic-*`.
- Validation : `check-ai-references`, `check-features`.

## 2026-05-06 21:57 — update
- Intent : réduire l'ambiguïté UX des primitives Codex.
- Changement : descriptions `aic-feature-*` et `aic-quality-gate` marquées `Primitive interne/fallback` dans `.agents/skills/**` et `template/.agents/skills/**`.
- Décision : conserver les wrappers pour les appels explicites, mais recommander la surface intentionnelle (`aic-frame/status/review/ship/document-feature`) et le langage naturel.
- Validation : dogfood drift et smoke-test à lancer.

## 2026-05-11 — aic-frame durable
- Impact Codex : `.agents/skills/aic-frame/*` et `template/.agents/skills/aic-frame/*` alignés sur le cadrage durable référençable.
- Garde-fou maintenu : les wrappers Codex restent intentionnels ; aucune création de feature sans confirmation humaine.
- Validation : `check-dogfood-drift`, `check-features`, `check-feature-docs workflow/aic-frame-external-reference`, smoke sur copie Git propre.

## 2026-05-12 — impact partagé test lock index

- Fichiers/surfaces : `tests/smoke-test.sh`.
- Contexte : `quality/index-lock-contract` renforce le smoke test global.
- Impact : aucun changement des skills Codex ; la suite de validation couvre le lock d'index.
- Validation portée par `quality/index-lock-contract`.

## 2026-05-12 — impact Q4 régressions ciblées

- Surface : `tests/smoke-test.sh`.
- Impact : le smoke lance maintenant les tests unitaires Q4 avant les validations d'installation ; aucun changement des skills Codex.
- Validation : `bash tests/smoke-test.sh` PASS.

## 2026-05-12 — veille Claude/Codex
- Impact indirect : README et smoke-test restent compatibles avec les skills Codex existants pendant l'ajout des contrats multi-agent.
- Aucun changement sur `.agents/skills/**` ni sur l'installation des skills Codex.
- Validation : `check-shims`, `check-ai-references` et smoke-test PASS.

## 2026-06-26 — couverture incidente (workflow/auto-worklog fix churn date)
- Surface partagée touchée (tests/smoke-test.sh, gabarit flush, ou tests/unit) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-26 — couverture incidente (CHANGELOG clôture session)
- `CHANGELOG.md` (entrées [Unreleased] des features de la session) couvert par le glob `touches:` de cette feature. Aucun changement de comportement propre. (CHANGELOG.md = candidat touches_shared, cf. quality/touches-breadth-guard.)

## 2026-06-28 — couverture incidente (Phase 0 audit : exclusion guardrails dans check-dogfood-drift)
- Surface partagée touchée (`.ai/scripts/check-dogfood-drift.sh` : ajout `.ai/guardrails.md` aux exclusions). Aucun changement de comportement propre à cette feature. (Coût de sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-29 — couverture incidente (fix .session-docs.log dans exclusions drift)
- Surface partagee touchee (check-dogfood-drift.sh). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-07-06 — couverture incidente (workflow/evidence-discipline)
- workflow.md des skills d'analyse (aic-review/diagnose/pilot/frame, Claude+Codex+templates) : une règle non négociable « discipline de preuve » ajoutée — toute affirmation prouvée (source citée) ou étiquetée Hypothèse / À vérifier. Aucun changement du contrat propre de cette fiche. Validation portée par `workflow/evidence-discipline`.

## 2026-07-07 — couverture incidente (workflow/intentional-skills, P3)
- Les 6 wrappers Codex procéduraux `aic-feature-{new,done,handoff,resume,update}` et `aic-quality-gate` (racine `.agents/skills/` + miroirs `template/.agents/skills/`) sont supprimés — surface skills réduite (chantier P3). Aucun canal externe ne les référençait ; zéro perte de capacité (`.ai/workflows/*` reste la source canonique). `copier.yml` (message après copy) et `tests/smoke-test.sh` (étape [19/28], assertion d'absence) alignés. Aucun changement du contrat propre de cette fiche.
- Validation portée par `workflow/intentional-skills`.

## 2026-09-07 — HANDOFF depuis workflow/agent-behavior

- Les réponses de `aic-diagnose` et `aic-status` côté Codex suivent la restitution adaptative, avec leurs miroirs template.
- Aucun changement de l'installation, du catalogue ou du routage des skills Codex. Validation du lot suivie dans `workflow/agent-behavior`.

## 2026-11-24 — `aic-ship` lance la dérive et l'hygiène du texte (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Étape 2 d'`aic-ship` (`.agents` et `.claude`, gabarits compris, copies identiques) : `check-dogfood-drift.sh` et `check-text-hygiene.sh`, gardés par l'existence du script (dépôt source seulement) ; échec, y compris « copier introuvable », ⇒ NO-GO. Constat de la relecture Codex : sans cela, la dérive retirée de « Modification vérifiée » n'était pas garantie sur la voie `aic-ship`. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — `aic-ship` aligné sur la validation complète (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Étape 2 d'`aic-ship` (quatre copies identiques) : ajout de `check-skills-parity.sh`, `check-agent-config.sh` et `check-feature-docs.sh --strict <scope/id>` (fiche principale du delta), constat de la deuxième relecture Codex : ces protections, retirées de « Modification vérifiée », n'étaient pas garanties sur la voie `aic-ship`. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — `aic-ship` applique les Phases 1 à 3 de la gate (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Troisième relecture Codex : une liste partielle de contrôles dans `aic-ship` laissait passer des cas que la validation complète refuse (fiche `done` incomplète, orphelin en mode strict, blocages déclarés). L'étape 2 applique maintenant les Phases 1 à 3 de `.ai/workflows/quality-gate.md` avec `<scope/id>`, comme `feature-done` ; la liste ajoutée plus tôt le même jour est retirée (doublon). Les entrées précédentes du jour qui parlaient d'« alignement » sont dépassées par celle-ci.
