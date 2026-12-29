# Worklog — core/aic-shell-review-evidence-deposit

## 2026-12-20 — création

- `review_roots`, `deposit_review_text` et la garde du dossier `review/` étaient livrées dans `adverse-review.sh` sans
  fournisseur déclaré : la seconde relecture croisée du lot l'a bloqué (constat N1).
- Déclaration de la capacité et `depends_on` chez le consommateur `core/aic-review-adverse-ai`. `adverse-review.sh`
  reste revendiqué aussi par `core/aic-review-adverse-ai` et `core/dogfood-runtime-sync` : aucune couverture retirée.

## 2026-12-22 — registre des relectures (lot 1)

- Décision du mainteneur, transmise par le pilote : « Arrêter les raccourcis ». Lot 1 : le déposant écrit le registre,
  sans effet sur aucun contrôle ; lot 2, plus tard, le contrôle le lit en mode « signale ».
- `adverse-review.sh` (et son miroir) : après une preuve de delta écrite, une ligne ajoutée au registre ; avertissement
  distinct sur la sortie d'erreur en cas d'échec ; ligne `ADVERSE_REVIEW:` inchangée. Rien sur repli ni sur contre-avis.
- `_lib.sh` (et son miroir) : `review_registry_file` et `review_evidence_decisive_fingerprint`.
- Tests écrits d'abord : 23 vérifications rouges sur le script de départ, vertes ensuite (303 au total), plus la garde
  sur le registre réel du poste.
- Constat : `tests/unit/test-check-review-evidence.sh` (quality) et `tests/unit/test-aic-dev-export-evidence.sh`
  (workflow) lancent `adverse-review.sh --out` sans isoler le registre ; mesuré : deux lignes par passage. Question
  remontée au pilote avant la relecture.
- Garde du test corrigée sur relecture du pilote : la première version comparait la taille du vrai registre du poste
  avant et après le test, ce qui donnait un faux rouge quand un autre test ou chantier écrivait au même moment. Le test
  pose désormais un `XDG_STATE_HOME` jetable en plus du registre jetable, et vérifie que l'emplacement par défaut n'a
  jamais été créé. Preuve : un scénario fautif injecté le temps d'une exécution rend la garde rouge (1 échec), le
  test propre est vert.

## HANDOFF — core -> quality

- Feature source : `core/aic-shell-review-evidence-deposit`.
- Feature cible : `quality/review-evidence-gate` (lot 2).
- Status : registre écrit par le déposant ; aucun contrôle ne le lit.
- Contrat à consommer : une ligne par preuve, champs séparés par des tabulations,
  `v1<TAB><date UTC><TAB>delta=sha256:…<TAB>preuve=sha256:…<TAB>verdict=…<TAB>reviewer=…<TAB>crossed=…<TAB>level=…`.
  Emplacement : `review_registry_file` (`_lib.sh`). Empreinte à comparer : `review_evidence_decisive_fingerprint
  <preuve>` (`_lib.sh`) sur la preuve qui décide, égale au champ `preuve=` d'une ligne de même `delta=`.
- Travail restant : `check-review-evidence.sh` et la barrière signalent une preuve `source: adverse-review` nouvelle dans
  le changement contrôlé sans ligne correspondante ; jamais de refus avant l'essai ; preuves déjà versionnées, preuves
  `ai-debate` et `session`, et contrôle sur un autre poste : « non attestée ici », pas un refus. Ajouter `depends_on`
  vers cette fiche.
- Isolement des tests restant à faire dans le lot 2 : `tests/unit/test-check-review-evidence.sh` (vers la ligne 364,
  périmètre quality) et `tests/unit/test-aic-dev-export-evidence.sh` (vers la ligne 188, périmètre workflow) lancent
  `adverse-review.sh --out` sans poser `AI_CONTEXT_REVIEW_REGISTRY`. Tant que le lot 2 n'est pas livré, chacun écrit
  une ligne dans le registre par défaut du poste à chaque passage. Piste : le lanceur `tests/run-unit-tests.sh`
  (quality) ou chacun des deux tests pose un registre et un `XDG_STATE_HOME` jetables.
- Risques : faux relecteur ou ligne ajoutée à la main (limite acceptée) ; registre absent sur un autre poste.
- Validation attendue : tests du contrôle avec un registre jetable (`AI_CONTEXT_REVIEW_REGISTRY`).

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- `adverse-review.sh` calcule ses empreintes sans exiger `shasum`, absent de Git Bash.

## 2026-12-29 — traversée par les contrôles de livraison découpés en parts

- `_lib.sh` reçoit trois fonctions nouvelles (`_aic_jobs_to`, `_aic_parallel_lines`, `_aic_parallel_stop`) ; aucune fonction existante n'est modifiée. Preuves et mesures : `core/hooks-sans-sous-processus`, 2026-12-29.
