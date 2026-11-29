---
frame_id: "2026-11-29-regle-validee-a-implementer"
status: "validated"
scope_probable: "core puis workflow"
route: "feature"
level: "high"
evidence: "Lecture de .ai/workflows/business-knowledge.md (main et lot feat/regles-metier-code-fait-foi non commité), .ai/scripts/knowledge.sh:841-843,860-873,920-933,1057,1527,1750, .ai/schema/feature.schema.json (enum status, pas de freshness), .ai/workflows/feature-done.md:14-41, .ai/workflows/quality-gate.md:38, recensement rg des lectures de status dans .ai/scripts, features-for-path.sh sur les surfaces visées. Décisions utilisateur du 2026-11-29 : deux axes (cycle de vie, exactitude), tous deux écrits dans la fiche."
next_hint: "Fiches créées le 2026-11-29 : core/feature-reference-lifecycle-accuracy (lot 1) puis workflow/knowledge-rule-planned-then-verified (lot 2, bloqué par le lot 1). Suite : planifier le lot 1 (aic-dev-plan)."
created_at: "2026-11-29"
updated_at: "2026-11-29"
---

# Frame 2026-11-29-regle-validee-a-implementer — Cycle de vie et exactitude d'une référence de règle métier

## Intention

Décision utilisateur du 2026-11-29 : toute règle métier a sa propre
référence, même appliquée par un seul livrable ; pendant la reprise, le code
fait foi. Reste le cas d'une règle **nouvelle**, sans code : sa référence
naît au cadrage, est validée par son propriétaire, puis les livrables s'y
relient par `knowledge_applies`. Aucun développement avant cette validation.
À la clôture du livrable qui l'implémente, la référence doit être vérifiée
contre le code, sinon la clôture est bloquée.

Ce statut remplace l'exception « la fiche suffit, la référence est extraite
à la livraison », bloquée en revue croisée parce que rien ne garantissait
l'extraction. Le lot `feat/regles-metier-code-fait-foi` retire cette
exception et annonce ce statut comme lot suivant ; il ne touche ni au
contrôle des liens ni à la clôture.

En discutant ce statut, l'utilisateur a élargi le modèle : une référence
porte deux états distincts, son **cycle de vie** (où en est la fiche) et
l'**exactitude** de son contenu (peut-on s'y fier, les livrables la
suivent-ils).

Non-objectifs : changer le parcours d'extraction d'une règle déjà codée ;
changer les règles du hub de connaissances (voir « Non couverts ») ; modifier
le serveur de consultation, qui vit hors de ce dépôt.

## Décisions

- 2026-11-29, utilisateur : l'état « validée, à implémenter » est porté par
  une nouvelle valeur de `status`, lisible dans l'en-tête, plutôt que calculé
  depuis la trace.
- 2026-11-29, utilisateur : deux axes. Le cycle de vie reste dans `status`,
  avec une valeur nouvelle `planned` (au lieu de `validated`, pour réserver
  « validé » à l'exactitude). L'exactitude est un nouveau champ `accuracy`.
- 2026-11-29, utilisateur : `accuracy` est **écrit dans la fiche**, pas
  calculé. Raisons retenues : les outils ne voient pas tout (ils ne savent
  pas si le code de chaque livrable est réaligné), un état calculé
  afficherait « aligné » faute de constat ; un état écrit est un engagement
  humain, daté dans l'historique du dépôt, lisible sans outil. Trois
  conditions l'encadrent (voir « Garde-fous de l'exactitude »).

## Challenge

### Le critère de vérification demandé ne vaut que pour le hub

La demande pose « vérifiée = `freshness.status: verified` avec
`freshness.evidence` ». Ce couple n'existe que pour une règle du hub
(`.ai/schema/knowledge.schema.json`, objet `freshness`). Une fiche
`.docs/features/reference/<id>.md` n'a pas de champ `freshness`
(`.ai/schema/feature.schema.json`, liste des propriétés) : sa vérification
est déjà définie par une ligne de relecture qui cite un rapport de
vérification contre le code (`.ai/workflows/business-knowledge.md`,
« Référence vérifiée » et « Rapport de vérification »), calculée par
`.ai/scripts/_knowledge-review.sh`.

Décision de cadrage : pour une référence en fiche, « vérifiée contre le
code » garde sa définition actuelle. Ajouter un champ `freshness` aux fiches
créerait une seconde vérité.

### Aucun des états actuels ne convient

| État actuel de la référence | Ce qui se passe pour une règle validée sans code | Preuve |
|---|---|---|
| `status: draft` | tout `knowledge_applies` vers elle est signalé `applies_draft` | `knowledge.sh:925` |
| `status: active` | `check-links --reviews` exige relecture croisée, bandeau « non relue » et section d'incohérences ; bloquant par défaut | `knowledge.sh:841-843`, `quality-gate.md:38` |

### La gate passe avant que la fiche soit `done`

`feature-done` lance la gate en Phase 2, puis écrit `status: done` en
Phase 4 (`.ai/workflows/feature-done.md:20-41`). La Phase 1 exige
`progress.phase` `review` ou `done` (`feature-done.md:15`) : c'est ce signal
que le contrôle de clôture doit lire.

### Le contrôle des liens ne sait pas se limiter au changement en cours

`check-links` n'accepte que `--hub`, `--json`, `--strict`, `--gate`,
`--copies` et `--reviews` (`knowledge.sh:860-873`) : il contrôle tout le
dépôt. La troisième condition (bloquer seulement celui qui modifie la
référence) demande donc une option nouvelle. `aic.sh:266`
(`changed_files_for_report`) liste déjà les fichiers du changement : à
réutiliser après lecture de `.ai/rules/utility-reuse.md`.

### Deux nouveautés de schéma traversent deux scopes

Recensement `rg` des lectures de `status` dans `.ai/scripts/` : 16 scripts.
Ceux dont le comportement dépend d'une liste fermée de statuts :

| Lecture | Fichier | Propriétaire | Risque si `planned` est ignoré |
|---|---|---|---|
| Énumération du schéma | `.ai/schema/feature.schema.json` | `core/okf-strict-profile`, `core/feature-mesh` | fiche refusée |
| Contrôle bloquant de l'énumération | `check-features.sh:243-258` (et `:318`) | `core/feature-mesh` | fiche refusée |
| Worklog scellé si statut hors `draft`/`active` | `auto-worklog-flush.sh:75,92` | `workflow/auto-worklog` | la validation puis la vérification ne sont plus journalisées |
| Frontmatter non patché si hors `draft`/`active` | `auto-progress.sh:90` | `workflow/auto-progress-file-filter` | la progression n'est plus suivie |
| Reprise : seulement `active` ou `draft` | `resume-features.sh:94`, `aic.sh:304` | `workflow/resume-index-freshness`, `core/aic-surface-canonical` | la référence à vérifier disparaît de la reprise |
| Audit par scope | `audit-features.sh:83` | à vérifier | référence absente de l'audit |
| Contrôles des liens et des relectures | `knowledge.sh:678-743,842,925,1057,1527,1750` | `workflow/knowledge-publish-search-link`, `workflow/knowledge-business-rule-links` | voir « Contrôle à la clôture » |
| Calcul de l'état de relecture | `_knowledge-review.sh` | `core/aic-shell-knowledge-reference-review` | bandeau et relecture mal interprétés |
| Recherche | `features-search.sh` | `core/feature-intent-retrieval` | état non affiché |

Les lectures produit (`product-status.sh`, `product-review.sh`,
`check-product-links.sh`) comptent les fiches liées à une initiative ;
`planned` et `accuracy` sont réservés aux types `reference` et `contract`,
qui ne portent pas d'initiative produit. Hypothèse — à vérifier à
l'implémentation : aucun changement nécessaire.

## Analyse

### Axe 1 — Cycle de vie (`status`)

| Valeur | Sens | Les livrables peuvent | Développement |
|---|---|---|---|
| `draft` | règle en rédaction | `knowledge_proposes` seulement | interdit |
| `planned` (nouvelle) | règle décidée, pas encore codée ; exige une trace de validation valide | `knowledge_applies` | autorisé |
| `active` | règle en vigueur, le code l'applique | `knowledge_applies` | — |
| `deprecated` | remplacée par une autre référence, vers laquelle elle renvoie | rien (`retired`) | — |
| `archived` | abandonnée sans remplaçante, par exemple prévue mais jamais codée | rien (`retired`) | — |

`planned` n'est permis que pour `type: reference` ou `type: contract` ;
`check-features.sh` le refuse sur tout autre type.

Transitions :

1. **Création → `draft`** : au cadrage, faute de référence, l'agent rédige
   la référence (`## Règle`, `## Périmètre`, `## Exceptions`) avec la mention
   visible « Règle nouvelle, sans code existant » à la place de la ligne
   `Révision du code lue`.
2. **`draft` → `planned`** : le propriétaire valide ; la trace est créée
   dans le même changement ; les livrables passent de `knowledge_proposes` à
   `knowledge_applies`.
3. **`planned` → `draft`** : toute modification du texte après validation
   périme la trace (empreinte différente). La règle est re-validée, ou
   repasse en brouillon et les liens redeviennent `knowledge_proposes`.
4. **`planned` → `active`** : après l'implémentation, une vérification
   contre le code (étape 4 d'« Extraire une règle du code ») produit un
   rapport scellé à une révision, cité par une relecture signée ou croisée.
5. **`planned` ou `active` → `deprecated`** : remplacée.
6. **`draft` ou `planned` → `archived`** : abandonnée.
7. **`active` → `planned`** : une proposition validée qui change une règle
   en vigueur et demande du code nouveau (« Cycle d'une proposition ») ;
   elle redevient `active` à la nouvelle vérification.

### Axe 2 — Exactitude (`accuracy`, nouveau champ)

Une seule valeur à la fois : la plus grave qui s'applique, dans cet ordre.

| Ordre | Valeur | Sens | Mécanisme existant qu'elle résume |
|---|---|---|---|
| 1 | `conflict` | des fiches ou des parties du code appliquent des versions contradictoires | tableau `## Incohérences ouvertes`, rempli par l'extraction et la recherche des copies |
| 2 | `to_validate` | règle décrite d'après le code, pas validée par le métier ; valeur par défaut de toute référence reprise | bandeau « non relue par le métier », relecture croisée |
| 3 | `to_propagate` | règle tranchée, livrables et code pas encore alignés | propositions ouvertes (`knowledge_proposes`), copies divergentes à reprendre, livrables en attente d'une règle `planned` |
| 4 | `aligned` | tout est cohérent : règle validée, livrables alignés | relecture signée, aucune incohérence ouverte, aucune copie restante |

Limite assumée : un conflit n'est trouvé que là où l'on regarde. La recherche
des copies compare les textes des fiches ; une contradiction dans le code
n'est trouvée que par celui qui extrait la règle.

### Combinaisons

| Situation | `status` | `accuracy` |
|---|---|---|
| Règle nouvelle en rédaction | `draft` | `to_validate` |
| Règle nouvelle validée, pas encore codée | `planned` | `to_propagate` |
| Règle reprise du code, pas encore relue | `active` | `to_validate` |
| Reprise où le code ou les fiches se contredisent | `active` | `conflict` |
| Métier a tranché, livrables pas encore repris | `active` | `to_propagate` |
| Tout est cohérent | `active` | `aligned` |

Combinaisons refusées par `check-features.sh` : `draft` avec
`to_propagate` ou `aligned` (rien n'est encore décidé) ; `planned` avec
`to_validate` (une règle prévue a été validée) ou `aligned` (rien n'est
encore codé). `deprecated` et `archived` gardent leur dernière valeur, sans
contrôle.

### Qui valide, et la trace

Le propriétaire de la règle (personne ou équipe), ou sur sa décision écrite.
Jamais l'agent seul : même règle que pour la signature
(`business-knowledge.md`, « Extraire une règle du code », étape 5).

Trace du passage `draft` → `planned`, sur le modèle du rapport de
vérification :

- un fichier de validation dans `<id>/review/`, avec un en-tête YAML :
  `kind: validation`, `validator:`, `decision:` (ticket, compte rendu ou
  cadrage), `reference_sha256:` (empreinte donnée par `aic.sh knowledge
  fingerprint`) ;
- une ligne visible dans `## Historique / décisions` qui le cite :
  `- 2026-11-30 : règle validée, à implémenter, par metier-crm — `<id>/review/2026-11-30-validation.md`.`

Une fiche `planned` sans trace valide est signalée `validation_invalid`
(motif : trace absente, en-tête incomplet, empreinte différente, validateur
qui est un modèle ; même table de fournisseurs que la relecture croisée).
L'outil contrôle la forme, pas la justesse : celui qui valide répond de la
décision.

### Garde-fous de l'exactitude

1. **Qui écrit quoi.** L'agent peut seulement aggraver l'état quand il
   constate un problème (passer à `conflict` en trouvant une contradiction,
   à `to_propagate` en ouvrant une proposition). `aligned` et toute sortie
   de `conflict` sont des décisions humaines, consignées par une ligne datée
   et signée de `## Historique / décisions`, comme la signature métier.
2. **Seules les contradictions certaines sont relevées.** Problème
   `accuracy_mismatch`, motif indiqué :
   - `aligned` ou `to_propagate` alors que `## Incohérences ouvertes` porte
     une ligne (devrait être `conflict`) ;
   - `aligned` alors qu'un livrable porte encore `knowledge_proposes` vers
     la référence, ou qu'elle est `planned` ;
   - `aligned` ou `to_propagate` sans relecture signée ni décision consignée.
   L'absence d'`accuracy` reste informative dans les deux contrôles pendant
   la fenêtre de migration, même pour une référence modifiée.
   Le contrôle ne prétend pas juger le reste, notamment l'alignement du code.
3. **Le blocage vise celui qui modifie la référence.** Nouvelle option
   `check-links --changed` : `accuracy_mismatch` et `validation_invalid`
   bloquent seulement pour une référence modifiée par le changement en
   cours ; les autres sont signalés sans bloquer. L'appel de la gate
   (`.ai/workflows/quality-gate.md:38` et son miroir, scope `quality`,
   HANDOFF) passe `--changed`, sinon l'invariant ne tient pas.

### Contrôle à la clôture

Emplacement : `aic.sh knowledge check-links`, déjà lancé par la gate
(`quality-gate.md:38`), et non `feature-done.md`.

- Nouveau problème `applies_unverified` : un livrable dont
  `progress.phase` vaut `review` ou `done`, ou dont `status` vaut `done`,
  porte `knowledge_applies` vers une référence `planned`. Bloquant pour le
  livrable en cours de clôture, quel que soit `--changed` : c'est lui qui
  est dans le changement.
- Rangé avec les contrôles de relecture (`--reviews`), donc bloquant par
  défaut en gate (`knowledge.reviews_strict`). Le ranger avec les liens le
  laisserait informatif hors `links_strict`.
- `knowledge_applies` vers `planned` n'est pas `applies_draft`.
- Une référence `planned` n'entre pas dans les manques « non relue »
  (`cross_review_missing`, `banner_missing`, `issues_section_missing`,
  `unreviewed_reference`) : le filtre `knowledge.sh:841-843` l'exclut comme
  `draft`.
- `feature-done.md` reçoit au plus une ligne de renvoi en Phase 3, à côté de
  la ligne « Règle métier » (`feature-done.md:28`) ; la logique reste dans
  le script. Une procédure lue par l'agent n'est pas un contrôle exécuté :
  c'est la faiblesse qui a fait bloquer l'exception précédente.

### Effets sur les commandes

| Commande | Effet attendu |
|---|---|
| `features-search.sh` | affiche statut et exactitude en mots (« prévue, pas encore codée », « à valider », « en conflit », « à répercuter », « alignée ») ; champs JSON `status` (existe) et `accuracy` |
| `knowledge search` (hub) | aucun changement : les règles du hub gardent leur contrat |
| `knowledge impacts <lien>` | affiche statut et exactitude de la référence ; marque les livrables en phase `review`/`done` qui seraient bloqués |
| `knowledge copies` / `check-links --copies` | une référence `planned` reste inventoriée (`knowledge.sh:1527,1750`) ; une copie divergente trouvée sur une référence `aligned` est signalée `accuracy_mismatch` à relire |
| `check-links --reviews` | ajoute `validation_invalid`, `applies_unverified`, `accuracy_mismatch` ; exclut `planned` des manques « non relue » ; option `--changed` |
| Inventaire en début de tour, reprise, worklog | `planned` traité comme ouvert, à l'égal de `active` |
| Serveur de consultation (hors dépôt) | doit lire et afficher `status` et `accuracy` ; HANDOFF vers son dépôt |

### Lien avec le bandeau « non relue »

`accuracy: to_validate` et le bandeau `> Règle décrite d'après le code, non
relue par le métier.` disent la même chose. Le bandeau reste, pour le
lecteur du corps. Le bandeau est compatible avec `to_validate` et avec
`conflict` : un conflit sur une référence non relue est normal, et l'agent
ne retire jamais le bandeau. `accuracy_mismatch` relève un bandeau présent
avec `to_propagate` ou `aligned`, ou absent avec `to_validate` sur une
référence `active`.

### Reprise des références existantes

Les références publiées avant ce changement n'ont pas `accuracy`. Une
migration outillée (`aic migrate`, comme `okf-type`) le pose d'après l'état
lisible : incohérence ouverte → `conflict` ; bandeau → `to_validate` ;
relecture signée → `to_propagate`, jamais `aligned` (décision humaine). Le
contrôle de l'absence reste informatif pendant une fenêtre de migration,
puis devient bloquant.

### Compatibilité

- Projets consommateurs : schéma, contrôles et lecteurs arrivent ensemble
  par `copier update` ; version mineure du template (nouvelle valeur et
  nouveau champ = changement de contrat).
- Dépôt voisin plus ancien : son `check-links` lit une référence `planned`
  d'un autre dépôt comme ni brouillon ni close, donc sans problème, et ne
  bloque pas la clôture. Risque accepté, documenté.

### Parité runtime / template

Chaque fichier runtime modifié a son miroir sous `template/` : schéma,
`check-features.sh`, `_knowledge-review.sh`, `knowledge.sh`,
`auto-worklog-flush.sh`, `auto-progress.sh`, `resume-features.sh`,
`aic.sh`, `features-search.sh`, script de migration,
`business-knowledge.md`, `feature-done.md` si la ligne est ajoutée. Échapper
`${#…}` en `{% raw %}` ; contrôler par `check-dogfood-drift`.

## Incertitudes classées

| Catégorie | Point | Traitement |
|---|---|---|
| Hypothèse de travail | Le passage à `active` exige un rapport par un autre modèle que l'implémenteur, comme aujourd'hui | conservé |
| Décision (revue adverse du 2026-11-30) | La validation préalable porte sur le texte, pas sur le code : le passage `planned` → `active` suit l'un des deux parcours existants, signé (sans bandeau) ou non relu (bandeau, `to_validate`) ; aucune exception nouvelle | fiche workflow, § Décisions |
| Risque accepté | Un second livrable en phase `review` est bloqué tant que la règle reste `planned` | voulu |
| Risque accepté | `aligned` affirme ce que les outils ne vérifient pas (le code des livrables) | assumé : engagement humain signé |
| Risque accepté | Un dépôt voisin non mis à jour ne bloque pas | documenté |
| À valider plus tard | Durée de la fenêtre de migration d'`accuracy` | au plan du lot core |
| À valider plus tard | Propriétaire de `audit-features.sh` ; lectures produit sans changement | au plan du lot concerné |
| À valider plus tard | Lecture des deux champs par le serveur de consultation | HANDOFF vers son dépôt, après le lot workflow |

## Non couverts

- Règles du hub : leur contrat (`published`, `freshness`) ne change pas.
- Péremption d'une référence vérifiée quand le code change : fiche
  `workflow/knowledge-reference-staleness` (cadrage du même jour). Point de
  contact : une référence périmée pourrait passer `to_validate` ; à arbitrer
  dans cette fiche, pas ici.

## Plan

Deux lots, un scope chacun, dans cet ordre.

**Lot 1 — core** : les deux champs existent et sont reconnus.
1. Schéma : `planned` dans l'énumération de `status` ; champ `accuracy`
   (`conflict`, `to_validate`, `to_propagate`, `aligned`) ; les deux
   réservés à `reference`/`contract`.
2. `check-features.sh` : énumérations, restriction de type, combinaisons
   refusées, absence d'`accuracy` informative pendant la migration.
3. `_knowledge-review.sh` : lecture de la trace de validation (fichier,
   en-tête, empreinte, validateur non modèle).
4. `features-search.sh`, `aic.sh` (reprise, inventaire) : `planned` ouvert,
   statut et exactitude affichés.
5. Migration `aic migrate` qui pose `accuracy` sur les références existantes.
6. Tests unitaires et miroirs.

HANDOFF vers le lot 2 : contrat des deux champs et du lecteur de validation.

**Lot 2 — workflow** : le cycle est contrôlé.
1. `knowledge.sh` : `check-links` et `--reviews` (`validation_invalid`,
   `applies_unverified`, `accuracy_mismatch`, exclusion des manques
   « non relue »), option `--changed`, `impacts`.
2. `auto-worklog-flush.sh`, `auto-progress.sh`, `resume-features.sh` :
   `planned` ouvert.
3. `business-knowledge.md` : section « Cycle de vie et exactitude d'une
   référence » (axes, transitions, trace, garde-fous, contrôle) ; ligne de
   renvoi dans `feature-done.md` (HANDOFF `workflow/intentional-skills`).
4. Scénario de bout en bout, tests, miroirs.

## Critères d'acceptation

- `check-features.sh` accepte `planned` et `accuracy` sur une référence, les
  refuse sur une fiche `type: feature`, et refuse les combinaisons interdites.
- Une référence `planned` avec trace valide accepte `knowledge_applies` sans
  `applies_draft` ni manque « non relue ».
- `planned` sans trace, avec un texte modifié après validation, ou validé
  par un modèle : `validation_invalid`.
- Un livrable en phase `review` qui applique une référence `planned` fait
  échouer `check-links --gate --reviews` par défaut.
- Après vérification et passage en `active`, la même gate passe.
- `aligned` avec une incohérence ouverte : `accuracy_mismatch`, bloquant
  avec `--changed` si la référence est modifiée, signalé sinon.
- Le worklog d'une référence `planned` n'est pas scellé.
- La migration ne pose jamais `aligned`.

## Checks

- Scénario de bout en bout dans un dépôt d'essai (fixture
  `tests/fixtures/business-knowledge-corpus.sh`) : `draft`/`to_validate` →
  livrable en `knowledge_proposes` → validation (`planned`/`to_propagate` +
  trace) → passage en `knowledge_applies` → livrable en phase `review` →
  gate bloquée → rapport de vérification et relecture → `active` → gate
  verte → `status: done` → décision humaine `aligned`.
- Second scénario, reprise : référence extraite `active`/`to_validate` →
  copie divergente trouvée → `conflict` → décision métier → `to_propagate`
  → campagne → `aligned`.
- Cas limites : texte modifié après validation ; validateur « claude » ;
  `planned` sans trace ; `planned` sur une fiche de livrable ; `aligned`
  avec incohérence ouverte, dans et hors du changement ; deux livrables sur
  la même règle ; `planned` puis `archived` ; `reviews_strict: false` rend
  le blocage informatif.
- `tests/unit/test-knowledge-business-links.sh`,
  `test-knowledge-reference-review.sh`, tests de `check-features.sh`, du
  worklog et de la migration, `check-dogfood-drift`,
  `check-feature-docs --strict`.

## Proposition de fiches (à créer après confirmation)

**Lot 1** — `core/feature-reference-lifecycle-accuracy`
- Titre : « Cycle de vie et exactitude d'une référence de règle métier dans le schéma des fiches »
- `depends_on` : `core/okf-strict-profile`, `core/feature-mesh`,
  `core/aic-shell-knowledge-reference-review`
- `touches` : la fiche et son worklog
- `touches_shared` : `.ai/schema/feature.schema.json`,
  `.ai/scripts/check-features.sh`, `.ai/scripts/_knowledge-review.sh`,
  `.ai/scripts/features-search.sh`, `.ai/scripts/aic.sh`,
  `.ai/scripts/migrate-features.sh`, et leurs miroirs

**Lot 2** — `workflow/knowledge-rule-planned-then-verified`
- Titre : « Valider une règle métier avant son code, la vérifier à la clôture et suivre son exactitude »
- `depends_on` : `core/feature-reference-lifecycle-accuracy`,
  `workflow/knowledge-business-rule-links`,
  `workflow/knowledge-reference-extraction`
- `touches` : la fiche et son worklog,
  `tests/unit/test-knowledge-rule-lifecycle.sh` (scénarios de bout en bout)
- `touches_shared` : `.ai/scripts/knowledge.sh`,
  `.ai/scripts/auto-worklog-flush.sh`, `.ai/scripts/auto-progress.sh`,
  `.ai/scripts/resume-features.sh`, `.ai/workflows/business-knowledge.md`,
  et leurs miroirs

Références métier liées : aucune (les fiches outillent le cycle, elles
n'appliquent pas de règle métier).
