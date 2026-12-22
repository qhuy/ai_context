---
id: index-contract-v2
scope: core
title: Contrat v2 de l'index feature
status: done
depends_on:
  - core/feature-index-cache
  - core/feature-mesh
  - quality/index-lock-contract
touches:
  - .ai/scripts/build-feature-index.sh
  - template/.ai/scripts/build-feature-index.sh.jinja
  - .ai/schema/feature.schema.json
  - template/.ai/schema/feature.schema.json
  - tests/unit/test-build-feature-index-contract.sh
  - .docs/features/core/index-contract-v2.md
  - .docs/features/core/index-contract-v2.worklog.md
touches_shared:
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - docs/upgrading.md
  - CHANGELOG.md
  - README_AI_CONTEXT.md
  - tests/smoke-test.sh
product:
  initiative: product/ai-context-stability-migration
  contribution: "Stabilise le contrat de l'index feature utilisé par hooks, checks, reports et product traceability."
  evidence: "Tests de contrat stdout/no-write, ordre stable, cache idempotent et index vide valide."
keywords:
  - stdout ne modifie pas le repo
  - generated_at exclu des comparaisons
  - snapshot de clés couplé à la version
  - fallback sans yq limité
  - migration des consommateurs downstream
  - version du schéma sans décourager le bump
  - champs non contractuels nommés à part
external_refs:
  frame: ".docs/frames/2026-05-14-ai-context-stability-migration.md"
doc:
  level: full
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: true
    observability: false
progress:
  phase: done
  step: "contrat index v2 livré : stdout non-mutant, cache idempotent, schema_version opérationnalisé"
  blockers: []
  resume_hint: "aucune action immédiate ; rouvrir seulement si le format .ai/.feature-index.json ou schema_version change"
  updated: 2026-07-03
type: feature
---

# Contrat v2 de l'index feature

## Résumé

Définir et fiabiliser le contrat v2 de `.ai/.feature-index.json`, utilisé par les hooks, checks, rapports, product traceability et workflows de reprise.

## Objectif

Rendre l'index feature explicite, déterministe et compatible downstream. Les consommateurs doivent savoir si l'index est un cache, une sortie contractuelle, ou une représentation interne régénérable.

## Périmètre

### Inclus

- Format JSON contractuel : racine, champs obligatoires, champs optionnels, version.
- Déterminisme : ordre stable, champs non déterministes, timestamp, comparaison de builds successifs.
- Modes d'exécution : sortie stdout, écriture `--write`, cache, lock, erreurs.
- Fallback sans `yq` : champs supportés, limites explicites, comportement si le fallback ne suffit pas.
- Migration downstream pour les scripts ou projets qui lisent directement l'index.
- Tests de contrat.

### Hors périmètre

- Rendre tous les checks read-only par défaut : couvert par `quality/read-only-checks-contract`.
- Revoir toute la sémantique du feature mesh : couvert par une future feature d'alignement schema/checker si nécessaire.
- Refaire le product scoring : couvert par `product/product-loop-hardening` si créé.

### Granularité / nommage

Cette feature couvre le contrat d'index. Les consommateurs seront adaptés dans leurs propres features si leurs comportements changent.

## Invariants

- L'index doit être régénérable à partir des fiches feature.
- La sortie stdout ne doit pas modifier le repo.
- L'écriture d'un cache doit être explicite, atomique et protégée par lock.
- Les champs consommés par les scripts doivent être documentés ou traités comme internes.
- La compatibilité avec Bash 3.2/macOS reste une contrainte runtime.

## Décisions

- Le contrat v2 doit distinguer clairement :
  - représentation contractuelle ;
  - cache écrit sur disque ;
  - métadonnées non déterministes.
- Les champs comme `generated_at` ne doivent pas casser les tests de déterminisme.
- `generated_at` reste une métadonnée non contractuelle : les comparaisons de contrat doivent l'exclure.
- `--write` ne doit pas réécrire le cache si la représentation contractuelle existante est identique.
- Le fallback sans `yq` doit être borné : soit il supporte les champs utilisés, soit il émet un warning/action explicite.
- Les changements de format doivent être documentés dans `docs/upgrading.md`.
- `schema_version` est **opérationnalisé** : un test de contrat snapshotte le jeu de clés émises (top-level + feature + progress) **couplé à la version** (`tests/unit/test-build-feature-index-contract.sh`). Tout changement de clés fait échouer le test tant que la version n'est pas bumpée et le snapshot mis à jour. Le smoke ne **pinne** plus la version (présence + type string seulement), pour ne pas décourager un bump légitime — le pin vit dans le test de contrat.

## Comportement attendu

- `bash .ai/scripts/build-feature-index.sh` produit une sortie JSON valide sur stdout ; sa représentation contractuelle hors `generated_at` est stable.
- `bash .ai/scripts/build-feature-index.sh --write` écrit explicitement le cache.
- `--write` ne touche pas le fichier cache existant si seul `generated_at` changerait.
- Deux builds successifs sur le même état repo produisent une représentation contractuelle équivalente.
- Les consommateurs peuvent vérifier `schema_version`.
- En cas d'erreur de parsing, le comportement est documenté : fail hard ou exclusion/warning selon le mode choisi.

## Contrats

- API script : `.ai/scripts/build-feature-index.sh`.
- Template correspondant : `template/.ai/scripts/build-feature-index.sh.jinja`.
- Le format v2 doit documenter :
  - `schema_version`
  - `project_id`
  - `features[]`
  - `features[].id`
  - `features[].scope`
  - `features[].status`
  - `features[].depends_on`
  - `features[].touches`
  - `features[].touches_shared`
  - `features[].product`
  - `features[].external_refs`
  - `features[].path`
- Les champs non contractuels doivent être nommés et exclus des assertions byte-identiques.

## Validation

- Test unitaire : deux builds successifs produisent une représentation contractuelle identique.
- Test unitaire : ordre stable des features, quel que soit l'ordre `find`.
- Test unitaire : stdout ne modifie pas le repo.
- Test unitaire : `--write` écrit via lock et sortie atomique.
- Test fallback sans `yq` ou décision explicite que certains champs avancés exigent `yq`.
- Validation Copier : template source et rendu restent synchronisés.

## Droits / accès

Non requis.

Le script ne doit pas demander d'accès externe, réseau ou secret. Les effets d'écriture se limitent au cache repo-local explicitement demandé.

## Données

- Entrée : frontmatter des fiches `.docs/features/**/*.md`.
- Sortie : JSON stdout et cache `.ai/.feature-index.json`.
- Données sensibles : aucune attendue.
- Compatibilité : les projets downstream peuvent avoir des fiches anciennes ou des champs inconnus ; le contrat doit rester tolérant aux propriétés additionnelles.

## UX

La developer experience attendue est une commande prévisible :

- sans option : inspection/sortie non mutante ;
- avec `--write` : cache écrit explicitement ;
- erreurs et warnings suffisamment précis pour corriger une fiche.

## Observabilité

Non requis comme observabilité runtime.

Les signaux utiles sont les tests, warnings explicites et messages d'erreur du script.

## Déploiement / rollback

- Release N : introduire le contrat v2, documenter les différences et garder compat si possible.
- Release N+1 : migrer les consommateurs internes vers le contrat v2.
- Release N+2 : retirer les chemins legacy si aucun consommateur interne ne les utilise.
- Rollback : conserver la possibilité de reconstruire l'ancien cache pendant la période de transition si le format change de façon visible.

## Risques

- Un consommateur downstream peut parser directement `.ai/.feature-index.json`.
- Le champ `generated_at` peut rendre les tests de déterminisme trompeurs.
- Un fallback incomplet sans `yq` peut produire des rapports product ou review faux.
- Les changements dans `_lib.sh` peuvent impacter plusieurs scopes.

## Cross-refs

- `core/feature-index-cache` : contrat historique à remplacer ou préciser.
- `core/feature-mesh` : source des données indexées.
- `quality/index-lock-contract` : mécanisme de lock atomique.
- `product/ai-context-stability-migration` : initiative de stabilisation et migration.

## Historique / décisions

- 2026-09-23 (HANDOFF au strict nécessaire documentaire, lot correctifs post-revues, propriétaire de `build-feature-index.sh`) : le builder n'abandonne plus de témoin `.ai/.feature-index.checked.XXXXXX` (`trap` de nettoyage sur EXIT, gestionnaires INT/TERM/HUP qui nettoient puis terminent avec leur statut, balayage des témoins suffixés de plus de 10 minutes) ; aucun changement du contrat de l'index ni du témoin canonique. Régression : `tests/unit/test-build-feature-index-witness-cleanup.sh`. Ligne dans la fiche, worklog scellé.
- 2026-08-25 : le durcissement post-v1.1.0 conserve exactement l'enveloppe et les types de
  `.ai/.feature-index.json`. Le manifeste de chemins et le témoin pré-scan restent dans le sidecar
  interne `.ai/.feature-index.checked` ; tests de snapshot et manifeste de surface inchangés.
- 2026-05-14 : création suite à l'initiative `product/ai-context-stability-migration`.
- 2026-05-14 : décision de traiter le contrat d'index avant la généralisation des commandes read-only.
- 2026-05-14 : première implémentation core. Tri stable des fiches avant agrégation, comparaison contractuelle via `del(.generated_at)` avant écriture du cache, et test `tests/unit/test-build-feature-index-contract.sh` couvrant stdout non mutant, ordre stable, contrat stable et `--write` idempotent.
- 2026-06-29 : **`schema_version` opérationnalisé** (item C2c du frame de remédiation `2026-06-28-audit-strategique-remediation`). Avant : version littérale `"1"` + smoke `== "1"` → la pression du test décourageait tout bump (audit : « version gérée par évitement »). Après : `test-build-feature-index-contract.sh` snapshotte les clés top-level/feature/progress **couplées à la version** ; un changement de clés échoue tant que version + snapshot ne sont pas mis à jour ensemble (incitation **inversée**). Smoke relâché en présence-seule. Vérifs : contract test ✅, smoke ✅. **Restent hors scope index-contract-v2** : C2a (appliquer le schéma JSON) + C2b (réconcilier la divergence `id`/`depends_on` schema↔checker — schéma kebab-strict vs checker tolérant underscore, 0 fiche en violation) — touchent `check-features.sh` (scope `feature-mesh`), à router en feature d'alignement schema/checker.
- 2026-06-29 : **C2a tranché — clarification du rôle, pas de validateur** (closing du frame de remédiation). C2b a été livré séparément (`core/feature-mesh`, commit `57c7691`). Pour C2a : décision de **ne pas** introduire de dépendance de validation JSON-Schema (ajv/check-jsonschema) — contraire à l'éthos bash/jq/yq, et non vérifiable dans l'env courant. Le schéma **n'est pas décoratif** : il dérive les enums + le pattern `id` (appliqués par `check-features.sh`). Fix honnête : ajout d'un `$comment` dans `feature.schema.json` (runtime + template, parité) précisant ce rôle réel, pour qu'il ne *promette* pas une validation full qu'il n'exécute pas. Les trois « contrats qui mentent » de l'audit sont clos : `id` aligné (C2b), `schema_version` opérationnel (C2c), rôle du schéma explicite (C2a-doc).
- 2026-07-03 : fiche clôturée en `done`. Le contrat v2 de l'index est stable : sortie stdout non mutante, cache `--write` idempotent, snapshot de clés couplé à `schema_version`, C2a clarifié et C2b traité dans `core/feature-mesh`. Doc Impact Decision : C — fiche feature et worklog mis à jour.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, correctif des hooks qui dépassent leur délai) : `build-feature-index.sh` (+ jinja) : optimisation mécanique du build (moins de processus lancés) ; contrat et clés de l'index inchangés. Contrôles : `test-hook-index-bounded-refresh.sh`, mesure avant/après sur copie de bob-cadrage.
- 2026-11-26 (HANDOFF workflow → core, porteur `core/feature-index-cache`, liens métier de `workflow/knowledge-business-rule-links`) : `build-feature-index.sh` (+ jinja) : le repli sans yq lit les listes sous `external_refs` (en bloc ou en ligne) comme des tableaux ; enveloppe, clés et `schema_version` inchangés.
- 2026-11-27 (HANDOFF workflow → core, accord utilisateur, traversée par `workflow/knowledge-rule-copy-campaign`, lot 1) : `feature.schema.json` (et miroir) décrit les listes facultatives `copy_terms` et `copy_values` d'une fiche `reference` ou `contract` (signatures de copie, 3 à 80 caractères en liste blanche) ; ajout seul, aucune clé requise ni enum changé. Elles sont lues par `knowledge copies` seul : `build-feature-index.sh` et `check-features.sh` sont inchangés.
- 2026-11-27 (HANDOFF workflow → core prévu au lot 2, traversée par `workflow/knowledge-rule-copy-campaign`, réserve 1 de la relecture du lot 1) : `feature.schema.json` (et miroir) porte `dependentRequired` (`copy_values` exige `copy_terms`) et une condition `allOf` qui réserve `copy_terms` aux fiches `reference` et `contract` ; ajout compatible, champs requis et enums existants inchangés.
- 2026-11-27 (HANDOFF workflow → core, accord utilisateur, traversée par `workflow/knowledge-rule-copy-campaign`, lot 3) : `feature.schema.json` (et miroir) décrit la liste facultative `external_refs.knowledge_not_copy` (fiche déclarée « pas une copie » d'une référence) ; `index.schema.json` inchangé.
- 2026-11-30 (traversée par `core/feature-reference-lifecycle-accuracy`) : champ additif `accuracy` dans chaque entrée `features[]` de l'index (compatible, `schema_version` inchangé) ; instantané des clés mis à jour dans `test-build-feature-index-contract.sh`.
- 2026-12-01 (traversée par `core/feature-index-cache`) : ajout compatible de la clé d'enveloppe `mesh_digest` (empreinte du contenu des fiches du scan) ; `schema_version` inchangé, snapshot de clés de `test-build-feature-index-contract.sh` mis à jour. `generated_at` reste la seule clé exclue des comparaisons de contrat.
- 2026-12-09 (traversée par `workflow/knowledge-reference-repo-routing`, HANDOFF workflow → core accordé par l'utilisateur) : ajout compatible de la propriété facultative `external_refs.knowledge_parts` au schéma des fiches (et miroir), réservée aux fiches `reference` et `contract` ; champs requis, énumérations et contrat de l'index inchangés.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `.ai/schema/feature.schema.json`. Comportement propre à cette fiche inchangé.
- 2026-12-20 (traversée par le lot « tests intermittents ») : `build-feature-index.sh` lit toute la liste des fiches avant de l'écrire vers `sort` (écriture refusée sous Bash 3.2 quand l'écrivain a un enfant qui se termine) ; contrat de l'index inchangé.
