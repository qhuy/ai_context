# Worklog — quality/cycle-detection


## 2026-04-28 11:23 — auto
- Fichiers modifiés :
  - template/.ai/scripts/check-features.sh.jinja

## 2026-06-25 12:34 — auto
- Fichiers modifiés :
  - template/.ai/scripts/check-features.sh.jinja

## 2026-06-29 — couverture incidente (C2b : reconciliation id schema/checker)
- Surface partagee touchee (check-features.sh via .ai/** ou touches:, ou tests/unit/**). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-06-29 — reclassage Signal A check-features
- `template/.ai/scripts/check-features.sh.jinja` passe de `touches:` direct à `touches_shared:` : la détection de cycles reste liée en review sans bloquer la fraîcheur documentaire à chaque évolution du checker.
- Aucun changement de comportement propre à la DFS de cycles.

## 2026-06-29 — DFS exponentielle → tri topologique de Kahn O(V+E) (audit A13)
- La détection de cycles passe d'une DFS récursive (exponentielle sur DAG diamant — mesuré k=20 ≈ 76s, k≥22 timeout) à un tri topologique de Kahn O(V+E) (k=24 instantané). L'invariant `O(V+E)` de la fiche, **faux** auparavant, est désormais vrai. Message d'erreur : liste des features impliquées (au lieu d'un chemin `A → B → A`).
- Code dans `check-features.sh` runtime + `.jinja` (commit `fix(core)` `fd72e14`). Ici : maj fiche + garde anti-régression `tests/unit/test-cycle-detection-diamond.sh` (diamant acyclique → PASS sans faux cycle ; arête retour → cycle détecté). Test ajouté en `touches:` direct de la fiche.

## 2026-07-03 — done
- Intent : clôturer `quality/cycle-detection` après livraison Kahn et stabilisation de la sur-couverture `check-features`.
- Fichiers/surfaces : `.docs/features/quality/cycle-detection.md`, `.docs/features/quality/cycle-detection.worklog.md`.
- Décision : statut `done` ; `check-features.sh` reste en surface partagée et la garde directe est le test diamant.
- Validation : `bash tests/unit/test-cycle-detection-diamond.sh` PASS ; `bash .ai/scripts/check-features.sh --no-write` PASS à relancer dans la gate avant commit.
- Next : aucune action immédiate.

## 2026-10-17 — Réouverture
- Raison : le cas 2 de `tests/unit/test-cycle-detection-diamond.sh` (un cycle doit être rejeté) a échoué une fois pendant la suite parallèle (lot « cycles » de la reprise du 17 octobre, registre `.docs/pilots/2026-10-17-reprise-excellence.md`) ; non reproduit depuis lors d'essais bornés.
- Ce lot durcit le diagnostic sans corriger l'incident : message explicite si `jq` échoue pendant la détection (le script s'arrêtait déjà sous `set -e`, sans message), cas 4 qui simule cet échec, affichage des dépendances lues par l'index si le cas 2 échoue.
- Revues : 1 go avec réserves (contrat et validation complétés, chiffre de 24 exécutions non consigné retiré) ; 2 blocked (preuve périmée dans le lot, réouverture non tracée : corrigés) ; 3 blocked (l'incident n'est pas expliqué, « DFS » restant : la fiche reste `active` en revue et le lot est présenté comme diagnostic).
- Revue 4 (go avec réserves) : invariant limité au cas où `jq` est présent et échoue (son absence reste tolérée, `check-features.sh:369`) ; `.ai/scripts/check-features.sh` ajouté en `touches_shared` : la fiche est signalée comme surface partagée par les contrôles de revue et de fraîcheur (`_lib.sh:1087`) ; la recherche par chemin `features-for-path.sh` ne liste que les propriétaires directs (`touches`), vérifié : `core/feature-mesh` et `core/dogfood-runtime-sync`.
- Revue 5 (go avec réserves, plafond de passes presque atteint) : le diagnostic du test reconstruit un nouvel index après l'échec, alors que l'index réellement contrôlé est temporaire (`check-features.sh` le crée puis le supprime) ; si l'incident vient d'une construction intermittente, le diagnostic peut afficher des données correctes. Prochaine étape de l'incident ouvert : conserver en mode diagnostic l'index exact de l'exécution fautive, avec un test qui simule une première construction incorrecte suivie d'une correcte.

## 2026-10-18 — Index exact de l'exécution fautive
- Autopilote confié par le mainteneur (point 4). `check-features.sh` (et miroir) : fonction `discard_index_tmp`, qui copie l'index temporaire vers `AI_CONTEXT_KEEP_FEATURE_INDEX` si la variable est définie, puis le supprime ; remplace les cinq suppressions directes. Test diamant : cas 1 bis (mécanisme prouvé), cas 2 qui affiche index contrôlé puis reconstruit. Trois exécutions vertes ; miroir runtime/template identique.
- Revue Codex 1 (blocked) : recherche de réutilisation consignée en Décisions (candidat `with_index_lock` écarté), `progress.updated` au 2026-10-18, conservation de l'index testée aussi sur le rejet du cycle (arête a$K → a0 présente) et sur l'échec de `jq` ; mutation (copie neutralisée) : test rouge, fichier restauré.
