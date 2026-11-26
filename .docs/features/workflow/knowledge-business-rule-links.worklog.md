# Worklog — workflow/knowledge-business-rule-links

## 2026-11-26 — analyse et choix

- Lu : `features-search.sh` (classe sur id, titre, keywords, capabilities, scope ; ni `description` ni corps), `build-feature-index.sh` (projette `external_refs` ; sans yq, seules les valeurs sur la ligne de la clé sont lues), `knowledge.sh` (recherche par phrase entière sur id, uri, type, titre, `summary`, projet, owner, statut ; sans classement ; exclut seulement `retracted` ; `publish` marquait `verified` à la date du jour par défaut), `_knowledge.sh`, `knowledge.schema.json` (`additionalProperties: true`, `freshness.status` déjà prévu).
- Option retenue : réutiliser le hub (`type: business_rule`) avec liens `knowledge_applies` / `knowledge_proposes` sous `external_refs`. Écartées : convention de rédaction seule (aucune autorité, aucune recherche inverse) ; nouveau type de fiche (second registre, migration, changement de l'enum OKF).
- Scope unique `workflow` : `freshness.evidence` et `canonical_ref` lus dans le Markdown par les helpers existants plutôt que dans l'index (core). HANDOFF core noté dans la fiche.

## 2026-11-26 — implémentation

- `knowledge.sh` (+ miroir template) : `load_authority_index_json`, `load_feature_index_json`, `FEATURE_LINKS_JQ`, `run_impacts`, `run_check_links` ; `search` à termes multiples, autorité et propositions ; `link --relation` (forme en ligne) ; `publish --evidence`, `business_rule` non vérifiée par défaut.
- Défaut corrigé à l'essai : un lien vers un brouillon disparaissait du contrôle (`select` vide sur `canonical_ref`).
- Limite constatée (PATH sans yq) : les listes en bloc sous `external_refs` sont perdues par l'index des fiches ; seule la forme en ligne est retrouvée. Atténuation : `link --relation` produit la forme en ligne ; correction de fond = HANDOFF core (`build-feature-index.sh`).
- Guide `.ai/workflows/business-knowledge.md` (+ miroir), corpus `tests/fixtures/business-knowledge-corpus.sh`, test `tests/unit/test-knowledge-business-links.sh`.

## 2026-11-26 — évaluation (corpus fictif, outils réels)

Réponses figées avant l'essai. A = règle recopiée dans les features (une copie contradictoire) ; B = A + mots-clés métier ; C = hub + liens.

| Question | A existant | B classement seul | C séparation |
|---|---|---|---|
| Q1 quelle règle d'éligibilité ? | top 1 = copie contradictoire (erreur d'autorité) | top 1 = copie contradictoire (erreur d'autorité) | top 1 = règle applicable vérifiée ; copie étiquetée avec écart |
| Q2 que livre « reprendre un panier » ? | top 1 correct | top 1 correct | top 1 correct |
| Q3 livrables impactés | 3/3 trouvés, relations non distinguées (la proposition passe pour une application) | idem A | 3/3, relations exactes |
| Q4 relance des factures (terme répété) | top 1 correct | top 1 correct | top 1 correct, seul résultat |
| Q5 plafond (règle retirée) | feature close présentée comme source (erreur d'autorité) | idem A | aucun résultat : pas de source fiable |
| Q6 ancienne fiche | top 1 correct | top 1 correct | top 1 correct |

Durées mesurées (`/usr/bin/time -p`, machine locale) :

| Hub | Recherche avant | Première version | Version finale (lecture en une passe) |
|---|---|---|---|
| 6 règles | 0,66 s | 0,83 s | 0,80 s |
| 1 000 règles générées | 111 s | 267 s | 127 s |

Les 111 s de départ viennent de la reconstruction et de la validation de
l'index du hub à chaque recherche (préexistant, scope core). La mesure à
1 000 règles de la version finale a été faite avant deux retouches sans effet
attendu sur la durée (commentaire, fichier vide fixe passé à awk).

Gate proportionnée : `test-knowledge-business-links`, `test-knowledge-workflow`,
`test-knowledge-source-contract`, `test-template-jinja-raw-braces`,
`test-dogfood-drift-extra` PASS ; `check-dogfood-drift`, `check-features`,
`check-feature-docs`, `check-feature-freshness --worktree --strict` OK ;
shellcheck sans avertissement. Suite complète non lancée.

## 2026-11-26 — liens vers une fiche de référence

Constat (projet consommateur réel, sans nom) : la référence d'une règle partagée y est déjà une fiche feature de type `reference` ou `contract`, parfois dans un autre dépôt. La recopier dans le hub créerait une seconde source de vérité.

Décisions :
- nouvelle cible de lien `feature://<scope>/<id>` (dépôt courant) ou `feature://<dépôt>/<scope>/<id>` (autre dépôt), admise dans `knowledge_applies`, `knowledge_proposes` et `knowledge` ;
- la normalisation des URI laisse intacte toute valeur qui a déjà un schéma `xxx://` ;
- `impacts feature://...` résout la fiche dans l'index des fiches (sans hub) ; `check-links` ajoute `retired`, `not_reference`, `external` (ce dernier ne fait pas échouer `--strict`) et réutilise `unknown` et `applies_draft` ;
- `search`, `publish` et `link --relation` inchangés (un lien vers une fiche s'écrit à la main).

Fichiers : `.ai/scripts/knowledge.sh` et miroir template, guide `business-knowledge.md` et miroir, fixture (variante C, 9e argument `type`), test `test-knowledge-business-links.sh`, fiche.

Résultats, relancés en session principale avec les codes de retour réels (tous 0) : `test-knowledge-business-links` (nouveaux cas : impacts local et externe, 4 problèmes `feature://`, `--strict` non bloqué par un lien externe seul), `test-knowledge-workflow`, `test-knowledge-source-contract`, `test-template-jinja-raw-braces` PASS ; `check-dogfood-drift`, `check-features`, `check-feature-docs`, `check-feature-freshness --worktree --strict` OK ; shellcheck sans avertissement ; miroir template identique octet pour octet. Essai manuel : un lien `feature://` mal formé est signalé « fiche absente de l'index » par `check-links` sans interrompre le contrôle, et refusé avec un message explicite par `impacts`. Suite complète non lancée.

## 2026-11-26 — validation complète (hors relecture)

- Titre de la fiche élargi (il ne parlait que du hub) ; `progress.phase` passée à `test`.
- Suite unitaire : 111/111 PASS (`tests/run-unit-tests.sh`, 263 s). Smoke test PASS. Non-régression : `BASELINE: ok reason=suite-verte`.
- Phase 1 : `check-shims`, `check-skills-parity`, `check-agent-config`, `check-ai-references`, `check-features --no-write`, `check-feature-coverage`, `check-text-hygiene`, `check-dogfood-drift` OK ; `check-touches-breadth` avertissement général sans mention de cette fiche. Hygiène des fichiers non suivis vérifiée à part (aucun caractère invisible ni chemin personnel).
- Phase 3 : `check-feature-docs --strict workflow/knowledge-business-rule-links` PASS ; aucun bloqueur.
- Phase 3 bis : `check-review-evidence` = `missing reason=aucune-preuve` → pas encore « Prêt à livrer » : une relecture du delta (aic-review) reste à faire.

## 2026-11-26 — ronde de correction après relecture

Constats de la relecture (`review/2026-11-26-58b56f76.md`), tous confirmés :
1. Sans `yq`, les listes en bloc sous `external_refs` étaient perdues. Correction : `knowledge.sh` complète l'index (même détection de `yq` que `build-feature-index.sh`) par une seule passe awk sur les fiches, qui lit les trois clés en forme en bloc et en ligne dans le premier frontmatter. Sans effet avec `yq`. Guide corrigé : les deux formes sont lues.
2. Un échec de l'index des fiches devenait un index vide. Correction : `load_feature_index_json` propage l'échec ; `impacts` et `check-links` s'arrêtent avec « index des fiches indisponible » (erreur JSON sur stderr en `--json`) ; `search` avertit sur stderr et continue sans propositions.
3. URI `feature://` mal formée non bloquante. Correction : règle unique jq `feature_uri_parts` (2 ou 3 segments non vides en `^[a-z0-9][a-z0-9._-]*$`), utilisée par `check-links` (problème `invalid`, bloquant en `--strict`) et par `impacts` (refus explicite). Conséquence : les majuscules ne sont plus admises dans ces URI.

Tests ajoutés (`test-knowledge-business-links.sh`) : résultats identiques sans `yq` (PATH restreint) pour `impacts` et `check-links` ; constructeur d'index en échec (`impacts`, `check-links`, `--strict`, `search`) ; quatre URI mal formées. Le cas « lien externe seul, `--strict` non bloqué » reste vert.

Résultats (codes réels) : test métier, test-knowledge-workflow, test-knowledge-source-contract, test-template-jinja-raw-braces, check-dogfood-drift, check-features --no-write, check-feature-docs --strict, check-feature-freshness --worktree --strict, shellcheck : tous 0. Suite complète non relancée.
