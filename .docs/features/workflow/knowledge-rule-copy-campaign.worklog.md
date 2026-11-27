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
