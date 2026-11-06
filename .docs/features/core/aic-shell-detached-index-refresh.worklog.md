# Worklog — core/aic-shell-detached-index-refresh

## 2026-11-01 — création du contrat de capacité

- Fiche créée pour déclarer `_detach_background` et `feature_index_refresh_bounded` (revue adverse Codex). Code livré avec `core/feature-index-cache` (correctif des hooks qui dépassent leur délai).
- Validation : `tests/unit/test-hook-index-bounded-refresh.sh`, `check-features.sh --no-write`.
