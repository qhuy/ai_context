# Worklog — workflow/knowledge-rule-copy-campaign

## 2026-11-27 — création

- Feature créée via `.ai/workflows/feature-new.md`, après validation du cadrage par l'utilisateur.
- Scope : workflow
- Intent initial : Campagne de reprise des règles métier recopiées dans les fiches
- Cadrage : `.docs/frames/2026-11-27-campagne-reprise-regles.md`

- Rangement après la publication v1.21.0 : `tests/unit/test-knowledge-rule-copies.sh` retiré de `touches` tant que le test n'existe pas (à rajouter à l'implémentation) ; mention des dépôts voisins alignée sur `.ai/neighbors.local`.

## 2026-11-27 — lot 1 (inventaire) : préparation

- Décision utilisateur (« Oui, deux listes ») : signatures en deux listes de premier niveau du frontmatter, même nom sur une fiche `reference`/`contract` et sur une règle du hub. `copy_terms` sert au repérage (au moins un terme dans le corps ⇒ candidate) ; `copy_values` sert à la fidélité (lot 2 : toute valeur absente ⇒ divergente). Liste blanche : une valeur par ligne `  - texte`, forme en ligne refusée, 3 à 80 caractères, lettres (accents compris), chiffres, espace et `' . , % / ( ) + _ -` ; recherche du texte exact, casse ignorée pour les seules lettres sans accent. Écartés : liste unique (copies fidèles partielles classées divergentes), objet imbriqué (extension du lecteur YAML écrit à la main).
- Décisions prises en session : « fiche close » = `deprecated` ou `archived` (jamais `done`, qui porte la connaissance capitalisée ; la référence bénéficiaire de bobv2 est elle-même `done`) ; les fiches exclues restent listées en sortie avec leur motif (`linked`, `closed`, `reference`) ; recherche dans le corps seul (un mot-clé du frontmatter ne rend pas une fiche candidate).
- `docs-search.sh` non réutilisé : il est borné par conception (10 documents, 20 extraits, état `partial` au-delà, constaté sur toutes les recherches du pilote bobv2) alors qu'un inventaire doit être exhaustif et fiche par fiche. Réutilisés : index des fiches (`build-feature-index.sh`), lecture des liens et des voisins de `knowledge.sh`.
- Corpus fictif et réponses attendues figés avant le code : `tests/fixtures/knowledge-copies-corpus.sh` (tableau en tête), `tests/unit/test-knowledge-rule-copies.sh`.

### Mesure bobv2 — réponses attendues figées avant l'essai

Lecture seule ; copies de travail dans le dossier temporaire de la session (fiches bobv2, référence bob-cadrage avec signatures ajoutées dans la copie seulement). Signatures posées sur la copie de la référence, tirées de son seul texte : termes `IsSpectatorAmendable`, `NB_MOD_BENEF`, `bénéficiaire modifiable` ; valeurs `10430`, `11 conditions`, `24926`.

| # | État mesuré | Attendu |
|---|---|---|
| M1 | Avant liens : version serveur TFVC (`tf print`, lecture seule) de `back/gestion-billets-back-office.md` et `back/attribution-beneficiaire-billet-webservice.md`, reste de l'espace de travail tel quel | les deux fiches sont candidates ; passages R1 (`gestion-billets` vers la ligne 252), R2 (`attribution` vers 130) et R3 (vers 265) rendus |
| M2 | Idem | R4 (`attribution` vers 122, refus `10430`) rendu comme passage ; R5 non figé |
| M3 | Après liens : espace de travail actuel | les deux fiches exclues, motif `linked` (lien `feature://bob-cadrage/...` résolu par `.ai/neighbors.local`) |
| M4 | Les deux états | faux positifs au plus 10, chacun expliqué par un terme (attendu : `NB_MOD_BENEF` dans les fiches « conserver » R10 à R13 du pilote) |
| M5 | Les deux états | durée inférieure à 30 s sur 437 fiches |
| M6 | Après mesure | aucune écriture : empreinte des `.docs` de bobv2 et de bob-cadrage identique avant et après |

### Mesure bobv2 — résultat (2026-11-27, `knowledge copies --json`)

| # | Attendu | Mesuré | Tenu |
|---|---|---|---|
| M1 | deux fiches candidates ; R1, R2, R3 rendus | `gestion-billets-back-office` (l.252 = R1) et `attribution-beneficiaire-billet-webservice` (l.130 = R2, l.265 = R3) candidates | oui |
| M2 | R4 rendu | l.122 rendue par la valeur `10430` seule ; R5 (l.262) non rendue | oui |
| M3 | deux fiches exclues `linked` | exclues `linked`, lien `feature://bob-cadrage/...` résolu par `.ai/neighbors.local` de la copie | oui |
| M4 | faux positifs ≤ 10, expliqués | 4 fiches voisines du sujet (API client des abonnés, marché secondaire, notifications, revente par un partenaire), toutes par `NB_MOD_BENEF`, tous classés « conserver » (R13) par le pilote | oui |
| M5 | < 30 s | 3 s par état sur 437 fiches | oui |
| M6 | aucune écriture | empreintes `.docs` identiques avant et après (bobv2 `bd718c4e…`, bob-cadrage `7d13e29d…`) | oui |

Enseignements pour le lot 2 :

- Le rappel repose presque entièrement sur `NB_MOD_BENEF` ; `bénéficiaire modifiable` n'apparaît dans aucune copie et `IsSpectatorAmendable` dans une seule. Précision au niveau des fiches : 2 copies sur 6 candidates.
- Dans les fiches qui portent une copie, la plupart des passages sont des règles propres (`attribution` : 11 passages, dont 3 copies et 1 divergence) ; le jugement doit se faire passage par passage, pas fiche par fiche.
- La valeur `11 conditions` est absente de R1, que le pilote a pourtant jugée fidèle : une valeur mal choisie rendrait divergente une copie fidèle. Le lot 2 doit guider le choix des valeurs (valeurs effectivement écrites dans les copies, pas seulement dans la référence).
- R8 (date limite du don) n'est pas candidate, ce qui est attendu : la référence ne couvre pas cette règle.

## 2026-11-27 — validation complète du lot 1 : règle d'arrêt des relectures (fixée avant le premier passage)

- Niveau exigé : `risky` (`review-level.sh` : schémas et contrats core) ; relecture adverse croisée par Codex (`adverse-review.sh --adverse=codex --model=gpt-5.6-sol --effort=high`), preuve sous `knowledge-rule-copy-campaign/review/`.
- Au plus trois passages. Arrêt dès qu'un passage rend `go` ou `go avec réserves` ; les réserves non bloquantes sont notées ici et reportées au lot 2, pas corrigées en boucle.
- Entre deux passages : corriger seulement les constats bloquants réels (défaut reproduit par un test ou contrat violé), test ajouté pour chacun, tests du périmètre relancés.
- Si le troisième passage reste bloquant : arrêt, aucun commit, décision remontée à l'utilisateur.

### Passage 1 (Codex gpt-5.6-sol, effort high, croisé) : `blocked`

Preuve : `knowledge-rule-copy-campaign/review/2026-11-27-passage-1.md`. Constats à corriger avant le passage 2 :

1. **Bloquant** : une entrée du hub sert de référence sans contrôle de type ni de `canonical_ref` (`run_copies`, branche hub). Correction retenue : exiger `type: business_rule` et refuser une copie locale (`canonical_ref`) en indiquant sa source ; tests (copie locale publiée, connaissance non métier) ; contrat de la fiche et guide précisés.
2. Mineur : la liste blanche laisse passer tout caractère non ASCII (emoji, `€`, ponctuation Unicode), lecteur et schémas. Correction : n'admettre hors ASCII que les lettres accentuées latines (liste explicite), dans le lecteur, les deux schémas et le guide ; tests.
3. Mineur : l'aide générale de `knowledge.sh` ne cite pas `copies` pour `--json` ; corriger (source et miroir).
4. Constat de l'auteur, hors relecture : la recherche est ligne par ligne, un terme coupé par un retour à la ligne n'est pas trouvé. Correction : chercher dans le passage (lignes consécutives non vides, une ligne de tableau, d'élément de liste ou de titre ouvrant un nouveau passage), espaces normalisés ; cas ajouté au corpus.
5. Non-régression complète (`check-baseline-regression.sh --reuse`, base 63933bca) : `regression`, 114/115 ; seul échec `test-surface-manifest` (« nombre de patterns » gelé 6, observé 8 dans `feature.schema.json` : les deux `pattern` des listes de signatures). Ajout compatible ⇒ MINOR (v1.22 prévue) : mettre à jour le manifeste de surface gelé, puis relancer la suite.

### Corrections après le passage 1 (2026-11-27)

1. Référence du hub : `run_copies` exige `type: business_rule` et refuse une copie locale (`canonical_ref`) en nommant sa source. Corpus : `knowledge://crm/relance-copie` (copie signée) et `knowledge://crm/glossaire-relance` (type `glossary`, signé), tous deux refusés (code 1). Contrat de la fiche et guide précisés.
2. Liste blanche : hors ASCII, seules les lettres latines accentuées U+00C0 à U+00FF (hors `×`, `÷`), `Œ`, `œ` et `Ÿ` sont admises, dans le lecteur (octets UTF-8 ramenés à une lettre avant le contrôle) et dans les deux schémas (motif explicite, runtime et template identiques). Corpus : `crm/accents-admis` lue ; `crm/emoji`, `crm/euro`, `crm/apostrophe-typo` refusées. Le test vérifie aussi le motif des deux schémas sur les mêmes valeurs (traduction `\uHHHH` → `\x{HHHH}` pour jq).
3. Aide générale : `--json` cite `copies` ; contrôlé par le test.
4. Recherche par passage : lignes consécutives non vides, une ligne de tableau, d'élément de liste ou de titre ouvrant un passage, blancs normalisés (termes compris) ; chaque passage porte `line` et `end_line`. Corpus : `crm/terme-coupe` (terme coupé par un retour à la ligne, puis tableau) : exactement deux passages.
5. Manifeste de surface : « nombre de patterns » gelé à 8 (ajout MINOR, v1.22) dans `tests/unit/test-surface-manifest.sh`, ligne d'historique dans `core/aic-surface-canonical` (HANDOFF prévu par la consigne de reprise).

### Passage 2 (Codex gpt-5.6-sol, effort high, croisé) : `go avec réserves`

Preuve : `knowledge-rule-copy-campaign/review/2026-11-27-passage-2.md` ; `check-review-evidence.sh` : `ok`. Le blocage du passage 1 est levé (référence du hub). Règle d'arrêt appliquée : pas de passage 3, réserves reportées au lot 2 sans correction en boucle.

- Réserve 1 (classée majeure par le relecteur, non bloquante) : les schémas admettent `copy_terms`/`copy_values` sur tout type de fiche ou de connaissance, alors que la commande ne les lit que sur `reference`/`contract` et `business_rule` ; `copy_values` ne requiert pas `copy_terms`. Lot 2 : conditions JSON Schema (`if`/`then`) dans les deux schémas et miroirs, avec cas positifs et négatifs. Le manifeste de surface devra suivre si le décompte gelé bouge.
- Réserve 2 (mineure) : la sortie texte n'affiche que la ligne de début d'un passage ; afficher `l.12-13` pour un passage de plusieurs lignes.
- Réserve 3 (mineure) : `knowledge copies` absent de l'aide de `aic.sh`, de la ligne « Knowledge hub » de `.ai/index.md` et du guide généré (`README_AI_CONTEXT`) ; aligner ces listes (autres scopes : HANDOFF à prévoir).
- Intégrité `modifiee` signalée par `adverse-review.sh` : seule écriture pendant la relecture, l'entrée automatique « 12:50 — auto » du worklog de `core/aic-surface-canonical` (crochet d'écriture du worklog de la session, suite à l'édition du manifeste) ; aucun fichier relu n'a changé.

### Non-régression complète (2026-11-27)

- Premier essai sans `--reuse`, lancé pendant la relecture Codex : `regression`, 114/115 ; seul échec `test-build-feature-index-batch` (avertissement « mesh modifié pendant la construction, nouvelle tentative » et erreur `jq` sous charge, 16 tests en parallèle). Relancé seul : 3/3 vert ; le script testé ne lit pas les schémas modifiés. Instabilité sous charge, sans lien avec le delta ; suite relancée sans charge concurrente.
- Second essai sans `--reuse`, sans charge concurrente : `BASELINE: ok reason=suite-verte`.
- `check-feature-freshness.sh --staged --strict` prévisualisé avec un index temporaire (`GIT_INDEX_FILE`, `git add -A`, 24 fichiers) : OK ; index réel inchangé.
- Verdict : **Prêt à livrer** (lot 1), commit en attente de l'accord de l'utilisateur.
- Une retouche de l'indication de reprise de la fiche, faite après la relecture, changeait l'empreinte du delta relu (`check-review-evidence` : delta changé) : retirée ; les réserves restent tracées ici. Preuve de nouveau `ok`.

## 2026-11-27 — lot 2 (campagne) : réserves 1 et 2 du passage 2

- Réserve 1 : les deux schémas (et leurs miroirs `template/`, identiques) portent `dependentRequired` (`copy_values` exige `copy_terms`) et une condition `allOf[].if/then` : avec `copy_terms`, `type` vaut `reference` ou `contract` (fiche), `business_rule` sans `canonical_ref` (hub, aligné sur le refus de la commande). Aucun validateur JSON Schema dans l'outillage : `test-knowledge-rule-copies.sh` évalue en jq les seuls mots-clés employés (tout autre mot-clé dans ces conditions fait échouer le test), douze cas positifs et négatifs ; contre-épreuve faite : sans les conditions, les cas négatifs passent, donc le test échouerait.
- Manifeste de surface : « nombre de sites d'enum » du schéma des fiches gelé à 12 au lieu de 11 (ajout MINOR, v1.22), ligne d'historique dans `core/aic-surface-canonical` ; « nombre de patterns » inchangé (8). `test-surface-manifest` : PASS.
- Réserve 2 : la sortie texte de `knowledge copies` affiche `l.<début>-<fin>` pour un passage de plusieurs lignes, `l.<ligne>` sinon (source et miroir). Réponse figée dans l'en-tête du corpus avant le code, test sur `crm/terme-coupe`. `test-knowledge-rule-copies` : PASS.

## 2026-11-27 — lot 2 : décisions de forme (utilisateur)

- Question 1, contrôle mécanique de fidélité (réponse : option recommandée) : `knowledge copies <référence> --check <fiche>:<début>-<fin> [--json]`. Le contrôle porte sur la plage que l'agent va remplacer, faite de passages entiers (une copie peut s'étaler sur une phrase puis une ligne de tableau, comme `crm/terme-coupe`) ; les valeurs sont cherchées passage par passage, puis réunies sur la plage. Sortie : verdict `fidèle` ou `divergente`, valeurs trouvées et manquantes, texte contrôlé. Codes : 0 fidèle, 2 divergente, 1 erreur (référence, fiche ou plage invalide, fiche exclue, référence sans `copy_values` : sans valeur déclarée, aucune reprise automatique). Écartés : verdict dans l'inventaire seul (copie sur plusieurs passages classée divergente, contrôle non lié à l'écriture), sous-commande dédiée (une commande de plus à documenter).
- Question 2, écritures permises (réponse : option recommandée) : pour une copie jugée fidèle par l'agent et confirmée par `--check` (code 0), exactement deux écritures : la plage contrôlée, et elle seule, remplacée par la phrase fixe « Applique la règle <titre de la référence>, voir le lien. », et la référence ajoutée à `external_refs.knowledge_applies`. Rien d'autre (statut, avancement, mots-clés, autre passage), y compris sur une fiche `done`. Divergence ou faux positif : fiche intacte. Trace complète (texte avant, renvoi après, référence, verdict) au fichier de pilotage seul. Écartés : ligne d'historique dans la fiche (deux traces à tenir), lien seul sans retrait du texte (la campagne ne réduirait pas les copies).
- Exécution en session, sans sous-agent (pas de demande explicite de délégation).

## 2026-11-27 — lot 2 : campagne implémentée (Modification vérifiée)

- Réponses attendues figées dans l'en-tête du corpus avant le code : neuf cas de `--check` (fidèle, divergente, valeurs réunies sur deux passages, dépôt voisin, hub), dix erreurs, et l'essai complet de campagne. Nouvelle référence de corpus `crm/termes-seuls` (termes sans valeurs). Nouveau test `tests/unit/test-knowledge-copy-campaign.sh`, constaté en échec avant le code (option inconnue).
- `knowledge.sh` (et miroir) : option `copies --check <fiche>:<début>-<fin>` (fonction `copies_check`) ; programme awk des passages extrait en variable (`COPIES_PASSAGES_AWK`, drapeau `AIC_COPY_ALL` pour rendre aussi les passages sans signature) et lecture des passages en jq (`COPIES_HITS_JQ`) partagés par l'inventaire et le contrôle ; libellés d'exclusion partagés ; aide générale et aide de `copies`. Inventaire inchangé (tests du lot 1 verts).
- Guide (et miroir) : section « Campagne de reprise d'une famille » (préparer, inventorier, classer passage par passage, contrôler, écrire seulement après un code 0, divergence, faux positif, dépôt voisin, clore) ; enseignement bobv2 intégré à l'étape « Préparer » (une valeur que la référence détaille mais qu'une copie fidèle peut taire fait classer divergente une copie fidèle).
- Gabarit de pilotage (et miroir) : « Classement des candidates » et « Copies fidèles reprises » (plage, référence, texte avant, renvoi après, contrôle).
- Renvois d'une ligne : `aic-pilot` et `aic-status`, quatre copies chacun, parité vérifiée ; aucune recopie du guide (`test-business-knowledge-pointers`).
- Traces chez les propriétaires : historique de `core/feature-mesh`, `core/index-contract-v2`, `core/okf-strict-profile`, `core/knowledge-source-contract` (schémas, HANDOFF workflow → core prévu au lot 2), `workflow/aic-pilot`, `workflow/intentional-skills`, `workflow/knowledge-publish-search-link`, `core/aic-surface-canonical` ; worklog de `workflow/knowledge-business-rule-links` (guide et gabarit).
- Gate du périmètre : test-knowledge-rule-copies, test-knowledge-copy-campaign, test-knowledge-business-links, test-knowledge-neighbor-repos, test-knowledge-source-contract, test-knowledge-workflow, test-business-knowledge-pointers, test-schema-driven-required, test-template-jinja-raw-braces, test-surface-manifest, test-check-skills-parity, test-check-shims-project-owned-skills : tous verts. `check-dogfood-drift` : aligné (après recopie du miroir de `knowledge.sh`, oubliée au premier passage). `check-feature-freshness --worktree --strict` : OK ; `--staged --strict` prévisualisé avec un index temporaire : OK, index réel vide. `check-features` : PASS.
- Verdict : **Modification vérifiée**. « Prêt à livrer » attend l'accord de l'utilisateur pour la relecture adverse (au plus trois passages) puis la non-régression complète.

## 2026-11-27 — lot 2 : relecture adverse, passage 1 et correction

Règle d'arrêt reprise du lot 1 : au plus trois passages, arrêt dès `go` ou `go avec réserves`, réserves notées ici ; entre deux passages, seuls les constats bloquants réels sont corrigés, avec un test chacun ; au troisième passage bloquant, arrêt et décision remontée à l'utilisateur.

### Passage 1 (Codex gpt-5.6-sol, effort high, croisé) : `blocked`

Preuve : `knowledge-rule-copy-campaign/review/2026-11-27-lot2-passage-1.md`, intégrité `intacte`. Un constat, bloquant, reproduit : une valeur `copy_values` était cherchée comme simple sous-chaîne (`index`), si bien que « 48 h » était trouvé dans « 148 h » et « 2 changements » dans « 12 changements » ; `--check` aurait rendu `fidèle` (code 0) une copie au seuil différent, contraire à l'invariant.

### Correction (2026-11-27)

- Réponse attendue figée avant le code : `crm/seuils-proches` (« 148 h », « 12 changements ») ajoutée au corpus, candidate divergente, `--check` code 2 avec les deux valeurs manquantes ; listes de candidates des deux tests mises à jour. Les deux tests constatés en échec avant la correction.
- `knowledge.sh` (et miroir) : valeur délimitée (fonction awk `has_value`) : une occurrence ne compte que si la valeur, à un bord qui est un caractère de mot, ne touche pas un autre caractère de mot (lettre, chiffre, `_`, octet non ASCII d'une lettre accentuée). Les termes restent cherchés comme texte exact (repérage du lot 1 : une détection en trop ne coûte qu'une candidate).
- Guide (et miroir) et contrat de la fiche précisés.

### Passage 2 (Codex gpt-5.6-sol, effort high, croisé) : `blocked`

Preuve : `knowledge-rule-copy-campaign/review/2026-11-27-lot2-passage-2.md`, intégrité `intacte`. Constat 1 du passage 1 levé, un nouveau constat bloquant, reproduit : la borne droite n'était contrôlée que si la valeur finissait par un caractère de mot, donc « version 2. » était trouvé dans « version 2.1 » ; à l'inverse tout octet non ASCII comptait comme lettre, ce qui refusait à tort « «48 h» ».

### Correction (2026-11-27)

- Réponses figées avant le code : référence `crm/protocole-echange` (valeurs « version 2. », « 48 h ») ; `crm/echange-fidele` (« version 2. », « «48 h» ») code 0 ; `crm/echange-divergent` (« version 2.1 », « 0,48 h ») et `crm/echange-accent` (« version 2.é », « 48 hé ») code 2, deux valeurs manquantes. Cas fidèle constaté en échec avant la correction.
- `knowledge.sh` (et miroir) : bornes toujours contrôlées des deux côtés ; un caractère de mot est une lettre ou un chiffre ASCII, `_`, ou une lettre UTF-8 sur deux octets (premier octet C3 à DF, hors `×` et `÷`) ; ponctuation et symboles non ASCII (guillemets, espace insécable, apostrophe typographique) sont des bornes ; un nombre ne se prolonge pas par `.` ou `,` suivi d'un chiffre. Table des octets construite par `sprintf("%c")` sous `LC_ALL=C`.
- Limites connues, notées sans correction : une lettre UTF-8 sur trois octets ou plus compte comme borne ; un nombre à séparateur de milliers par espace (« 1 048 h ») contient « 48 h ». Hypothèse à vérifier : comportement identique sous `gawk`/`mawk` (absents du poste, seul l'awk de macOS a été essayé) ; l'intégration continue sous Linux le dira.
- Guide (et miroir) et contrat de la fiche précisés.

### Passage 3 (Codex gpt-5.6-sol, effort high, croisé) : `blocked` — arrêt, décision remontée

Preuve : `knowledge-rule-copy-campaign/review/2026-11-27-lot2-passage-3.md`, intégrité `intacte`. Constat du passage 2 levé.

- Bloquant, reproduit par sonde du relecteur : une lettre UTF-8 sur trois ou quatre octets (`中`, `ẞ`) compte comme borne, si bien que « 48 h » est trouvé dans « 48 h中 » et « 48 hẞ » (limite notée à la correction du passage 2). Correction proposée par le relecteur : reconnaître ces lettres, ou refuser l'occurrence ambiguë plutôt que la tenir pour délimitée.
- Mineur : les preuves `…-lot2-passage-1.md` et `…-lot2-passage-2.md` (non suivies) ont un espace final après `base:` et `head:` ; `git diff --cached --check` échouera une fois indexées. Ces lignes sont écrites par `adverse-review.sh` (autre scope).
- Règle d'arrêt appliquée : troisième passage bloquant, aucune correction, aucun commit ; décision remontée à l'utilisateur. État du lot 2 : **Modification vérifiée** (gate du périmètre verte), pas « Prêt à livrer ».

### Décision utilisateur après le passage 3 (2026-11-27)

- Question : inverser la règle des bornes puis faire un quatrième passage exceptionnel, ou garder le constat en réserve. Réponse : inverser (option recommandée), parce qu'un « fidèle » à tort est la seule erreur qui autorise une réécriture fausse ; le doute doit pencher vers « divergente ». Le quatrième passage déroge à la règle d'arrêt (au plus trois) sur accord explicite ; s'il reste bloquant, arrêt sans nouvelle correction.

### Correction (2026-11-27)

- Réponses figées avant le code (en-tête du corpus) : `crm/echange-large` (« version 2.中 », « 48 hẞ », « 48 h𝐀 ») code 2, deux valeurs manquantes ; `crm/echange-bornes` (« version 2. » suivi d'une espace insécable, « 48 h » précédé de « — » et suivi d'une espace fine insécable) code 0 ; `crm/echange-fidele` (« «48 h» ») reste fidèle. `test-knowledge-copy-campaign` constaté en échec avant la correction (les deux valeurs trouvées dans `echange-large`).
- `knowledge.sh` (et miroir, recopié à l'identique) : la fonction `letter2` est remplacée par `borne_at` ; tout caractère non ASCII compte comme lettre, sauf une liste fermée de bornes : espace insécable (C2 A0), guillemets « » (C2 AB, C2 BB), et après E2 80 : tirets – — (93, 94), apostrophes et guillemets ‘ ’ “ ” (98, 99, 9C, 9D), points de suspension (A6), espace fine insécable (AF). À gauche, la lecture remonte les octets de continuation jusqu'au premier octet du caractère. Conséquence voulue : un symbole hors liste (×, °, €) collé à une valeur la fait classer divergente, alors que `×` et `÷` étaient des bornes avant.
- Limite connue restante, sans changement : un nombre à séparateur de milliers par espace (« 1 048 h ») contient « 48 h ».
- Guide (et miroir) et contrat de la fiche précisés. `test-knowledge-copy-campaign` et `test-knowledge-rule-copies` : PASS.

## 2026-11-27 16:29 — auto
- Fichiers modifiés :
  - tests/fixtures/knowledge-copies-corpus.sh
  - tests/unit/test-knowledge-copy-campaign.sh

### Passage 4, exceptionnel (Codex gpt-5.6-sol, effort high, croisé) : `go avec réserves`

Preuve : `knowledge-rule-copy-campaign/review/2026-11-27-lot2-passage-4.md` ; `check-review-evidence.sh` : `ok`. Constat bloquant du passage 3 levé. Intégrité `modifiee` : l'empreinte du delta recalculée après la relecture est identique à celle de la preuve, aucun fichier en cours n'a été modifié pendant la relecture (dates de modification), seuls des fichiers d'état ignorés par git ont bougé, dont l'état d'une autre session (hypothèse : crochets de la session Codex du relecteur). Règle d'arrêt appliquée : réserves notées, pas de correction.

- Réserve 1 (mineure) : l'inventaire ne neutralise pas `AIC_COPY_ALL` ; une variable d'environnement à 1 ferait afficher les passages sans signature. Correction prévue : fixer `AIC_COPY_ALL=0` à l'appel de l'inventaire, avec un test sortie identique variable absente ou forcée.
- Réserve 2 (mineure) : l'aide générale de `aic.sh` ne cite pas `knowledge copies` ; déjà prévu au lot 3, à livrer avant ou avec le guide si les lots sont publiés séparément.
- Réserve 3 (mineure, autre scope) : espaces finaux après `base:` et `head:` dans les preuves écrites par `adverse-review.sh` (passages 1 à 4 du lot 2) ; `git diff --cached --check` les signalera.

## 2026-11-27 — lot 3 (contrôle des copies restantes) : décision et cadrage

Lots 1 et 2 fusionnés dans main (PR qhuy/ai_context#35, `fe9dfdca`). Lot 3 sur la branche `feat/knowledge-rule-copy-control`.

- Décision utilisateur (option recommandée), exception « pas une copie » : `external_refs.knowledge_not_copy`, liste de références de même forme que `knowledge_applies`, posée sur la fiche repérée à tort. La fiche sort de l'inventaire de cette référence (motif `not_copy`) et du contrôle des copies restantes ; `--check` la refuse comme toute fiche exclue. Le lien n'est pas une règle appliquée : ni le plan, ni le statut, ni la recherche ne le citent. Limite acceptée : l'exception vaut pour toute la fiche. Écartés : commentaire dans le corps (précis au passage, mais perdu à la réécriture, nouveau lecteur), liste sur la référence (une modification de la référence, parfois dans le hub, par faux positif).
- Choix de forme pris sans question (défauts du contrat de la fiche) : option `check-links --copies` ; problème `unlinked_copy` par fiche candidate de chaque référence signée du dépôt courant, des dépôts voisins indiqués sur le poste et du hub ; une référence dont l'inventaire échoue (signatures refusées, voisin illisible) donne un problème `copies_unavailable`. Sans `--copies`, sortie inchangée. Ligne de gate `check-links --gate --copies` : les copies ne bloquent que si `knowledge.copies_strict` vaut `true` (`links_strict` ne règle que les liens) ; `--strict` compte tout. Réserve 1 du passage 4 du lot 2 : `AIC_COPY_ALL=0` forcé dans l'inventaire.

## 2026-11-27 — lot 3 : implémenté (Modification vérifiée)

- Réponses attendues figées dans l'en-tête du corpus avant le code (section « Lot 3 ») ; nouvelle fiche de corpus `crm/export-declare` (terme `NB_MOD_BENEF`, `knowledge_not_copy` vers `conditions-beneficiaire`). Nouveau test `tests/unit/test-knowledge-copy-control.sh`, constaté en échec avant le code (`export-declare` encore candidate). Attendu des exclusions de `test-knowledge-rule-copies` complété par `crm/export-declare:not_copy`.
- `knowledge.sh` (et miroir, recopié à l'identique) : lecteur `feature_not_copy`, motif d'exclusion `not_copy` (libellé « déclarée pas une copie (knowledge_not_copy) »), `--check` la refuse comme toute fiche exclue ; `AIC_COPY_ALL=0` forcé dans l'inventaire (réserve 1 du passage 4 du lot 2) ; `check-links --copies` (fonction `copies_remaining_json`, un appel de `copies --json` par référence signée du dépôt courant, des voisins indiqués et du hub) ; codes : `copies_strict` en gate, `--strict` compte tout ; aide de `check-links`.
- Schéma des fiches (et miroir) : `external_refs.knowledge_not_copy`. `check-features.sh` (et miroir) en contrôle la forme ; cas ajouté à `test-knowledge-neighbor-repos`.
- Gate : `check-links --gate --copies` dans `.ai/workflows/quality-gate.md` et `.ai/quality/QUALITY_GATE.md` (et miroirs) ; `copies_strict` documenté dans `.ai/config.yml` (et miroir). Réserve 2 : aide de `aic.sh`, `.ai/index.md`, `README_AI_CONTEXT.md` (et miroirs). Guide : section « Copies restantes », étapes 7 et 9 de la campagne. MIGRATION et CHANGELOG (section non publiée).
- Traces chez les propriétaires : historique de `core/feature-mesh` et `core/aic-surface-canonical` (HANDOFF workflow → core), de `workflow/knowledge-publish-search-link` ; worklog de `workflow/knowledge-business-rule-links`.
- Limite notée : une référence d'un dépôt voisin non indiqué sur le poste n'est pas lue ; chaque référence signée coûte un inventaire complet (coût sur plusieurs centaines de fiches à mesurer, déjà au § Risques).
- Gate du périmètre : 13 tests (les 12 du lot 2 et `test-knowledge-copy-control`) verts, `check-dogfood-drift` aligné, `check-features` PASS, `check-feature-freshness --worktree --strict` OK ; `aic.sh knowledge check-links --gate --copies` sur ce dépôt : aucun problème, code 0.
- Réserve 3 du lot 2 (espaces finaux des preuves, `adverse-review.sh`) : hors scope, non traitée.

Règle d'arrêt des relectures, fixée avant le premier passage : au plus trois passages ; arrêt dès `go` ou `go avec réserves` ; entre deux passages, seuls les constats bloquants réels sont corrigés, avec un test chacun ; au troisième passage bloquant, arrêt et décision remontée à l'utilisateur.

### Lot 3, passage 1 (Codex gpt-5.6-sol, effort high, croisé) : `blocked`

Preuve : `knowledge-rule-copy-campaign/review/2026-11-27-lot3-passage-1.md`, intégrité `intacte`. Constats, non encore corrigés (relais de session à 272 k jetons) :

1. Bloquant : `check-links --copies` signale `copies_unavailable` pour tout dépôt voisin indiqué mais illisible, avant toute recherche de signature (`copies_remaining_json`) ; contredit l'invariant « sans signature, sorties identiques » et la MIGRATION, et peut bloquer avec `copies_strict`. Décision utilisateur à prendre : l'invariant prime (voisin illisible ignoré par `--copies`, déjà signalé `neighbor_unavailable` par les liens qui le citent) ou le signal prime (invariant et MIGRATION à réécrire). Test demandé : zéro `copy_terms`, voisin déclaré absent, texte et JSON, défaut, `--gate`, `copies_strict`.
2. Majeur : deux noms de voisins vers le même dépôt, ou un nom vers le dépôt courant, dupliquent les inventaires ; réutiliser la déduplication par racine canonique (`knowledge.sh`, vers la ligne 439) ; test avec deux alias et un alias du dépôt courant.
3. Majeur : coût de la gate = un inventaire complet (index + lecture de toutes les fiches) par référence signée ; mutualiser, ou mesurer sur quelques centaines de fiches et plusieurs dizaines de références.
4. Mineur : CHANGELOG laisse croire que `copies` cherche dans le voisin ou le hub ; seule la référence peut y être, les fiches candidates sont du dépôt courant.

### Décision utilisateur sur le constat 1 du passage 1 (2026-11-27)

- Réponse : « Pas d'alerte sans signature » (option recommandée). L'invariant « sans signature, sorties identiques » prime : `check-links --copies` ignore un dépôt voisin indiqué mais illisible (pas de `copies_unavailable` pour lui) ; ce voisin reste signalé `neighbor_unavailable` par le contrôle des liens dès qu'une fiche le cite. Limite acceptée : les copies d'une référence portée par un voisin illisible ne sont pas contrôlées tant qu'il l'est. `copies_unavailable` reste émis pour une référence lisible dont l'inventaire échoue (signatures refusées).

## 2026-11-27 — lot 3 : constats du passage 1 traités

- Réponses attendues figées dans l'en-tête du corpus avant le code (voisin illisible, voisins en double, parité de l'index partagé). `test-knowledge-copy-control` constaté en échec avant la correction : doublons `feature://moi/…` et `feature://voisin-bis/…`, puis, doublons sautés, « voisin absent : sortie modifiée ».
- Constat 1 (bloquant, décision utilisateur) : un voisin illisible est ignoré par `check-links --copies` ; test sur le corpus et sur un projet sans signature (texte, JSON, défaut, `--gate`, `--strict`, `copies_strict` vrai ou faux, voisin cité ou non).
- Constat 2 (majeur) : fonction `neighbor_checkouts` (un nom par checkout, premier du fichier, dépôt courant ignoré) partagée par `load_repos_json` et la recherche de copies.
- Constat 3 (majeur) : index des fiches, des voisins et du hub construits une fois, `run_copies` appelé en sous-shell au lieu d'un nouveau processus (`COPIES_CACHE`, remis à vide au démarrage : une variable d'environnement n'est pas lue). Un échec de lecture de la liste des fiches arrête désormais l'inventaire (`errexit` inactif dans ce sous-shell). Sortie sur le corpus identique octet pour octet à celle d'avant (texte, JSON, code) ; test de parité avec `copies <référence>` et test du nombre de constructions (3 index de fiches contre 17 avant, 2 index du hub).
- Mesure (300 fiches fictives d'environ 120 lignes, `check-links --copies`, avant puis après) : 1 référence 1,8 s puis 1,1 s ; 10 références 10,4 s puis 2,9 s ; 40 références 43,0 s puis 9,1 s ; empreintes de sortie identiques. Reste environ 0,2 s par référence, dont environ 0,12 s de relecture des fiches : non mutualisée (il faudrait un programme de repérage multi-références).
- Constat 4 (mineur) : CHANGELOG précisé (fiches du dépôt courant ; la référence peut venir d'un voisin ou du hub). Contrat de la fiche, guide (et miroir) et MIGRATION alignés. Miroir `template/.ai/scripts/knowledge.sh.jinja` identique.
- Gate du périmètre après corrections : les 13 tests verts, `check-dogfood-drift` aligné, `check-features` PASS, `check-feature-freshness --worktree --strict` OK, `check-links --gate --copies` sur ce dépôt : aucun problème, code 0.

### Lot 3, passage 2 (Codex gpt-5.6-sol, effort high, croisé) : `go avec réserves`

Preuve : `knowledge-rule-copy-campaign/review/2026-11-27-lot3-passage-2.md`, intégrité `intacte`. Aucun défaut relevé ; les quatre constats du passage 1 sont levés. Réserve : le relecteur n'a pas pu rejouer les tests dans son bac à sable ; ils ont été joués en session avant la relecture, sur le même code (gate du périmètre ci-dessus). Règle d'arrêt appliquée : aucune autre correction.

### Lot 3, validation complète : deux blocages documentaires (2026-11-27)

- Contrôles des Phases 1 et 2 : verts (`check-features` signale en avertissement des index Markdown absents ou périmés). `check-review-evidence` : `ok` (passage 2). `check-baseline-regression` : `BASELINE: ok reason=suite-verte`.
- Blocage 1 : `check-feature-freshness --staged --strict`, prévisualisé sur une copie de l'index, échoue : traces manquantes pour `.ai/config.yml`, `.ai/index.md`, `QUALITY_GATE.md`, `quality-gate.md`, `CHANGELOG.md` et le schéma du gabarit. Jeu minimal vérifié par simulation (code 0) : une ligne d'historique dans les fiches `done` `core/vcs-provider-abstraction`, `core/dogfood-runtime-sync`, `core/index-contract-v2`, `quality/gate-strict-perimeter`, une entrée au worklog de `workflow/aic-dev-skill`.
- Blocage 2 : `check-feature-docs --strict workflow/knowledge-rule-copy-campaign` signale un « placeholder » : faux positif présent depuis le lot 2 (exemple de commande à chevrons coupé sur deux lignes dans les Contrats). Correction vérifiée sur une copie : code en ligne non coupé.
- Non appliqués : ces fiches changent l'empreinte relue, et la règle d'arrêt a clos les relectures au passage 2. Décision demandée à l'utilisateur. État : **Modification vérifiée**, pas « Prêt à livrer » ; rien commité.

### Lot 3, corrections documentaires puis passage 3 (accord utilisateur, option « corriger puis relecture », transmis par la session parente)



- Traces ajoutées (4 fiches `done`, worklog d'`aic-dev-skill`), exemples à chevrons remis sur une ligne, fiche passée en phase `review`.

- Avant la relecture : 13 tests verts, contrôles des Phases 1 à 3 verts, `check-feature-docs --strict` PASS, `check-feature-freshness --staged --strict` et `check-commit-features` (copie de l'index) : code 0.

### Lot 3, passage 3 (Codex gpt-5.6-sol, effort high, croisé) : `go avec réserves`

Preuve : `knowledge-rule-copy-campaign/review/2026-11-27-lot3-passage-3.md`, intégrité `intacte`. Aucun constat. Réserve : tests dynamiques et empreinte non rejoués par le relecteur (bac à sable) ; ils sont joués en session.

### Lot 3 : « Prêt à livrer » (2026-11-27)

- `check-review-evidence` : `ok` (passage 3). `check-baseline-regression` après le passage 3 : `BASELINE: ok reason=suite-verte`, base `a93f7db1` = origin/main. `check-feature-freshness --staged --strict` et `check-commit-features` sur une copie de l'index : voir la proposition de commit. Commit soumis à l'accord de l'utilisateur ; index réel vide.

## 2026-11-28 — DONE

### Evidence
- Build : aucun binaire ; `bash .ai/scripts/check-dogfood-drift.sh` ✅ (runtime aligné avec le rendu Copier), `bash .ai/scripts/check-features.sh` ✅
- Tests : 13 tests du périmètre (`tests/unit/test-knowledge-copy-control.sh`, `test-knowledge-rule-copies.sh`, `test-knowledge-copy-campaign.sh`, `test-knowledge-business-links.sh`, `test-knowledge-neighbor-repos.sh`, `test-knowledge-source-contract.sh`, `test-knowledge-workflow.sh`, `test-business-knowledge-pointers.sh`, `test-schema-driven-required.sh`, `test-template-jinja-raw-braces.sh`, `test-surface-manifest.sh`, `test-check-skills-parity.sh`, `test-check-shims-project-owned-skills.sh`) ✅ (13 passed), relancés sur main après fusion
- Revue du delta : `knowledge-rule-copy-campaign/review/2026-11-28-cloture.md` (codex, go) ; lots relus : lot 2 passage 4 et lot 3 passage 3 (codex, go avec réserves)
- Non-régression : ok (`check-baseline-regression.sh --reuse`, suite verte)

### Résumé livré
- Lot 1 : signatures `copy_terms`/`copy_values` sur une référence et inventaire `knowledge copies` (PR qhuy/ai_context#35).
- Lot 2 : contrôle de fidélité `copies --check` (codes 0, 2, 1), valeurs délimitées, campagne de reprise d'une famille dans le guide (PR #35).
- Lot 3 : copies restantes `check-links --copies`, ligne de gate `--gate --copies` (bloquante avec `knowledge.copies_strict`), exception `external_refs.knowledge_not_copy` (PR qhuy/ai_context#37).
- Suites hors fiche : mesure en lecture seule du contrôle des copies restantes sur un projet réel ; publication dans la prochaine version.

### Commit suggéré
docs(workflow): clore la fiche knowledge-rule-copy-campaign

## 2026-11-28 — Réouverture

- Raison : la clôture (entrée DONE ci-dessus, PR qhuy/ai_context#39) a été faite en parallèle du plan de validation de la branche `docs/plans-validation-chantiers`, qui passait la fiche à `active` à la demande de l'utilisateur. Le niveau 2 du plan, joué ensuite sur des copies jetables d'un vrai projet, a trouvé deux défauts de `knowledge.sh` (arrêt en code 126 et lenteur au-delà du seuil sur un gros projet), corrigés sur cette branche. Restent le niveau 3 (campagne réelle jugée par un humain) et la publication.
- Décision de l'utilisateur, le 2026-11-28, à la fusion : « Rouvrir (active) ».
- Déclencheur : `knowledge-rule-copy-campaign/plan-de-validation.md`. Les entrées datées du 2026-11-28 qui suivent viennent de la branche et sont reprises ici telles quelles.
## 2026-11-28 — plan de test, de vérification et de validation

- Annexe `knowledge-rule-copy-campaign/plan-de-validation.md` : trois niveaux (tests automatisés, vérification sur un vrai projet en lecture seule, validation humaine), avec critères d'acceptation et décision de clôture.
- Tests du niveau 1 rejoués le 2026-11-28 avec ceux des deux autres chantiers : `UNIT_TESTS: ok total=19 passed=19 failed=0` (macOS seulement ; Linux et Windows non vérifiés).
- Fiche passée de `draft` à `active` à la demande de l'utilisateur (lots 1 à 3 fusionnés, PR 35 et 37, non publiés).
- Relecture Codex du plan (`go avec réserves`, 5 constats majeurs, preuve `review/2026-11-28-plans-validation.md`) : constat 3 corrigé, le scénario V6 compare `check-links` avec et sans `--copies` au lieu d'appeler `knowledge copies` sans signature.
- Seconde relecture Codex (`go avec réserves`, preuve `review/2026-11-28-plans-validation-passage-2.md`) : la vérification se fait sur des copies jetables (signatures jamais écrites dans les projets réels) ; V5 reçoit des seuils (5 s pour 1 référence, 30 s pour 40) ; espaces de fin de ligne retirés des deux preuves. Ces espaces viennent de `adverse-review.sh` (`base:` et `head:` vides) : défaut du générateur, hors de ce scope (`core/aic-review-adverse-ai`).

## 2026-11-28 — niveau 2 du plan de validation, deux défauts corrigés

- Plan corrigé avant l'essai (réserves de la troisième relecture) : préparation de la copie jetable (`.copier-answers.yml`, commit de référence, `copier update`, `.ai/neighbors.local` vers la copie du voisin).
- Copies jetables : bobv2 et bob-cadrage (fichiers de contexte seulement, sans `.claude/worktrees`), `git init`, commit, `copier update` de v1.19.0 vers `main`. Projets réels jamais écrits.
- V1 à V6 verts ; résultats chiffrés dans la colonne Statut du plan.
- Défaut 1 : avec 40 références signées, `check-links --copies` s'arrêtait en code 126 (`knowledge.sh: line 784: /usr/bin/jq: Argument list too long`), sans sortie. Même cause pour `knowledge search` sur bobv2 (ligne 899) et pour `knowledge impacts` d'une règle du hub (ligne 629, prouvé sur le corpus du test) : l'index des fiches (1,4 Mo) et la liste des copies passaient en argument de `jq` (plafond : 1 Mo sous macOS, `getconf ARG_MAX`). Correction : `--slurpfile` sur un flux, et fusion des listes par l'entrée standard.
- Défaut 2 : 0,65 s par référence pour relire 12,5 Mo de fiches ; 40 références à signatures spécifiques : 35 s, au-delà du seuil de 30 s. Correction : préfiltre `grep -l -i -F` sur le plus long morceau sans blanc de chaque terme, sous `LC_ALL=C` comme la lecture fine. Mesure : 17,8 s, sorties identiques octet pour octet (40 références, 1 référence, inventaire). Une erreur de lecture (code 2 de `grep`) arrête toujours la commande.
- Test ajouté `tests/unit/test-knowledge-large-index.sh` (360 fiches, index > 1,2 Mo, liste des copies > 1 Mo, terme coupé et terme en capitales) : échoue sur l'ancien script (`search` code 126), passe avec la correction. Tests du hub rejoués : 8 sur 8 verts.
- Observation : les 4 faux positifs viennent tous du terme `NB_MOD_BENEF` ; à retirer ou à déclarer `knowledge_not_copy` lors de la campagne réelle.
- Suite complète rejouée en fin d'essai (option éteinte, V8 du plan du chantier autonome) : `UNIT_TESTS: ok total=120 passed=120 failed=0` (macOS seulement).
- Constat N1 de la relecture de la fusion (`review/2026-11-28-fusion-reouverture.md`, go avec réserves) levé : `test-knowledge-large-index.sh` ajouté à la commande et au tableau du niveau 1 du plan, et à la section Validation de la fiche. Commande corrigée : `UNIT_TESTS: ok total=7 passed=7 failed=0`.

## 2026-11-29 — Test : lecteur de relecture copié
- `tests/unit/test-knowledge-copy-control.sh` copie aussi `_knowledge-review.sh` dans son projet de test : sans lui, `check-links` signale désormais `divergences_unavailable` (lot 3 de `workflow/knowledge-reference-extraction`, constat S4). Aucun autre changement.

## 2026-11-29 — Le code fait foi pendant la reprise
- Décision utilisateur : copie conforme au code, lien ; copie qui contredit le code, lien et ancien texte consigné (avec les lignes de code), sans question préalable ; référence qui contredit le code, corrigée puis nouveau rapport scellé avant toute autre reprise sur elle ; seul cas ouvert, le code qui ne tranche pas. Les écarts sont consignés automatiquement et deviennent la question posée à la consultation (ligne `copie remplacée` dans les incohérences ouvertes de la référence, renvoi de la fiche qui la cite) ; aucun blocage de la reprise automatique.
- `knowledge.sh` (et miroir) : `--check --json` rend `before` (texte exact de la plage) et `next` (`remplacer` / `comparer au code`) ; la sortie texte ajoute une ligne « Suite ». Codes inchangés (0, 2, 1).
- Guide, gabarit de pilotage et miroirs adaptés ; tests `test-knowledge-copy-campaign.sh` (texte avant, suite, reprise d'une copie contredite, registre du gabarit) et `test-business-knowledge-pointers.sh` alignés.
- 2026-11-29 (seconde revue Codex, blocked) : B1 `next` fidèle → `confirmer puis remplacer` (script, gabarit, guide, test) ; M1 contrat limité au signal et au renvoi vers « Incohérences ouvertes ».
- 2026-11-29 (troisième revue Codex, blocked) : B1 essai de campagne avec référence vérifiée, code cité et cas négatifs (référence non vérifiée, code muet) ; B2 hors-périmètre de `knowledge-business-rule-links` borné ; M1 en-tête du test aligné.

## 2026-11-30 — Code qui fait foi borné à la reprise ; recalage sur le lot 1
- Décision utilisateur : le code fait foi seulement pendant la reprise de l'existant ; ensuite, en développement, c'est la référence publiée. Guide (et miroir) : section « Qui fait foi » ; condition 3 et « Quand créer une fiche métier » bornées à la reprise ; décision ajoutée à la fiche.
- Recalage : chantier fusionné à trois voies (base 68523bee) avec le lot 1 de `workflow/knowledge-business-rule-links` ; conflits résolus en gardant le lot 1 (liste des livrables liés connus, autorité unique pendant le transfert, placement local par défaut, « Rédiger une règle nouvelle ») et le chantier pour les versions contradictoires et le tableau de reprise (ligne « Référence absente » du lot 1).
- Séparé du chantier, livré avec `workflow/knowledge-reprise-cost-control` : section « Reprise à coût maîtrisé » du guide, section « Consommation mesurée » du gabarit de reprise, lignes d'historique et de test associées.
- Test : `test-business-knowledge-pointers.sh` exige « Qui fait foi » bornée à la reprise et refuse « le code fait foi » sans borne.

## 2026-11-30 — « Le code tranche » face au cycle de main
- Contradiction relevée au recalage sur origin/main : `workflow/knowledge-rule-planned-then-verified` faisait ouvrir une incohérence (`conflict`, levée par le propriétaire seul) à toute copie divergente, contre la reprise du chantier (copie que le code contredit remplacée sans question métier).
- Décision utilisateur : « le code tranche ». Guide (et miroir), « Reprise d'une règle existante » : copie que le code contredit = copie périmée, remplacée sans incohérence ; référence que le code contredit corrigée d'après lui, nouveau rapport scellé, retour à `to_validate` ; seul un code qui ne permet pas de trancher ouvre `conflict`. `aligned` reste au propriétaire. Trace de passage dans la fiche `workflow/knowledge-rule-planned-then-verified`.
- Test : `test-business-knowledge-pointers.sh` exige la nouvelle phrase et refuse « une copie divergente ouvre une incohérence ». `test-knowledge-rule-lifecycle.sh` et `test-reference-lifecycle-accuracy.sh` verts.
- Chantier posé sur le commit du lot 1 (16346272) ; sauvegarde de l'état précédent : `refs/backup/chantier-avant-commit-lot1`.
- Hygiène du texte : chemins personnels retirés des rapports de revue du 2026-11-29 ajoutés par ce chantier (préfixe du poste retiré, chemins relatifs au dépôt, constats inchangés).

## 2026-11-30 — Revue « code tranche » : cinq constats traités
- Revue `2026-11-30-code-tranche` (blocked) : B1 fiche restée sur l'ancien comportement ; B2 une copie remplacée « n'ouvre pas d'incohérence » mais s'écrivait dans « Incohérences ouvertes » (comptée par `_knowledge-review.sh`, donc bloquante pour `accuracy_mismatch`) ; B3 reprises fidèles sans référence vérifiée dans le test ; B4 valeur cherchée dans tout le fichier, source non rapprochée du rapport ; B5 trace avant remplacement écrite hors du corpus.
- B2 : nouvelle section `## Copies remplacées` de la référence (lignes `R<n>`), hors incohérences ouvertes et hors empreinte (`KNOWLEDGE_FINGERPRINT_AWK` de `_knowledge-review.sh` et miroir) ; guide (exemple, natures, étape 6 de la campagne) et gabarit de pilotage (et miroirs) alignés.
- B1 : description, résumé, objectif, invariants, comportement et validation de la fiche sur les trois issues.
- B3 à B5 : `test-knowledge-copy-campaign.sh` vérifie la référence (rapport scellé, signature, check-links) avant toute reprise, fidèle ou contredite, y compris la référence voisine ; lit la valeur à la ligne citée ; exige la source dans le rapport ; écrit le registre du fichier de pilotage et la ligne de « Copies remplacées » dans le corpus avant le remplacement ; contrôle que la trace ne change pas l'empreinte. Échec vérifié en retirant chaque protection (exclusion de l'empreinte, vérification avant reprise fidèle, lecture à la ligne citée, source dans le rapport).

## 2026-11-30 — Revue « copies remplacées » : quatre constats traités
- B1 : fiche `core/aic-shell-knowledge-reference-review` (HANDOFF workflow → core, accord utilisateur) : empreinte sans `## Copies remplacées` dans le contrat, validation qui cite le test de campagne, ligne d'historique.
- B2 : `rapport_signe` rend le rapport cité par la dernière signature ; la source n'est cherchée que là. Cas négatif : un ancien rapport du dossier cite une source hors rapport signé (échec vérifié en revenant à une recherche dans tout le dossier).
- B3 : registre du fichier de pilotage : la cellule `Texte avant` renvoie à un bloc `Texte avant <ID>` entre deux lignes `~~~~` (gabarit et miroir, guide étape 6) ; le test compare le bloc au texte exact.
- B4 : scénario `cas_ouvert` (deux chemins de code contradictoires) : fiche intacte, ligne `copie` dans `## Incohérences ouvertes`, registre « Cas que le code ne permet pas de trancher » avec bloc du texte avant.

## 2026-11-30 — Revue « registre » : fiche d'extraction alignée
- Revue `2026-11-30-registre` (blocked, un constat) : `workflow/knowledge-reference-extraction` décrivait encore l'ancienne reprise (toute divergence dans « Incohérences ouvertes », reprise des seules copies code 0, remplacement d'une copie divergente hors périmètre). Fiche alignée : périmètre, hors-périmètre, décision du 2026-11-28 annotée, ligne d'historique.

## 2026-11-30 — Revue « extraction » : cinq constats traités
- Revue `2026-11-30-extraction` (blocked) : B1 `copies --check` donnait une consigne de remplacement sur une référence non vérifiée ; B2 vérification non définie pour une référence voisine et une règle du hub ; S3 liste des sections exclues de l'empreinte contradictoire dans le guide ; S4 `reference_verifiee` du test prenait une panne de `check-links` pour un succès ; S5 tableau « Retrouver » resté sur « code 0 seulement ».
- B1 et B2 : `knowledge.sh` (et miroir) : `copies_feature_verification` (fiche locale ou voisine : relue et aucun problème des règles de `check-links --reviews`, appliquées dans le dépôt de la référence sans `--changed`) et `copies_hub_verification` (`freshness.status: verified` et `freshness.evidence`) ; champ `reference_verification`, `next` `vérifier la référence`, code 3 quel que soit le verdict ; code 1 si la vérification est impossible ; aide de la commande. Code 3 retenu plutôt qu'une seule valeur de `next` : un appelant qui teste 0 ou 2 ne reprend jamais.
- S3 et S5 : guide (et miroir) : liste unique des trois sections exclues sous « Rapport de vérification », renvoi depuis « Copies remplacées » ; étapes 1, 4 et 8 de la campagne et tableau « Retrouver » sur les codes 0, 2 et 3. Assertions dans `test-business-knowledge-pointers.sh`.
- S4 : `reference_verifiee` échoue si `check-links` ou `jq` échoue et exige un nombre égal à zéro ; cas de panne simulés (tableau vide puis échec, nombre puis erreur de lecture, sortie vide).
- Preuves : chaque protection retirée fait échouer son test (code 3, vérification du voisin, preuve du hub, `next` distinct, trois gardes de `reference_verifiee`, liste unique, renvoi, ancien contrat du tableau).

## 2026-11-30 — Revue « vérification de la référence » : relecture croisée acceptée
- Revue `2026-11-30-verification-reference` (blocked, un constat) : `copies --check` exigeait une relecture métier signée ; une référence publiée non relue avec une relecture croisée valide recevait le code 3, contre le parcours sans humain de `workflow/knowledge-reference-extraction`.
- Décision utilisateur du 2026-11-30 (transmise par la session du lot 1) : une relecture croisée valide vaut vérification pour la campagne, au même titre que la signature métier.
- `knowledge.sh` (et miroir) : vérifiée = relue ou relecture croisée valide, et aucun problème de relecture ; motif `review_missing` reformulé ; aide et sortie texte. Guide (et miroir), étape 1 de la campagne. Fiche : décision, validation, historique.
- Test : référence `protocole-echange` publiée non relue, relecture croisée scellée de codex sur une extraction de claude : codes 0 et 2 ; relecture croisée `blocked` (motif `cross_review_invalid`) et bandeau absent (`banner_missing`) : code 3. Preuves : sans la relecture croisée dans la condition, le cas positif échoue ; sans la garde « aucun problème », le cas sans bandeau échoue.

## 2026-11-30 — Revue « relecture croisée » : deux réserves levées
- Revue `2026-11-30-relecture-croisee` (go avec réserves, deux constats documentaires).
- R1 : aide générale de `knowledge.sh` (et miroir) : code 3 de `copies --check` et trois sections exclues de l'empreinte (`fingerprint`) ; assertion dans `test-knowledge-copy-campaign.sh`, échec vérifié en retirant chacune des deux mentions.
- R2 : `core/aic-shell-knowledge-reference-review` ajoutée à `depends_on` de la fiche (lecteur de relecture exigé par la vérification de `--check`).

## 2026-11-30 — Revue « réserves de l'aide » : référence applicable exigée
- Revue `2026-11-30-reserves-aide` (blocked, deux constats). B1 : une référence `draft` (fiche) ou une règle du hub `draft` munie d'une vérification valide obtenait les codes 0 ou 2, donc un lien vers une règle non applicable. S2 : le commentaire de contrat du corpus décrivait encore l'ancienne campagne (revente intacte, « divergences en attente »).
- B1 : `knowledge.sh` (et miroir) : vérification complétée par l'applicabilité (fiche `active` ou `done`, règle du hub `published`), motif `reference_not_applicable`, code 3 ; aide générale et aide de `copies`. Guide (et miroir), étape 1 ; fiche, décision et validation. Test : référence vérifiée passée `draft` puis `planned`, règle du hub `draft` : code 3. Preuves : sans chacune des deux gardes, le test échoue (la référence `draft` obtenait alors le code 0).
- S2 : `tests/fixtures/knowledge-copies-corpus.sh` : code 3 et ses causes, essai complet sur les trois issues, scénario « fidèles seules » du contrôle des copies restantes distingué de la campagne complète.

## 2026-12-01 — Revue « référence applicable » : réserve levée
- Revue `2026-11-30-reference-applicable` (go avec réserves, un constat mineur) : le gabarit de pilotage ne décrivait que les codes 0 et 2.
- Gabarit `.docs/pilots/0000-template-reprise.md` (et miroir) : code 3 et consigne « aucune écriture, noter `code 3`, vérifier la référence, puis relancer le contrôle » ; assertion dans `test-business-knowledge-pointers.sh`, échec vérifié en retirant la consigne.

## 2026-12-01 — Revue « gabarit code 3 » : suivi de la fiche à jour
- Revue `2026-12-01-gabarit-code-3` (go avec réserves, un constat mineur) : `progress.updated` resté au 2026-11-29, étape et consigne de reprise sans le chantier en cours.
- Fiche : `progress.updated` au 2026-12-01, `step` et `resume_hint` décrivent le chantier « le code fait foi » indexé et la suite (commit, niveau 3 du plan, publication, clôture).

## 2026-12-02 — Valeurs-repères : la valeur du code, écrite comme la référence
- Constat rapporté par un projet consommateur (deux campagnes sur des références de conformité et de contrôle d'accès, runtime v1.27.0) : la consigne du guide faisait retirer toute valeur que les copies écrivent de plusieurs façons ; sans `copy_values`, `--check` rend le code 1 et aucune copie contredite par le code n'était remplaçable. Rejouées avec les valeurs du code, les deux campagnes classent « divergente » les 88 copies contrôlées, dont 80 jugées fidèles sur le sens par l'agent et 8 contredites par le code (chiffres des registres de ce projet, non rejoués ici).
- Décision utilisateur du 2026-12-02 : la valeur-repère est celle du code, telle que la référence la note. Une copie qui l'écrit autrement sort divergente et se juge sur le sens ; on ne renonce jamais à `copy_values` parce que les copies varient. Le cas de deux implémentations qui divergent reste traité comme avant (« le code ne permet pas de trancher », chemins contradictoires) : rien n'y change.
- Guide `.ai/workflows/business-knowledge.md` (et miroir) : extraction (étape 2), « Retrouver les copies d'une référence », campagne (étapes 1, 4 et 6) réécrites ; étape 6, issue ajoutée en tête, « même sens, autre écriture » : lien `knowledge_applies` sans retouche du texte, et rappel « lier plutôt que remplacer » pour une copie qui porte une documentation propre à sa fiche ; tableau « Reprise des fiches existantes », une ligne ajoutée pour ce cas.
- `knowledge.sh` (et miroir) : la suite en texte d'un verdict divergent nomme cette issue ; verdicts, codes de sortie et champ `next` inchangés. Gabarit `.docs/pilots/0000-template-reprise.md` (et miroir) : classement sur le sens, suite « liée sans retouche ».
- Test : `test-knowledge-copy-campaign.sh` exige la nouvelle suite dans la sortie en texte d'une copie divergente.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-knowledge-copy-campaign.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

- 2026-12-21 — surface traversée par `workflow/knowledge-publish-search-link` (réglages de la barrière illisibles) : `check-links --gate` s'arrête en erreur (code 1) quand `knowledge.copies_strict` ne se lit pas, au lieu de passer pour « non strict » ; une phrase du contrat des codes le dit. Aucun autre changement.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- tests adaptés à Git Bash, mêmes vérifications ailleurs : `test-knowledge-copy-campaign.sh`, `test-knowledge-rule-copies.sh`.
