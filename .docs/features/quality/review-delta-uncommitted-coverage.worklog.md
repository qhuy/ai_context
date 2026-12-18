# Worklog — quality/review-delta-uncommitted-coverage

## 2026-05-06 22:55 — création
- Feature créée en draft suite au cross-check Claude/Codex (4 rounds) sur `workflow/intentional-skills`.
- Scope : quality.
- Intent initial : sécuriser la review pre-commit en couvrant le delta uncommitted (working tree + staged).
- Bug confirmé en local : `bash .ai/scripts/review-delta.sh` retourne 1 fichier en comparant `HEAD~1..HEAD` alors que `git status --short` montre 30+ fichiers uncommitted. Conséquence : `aic.sh review` peut bénir un commit dont le delta réel n'a pas été analysé.
- Blast radius : `aic.sh review` (CLI consommatrice). Aucun hook ne dépend du script. Le fixer ne casse rien d'autre.
- Décision Phase 2 : positionnée en #1 selon convergence Claude/Codex round 2 (egress > injection sur faux feu vert), avant `quality/features-for-path-ranking-and-matcher-correctness`.
- Approche par défaut envisagée : étendre `review-delta.sh` pour couvrir `HEAD..working tree` avec sections committed/uncommitted séparées dans la sortie.
- Next : à reprendre dans un turn dédié pour passer en `status: active`, lire le code complet de `review-delta.sh`, arbitrer A vs B, implémenter, ajouter test reproductible.

## 2026-05-07 — cross-check Codex pre-implémentation
- Avant de coder, Codex challengé sur 5 choix d'implémentation. 4 corrections actées :
  1. **Approche A confirmée** + compat parsabilité stricte (section uncommitted s'ajoute en suffixe, format committed inchangé, `--committed-only` restaure l'ancien comportement).
  2. **Source de vérité uncommitted** = `git status --short --untracked-files=all`. Pas `git diff HEAD` qui rate les untracked.
  3. **Libellé section** : « Delta committed reference », pas « Delta committed (HEAD~1..HEAD) ». Ne pas figer la base comme contrat.
  4. **Features impactées** : garder `features_matching_path` direct (déjà utilisé). Pas de migration vers `features-for-path.sh` dans ce scope (évite mélange Phase 2 #1 + #2). Mode best-effort, warning sans fail hard.
  5. **Tests** : unit-test dédié `tests/unit/test-review-delta-uncommitted.sh`, 5 cas (tracked modifié, staged, untracked, deletion, `--committed-only`).
- Fiche mise à jour : phase=implement, step et resume_hint alignés. Décisions tranchées remplacent les questions ouvertes. Comportement attendu, Contrats, Validation, Risques reformulés.
- Next : implémenter dans un turn dédié (ce turn ou le suivant), avec code dans `review-delta.sh` et test dans `tests/unit/`.

## 2026-05-07 — implémentation livrée
- Fonction `collect_uncommitted_paths` extraite dans `.ai/scripts/_lib.sh` (réutilisable + testable, parité template).
- `review-delta.sh` étendu :
  - Flag `--committed-only` (compat ascendante stricte).
  - Variable `include_uncommitted` qui contrôle la section ajoutée.
  - Section « Delta committed reference » regroupe l'ancien rapport sous des sous-titres `####`.
  - Nouvelle section « Delta uncommitted (working tree + index + untracked) » avec source `git status --short --untracked-files=all`, fichiers uncommitted, features directes (best-effort), features liées (best-effort).
  - Pas de fail hard sur matcher dans ce scope (best-effort confirmé).
- Parité template appliquée : `_lib.sh.jinja` et `review-delta.sh.jinja`. `check-dogfood-drift` PASS.
- Test unit `tests/unit/test-review-delta-uncommitted.sh` créé. 6 cas testés :
  1. tracked modifié non commité visible
  2. fichier staged visible
  3. fichier untracked visible
  4. fichier supprimé visible avec son chemin
  5. rename → chemin nouveau retourné
  6. `--committed-only` n'affiche pas la section uncommitted
- Validation : check-shims, check-features, check-dogfood-drift, smoke-test, test-unit ALL PASS.
- Cross-touch : freshness ajoutées sur core/dogfood-runtime-sync, core/feature-index-cache, core/template-engine, quality/pr-report.
- Phase bumpée implement → review. Prêt à commit `feat(quality): couvrir le delta uncommitted dans review-delta.sh`.

## 2026-05-06 23:57 — auto
- Fichiers modifiés :
  - .ai/scripts/review-delta.sh

## 2026-05-07 — corrections post-review Codex (3 findings)
- Codex post-review du commit `c2f6146` : 3 findings sérieux + 2 corrections actées.

**Finding 1 — parsing `git status --short` trop fragile**
- `${line:3}` cassait sur paths quotés (espaces, fichiers nommés `a -> b.txt`).
- Fix : `collect_uncommitted_paths` réécrit avec `git status --porcelain=v1 -z --untracked-files=all`. Format NUL-terminé, paths non quotés. Gestion explicite des renames/copies (R/C en X) qui ont 2 records consécutifs (`new\0old\0`) — on retourne `new` et on consomme `old` via lookahead.
- Tests : 2 cas ajoutés au test unit (cas 6 path contenant ` -> ` ; cas 6b path avec espaces). Tous PASS.

**Finding 2 — compat parsabilité pas stricte (heading downgrade)**
- Le commit `c2f6146` avait introduit `### Delta committed reference` et descendu `### Fichiers` → `#### Fichiers`. Rupture de compat heading.
- Fix : retour aux `###` originaux. Section `### Delta uncommitted` placée **après** `### Checks recommandés` (suffixe). Une ligne metadata « Section _Delta uncommitted_ ajoutée en suffixe » indique la présence de la section. Avec `--committed-only`, sortie byte-identique à l'ancien format.

**Finding 3 — test cas 6 (devenu cas 7) pouvait passer sur script cassé**
- L'ancien test grep-ait l'absence de `Delta uncommitted` sans vérifier le code retour. Si `review-delta.sh` échouait (exit ≠ 0) et sortait vide, le grep échouait → test passait à tort.
- Fix : capture du code retour via `if ! output=$(bash ...)`. Faux positif éliminé. Vérification additionnelle de la présence du titre `## Review Delta` pour s'assurer qu'on a bien un rapport, pas une sortie vide.

**Corrections actées**
- Texte « warning si matcher incertain » retiré des Décisions/Risques : aucun warning n'est émis dans #1, à reformuler explicitement quand Phase 2 #2 livre.
- Phase de `quality/features-for-path-ranking-and-matcher-correctness` remise à `spec` (faux positif auto-progress lors du commit `c2f6146`).

**Validation**
- 8 cas PASS dans `tests/unit/test-review-delta-uncommitted.sh` (5 originaux + rename + path tricky + path avec espaces + cas 7 avec capture exit code).
- check-features, check-dogfood-drift PASS.

## 2026-05-07 00:06 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - .ai/scripts/review-delta.sh
  - template/.ai/scripts/_lib.sh.jinja
  - template/.ai/scripts/review-delta.sh.jinja
  - tests/unit/test-review-delta-uncommitted.sh

## 2026-05-07 00:11 — auto
- Fichiers modifiés :
  - .ai/scripts/review-delta.sh
  - template/.ai/scripts/review-delta.sh.jinja

## 2026-05-07 — freshness
- Impact indirect : `_lib.sh::path_matches_touch` refactoré (regex path-aware) bénéficie
  à `review-delta.sh` qui utilise `features_matching_path`. Le matcher est maintenant
  correct sur globs multi-niveaux.
- Aucun changement sur `review-delta.sh` lui-même.
- Validation : test-review-delta-uncommitted (8 cas) PASS, smoke-test PASS.

## 2026-05-07 01:00 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : `review-delta.sh` et `_lib.sh` remplacent la source Git directe par le provider VCS. La section historique `uncommitted` devient `local changes` et reste couverte par les tests existants.
- Validation portée par `core/vcs-provider-abstraction` : `test-review-delta-uncommitted.sh` PASS.

## 2026-05-07 01:10 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja

## 2026-05-07 01:16 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja

## 2026-05-07 17:33 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja

## 2026-05-07 18:04 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
## 2026-05-12 — impact partagé contrat lock index

- Fichiers/surfaces : `.ai/scripts/_lib.sh`, `template/.ai/scripts/_lib.sh.jinja`.
- Contexte : `quality/index-lock-contract` modifie uniquement le helper `with_index_lock` partage.
- Impact : aucun changement du calcul de delta ; le helper commun ne lance plus de commande protegee sans verrou apres timeout.
- Validation portée par `quality/index-lock-contract`.

## 2026-05-14 — impact read-only-checks-contract

- `review-delta.sh` ne reconstruit plus `.ai/.feature-index.json` implicitement.
- Le rapport utilise un index temporaire hors repo ; les sections committed/uncommitted et la compat `--committed-only` restent inchangées.
- Validation : `test-review-delta-uncommitted.sh` PASS, `test-review-delta-shared.sh` PASS, test no-write ciblé PASS.

## 2026-06-01 14:22 — auto
- Fichiers modifiés :
  - .ai/scripts/review-delta.sh
  - template/.ai/scripts/review-delta.sh.jinja

## 2026-06-01 22:47 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja

## 2026-06-25 12:34 — auto
- Fichiers modifiés :
  - template/.ai/scripts/_lib.sh.jinja

## 2026-06-26 11:17 — auto
- Fichiers modifiés :
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja

## 2026-07-03 — done
- Intent : clôturer `quality/review-delta-uncommitted-coverage` après livraison historique et généralisation provider VCS.
- Fichiers/surfaces : `.docs/features/quality/review-delta-uncommitted-coverage.md`, `.docs/features/quality/review-delta-uncommitted-coverage.worklog.md`.
- Décision : statut `done` ; le contrat se lit maintenant comme `Delta local changes`, tout en conservant le backend Git robuste `porcelain=v1 -z`.
- Validation : `bash tests/unit/test-review-delta-uncommitted.sh` PASS (8 cas), gate feature/docs/freshness à relancer avant commit.
- Next : aucune action immédiate.

## 2026-07-07 — couverture incidente audit
- `_lib.sh` touché pour matcher/scoring `touches:`. Aucun changement du calcul de delta uncommitted.
- Validation prévue : `test-review-delta-uncommitted` dans la suite unitaires/finale si relancée ; freshness trace seulement.

## 2026-08-25 — HANDOFF depuis core/vcs-provider-abstraction

- `review-delta.sh` capture désormais la liste TFVC avant ses boucles afin que
  l'indisponibilité du provider reste une erreur catastrophique, jamais un delta
  local vide. L'extraction Git NUL-terminée et le format des sections ne changent pas.
- Validation portée par `core/vcs-provider-abstraction` :
  `test-review-delta-uncommitted` et E2E TFVC PASS.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/review-delta.sh`, `template/.ai/scripts/review-delta.sh.jinja`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
