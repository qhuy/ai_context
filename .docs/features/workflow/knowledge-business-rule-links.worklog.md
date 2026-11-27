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

## 2026-11-27 — chantier liens v1.21, lot 1 (guide, renvois, revue, gate)

- Lancement : message humain explicite (chantier autonome, trois lots, une seule version, relecture croisée Codex) ; cadrage `.docs/frames/2026-11-27-liens-regles-metier-v1-21.md`.
- `aic.sh dev launch liens-v1-21 workflow/knowledge-business-rule-links` refusé par deux conditions (fiche en phase `test` sur `origin/main`, `delivery.pr_draft` absent) : lots menés en session, même discipline (gate, relecture croisée, décisions inscrites), branches empilées.
- Guide : sections « Agents et routines automatiques », « Référence vérifiée », « Cycle d'une proposition », « Plusieurs dépôts », « Reprise des fiches existantes » ; en-tête élargi. Miroir template régénéré (seul écart : `docs_root`).
- Renvois d'une ligne : `document-feature` (création, mise à jour, audit, règles non négociables), `feature-new`, `feature-update`, `feature-done` (preuve exigée), `feature-audit` (`refresh`), skills `aic-document-feature` et `aic-frame` (4 copies chacun), `FEATURE_TEMPLATE` (2 copies), revue `business` et `documentation`, `quality-gate.md` Phase 1 (`check-links` informatif), `QUALITY_GATE.md` (frontière auto/humain).
- Traces propriétaires : une ligne d'Historique dans `workflow/intentional-skills`, `workflow/feature-id-naming-guard`, `quality/gate-strict-perimeter`, `core/aic-review-application-skill`, `workflow/feature-audit`.

| Comportement | Test |
|---|---|
| Sections du guide citées par les renvois présentes (runtime et miroir) | `tests/unit/test-business-knowledge-pointers.sh` |
| Priorité sur une consigne locale qui demande de résumer | `tests/unit/test-business-knowledge-pointers.sh` |
| Renvoi présent dans chaque procédure, skill, revue, gate et leur miroir | `tests/unit/test-business-knowledge-pointers.sh` |
| Aucun renvoi ne recopie le guide | `tests/unit/test-business-knowledge-pointers.sh` |
| `check-links` cité par la gate et exécutable sans hub | `tests/unit/test-business-knowledge-pointers.sh` ; essai manuel `aic.sh knowledge check-links` (code 0) |
| Commandes citées exécutables (`impacts feature://…`, `search`) | essai manuel, codes 0 et 1 attendus |

Rouge constaté sur la base (avant les éditions) : « guide : section « Agents et routines automatiques » absente ».

### Lot 1 — ronde de correction après relecture Codex (gpt-5.6-sol, high, `blocked`)

Constats, tous confirmés et corrigés :
1. Étape 4 contradictoire avec « Quand créer une fiche métier » : branche explicite par critère (aucun critère → la règle reste ; critère 1 ou 2 → référence créée en `draft`, citée, vérifiée par son propriétaire ; critère 3 → fichier de pilotage).
2. Priorité étendue à une « instruction de session » : limitée aux consignes du projet (prompt de routine, gabarit, procédure locale) ; face à une instruction explicite de l'utilisateur, signaler le conflit avant d'écrire.
3. Fiche abîmée par des insertions prises pour des remplacements (doublons hors-périmètre, invariant, validation, handoff, historique) : réparée.
4. Renvois qui recopiaient la logique (revue, document-feature, feature-new, feature-update, feature-done, aic-frame, QUALITY_GATE) : réduits au déclencheur et à la section ; nouvelle section « Constats de revue » dans le guide ; le test refuse toute suite de sept mots du guide dans une surface de renvoi, avec un cas négatif qui doit être détecté.

Résultats : `test-business-knowledge-pointers` PASS, shellcheck 0 ; suite complète avant correction : 112/112 PASS (219 s), smoke PASS.

### Lot 1 — relecture de vérification (Codex, `--previous`, `blocked`) et règle d'arrêt

Constat levé : P3 (fiche réparée). Non levés : P1 (condition 3 sans référence), P2 (portée de la priorité), P4 (détecteur de recopie partiel) ; nouveau : N1 (référence `draft` citée par `knowledge_applies`). La règle d'arrêt du lancement (une ronde de correction, puis une relecture de vérification) est atteinte : le lot part en PR brouillon « non abouti ». Les quatre constats sont tout de même corrigés, sans nouvelle relecture Codex :
- P1 et N1 : issue unique par condition ; condition 1 ou 2 → la règle reste applicable dans la fiche, la référence proposée est liée par `knowledge_proposes`, jamais `knowledge_applies`, puis suit le cycle ; condition 3 → aucune référence créée par l'agent, fichier de pilotage ; « Quand créer une fiche métier » et « Cycle d'une proposition » alignés.
- P2 : priorité bornée aux consignes locales de niveau inférieur (prompt de routine, gabarit, procédure du projet) ; une instruction système, développeur, utilisateur ou de session n'est jamais remplacée.
- P4 : détecteur appliqué au contenu complet des surfaces runtime, miroirs et gabarits de fiche, sans préfiltre ; deux cas négatifs (miroir, recopie sur plusieurs lignes).
Résultat : `test-business-knowledge-pointers` PASS, shellcheck 0.

## 2026-11-27 — chantier liens v1.21, lot 2 (dépôts voisins, rappel par chemin, schéma, mode strict)

- Réutilisation (`.ai/rules/utility-reuse.md`) : les lecteurs de configuration sans yq vivent dans `_lib.sh` (`project_config_list`, `_read_yaml_list`) ; extension par `_read_yaml_map` et `project_config_map`, même précédence, plutôt qu'un lecteur local à `knowledge.sh`.
- Identité d'une fiche : (racine réelle, scope, id), pour que deux dépôts qui se citent sous des noms différents se retrouvent dans `impacts`.
- `--gate` plutôt qu'un changement de sens de `check-links` ou de `--strict` : les appels existants gardent leur comportement.

| Comportement | Test |
|---|---|
| Sans liste : `external`, `--strict` non bloqué, impacts locaux seulement | `test-knowledge-neighbor-repos.sh` |
| Voisin présent : fiche absente (`unknown`, `repo`), brouillon appliqué | `test-knowledge-neighbor-repos.sh` |
| Voisin déclaré absent : `neighbor_unavailable`, non bloquant | `test-knowledge-neighbor-repos.sh` |
| Impacts croisés depuis les deux dépôts | `test-knowledge-neighbor-repos.sh` |
| Nom invalide ignoré avec avertissement ; voisin jamais écrit | `test-knowledge-neighbor-repos.sh` |
| `--gate` informatif, bloquant avec `links_strict: true`, variable prioritaire | `test-knowledge-neighbor-repos.sh` |
| `features-for-path --with-docs` : lignes de règle, absentes sans lien ou sans `--with-docs` | `test-knowledge-neighbor-repos.sh` |
| `check-features` : quatre formes invalides signalées, non bloquant | `test-knowledge-neighbor-repos.sh` |
| Schéma : description des deux clés, JSON valide | `jq empty` ; `check-dogfood-drift` |

Résultats ciblés : `test-knowledge-neighbor-repos`, `test-knowledge-business-links`, `test-knowledge-workflow`, `test-knowledge-source-contract`, `test-template-jinja-raw-braces`, `test-business-knowledge-pointers` PASS ; shellcheck (avertissements) sans nouveau constat ; `check-dogfood-drift`, `check-features --no-write`, `check-text-hygiene`, `check-feature-docs --strict`, `check-feature-freshness --staged --strict` OK.

### Lot 2 — ronde de correction après relecture Codex (gpt-5.6-sol, high, `blocked`)

1. Exécution d'un script du dépôt voisin (bloquant) : le voisin n'exécute plus rien ; ses fiches et sa configuration sont copiées dans un dossier temporaire et lues par le constructeur d'index du dépôt courant (`neighbor_feature_index`). Test : constructeur piégé dans le voisin, jamais exécuté depuis l'autre dépôt, voisin inchangé.
2. Contrat de la fiche contradictoire (schéma, résolution des voisins) : Périmètre, Invariants et Contrats alignés sur le comportement livré.
3. Avertissement de forme dépendant du hub : règle unique des URI `feature://` déplacée dans `_knowledge.sh` (`KNOWLEDGE_FEATURE_URI_JQ`), utilisée par `knowledge.sh` et par `check-features.sh` directement sur l'index. Test : hub indisponible, avertissement toujours émis, non bloquant.
Suite complète avant correction : 113/113 PASS (247 s), smoke PASS.

## 2026-11-27 — chantier liens v1.21, lot 3 (renvois P2/P3, recherche, glossaire)

- Renvois d'une ligne : `dev-plan.md` (phase Surfaces), skills `aic-dev`, `aic-pilot`, `aic-status`, `aic-onboard` (4 copies chacun) ; le test des renvois couvre ces surfaces (présence, sections citées, aucune recopie du guide).
- Gabarit `.docs/pilots/0000-template-reprise.md` (divergences, questions métier, temps humain, copies remplacées), cité par le guide et par `aic-pilot`.
- `features-search.sh` : champ JSON additif `rules` (présent seulement quand la fiche porte un lien) et lignes texte ; classement inchangé.
- Commande de `aic-status` exécutée telle qu'écrite (code 0, aucune proposition en cours dans ce dépôt).
- Réserve du lot 2 (N1, alias d'un même dépôt) corrigée : un checkout n'est lu qu'une fois ; test ajouté.

| Comportement | Test |
|---|---|
| Règles liées dans `features-search` (JSON et texte), classement identique, fiche sans lien inchangée | `tests/unit/test-features-search-rules.sh` |
| Golden de recherche inchangé | `tests/unit/test-features-search-quality.sh` |
| Renvois P2/P3 présents, sections citées, aucune recopie ; gabarit de reprise et sa citation | `tests/unit/test-business-knowledge-pointers.sh` |
| Alias d'un même dépôt : impacts sans doublon | `tests/unit/test-knowledge-neighbor-repos.sh` |

## 2026-11-27 — chantier liens v1.21, lot final (release v1.21.0)

- PR ouvertes : lot 1 https://github.com/qhuy/ai_context/pull/27 (non abouti), lot 2 https://github.com/qhuy/ai_context/pull/28 (empilée sur le lot 1). Les URL sont consignées ici plutôt que par un commit sur chaque branche de lot, pour garder la pile linéaire.
- Réserves de la relecture du lot 3 corrigées : la commande `aic-status` des propositions en cours propage l'échec de `build-feature-index.sh` et ignore une liste vide. Essais : sortie `a/pleine`, `a/ligne` sur un index fabriqué (liste vide, close et `external_refs` chaîne écartées), code 1 quand le constructeur échoue ; code 0 sans proposition sur ce dépôt.
- `CHANGELOG.md` [1.21.0], `MIGRATION.md` (reprise opportuniste, consignes locales à vérifier, dépôts voisins facultatifs), `PROJECT_STATE.md`.
- Relecture Codex du lot final : go avec réserves (commande `aic-status` sans test automatisé, trace Codex manquante dans `core/codex-skills-install`, phrase de `MIGRATION.md` plus large que le contrat). Ronde de correction : test de la commande sur les quatre copies (absent, null, liste vide, chaîne vide, `[]`, liste, liste en ligne, fiche close, `external_refs` chaîne, constructeur en échec), ligne d'Historique dans `core/codex-skills-install`, phrase de migration bornée aux consignes de niveau inférieur.
