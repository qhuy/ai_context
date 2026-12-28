# Worklog — core/index-contract-v2

## 2026-05-14 — création

- Feature créée comme chantier technique P0 lié à `product/ai-context-stability-migration`.
- Scope : core.
- Intent initial : stabiliser le contrat de `.ai/.feature-index.json`, son déterminisme, ses modes stdout/`--write`, et sa migration downstream.
- HANDOFF product → core : l'initiative produit chapeau délègue l'exécution technique du contrat d'index au scope core.
- next : trancher `generated_at`, tri stable, fallback sans `yq`, et tests de déterminisme avant modification runtime.

## 2026-05-14 — implement / tri stable + cache idempotent

- `build-feature-index.sh` et son template trient les fiches avant agrégation pour rendre l'ordre des features stable.
- `--write` compare la représentation contractuelle existante et nouvelle avec `del(.generated_at)` ; si elle est identique, le cache n'est pas réécrit.
- Ajout de `tests/unit/test-build-feature-index-contract.sh` pour couvrir stdout non mutant, ordre stable, stabilité contractuelle et réécriture après changement réel.
- Validation lancée : `bash tests/unit/test-build-feature-index-contract.sh` ✅ ; `bash .ai/scripts/build-feature-index.sh | jq -e ...` ✅ ; `bash .ai/scripts/check-feature-docs.sh core/index-contract-v2` ✅.
- next : cadrer les impacts consommateurs read-only et décider le niveau de support fallback sans `yq` pour les champs product/portfolio.

## 2026-05-14 — review / contrat index validé

- Ajustement complémentaire : un repo sans fiche feature produit un index vide valide, sans tentative de parser un chemin vide.
- Consommateurs branchés : les checks quality et product utilisent la sortie stdout temporaire au lieu d'écrire le cache.
- Validations : `test-build-feature-index-contract` PASS, `test-read-only-checks-contract` PASS, `test-product-reports-read-only` PASS, `check-features --no-write` PASS.
- Décision : le cache `.ai/.feature-index.json` reste utile pour hooks/performance, mais sa mise à jour est explicite.
- next : traiter le fallback produit/portfolio sans `yq` dans une feature séparée si l'audit de pertinence le confirme.

## 2026-06-26 — couverture incidente (core/feature-index-cache fix robustesse)
- Surface partagée touchée (build-feature-index.sh + jinja, tests, ou tests/smoke-test.sh) couverte par le glob `touches:` de cette feature. Aucun changement de comportement propre.

## 2026-06-28 — couverture incidente (A1 : fix fallback build-feature-index)
- `build-feature-index.sh.jinja` touché via glob `touches:`. Aucun changement propre à cette feature. (Taxe sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-29 — couverture incidente (clôture A1 : résiduel fallback build-feature-index)
- `build-feature-index.sh` + `.jinja` touchés via glob `touches:` (bornage external_refs/product/progress du fallback). Le contrat JSON émis est inchangé : aucun champ ni sémantique modifié ; correction de fidélité du parseur fallback seulement. (Taxe sur-couverture `touches:` — cf. quality/touches-breadth-guard.)

## 2026-06-29 — schema_version operationnalise (C2c)
- test-build-feature-index-contract.sh : snapshot des cles emises (top-level/feature/progress) couple a schema_version. Changer une cle echoue tant que version+snapshot pas MAJ ensemble (incitation inversee).
- smoke : assertion schema_version relachee (presence+string), le pin de version vit dans le test de contrat.
- Verifs : contract test PASS, smoke PASS, trio build-index PASS.
- Reste C2 (hors scope, check-features.sh / feature-mesh) : C2a appliquer le schema, C2b reconcilier divergence id/depends_on.
- Fichiers : tests/unit/test-build-feature-index-contract.sh, tests/smoke-test.sh

## 2026-06-29 — C2a-doc : role du schema clarifie (closing)
- $comment ajoute dans feature.schema.json (runtime+template) : source d'enums + pattern id, PAS validateur full runtime. Pas de dependance ajv/check-jsonschema (ethos bash/jq/yq).
- Verifs : JSON valide, read_schema_enum ok, check-features PASS, drift aligne.
- Clot les 3 "contrats qui mentent" de l'audit (C2a-doc + C2b + C2c).
- Fichiers : .ai/schema/feature.schema.json, template/.ai/schema/feature.schema.json

## 2026-07-03 — HANDOFF depuis core/vcs-provider-abstraction
- Surface partagée touchée : `_lib.sh` source le provider VCS avec fallback Git. Aucun changement du contrat JSON `.ai/.feature-index.json`.
- Validation portée par `core/vcs-provider-abstraction` : tests provider et build/check feature index.

## 2026-07-03 — done
- Intent : clôture documentaire de `core/index-contract-v2`.
- Fichiers/surfaces : `.docs/features/core/index-contract-v2.md`, `.docs/features/core/index-contract-v2.worklog.md`.
- Décision : statut `done` ; le contrat v2 de l'index est livré avec stdout non-mutant, cache `--write` idempotent, format snapshoté par `schema_version`, et résiduels C2 clarifiés/routés.
- Doc Impact Decision : C — fiche feature et worklog mis à jour.
- Validation prévue : `check-feature-docs --strict core/index-contract-v2`, `test-build-feature-index-contract`, build index JSON, checks feature/freshness et gate ship avant commit.
- Next : aucune action immédiate ; rouvrir seulement si le format `.ai/.feature-index.json` ou `schema_version` change.

## 2026-07-07 — audit 2026-07-07
- Surface directe touchée : `_lib.sh` et `build-feature-index.sh` via correctifs matcher/fallback/robustesse.
- Décision : aucun changement du schéma ni du format d'index ; entrée de traçabilité freshness.
- Validation prévue : tests build-index ciblés, `check-features --no-write`, `check-feature-docs --strict core/index-contract-v2`.

## 2026-07-16 — HANDOFF projection Markdown
- Co-propriété directe de `build-feature-index.sh` conservée ; `_lib.sh` devient une dépendance partagée de cette fiche.
- L'index JSON reste contractuellement inchangé pendant l'ajout de la projection Markdown progressive.
- Validation : tests de contrat existants et suite unitaire complète PASS.

## 2026-07-24 — couverture incidente (pilotage P11)
- `build-feature-index.sh` (+ miroir) : consolidation des forks yq/jq par fiche (propriété substantielle `core/feature-index-cache`). Le contrat JSON v2 (`schema_version`, `project_id`, stabilité hors `generated_at`) n'est pas modifié — vérifié par diff sémantique strict sur les 65 fiches réelles.

## 2026-07-24 — couverture incidente (v1.0, type requis)
- `template/.ai/schema/feature.schema.json` : `type` ajouté à `.required` (miroir du runtime). Aucun changement du contrat de l'index JSON lui-même — `type` était déjà émis par `build-feature-index.sh` (défaut `feature`), donc pas de bump `schema_version`.

## 2026-07-24 — v1.0 / B8 : politique de bump clarifiée dans le snapshot test
- Le commentaire et les 3 messages d'échec du snapshot de clés prescrivaient « bumper la version » pour tout changement, contredisant la politique du builder (ajout rétro-compatible = pas de bump). Reformulés : le test force la décision consciente, l'issue dépend de la nature du changement (ajout compatible → MAJ snapshot seule ; retrait/renommage/sémantique → MAJ snapshot + bump).
- `schema_version` reste à 1 et le jeu de clés est inchangé — aucune rupture de contrat, seule la guidance était fausse. Snapshot test PASS.

## 2026-08-20 — impact core/feature-intent-retrieval

- L'index émet deux champs de plus : `title` (scalaire) et `keywords` (array), pour outiller la
  récupération des fiches par intention. Ajout rétro-compatible ⇒ **MINOR sans bump** de
  `schema_version`, conformément à la politique documentée en tête de `build-feature-index.sh`.
- Snapshot de clés de `tests/unit/test-build-feature-index-contract.sh` mis à jour en conséquence
  (13 clés au lieu de 11). Test PASS.
- Aucun consommateur downstream ne perd de champ ; le contrat reste additif.

## 2026-08-21 — couverture incidente, contrat JSON inchangé

- Le builder normalise une forme invalide supplémentaire (`keywords: [123]`) mais l'objet émis
  conserve exactement les mêmes clés et types contractuels (`keywords` reste toujours un tableau).
- `schema_version` reste à `1`; les tests de contrat et de recherche doivent rester verts.

## 2026-08-21 — HANDOFF témoin hors contrat JSON

- Le nouveau `.ai/.feature-index.checked` mémorise un scan réussi sans modifier l'enveloppe JSON v2, son `schema_version`, son mtime idempotent ni `generated_at`.
- Validation commune : test de contrat, test de fraîcheur de reprise et smoke complet PASS.

## 2026-08-21 — portabilité GNU/Linux du test de mtime

- Constat CI pré-release : sous GNU `stat`, `stat -f %m` réussit en produisant un rapport de système de fichiers au lieu d'un timestamp. La comparaison arithmétique interprétait alors `File` comme une variable non définie et interrompait la suite unitaire.
- Correction : le helper essaie d'abord la forme GNU `stat -c %Y`, puis la forme BSD/macOS `stat -f %m` en fallback. Le contrat d'idempotence de l'index reste inchangé ; seul son test devient portable.
- HANDOFF vers `core/vcs-provider-abstraction` : le test est une surface partagée des deux fiches ; aucune logique VCS n'est modifiée.

## 2026-08-25 — couverture incidente, contrat public inchangé

- Le snapshot cohérent et le manifeste de chemins vivent dans `.ai/.feature-index.checked`, sidecar
  ignoré et reconstructible. L'enveloppe, les clés, les types et `schema_version="1"` de
  `.ai/.feature-index.json` restent inchangés.
- `test-build-feature-index-contract` et `test-surface-manifest` passent sans évolution de snapshot :
  classification PATCH confirmée pour ce volet.

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `.ai/schema/feature.schema.json`, `.ai/scripts/build-feature-index.sh`, `template/.ai/schema/feature.schema.json`, `template/.ai/scripts/build-feature-index.sh.jinja`, `tests/unit/test-build-feature-index-contract.sh`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/build-feature-index.sh`, `template/.ai/scripts/build-feature-index.sh.jinja`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-26 — surface traversée par `core/feature-mesh`

- `build-feature-index.sh` reconnaît yq v4 en l'essayant : le yq en Python en 4.x donnait un index vide. Le contrat de l'index ne change pas. Détail et preuves : journal de `core/feature-mesh`, même date.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- test adapté à Git Bash, mêmes vérifications ailleurs : `test-build-feature-index-contract.sh`.

## 2026-12-27 — surface traversée par `core/noyau-et-modules`

- Les renvois à un fichier de module dépendent du module installé, ou le nomment. Texte inchangé quand tous les modules sont installés, sauf la mention du module dans le schéma des fiches. Aucun changement de comportement.
