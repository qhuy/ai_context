# Worklog — core/aic-shell-frontmatter-scalar

## 2026-10-06 — appel CLI partagé pour aic-dev

- `_lib.sh` factorise l'appel en lecture seule et la supervision bornée utilisés par la sonde directe et la revue adverse ; les helpers de frontmatter restent inchangés.
- Couverture portée par `workflow/aic-dev-skill` et les tests de sonde/revue.

## 2026-10-06 — fraîcheur de la bibliothèque shell partagée

- `_lib.sh` reçoit les lecteurs de candidats de revue par niveau pour `workflow/aic-dev-skill` ; les helpers de frontmatter existants restent inchangés.
- Validation portée par `test-debate-config.sh` et la suite unitaire complète.

## 2026-09-22 — Création (revue adverse Codex n°3, lot garde de scellement)

- Helper `feature_frontmatter_scalar` déjà livré dans `_lib.sh` ; cette fiche déclare la capacité `aic-shell/feature-frontmatter-scalar` (fournisseur unique, racine `.ai/scripts`) et relie les consommateurs `workflow/auto-worklog` et `workflow/auto-progress-file-filter` par `depends_on`.
- Validation : `check-features.sh --no-write` (capacités), `check-feature-docs.sh --strict core/aic-shell-frontmatter-scalar`, tests consommateurs (flush cas 10-11, auto-progress E2E F-K).

## 2026-09-23 — Travaux revue adverse Codex n°5
- La règle « guillemet ouvrant … guillemet suivant » coupait `"active" junk` en `active` : remplacée par une reconnaissance stricte du scalaire quoté entier (`re_dq`/`re_sq`), apostrophes doublées dépliées, valeur brute sinon. Cinq cas directs ajoutés (19).

## 2026-09-23 — Travaux revue adverse Codex n°6
- Clé présente mais vide (`status: ""`, `status:`, `  phase:`) : `feature_frontmatter_scalar` rendait vide et les appelants repliaient sur l'index (potentiellement `active`). Ajout de `feature_frontmatter_has_key` ; les hooks ne replient que si la clé est absente. Huit cas directs ajoutés (27). Trace de réutilisation corrigée : divergence explicite avec `extract_scalar_awk`.

## 2026-09-23 — Travaux revue adverse Codex n°7
- Troisième consommateur : `check-features.sh` valide l'enum `status` via la capacité (espaces internes conservés).

## 2026-09-23 — Travaux revue adverse Codex n°8
- Clé dupliquée ⇒ sentinelle `!ambiguous` (cinq cas directs) ; périmètre : trois consommateurs dont `check-features.sh` ; `depends_on` vers `core/feature-index-cache` retiré (renvoi), `core/feature-mesh` dépend désormais de la capacité.

## 2026-09-23 — Travaux revue adverse Codex n°9
- Le bloc parent est compté : deux `progress:` ⇒ `!ambiguous` quel que soit le nombre de `phase` (deux cas directs). `check-features.sh` consomme la capacité pour `progress.phase` aussi.

## 2026-09-23 — Travaux revue adverse Codex n°10
- `feature_frontmatter_has_key` et la sentinelle `!ambiguous` remplacés par `feature_frontmatter_key_state` (états 0/1/2/3 par code retour) ; `feature_frontmatter_scalar` renvoie le même code et n'imprime qu'en état 0 ; fichier illisible ou sans frontmatter ⇒ état 2.

## 2026-09-23 — Travaux revue adverse Codex n°11
- Graphie canonique exigée et frontmatter refermé exigé : `status : done`, `"status": done`, `status:active`, `progress :`, indentation différente ou `---` unique ⇒ état 2 (sept cas directs) ; une clé préfixée (`status_note`) n'est pas confondue.

## 2026-09-23 — Travaux revue adverse Codex n°12
- Analyse sensible à la profondeur : `external_refs.ci.status`, `progress.history.phase` et le contenu d'un bloc scalaire n'affectent plus l'état de la clé cible ; tabulation ⇒ état 2 (cinq cas directs). `check-features.sh` bloque l'état 2 de `progress.phase`.

## 2026-09-23 — Travaux revue adverse Codex n°13
- Frontmatter exigé en ligne 1 (un `---` plus loin n'en ouvre pas : état 2) ; section Risques alignée sur « état 2, aucun repli » (un cas direct).

## 2026-09-23 14:21 — DONE

### Evidence
- Syntaxe : `bash -n .ai/scripts/_lib.sh` ✅
- Tests : `bash tests/unit/test-feature-frontmatter-scalar.sh` ✅ (47 cas) ; `bash tests/unit/test-auto-worklog-flush.sh` ✅ (18 cas) ; `bash tests/unit/test-auto-progress-filter.sh` ✅ (45 cas)
- Capacités : `bash .ai/scripts/check-features.sh --no-write` ✅ (utility-capabilities : 1 fournisseur contrôlé, racine `.ai/scripts`)
- Doc : `bash .ai/scripts/check-feature-docs.sh --strict core/aic-shell-frontmatter-scalar` ✅ ; miroir `template/.ai/scripts/_lib.sh.jinja` : ajouts identiques (`diff`)
- Recherche par intention : `features-search.sh statut réel fiche frontmatter` → cette fiche (4/4 termes) ✅ ; rattachement du test : `features-for-path.sh tests/unit/test-feature-frontmatter-scalar.sh` → `core/feature-index-cache` ✅

### Résumé livré
- `feature_frontmatter_scalar <fiche> <clé>` et `feature_frontmatter_key_state <fiche> <clé>` dans `_lib.sh` : lecture bornée au frontmatter refermé, graphie canonique exigée, scalaire quoté entier ou valeur brute, états 0/1/2/3 par code retour (clé vide = état 0, absente = 1, indéterminable = 2, dupliquée = 3).
- Capacité `aic-shell/feature-frontmatter-scalar` déclarée (fournisseur unique), consommée par `auto-worklog-flush.sh` et `auto-progress.sh` (`depends_on` posés).

### Commit suggéré
`feat(workflow): garde de scellement des worklogs done dans les hooks auto-worklog et auto-progress`

## 2026-10-04 — couverture incidente (workflow/aic-dev-skill)

`_lib.sh` gagne `project_config_scalar` et `debate_max_turns` (lecture de clés project-owned avec surcharge d'environnement), à côté de `_read_yaml_scalar`. Le lecteur de frontmatter (`feature_frontmatter_scalar`, `feature_frontmatter_key_state`) et ses invariants ne changent pas. Détail : `workflow/aic-dev-skill`.

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

`_lib.sh` gagne `feature_doc_requires` (lecture de `doc.requires.<flag>`, extraite de `check-feature-docs.sh`, comportement identique) et `project_config_list` ; `feature_frontmatter_scalar` est lu par `review-level.sh` pour `type:`. Aucun changement de contrat de `feature_frontmatter_scalar`.

## 2026-10-04 — révision aic-dev : préconditions et non-régression (feature voisine)
- `workflow/aic-dev-skill` : `_lib.sh` : ajout de `repo_code_presence` et des défauts partagés du périmètre coverage (`_COVERAGE_DEFAULT_*`) ; `debate_grid_version` passe à 3 par défaut. Lecture de frontmatter inchangée.

## 2026-10-05 — aic-dev : ronde de correction dans la même discussion (feature voisine)
- `workflow/aic-dev-skill` : `_lib.sh` : ajout de `debate_max_iterations` (plafond par discussion, défaut 8, illisible ⇒ code 1). Lecture de frontmatter inchangée.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/_lib.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-29 — traversée par les contrôles de livraison découpés en parts

- `_lib.sh` reçoit trois fonctions nouvelles ; `feature_frontmatter_scalar` et `feature_frontmatter_key_state` ne changent pas. `check-features.sh` lit l'état d'une clé par le code retour de `feature_frontmatter_scalar`, sans appeler d'abord `feature_frontmatter_key_state`. Preuves et mesures : `core/hooks-sans-sous-processus`, 2026-12-29.
