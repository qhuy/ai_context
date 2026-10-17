---
id: auto-worklog
scope: workflow
title: Auto-logging silencieux des éditions vers worklog feature
status: done
depends_on:
  - core/feature-mesh
  - core/feature-index-cache
  - core/aic-shell-frontmatter-scalar
touches:
  - template/.ai/scripts/auto-worklog-log.sh.jinja
  - template/.ai/scripts/auto-worklog-flush.sh.jinja
  - .ai/scripts/auto-worklog-log.sh
  - .ai/scripts/auto-worklog-flush.sh
  - tests/unit/test-auto-worklog-flush.sh
progress:
  phase: done
  step: "garde de scellement livrée : statut lu dans la fiche via la capacité aic-shell/feature-frontmatter-scalar (états par code retour, analyse sensible à la profondeur, frontmatter en ligne 1 : repli index seulement si la clé est absente ; fiche illisible, frontmatter non refermé, graphie non canonique ou clé dupliquée scellés ; relecture avant écriture) ; tests cas 8-18 discriminants ; garde côté auto-progress.sh portée par workflow/auto-progress-file-filter (E2E F-V) ; treize revues adverses Codex traitées"
  blockers: []
  resume_hint: "aucune action immédiate ; cadrer séparément une dérivation updated au build-index si ce signal redevient prioritaire"
  updated: 2026-09-23
type: feature
keywords:
  - journal automatique des éditions de session
  - regroupement par feature en fin de tour
  - capture PostToolUse Write Edit
  - worklog à jour sans saisie manuelle
  - pas de bump de progress.updated
  - bascule du JSONL volatile vers flushed
  - append au markdown de la feature
---

# Auto-worklog

## Résumé

Logue silencieusement les éditions d'une session Claude (`PostToolUse` Write/Edit) puis, à la fin du tour (`Stop`), les regroupe par feature et les append au worklog markdown. Zéro friction utilisateur : le worklog reste à jour sans saisie manuelle.

## Objectif

Capturer sans friction les modifications d'une session Claude vers les worklog des features touchées. L'utilisateur n'a rien à faire : les hooks `PostToolUse` (Write/Edit) loguent en JSONL volatile, le hook `Stop` regroupe par feature et append au markdown.

## Périmètre

### Inclus

- Les deux scripts hooks : `auto-worklog-log.sh` (capture `PostToolUse`) et `auto-worklog-flush.sh` (regroupement `Stop`), plus leurs gabarits `.jinja` livrés au template.
- Capture des paths édités, rattachement à une feature via `touches:` (délégué à `_lib.sh`) et append au worklog. **Le flush ne bumpe pas `progress.updated`** (cf. Décisions — fix churn date).
- Gestion du JSONL volatile `.ai/.session-edits.log` et de sa bascule vers `.ai/.session-edits.flushed`.

### Hors périmètre

- La logique de matching `touches:` elle-même (portée par `core/feature-mesh` via `_lib.sh` / `features-for-path.sh`).
- L'auto-progression de phase consommant la trace post-flush (portée par son propre script `auto-progress.sh` chaîné sur `Stop`).
- Toute édition manuelle du worklog ou des fiches (le worklog reste append-only par ce mécanisme).

## Invariants

- Le flush est atomique : si le regroupement échoue, le JSONL n'est pas tronqué (lock `mkdir`).
- Aucune sortie utilisateur sauf `AI_CONTEXT_DEBUG=1` : le mécanisme reste silencieux.
- Un path non rattachable à une feature est ignoré (jamais d'orphan log dans un worklog).
- L'auto-update reste strictement factuel : une ligne `Fichiers modifiés` dans le worklog, jamais d'interprétation rédigée. Le flush ne touche **pas** le frontmatter de la fiche (`progress.updated` n'est pas bumpé).
- Les paths contenant des quotes sont échappés sûrement dans le JSONL.
- Une feature dont le worklog est **scellé** (`status` ∉ {`draft`, `active`}, donc `done`, `deprecated`, `archived`) ne reçoit jamais de bloc auto : le flush lit `status` en priorité dans la fiche (source de vérité), replie sur l'index (cache, potentiellement périmé) seulement si la clé `status` est absente de la fiche, et traite tout statut illisible comme scellé (fail-closed) avant d'écrire. La même garde s'applique dans `auto-progress.sh` avant tout patch de frontmatter ou append de worklog.

## Comportement attendu

- `PostToolUse` Write/Edit → ligne JSONL dans `.ai/.session-edits.log` (path + tool + timestamp).
- `Stop` (fin de tour) → groupe par feature via `touches`, append à `<id>.worklog.md`, déplace le JSONL vers `.flushed`. **Ne bumpe pas `progress.updated`** : la date n'est stampée que sur événement significatif (transition de phase via `auto-progress.sh`, ou édit manuel via `feature-update.md`).
- Atomique : si flush échoue, le JSONL n'est pas tronqué (lock `mkdir`).
- Silencieux : aucune sortie utilisateur sauf `AI_CONTEXT_DEBUG=1`.
- Une feature au `status` scellé (hors `draft`/`active`, lu dans la fiche en priorité, repli index seulement si la clé `status` est absente, clé présente mais vide ⇒ scellée) est sautée (`continue`) avant tout append : aucun worklog créé, aucun bloc `— auto` ajouté, même si elle couvre un fichier édité ce tour. `auto-progress.sh` applique la même garde avant son propre test de phase : une feature scellée ne reçoit ni patch de frontmatter ni ligne de worklog, quel que soit `progress.phase`. Le statut est relu juste avant l'écriture ; sans verrou inter-processus, une clôture concurrente entre cette relecture et l'append reste possible (limite documentée : garantie par session).

## Contrats

- Worklog : append-only, jamais édité ailleurs ; la procédure `.ai/workflows/feature-update.md` passe par ce mécanisme, y compris pour la réouverture d'une fiche `done` (`feature-update.md` § Réouverture).
- Path d'édition non rattachable à une feature → ignoré (pas d'orphan log).
- Échappement JSON sûr (paths avec quotes).
- Worklog scellé : le flush ne journalise jamais, dans une même session, une fiche dont `status` ∉ {`draft`, `active`}. Le statut est lu dans la fiche via la capacité `aic-shell/feature-frontmatter-scalar` (`core/aic-shell-frontmatter-scalar`), repli index seulement si la clé est absente, scellé par défaut si illisible. Un changement collatéral sur une fiche `done` se documente par une ligne dans la fiche `.md` § Historique / décisions ou un reclassement `touches_shared`, jamais dans le worklog scellé. La même garde côté `auto-progress.sh` est contractualisée par son propriétaire `workflow/auto-progress-file-filter`. Limite : contrôle et écriture ne sont pas atomiques entre processus (aucun verrou) ; une clôture concurrente entre la relecture du statut et l'append peut recevoir une entrée.

## Décisions

- Deux hooks plutôt qu'un : `PostToolUse` capture au fil de l'eau (volatile, peu coûteux), `Stop` regroupe une seule fois par tour pour limiter le bruit dans le worklog.
- Le flush **déplace** `.session-edits.log` vers `.session-edits.flushed` au lieu de le vider : la trace post-flush reste consommable par `auto-progress.sh` (chaîné sur `Stop`) sans race condition.
- Le matching `touches:` est **délégué à `_lib.sh`** plutôt que réimplémenté, pour rester aligné avec `features-for-path.sh` et le hook git `pre-commit`.
- Auto-update **factuel uniquement** : on n'écrit que la ligne `Fichiers modifiés` dans le worklog, jamais de prose générée automatiquement.
- **Fix churn date (2026-06-26)** : le flush ne bumpe plus `progress.updated`. Bumper la date à chaque flush produisait des « commits juste pour changer la date » sur toutes les features couvrant un fichier touché (treadmill, cf. `quality/doc-freshness` audit U4). `progress.updated` devient un marqueur d'**événement significatif** (phase change, édit manuel), pas d'activité de code ; la staleness (`resume-features`) reflète l'attention documentaire.
- **Lecture du frontmatter — trace de réutilisation (`.ai/rules/utility-reuse.md`, 2026-09-22)**. Racine locale : `.ai/project/utility-roots.json` → environnement `aic-shell`, racine `.ai/scripts`. Requêtes : `features-search.sh frontmatter statut lecture fiche` → `core/feature-mesh`, `core/okf-strict-profile` (aucune capacité de lecture partagée) ; `docs-search.sh --stage features --term frontmatter` → 19 extraits, aucun helper commun ; code : `rg` des extracteurs → 7 scripts avec extraction inline. Candidats examinés : `check-features.sh:244` (extraction inline `grep '^status:' | sed`, dans un script de check, non sourçable) ; `build-feature-index.sh:124 extract_scalar_awk` (fonction locale au builder, clés de premier niveau seulement, non exposée par `_lib.sh`) ; `_lib.sh:1153 _read_yaml_scalar` (scalaire sous une section de `config.yml`, privé, ne lit pas une clé de premier niveau comme `status:`). Choix : **créer** `feature_frontmatter_scalar <fiche> <clé>` dans la racine canonique `_lib.sh` (fiche de capacité : `core/aic-shell-frontmatter-scalar`, `type: contract`, capacité `aic-shell/feature-frontmatter-scalar` ; `core/feature-index-cache` reste propriétaire de `_lib.sh`), borné au premier bloc `---`, clé simple ou pointée (`progress.phase`), normalisation volontairement plus stricte qu'`extract_scalar_awk` (scalaire quoté entier ou valeur brute, jamais de réparation). Consommateurs : `auto-worklog-flush.sh`, `auto-progress.sh`. Consolidation future possible : faire pointer `build-feature-index.sh::extract_scalar_awk` sur ce helper (scope `core`, hors lot).
- **D-H4 (2026-09-22, revue adverse Codex n°2)** : `auto-progress.sh` lit désormais statut **et** phase dans la fiche (repli index seulement si la clé est absente) pour l'éligibilité `spec → implement` et pour le snapshot `/aic undo` ; historique et worklog ne sont écrits qu'après vérification que le patch a réellement remplacé `phase: spec`. Un cache périmé ne peut plus fabriquer une transition ni faire resceller une fiche par `undo`. Contrat détaillé et validation portés par `workflow/auto-progress-file-filter`, propriétaire direct du script.

## Validation

- `auto-worklog-log.sh` écrit bien une ligne JSONL par édition Write/Edit (path + tool + timestamp) dans `.ai/.session-edits.log`.
- `auto-worklog-flush.sh` regroupe par feature, append au worklog cible, puis bascule le JSONL vers `.session-edits.flushed` (vérifiable : le `.log` est absent/vidé et le `.flushed` présent après un tour). **Ne modifie pas `progress.updated`** (régression couverte par `tests/unit/test-auto-worklog-flush.sh`).
- Un path hors `touches:` ne crée aucune entrée de worklog (pas d'orphan).
- Un path contenant une quote produit du JSONL valide (échappement vérifié).
- Le lock `mkdir` empêche la troncature du JSONL si le flush échoue.
- Clôture 2026-07-03 : `test-auto-worklog-flush` PASS ; `test-stop-hook-idempotence` PASS ; `bash -n` sur runtime/template PASS ; `check-dogfood-drift` PASS ; `check-feature-docs --strict workflow/auto-worklog` PASS.
- Une feature `status: done` (ou `archived`) couvrant un `touches:` édité ne reçoit aucun worklog ni bloc `— auto` (cas 8-9 de `tests/unit/test-auto-worklog-flush.sh`) ; une feature `active` couverte dans le même flush reçoit toujours son bloc (garde sélective, pas de casse globale).
- La fiche prime sur l'index périmé (D-H3) : `status: active` en index + fiche repassée `done` sans rebuild → aucun worklog ; inversement `status: done` en index + fiche repassée `active` sans rebuild → le bloc est écrit (cas 10-11 de `tests/unit/test-auto-worklog-flush.sh`). Cas 12-18 : fiche indexée puis statut rendu invalide sans rebuild (`"active # TODO"`, `"active" junk`, `""`, clé nue, `status` dupliqué, fiche sans frontmatter, graphie non canonique `status : done`) → valeur brute ou vide hors énumération, scellée sans repli index, aucun worklog.
- Garde côté `auto-progress.sh` (D-H2, D-H4) : cas E2E F à U de `tests/unit/test-auto-progress-filter.sh`, contractualisés et validés dans `workflow/auto-progress-file-filter` (propriétaire du script).

## Cross-refs

Trigger amont : `claude-skills` (les skills déclenchent des éditions). Source de vérité aval : worklog markdown commitable.

## Historique / décisions

- 2026-10-15 (collatéral, `workflow/auto-progress-file-filter`) : le filtre partagé `is_structural_feature_edit` exclut désormais le dossier des fiches réellement configuré (`<docs_root>/features/**`). Avec `docs_root: docs`, checkpoints et annexes de fiche ne sont plus journalisés, comme avec `.docs`. Le reste de la documentation sous `docs_root` reste journalisé. Ligne dans la fiche, worklog scellé.
- v0.6 : introduction.
- v0.7.2 : escaping JSON corrigé.
- 2026-04-24 : `auto-worklog-flush.sh` ne **vide** plus `.session-edits.log`, il le **déplace** vers `.session-edits.flushed`. Permet à `auto-progress.sh` (nouveau script Stop chaîné) de consommer la trace post-flush sans race condition. Comportement vis-à-vis du worklog inchangé (toujours auto-update factuel uniquement : `progress.updated` + ligne `Fichiers modifiés`).
- 2026-04-24 : `auto-worklog-log.sh` délègue le matching `touches:` à `_lib.sh` pour rester aligné avec `features-for-path.sh` et le hook git `pre-commit`.
- 2026-06-26 : **fix churn date** (réouverture, cadrage `aic-frame` option 2). `auto-worklog-flush.sh` ne bumpe plus `progress.updated` — constat consumer : 63 fiches modifiées juste pour la date. La date n'est désormais stampée que sur transition de phase (`auto-progress.sh`) ou édit manuel (`feature-update.md`). Régression : `tests/unit/test-auto-worklog-flush.sh`. HANDOFF léger `quality/doc-freshness` (sémantique staleness) ; option 1 (dériver `updated:` au build-index) laissée en suivi.
- 2026-06-28 : **anti-churn bloc auto** (item A9 du frame `2026-06-28-audit-strategique-remediation`). Constat : le flush appendait un bloc `## DATE — auto / Fichiers modifiés` même quand la feature avait déjà été **documentée manuellement** dans le même tour → doublon, bruit git à chaque commit. Fix : `auto-worklog-log.sh` marque dans `.ai/.session-docs.log` (volatile, gitignoré) toute feature dont la fiche ou le worklog est édité ; `auto-worklog-flush.sh` saute le bloc auto pour ces features, puis nettoie le marqueur. **Le filet de sécurité reste intact** : une feature éditée en code sans doc reçoit toujours son bloc auto (test cas 7). Décision : ne pas dédupliquer cross-session (préserver le log par tour pour les sessions silencieuses) — on cible uniquement le doublon intra-tour. Régression : `tests/unit/test-auto-worklog-flush.sh` (cas 4-7). Parité jinja conservée.
- 2026-07-03 : DONE documentaire. Les incréments livrés couvrent le contrat : capture structurelle, marqueur `.session-docs.log`, flush sans bump `updated`, trace `.flushed` conservée pour `auto-progress.sh`, et tests ciblés verts. La dérivation éventuelle de `updated:` au build-index reste un sujet séparé si le produit veut changer la sémantique de staleness.
- 2026-09-22 : **garde de scellement** (réouverture, HANDOFF core → workflow, revue adverse Codex du lot `ef08f89` constat 2). `auto-worklog-flush.sh` appendait un bloc `— auto` au worklog de toute feature couvrant un fichier édité, **y compris une feature au worklog scellé** (`status: done|deprecated|archived`) — contradiction avec `.ai/workflows/feature-done.md` § NON-NEGOTIABLE (« aucune entrée ultérieure dans ce worklog »). Décision (D-H1) : le flush lit désormais `status` depuis l'index et saute (`continue`) toute feature hors `draft`/`active`, avec `log_debug` conditionnel (`AI_CONTEXT_DEBUG=1`) ; le hook reste silencieux hors debug. Pas de redirection automatique vers la fiche, pas d'assouplissement du scellement. Corollaire : la procédure de réouverture d'une fiche `done` (jusqu'ici référencée mais non écrite) est formalisée dans `.ai/workflows/feature-update.md` § Réouverture, et `feature-done.md` § NON-NEGOTIABLE y renvoie explicitement. `auto-progress.sh` initialement jugé non concerné par déduction (empirique + discipline de workflow), sans lecture du schéma. Régression : `tests/unit/test-auto-worklog-flush.sh` cas 8-9. Parité jinja conservée (édition identique, pas de `cp`, sur `feature-update.md`/`feature-done.md` ; `cp` conservé pour `auto-worklog-flush.sh`, identique au jinja).
  **Complément post-revue adverse Codex (même jour) — D-H2 et D-H3.** Deux angles morts confirmés sur pièces :
  (D-H2, blocker) `.ai/schema/feature.schema.json:37` laisse `status` et `progress.phase` indépendants : `status: archived` + `progress.phase: spec` est un frontmatter valide, que `auto-progress.sh:71` (seul gardé sur `current_phase != spec`) aurait patché et journalisé. La déduction initiale supposait une discipline de workflow (`feature-done.md` stampe toujours `phase: done`) sans vérifier que le schéma l'impose — il ne l'impose pas. Fix : même garde de scellement que le flush, insérée avant le test de phase, avec repli fail-closed.
  (D-H3, major) le flush lisait `status` uniquement dans `.ai/.feature-index.json`, un **cache** reconstruit après les écritures (jamais source de vérité, cf. `core/feature-index-cache`). Un statut changé dans la fiche entre deux rebuilds n'était pas vu par la garde D-H1. Fix : nouveau helper `_lib.sh::feature_frontmatter_scalar` (extraction identique à `check-features.sh`, frontmatter → `status:`) utilisé en priorité par le flush **et** par `auto-progress.sh`, repli sur l'index seulement si la fiche est illisible, scellement par défaut si les deux le sont — *règle révisée en revue n°10 : le repli sur l'index n'a lieu que si la clé est absente (état 1) ; une fiche illisible ou une clé dupliquée (états 2/3) est scellée sans repli*. `_lib.sh` sourcé dans `auto-worklog-flush.sh` (absent jusqu'ici). Régressions : `tests/unit/test-auto-worklog-flush.sh` cas 10-11 (fiche prime sur index périmé, dans les deux sens) ; `tests/unit/test-auto-progress-filter.sh` cas E2E F (`status: archived` + `phase: spec` → fiche byte-identique, aucun worklog).
  **Revue adverse Codex n°2 (même jour) — cinq constats traités.** (F1) le worklog portait un « Complément » après la « Clôture » : cycle réécrit avant commit en Réouverture → travaux → Clôture unique. (F2 = D-H4) `auto-progress.sh` mélangeait fiche fraîche (statut) et index périmé (phase, snapshot) : statut et phase lus dans la fiche, snapshot écrit après vérification du remplacement réel de `spec` ; cas E2E G/H. (F3) trace de réutilisation du helper absente : consignée ci-dessus (§ Décisions), helper généralisé en `feature_frontmatter_scalar`, puis déclaré comme capacité `aic-shell/feature-frontmatter-scalar` dans la fiche contrat `core/aic-shell-frontmatter-scalar` (revue n°3). (F4) evidence contradictoire (drift/smoke rouges dans le worklog, verts ailleurs) : cause identifiée — témoins orphelins `.ai/.feature-index.checked.*` laissés par `build-feature-index.sh:447` (`mktemp` par tentative de boucle) sous invocations concurrentes ; retirés, drift et smoke rejoués verts, verdict unique consigné dans la Clôture. (F5) `feature-update.md` Phase 2 interdisait de changer `status` alors que § Réouverture l'impose : exception explicite ajoutée en Phase 2.
  **Revue adverse Codex n°3 (même jour) — trois constats traités.** (G1, blocker) la preuve post-patch d'`auto-progress.sh` acceptait `phase: "spec"` sans le remplacer et un « phase: implement » du corps markdown : patch tolérant aux formes quotée/commentée, preuve par la capacité bornée au frontmatter du temporaire, `mv` contrôlé ; cas E2E I/J/K. (G2, major) helper partagé sans fournisseur déclaré : fiche `type: contract` `core/aic-shell-frontmatter-scalar`, `depends_on` chez les deux consommateurs. (G3, major) contrats D-H2/D-H4 posés ici alors que le propriétaire direct d'`auto-progress.sh` est `workflow/auto-progress-file-filter` : contrats, validation et réouverture transférés dans cette fiche, celle-ci ne garde qu'un renvoi.
  **Revue adverse Codex n°4 (2026-09-23) — quatre constats traités.** (H1, blocker) la normalisation du helper retirait tous les guillemets et convertissait `"active # TODO"` ou `act"ive` en `active`, ouvrant la garde : normalisation sensible aux guillemets englobants, valeur mal formée hors énumération donc scellée ; test unitaire dédié (14 cas), cas 12 du flush, E2E L. (H2, major) fenêtre entre contrôle et écriture : relecture du statut juste avant l'append (flush), refus d'écrire si la fiche a changé depuis la lecture (`cksum`, auto-progress) ; limite résiduelle documentée, pas de verrou inter-processus, pas de test de course (non déterministe). (H3, blocker) fiche contrat créée `done` sans entrée DONE : entrée au format `feature-done.md` § Phase 5 ajoutée avec résultats. (H4, minor) `progress.step` désaligné (F-H, deux revues) : réaligné.
  **Revue adverse Codex n°5 (2026-09-23) — quatre constats traités.** (I1, blocker) `"active" junk` encore réparé en `active` : scalaire quoté reconnu seulement s'il occupe toute la valeur, apostrophes doublées dépliées, valeur brute sinon ; 19 cas directs, E2E M. (I2, major) le cas 12 du flush ne traversait pas la garde (fiche créée après le rebuild, donc absente de l'index) : réécrit avec fiche indexée `active` puis statut rendu invalide sans rebuild, précondition vérifiée par `jq` ; cas 13 ajouté. (I3, minor) les cas E2E avalaient le code retour par `|| true` : code retour capturé et compté comme échec s'il diffère de 0, sur les douze invocations. (I4, minor) rattachement du test de la capacité : `touches_shared` côté contrat, `touches:` côté `core/feature-index-cache` (racine canonique oblige).
  **Revue adverse Codex n°6 (2026-09-23) — trois constats traités.** (J1, blocker) une clé `status` présente mais vide rendait vide et repliait sur l'index (`active` périmé) : `feature_frontmatter_has_key` distingue clé absente et clé vide, les deux hooks ne replient que si la clé est absente, `check-features.sh` rejette un statut vide ; cas 14-15, E2E N/O, 27 cas directs. (J2, minor) la doc affirmait une normalisation identique à `extract_scalar_awk` : remplacée par la divergence exacte. (J3, minor) `updated` des trois fiches passé au 2026-09-23, date des entrées DONE.
  **Revue adverse Codex n°7 (2026-09-23) — `go avec réserves`, cinq réserves traitées.** (K1, major) l'awk du patch d'`auto-progress.sh` réactivait le mode frontmatter au troisième `---` (bug préexistant) : borné au premier bloc, E2E P ; même motif dans `aic-undo.sh:95`, hors lot. (K2, major) signature `cksum` prise après les lectures : prise avant toute lecture. (K3, minor) `check-features.sh` supprimait tous les espaces (`"act ive"` lu `active`) : extraction par la capacité, cas de test ajouté. (K4, minor) formulations « repli si vide » remplacées par « repli seulement si la clé est absente ». (K5, minor) § Réouverture de `feature-update.md` renvoie à l'entrée finale `— DONE` de `feature-done.md`.
  **Revue adverse Codex n°8 (2026-09-23) — trois constats traités.** (L1, blocker) clé YAML dupliquée : le helper rendait la première occurrence, l'index (`yq`) la dernière ; sentinelle `!ambiguous` hors énumération (scellée, jamais éligible), `check-features.sh` bloque « clé dupliquée » ; flush 16, E2E Q/R, 32 cas directs. (L2, major) `check-features.sh` consommait la capacité tout en étant déclaré hors périmètre : périmètre aligné (trois consommateurs), `core/feature-mesh` dépend de la capacité, la capacité ne dépend plus de `core/feature-index-cache` (renvoi), graphe acyclique. (L3, minor) dernières formulations « repli si vide / si la fiche ne donne rien » remplacées.
  **Revue adverse Codex n°9 (2026-09-23) — trois constats traités.** (M1, blocker) deux blocs `progress:` dont un seul porte `phase` : lu `spec`, pas `!ambiguous` ; le bloc parent est désormais compté (34 cas directs, E2E S). (M2, major) `check-features.sh` ne passait que `status` par la capacité : `progress.phase` aussi, ambiguïté bloquante, cas de gate ajoutés. (M3, minor) cas 14-16 du flush non discriminants (fiche sortie de l'index après le YAML invalide du cas 13) : ré-indexation `active` et précondition `jq` avant chaque mutation.
  **Revue adverse Codex n°10 (2026-09-23) — deux constats traités.** (N1, blocker) « clé absente » et « fiche illisible » partageaient le même code : une fiche `done` illisible avec un index périmé `active` était repliée puis écrite. `feature_frontmatter_key_state` porte désormais l'état (0 unique, 1 absente, 2 illisible/sans frontmatter, 3 dupliquée) ; les deux hooks ne replient qu'en état 1 et scellent en 2/3 ; flush 17, E2E T, `check-features.sh` bloque une fiche sans frontmatter. (N2, minor) la sentinelle `!ambiguous` entrait en collision avec une valeur utilisateur : supprimée, l'ambiguïté passe par le code retour ; cas de gate : une phase unique `"!ambiguous"` n'est qu'un warning.
  **Revue adverse Codex n°11 (2026-09-23) — trois constats traités.** (O1, blocker) graphies YAML équivalentes non canoniques (`status : done`, `"status": done`, `status:active`, `progress :`) invisibles au parseur mais lues par `yq`, et frontmatter jamais refermé accepté : état 2 (indéterminable ⇒ scellé), flush 18, E2E U, gate bloquante. (O2, blocker) la fiche capacité annonçait encore « code retour 0 » pour une clé absente : table des états 0/1/2/3 unique. (O3, minor) références résiduelles à l'ancien helper dans les sections courantes et relation de dépendance mal décrite dans `core/feature-index-cache` : corrigées.
  **Revue adverse Codex n°12 (2026-09-23) — deux constats traités.** (P1, blocker) `check-features.sh` ne traitait pas l'état 2 de `progress.phase` (un `progress :` passait le gate alors que le runtime le scelle) et une phase vide échappait à la validation : état 2 bloquant, tout état inattendu bloquant, phase vide → warning. (P2, major) la détection non canonique ignorait la profondeur : un `status` imbriqué (`external_refs.ci.status`) ou le contenu d'un bloc scalaire rendait la fiche indéterminable ; analyse sensible à la profondeur, homonymes plus profonds ignorés, 46 cas directs.
  **Revue adverse Codex n°13 (2026-09-23) — trois points traités.** (Q1, blocker) `auto-progress.sh` ignorait le code retour d'`awk` avant d'inspecter puis déplacer le temporaire (un fichier partiel pouvait remplacer la fiche) : rc, non-vacuité et égalité du nombre de lignes vérifiés avant tout `mv`, E2E V avec `awk` défaillant injecté par PATH. (Q2, major) la section Risques de la fiche capacité parlait encore de repli pour une graphie non canonique : état 2 sans repli partout. (Q3, incertitude) le frontmatter doit commencer en ligne 1 : exigé par le lecteur et documenté, 47 cas directs.
- 2026-10-17 (objectif O4, porteur `workflow/stop-turn-doc-gate`) : les entrées de journal écrites par `auto-worklog-flush.sh` en fin de tour sont désormais listées au développeur par `stop-sequence.sh` ; contrat d'écriture de cette fiche inchangé.
