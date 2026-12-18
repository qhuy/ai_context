# Worklog — core/hooks-sans-sous-processus

> Journal append-only. Ne jamais réécrire l'historique ; ajouter en bas.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/_vcs.sh`, `.ai/scripts/auto-worklog-flush.sh`, `.ai/scripts/build-feature-index.sh`, `.ai/scripts/features-for-path.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
