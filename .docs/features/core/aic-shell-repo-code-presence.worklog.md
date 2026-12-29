# Worklog — core/aic-shell-repo-code-presence

## 2026-10-06 — appel CLI partagé pour aic-dev

- `_lib.sh` factorise l'appel en lecture seule et la supervision bornée utilisés par la sonde directe et la revue adverse ; la détection de code du dépôt reste inchangée.
- Couverture portée par `workflow/aic-dev-skill` et les tests de sonde/revue.

## 2026-10-06 — fraîcheur de la bibliothèque shell partagée

- `_lib.sh` reçoit les lecteurs de candidats de revue par niveau pour `workflow/aic-dev-skill` ; la détection de code du dépôt reste inchangée.
- Validation portée par `test-debate-config.sh` et la suite unitaire complète.

## 2026-10-04 — création
- Capacité créée pour `workflow/aic-dev-skill` (précondition 8, cas D de non-régression) ; recherche de
  réutilisation et critère mesuré consignés dans la fiche (Décisions).
- Passe adverse Codex 1 : chemins non ASCII échappés par `git ls-files` sans `-z` ⇒ lecture en `-z`.
- Passe adverse Codex 2 : chemin contenant un saut de ligne découpé ⇒ `unknown` ; trace de réutilisation
  exigée par `.ai/review/common.md` ⇒ cette fiche de capacité.
- Troisième passe adverse Codex (`blocked`, un constat prouvé) : un fichier caché à la racine
  (`.application.py`) était traité comme un dossier d'outillage. L'exclusion porte désormais sur les
  chemins sous un dossier caché de premier niveau seulement ; test ajouté.

## 2026-10-05 — aic-dev : ronde de correction dans la même discussion (feature voisine)
- `workflow/aic-dev-skill` : `_lib.sh` : ajout de `debate_max_iterations` à côté des lectures `debate_*`. `repo_code_presence` inchangé.

## 2026-11-24 — `_lib.sh` : lecture de l'option de chantier autonome (surface traversée)

- `_lib.sh` et son gabarit reçoivent `_dev_unattended_label` (déplacée depuis `aic.sh`) et `dev_unattended_on` : seule lecture de `AI_CONTEXT_DEV_UNATTENDED`, désormais partagée par `aic.sh`, `dev-batch.sh` et `check-review-evidence.sh`. Aucune fonction existante modifiée. Référence : [workflow/aic-dev-chantier-autonome](../workflow/aic-dev-chantier-autonome.md) (lot 5) ; cette fiche n'évolue pas.

## 2026-11-27 — traversée par workflow/knowledge-business-rule-links

- `_read_yaml_map` lit aussi une table YAML en style flux, sur une ou plusieurs lignes (`clé: {a: b}`), via une fonction `entry` commune au style bloc ; un commentaire en fin de ligne y est retiré ; une table en flux jamais fermée rend le code 3 avec un message, et `project_config_map` propage ce code (`knowledge.sh` échoue au lieu de lire une table vide). Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec l'ancien lecteur). Capacité de présence du code non touchée.

## 2026-11-27 — traversée par workflow/knowledge-business-rule-links (quatrième ronde ciblée)

- `_read_yaml_map` : lecture stricte du style flux, guillemets compris ; toute forme non comprise est refusée avec le code 3 au lieu d'être découpée au mieux. Style bloc et détection de code inchangés.
- Cinquième ronde ciblée : `_read_yaml_map` décode les chaînes citées comme YAML (`\"`, `\\`, guillemet simple doublé) et refuse aussi en style bloc toute forme non comprise (code 3, aucune paire écrite).
- Sixième ronde : `_read_yaml_map` ne lit plus que le style bloc, une entrée par ligne, par liste blanche ; style en flux retiré ; toute forme non reconnue rend le code 3 sans écrire de paire.
- Septième ronde : `_read_yaml_map` refuse la clé répétée et la clé sans entrée ; `project_config_map` refuse la clé écrite sous une forme non lue.
- Chemins des dépôts voisins sortis du YAML : `_read_yaml_map` et `project_config_map` supprimés de `_lib.sh`.

## 2026-11-30 — Changement collatéral dans `_lib.sh`

- Ajout du helper `feature_doc_level` (HANDOFF depuis `quality/review-depth-by-risk`) ; aucune fonction de cette fiche modifiée.

## 2026-11-30 — Changement collatéral dans `_lib.sh` (plancher Sonnet)

- Candidat par défaut `debate.review_trivial` : `claude|haiku|low` devient `claude|sonnet|low` (`workflow/aic-dev-skill`) ; aucune fonction de cette fiche modifiée.

## 2026-12-16 10:45 — DONE

### Evidence
- Build : `bash tests/smoke-test.sh` ✅ (rendus du gabarit)
- Tests : `tests/unit/test-check-baseline-regression.sh`, rejoué par la suite complète exigée avant le commit de clôture
- Revue du delta : `aic-shell-repo-code-presence/review/2026-12-16-268e75af.md` (codex, go avec réserves ; les deux contrôles que son bac à sable n'a pas pu lancer sont verts hors bac à sable)
- Non-régression : la clôture n'est commitée que sur `BASELINE: ok`

### Résumé livré
- Détection de la présence de code dans un dépôt, exposée par le champ `code=` de `check-baseline-regression.sh`.

### Commit suggéré
docs(core): clôturer la fiche aic-shell-repo-code-presence

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/_lib.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-29 — traversée par les contrôles de livraison découpés en parts

- `_lib.sh` reçoit trois fonctions nouvelles (`_aic_jobs_to`, `_aic_parallel_lines`, `_aic_parallel_stop`) ; aucune fonction existante n'est modifiée. Preuves et mesures : `core/hooks-sans-sous-processus`, 2026-12-29.
