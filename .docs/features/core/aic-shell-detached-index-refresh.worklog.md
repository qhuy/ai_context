# Worklog — core/aic-shell-detached-index-refresh

## 2026-11-01 — création du contrat de capacité

- Fiche créée pour déclarer `_detach_background` et `feature_index_refresh_bounded` (revue adverse Codex). Code livré avec `core/feature-index-cache` (correctif des hooks qui dépassent leur délai).
- Validation : `tests/unit/test-hook-index-bounded-refresh.sh`, `check-features.sh --no-write`.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/_lib.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-28 — verrou par fichier (`quality/index-lock-contract`)

- Le travail détaché note son pid avec `set -C` et se retire si un autre l'a déjà noté.

## 2026-12-29 — traversée par les contrôles de livraison découpés en parts

- `_lib.sh` reçoit trois fonctions nouvelles (`_aic_jobs_to`, `_aic_parallel_lines`, `_aic_parallel_stop`) ; aucune fonction existante n'est modifiée. Preuves et mesures : `core/hooks-sans-sous-processus`, 2026-12-29.
