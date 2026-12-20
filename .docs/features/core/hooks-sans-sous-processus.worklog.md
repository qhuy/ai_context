# Worklog — core/hooks-sans-sous-processus

> Journal append-only. Ne jamais réécrire l'historique ; ajouter en bas.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/_vcs.sh`, `.ai/scripts/auto-worklog-flush.sh`, `.ai/scripts/build-feature-index.sh`, `.ai/scripts/features-for-path.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-20 — traversée par le lot « tests intermittents »

- `build-feature-index.sh` (et son miroir) lit toute la liste des fiches avant de l'écrire vers `sort` : sous Bash 3.2, l'écrivain qui avait un enfant en cours de fin voyait son écriture refusée (« Interrupted system call »). Un sous-processus de moins par construction ; les hooks ne sont pas touchés. Preuve et mesures : ligne du 2026-12-20 dans `core/feature-index-cache`.
- `find_feature_docs` (`_lib.sh`) : `find` en amont d'un tube au lieu d'une substitution de processus, même nombre de processus ; aucune fiche perdue sous charge. Durée mesurée 16,6 → 17,4 ms par appel.

## 2026-12-20 — traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC

- `_vcs.sh` : `_vcs_tf_status_output` relit le relevé déjà obtenu (`AI_CONTEXT_TFVC_STATUS_FILE`) et le journal de la barrière est retiré des changements en attente ; aucun sous-processus ajouté aux chemins des hooks rapides.
