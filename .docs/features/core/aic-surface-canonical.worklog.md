# Worklog — core/aic-surface-canonical

## 2026-10-09 — aic.sh dev refuse les anciennes clés seules (traversée par workflow/aic-dev-skill)

- `aic.sh dev` (+ miroir jinja) : quand `debate.codex_args`/`claude_args` sont posées sans `debate.review_<niveau>`, la ligne du niveau affiche « ATTENTION : anciennes clés seules, refusées par la sonde (code 40) » et le verdict devient `en session` en nommant les tables manquantes, au lieu d'annoncer une compatibilité que la revue adverse ne tenait pas.
- Test rouge→vert : `tests/unit/test-debate-config.sh`. Détail : worklog `workflow/aic-dev-skill` du 2026-10-09.

## 2026-10-06 — route aic-dev sans cockpit

- `aic.sh dev` ne classe plus un cockpit absent ou introuvable comme précondition fausse ; il annonce la sonde directe des CLI.
- La route publique reste inchangée et n'appelle aucun agent.
- Validation portée par `test-debate-config.sh`.

## 2026-10-06 — annonce aic-dev à un agent

- `aic.sh dev` affiche les candidats ordonnés par niveau et précise qu'un seul agent répondant suffit ; `MIGRATION.md` retire l'ancien opt-in de revue dégradée.
- La surface et les routes publiques restent inchangées.

## 2026-05-06 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : core
- Intent initial : unifier la surface utilisateur canonique autour de `aic`

## 2026-05-06 — implementation
- Intent : migration breaking propre vers la surface `aic` sans alias legacy.
- Fichiers/surfaces : wrapper runtime/template `aic.sh`, README racine/downstream, message Copier, docs migration/update, smoke-test, fiches feature touchant l'ancien wrapper.
- Décision : `aic-document-feature` est expose comme intention officielle ; `diagnose` evite le faux positif `adr` sur `cadrage`.
- Validation : `bash -n`, `aic.sh --help`, `aic.sh frame`, `aic.sh diagnose`, `aic.sh document-feature`, `check-shims`, `check-ai-references`, `check-features`, `check-feature-docs core/aic-surface-canonical`, `check-feature-coverage`, `measure-context-size`, `tests/smoke-test.sh`.
- Next : relire le delta puis commit dedie du sous-chantier si le scope convient.

## 2026-05-06 — freshness README
- Intent : verifier que la réécriture README conserve la surface canonique `aic` sans réintroduire d'ancien alias public.
- Validation : `check-ai-references`, `check-feature-docs product/readme-positioning`.

## 2026-05-06 — retours review
- Intent : traiter les retours review sur la migration canonique `aic`.
- Fichiers/surfaces : `.ai/scripts/aic.sh`, `template/.ai/scripts/aic.sh.jinja`, contrat product `aic.sh product-*`.
- Décision : `aic ship` ne filtre plus les suppressions/renommages staged via `--diff-filter=AM`, le hint ne déduit plus `feat:` d'une fiche seule, et le contrat produit ne mentionne plus l'ancien wrapper.
- Validation : prévue via `bash -n`, `check-*`, `aic ship` et smoke ciblé.
- Next : commit dédié `fix:` après quality gate.

## 2026-05-06 22:46 — auto
- Fichiers modifiés :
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
  - template/.agents/skills/aic-ship/SKILL.md.jinja
  - template/.agents/skills/aic-status/SKILL.md.jinja
  - template/.claude/skills/aic-frame/workflow.md.jinja
  - template/.claude/skills/aic-ship/SKILL.md.jinja
  - template/.claude/skills/aic-status/SKILL.md.jinja

## 2026-05-08 — freshness
- Impact indirect : nettoyage drift README runtime/template + note mainteneur PROJECT_STATE (driver core/dogfood-runtime-sync).
- Aucun changement de contrat propre a cette feature.

## 2026-05-12 — alignement dogfood
- Impact : `PROJECT_STATE.md`, `README_AI_CONTEXT.md` et `template/README_AI_CONTEXT.md.jinja` restent alignes avec la surface publique `aic-*`.
- Validation : `check-dogfood-drift.sh` PASS.

## 2026-05-12 — impact partagé test lock index

- Fichiers/surfaces : `tests/smoke-test.sh`.
- Contexte : `quality/index-lock-contract` ajoute une assertion smoke sur le timeout de `with_index_lock`.
- Impact : aucune evolution de surface AIC ; le smoke couvre une regression runtime supplementaire.
- Validation portée par `quality/index-lock-contract`.

## 2026-05-12 — impact Q4 régressions ciblées

- Surface : `tests/smoke-test.sh`.
- Impact : ajout d'un appel aux tests unitaires de regressions Q4 dans le smoke, sans modifier la surface utilisateur `aic`.
- Validation : `bash tests/smoke-test.sh` PASS.

## 2026-05-12 — veille Claude/Codex
- Impact indirect : README, README runtime/template et smoke-test exposent les contrats subagents/hooks/MCP sans changer la commande canonique `aic`.
- Aucun alias legacy ou nouvelle surface CLI ajoute.
- Validation : `check-ai-references`, `check-shims` et smoke-test PASS.

## 2026-06-01 — copier.yml : ajout _min_copier_version (audit U10)

- `copier.yml` reçoit un plancher `_min_copier_version: "9.0.0"` (setting moteur, porté par core/template-engine). Aucun impact sur le périmètre de cette feature ; entrée de traçabilité car `copier.yml` reste dans son `touches:`.

## 2026-06-01 12:33 — auto
- Fichiers modifiés :
  - copier.yml

## 2026-06-02 10:13 — auto
- Fichiers modifiés :
  - template/.agents/skills/aic-ship/SKILL.md.jinja
  - template/.claude/skills/aic-ship/SKILL.md.jinja

## 2026-06-08 — freshness PROJECT_STATE v0.13.0 (audit DOC-1)
- Intent : corriger l'écart doc↔réalité relevé par l'audit hebdo (DOC-1) — `PROJECT_STATE.md` restait bloqué sur v0.12.0 alors que v0.13.0 est releasée (CHANGELOG + tag `v0.13.0`), en violation de la checklist `RELEASE.md:57`.
- Fichiers/surfaces : `PROJECT_STATE.md` (version publiée, section « État actuel » v0.13.0, liste des tags). Aucun changement de surface `aic`.
- Décision : ajouter une section « État actuel (v0.13.0) » (contrat read-only des checks, index contract v2, surface CLI `aic` breaking, installation Codex `.agents/`) et conserver l'état v0.12.0 en rappel.
- Validation : `check-ai-references`, `check-features --no-write`, `check-dogfood-drift.sh` (PROJECT_STATE root-only, non templaté).

## 2026-06-19 14:53 — auto
- Fichiers modifiés :
  - template/.agents/skills/aic-onboard/SKILL.md.jinja
  - template/.agents/skills/aic-onboard/workflow.md.jinja
  - template/.claude/skills/aic-onboard/SKILL.md.jinja
  - template/.claude/skills/aic-onboard/workflow.md.jinja
  - tests/smoke-test.sh

## 2026-06-19 15:14 — auto
- Fichiers modifiés :
  - CHANGELOG.md
  - docs/upgrading.md

## 2026-06-19 17:52 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-19 18:03 — auto
## 2026-06-08 16:51 — auto
- Fichiers modifiés :
  - PROJECT_STATE.md

## 2026-06-25 12:34 — auto
- Fichiers modifiés :
  - CHANGELOG.md
  - MIGRATION.md
  - copier.yml
  - docs/upgrading.md
  - template/.ai/scripts/aic.sh.jinja

## 2026-06-26 11:34 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-26 15:48 — auto
- Fichiers modifiés :
  - CHANGELOG.md

## 2026-06-26 — couverture incidente (workflow/auto-worklog fix churn date)
- Surface partagée touchée (tests/smoke-test.sh, gabarit flush, ou tests/unit) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-26 16:56 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-26 17:25 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-28 20:34 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-06-26 — couverture incidente (CHANGELOG clôture session)
- `CHANGELOG.md` (entrées [Unreleased] des features de la session) couvert par le glob `touches:` de cette feature. Aucun changement de comportement propre. (CHANGELOG.md = candidat touches_shared, cf. quality/touches-breadth-guard.)

## 2026-06-28 21:09 — auto
- Fichiers modifiés :
  - CHANGELOG.md

## 2026-06-29 — PROJECT_STATE : note mainteneur remediation (A7)
- Ajout note 2026-06-29 pointant vers le frame de remediation (registre de reprise) + resume des durcissements de session. Vue mainteneur rendue exacte (audit A7).
- Fichiers : PROJECT_STATE.md

## 2026-06-30 — surface aic-pilot + ownership dispatcher
- `aic.sh` documente `pilot` comme bootstrap skill-only et garde la surface CLI scriptable sans transformer le pilotage en commande déterministe.
- `README_AI_CONTEXT.md` et son template exposent `aic-pilot` dans la surface utilisateur commune Claude/Codex.
- Reclassification freshness `(a')` : `aic.sh`, `template/.ai/scripts/aic.sh.jinja`, `README_AI_CONTEXT.md` et `template/README_AI_CONTEXT.md.jinja` restent propriétaires exacts de `core/aic-surface-canonical`; les features consommatrices passent en `touches_shared`.

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : `aic.sh` consomme le provider VCS pour les compteurs de delta, review et ship. La surface commande reste inchangée.
- Validation portée par `core/vcs-provider-abstraction`.

## 2026-07-03 — done
- Intent : clôture documentaire de `core/aic-surface-canonical`.
- Fichiers/surfaces : `.docs/features/core/aic-surface-canonical.md`, `.docs/features/core/aic-surface-canonical.worklog.md`.
- Décision : statut `done` ; la surface publique `aic`/`aic-*` est stable, `aic-pilot` et `aic-onboard` sont intégrés, et les changements VCS récents n'ont pas ajouté d'alias legacy.
- Doc Impact Decision : C — fiche feature et worklog mis à jour.
- Validation prévue : `aic.sh --help`, checks shims/références/features/freshness, mesure contexte et smoke ciblé/full selon coût avant commit.
- Next : aucune action immédiate ; rouvrir si une nouvelle commande publique `aic` ou un alias legacy est ajouté.
## 2026-07-03 — routage aic knowledge

- Intent : tracer l'extension minimale de la surface CLI publique `aic` pour la feature `workflow/knowledge-publish-search-link`.
- Fichiers/surfaces : `.ai/scripts/aic.sh`, `template/.ai/scripts/aic.sh.jinja`.
- Décision : `aic.sh` ajoute seulement l'aide et le dispatch `knowledge` vers `knowledge.sh`; la logique publish/search/link/import reste en scope workflow.
- Validation : couverte par `bash tests/unit/test-knowledge-workflow.sh`, `bash tests/unit/test-template-jinja-raw-braces.sh`, `bash .ai/scripts/check-dogfood-drift.sh`, puis freshness stricte à relancer.
- Next : aucune action core ; rouvrir seulement si la taxonomie publique `aic` change au-delà du routage knowledge.

## 2026-07-06 — couverture incidente (workflow/codex-hooks-parity)
- `README_AI_CONTEXT.md` (+ miroir jinja) : section Runtime — ajout de la ligne Codex (hooks natifs `.codex/hooks.json` si `enable_codex_hooks=true`, trust de la couche projet) ; section Contrats avancés alignée. Aucun changement de la surface `aic`.
- Validation portée par `workflow/codex-hooks-parity`.

## 2026-07-06 — couverture incidente (core/agents-md-shim-canonical, P2 commit ③)
- `template/README_AI_CONTEXT.md.jinja` : ligne Cursor (conditionnelle) réécrite — AGENTS.md natif + `.mdc` scopés par globs, protocol-reminder retiré. Aucun changement de la surface `aic`. Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-06 — couverture incidente (core/agents-md-shim-canonical, P2 commit ④)
- `MIGRATION.md` : nouveau § « Shims Copilot / Cursor — élagage AGENTS.md natif » (conséquences copier update, enable_copilot_shim, rollback). Aucun changement de la surface `aic`. Validation portée par `core/agents-md-shim-canonical`.

## 2026-07-06 15:08 — auto
- Fichiers modifiés :
  - MIGRATION.md

## 2026-07-07 — couverture incidente (fix post-review, core/agents-md-shim-canonical)
- MIGRATION.md / docs/upgrading.md : sémantique `copier update` des shims élagués corrigée sur preuve empirique (copier update ne supprime jamais un chemin `_exclude`). Aucun changement du contrat propre de cette fiche. Validation portée par `core/agents-md-shim-canonical`.
## 2026-07-06 — couverture incidente (workflow/evidence-discipline)
- workflow.md des skills d'analyse (aic-review/diagnose/pilot/frame, Claude+Codex+templates) : une règle non négociable « discipline de preuve » ajoutée — toute affirmation prouvée (source citée) ou étiquetée Hypothèse / À vérifier. Aucun changement du contrat propre de cette fiche. Validation portée par `workflow/evidence-discipline`.

## 2026-07-07 — couverture incidente (workflow/intentional-skills, P3)
- Les 6 wrappers Codex procéduraux `aic-feature-{new,done,handoff,resume,update}` et `aic-quality-gate` (racine `.agents/skills/` + miroirs `template/.agents/skills/`) sont supprimés — surface skills réduite (chantier P3). Aucun canal externe ne les référençait ; zéro perte de capacité (`.ai/workflows/*` reste la source canonique). `copier.yml` (message après copy) et `tests/smoke-test.sh` (étape [19/28], assertion d'absence) alignés. Aucun changement du contrat propre de cette fiche.
- Validation portée par `workflow/intentional-skills`.

## 2026-07-07 — couverture incidente (P4 gouvernance bash, chantier ANALYSE.md)
- `CONTRIBUTING.md` : ajout d'un § « Moratoire sur la croissance du moteur bash » sous « Ajouter un script runtime » — pas de yq obligatoire (décision existante `core/feature-mesh-contract-alignment` maintenue après clarification utilisateur), gel de toute nouvelle logique bash non triviale sans justification écrite. Aucun changement de la surface `aic` ni du runtime.

## 2026-07-07 — couverture incidente (P5 assainissement matrice)
- `README_AI_CONTEXT.md` (+ miroir jinja) : mention TFVC requalifiée « best-effort, non testé end-to-end ». Aucun changement de la surface `aic`.

## 2026-07-07 — hygiène repo : archivage des audits historiques (P6)
- Intent : chantier P6 d'ANALYSE.md — AUDIT.md et AUDIT_2026-05-06.md sont des rapports figés (aucune modification depuis mai 2026) qui alourdissent la racine du repo.
- Vérification avant déplacement : `rg` sur tout le mesh — AUDIT.md = 0 référence, AUDIT_2026-05-06.md = 1 référence (`touches:` de cette fiche). Aucune autre fiche ni script ne les référence (les mentions dans docs/audit/reports/ et docs/benchmarks/ sont de la prose historique/logs figés, non éditée).
- Fichiers/surfaces : `docs/archive/AUDIT.md`, `docs/archive/AUDIT_2026-05-06.md` (git mv) ; `PROJECT_STATE.md` (lien ajouté) ; cette fiche (`touches:` corrigé vers le nouveau chemin).
- Décision explicitement bornée : les 60 fiches `status: done` restent en place — `build-feature-index.sh` scanne `-mindepth 2 -maxdepth 2`, non récursif ; les archiver hors de `.docs/features/` casserait `depends_on`/`touches` sans bénéfice (déjà masquées du reminder par défaut). Confirmé avec l'utilisateur avant d'agir plutôt que suivi à la lettre depuis ANALYSE.md.
- Validation : check-features/check-shims/check-dogfood-drift + smoke complet au commit.

## 2026-07-07 — audit 2026-07-07
- Surface `aic.sh` touchée pour N3 : registre de fichiers temporaires avec cleanup EXIT, sans supprimer le répertoire rendu par `template-diff` qui reste volontairement inspectable.
- Contrat public inchangé : mêmes commandes `aic`, meilleur nettoyage des fichiers intermédiaires.
- Validation prévue : `bash -n .ai/scripts/aic.sh template/.ai/scripts/aic.sh.jinja`, `aic status`/checks finaux.

## 2026-07-07 18:51 — auto
- Fichiers modifiés :
  - MIGRATION.md

## 2026-07-16 — HANDOFF commande okf-indexes
- Propriété directe de `aic.sh` conservée ; les features consommatrices sont reclassées en `touches_shared:`.
- La surface canonique expose `aic migrate okf-indexes` sans changer les commandes existantes.
- Validation : routage CLI couvert par `test-feature-markdown-indexes.sh` et le smoke Copier.
## 2026-07-17 — orchestration publique des migrations
- HANDOFF interne core depuis `core/migration-orchestrator` : ajout des routes publiques `aic migrate plan` et `aic migrate all [--apply]` sans casser les sous-commandes existantes.
- Aide runtime/template et README consommateur alignés ; la logique reste isolée dans `migrate-all.sh`.
- Validation ciblée : `test-migration-orchestrator.sh` couvre le dispatch, le dry-run strict et les arguments invalides.

## 2026-07-24 — couverture incidente (pilotage P13)
- `README_AI_CONTEXT.md` (+ miroir template) reçoit un pointeur vers le nouveau `GLOSSARY.md`, propriété de la fiche glossaire. Aucun changement de la surface `aic`.

## 2026-07-24 — dégraissage PROJECT_STATE.md (pilotage P5)
- Section « Architecture (vue d'ensemble) » (26 lignes) retirée : redondante avec le code et README.md, jamais synchronisée de façon fiable.
- Cascade « État actuel vX / rappel v(X-1) / rappel v(X-2) » collapsée : seul l'état v0.14.0 reste, pointeur unique vers CHANGELOG.md pour l'historique complet — évite que la section grossisse indéfiniment à chaque release.
- Roadmap allégée des items ✅ déjà livrés (redondants avec CHANGELOG). 146 → 91 lignes.
- Prémisse initiale du pilotage P5 sur « quality gate ×3 » et stubs `rules/core.md`/`rules/quality.md` invalidée après lecture complète : ce sont un contrat (QUALITY_GATE.md), une procédure (workflows/quality-gate.md) et des points d'extension volontairement minimaux — pas une triplication. Aucun changement sur ces 3 fichiers.
- Validation : `check-ai-references.sh` PASS (aucune ancre cassée), aucune autre fiche ne référence ce fichier via `touches:`.

## 2026-07-24 — couverture incidente (pilotage P7)
- `PROJECT_STATE.md` référence le nouveau `check-runtime-template-mirror.sh` en complément de la règle anti-drift écrite. Aucun changement de la surface `aic`.

## 2026-07-24 — couverture incidente (pilotage P12)
- `aic.sh` / `aic.sh.jinja` : ajout de la route `init` (dispatch + aide), additive uniquement. Le détail fonctionnel vit dans `workflow/aic-init`.

## 2026-07-24 — routes onboard + dev-plan (pilotage P15, additive-only)
- Écart réel trouvé par vérification directe : `aic-onboard` et `aic-dev-plan` sont des skills existants (le premier dans la taxonomie canonique depuis 2026-06-19), mais `aic.sh` n'avait de route ni pour l'un ni pour l'autre. Corrigé : deux nouvelles entrées de dispatch (`onboard`, `dev-plan`), même style que `pilot` (message d'orientation vers le skill, pas de logique dupliquée puisque les deux sont purement conversationnels — vérifié qu'aucun script `.ai/scripts/` ne les porte).
- Contrat § de la fiche mis à jour : liste des 10 intentions rendue explicite (elle en oubliait 3 : `pilot`, `onboard`, `dev-plan`), plus la règle de dérivation `aic.sh <verbe>` = nom du skill sans `aic-`.
- Alias `frame-bootstrap`/`frame-context` : déjà documentés dans `aic.sh --help` mais absents de la prose (`README_AI_CONTEXT.md`, `docs/getting-started.md`). Un footnote ajouté dans `docs/getting-started.md` (pas de duplication dans README pour limiter le risque de drift — cf. `aic.sh --help` comme source de vérité). Retrait explicitement hors périmètre (breaking, reporté à P16/v1.0).
- `docs/getting-started.md` : ligne `aic-onboard` manquante dans la table « Quand utiliser quoi » (8/10 intentions listées) — ajoutée. Ajouté à `touches_shared` de cette fiche (documentation de la surface `aic`, cohérent avec son objet).
- Validation : `bash .ai/scripts/aic.sh onboard` / `dev-plan` testés directement (sortie attendue), `check-dogfood-drift.sh` + smoke complet PASS après mirroring runtime/template.

## 2026-07-24 — couverture incidente (v1.0, retrait gemini)
- `README_AI_CONTEXT.md` (+ miroir template) : mention cross-agent réduite à Claude/Codex/Cursor/Copilot. Aucun changement de la surface `aic`. Détail dans `core/agents-md-shim-canonical`.

## 2026-07-28 15:51 — auto
- Fichiers modifiés :
  - .ai/scripts/aic.sh
  - template/.ai/scripts/aic.sh.jinja

## 2026-07-24 — v1.0 / classification CLI en 4 niveaux (pilotage P16 Bloc A)
- Décision utilisateur (Bloc A, question 2) : classification validée telle que proposée.
- `aic.sh --help` (+ miroir template, vérifié identique) restructuré : en-tête expliquant les 4 niveaux et leur garantie SemVer, puis sections `── stable ──` (10), `── stable-maintenance ──` (17), `── deprecated ──` (3), `── interne ──` (1).
- Vérification outillée plutôt que visuelle : script ad-hoc confrontant les routes du `case` de dispatch (31) aux entrées de l'aide — zéro route non listée, zéro entrée sans route.
- `deprecated` porte désormais une raison explicite : alias historiques pour `frame-bootstrap`/`frame-context`, `decision_state=cut` pour `knowledge` (cohérence avec l'arbitrage P1 du même jour).
- Assertion smoke réécrite (l'ancienne grepait l'en-tête « Commandes utilisateur : », désormais absent) : exige les 4 en-têtes + vérifie le classement de 2 routes témoins par section. Smoke complet PASS.

## 2026-07-24 — couverture incidente (v1.0, B9 clés context.*)
- `PROJECT_STATE.md` : item roadmap « Consommer context.show_statuses / default_focus » passé de 🚧 à ✅ (livré en v1.0). Aucun changement de la surface `aic`.

## 2026-07-24 — couverture incidente (v1.0, TFVC + gemini déprécié)
- `README_AI_CONTEXT.md` (+ miroir template) : mention TFVC requalifiée (couvert e2e, détection indépendante de la locale, renvoi vers la procédure d'update workspace). Runtime réaligné sur le rendu template après un drift détecté par la gate. Aucun changement de la surface `aic`.

## 2026-07-24 — v1.0 / C12+C13 : manifeste de surface + moratoire gaté
- `tests/unit/test-surface-manifest.sh` : snapshot des 8 éléments du contrat public. Choix d'implémentation : `yq`/`jq` uniquement, fichier dans `tests/` — aucune logique de parsing ajoutée au moteur bash (hors moratoire bash, contrairement à ce qu'un manifeste écrit en bash pur aurait coûté).
- Au-delà du snapshot, 2 invariants encodés : aucune migration native ne contient `--apply` (Copier n'écrit jamais dans le mesh d'un consommateur) ; aucune route du dispatch absente de l'aide (anti-route-fantôme).
- **Vérifié discriminant sur 4 dérives réelles** avant de le déclarer utile : ajout d'une valeur de choix Copier, migration native passée en `--apply`, retrait d'un champ requis du schéma, renommage d'une route stable. Chacune fait échouer le manifeste avec un message actionnable (valeur gelée vs observée + rappel de la décision de bump).
- 2 défauts de mon propre test corrigés en cours de route : `jq -rS` ne trie pas un tableau `to_entries` (l'assertion de types comparait un ordre d'insertion — remplacé par `sort_by(.key)`), et un `sed 's/dev-plan,//'` qui masquait une route au lieu de l'inclure dans la valeur gelée.
- Câblé CI (`ai-context-check.yml`, source-only) + smoke `[0q4/28]`. Pas de miroir template : un consommateur n'a ni `copier.yml` ni `template/`, donc rien à snapshoter — même raison que `check-release-coherence.sh`.
- C13 : CONTRIBUTING § « Moratoire de surface (v1.0+) ». Différence assumée avec le moratoire bash : celui-ci est **gaté automatiquement** car les surfaces sont énumérables (le moratoire bash reste une règle de revue, la « trivialité » n'étant pas mesurable). Table SemVer explicite + le piège vérifié de la valeur de choix Copier documenté comme justification du niveau `deprecated`.

## 2026-07-28 — release v1.0.0 : PROJECT_STATE réécrit sur le contrat gelé
- `PROJECT_STATE.md` : section « État actuel » passée de v0.14.0 à v1.0.0, réorganisée autour du contrat public gelé (8 éléments, surface CLI classée en 4 niveaux, `type` requis, TFVC couvert e2e, `gemini` déprécié, clés `context.*` réellement lues, release outillée) et pointant vers CONTRIBUTING § Moratoire de surface pour la règle SemVer. Version publiée mise à jour.
- Mention TFVC « best-effort, non testé end-to-end » retirée de l'état projet : elle était devenue fausse après le chantier B4.

## 2026-08-06 — release v1.0.1 : ligne de version
- `PROJECT_STATE.md` : « Dernière version publiée » passée à v1.0.1. Aucun changement de la surface `aic` elle-même — le contenu de la release est un fix de `check-product-links` et un resserrement du périmètre de la parité skills au namespace réservé `aic`/`aic-*`, dont cette fiche reste propriétaire côté nommage.

## 2026-08-06 22:27 — auto
- Fichiers modifiés :
  - PROJECT_STATE.md

## 2026-08-07 12:35 — auto
- Fichiers modifiés :
  - template/.agents/skills/aic-review/workflow.md.jinja
  - template/.agents/skills/aic-ship/workflow.md.jinja
  - template/.claude/skills/aic-review/workflow.md.jinja
  - template/.claude/skills/aic-ship/workflow.md.jinja

## 2026-08-07 14:27 — auto
- Fichiers modifiés :
  - README_AI_CONTEXT.md
  - template/README_AI_CONTEXT.md.jinja

## 2026-08-20 — impact core/feature-intent-retrieval

- Nouvelle route publique `aic.sh search "<mots>"` → `features-search.sh` : point d'entrée par
  intention, pendant de `document-feature <path>` pour le déclencheur `paths`.
- L'alias `features-search` a été retiré du dispatch : une seule route publique par capacité,
  conformément au manifeste qui exige que toute route du dispatch soit listée dans l'aide.
- `tests/unit/test-surface-manifest.sh` : routes gelées mises à jour (ajout compatible = MINOR).

## 2026-08-20 — correction post-review de l'engagement public

- La preuve disponible valide le fonctionnement du moteur, pas encore sa pertinence sur un corpus
  indépendant. La route `search` reste dans le dispatch mais passe de `stable` à `interne`.
- Le script direct demeure le point d'entrée prescrit ; aucun contrat public n'est figé avant mesure
  du rappel consommateur.
- Validation ciblée : `bash tests/unit/test-surface-manifest.sh` PASS.

## 2026-08-21 — release v1.1.0

- `PROJECT_STATE.md` passe la version publiée et l'état courant à v1.1.0.
- L'inventaire de surface reflète les deux routes internes `search` et `reminder` ; aucune route stable, stable-maintenance ou deprecated n'est retirée ni renommée.
- Les capacités livrées depuis v1.0.1 sont synthétisées sans modifier le contrat propre de cette fiche : recherche par intention encore expérimentale, restitution multi-agent et fiabilisation du runtime.
- Validation du commit de release : manifeste de surface, cohérence release, quality gate, huit rendus Copier et smoke complet PASS.
## 2026-08-25 — recommandation de version post-v1.1.0

- `PROJECT_STATE.md` conserve v1.1.0 comme dernière version publiée et annonce v1.1.1 comme PATCH
  recommandé non publié. Aucune route stable/interne n'est ajoutée, retirée ou reclassée ; le
  manifeste de surface reste inchangé.

## 2026-08-25 — release v1.1.1

- `PROJECT_STATE.md` passe la version publiée et l'état courant à v1.1.1 ; le `CHANGELOG.md`
  transforme la préparation `[Unreleased]` en section datée.
- Aucun élément du contrat public ni aucune route CLI n'est ajouté, retiré ou reclassé : la
  release reste un PATCH de fiabilité.

## 2026-08-25 — HANDOFF depuis core/vcs-provider-abstraction

- `README_AI_CONTEXT.md` et son miroir documentent la précédence TFVC, le
  fail-closed et l'exposition d'un wrapper `tf` au `PATH`. Aucune route `aic`,
  commande publique ni classification de surface n'est modifiée.
- Validation portée par `core/vcs-provider-abstraction` :
  `test-surface-manifest` et smoke complet PASS.

## 2026-08-25 — HANDOFF release v1.1.2 depuis core/vcs-provider-abstraction

- `PROJECT_STATE.md` passe la version publiée et l'état courant à v1.1.2, puis
  synthétise le provider TFVC fail-closed livré par le correctif.
- Aucune route `aic`, commande publique ou classification de surface ne change ;
  `bash tests/unit/test-surface-manifest.sh` reste PASS sans mise à jour du
  snapshot.
- Validation de release : `check-release-coherence.sh` PASS et branche locale à
  0 commit derrière `origin/main` après `git fetch origin main`.

## 2026-08-26 — HANDOFF release v1.1.3 depuis core/feature-intent-retrieval

- `PROJECT_STATE.md` passe la version publiée et l'état courant à v1.1.3, puis synthétise le score
  composé borné, le seuil de couverture, le reminder équilibré et le checkpoint chaud de
  fraîcheur.
- Aucune route `aic`, commande publique, clé de configuration ou enveloppe d'index n'est ajoutée,
  retirée ou reclassée : le manifeste de surface reste inchangé et la release est un PATCH.
- Le tag local `v1.1.3` est autorisé sur le commit de release ; le push reste soumis à une
  confirmation séparée.

## 2026-09-01 09:54 — auto
- Fichiers modifiés :
  - template/.agents/skills/aic-frame/workflow.md.jinja
  - template/.claude/skills/aic-frame/workflow.md.jinja

## 2026-09-01 12:21 — auto
- Fichiers modifiés :
  - PROJECT_STATE.md

## 2026-09-07 — couverture incidente (core/feature-intent-retrieval)

- Le manifeste de surface reconnaît la nouvelle clé effectivement lue `context.retrieval.additional_roots`.
- Aucun nouveau dispatcher public : `docs-search.sh` reste un outil interne prescrit par `.ai/index.md`.

## 2026-09-07 — HANDOFF depuis workflow/agent-behavior

- Les messages des workflows publics `aic-*` sont alignés sur la restitution adaptative dans les surfaces Claude/Codex et templates.
- Aucun nom, route, alias ou niveau de surface publique n'est ajouté, retiré ou reclassé. Validation du lot suivie dans `workflow/agent-behavior`.

## 2026-09-07 — préparation de la release v1.3.0

- `CHANGELOG.md` finalise les quatre commits depuis v1.2.0 sous v1.3.0 ; `PROJECT_STATE.md` reprend les évolutions de recherche, restitution et fiabilité.
- Décision SemVer : MINOR, avec le nouveau script et la clé optionnelle `context.retrieval.additional_roots` à défaut vide. Aucun changement supplémentaire du runtime ou du contrat dans ce lot de release.
- Impact documentaire : B — traçabilité dans le worklog et finalisation des documents de version ; les fiches existantes portent déjà les changements fonctionnels.
- Validation : `bash .ai/scripts/aic-release.sh` PASS (smoke complet, huit profils Copier et cohérence de version) ; gate structurelle, complétude et couverture strictes PASS ; `bash tests/unit/test-quality-gate-adoption-mode.sh` PASS.
- Vérification downstream sur une copie jetable de `bob-cadrage` : update depuis v1.1.3 sans `.rej`, 146 fichiers d'overlay et de fiches préservés, `check-shims.sh` PASS. Aucun update appliqué au projet source.
- Informations non bloquantes : un fichier revendiqué par six features et quatre globs larges signalés par `check-touches-breadth` ; comptage des tokens estimé, 1 354 caractères mesurés.
- Commit, tag et publication non exécutés à ce stade.
## 2026-09-08 — PROJECT_STATE v1.3.1

- `PROJECT_STATE.md` référence la dernière version et la performance du runtime.
- La classification des commandes `aic`, leurs alias et le manifeste de surface
  publique ne changent pas.

## 2026-09-08 — HANDOFF de publication v1.3.2

- `PROJECT_STATE.md` annonce le correctif des contrôles documentaires sur longues fiches, en complément du matcher accéléré livré en v1.3.1.
- Le contrat public reste inchangé ; le PATCH corrige des faux diagnostics sous `pipefail` et fiabilise un test de fallback dépendant de l'environnement.
- La checklist de `RELEASE.md` est exécutée sur le candidat avant toute publication du tag v1.3.2.

## 2026-09-08 — PROJECT_STATE v1.3.3

- `PROJECT_STATE.md` annonce le correctif de robustesse de `docs-search.sh` : racines normalisées, bornes en points de code, aide complète.
- La surface publique `aic`, ses alias et le manifeste ne changent pas ; le script corrigé est un point d'entrée interne déjà livré en v1.3.0.
- Tag et publication non exécutés à ce stade.

## 2026-09-11 18:04 — auto
- Fichiers modifiés :
  - PROJECT_STATE.md

## 2026-09-12 — ajout additif : usage-claude / usage-codex (interne)

- Item C6 du registre `.docs/pilots/2026-09-12-cout-execution-agents.md`, suivi principal dans `product/agent-efficacy-benchmark`. Deux routes ajoutées au dispatch et à l'aide de `aic.sh`, niveau **interne** : `usage-claude` (`usage-report.sh`) et `usage-codex` (`codex-usage.sh`), classées avec `search` — dépendent d'un format de transcript externe non contractuel.
- `tests/unit/test-surface-manifest.sh` mis à jour : expectation « routes interne » étendue de `reminder,search,` à `reminder,search,usage-claude,usage-codex,`. Ajout rétro-compatible au sens de la politique du manifeste (ni retrait, ni resserrement) : pas de bump MAJOR ni de section MIGRATION.md requis.
- Miroir `template/.ai/scripts/aic.sh.jinja` identique (dispatch + aide).
- `tests/unit/test-surface-manifest.sh` PASS (routes stable/deprecated/interne, aucune route du dispatch absente de l'aide).

## 2026-09-12 08:50 — auto
- Fichiers modifiés :
  - .ai/scripts/aic.sh
  - template/.ai/scripts/aic.sh.jinja
  - tests/unit/test-surface-manifest.sh

## 2026-09-12 — release v1.5.0
- `PROJECT_STATE.md` et `CHANGELOG.md` basculés vers v1.5.0 ; voir la ligne Historique de la fiche.

## 2026-09-15 11:49 — auto
- Fichiers modifiés :
  - README_AI_CONTEXT.md

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `tests/unit/test-surface-manifest.sh`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.

## 2026-09-22 — core/features-out-of-vcs (v1.7.0)

`PROJECT_STATE.md` passe à v1.7.0 et `MIGRATION.md` gagne une section « v1.6 → v1.7 » : aucune migration, la clé `features.vcs_tracked` est opt-in et vaut `true` par défaut.

## 2026-10-04 — correctifs du dogfood d'aic-dev (`workflow/aic-dev-skill`)

`aic.sh dev` affiche deux lignes de plus (`debate.timeout_seconds`, `debate.grid_version`) et rappelle que la sonde ne mesure pas un vrai tour. Aucune route ajoutée ou modifiée ; manifeste de surface inchangé.

## 2026-10-04 — révision aic-dev : préconditions et non-régression (feature voisine)
- `workflow/aic-dev-skill` : `aic.sh` (et miroir template) : la route `dev` affiche une ligne « non-régression » (`check-baseline-regression.sh --plan`, n'exécute rien) et la grille par défaut 3 ; surface des routes inchangée.
- `workflow/aic-dev-skill` : la route `dev` vérifie aussi la présence de la grille choisie dans le cockpit (`grids/v<N>.md`).

## 2026-10-05 — couverture incidente (`quality/gate-rapide`)

`CONTRIBUTING.md` : la commande de la suite unitaire (`bash tests/run-unit-tests.sh`) est ajoutée à côté du smoke, qui ne la rejoue plus ; `test-surface-manifest.sh` est dit lancé par la suite complète. Aucun changement de surface publique.

## 2026-10-05 — aic-dev : ronde de correction dans la même discussion (feature voisine)
- `workflow/aic-dev-skill` : `aic.sh dev` affiche `debate.max_iterations` (valeur et origine, ou ATTENTION si illisible, qui fait proposer la session). Aucune route ajoutée ni retirée, surface inchangée.

## 2026-10-05 — MIGRATION.md : clé freshness.shared_exact_policy

- Section ajoutée pour la nouvelle clé de fraîcheur (`primary` par défaut, `all` pour garder l'ancienne garantie). Surface publique inchangée : aucune commande ni script exposé ajouté.

## 2026-10-06 — HANDOFF aic-dev : orientation indépendante du cockpit

- Fiche rouverte avant cette entrée (`status: active`, phase `review`). HANDOFF autorisé depuis `workflow/aic-dev-skill` par le go utilisateur sur le constat P2 d'orientation.
- La route stable `aic.sh dev` conserve le diagnostic du cockpit, mais un contrat incompatible, une grille absente ou un plafond illisible ne bloque plus la proposition autonome. Ces contrôles deviennent contraignants seulement si le run retient effectivement le débat `risky`.
- Aucun nom, classement, argument ni code de retour de route n'est modifié. La sortie ajoute la règle de différé ; `test-debate-config.sh` couvre cockpit absent, inaccessible, incompatible, grille absente et plafond illisible.
- Validation ciblée : `test-debate-config.sh` vert dans la suite de cinq tests `p2/green-targeted-final`. Contrôles complets et revue indépendante laissés à l'intégrateur.

## 2026-10-06 — validation intégrateur des corrections secondaires

- Empreinte relue : `sha256:f362346e0d0a08642c12072dbfaddc2e818ce6ebc111d577f886ebb4b513b53f`. Verdict Codex indépendant : go, aucun constat bloquant restant. Rapport de session : `workflow/aic-dev-skill/review/2026-10-06-f362346e.md`.
- Suite complète sur runtime final : 87/87, 100 s rapportées ; smoke PASS ; baseline `ok reason=suite-verte` ; 16 contrôles structurels verts, fraîcheur staged et fiches strictes revérifiées. Ajustements finaux des tests de citation et permissions rejoués avec succès, sans changement du runtime.
- Avertissement documentaire informatif : index Markdown core/global/workflow périmés. La preuve `source: session` reste insuffisante pour la gate mécanique risquée, conformément à l'exception explicite de la mission (auto-relecture, aucun vrai débat ou CLI IA, PR brouillon).
- Les corrections de cohérence sont achevées ; revue Claude et contrôles GitHub restent à confirmer avant fusion. Aucun merge ni déploiement consommateur.


## 2026-10-07 — remplacement de la condition Claude autorisé

- L'utilisateur a signalé l'épuisement de son quota Claude puis validé la proposition précise : revue formelle Codex dans un contexte neuf, avec GPT-6 Astra au niveau high, et mise à jour de la PR #17. Cet accord remplace la condition « Revue adverse à faire par Claude avant merge » de la mission initiale ; aucun débat ni appel Claude n'est requis pour cette reprise.
- Scope primaire : workflow/aic-dev-skill. Les HANDOFF déjà autorisés vers core/aic-review-adverse-ai et core/aic-surface-canonical sont maintenus pour synchroniser uniquement le suivi de livraison. Aucun comportement ni contrat runtime n'est modifié par cette entrée.
- La revue doit couvrir toute la PR depuis origin/main et produire une preuve adverse-review portant « revue non croisée ». Les preuves de session du 2026-10-06 sont conservées comme historique et ne sont pas rebaptisées.
- Les contrôles GitHub restent à confirmer avant fusion. La PR reste en brouillon ; aucune fusion, publication de version ou mise à jour des dépôts consommateurs n'est autorisée par cet accord.

## 2026-10-18 — release v1.15.0

- Reprise d'excellence du 17-18 octobre (registre `.docs/pilots/2026-10-17-reprise-excellence.md`). CHANGELOG
  `[1.15.0]`, MIGRATION `v1.14.0 → v1.15.0` (aucune action requise), PROJECT_STATE passe à v1.15.0. Checklist :
  `aic-release.sh` → étapes automatisables PASS (95 tests unitaires sur 95, smoke-test PASS, 8 rendus Copier,
  `check-release-coherence` OK).
- Scope primaire de la release : `core/aic-surface-canonical` (surface publique : CHANGELOG, MIGRATION, PROJECT_STATE).
  HANDOFF, sur le go du mainteneur du 2026-10-18 pour préparer v1.15.0 (tag et publication soumis à son accord) :
  `workflow/aic-dev-skill` (trace de copropriété de `CHANGELOG.md` et `MIGRATION.md`, aucun comportement modifié) ;
  `workflow/aic-release` (périmètre corrigé à 8 profils Copier, aucun code modifié) ; journal racine
  `.docs/features/.worklog.md` (entrée de release, comme pour v1.14.0).
- Revues Codex de la préparation : six passes ; corrections de la sixième (migration conditionnelle dès le titre, commandes internes de PROJECT_STATE, correctif de dérive au journal des changements) puis septième passe, accordée comme pour C0.
- Septième revue (go avec réserves, `2026-10-18-a092d6bd`) : boucle arrêtée. Réserves connues : l'état du parc de `aic-release.sh` §8 tourne avant le tag et compare donc à la version précédente (à relancer après le tag ; suite : le déplacer après la publication) ; écart arbitré déjà consigné dans `workflow/aic-release` (pas de fiche de capacité pour deux fonctions privées).

## 2026-10-28 — release v1.16.0 (surface traversée)

- `MIGRATION.md` et `PROJECT_STATE.md` : section et état v1.16.0 ; la surface `aic` ne change pas (le hook n'est pas une commande `aic`). Référence : [workflow/agent-model-guard](../workflow/agent-model-guard.md) ; cette fiche n'évolue pas.

## 2026-11-07 — release v1.17.0 (surface traversée)

- `MIGRATION.md` et `PROJECT_STATE.md` : section et état v1.17.0 ; la surface `aic` ne change pas (ni commande ni skill ajouté). Références : [core/aic-shell-detached-index-refresh](aic-shell-detached-index-refresh.md), [core/aic-review-adverse-ai](aic-review-adverse-ai.md), [workflow/subagent-contract](../workflow/subagent-contract.md) ; cette fiche n'évolue pas.

## 2026-11-07 00:15 — auto
- Fichiers modifiés :
  - MIGRATION.md
  - PROJECT_STATE.md

## 2026-11-07 — release v1.17.0, résumé précisé

- `PROJECT_STATE.md` : « hooks » remplacé par « hooks d'injection » dans la ligne de version et le titre de l'état actuel, réserve P1 de la revue de vérification Codex (`workflow/aic-dev-skill/review/2026-11-07-98b167bd.md`) ; cette fiche n'évolue pas.

## 2026-11-17 — état projet v1.18.0

- PROJECT_STATE.md passe à v1.18.0 (reviewer Claude allégé, garde-fou de taille de session) ; trois clés `context.*` ajoutées au manifeste de surface, ajout compatible (MINOR).

## 2026-11-22 — rappel dédupliqué par défaut (surface traversée)

- `MIGRATION.md` : section de la version suivante (rappel court après `copier update`, repli `context.reminder_session_dedup: false`) ; aucune clé de surface ajoutée ni retirée, seul le défaut d'une clé existante change. Référence : [workflow/pre-turn-reminder](../workflow/pre-turn-reminder.md) ; cette fiche n'évolue pas.

## 2026-11-23 — déclencheur du contrat de restitution dans aic-diagnose (surface traversée)

- `aic-diagnose/workflow.md` (copies `.claude` et `.agents` et leurs gabarits) : la consigne de chargement du contrat de restitution reprend le nouveau déclencheur du condensé. Aucune surface ajoutée ni retirée ; parité des skills verte. Référence : [workflow/agent-behavior](../workflow/agent-behavior.md) (décision du 2026-11-23) ; cette fiche n'évolue pas.

## 2026-11-23 — `aic.sh dev` affiche l'option de chantier autonome (surface traversée)

- `.ai/scripts/aic.sh` et son gabarit : nouvelle ligne d'état `AI_CONTEXT_DEV_UNATTENDED` dans la sortie de la route `dev` (fonction `_dev_unattended_label`). Aucune route ajoutée ni retirée, aide inchangée. Référence : [workflow/aic-dev-chantier-autonome](../workflow/aic-dev-chantier-autonome.md) (lot 2) ; cette fiche n'évolue pas.

## 2026-11-24 — `aic.sh dev launch` : lancement d'un chantier autonome (surface traversée)

- `.ai/scripts/aic.sh` et son gabarit : sous-commande `dev launch` de la route `dev` (fonctions `_dev_launch_usage`, `run_dev_launch`) et deux lignes d'aide sous `dev`. Aucune route ajoutée ni retirée (`test-surface-manifest.sh` inchangé) ; `aic.sh dev` sans argument ne change pas. `README_AI_CONTEXT.md` et son gabarit citent la sous-commande. Référence : [workflow/aic-dev-chantier-autonome](../workflow/aic-dev-chantier-autonome.md) (lot 3) ; cette fiche n'évolue pas.

## 2026-11-24 — `aic-ship` lance la dérive et l'hygiène du texte (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Étape 2 d'`aic-ship` (`.agents` et `.claude`, gabarits compris, copies identiques) : `check-dogfood-drift.sh` et `check-text-hygiene.sh`, gardés par l'existence du script (dépôt source seulement) ; échec, y compris « copier introuvable », ⇒ NO-GO. Constat de la relecture Codex : sans cela, la dérive retirée de « Modification vérifiée » n'était pas garantie sur la voie `aic-ship`. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — `aic-ship` aligné sur la validation complète (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Étape 2 d'`aic-ship` (quatre copies identiques) : ajout de `check-skills-parity.sh`, `check-agent-config.sh` et `check-feature-docs.sh --strict <scope/id>` (fiche principale du delta), constat de la deuxième relecture Codex : ces protections, retirées de « Modification vérifiée », n'étaient pas garanties sur la voie `aic-ship`. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — `aic-ship` applique les Phases 1 à 3 de la gate (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Troisième relecture Codex : une liste partielle de contrôles dans `aic-ship` laissait passer des cas que la validation complète refuse (fiche `done` incomplète, orphelin en mode strict, blocages déclarés). L'étape 2 applique maintenant les Phases 1 à 3 de `.ai/workflows/quality-gate.md` avec `<scope/id>`, comme `feature-done` ; la liste ajoutée plus tôt le même jour est retirée (doublon). Les entrées précédentes du jour qui parlaient d'« alignement » sont dépassées par celle-ci.

## 2026-11-24 — sous-commandes de planification d'`aic.sh dev` (surface traversée)

- `.ai/scripts/aic.sh` et son gabarit : `aic.sh dev plan|check-plan|elements|check-lot|scopes` renvoient vers le nouveau script `dev-batch.sh` ; trois lignes d'aide sous `dev` ; ligne d'état de l'option mise à jour. Aucune route ajoutée ni retirée (`test-surface-manifest.sh` inchangé). `README_AI_CONTEXT.md` et son gabarit citent `dev plan`. Référence : [workflow/aic-dev-chantier-autonome](../workflow/aic-dev-chantier-autonome.md) (lot 4) ; cette fiche n'évolue pas.

## 2026-11-24 — `aic.sh dev round` (surface traversée)

- `.ai/scripts/aic.sh` et son gabarit : `dev round` renvoie vers `dev-batch.sh` (boucle de correction d'un chantier autonome) ; deux lignes d'aide sous `dev` ; `_dev_unattended_label` déplacée dans `_lib.sh`, libellé « allumée » complété (arrêts levés). Aucune route ajoutée ni retirée. Référence : [workflow/aic-dev-chantier-autonome](../workflow/aic-dev-chantier-autonome.md) (lot 5) ; cette fiche n'évolue pas.

## 2026-11-24 — `aic.sh dev base|complement|relaunch` (surface traversée)

- `.ai/scripts/aic.sh` et son gabarit : `dev base`, `dev complement` et `dev relaunch` renvoient vers
  `dev-batch.sh` (aides en lecture seule d'un chantier autonome) ; deux lignes d'aide sous `dev`. Aucune route
  ajoutée ni retirée. `README_AI_CONTEXT.md` et son gabarit citent ces commandes et `dev-chantier.md`. Référence :
  [workflow/aic-dev-chantier-autonome](../workflow/aic-dev-chantier-autonome.md) (lot 6) ; cette fiche n'évolue pas.

- 2026-11-24 — surface traversée : release v1.19.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-11-24 — `aic.sh dev report|finish` (surface traversée)

- `.ai/scripts/aic.sh` et son gabarit : `dev report` et `dev finish` renvoient vers `dev-batch.sh` (compte rendu
  d'un chantier autonome) ; deux lignes d'aide sous `dev`. Aucune route ajoutée ni retirée. `README_AI_CONTEXT.md`
  et son gabarit citent `dev finish`. Référence :
  [workflow/aic-dev-chantier-autonome](../workflow/aic-dev-chantier-autonome.md) (lot 7) ; cette fiche n'évolue pas.

- 2026-11-25 — surface traversée : release v1.20.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-26 — surface traversée : release v1.21.0 (CHANGELOG, MIGRATION, PROJECT_STATE) et pointeur vers `.ai/workflows/business-knowledge.md` dans `README_AI_CONTEXT.md` et son gabarit (`knowledge impacts`, `check-links`) ; aucun changement de comportement de cette fiche.

## 2026-11-27 — release v1.21.0 (chantier liens v1.21, lot final)

- `PROJECT_STATE.md` : « État actuel (v1.21.0) » et puce « Règles métier citées, jamais recopiées » ; `CHANGELOG.md` [1.21.0] et `MIGRATION.md` v1.20.0 → v1.21.0 complétés (reprise opportuniste, consignes locales à vérifier, dépôts voisins facultatifs).
- Skill `aic-status` (4 copies) : la commande des propositions en cours rend visible l'échec du constructeur d'index et ignore les listes vides (réserves de la relecture du lot 3).

## 2026-11-27 — traversée par workflow/knowledge-business-rule-links

- Copies runtime et template d'`aic-status` : les quatre copies d'`aic-status` excluent des propositions en cours les fiches `done`, `deprecated` et `archived` (avant : `done` seul), comme `knowledge.sh` ; deux cas ajoutés à `test-business-knowledge-pointers.sh`. Parité des quatre copies vérifiée (`check-skills-parity`, `check-dogfood-drift`).

## 2026-11-27 — `aic.sh dev round` (surface traversée)

- `.ai/scripts/aic.sh` et son gabarit : la ligne d'aide de `dev round` donne la nouvelle forme
  (`--review=<type>,<empreinte>,<b>,<M>,<m>`, livraison par gravité). Aucune route ajoutée ni retirée. Référence :
  [workflow/aic-dev-chantier-autonome](../workflow/aic-dev-chantier-autonome.md) (lot 9) ; cette fiche n'évolue pas.

- 2026-11-27 — surface traversée : release v1.22.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-11-27 — temporaires d'`aic.sh` (`fix:`)

- `_aic_mktemp_file` et `build_feature_index_tmp` rangent le chemin dans une variable du shell principal : le nettoyage de sortie voit enfin les temporaires. Les trois gabarits à suffixe finissent par leurs X, pour mktemp BSD. Le miroir du template est identique. Test `tests/unit/test-aic-tmp.sh` ajouté. Détail et décision de réutilisation : dans la fiche (Décisions, Historique).

## 2026-11-27 12:50 — auto
- Fichiers modifiés :
  - tests/unit/test-surface-manifest.sh

- 2026-11-29 — surface traversée : release v1.23.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-11-29 — Aide de aic.sh : sous-commande knowledge fingerprint
- Fichiers modifiés : `.ai/scripts/aic.sh` et son miroir, ligne d'aide `knowledge <…>` seulement : ajout de `fingerprint` (lot 3 de `workflow/knowledge-reference-extraction`, empreinte d'une référence pour son rapport de vérification).

- 2026-11-29 — surface traversée : release v1.24.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-11-30 — surface traversée par `core/feature-reference-lifecycle-accuracy` : `aic.sh` et son miroir comptent et listent le statut `planned` comme ouvert (`status`, liste des fiches de `frame` et `diagnose`) et routent `migrate reference-accuracy` ; ligne d'aide ajoutée.

- 2026-11-30 — surface traversée : release v1.25.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-01 — surface traversée : release v1.27.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-02 — surface traversée : release v1.27.1 (PROJECT_STATE ; aucun changement de la surface publique).
## 2026-11-25 — presets techniques par scope (surface traversée)

- `tests/unit/test-surface-manifest.sh` : questions `back_tech` et `front_tech` ajoutées au manifeste, `tech_profile` dépréciée (valeurs gelées, `when` ajouté), 33 règles `_exclude`. Bump MINOR à confirmer par le mainteneur.
- `CONTRIBUTING.md` : section « Ajouter un preset technique ». `MIGRATION.md` : section de mise à jour. Surface CLI inchangée. Référence : [core/tech-stack-presets](../core/tech-stack-presets.md) ; cette fiche n'évolue pas.

## 2026-11-26 — preset Python (surface traversée)

- `tests/unit/test-surface-manifest.sh` : valeur `python` de `back_tech` au manifeste, 34 règles `_exclude`. Ajout compatible, bump MINOR. Surface CLI inchangée. Référence : [core/tech-python-preset](../core/tech-python-preset.md) ; cette fiche n'évolue pas.

## 2026-11-26 — preset Flutter (surface traversée)

- `tests/unit/test-surface-manifest.sh` : valeur `flutter` de `front_tech` au manifeste, 35 règles `_exclude`. Ajout compatible, bump MINOR. Surface CLI inchangée. Référence : [core/tech-flutter-preset](../core/tech-flutter-preset.md) ; cette fiche n'évolue pas.

## 2026-11-26 — code de départ (surface traversée)

- `tests/unit/test-surface-manifest.sh` : question `starter_code` et deux variables calculées au manifeste, `_skip_if_exists` étendu au code de départ, 45 règles `_exclude`, marqueur `starter_code_generated` gelé. Ajout compatible, bump MINOR. Surface CLI inchangée. Référence : [core/starter-engine](../core/starter-engine.md) ; cette fiche n'évolue pas.

## 2026-11-27 — Manifeste de surface : docs/security-baseline.md (lot 05, core/starter-go-api)

- `tests/unit/test-surface-manifest.sh` : `/docs/security-baseline.md` ajouté aux chemins `_skip_if_exists` du code de départ et une règle `_exclude` de plus (47), pour le référentiel de sécurité généré une fois (SEC-8). Bump MINOR (ajout compatible), justifié dans la fiche `core/starter-go-api`.

- 2026-12-02 — surface traversée : release v1.28.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-07 — surface traversée : release v1.29.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-08 — surface traversée : release v1.30.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-09 — surface traversée : release v1.31.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-10 — surface traversée : release v1.31.1 (CHANGELOG, PROJECT_STATE ; aucun changement de comportement de cette fiche).

- 2026-12-16 — surface traversée : release v1.31.2 (CHANGELOG, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/aic.sh`, `template/.ai/scripts/aic.sh.jinja`, `tests/unit/test-surface-manifest.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

- 2026-12-18 — surface traversée : release v1.32.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-12-19 — règles contradictoires

- Sujet 3 (`docs/audit/2026-12-19-inventaire-regles.md`) : `CONTRIBUTING.md` reprend la règle de `.ai/quality/QUALITY_GATE.md` sur la trace d'un `fix:` ou d'un `refactor:`. Surface inchangée.

- 2026-12-20 — surface traversée : release v1.33.0 (MIGRATION, PROJECT_STATE) ; aucun changement de comportement de cette fiche.

## 2026-12-20 — HANDOFF → quality (commande unique des contrôles de livraison)

### What delivered
- `aic.sh ship` lance les douze contrôles structurels de la Phase 1 de `quality-gate.md`, dans le même ordre et avec les mêmes options, sans s'arrêter au premier échec, et imprime leur tableau. Liste unique : fonction `structural_checks` de `.ai/scripts/aic.sh` (miroir : `--strict` rendu selon `adoption_mode`). Code de retour inchangé : toujours 0.
- Besoin : entrée C50 de `docs/audit/2026-12-19-inventaire-regles.md`.

### What next needs
- Remplacer, dans `.ai/workflows/quality-gate.md` (Phase 1 et lignes correspondantes du tableau de la Phase 4) et son miroir, la liste des commandes par `bash .ai/scripts/aic.sh ship`, en gardant la nature de chaque contrôle.
- Déplacer vers la commande les assertions de tests qui lisaient la liste dans la procédure.

### Blockers
- aucun ; lot à deux domaines validé par le mainteneur le 2026-12-20.

### Status
DONE — procédure, miroir et tests alignés le 2026-12-20 (`quality/allegement-regles-fin-de-tache.worklog.md`).

## 2026-12-20 — HANDOFF → quality (code de retour de `aic.sh ship`)

### What delivered
- `aic.sh ship` rend 1 quand un contrôle structurel bloquant échoue, 0 sinon (décision du mainteneur « Bloquer si c'est sûr »).

### What next needs
- `quality-gate.md` et son miroir : le code de retour décide, la consigne « lire le tableau » disparaît. Fiche `quality/review-evidence-gate` : l'invariant « rend toujours 0 » est remplacé.

### Blockers
- aucun ; suite du lot à deux domaines validé par le mainteneur le 2026-12-20.

### Status
DONE — procédure, miroir, fiche et tests alignés le 2026-12-20.

- 2026-12-20 — relecture croisée Codex (`1ca61e5b`), go avec réserves : un constat majeur fondé, consigne de migration absente ; section ajoutée à `MIGRATION.md`. Le niveau de version reste à choisir à la publication. `tests/smoke-test.sh` vert (un rendu neuf rend 0).

## 2026-12-20 — HANDOFF → quality, workflow (contrôles des règles, lot 1)

### What delivered
- `aic.sh ship` : la ligne « product links » du rapport (qui affichait OK malgré des écarts) devient un contrôle informatif de la liste (`check-product-links.sh`), les écarts passent en ⚠️. Fiche nommée (`aic.sh ship <scope/id>`) : un blocage ouvert refuse (code 1) ; phase hors test/review/done, journal sans entrée sur 14 jours ou fiche introuvable se signalent.
- Contrôles voisins : `check-features.sh` signale 4 ids génériques, une fiche feature sans journal et un journal sans fiche (relecture Codex : un refus d'id casserait des fiches existantes) ; `check-agent-config.sh` refuse un hook `Stop` citant `check-feature-freshness.sh`, même dans une commande composée.
- Besoin : entrées C27, C28, C39, C51, C59, C62 de `docs/audit/2026-12-19-inventaire-regles.md`.

### What next needs
- `quality-gate.md` (Phase 1, Phase 3) et `codex-hooks-parity.md` raccourcis ; traces chez les propriétaires (`quality/agent-config-validation`, `core/feature-mesh`, `workflow/codex-hooks-parity`, `workflow/feature-id-naming-guard`).

### Blockers
- aucun. Le blocage « contrôles GitHub à confirmer avant fusion », ouvert depuis le 2026-10-07, est levé le 2026-12-20 sur décision du mainteneur : le contrôle de la fiche nommée le refusait, la règle écrite n'avait jamais été appliquée. L'intégration continue ne tourne pas ; cette limite reste notée dans la demande de fusion.

### Status
DONE — scripts, miroirs, procédures et tests alignés le 2026-12-20.

## 2026-12-20 — HANDOFF → workflow (contrôles des règles, lot 2)

### What delivered
- `aic.sh ship` sans nom de fiche signale, sans refuser, les blocages ouverts des fiches dont la fiche ou le journal est indexé. La fraîcheur impose déjà une trace chez chaque propriétaire : pas de nouvelle résolution de chemins. Mesure sur les 60 derniers commits : 50 sans signalement, 10 avec un à trois.
- `check-features.sh` signale les champs `progress.step` et `progress.resume_hint` de plus de 200 caractères (29 champs dans le dépôt, donc jamais un refus).
- Besoin : entrées C36, C63, P36 et P68 de `docs/audit/2026-12-19-inventaire-regles.md`.

### What next needs
- Hooks Git (`workflow/git-hooks`) : refus d'une clé secrète de forme connue au commit ; nouveau `pre-push` qui refuse une réécriture ou une suppression de la branche par défaut. Exemples d'ids corrigés (`workflow/feature-id-naming-guard`).

### Blockers
- aucun. Limites : un hook reste contournable par `--no-verify` et muet si `core.hooksPath` ne le désigne pas ; les règles écrites P36 et C36 restent donc entières.

### Status
DONE — scripts, hooks, miroirs, textes et tests alignés le 2026-12-20.

- 2026-12-20 (contrôles des règles, lot 2, réserve de la relecture) : une clé secrète qui contient `0000`, `1234` ou `abcd` est refusée ; seuls `xxxx`, `EXAMPLE` et `FAKE` marquent un exemple, comme la documentation le disait déjà. Sept fournisseurs et quatre suites banales sont testés.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière au commit) : `MIGRATION.md` annonce la barrière, qui signale sans refuser ; comportement de cette fiche inchangé.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière à l'envoi) : `aic.sh ship` affiche le verdict de la barrière, pour le contenu indexé ou pour ce que l'envoi publierait ; son code de sortie n'en dépend pas.

## 2026-12-20 — traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC

- `aic.sh ship` passe `--staged` à la barrière sous TFVC ; code de sortie inchangé. README, CHANGELOG et MIGRATION décrivent la barrière avant `tf checkin`.
- `tests/unit/test-surface-manifest.sh` : 48 règles `_exclude` et prédicat de `.ai/.tfignore` vérifié.

## 2026-12-21 — traversée par `quality/review-evidence-gate`, correction du guide de migration TFVC

- MIGRATION, entrée « Projet TFVC » : une panne de l'analyse de la commande avec un réglage lisible n'est plus rangée parmi les réglages illisibles ; rien d'autre ne change.

## 2026-12-20 — traversée par `core/feature-index-cache`, boucles qui écrivent

- 2026-12-20 (traversée par `core/feature-index-cache`, boucles qui écrivent) : `aic.sh` et son miroir. Le tableau de `aic.sh ship` (`run_structural_checks`) et la liste ADD/CHANGE de `template-diff` lisent toute leur entrée avant d'écrire : avec Bash 3.2, une ligne pouvait manquer (« Interrupted system call ») alors que le compte des contrôles bloquants ou le drapeau `found` restait juste. Sorties et codes identiques avant et après (contrôles simulés : réussite, constat, échec informatif et bloquant, script absent, options) ; comportement de cette fiche inchangé.

## 2026-12-22 — traversée par `quality/review-evidence-gate`, lot 2 du registre des relectures

- MIGRATION et CHANGELOG : une entrée « relecture non attestée » (attestation par le registre du poste, jamais un refus) ; rien d'autre ne change.

- 2026-12-22 — surface traversée : préparation de la version 2.0.0 (CHANGELOG, MIGRATION, PROJECT_STATE, README ; aide de `aic.sh` : retraits reportés à une version majeure ultérieure) ; aucun changement de comportement de cette fiche.
- 2026-12-22 — préparation de la version 2.0.0 : le retrait annoncé « en v2 » dans cette fiche est reporté à une version majeure ultérieure ; aucun changement de comportement.
- 2026-12-25 — surface traversée : préparation de la version 2.1.0 (PROJECT_STATE) ; aucun changement de comportement de cette fiche.
- 2026-12-25 — surface traversée : préparation de la version 2.1.1 (CHANGELOG, PROJECT_STATE) ; aucun changement de comportement de cette fiche.
