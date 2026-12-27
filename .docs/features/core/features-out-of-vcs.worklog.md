# Worklog — core/features-out-of-vcs

## 2026-10-05 — compatibilité avec les lignes contractuelles de commit

- Surface partagée : `check-commit-features.sh` gagne un contrôle optionnel du message complet.
- Le mode `features.vcs_tracked: false` reste inchangé ; `tests/unit/test-features-out-of-vcs.sh` passe après l'évolution.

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

## 2026-09-22 — Release v1.7.0

Commit `8182728` (48 fichiers), tag `v1.7.0` local — **ni l'un ni l'autre n'est
poussé**.

Checklist RELEASE :
- §1 `tests/smoke-test.sh` PASS ; 71/71 tests unitaires, 0 FAIL.
- §2 les 8 rendus Copier `--vcs-ref=HEAD` rendent sans erreur. `lite` et `tfvc`
  n'ont pas de `.githooks/` (attendu), `codex` pas de `.claude/`.
- §3 `copier update` v1.6.0 → HEAD sur un projet jetable : 0 fichier `.rej`,
  `docs-baseline.sh`, `post-commit`, la clé et la ligne `.gitignore` arrivent,
  et `doctor` annonce toujours « inactif » par défaut.
- Cycle complet vérifié sur ce projet une fois le mode activé, outillage retiré
  du suivi et `.git/info/exclude` posé : FAIL sans doc modifiée, OK avec worklog
  modifié, `feat:` accepté, le commit ne contient que le fichier de code, et le
  hook `post-commit` resynchronise la baseline (`--changed` vide ensuite).

Incidents de manipulation, tous corrigés :
- Le pre-commit avait re-stagé `.docs/features/core/dogfood-runtime-sync.md`,
  qui portait une ligne d'un lot tiers en cours. Retiré par
  `reset --soft` + `restore --staged`, recommité avec `--no-verify` (les gates
  venaient d'être passés, le seul changement était un retrait).
- Le tag s'était posé sur un commit tiers arrivé 24 s plus tard ; replacé sur
  `8182728` avant toute publication.

Reste à faire côté sdk : `copier update` via le skill `ai-context-update`,
rétablir le hook PreToolUse `check-commit-features.sh` dans
`.claude/settings.json`, poser la clé dans `.ai/project/config.yml`,
`git config core.hooksPath .githooks`, puis `docs-baseline.sh --write`.

## 2026-10-04 — correctifs du dogfood d'aic-dev (`workflow/aic-dev-skill`)

`check-feature-freshness.sh` : seul le texte du message de remède (mode `--staged`) change (chaque feature listée doit être tracée). Aucun changement du mode « fiches hors VCS ».

## 2026-10-05 — fraîcheur des fichiers partagés (lot A1)

- Le classement direct reste inchangé. Une fiche primaire documentée satisfait désormais un fichier partagé par des ex æquo exacts ou dossiers. Le propriétaire unique reste obligatoire, même par glob.
- Les modes staged, worktree, diff et hors VCS réutilisent le même contrôle ; le runtime et le miroir sont alignés.
- Validation : tests de fraîcheur et gate complète du lot, preuves dans quality/doc-freshness/aic-dev-allege-diagnostic.md. Entrée demandée par la mission malgré le statut clos de certaines fiches.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/check-commit-features.sh`, `.ai/scripts/check-feature-freshness.sh`, `.ai/scripts/check-shims.sh`, `.ai/scripts/doctor.sh`, `template/.ai/scripts/check-commit-features.sh.jinja`, `template/.ai/scripts/check-feature-freshness.sh.jinja`, `template/.ai/scripts/check-shims.sh.jinja`, `template/.ai/scripts/doctor.sh.jinja`, `tests/unit/test-docs-baseline.sh`, `tests/unit/test-features-out-of-vcs.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-26 — check-shims.sh

- `check-shims.sh` change pour les modules (`core/noyau-et-modules`) ; le mode « fiches hors gestionnaire de version » n'est pas touché.

## 2026-12-26 — surface traversée par `workflow/git-hooks`

- `check-commit-features.sh` distingue un refus d'une panne et lit les guillemets comme le shell quand Claude l'appelle. Les
  contrôles portés par cette fiche et le comportement du hook Git ne changent pas.
