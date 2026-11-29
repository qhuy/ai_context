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

## 2026-11-27 — relecture Codex de la pile v1.21 et ronde de correction

Relecture croisée de toute la pile (`main...origin/aic/workflow-liens-v1-21-04`, gpt-5.6-sol, high) : « go avec réserves ». Les quatre constats non relus du lot 1 (P1, N1, P2, P4) sont vérifiés levés en session (guide, section « Agents et routines automatiques » ; test des renvois, cas négatifs). Constats de cette relecture, tous vérifiés dans le code :

1. Le statut présentait les propositions de fiches `deprecated` ou `archived` comme en cours (seul `done` était exclu). Correction : mêmes statuts exclus que `knowledge.sh` dans les quatre copies d'`aic-status` ; deux cas ajoutés à `test-business-knowledge-pointers.sh`.
2. `knowledge.neighbor_repos` écrit en style flux était ignoré sans avertissement : chaque lien devenait `external` et `--gate` passait sans rien vérifier. Correction : `_read_yaml_map` (`_lib.sh` et miroir) lit le style flux sur une ligne et signale le style flux sur plusieurs lignes. Test : même résultat qu'en style bloc et `--gate` bloquant ; avertissement ; le test échoue avec l'ancien lecteur.
3. `features-for-path --with-docs` ajoutait les lignes de règles hors budget. Correction : lignes comptées, marqueur au-delà ; le test échoue avec l'ancien script.
4. Espaces finaux sur `base:`/`head:` des preuves : écrits par `adverse-review.sh` en revue du delta non commité (152 lignes déjà sur `main`) ; hors de cette pile, non corrigé ici.

Traces chez les propriétaires traversés (`_lib.sh`, `features-for-path.sh`) : ligne d'historique pour les fiches `done`, entrée de worklog pour les fiches actives.

## 2026-11-27 08:13 — auto
- Fichiers modifiés :
  - tests/unit/test-knowledge-neighbor-repos.sh

### Vérification Codex de la ronde (`--previous`, « go avec réserves ») et seconde ronde

Levés : P1 (statut), P2 pour le style flux sur une ligne. Restaient : N1 (style flux sur plusieurs lignes, simple avertissement : `--gate` passait), P3 (l'en-tête de la fiche hors budget ; test toléré à 1 400 octets pour 1 200), P4 (espaces finaux, préexistant, hors pile).

- N1 : le style flux sur plusieurs lignes est lu ; une table jamais fermée rend le code 3, propagé par `project_config_map` puis `neighbor_map_json` ; `check-links` (avec ou sans `--gate`) et `impacts` s'arrêtent avec « knowledge.neighbor_repos illisible » (`neighbor_repos_unreadable` en `--json`). La configuration propre d'un voisin illisible donne une table de voisins vide pour ce voisin.
- P3 : l'en-tête, les lignes de règles et 30 octets pour le marqueur de troncature comptent dans le budget ; le test exige un bloc des fiches d'au plus 1 200 octets pour une limite de 1 200.
- Contre-preuve : les nouveaux cas échouent avec la version de la première ronde.
- Incident : une apostrophe dans un commentaire placé dans le programme awk entre apostrophes a cassé `_lib.sh` ; les hooks, qui chargent ce fichier, refusaient alors toute commande. Réparé par une commande lancée hors des hooks, puis `bash -n`.

### Vérification Codex de la seconde ronde (« go avec réserves ») et troisième ronde

Levés : P1, P2 et l'ancien N1 (table en flux sur plusieurs lignes). Restaient : nouveau N1 (un commentaire dans une table en flux produisait un nom de dépôt invalide, ignoré : le vrai voisin devenait `external`, `--gate` passait), P3 (introduction, note et rappels hors budget), P4 (espaces finaux).

Correction de la famille « configuration partiellement comprise → contrôle faussement vert », pas seulement du cas :
- commentaires de fin de ligne retirés dans une table en flux ;
- un nom de dépôt invalide dans la configuration du dépôt courant fait échouer `check-links` et `impacts` (`neighbor_map_json … strict`) : tout découpage incompris donne un nom invalide, donc une erreur, jamais un voisin perdu en silence. La configuration propre d'un voisin reste tolérante (avertissement).
- P3 : introduction et note retirées du budget au départ, rappel « fiche déjà injectée » omis s'il ne tient plus ; le test mesure toute la sortie du contexte (au plus 1 200 octets pour 1 200).
- P4 : espaces finaux retirés des preuves ajoutées par cette pile ; la génération (`adverse-review.sh`, scope core) reste à corriger à part.
- Contre-preuve : le test échoue avec la version de la seconde ronde.

### Troisième relecture Codex (« go avec réserves ») et quatrième ronde ciblée

Levés : P1 à P6. Nouveau N1 (major) confirmé par une sonde sur `{depot-b: "../b}suffix", depot-c: ../c}` : le lecteur rendait `depot-b=../b` et oubliait `depot-c`, code 0 ; une fiche absente de `depot-c` devenait `external` et `--gate` passait.

Décision de l'utilisateur : corriger puis publier. Correction de la famille « configuration partiellement comprise → contrôle faussement vert » :
- `_read_yaml_map` lit le style flux caractère par caractère en tenant compte des guillemets (un guillemet n'ouvre une chaîne qu'en début de nom ou de valeur, donc `../l'appli` reste lisible) ;
- toute forme non comprise est refusée avec le code 3 sans écrire de paire : accolade ou crochet imbriqués, texte après l'accolade fermante ou après une chaîne citée, entrée vide, sans nom, sans « : » ou sans valeur ; le message d'une table jamais fermée mentionne aussi le guillemet non fermé ;
- test : accolade citée (les deux dépôts sont lus, `--gate` échoue sur la fiche absente) et sept formes refusées (`check-links`, `--gate`, `impacts` échouent, `neighbor_repos_unreadable`) ;
- contre-preuve : le test échoue avec le lecteur de la troisième ronde, qui acceptait les sept formes avec le code 0.

## 2026-11-27 10:00 — auto
- Fichiers modifiés :
  - tests/unit/test-knowledge-neighbor-repos.sh

### Relecture Codex de la quatrième ronde (« go avec réserves ») et cinquième ronde ciblée

Levés : P1 à P7. Nouveau N1 (major) confirmé par sonde : en style bloc, le lecteur s'arrêtait au premier guillemet d'une valeur citée sans reconnaître les échappements YAML (`"../b\"copy"` → `../b\`, `'../l''appli'` → `../l`, code 0) ; le voisin devenait indisponible, catégorie non bloquante, et `--gate` passait.

Décision de l'utilisateur : corriger puis publier. Correction de la famille :
- un seul décodeur de chaînes citées pour les deux styles : `\"` et `\\` entre guillemets doubles, guillemet simple doublé entre guillemets simples ; tout autre échappement, ou du texte après la chaîne, est refusé ;
- le style bloc refuse désormais (code 3) au lieu de sauter en silence : entrée sans « : » ou sans valeur, valeur imbriquée ou commençant par un indicateur YAML, entrée plus indentée que la première ; une clé qui n'est ni une table en bloc ni une table en flux est refusée ;
- les paires ne sont écrites qu'en fin de lecture : un refus n'en laisse aucune ;
- test : dossiers réels contenant un guillemet et une apostrophe, lus exactement en bloc et en flux (`--gate` échoue sur la fiche absente) ; huit formes du style bloc refusées (`check-links`, `--gate`, `impacts`) ;
- contre-preuve : le test échoue avec le lecteur de la quatrième ronde, qui acceptait les huit formes avec le code 0.

## 2026-11-27 10:29 — auto
- Fichiers modifiés :
  - tests/unit/test-knowledge-neighbor-repos.sh

### Relecture Codex de la cinquième ronde (« go avec réserves ») et sixième ronde : grammaire étroite

Levés : P1 à P8. Deux nouveaux constats majeurs reproduits par sonde : N1, `depot-b: - ../b` (et `? ../b`, `: ../b`) lus comme chemins avec le code 0, donc voisin indisponible et `--gate` faussement vert ; N2, `{depot-b: "../b #copie"}` refusé à tort, le « # » cité étant pris pour un commentaire.

Constat de méthode : troisième ronde de suite sur le même lecteur, chaque relecture trouvant une nouvelle forme YAML mal comprise. Décision de l'utilisateur : grammaire étroite, une entrée par ligne seulement, puis publier, avec une règle d'arrêt fixée d'avance (publier si la relecture ne trouve aucun faux vert ; une réserve qui refuse à tort une configuration valide, ou mineure, part en 1.21.1 avec une ligne dans le CHANGELOG).

- `_read_yaml_map` : liste blanche, style bloc seul (contrat dans la fiche) ; style en flux et décodage des échappements retirés ; seule autre forme admise : `{}` ; tout le reste rend le code 3 avec la consigne d'écrire une entrée par ligne ; un nom invalide est refusé dès la lecture (message « nom invalide »), un nom en double aussi ;
- `knowledge.sh` : commentaire de `neighbor_map_json` aligné (le contrôle du nom reste une seconde barrière) ;
- guide `business-knowledge.md`, `.ai/config.yml`, CHANGELOG et MIGRATION : une entrée par ligne ;
- test : trois formes reconnues (commentaires, noms cités, chemins cités contenant « # » ou l'autre guillemet, sur de vrais dossiers), `{}`, quatorze formes refusées dont `- ../b`, `? ../b`, `: ../b` et les tables entre accolades non vides ;
- contre-preuve : le test échoue avec le lecteur de la cinquième ronde (table entre accolades acceptée) ; ce lecteur rendait `- ../b`, `? ../b` et `: ../b` comme chemins avec le code 0.

## 2026-11-27 — septième ronde : fermer les faux verts à la décision

- `knowledge.sh` : avec une liste de voisins non vide, `external` et `neighbor_unavailable` comptent en mode strict ; message « (non bloquant) » retiré ;
- `_lib.sh` : clé répétée et clé en bloc sans entrée refusées ; mention de la clé sous une forme non lue refusée par `project_config_map` ; commentaire « bloc ou flux » corrigé ;
- test : cas bloquants et non bloquants, entrée perdue simulée, cinq formes refusées et quatre clés non lues ;
- contre-preuve : le test échoue avec la version précédente (`neighbor_unavailable` passait `--strict`), et aussi avec le seul lecteur précédent ;
- guide, CHANGELOG, MIGRATION, configuration commentée alignés.

## 2026-11-27 — huitième ronde : la garantie ne dépend plus du lecteur

- `knowledge.sh` : en mode strict tout problème compte, `external` et `neighbor_unavailable` compris, avec ou sans liste ;
- tests : lien externe sans liste et table `{}` bloquants en strict, clé déclarée deux fois (rapport de la septième relecture), code 0 hors mode strict ; cas « lien externe seul » inversé ;
- contre-preuve : les deux tests échouent avec la version précédente ;
- lecteur `_lib.sh` inchangé ; guide, gate, configuration commentée, CHANGELOG et MIGRATION alignés.

## 2026-11-27 — chemins des voisins hors des fichiers versionnés

- `knowledge.sh` : `neighbor_map_json` lit `.ai/neighbors.local` ou `AI_CONTEXT_NEIGHBOR_REPOS` en bash simple, liste blanche ; clé `neighbor_repos` restante refusée ; messages de blocage avec le geste attendu ;
- `_lib.sh` : `_read_yaml_map` et `project_config_map` supprimés (identique à `origin/main`) ;
- `.ai/.gitignore` et son miroir ignorent `neighbors.local` ; pas de gabarit `.example` (le format tient en une ligne, documentée dans le guide) ;
- test des dépôts voisins réécrit ; contre-preuve : il échoue avec la version précédente ;
- guide, gate, configuration commentée, getting-started, CHANGELOG et MIGRATION alignés.

## 2026-11-27 — publication v1.21.0

- relectures des septième à neuvième rondes rangées sous `knowledge-business-rule-links/review/` ; validation complète verte (114 tests, essai de fumée, rendus) sur le delta de la neuvième ;
- ajouts postérieurs à cette validation, documentaires seulement : preuve de la neuvième relecture, limites connues au CHANGELOG, cette entrée.

## 2026-11-27 — traversée par workflow/knowledge-rule-copy-campaign (lot 1)

- Guide `.ai/workflows/business-knowledge.md` (+ jinja) : nouvelle section « Retrouver les copies d'une référence » (signatures `copy_terms`/`copy_values`, commande `knowledge copies`), renvoi depuis « Reprise des fiches existantes » et ligne du tableau « Retrouver ». Règles de rédaction, liens et `check-links` inchangés ; `test-business-knowledge-pointers.sh` et `test-knowledge-business-links.sh` verts sans modification.

## 2026-11-27 12:50 — auto
- Fichiers modifiés :
  - .ai/workflows/business-knowledge.md

## 2026-11-27 — traversée par workflow/knowledge-rule-copy-campaign (lot 2)

- Guide `.ai/workflows/business-knowledge.md` (+ jinja) : nouvelle section « Campagne de reprise d'une famille » (classement passage par passage, contrôle `knowledge copies --check`, deux écritures permises après un code 0, divergences jamais tranchées, dépôt voisin jamais écrit) ; « Reprise des fiches existantes » ne refuse plus la campagne et y renvoie ; ligne ajoutée au tableau « Retrouver ».
- Gabarit `.docs/pilots/0000-template-reprise.md` (+ jinja) : tableau « Classement des candidates » ; « Copies identiques remplacées par un lien » devient « Copies fidèles reprises » (plage, référence, texte avant, renvoi après, contrôle). Sections exigées par `test-business-knowledge-pointers` inchangées.
- Contrat de cette fiche inchangé ; contrat de la campagne : `workflow/knowledge-rule-copy-campaign`.

## 2026-11-27 — surface traversée par `workflow/knowledge-rule-copy-campaign` (lot 3)

- `tests/unit/test-knowledge-neighbor-repos.sh` : la forme de `external_refs.knowledge_not_copy` est contrôlée par `check-features` comme `knowledge_applies` et `knowledge_proposes` (cas mal formé ajouté). Guide `.ai/workflows/business-knowledge.md` (et miroir) : section « Copies restantes », ligne « Copies restantes sans lien ? » du tableau « Retrouver », configuration partagée `copies_strict`. Ligne de gate `check-links --gate --copies` (`.ai/workflows/quality-gate.md`, `.ai/quality/QUALITY_GATE.md`, miroirs). Cette fiche n'évolue pas.

## 2026-11-28 — plan de test, de vérification et de validation

- Annexe `knowledge-business-rule-links/plan-de-validation.md` : trois niveaux (tests automatisés, vérification sur un vrai projet en lecture seule, validation humaine), avec critères d'acceptation et décision de clôture.
- Tests du niveau 1 rejoués le 2026-11-28 avec ceux des deux autres chantiers : `UNIT_TESTS: ok total=19 passed=19 failed=0` (macOS seulement ; Linux et Windows non vérifiés).
- Relecture Codex du plan (`go avec réserves`) : constats 1 et 2 corrigés, défauts reportés en 1.21.1 ajoutés au plan (section 0) et au `resume_hint` ; V7 (serveur de base documentaire) reçoit une requête et un critère d'échec.

## 2026-11-28 — niveau 2 du plan de validation

- Copies jetables de bobv2 et bob-cadrage mises à jour de v1.19.0 vers `main` ; projets réels jamais écrits.
- V1 à V5 verts. V2 corrigé dans le plan : un lien `feature://` s'écrit à la main (`knowledge link` ne vise que le hub) ; les deux liens posés au pilote du 2026-11-26 passent le schéma et `check-links`.
- V6 partiel : la recherche affiche la règle liée sans changer le classement ; `features-for-path.sh --with-docs` sur `IBilletterieFrontService.cs` n'affiche pas « règle appliquée », la limite de taille étant consommée par la fiche classée première et ses dépendances. Script hors du périmètre `workflow` : correction à décider avec l'utilisateur (HANDOFF).
- V7 en échec : `read_feature` (bobv2, `back/attribution-beneficiaire-billet-webservice`) ne rend pas `external_refs` ; `search_features` fait remonter la référence. Correction dans le dépôt du serveur, ou décision consignée.
- `knowledge search` : arrêt en code 126 sur bobv2 (`line 899: /usr/bin/jq: Argument list too long`), même cause pour `knowledge impacts` d'une règle du hub. Corrigé dans `knowledge.sh` avec la fiche `workflow/knowledge-rule-copy-campaign` (test `test-knowledge-large-index.sh`).
- Constaté dans la copie de bobv2, sans rapport avec la mise à jour (identique avant et après) : 7 fiches sans en-tête YAML et une dépendance `depends_on` cassée (`back/listing-2nd-marche-type-seance-secteur`).

## 2026-11-28 10:46 — auto
- Fichiers modifiés :
  - .ai/workflows/business-knowledge.md
  - .docs/pilots/0000-template-reprise.md

## 2026-11-28 10:54 — auto
- Fichiers modifiés :
  - .ai/workflows/business-knowledge.md

## 2026-11-28 11:01 — auto
- Fichiers modifiés :
  - .ai/workflows/business-knowledge.md

## 2026-11-28 — Guide : corrections du lot 1 de `workflow/knowledge-reference-extraction`
- Fichiers modifiés : `.ai/workflows/business-knowledge.md`, `.docs/pilots/0000-template-reprise.md` et leurs miroirs `template/`.
- Section « Créer la référence d'un projet » seulement (propriété de `workflow/knowledge-reference-extraction`) : vérification contre le code indépendante avant la signature métier, valeurs de fidélité présentées comme garde-fou, recensement des projets consommateurs avant le retrait d'une ancienne référence. Le reste du guide est inchangé. Preuve : `knowledge-reference-extraction/review/2026-11-28-84b93e11-lot1.md`.

## 2026-11-28 — Guide : deuxième correction du lot 1 de `workflow/knowledge-reference-extraction`
- Fichiers modifiés : `.ai/workflows/business-knowledge.md`, `.docs/pilots/0000-template-reprise.md` et leurs miroirs `template/`, section « Créer la référence d'un projet » seulement : révision du code lue nommée, rapatriement en brouillon, gabarit aligné sur toutes les candidates. Preuve : `knowledge-reference-extraction/review/2026-11-28-d85238a0-lot1.md`.

## 2026-11-29 — Guide : lot 3 de `workflow/knowledge-reference-extraction`
- Fichiers modifiés : `.ai/workflows/business-knowledge.md`, `.docs/pilots/0000-template-reprise.md` et leurs miroirs `template/`. Section « Référence non relue et incohérences ouvertes » ajoutée ; « Créer la référence d'un projet » : étape 5 « Publier » (signée ou non relue, le rapport de vérification valant relecture croisée), rapatriement par l'un des deux parcours ; gabarit : ligne « Vérification contre le code » portant la relecture croisée.

## 2026-11-29 — Guide : rapport de vérification scellé (lot 3 de `workflow/knowledge-reference-extraction`)
- Fichiers modifiés : `.ai/workflows/business-knowledge.md`, `.docs/pilots/0000-template-reprise.md` et leurs miroirs. « Référence vérifiée » : la signature cite un rapport de vérification ; nouvelle sous-section « Rapport de vérification » (révision, production, empreinte, `knowledge fingerprint`) ; ligne `Révision du code lue :` à l'extraction ; gabarit : en-tête du rapport.

## 2026-11-29 — Guide : rapport de vérification, contenu minimal
- Fichiers modifiés : `.ai/workflows/business-knowledge.md`, gabarit de pilotage et miroirs : `production_incoherence:`, section « Éléments vérifiés », extracteur le plus récent ; limite « forme, pas justesse » (lot 3 de `workflow/knowledge-reference-extraction`).
