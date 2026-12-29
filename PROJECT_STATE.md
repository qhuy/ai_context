# PROJECT_STATE — ai_context

**But** : template `copier` qui industrialise le setup AI context (multi-agent : Claude / Codex / Cursor / Copilot) d'un nouveau projet.
**Remote** : [github.com/qhuy/ai_context](https://github.com/qhuy/ai_context) (public)
**Local** : chemin de développement local, non versionné.
**Dernière version publiée** : v3.2.0 — contrôles de livraison bien plus courts sur un grand projet, gestes de contournement notés (voir [CHANGELOG.md](CHANGELOG.md))

> Ce fichier est un **point d'entrée rapide** — pas l'historique détaillé (→ [CHANGELOG.md](CHANGELOG.md)), pas l'architecture du code (→ le code et [README.md](README.md)), pas la migration (→ [MIGRATION.md](MIGRATION.md)). Pour les audits historiques clos, [docs/archive/](docs/archive/).

## Notes mainteneur

- 2026-05-07 : ce repo a servi de cible distincte pour un run supervisé depuis `ai_debate`, avec chargement prouvé de ses règles locales.
- 2026-06-29 : audit stratégique (multi-agents) + remédiation. Backlog tracé dans [`.docs/frames/2026-06-28-audit-strategique-remediation.md`](.docs/frames/2026-06-28-audit-strategique-remediation.md).
- 2026-07-24 : pilotage autopilot (`.docs/pilots/2026-07-23-analyse-fonctionnelle-generale.md`) — release v0.14.0, dégraissage de ce fichier (P5 : suppression de la section Architecture redondante avec le code, collapse des rappels de version au profit d'un pointeur CHANGELOG).
- 2026-09-12 : pilotage coût d'exécution des agents (`.docs/pilots/2026-09-12-cout-execution-agents.md`) — sept items framework (C1-C7) livrés en v1.5.0, restent en review dans l'attente de preuve live sur sessions réelles. Cinq items hors ai_context (B1-B5) vivent côté consommateurs : B1/B3/B4 transmis à `bob-cadrage` (absorbés dans le skill `bobv3-migrate-feature`) ; B2 reste à transmettre à `ticketing.apps` ; B5 attend C4 (non livré).

## Comment reprendre le dev

1. Ouvrir Claude Code dans le dossier local du dépôt `ai_context`.
2. Lire [CHANGELOG.md](CHANGELOG.md) — les dernières breaking/nouveautés.
3. Lancer le smoke-test : `bash tests/smoke-test.sh` (28 étapes, attendu `✅ PASS`).
4. Consommer le template : `copier copy gh:qhuy/ai_context ./mon-projet`. Mettre à jour : `cd mon-projet && copier update --conflict=rej` (cible le dernier tag par défaut ; `--vcs-ref=HEAD` pour suivre `main`, voir `docs/upgrading.md`).
5. Dogfooder le repo source après évolution du template (pas de `.copier-answers.yml`, jamais de `copier update` sur lui-même) :
   - preview : `bash .ai/scripts/dogfood-update.sh`
   - apply : `bash .ai/scripts/dogfood-update.sh --apply`
   - drift : `bash .ai/scripts/check-dogfood-drift.sh`

## État actuel (v3.2.0)

**Le contrat public est gelé.** Ce qui est gelé, et la règle SemVer associée :
`CONTRIBUTING.md` § « Moratoire de surface (v1.0+) ». Le contrat est **gaté en
CI** par `tests/unit/test-surface-manifest.sh` : tout écart fait échouer la CI et
impose une décision de bump explicite.

- **Contrôles découpés en parts** — fiches, documentation, pages d'index et liens sont contrôlés en parallèle ; `AI_CONTEXT_JOBS`
  règle le nombre de parts (`core/hooks-sans-sous-processus`).
- **Gestes de contournement notés** — un commit sans hooks, un envoi forcé ou un changement des réglages de supervision laisse une
  ligne au journal de la barrière, sans refus (`quality/review-evidence-gate`).
- **Essai réel signalé en fin de tour** — avec `quality.try_cmd`, un changement que personne n'a essayé est signalé une fois, sans
  bloquer (`workflow/stop-turn-doc-gate`).
- **Un noyau et six modules** — un projet neuf reçoit les fiches, leur recherche, ses règles propres et les contrôles ; le
  reste est à cocher. Un projet existant garde tout. `.ai/index.md` tient en une page (`core/noyau-et-modules`).
- **Fiches trouvées par la demande** — le rappel de tour cite jusqu'à trois fiches proches du message, et l'extrait donné à
  chaque modification commence par l'état, le résumé, les invariants et les décisions
  (`core/feature-intent-retrieval`, `core/session-injection-dedup`).
- **Contrôles de Claude qui bloquent** — commit non conforme refusé (code 2) ; tests rapides facultatifs en fin de tour
  avec `quality.fast_test_cmd` (`workflow/git-hooks`, `workflow/stop-turn-doc-gate`).
- **Barrière de livraison qui signale** — au commit, à l'envoi, dans `aic.sh ship` et avant un `tf checkin` lancé par
  Claude : relecture absente, fiche liée bloquée, suite non verte. Mode `signale` par défaut ; un journal hors versionnage
  et un registre des relectures propre au poste (`quality/review-evidence-gate`).
- **Refus nouveaux** — `aic.sh ship` rend 1 sur un contrôle bloquant ; clé secrète refusée au commit ; envoi forcé sur la
  branche par défaut refusé ; configuration illisible qui arrête au lieu d'être ignorée. Voir
  [MIGRATION.md](MIGRATION.md) (`core/aic-surface-canonical`, `workflow/git-hooks`).
- **Contre-avis sur une décision** — `adverse-review.sh --decision`, avis d'un autre modèle, jamais bloquant
  (`core/aic-review-adverse-ai`).
- **Règles métier déclarées par chaque fiche de fonction** — une fiche `feature` créée ou close répond par
  `knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôlé à la fin de tour, au commit et à la clôture
  (`workflow/rangement-regles-metier-et-decisions`).
- **Fiches de référence des règles métier** — une référence par règle, rangée dans le dépôt dont le code porte la
  règle et retrouvée par `features-search.sh` ; toute recherche montre aussi celles des dépôts déclarés sur le poste ; le hub de connaissances ne reçoit plus de règle métier ;
  l'index des fiches porte une empreinte de leur contenu (`mesh_digest`) et se reconstruit s'il a été remplacé
  (`core/rule-reference-search`, `workflow/knowledge-business-rule-links`, `core/feature-index-cache`).
- **Revue proportionnée au niveau** — chaque revue prend le modèle prévu pour son niveau (`debate.review_<niveau>`), trace sa durée, et une fiche `doc.level: full` rend la revue de ses fichiers `risky` (`core/aic-review-adverse-ai`, `quality/review-depth-by-risk`).
- **Règle prévue puis vérifiée** — une référence peut être `planned` (validée, pas encore codée) et porte son
  exactitude (`accuracy`) ; `check-links --reviews` bloque la clôture d'un livrable qui applique une règle encore
  prévue (`core/feature-reference-lifecycle-accuracy`, `workflow/knowledge-rule-planned-then-verified`).
- **Référence non relue et rapports scellés** — une référence peut être publiée « non relue » après vérification par
  un modèle d'un autre fournisseur ; signature et relecture croisée citent un rapport scellé (révision, production,
  empreinte `knowledge fingerprint`), contrôlé par `check-links --reviews`, bloquant par défaut
  (`workflow/knowledge-reference-extraction`).
- **Copies des règles métier reprises famille par famille** — `knowledge copies` inventorie et contrôle les
  copies d'une référence, `check-links --copies` signale celles restées sans lien ; le guide décrit la création de
  la référence d'un projet, vérifiée contre le code puis signée par le métier
  (`workflow/knowledge-rule-copy-campaign`, `workflow/knowledge-reference-extraction`).
- **Chantier autonome livré par gravité** — option éteinte par défaut ; un lot est livré quand aucun constat
  bloquant ni majeur ne reste dans les revues exigées, les mineurs étant listés avant fusion
  (`workflow/aic-dev-chantier-autonome`).
- **Règles métier citées, jamais recopiées** — une fiche lie la règle qu'elle applique ou veut changer
  (`knowledge_applies`, `knowledge_proposes`, y compris vers un dépôt voisin déclaré) ; toutes les procédures y
  renvoient et `knowledge check-links` contrôle le résultat (`workflow/knowledge-business-rule-links`).
- **Coût de contexte maîtrisé** — le reviewer `claude -p` démarre sans connecteurs ni skills
  (46 749 → 16 106 jetons) ; le hook de rappel alerte au-delà de `context.session_warn_tokens` et peut dédupliquer
  le rappel par message (opt-in) (`core/aic-review-adverse-ai`, `workflow/pre-turn-reminder`).
- **Index des fiches reconstruit hors des hooks d'injection** — `features-for-path.sh`
  et `pre-turn-reminder.sh` lancent la reconstruction en arrière-plan, détachée
  du hook, et attendent au plus 1 s (ancien index servi, ou état « en cours de
  construction ») ; les contrôles réutilisent un index frais ; reconstruction
  deux fois plus rapide (`core/aic-shell-detached-index-refresh`,
  `core/feature-index-cache`).
- **Revue de vérification** — `adverse-review.sh --previous=<preuve>` : le
  relecteur vérifie chaque constat de la revue précédente et range les nouveaux
  par famille ; boucle bornée (`core/aic-review-adverse-ai`).
- **Reprise d'un agent et chantier en plusieurs lots** — agent continué au plus
  deux fois juste après son retour, sinon agent neuf avec brief court ; lot
  porteur de sa boucle, lot de tête, revue bornée (`workflow/subagent-contract`).
- **Garde-fou du modèle des sous-agents (Claude Code)** — hook `PreToolUse`
  sur l'outil `Agent` qui refuse une délégation sans paramètre `model` (un fork
  est exempté), pour que le sous-agent n'hérite pas par omission du modèle de la
  session ; opt-out `AIC_AGENT_MODEL_GUARD=off` ; pas d'équivalent Codex
  (`workflow/agent-model-guard`).
- **Niveaux de réflexion à côté des barreaux de modèle** — table par agent
  (Claude `low → max`, Codex `low → ultra`), le plus bas qui tient la tâche,
  un délégué un cran sous son coordinateur, `max`/`ultra` réservés à une
  raison nommée (`workflow/agent-behavior`).
- **Frontière de délégation refondée sur la matière et le coût de
  coordination** — matière absorbée, appels restants, coût de coordination,
  plutôt que le type de tâche ; regrouper plutôt que fragmenter
  (`workflow/agent-behavior`).
- **Bornage des sorties de commande et des briefings de sous-agent** —
  invariant Pack A étendu à toute sortie non bornée, briefing par pointeurs,
  preuve réutilisable si le périmètre nommé est inchangé
  (`workflow/subagent-contract`, `workflow/evidence-discipline`).
- **Outillage de mesure du coût de contexte promu hors scratchpad** —
  `usage-report.sh` (Claude) et `codex-usage.sh` (Codex, portable bash 3.2),
  exposés par `aic.sh usage-claude`/`usage-codex` sous le niveau interne
  (`product/agent-efficacy-benchmark`, `core/aic-surface-canonical`).
- **Pre-commit borné et périmètre committé contrôlé** —
  `check-commit-perimeter.sh` câblé en étape 6 d'`aic-ship`, re-stage limité
  aux features couvertes par le commit, mode rétrospective d'`aic-pilot`
  (`workflow/git-hooks`, `workflow/aic-pilot`).
- **Registre de reprise et nature de la preuve** — `checkpoint.md` (dix
  champs), quatre sources de preuve, `feature-resume` lit le registre avant
  le worklog (`workflow/evidence-discipline`).
- **Contrat public en 8 éléments** — questions Copier (identifiants, types,
  `multiselect`, choix, défauts, `when`, validateurs), cycle d'update
  (`_skip_if_exists`, `_migrations` read-only, `.copier-answers.yml`), surface CLI
  classée en 4 niveaux, schéma fiche (requis + 11 enums + 5 patterns), enveloppe
  typée de l'index JSON, clés `.ai/config.yml` réellement lues, modèle de shims,
  matrice de capacités par profil.
- **Surface CLI classée** — `stable` (11 intentions), `stable-maintenance` (17),
  `deprecated` (`frame-bootstrap`, `frame-context`, `knowledge`), `interne`
  (`search`, `reminder`, et les mesures de tokens `usage-claude`, `usage-codex`). Voir `bash .ai/scripts/aic.sh --help`.
- **`aic init`** — parcours guidé post-scaffold (successeur du `first-run` retiré
  en v0.13) : diagnostic, activation idempotente des git hooks, prochaine étape.
- **Champ `type` requis** — rollout `warn → fail` tenu (warn v0.14, fail v1.0) ;
  backfill outillé `aic migrate okf-type --apply`.
- **TFVC couvert end-to-end et fail-closed** — scaffold réel + gate de fraîcheur
  sur pending changes (`tests/unit/test-tfvc-e2e.sh`), priorité de configuration
  overlay/global explicite, chemins TEE préfixés par la machine sous Unix et
  Windows, et échec bloquant si le client `tf` ou son `status` est indisponible.
  Procédure d'update et exposition du wrapper dans `docs/upgrading.md`. Reste
  hors test : la validation contre un serveur TFS réel, qui exige des credentials.
- **`agents: gemini` déprécié** — plus aucun artefact rendu, valeur conservée dans
  `choices` (la retirer réinitialiserait la réponse `agents` au défaut chez un
  consommateur existant). Retrait dans une version majeure ultérieure.
- **Clés `context.*` réellement consommées** — `show_statuses` et `default_focus`
  ne sont plus des placeholders ; précédence env var > config > défaut.
- **Release outillée** — `aic-release.sh` (source-only) exécute les étapes
  mécaniques de `RELEASE.md` ; `check-release-coherence.sh` garde
  CHANGELOG↔PROJECT_STATE↔`copier.yml`↔`docs/variables.md`.
- **Recherche juste-à-temps par intention** — `features-search.sh` conserve les
  formulations exactes et peut combiner une ancre `title`/`id` avec un seul
  keyword, sans cumuler plusieurs keywords. Une requête multi-termes exige au
  moins `ceil(n/2)` termes distincts couverts ; la sortie JSON expose la
  couverture, les sources du candidat et la confiance. Sur le corpus d'audit
  `ticketing.apps`, les `910/910` keywords uniques restent au rang 1 et les
  `922/922` occurrences dans le top 5. La route `aic search` reste interne.
- **Repli lexical documentaire** — si le Feature Mesh ne suffit pas,
  `docs-search.sh` cherche dans le corps des fiches, puis dans les autres
  documents configurés, avec extraits et lignes. La clé optionnelle
  `context.retrieval.additional_roots` vaut `[]` par défaut ; l'overlay projet
  peut remplacer cette liste. Une recherche partielle ou en erreur ne prouve
  jamais l'absence de documentation.
- **Reminder compact et équilibré** — sans focus, la limite globale de 20 fiches
  est distribuée en round-robin déterministe entre scopes avant regroupement.
- **Restitution multi-agent active** — condensé canonique dans `AGENTS.md`, output
  style Claude et hooks Codex générés par défaut avec opt-out explicite.
  Réponses adaptées au besoin, une question à la fois avec modèle conseillé ;
  un accord valide le travail et les réglages annoncés pour la délégation.
- **Gate adaptée au mode d'adoption** — les contrôles documentaires stricts sur
  tout le dépôt suivent `adoption_mode` ; la complétude de la fiche fermée reste
  bloquante dans tous les modes.
- **Runtime fiabilisé** — injection de fiches dédupliquée par session, fraîcheur
  stricte et fail-closed de l'index, checkpoint chaud après comparaison d'un
  manifeste canonique inchangé, reprise sur index rafraîchi et benchmark
  auto-suffisant depuis un clone frais. Les checkpoints temporaires abandonnés
  depuis au moins une heure sont nettoyés avant la création du suivant.
- **Matcher grand volume accéléré** — Stop partage un index et un plan de motifs
  entre fraîcheur et orphelins ; coverage compile les motifs une seule fois en
  conservant les chemins bruts. Sur un dépôt consommateur de référence, Stop
  termine en 7,96 s sous le timeout de 20 s et coverage parcourt 3 397 fichiers
  en 62,61 s.
- **Longs contenus documentaires fiables** — les contrôles lisent le flux
  complet sous `pipefail` : une section renseignée ne devient plus vide à
  cause d'une fermeture anticipée et les vrais placeholders restent bloquants.
- **Repli lexical robuste** — `docs-search.sh` normalise ses racines (`./docs/`
  vaut `docs`), compte ses bornes en points de code quelle que soit la locale du
  shell et affiche une aide complète ; contrat JSON et codes retour inchangés.
- **Nommage des fiches gardé** — l'id nomme le périmètre engagé, jamais le
  non-couvert ; un id modifié après validation redemande un go (clauses portées
  par les procédures canoniques et les deux variantes agent du skill de cadrage).
- **Tags versionnés** : `v0.7.2` → `v1.3.3`.

Historique complet des versions précédentes (v0.7 → v0.14) : [CHANGELOG.md](CHANGELOG.md).

## Roadmap — pistes ouvertes

**P1 — stabilisation runtime**
- ✅ `context.show_statuses` et `context.default_focus` consommées depuis `.ai/config.yml` (v1.0) ; les env vars `AI_CONTEXT_SHOW_ALL_STATUS` / `AI_CONTEXT_FOCUS` gardent la priorité.
- Dog-fooding runtime : les workflows CI source restent volontairement hors synchronisation car plus stricts que le rendu downstream.

**P2 — confort UX**
- Pipelines CI hors GitHub Actions (Azure DevOps, GitLab).
- Profil `scope_profile=custom` interactif (liste CSV `custom_scopes` + jinja loop).
- Graphe Mermaid auto-généré du mesh (depuis l'index JSON).
- Site docs statique (mkdocs-material) sourcé depuis README/CHANGELOG/MIGRATION/skills.

**P3 — extensions**
- MCP (Model Context Protocol) côté agents pour pousser le contexte au lieu d'injecter par hook.
- Learning log automatique : Stop hook append patterns récurrents à `.ai/memory/<scope>.md` avec gate de validation manuelle.
- Benchmarks publics (gain tokens / temps de hook) sur projets de référence — premiers runs maintainer-only réalisés, voir `docs/benchmarks/reports/`.
- Repo démo externe consommant `ai_context` à jour.

## Règle anti-doc-drift

Quand une fonctionnalité change, les fichiers suivants **doivent** être revus dans le même chantier (rappelée dans `CONTRIBUTING.md`, bloquée par `tests/smoke-test.sh` quand applicable) :

- `README.md` (référence utilisateur)
- `CHANGELOG.md` (`Unreleased` regroupé par release future)
- `PROJECT_STATE.md` (état + roadmap)
- `MIGRATION.md` (si la migration utilisateur change)
- `copier.yml` (questions + `_message_after_copy`)
- `template/.claude/skills/**/SKILL.md.jinja` + `workflow.md.jinja` (workflows skill alignés)
- `tests/smoke-test.sh` (au moins une assertion)
- Les deux versions des scripts si applicable : `.ai/scripts/<name>` (dogfooding) **et** `template/.ai/scripts/<name>.jinja` (template). Une divergence accidentelle est un bug. `bash .ai/scripts/check-runtime-template-mirror.sh` (advisory) signale un déséquilibre staged sur `.ai/scripts/*.sh` et `.ai/workflows/*.md`.

## Points d'attention

- **Hook Bash `git commit`** — extraction heuristique du message (`-m "..."`, heredoc). Fallback sur `.githooks/commit-msg`.
- **Globs `touches:`** — sémantique centralisée dans `_lib.sh` (`path_matches_touch`) ; utiliser `touches_shared:` pour les surfaces transverses afin d'éviter que des globs trop larges augmentent le bruit de freshness (voir `check-touches-breadth.sh`).

## Tests

- `bash tests/smoke-test.sh` — suite principale end-to-end, requiert `copier` dans le PATH (`pip install --user copier`).
- `bash tests/unit/*.sh` — tests unitaires ciblés (matching `touches:`, freshness, dogfood-drift, etc.), tous lancés par la CI.
- CI GitHub Actions (`enable_ci_guard: true` par défaut) — `check-shims` + `check-features` + `check-ai-references`. Matrix `template-smoke-test.yml` étendue à `windows-latest` (best-effort, non-bloquant).

## Quick refs

- Repo : https://github.com/qhuy/ai_context
- Copier docs : https://copier.readthedocs.io/
- AGENTS.md standard : https://agents.md
