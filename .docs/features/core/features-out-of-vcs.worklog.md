# Worklog — core/features-out-of-vcs

## 2026-09-22 — Cadrage et arbitrage du critère « modifié »

Constat d'entrée : sonde du 2026-09-22 sur `fan-xp/sdk` (v1.6.0), fiche
`back/probe-auth` + worklog écrits, `ZzProbe.php` stagé → les trois gates
échouent. Cause unique : `staged_has_doc_for_feature`
(`.ai/scripts/check-feature-freshness.sh:112`) et le bloc `feat:` de
`check-commit-features.sh:110-165` cherchent la doc dans une liste de chemins
produite par `git` (`vcs_staged_paths`, `vcs_pending_paths`).

Point de conception à trancher : comment dire « doc modifiée depuis le dernier
commit » quand la doc n'est jamais commitée.

**Piste retenue : A — baseline de hachage** (`.ai/.docs-baseline.json`,
resynchronisée par un hook `post-commit`).

**Piste B (mtime doc ≥ mtime code) écartée**, et pas seulement pour sa
sensibilité aux checkouts : elle rend le gate **définitivement muet**. Après un
premier tour où la fiche est écrite, son mtime reste supérieur à celui du code
pour tous les tours suivants ; plus aucun édit de code ne peut alors déclencher
l'obligation, alors que c'est précisément la raison d'être du gate. La baseline
n'a pas ce défaut : après chaque commit elle est resynchronisée, donc l'état
repart « propre » et le tour suivant doit à nouveau documenter.

Corollaire assumé : baseline absente ⇒ les docs sont considérées **non
modifiées** (gate mordant) et un avertissement nomme le remède
(`docs-baseline.sh --write`). L'inverse (tout considérer comme modifié)
désarmerait le gate silencieusement sur une installation neuve.

## 2026-09-22 — Implémentation et vérifications

Livré :
- `_lib.sh` : `_read_yaml_scalar`, `features_vcs_tracked`, `_file_sha256`,
  `feature_docs_on_disk`, `docs_changed_since_baseline`,
  `docs_baseline_missing_hint`. Parseur awk plutôt que `read_config`/`yq` :
  sans `yq`, `read_config` retomberait silencieusement sur le fallback `true` et
  le mode serait ignoré sans le dire.
- `docs-baseline.sh` (`--write` / `--changed` / `--status`) et
  `.githooks/post-commit`.
- Point d'injection unique côté freshness : `staged_has_doc_for_feature`, que
  `--staged`, `--worktree` et `--base/--head` consultent tous les trois.

Vérifications exécutées :
- `tests/unit/*.sh` : 71/71 PASS, 0 FAIL (aucun test existant modifié).
- `bash tests/smoke-test.sh` : PASS.
- `bash .ai/scripts/check-dogfood-drift.sh` : runtime aligné sur le rendu.
- 8 rendus Copier (standard, lite, strict, docs, en, codex, tfvc, fullstack)
  sans erreur Jinja/YAML.

Points constatés à l'exécution, non supposés :
- Le pre-commit reste **silencieux** sur une doc exclue : `git status
  --porcelain -- "$path"` rend vide pour un fichier ignoré, donc `restage()`
  sort avant le `git add`. Vérifié sur un dépôt jetable avec
  `.git/info/exclude` — le commit ne contient que le fichier de code.
- `auto-worklog-flush.sh` écrit le worklog sur disque (`>> "$worklog"`), sans
  git : son empreinte change, donc le nouveau critère le voit. Point (d) du
  cadrage satisfait par construction, sans modification.
- `review-delta.sh`, `pr-report.sh` et `adverse-review.sh` listent le delta via
  le provider VCS : en mode hors VCS les fiches n'apparaissent pas dans leurs
  rapports. Ce sont des rapports, pas des gates — laissé en l'état, documenté
  en limite connue.
- Profils `lite` et `tfvc` : pas de `.githooks/` dans le rendu, donc pas de
  `post-commit` — baseline à resynchroniser autrement. Documenté.
- `copier copy .` depuis ce dépôt exporte HEAD, pas l'arbre de travail : les
  rendus de validation d'un lot non commité doivent partir d'une copie sans
  `.git` (c'est ce que fait déjà `check-dogfood-drift.sh`).
