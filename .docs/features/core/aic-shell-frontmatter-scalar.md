---
id: aic-shell-frontmatter-scalar
scope: core
title: Lire un scalaire du frontmatter d'une fiche (capacité aic-shell)
status: done
type: contract
capabilities:
  - aic-shell/feature-frontmatter-scalar
description: "Capacité shell canonique pour lire `status`, `progress.phase` ou toute autre scalaire du frontmatter d'une fiche feature directement dans le fichier, source de vérité, au lieu du cache `.ai/.feature-index.json`."
depends_on: []
touches:
  - .ai/scripts/_lib.sh
touches_shared:
  - template/.ai/scripts/_lib.sh.jinja
  - tests/unit/test-feature-frontmatter-scalar.sh
  - tests/unit/test-auto-worklog-flush.sh
  - tests/unit/test-auto-progress-filter.sh
product: {}
keywords:
  - lire le statut réel d'une fiche
  - phase réelle depuis le frontmatter
  - fiche source de vérité vs index
  - scalaire yaml de frontmatter en bash
  - éviter un cache d'index périmé
external_refs: {}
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
  phase: done
  step: "capacité déclarée (scalar + key_state, états 0/1/2/3 par code retour, graphie canonique, frontmatter en ligne 1 et refermé, analyse sensible à la profondeur), consommée par auto-worklog-flush.sh, auto-progress.sh et check-features.sh ; 47 cas directs + flush 10-18 + E2E F-V verts ; DONE consigné"
  blockers: []
  resume_hint: "aucune action immédiate ; consolidation possible de build-feature-index.sh::extract_scalar_awk sur cette capacité (scope core, chantier dédié)"
  updated: 2026-09-23
---

# Lire un scalaire du frontmatter d'une fiche (capacité aic-shell)

## Résumé

`feature_frontmatter_scalar <fiche> <clé>` dans `.ai/scripts/_lib.sh` lit une scalaire du frontmatter d'une fiche feature directement dans le fichier : clé de premier niveau (`status`) ou pointée sur un bloc (`progress.phase`). Bornée au premier bloc `---`…`---`, elle retire les guillemets englobants et un commentaire inline hors guillemets, sans jamais altérer le contenu interne ni « réparer » une valeur mal formée. Elle existe parce que `.ai/.feature-index.json` est un cache reconstruit après les écritures et n'est jamais source de vérité (`core/feature-index-cache`).

## Objectif

Donner aux hooks et scripts une lecture fiable de l'état réel d'une fiche au moment où ils décident d'écrire (garde de scellement du worklog, éligibilité d'une transition de phase, snapshot d'annulation), sans réimplémenter l'extraction dans chaque consommateur.

## Périmètre

### Inclus

- Le helper `feature_frontmatter_scalar` et sa normalisation.
- Ses trois consommateurs : `auto-worklog-flush.sh` (statut), `auto-progress.sh` (statut et phase, avant patch et sur le fichier temporaire patché) et `check-features.sh` (validation de `status` et de `progress.phase`, fiche `core/feature-mesh`).

### Hors périmètre

- Les listes YAML du frontmatter (`touches`, `depends_on`) : `build-feature-index.sh` garde ses extracteurs.
- La consolidation de `build-feature-index.sh::extract_scalar_awk` (listes et scalaires de l'index) sur cette capacité : dette documentée, chantier `core` dédié. Note : l'index lit les scalaires avec `yq` (dernière occurrence d'une clé dupliquée) là où la capacité rend l'état 3 (dupliquée) ; `check-features` bloque ce cas avant qu'il n'atteigne l'index.

## Invariants

- Lecture bornée au frontmatter : bloc `---`…`---` qui commence obligatoirement en **ligne 1** et est refermé ; un `---` plus loin dans le fichier n'ouvre pas de frontmatter (état 2) ; le corps markdown n'est jamais interprété.
- Normalisation stricte : un scalaire quoté n'est reconnu que s'il occupe toute la valeur (guillemet ouvrant, contenu, guillemet fermant, puis au plus des espaces et un commentaire) ; les apostrophes doublées d'un scalaire simple sont dépliées (`'it''s'` → `it's`) ; une valeur nue perd seulement son commentaire inline. Toute autre forme (`"active" junk`, `act"ive`, `"active""`, `"active # TODO"` lu `active # TODO`) ressort brute, donc hors énumération pour les gardes (fail-closed côté appelant) : la capacité ne répare jamais une valeur.
- Lecture pure, sans verrou : l'atomicité contrôle/écriture appartient aux appelants, qui documentent leur limite concurrente.
- L'état d'une clé passe par le **code retour** de `feature_frontmatter_key_state` (0 présente une fois, 1 absente, 2 indéterminable : fiche illisible, frontmatter absent ou non refermé, graphie non canonique de la clé, 3 dupliquée : clé répétée ou bloc parent répété), jamais par une valeur sentinelle : une valeur utilisateur `"!ambiguous"` reste une simple valeur. Les appelants ne replient sur l'index qu'en état 1 ; les états 2 et 3 sont scellés / jamais éligibles (deux états concurrents ne sont jamais départagés : l'index via `yq` garderait la dernière occurrence, un `grep` la première).
- Sortie vide si le fichier est illisible ou si la clé est absente ; l'appelant décide du repli (index) et du comportement par défaut (fail-closed pour une garde).
- Aucune dépendance hors `awk`/`sed` POSIX ; pas de `yq`.
- Une seule implémentation : tout nouveau lecteur de scalaire de frontmatter en shell passe par cette capacité.

## Comportement attendu

- `feature_frontmatter_scalar fiche.md status` → `done` pour `status: done`, `status: "done"` ou `status: done # note`.
- `feature_frontmatter_scalar fiche.md progress.phase` → valeur de `  phase:` sous le bloc `progress:` ; le bloc se termine à la première ligne non indentée.
- Table des états (code retour de `feature_frontmatter_key_state`, repris par `feature_frontmatter_scalar`) : 0 = clé présente une fois (valeur imprimée, éventuellement vide) ; 1 = clé absente (sortie vide, repli sur un cache autorisé) ; 2 = indéterminable : fichier absent ou illisible, frontmatter absent ou non refermé, graphie YAML non canonique de la clé cible (`status : x`, `"status": x`, `status:x`, indentation d'enfant différente de deux espaces), ou second argument vide (sortie vide, jamais de repli) ; 3 = clé ou bloc parent dupliqué (sortie vide, jamais de repli).
- Clé dupliquée ou bloc parent dupliqué → état 3, aucune valeur imprimée : scellée pour les hooks, bloquante pour `check-features.sh` (« dupliqué ») pour `status` comme pour `progress.phase`.
- Fiche illisible, frontmatter absent ou non refermé, ou graphie non canonique de la clé (`status : done`, `"status": done`, `status:active`, `progress :`, enfant indenté autrement que par deux espaces) → état 2, aucune valeur : scellée pour les hooks (aucun repli sur l'index), bloquante pour `check-features.sh` (« indéterminable »). Seule la graphie canonique `clé: valeur` en colonne 0 (enfant direct : deux espaces) est lue ; une clé préfixée (`status_note:`) n'est pas confondue avec `status`, et un homonyme plus profond (`external_refs.ci.status`, `progress.history.phase`, contenu d'un bloc scalaire `|`) est ignoré : l'analyse est sensible à la profondeur (clé racine en colonne 0, enfant direct à l'indentation du bloc). Dans `check-features.sh`, l'état 2 de `progress.phase` est bloquant comme celui de `status` ; une phase présente mais vide n'est qu'un warning.
- Clé présente mais vide (`status:`, `status: ""`, `  phase:`) → état 0 et sortie vide : l'appelant traite la valeur comme hors énumération (scellée, jamais éligible) et ne replie pas sur l'index.
- `status: "active # TODO"` → `active # TODO` ; `status: act"ive` → `act"ive` ; `status: "active" junk` → `"active" junk` ; `status: "l'une"` → `l'une` ; `status: 'it''s'` → `it's` : le contenu interne est préservé, une valeur mal formée n'est jamais convertie en valeur valide.

## Contrats

- Signature : `feature_frontmatter_scalar <chemin-fiche> <clé>` ; `clé` = `nom` ou `parent.enfant` (un seul niveau d'imbrication, indentation de deux espaces).
- `feature_frontmatter_key_state <chemin-fiche> <clé>` : code retour 0 présente une fois, 1 absente, 2 indéterminable (illisible, frontmatter absent ou non refermé, graphie non canonique), 3 dupliquée ; `feature_frontmatter_scalar` renvoie le même code et n'imprime une valeur qu'en état 0. Sous `set -e`, capturer l'état par `st=0; feature_frontmatter_key_state … || st=$?`.
- Aucune valeur sentinelle : ambiguïté et illisibilité ne transitent que par le code retour.
- Fournisseur unique de la capacité `aic-shell/feature-frontmatter-scalar` ; racine `aic-shell` = `.ai/scripts` (`.ai/project/utility-roots.json`).
- Consommateurs reliés par `depends_on` : `workflow/auto-worklog`, `workflow/auto-progress-file-filter`, `core/feature-mesh` (`check-features.sh`). Cette fiche ne dépend d'aucune autre : `core/feature-index-cache` (le cache contourné) est un renvoi, pas une dépendance, ce qui garde le graphe acyclique.

## Décisions

- 2026-09-22 — **créer plutôt que réutiliser** (trace `.ai/rules/utility-reuse.md`) : `check-features.sh:244` est une extraction inline dans un script de check, non sourçable ; `build-feature-index.sh::extract_scalar_awk` est locale au builder et ne lit que les clés de premier niveau ; `_lib.sh::_read_yaml_scalar` lit une section de `config.yml` et ne couvre pas une clé de premier niveau comme `status`. La normalisation diverge volontairement d'`extract_scalar_awk` (qui supprime tous les guillemets et réparerait `"active" junk` en `active`) : un scalaire quoté n'est reconnu que s'il occupe toute la valeur, le reste ressort brut ; l'ancien extracteur n'est donc pas réutilisable pour une garde sans reprendre cette normalisation stricte.
- Priorité fiche > index > fail-closed laissée aux appelants : la capacité ne connaît pas l'index et reste pure.

## Validation

- `tests/unit/test-feature-frontmatter-scalar.sh` : 47 cas directs (frontmatter ne commençant pas en ligne 1 → état 2, homonymes imbriqués et blocs scalaires ignorés, tabulation → état 2, états 0/1/2/3 par code retour, clés ou blocs dupliqués → état 3 sans valeur, fichier absent, illisible ou sans frontmatter → état 2, valeur utilisateur `"!ambiguous"` unique → état 0, clé présente mais vide (état 0) distinguée de clé absente (état 1), graphies non canoniques et frontmatter non refermé → état 2, valeur nue, guillemets doubles et simples, commentaire hors et dans les guillemets, guillemet interne, apostrophe interne, guillemets ou apostrophes suivis de bruit, apostrophe doublée dépliée, guillemet fermant doublé, clé imbriquée `progress.phase`, clé absente, clé présente seulement dans le corps, clé de premier niveau après le bloc `progress`, fichier absent).
- `tests/unit/test-auto-worklog-flush.sh` cas 10-17 : la fiche prime sur un index périmé dans les deux sens ; statut mal formé (`"active # TODO"`, `"active" junk`), vide (`""`, clé nue), dupliqué (`active` puis `done`), fiche devenue illisible (sans frontmatter) ou graphie non canonique (`status : done`) sur une fiche indexée : traités comme scellés, sans repli index (cas 10-18).
- `tests/unit/test-auto-progress-filter.sh` cas E2E F à O : statut scellé, phase périmée en index, statut périmé en index, `phase: "spec"` quoté, faux `phase: implement` dans le corps, commentaire inline, phase mal formée `"spec # TODO"`, statut mal formé `"active" junk`, statut vide et phase vide (clé présente) jamais repliés sur l'index, statut ou phase dupliqués → état 3 (y compris deux blocs `progress:` avec `phase` dans un seul), fiche sans frontmatter ou frontmatter non refermé → état 2 ; code retour 0 vérifié à chaque invocation (F à U).
- `tests/unit/test-check-features-status-enum-strict.sh` : statut vide, `"act ive"`, statut dupliqué, `phase` dupliquée, bloc `progress:` dupliqué, fiche sans frontmatter, graphie non canonique (`status : done`, `progress :`) et `phase` mal indentée font échouer le gate ; `phase:` vide n'est qu'un warning (message nommant le fichier) ; une phase unique `"!ambiguous"` reste un simple warning.
- `bash .ai/scripts/check-features.sh --no-write` (inclut `check-utility-capabilities.sh` : racine, unicité, type contract).
- Vérification directe : `. .ai/scripts/_lib.sh; feature_frontmatter_scalar .docs/features/workflow/auto-worklog.md status` → `done`.

## Risques

- Frontmatter à graphie non canonique (tabulations, indentation d'enfant différente de deux espaces, `clé :`, clé quotée) : état 2, sortie vide, **aucun repli** — seul l'état 1 (clé absente) autorise le cache. Le schéma et `check-features.sh` imposent la forme canonique et bloquent l'état 2.
- Le test unitaire `tests/unit/test-feature-frontmatter-scalar.sh` est hors racine canonique : il est rattaché en `touches:` à `core/feature-index-cache` (propriétaire de `_lib.sh` et de ses tests) et ici en `touches_shared`.
- Double couverture de `_lib.sh` (`touches` ici et dans `core/feature-index-cache`) : taxe de fraîcheur assumée, la capacité vit dans le fichier partagé canonique.

## Cross-refs

`core/feature-index-cache` (le cache que cette capacité contourne), `workflow/auto-worklog` et `workflow/auto-progress-file-filter` (consommateurs), `.ai/rules/utility-reuse.md` (registre des capacités).

## Historique / décisions

- 2026-11-30 : changement collatéral dans `_lib.sh` (`workflow/aic-dev-skill`) : le candidat par défaut `debate.review_trivial` de `debate_review_candidates` passe de `claude|haiku|low` à `claude|sonnet|low` (plancher Claude Sonnet 5). Aucune fonction de cette fiche n'est modifiée.
- 2026-11-30 : helper voisin `feature_doc_level` ajouté dans `_lib.sh` (HANDOFF depuis `quality/review-depth-by-risk`), même famille de lecture bornée au premier bloc `---` que `feature_frontmatter_scalar` ; il lit `doc.level` à toute indentation, ignore guillemets et commentaire final, et rend `?` sur une clé en double. Fonctions de cette fiche inchangées.
- 2026-11-17 : `_lib.sh` gagne `sanitize_state_token` (déplacée depuis `features-for-path.sh`), `session_state_dir` et `session_context_tokens` (état de session du hook de rappel) et un jeu d'options plus strict pour le reviewer `claude -p` ; aucun changement de comportement de cette fiche.
- 2026-09-22 : création comme fiche `type: contract` à la demande de la revue adverse Codex n°3 du lot « garde de scellement » (`workflow/auto-worklog`) : le helper existait dans `_lib.sh` sans fournisseur déclaré, donc ni recherchable ni contrôlé pour l'unicité. Déclaration de la capacité, `depends_on` posés chez les deux consommateurs. Décision B0 : fiche `core` de capacité runtime livrée aux consommateurs du template, pas un outillage de process.
- 2026-09-23 : revue adverse Codex n°4 — la normalisation héritée d'`extract_scalar_awk` retirait tous les guillemets et convertissait `"active # TODO"` ou `act"ive` en `active` ; rendue sensible aux guillemets englobants, une valeur mal formée ressort telle quelle. Test unitaire dédié (14 cas). Entrée DONE du worklog ajoutée au format `feature-done.md` § Phase 5.
- 2026-09-23 : revue adverse Codex n°5 — `"active" junk` était encore réparé en `active` (coupure au second guillemet) : un scalaire quoté n'est reconnu que s'il occupe toute la valeur, apostrophes doublées dépliées, tout le reste brut ; 19 cas directs, E2E M.
- 2026-09-23 : revue adverse Codex n°6 — une clé présente mais vide (`status: ""`) rendait vide et déclenchait le repli index des appelants : ajout de `feature_frontmatter_has_key`, les hooks ne replient que si la clé est absente ; `check-features.sh` rejette désormais un statut vide. 27 cas directs, E2E N/O, flush 14-15. La trace de réutilisation dit désormais la divergence exacte avec `extract_scalar_awk` au lieu d'une équivalence.
- 2026-09-23 : revue adverse Codex n°7 — `check-features.sh` extrait désormais `status` par cette capacité (troisième consommateur), ce qui rejette `"act ive"` là où l'ancienne extraction lisait `active`.
- 2026-09-23 : revue adverse Codex n°8 — clé dupliquée : le helper rendait la première occurrence quand `yq` (index) garde la dernière ; sentinelle `!ambiguous` hors énumération, `check-features.sh` bloque « clé dupliquée », E2E Q/R, flush 16, 32 cas directs. Périmètre aligné (trois consommateurs) et dépendance vers `core/feature-index-cache` transformée en renvoi pour éviter le cycle avec `core/feature-mesh`.
- 2026-09-23 : revue adverse Codex n°9 — un bloc `progress:` dupliqué dont un seul portait `phase` passait pour `spec` : le bloc parent est compté ; `check-features.sh` extrait `progress.phase` par la capacité et bloque l'ambiguïté (`status` et `phase`) ; 34 cas directs, E2E S, cas de gate ajoutés. Les cas 14-16 du flush ré-indexent la fiche `active` avant chaque mutation pour traverser réellement la garde.
- 2026-09-23 : revue adverse Codex n°10 — `has_key` confondait « clé absente » et « fiche illisible » (repli index sur une fiche `done` illisible), et la sentinelle `!ambiguous` entrait en collision avec une valeur utilisateur : remplacement par `feature_frontmatter_key_state` (états 0/1/2/3 par code retour, repli index uniquement en état 1), `feature_frontmatter_scalar` sans sentinelle ; fiche sans frontmatter scellée (flush 17, E2E T) et bloquante dans `check-features.sh` ; motif `st=0; … || st=$?` documenté pour `set -e`.
- 2026-09-23 : revue adverse Codex n°11 — graphies YAML équivalentes non canoniques (`status : done`, `"status": done`, `status:active`, `progress :`, indentation différente) lues par `yq` mais invisibles au parseur, et frontmatter jamais refermé accepté : désormais état 2 (indéterminable, scellé, bloquant dans `check-features.sh`) ; 41 cas directs, flush 18, E2E U. Table des états unique dans Comportement attendu et Contrats ; références résiduelles à l'ancien helper retirées des sections courantes.
- 2026-09-23 : revue adverse Codex n°12 — la détection non canonique ignorait la profondeur (un `status` imbriqué sous `external_refs.ci` rendait la fiche indéterminable) et `check-features.sh` ne bloquait pas un `progress.phase` indéterminable : analyse sensible à la profondeur (clé racine colonne 0, enfant direct à l'indentation du bloc, homonymes plus profonds et blocs scalaires ignorés, tabulation non canonique) ; état 2 bloquant pour `progress.phase`, phase vide validée (warning) ; 46 cas directs, cas de gate ajoutés.
- 2026-09-23 : revue adverse Codex n°13 — le frontmatter doit commencer en ligne 1 (un `---` plus loin n'en ouvre pas), la section Risques ne parle plus de repli pour une graphie non canonique (état 2, jamais de repli) ; 47 cas directs.
- 2026-10-04 (traversée par `quality/review-evidence-gate`, correction après revue croisée) : `_read_yaml_scalar` (`_lib.sh` + miroir jinja) lit une valeur entre guillemets simples ou doubles jusqu'au guillemet fermant (`#` interne préservé, `''` et `\"` déséchappés) et ne retire un commentaire qu'après un espace hors guillemets ; le parseur de frontmatter de la fiche, lui, est inchangé. Lecture des valeurs de `features.vcs_tracked` prouvée identique à l'ancienne implémentation par `tests/unit/test-read-yaml-scalar.sh`. Ligne dans la fiche, worklog scellé.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, correctif des hooks qui dépassent leur délai) : `_lib.sh` (+ jinja) gagne `_detach_background` et `feature_index_refresh_bounded` ; la lecture du frontmatter n'est pas touchée. Contrôles : `test-hook-index-bounded-refresh.sh`, mesure avant/après sur copie de bob-cadrage.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, relecture ciblée) : `_lib.sh` (+ jinja) gagne `feature_index_is_usable` (validation de l'index) ; cette capacité n'est pas touchée. Contrôles : `test-hook-index-bounded-refresh.sh`.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 2) : `_lib.sh` gagne `_read_yaml_map` et `project_config_map` (table YAML en style bloc, sans yq, même précédence que `project_config_list`), pour `knowledge.neighbor_repos` ; lecteurs existants inchangés.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, correction après relecture Codex de la pile v1.21) : `_read_yaml_map` lit aussi une table YAML en style flux, sur une ou plusieurs lignes (`clé: {a: b}`), via une fonction `entry` commune au style bloc ; un commentaire en fin de ligne y est retiré ; une table en flux jamais fermée rend le code 3 avec un message, et `project_config_map` propage ce code (`knowledge.sh` échoue au lieu de lire une table vide). Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec l'ancien lecteur).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, quatrième ronde ciblée après la relecture Codex de la pile v1.21) : `_read_yaml_map` lit le style flux strictement, guillemets compris (virgule, deux-points et accolade entre guillemets restent dans la valeur ; un guillemet n'ouvre une chaîne qu'en début de nom ou de valeur) et refuse avec le code 3, sans écrire de paire, toute forme non comprise : accolade ou crochet imbriqués, texte après l'accolade fermante ou après une chaîne citée, entrée vide, sans nom, sans « : » ou sans valeur. Style bloc inchangé. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec le lecteur de la troisième ronde).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, cinquième ronde ciblée après la relecture Codex de la pile v1.21) : `_read_yaml_map` décode les chaînes citées des deux styles comme YAML (`\"` et `\\` entre guillemets doubles, guillemet simple doublé entre guillemets simples) et refuse aussi en style bloc, avec le code 3 et sans écrire de paire, toute forme non comprise (échappement inconnu, texte après une chaîne citée, entrée sans « : » ou sans valeur, valeur imbriquée ou commençant par un indicateur YAML, entrée plus indentée que la première, clé qui n'est ni une table en bloc ni une table en flux) ; les paires ne sont écrites qu'en fin de lecture. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec le lecteur de la quatrième ronde).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, sixième ronde, grammaire étroite validée par l'utilisateur) : `_read_yaml_map` ne lit plus que le style bloc, une entrée par ligne, par liste blanche (nom simple éventuellement cité ; chemin non cité commençant par une lettre, un chiffre, `.`, `/`, `~` ou `_`, sans guillemet ni barre oblique inverse ; ou chemin cité sans le même guillemet ni barre oblique inverse) ; seule autre forme admise : `{}`. Style en flux et décodage des échappements retirés ; toute autre ligne, nom en double, indentation incohérente ou tabulation rend le code 3 avec la consigne d'écrire une entrée par ligne, sans écrire de paire. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec le lecteur de la cinquième ronde).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, septième ronde) : `_read_yaml_map` refuse avec le code 3 une clé répétée et une clé en bloc sans entrée (seul `{}` vaut table vide) ; `project_config_map` refuse de même un fichier qui mentionne la clé sous une forme non reconnue, au lieu de la croire absente. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec le lecteur de la sixième ronde).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`) : `_read_yaml_map` et `project_config_map`, ajoutés par ce chantier et jamais publiés, sont supprimés : les chemins des dépôts voisins se lisent désormais dans un fichier local, hors YAML. Les entrées précédentes sur ce lecteur sont de l'historique ; `_lib.sh` et son miroir retrouvent leur contenu d'avant le chantier.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : `feature_frontmatter_key_state` et `feature_frontmatter_scalar` sont lus pour `external_refs.knowledge_none` (clé à deux niveaux, échec fermé) ; `_lib.sh` gagne `docs_added_since_baseline`. Contrat des deux lecteurs inchangé.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, quatrième passe) : `.ai/scripts/_lib.sh` touché pour le contrôle de déclaration des règles métier (lectures isolées, commit jugé sur l'index ou sur la baseline) ; sans changement du comportement de cette fiche.
- 2026-12-20 (traversée par `core/aic-review-adverse-ai`, mode contre-avis) : `_lib.sh` gagne `decision_proposal`, `decision_fingerprint` et `decision_review_complete`. Comportement de cette fiche inchangé.
- 2026-12-20 — surface traversée par le lot « boucles qui écrivent » (porteuse : `core/feature-index-cache`) : `_lib.sh` (quatre fonctions de listes : `vcs_pending_paths` de secours, `feature_index_paths_match`, `features_matching_shared_path`, `docs_changed_since_baseline`), dont aucune ne lit d'en-tête. Chaque boucle concernée lit désormais toute son entrée avant d'écrire : avec Bash 3.2, une boucle nourrie par `< <(…)` qui écrit dans un tube pendant que son processus enfant se termine perdait la ligne (« Interrupted system call »). Sortie, ordre et code de retour inchangés (comparés avant et après), autant de processus qu'avant ; cette fiche n'évolue pas. Détail et preuves : historique de `core/feature-index-cache`.
