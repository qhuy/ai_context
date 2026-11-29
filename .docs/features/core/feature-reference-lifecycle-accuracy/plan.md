# Plan d'exécution — core/feature-reference-lifecycle-accuracy (lot 1 sur 2)

Cadrage : `.docs/frames/2026-11-29-regle-validee-a-implementer.md`.
Fiche : `.docs/features/core/feature-reference-lifecycle-accuracy.md`.
Plan établi le 2026-11-29 par `aic-dev-plan`, sans code.

## Ordre recommandé

Contrat d'abord : le schéma fixe les deux champs, puis les contrôles et
l'index les lisent, puis les lecteurs (trace de validation, recherche,
reprise) les affichent, enfin la migration les pose sur l'existant. Raison :
la liste des statuts acceptés est lue dans le schéma
(`.ai/scripts/_lib.sh:114`, `STATUS_ENUM`) ; dès l'étape 1, `planned` est
accepté partout où `is_valid_status` sert (`_lib.sh:754`), et chaque étape
suivante se vérifie sur un contrat stable.

Scope primaire : `core` pour tout le lot. Aucune règle métier appliquée ni
proposée par la fiche.

## Surfaces

| Surface | Scope | Fichiers | Contrat traversant |
|---|---|---|---|
| Schéma des fiches | core | `.ai/schema/feature.schema.json`, `template/.ai/schema/feature.schema.json` | oui : `status` (+ `planned`), `accuracy` ; lu par `_lib.sh`, `check-features.sh`, l'index, le lot 2 |
| Gabarit de fiche | core | `.docs/FEATURE_TEMPLATE.md`, `template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja` | non |
| Contrôle des fiches | core | `.ai/scripts/check-features.sh`, `_lib.sh` (lecture de l'énumération) + miroirs | non |
| Index des fiches | core | `.ai/scripts/build-feature-index.sh` + miroir | oui : champ `accuracy` additif dans l'index JSON, lu par la recherche et le lot 2 |
| Lecteur de relecture | core | `.ai/scripts/_knowledge-review.sh` + miroir | oui : champs de validation dans le JSON de relecture, lus par la recherche et `check-links` (lot 2) |
| Recherche | core | `.ai/scripts/features-search.sh` + miroir | oui : champ JSON `accuracy` |
| Reprise et inventaire | core | `.ai/scripts/aic.sh` (`:304`, `:432`) + miroir | non |
| Migration | core | nouveau `.ai/scripts/migrate-reference-accuracy.sh`, `.ai/scripts/migrate-all.sh`, `.ai/scripts/aic.sh` (sous-commande) + miroirs | non |
| Tests | core | `tests/unit/test-check-features-*.sh`, `test-build-feature-index-contract.sh`, `test-knowledge-reference-review.sh`, `test-features-search-rules.sh`, nouveau `test-reference-accuracy-migration.sh` | — |

## Réutilisation technique

Lecture préalable de `.ai/rules/utility-reuse.md` à l'étape 4 et à
l'étape 7. Décisions proposées :

- Empreinte de la règle et table des fournisseurs : **réutiliser** celles de
  `_knowledge-review.sh` (empreinte, `_knowledge-review.sh:172` ; fournisseur
  canonique de la relecture croisée).
- Énumération d'`accuracy` : **étendre** `_lib.sh` sur le modèle de
  `STATUS_ENUM` et `TYPE_ENUM` (`_lib.sh:114-116`, `read_schema_enum`).
- Migration : **créer** un script dédié sur le modèle de
  `migrate-okf-type.sh` (dry-run par défaut, `--apply`, idempotent, bash
  pur), enregistré dans `migrate-all.sh` ; ne pas grossir
  `migrate-features.sh`, réservé aux migrations v1 du frontmatter.

## Étapes

| # | Rôle | Fichiers | Prérequis | Durée | Checks après l'étape |
|---|---|---|---|---|---|
| 0 | Mettre la fiche à jour : `touches_shared` complété (index, `_lib.sh`, migration, `migrate-all.sh`, tests), ce plan dans `touches`, `progress.phase: implement` | la fiche, son worklog | — | court | `check-features.sh`, `check-feature-docs.sh --strict core/feature-reference-lifecycle-accuracy` |
| 1 | Contrat : `planned` dans `status.enum` ; propriété `accuracy` (`conflict`, `to_validate`, `to_propagate`, `aligned`) ; gabarit documenté | schéma + miroir, gabarit + miroir | 0 | court | `jq empty` sur le schéma ; `check-features.sh` vert sur le dépôt ; `test-check-features-status-enum-strict.sh` |
| 2 | Contrôle : `ACCURACY_ENUM` dans `_lib.sh` ; dans `check-features.sh`, valeur d'`accuracy`, restriction à `reference`/`contract` de `planned` et d'`accuracy`, combinaisons refusées, absence d'`accuracy` sur `active`/`planned` signalée sans bloquer | `_lib.sh`, `check-features.sh` + miroirs, nouveau test `test-check-features-reference-accuracy.sh` | 1 | moyen | nouveau test ; tests `test-check-features-*` existants |
| 3 | Index : champ `accuracy` additif, vide si absent | `build-feature-index.sh` + miroir | 1 | court | `test-build-feature-index-contract.sh`, `test-build-feature-index-fallback-frontmatter.sh` |
| 4 | Lecteur de la trace : ligne « règle validée, à implémenter, par <validateur> — `<chemin>` » de `## Historique / décisions` ; fichier dans `<id>/review/` ; en-tête `kind: validation`, `validator:`, `decision:`, `reference_sha256:` ; motifs `absente`, `entete_incomplet`, `empreinte_differente`, `validateur_modele` ; champs JSON `validated`, `validated_at`, `validated_by`, `validation_path`, `validation_problem` | `_knowledge-review.sh` + miroir | 1 | long | `test-knowledge-reference-review.sh` étendu (trace valide, absente, en-tête incomplet, empreinte différente, validateur « claude », trace dans un bloc de code ignorée) |
| 5 | Recherche : `accuracy` dans le JSON ; affichage en mots du statut `planned` et de l'exactitude sous une référence | `features-search.sh` + miroir | 3, 4 | moyen | `test-features-search-rules.sh`, `test-features-search.sh` |
| 6 | Reprise et inventaire : `planned` traité comme ouvert | `aic.sh:304,432` + miroir | 1 | court | test de la reprise (à repérer au moment de l'étape, `rg` borné sur `tests/unit`) |
| 7 | Migration : `aic.sh migrate reference-accuracy [--apply]` ; `conflict` si incohérence ouverte, `to_validate` si bandeau, `to_propagate` si relecture signée ; jamais `aligned` ; n'écrase jamais une valeur posée ; enregistrement dans `migrate-all.sh` | nouveau script + miroir, `migrate-all.sh` + miroir, `aic.sh` + miroir, nouveau `test-reference-accuracy-migration.sh` | 2, 4 | moyen | nouveau test (chaque cas, idempotence, jamais `aligned`) ; `migrate plan` liste la migration |
| 8 | Parité et validation complète | tous les miroirs | 1-7 | moyen | `check-dogfood-drift` ; suite complète `tests/run-unit-tests.sh` ; `check-feature-docs --strict` ; freshness `--staged --strict` avant commit |

## Risques et inconnues

| Catégorie | Point | Traitement |
|---|---|---|
| Hypothèse | Les autres lecteurs de `status` du scope core se fient à `STATUS_ENUM` ou à des exclusions (`!= "draft"`), donc acceptent `planned` sans changement ; seuls `aic.sh:304,432` filtrent en dur | vérifié par le recensement du cadrage ; revérifier par `rg` à l'étape 6 |
| Hypothèse | Le dépôt ne compte aucune fiche `reference` ou `contract` portant une règle métier : la migration n'a rien à écrire ici et se teste sur fixture | à confirmer par `migrate reference-accuracy` en dry-run à l'étape 7 |
| Risque accepté | Fenêtre de migration : l'absence d'`accuracy` reste un avertissement dans ce lot ; le passage en bloquant est une décision de version ultérieure, comme `type` (« Requis depuis v1.0 ») | noté dans la fiche à l'étape 0 |
| Risque accepté | Les lecteurs du scope workflow (`auto-worklog-flush.sh`, `auto-progress.sh`, `resume-features.sh`) scellent une fiche `planned` tant que le lot 2 n'est pas livré | aucune fiche `planned` n'existera avant le lot 2 ; les deux lots sortent dans la même version |
| Risque accepté | Un dépôt voisin non mis à jour lit `planned` comme ni brouillon ni close | documenté dans le cadrage |

Aucun point **BLOQUER** : le contrat est fixé par le cadrage et la fiche.

## Délégation

Aucune délégation proposée. Les étapes 2 à 7 dépendent toutes du contrat de
l'étape 1 et touchent des miroirs et `aic.sh` en commun : les paralléliser
créerait des écritures concurrentes sur les mêmes fichiers. Le lot peut être
exécuté d'un bloc par `aic-dev` sur un modèle d'implémentation (Sonnet),
avec revue adverse avant PR.

## HANDOFF vers le lot 2

```text
HANDOFF
  from_scope: core
  to_scope: workflow
  status: prêt après l'étape 8 et la fusion du lot 1
  files_touched: [schéma + miroir, _lib.sh, check-features.sh, build-feature-index.sh, _knowledge-review.sh, features-search.sh, aic.sh, migrate-reference-accuracy.sh, migrate-all.sh, gabarit, miroirs, tests]
  pending: [check-links : validation_invalid, applies_unverified, accuracy_mismatch, --changed ; impacts ; auto-worklog-flush, auto-progress, resume-features : planned ouvert ; business-knowledge.md ; ligne feature-done.md]
  risks: [fiche planned scellée par le worklog tant que le lot 2 n'est pas livré ; publier les deux lots dans la même version]
```

Le lot 2 (`workflow/knowledge-rule-planned-then-verified`) démarre après
confirmation de l'utilisateur.
