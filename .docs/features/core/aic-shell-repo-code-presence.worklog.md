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
