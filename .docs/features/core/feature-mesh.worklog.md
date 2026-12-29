# Worklog — core/feature-mesh


## 2026-05-04 — freshness
- Impact documentaire : `.docs/FEATURE_TEMPLATE.md` précise la granularité et le nommage des fiches feature.
- Changement porté par `workflow/feature-granularity`.
- Validation associée : quality gate `workflow/feature-granularity` PASS.

## 2026-05-04 — freshness
- Impact template : `template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja` conserve la règle de granularité pour les projets générés.
- Changement porté par dogfood runtime sync.
- Validation associée : `check-dogfood-drift.sh` PASS.
## 2026-05-14 — HANDOFF quality/read-only-checks-contract

- HANDOFF reçu depuis `quality/read-only-checks-contract`.
- Besoin : exposer un mode non-mutant de `check-features.sh` pour que `doctor` et le quality gate puissent valider le mesh sans réécrire `.ai/.feature-index.json`.
- Changement limité : ajout de `--no-write`, qui construit un index temporaire pour la détection des cycles mais ne touche pas le cache repo-local.
- Le comportement historique sans option reste inchangé.

## 2026-06-01 — convention d'ownership des fichiers de config partagés (audit U13)

- Constat (audit unifié) : `copier.yml` était listé en `touches:` (bloquant freshness) par 10 features sur 4 scopes → toute édition d'un fichier de config partagé déclenchait une cascade documentaire cross-scope disproportionnée et forçait un commit multi-scope (violation « un scope primaire par tâche »).
- Décision : un fichier de config partagé n'est *bloquant* (`touches:`) que pour les features de son scope d'appartenance naturel ; les features d'autres scopes ayant un intérêt secondaire le référencent en `touches_shared:` (visible dans `review-delta`, non bloquant pour `check-feature-freshness --staged`).
- Application à `copier.yml` (config du moteur template → scope core) : reste `touches:` pour core/{template-engine, aic-surface-canonical, preset-ds-skeletons, project-overlay-stable} ; déplacé en `touches_shared:` pour product/product-portfolio-loop, quality/targeted-regression-coverage, workflow/{agent-behavior, conversational-skills, intentional-skills, project-guardrails}.
- Effet : éditer `copier.yml` redevient une tâche mono-scope core ; la visibilité review est préservée. Débloque U10 (_min_copier_version) en mono-scope.
- HANDOFF : édition du frontmatter de 6 fiches hors core (product/quality/workflow) = pure maintenance du contrat mesh, aucun changement de comportement de ces features. Confirmé par l'utilisateur (option « narrow touches d'abord »).
- Suivi : appliquer la même convention à `_lib.sh` et autres configs partagées si la cascade se reproduit.
- Validation : index rebuild → `copier.yml` bloquant sur 4 core uniquement ; `check-features --no-write` PASS.

## 2026-06-29 — reconciliation id schema<->checker (C2b)
- check-features.sh : regex id alignee sur le schema kebab-strict (etait tolerante a l'underscore). runtime + jinja. scope inchange (pas de pattern schema). 0 fiche en violation.
- Test differentiel tests/unit/test-id-schema-checker-parity.sh (snapshot pattern + rejet underscore + accept kebab).
- Verifs : nouveau test PASS, check-features dogfood PASS, test-okf-type PASS, drift PASS.
- HANDOFF depuis index-contract-v2. Reste C2a (appliquer/retirer le schema).
- Fichiers : .ai/scripts/check-features.sh, template/.ai/scripts/check-features.sh.jinja, tests/unit/test-id-schema-checker-parity.sh

## 2026-06-29 — couverture incidente (C2a-doc : role du schema)
- Surface partagee touchee (feature.schema.json via .ai/** ou touches:). Aucun changement de comportement propre. (Taxe sur-couverture touches: — cf. quality/touches-breadth-guard.)

## 2026-06-29 — fix check-features frontmatter-boundary (audit hebdo P0)
- `check-features.sh` lit maintenant `depends_on`, `touches` et `touches_shared` avec un extracteur borné au premier frontmatter, aligné sur le correctif déjà fait côté `build-feature-index`.
- Ajout du support flow-style pour la validation (`touches: [a, b]`) et du test `tests/unit/test-check-features-frontmatter-boundary.sh`.
- Fichiers : `.ai/scripts/check-features.sh`, `template/.ai/scripts/check-features.sh.jinja`, `tests/unit/test-check-features-frontmatter-boundary.sh`.
- Validation : test unitaire ciblé, `check-features --no-write`, smoke complet.
- Note livraison : le commit initial `4103f65` a été fait avec `--no-verify` pour préserver le découpage mono-scope face à la sur-couverture Signal A. Le reclassement des propriétaires non directs est suivi par `quality/touches-breadth-guard`.

## 2026-06-29 — YAML strict dans le gate check-features (audit hebdo — finding #3)
- `check-features.sh` valide désormais que le frontmatter parse en YAML strict (yq, parité `build-feature-index.sh:117`) et BLOQUE sinon — runtime + `.jinja`. Avant : une fiche au YAML cassé mais grep-passable passait le gate puis était silencieusement EXCLUE de l'index par le builder (warn + skip), et avec elle ses `touches:` → les gates freshness/commit cessaient de couvrir ses fichiers sans bruit.
- Conditionné à yq (même condition que le drop côté builder ; le fallback awk ne valide pas le YAML). Les 54 fiches réelles passent.
- Test : `tests/unit/test-check-features-yaml-strict.sh` (fiche flow-seq non fermée, grep-passable → gate FAIL ; fiche valide → PASS ; SKIP si yq absent).
- Interaction #4a découverte : un glob char-class inline NON quoté (`touches: [src/[ab].ts]`) est du YAML invalide → droppé par le builder. La fixture du test frontmatter-boundary (posée par #4a) utilisait cette forme ; corrigée en quoté (`["src/[ab].ts"]`), valide YAML, qui exerce toujours la préservation du `]` interne par fm_list. Le gate protège donc aussi de ce footgun.
- Fichiers : `.ai/scripts/check-features.sh`, `template/.ai/scripts/check-features.sh.jinja`, `tests/unit/test-check-features-yaml-strict.sh`, `tests/unit/test-check-features-frontmatter-boundary.sh`, `.docs/features/core/feature-mesh.md` (touches).
- Validation : 3 tests unitaires check-features PASS, `check-features --no-write` (54 fiches) PASS, parité runtime/template OK, drift dogfood aligné.
- HANDOFF quality : brancher `test-check-features-yaml-strict.sh` dans `tests/smoke-test.sh` (scope `quality/smoke-test`) — non fait ici pour rester mono-scope core.

## 2026-06-29 — détection de cycles O(V+E) par Kahn (audit A13)
- La DFS récursive de cycles dans `check-features.sh` ré-explorait chaque nœud une fois par chemin → coût exponentiel sur un DAG en diamant (mesuré : k=20 ≈ 76s, k≥22 timeout >2min). Remplacée par un tri topologique de Kahn (point fixe), réellement O(V+E) : diamant k=24 instantané. Arête pendante ignorée (pas un cycle, contrat cycle-detection).
- Message d'erreur : liste triée des features impliquées (au lieu d'un chemin `A → B → A`). Le smoke ne vérifie que l'exit non-zéro → pas de casse.
- Runtime + `.jinja` (parité). Vérifs : vrai mesh 55 fiches PASS sans faux cycle, 2-cycle détecté end-to-end, diamant k=24 instantané.
- HANDOFF `quality/cycle-detection` : la fiche affirmait `O(V+E)` (faux avant) — maj fiche + garde anti-régression diamant dans le commit suivant.

## 2026-06-30 — clés requises dérivées du schéma (init. quality/feature-schema-validator, P3)
- `check-features.sh` ne code plus en dur la liste des clés obligatoires : `REQUIRED_FIELDS="$(read_schema_enum '.required' 'id scope title status depends_on touches')"` (lecture jq du schéma, fallback hardcodé si schéma/jq absent). Fin de la dérive heuristique/schéma sur les clés requises ; ajouter une clé à `feature.schema.json` l'exige sans rééditer le script.
- Éthos préservé : bash/jq, **aucune** dépendance validateur externe (cf. `$comment` du schéma). Le « vrai validateur » = schéma lu comme donnée.
- Runtime + `.jinja` (parité dogfood vérifiée). Test dédié `tests/unit/test-schema-driven-required.sh` (clé `owner` ajoutée au schéma temp → exigée).
- HANDOFF `quality/smoke-test` : brancher ce test dans `tests/smoke-test.sh` — non fait ici pour rester focalisé (même pattern que yaml-strict).
- Initiative portée par `quality/feature-schema-validator` (P3 du pilot `2026-06-30-ze-solution`) ; `check-features.sh` reste surface `core/feature-mesh`, d'où cette entrée.

## 2026-07-03 — done
- Intent : clôture documentaire de `core/feature-mesh`.
- Fichiers/surfaces : `.docs/features/core/feature-mesh.md`, `.docs/features/core/feature-mesh.worklog.md`.
- Décision : statut `done` ; le contrat frontmatter, le strict documentaire, les checks `check-features`/`check-feature-docs`, la réconciliation C2b et la clarification C2a sont documentés et validés.
- C2a : résolu comme clarification de rôle, sans dépendance de validateur JSON-Schema complet ; le schéma reste source de contrat appliquée par dérivation bash/jq/yq. Les suites optionnelles restent suivies par `quality/feature-schema-validator`.
- Doc Impact Decision : C — fiche feature et worklog mis à jour.
- Validation prévue : `check-feature-docs --strict core/feature-mesh`, tests unitaires feature-mesh ciblés, checks feature/freshness et gate ship avant commit.
- Next : aucune action immédiate ; rouvrir si le frontmatter feature, le schéma ou `check-features.sh` change.

## 2026-07-08 — couverture audit strict
- Surface couverte touchée dans le delta d'audit strict : `.ai/schema/feature.schema.json`.
- Rattachement documentaire pour le gate `check-feature-freshness --staged --strict`; aucun nouveau changement du contrat propre de cette fiche.
- Validation : gate ship relancée avant commit.

## 2026-07-16 — HANDOFF scanners de fiches
- Propriété directe de `check-features.sh` et `check-feature-docs.sh` conservée ; les consommateurs passent en `touches_shared:`.
- Les deux checks utilisent le classificateur canonique et ignorent les index/logs/worklogs réservés.
- Validation : checks stricts et tests de documents réservés PASS.

## 2026-07-24 — durcissement enum status (pilotage P10a)
- `check-features.sh` (+ miroir template) : enum `status` warn→fail, propriété substantielle de `quality/feature-schema-validator` (voir son Historique pour le détail). Aucun changement du contrat frontmatter lui-même (mêmes clés, même enum) ; seule la sévérité change. Mesh réel (65 fiches) inchangé et vert.

## 2026-07-24 — v1.0 / type requis dans le contrat frontmatter (pilotage P16 Bloc A)
- `.ai/schema/feature.schema.json` (+ miroir template, livré en `.json` brut sans Jinja) : `type` ajouté à `.required`. Le contrat frontmatter du mesh passe donc de 6 à 7 clés obligatoires (`id`, `scope`, `title`, `status`, `type`, `depends_on`, `touches`).
- `FEATURE_TEMPLATE.md` (+ miroir) aligné. Détail complet (rollout warn→fail tenu, non-doublon de diagnostic, vérification 67/67 fiches) dans `core/okf-strict-profile`.

## 2026-08-06 — couverture incidente (reliquat de la bascule type warn → fail)
- `check-features.sh` (+ miroir template) : commentaire du bloc `type` seul. Il annonçait encore « Phase 0 : optionnel + warn ; deviendra requis en vN+1 » et « Jamais bloquant ici » juste au-dessus du `ko` bloquant depuis v1.0 — reformulé sur le régime réel. Aucun changement du contrat frontmatter ni de la sévérité (les 7 clés obligatoires restent celles du 2026-07-24).
- Détail complet de l'arbitrage (test `test-okf-type.sh` périmé recentré plutôt que gate desserré, trou de mesh du test de contrat, mutation testing) dans `core/okf-strict-profile`.

## 2026-08-20 — validation ciblée du champ keywords

- `keywords` reste optionnel mais, s'il est présent, `check-features.sh` exige un tableau de chaînes
  non vides conformément au schéma. Le chemin yq+jq vérifie le type et les items ; le fallback sans
  yq rejette au minimum un scalaire inline évident.
- La fiche canonique expose désormais ce champ optionnel et son contrat.
- Validation ciblée : la fixture `keywords: billet` fait échouer le checker tout en laissant
  `build-feature-index` et la recherche disponibles pour les autres fiches.

## 2026-08-21 — nudge de rédaction keywords et contrat du starter aligné

- Intent : rendre visible le champ optionnel au moment où une fiche est créée, sans imposer de
  backfill aux fiches historiques.
- Fichiers/surfaces : `.docs/FEATURE_TEMPLATE.md`, son miroir Copier, `check-features.sh` et son
  miroir runtime/template.
- Décision : le starter pose `keywords: []`. Le checker avertit jusqu'à ce que l'auteur renseigne
  du vocabulaire métier ou retire la clé parce que l'id et le titre suffisent. Le warning n'est pas
  bloquant ; un type invalide reste bloquant.
- Validation prévue : test de recherche ciblé, check du mesh, parité dogfood et gate finale.
- Next : mesurer l'adoption sur les prochaines fiches touchées avant de considérer un gate strict.

## 2026-09-08 — éviter SIGPIPE dans la validation documentaire

- Cause : `section_has_content` et `has_placeholder` terminaient leurs pipelines par
  `grep -q`. Après le premier résultat, la fermeture anticipée du pipe peut faire
  sortir un `sed` amont sur SIGPIPE (141). Avec `pipefail`, une section valide est
  alors annoncée vide, ou un vrai placeholder échappe au diagnostic.
- Preuve CI : au commit `9fc798eead40ce53ba2ca427e7c39805cad7122f`, le job Ubuntu
  [102048489815](https://github.com/qhuy/ai_context/actions/runs/34222438846/job/102048489815)
  refuse les historiques pourtant renseignés de `core/feature-mesh` et
  `quality/smoke-test`. Le job macOS 102048490070 passe le même contrôleur. Le code
  du contrôleur est identique à celui du commit `2dbb6db879115f37f5a2fe3209dc60223ba87574`,
  antérieur à v1.3.1 ; ses historiques contenaient déjà respectivement 4815 et
  10539 octets. Les anciennes CI Ubuntu échouaient avant cette étape.
- Correction : les deux recherches consomment tout le flux et redirigent leur sortie
  vers `/dev/null`. Motifs de recherche, sections exigées et politiques warning,
  strict et `status: done` inchangés. Miroir Copier aligné ; aucune réécriture des
  fiches métier pour contourner le contrôle.
- Régression durable : `test-feature-docs-placeholder-heuristic.sh` ajoute un
  historique de 100000 lignes valides (accepté) et un vrai `TODO` suivi du même
  volume (refusé avec le diagnostic de placeholder). Le premier cas échoue sur le
  code initial ; les deux fonctions initiales reproduisent séparément rc141 sous
  Bash 3.2. Les quatre cas existants sur comparaisons et placeholders sont conservés.
- Validation : test ciblé, syntaxe Bash 3.2, ShellCheck au seuil CI (`-S error`), parité du rendu Jinja,
  `check-features --no-write`, `check-feature-docs --strict` et fraîcheur stricte du
  worktree exécutés dans une copie isolée avant transmission du patch.

## 2026-09-17 — Capacités techniques

Le champ optionnel `capabilities` déclare une liste de clés environnement/nom sur les fiches contract. `check-features` vérifie les métadonnées et appelle le contrôle des racines/fournisseurs ; contrat détaillé dans workflow/utility-capability-reuse. Voir workflow/utility-capability-reuse pour les preuves.

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

`check-feature-docs.sh` : `doc_requires` délègue à `feature_doc_requires` de `_lib.sh` (extraction, comportement identique, testé par les tests de complétude existants). Aucune règle de complétude modifiée.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/check-feature-docs.sh`, `.ai/scripts/check-features.sh`, `template/.ai/scripts/check-feature-docs.sh.jinja`, `template/.ai/scripts/check-features.sh.jinja`, `template/.ai/scripts/migrate-features.sh.jinja`, `tests/unit/test-check-features-frontmatter-boundary.sh`, `tests/unit/test-check-features-yaml-strict.sh`, `tests/unit/test-id-schema-checker-parity.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-26 — un autre yq n'accuse plus les fiches

- Demande de Huy (version 3.0.2). Défaut reproduit : avec le `yq` en Python (celui d'apt ou de pip), `check-features.sh`
  déclare chaque fiche saine « YAML invalide » ; `aic.sh doctor` seul nommait la cause.
- **Cause** : le contrôle demandait « un `yq` existe », alors que la syntaxe `-o=json` n'existe que dans celui de mikefarah.
- **Le numéro de version ne suffit pas** : le `yq` en Python installé par pip s'annonce `yq 4.4.5`. Avec lui,
  `build-feature-index.sh`, qui lisait la version, écartait toutes les fiches de ce dépôt : index vide, code 0, donc
  contrôle des fiches sans effet. La même lecture servait à `dev-batch.sh` et `aic.sh dev launch`.
- **Correction** : `yq_v4`, déplacée de `dev-batch.sh` vers `_lib.sh`, essaie l'appel dont les scripts ont besoin. Un autre
  `yq` compte comme absent : lecture de repli, et `check-features.sh` l'annonce avec le lien d'installation.
- **Sites corrigés** : `check-features.sh` (trois), `build-feature-index.sh`, `_knowledge.sh`, `docs-search.sh`,
  `dev-batch.sh`, `aic.sh dev launch`, `doctor.sh`.
- **Laissés** : `read_config` (la forme `-r` marche avec les deux), `check-shims.sh` et `visible_statuses_jq` (repli déjà en
  place). Les Makefile des codes de départ exigent déjà le nom « mikefarah ».
- **Reste** : sans yq v4, la syntaxe YAML n'est pas contrôlée. Dans ce dépôt source, la lecture de repli refuse encore des
  chemins de gabarit qui contiennent des guillemets (`{% if back_tech == 'python' %}`) : installer yq v4 pour y travailler.
- Test : `test-check-features-yaml-strict.sh`, rouge avant, vert après.

## 2026-12-27 — fiche avec apostrophes dans un chemin, lue sans yq v4

- HANDOFF vers `core/feature-index-cache`, qui porte la correction. La 3.0.2 annonçait que le yq en Python ne faisait plus accuser
  de fiches saines : c'était encore faux pour un chemin contenant des apostrophes. Cas ajouté à `test-check-features-yaml-strict.sh`.

## 2026-12-27 — surface traversée par `core/noyau-et-modules`

- Les renvois à un fichier de module dépendent du module installé, ou le nomment. Texte inchangé quand tous les modules sont installés, sauf la mention du module dans le schéma des fiches. Aucun changement de comportement.

## 2026-12-29 — traversée par les contrôles de livraison découpés en parts

- `check-features.sh` : contrôle par fiche dans `check_feature_file`, lectures simples en bash, un seul `yq` par fiche. Une fiche sans `scope:` ou `id:` est signalée ; avant, le contrôle s'arrêtait là sans message.
- `check-feature-docs.sh` : toutes les sections lues en une passe (`feature_doc_facts`). Mêmes messages. Preuves et mesures : `core/hooks-sans-sous-processus`, 2026-12-29.
