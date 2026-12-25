---
id: feature-intent-retrieval
scope: core
title: Récupération des fiches par intention
keywords:
  - retrouver une fiche
  - recherche par mots-clés
  - point d'entrée intent
  - fiche introuvable
  - capitalisation de connaissance
  - repli lexical documentaire
  - documentation introuvable
  - dossier documentaire caché
  - notes partielles
  - résultat vide ou erreur de recherche
status: done
depends_on:
  - core/index-contract-v2
  - core/feature-index-cache
  - workflow/pre-turn-reminder
touches:
  - .ai/scripts/features-search.sh
  - template/.ai/scripts/features-search.sh.jinja
  - .ai/scripts/_features-near.sh
  - template/.ai/scripts/_features-near.sh.jinja
  - .ai/scripts/docs-search.sh
  - template/.ai/scripts/docs-search.sh.jinja
  - .docs/features/core/feature-intent-retrieval.md
  - .docs/features/core/feature-intent-retrieval.worklog.md
  - tests/unit/test-features-search.sh
  - tests/unit/test-features-search-quality.sh
  - tests/unit/test-features-near.sh
  - tests/unit/test-docs-search.sh
  - tests/unit/test-context-retrieval-guidance.sh
  - tests/fixtures/features-search-golden.json
  - tests/bench-features-search-keywords.sh
touches_shared:
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - .ai/scripts/build-feature-index.sh
  - template/.ai/scripts/build-feature-index.sh.jinja
  - .ai/scripts/features-for-path.sh
  - template/.ai/scripts/features-for-path.sh.jinja
  - .ai/scripts/resume-features.sh
  - template/.ai/scripts/resume-features.sh.jinja
  - .ai/scripts/check-features.sh
  - template/.ai/scripts/check-features.sh.jinja
  - .ai/scripts/pre-turn-reminder.sh
  - template/.ai/scripts/pre-turn-reminder.sh.jinja
  - .ai/schema/feature.schema.json
  - template/.ai/schema/feature.schema.json
  - .ai/index.md
  - template/.ai/index.md.jinja
  - .ai/config.yml
  - template/.ai/config.yml.jinja
  - .ai/OWNERSHIP.md
  - template/.ai/OWNERSHIP.md.jinja
  - .ai/templates/project-overlay/README.md
  - template/.ai/templates/project-overlay/README.md.jinja
  - .ai/workflows/feature-new.md
  - template/.ai/workflows/feature-new.md.jinja
  - .ai/workflows/document-feature.md
  - template/.ai/workflows/document-feature.md.jinja
  - .agents/skills/aic-frame/workflow.md
  - .claude/skills/aic-frame/workflow.md
  - template/.agents/skills/aic-frame/workflow.md.jinja
  - template/.claude/skills/aic-frame/workflow.md.jinja
  - .ai/scripts/aic.sh
  - template/.ai/scripts/aic.sh.jinja
  - tests/unit/test-build-feature-index-contract.sh
  - tests/unit/test-feature-index-freshness.sh
  - tests/unit/test-features-for-path-session-dedup.sh
  - tests/unit/test-pre-turn-reminder-compact.sh
  - tests/unit/test-surface-manifest.sh
  - tests/smoke-test.sh
  - docs/variables.md
  - docs/upgrading.md
  - CHANGELOG.md
  - .docs/FEATURE_TEMPLATE.md
  - template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: true
    observability: false
progress:
  phase: done
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-09-23"
  updated: 2026-09-23
type: feature
---

# Récupération des fiches par intention

## Résumé

Le runtime livré outille les deux déclencheurs de chargement des fiches : `features-search.sh`
pour l'intention et `features-for-path.sh` pour les chemins. La recherche par intention consulte
les métadonnées de l'index, pas le corps des documents.

La reprise du 2026-09-07 ajoute un repli lexical progressif pour retrouver la connaissance qui
échappe aux métadonnées. Le runtime, les consignes Claude/Codex, les templates et les tests sont
implémentés ; les sections historiques restent conservées pour expliquer l'évolution du contrat.

## Objectif

Supprimer le coût de ré-investigation d'un sujet déjà documenté. Une session neuve doit pouvoir
retrouver la fiche pertinente à partir des mots de l'utilisateur, par un mécanisme prescrit, pas par
une déduction d'agent sur la proximité lexicale d'un id.

## Reprise 2026-09-07

### Décision et preuves

- Statut : cadrage, implémentation et review terminés après les accords utilisateur successifs.
  Phase de la feature : `review` ; tests ciblés, smoke complet et quality gate sont verts.
- Niveau : `high`, car la reprise touche le contrat agentique, le runtime partagé et les templates.
  Route : `feature`, scope primaire : `core`, id et titre conservés. L'objectif reste de réutiliser
  la connaissance existante ; les dépendances actuelles restent suffisantes pour ce cadrage.
- Incident fourni par l'utilisateur dans BOB.Cadrage : les conditions de `IsDownloadable` de
  `GetTicketInfo` étaient mentionnées dans `.docs/features/bobv2/beneficiaire-conditions-modification.md:96`,
  `.docs/release-notes/169.md:314` et `.docs/pilots/2026-07-15-sprints-168-169-impacts-api.md:70`.
  Ces références consommateur n'ont pas été réinspectées ici ; elles ne sont pas des chemins du framework.
- Preuves framework : [recherche de métadonnées](../../../.ai/scripts/features-search.sh),
  [racine effective et lecture de configuration](../../../.ai/scripts/_lib.sh),
  [propriété template/projet](../../../.ai/OWNERSHIP.md),
  [lecture de dossier avant création](../../../.ai/workflows/feature-new.md).
  Le compte rendu de review et les décisions retenues sont consignés dans le worklog associé.

### Séquence implémentée

1. Interroger le Feature Mesh par intention, tous statuts compris. Un chemin connu permet aussi
   une recherche par `touches`, mais des `touches: []` n'excluent jamais une fiche du repli.
2. Qualifier le résultat technique, puis la suffisance des passages pertinents. Un score élevé
   ou une correspondance exacte dans les métadonnées ne prouve ni la complétude ni l'applicabilité.
3. Si la réponse manque ou reste partielle, rechercher des termes discriminants dans le corps
   des fiches canoniques, y compris `done`, sans dépendre de leurs keywords. Une règle située
   après le préfixe injecté d'une longue fiche doit rester retrouvable.
4. Si nécessaire, rechercher les autres documents de la racine documentaire effective, puis les
   racines complémentaires configurées. Inclure les release notes, audits, pilotes et worklogs
   pertinents ; ne pas exclure en bloc les documents non canoniques rangés sous `features`.
5. Charger d'abord les extraits avec chemin et lignes, puis les sections ou documents nécessaires.
   Chercher séparément les identifiants utiles : une note portant seulement `IsDownloadable` ne
   doit pas être perdue parce qu'elle ne contient pas aussi `GetTicketInfo`. Vérifier ensuite
   qu'elle concerne bien le même objet, la même version et le même périmètre.
6. Répondre à partir des sources suffisantes. Lire le code seulement pour combler un manque,
   résoudre une contradiction ou vérifier une fraîcheur nécessaire. Avant de proposer une fiche,
   rechercher une fiche existante à enrichir et vérifier qu'elle couvre la même intention.

| Qualification documentaire | Critère | Suite attendue |
|---|---|---|
| Documentation suffisante | Répond aux conditions demandées et au périmètre/version utile, sans contradiction non résolue. | Réutiliser et citer ; pas d'investigation du code par défaut. |
| Notes partielles | Une partie des règles seulement est établie, ou leur applicabilité reste à vérifier. | Distinguer acquis, manque et contradiction ; poursuivre de façon ciblée. |
| Rien trouvé dans le périmètre recherché | Aucun passage pertinent dans les termes et racines effectivement examinés. | Nommer ce périmètre et ses limites ; ne jamais conclure à l'absence globale de documentation. |

Une note « code-barres absent ⇒ false » prouve cette règle, pas l'exhaustivité des conditions.
La fraîcheur de l'index garantit la cohérence des métadonnées, pas l'actualité d'une règle métier.
Une contradiction ou une preuve limitée à une ancienne version doit apparaître dans la réponse.

### Résultats techniques et erreurs

Le point de collecte distingue `résultats`, `vide valide` et `erreur`, dès le premier passage
Feature Mesh. Aujourd'hui `features-search.sh --json` retourne le code `1` avec `[]` pour une
recherche vide et le code `1` avec stdout vide et diagnostic stderr si le rebuild échoue. Le seul
code retour ne suffit donc pas. Conserver le JSON et le classement existants ; qualifier le
couple statut/sortie, valider la forme JSON attendue et conserver les diagnostics utiles.

Une erreur Mesh autorise un repli lexical indépendant, sans réutiliser un index refusé et sans
effacer la dégradation. Une configuration illisible, une racine inaccessible ou une troncature
restent des limites distinctes des trois qualifications documentaires. Ne jamais annoncer que
toutes les racines ont été examinées si un passage a échoué ou a été interrompu.

### Racines et propriété de la configuration

- Racine de référence : réutiliser `AI_CONTEXT_DOCS_ROOT`, dont le défaut est la valeur de
  `docs_root` rendue par Copier ; les fiches vivent dans la racine dérivée
  `AI_CONTEXT_FEATURES_DIR`. Le runtime actuel ne relit pas `docs_root` dans le YAML. Ne pas
  introduire pour le repli une résolution différente de celle du Feature Mesh.
- Nouvelle clé cible : `context.retrieval.additional_roots`, liste de chemins documentaires
  relatifs au dépôt. Défaut générique `[]` dans la configuration du template. Aucun chemin métier
  consommateur dans les fichiers distribués.
- Override par clé : si la clé existe dans `.ai/project/config.yml`, sa liste remplace celle de
  `.ai/config.yml` ; sinon lire la valeur de `.ai/config.yml`, puis utiliser `[]` si la clé y est
  aussi absente. `[]` désactive explicitement les racines complémentaires, sans désactiver la
  racine documentaire principale. Pas de fusion implicite ; dédupliquer les chemins tout en
  conservant l'ordre de recherche.
- `.ai/project/config.yml` reste optionnel et project-owned. Le script lit uniquement cette
  configuration à la demande, sans parcourir l'overlay ; le template ne la crée ni ne l'écrase.
- Les formes documentées (liste YAML de chaînes sur plusieurs lignes et liste vide `[]`) doivent
  être lisibles sans `yq`. Toute forme non supportée, valeur autre qu'une liste, entrée non textuelle,
  valeur `null` ou erreur YAML doit produire un diagnostic explicite, jamais un défaut vide
  silencieux. La recherche dans les racines connues peut continuer en signalant le périmètre
  complémentaire non évalué. Ne pas reprendre tel quel le comportement silencieux de `read_config`.

### Bornes lean et outil de repli

Prévoir un petit outil interne de recherche d'extraits, séparé du classement des métadonnées.
Il ne décide pas de la suffisance documentaire et n'introduit ni index du corps, ni hub, ni API
CLI publique supplémentaire. L'agent choisit les étapes et arrête les lectures dès que les
preuves sont suffisantes pour la question.

- Passer les racines explicitement à la recherche. Autoriser les fichiers cachés dans ces racines,
  sans commande depuis `.` avec `--hidden`, sans `-uuu` ni désactivation globale des exclusions.
- Distinguer interdiction de chargement automatique et exclusion de recherche. Les références,
  changelogs et worklogs hors chargement par défaut restent accessibles par recherche ciblée
  conformément à `.ai/context-ignore.md`. Les exclusions effectives du moteur restent respectées
  et leurs limites doivent être signalées ; une exception éventuelle doit viser un chemin précis.
- Valider les racines : pas de racine du dépôt entier, chemin parent ou lien permettant de sortir
  du dépôt. Limiter la recherche aux documents textuels pris en charge, en explicitant le périmètre
  des formats ; les binaires et sources externes restent hors de cette itération.
- Borner le nombre de documents et le volume total des extraits, avec ordre déterministe,
  numéros de ligne, racines effectivement parcourues et indicateur de troncature. Définir les
  seuils dans le plan d'implémentation et tester les dépassements ; un simple `head` sans signal
  ne constitue pas un contrat suffisant. Une sortie tronquée mène à une requête affinée ou à une
  limite déclarée, jamais à une preuve d'absence.
- Conserver le Pack A, les hooks et le reminder. Dans le parcours documentaire par chemin,
  utiliser le mapping sans injection systématique du début des fiches, puis les extraits ciblés.
  Le mécanisme de hooks `features-for-path.sh` reste inchangé dans cette reprise.

### Surfaces livrées et Feature Mesh

Ces surfaces portent désormais l'implémentation. Les chemins core créés sont déclarés dans
`touches`; les procédures workflow restent rattachées à leurs fiches propriétaires et sont
référencées ici via `touches_shared` pour garder le HANDOFF visible.

| Responsable | Surfaces livrées | Objet |
|---|---|---|
| `core/feature-intent-retrieval` | `.ai/scripts/features-search.sh` et son template ; nouvel outil lexical interne et tests ciblés. | Qualifier le premier passage et rendre le repli/extrait vérifiable sans modifier le classement. |
| `core`, surfaces partagées | `.ai/index.md`, `.ai/scripts/_lib.sh` si helper nécessaire, `.ai/config.yml`, `.ai/OWNERSHIP.md`, `.ai/templates/project-overlay/README.md`, leurs templates et `docs/variables.md`. | Prescrire la séquence à la demande et documenter la résolution des racines/overrides. |
| `workflow`, HANDOFF | `.ai/workflows/feature-new.md`, workflows `aic-frame` Claude/Codex et templates associés. | Rechercher avant de proposer ; remplacer la lecture obligatoire du dossier par la recherche progressive et le contrôle exact de collision d'id. |
| `workflow`, vérification ciblée du HANDOFF | `.ai/workflows/document-feature.md` et son template. | Éviter que « aucun path ne matche ⇒ proposer une fiche » contourne le contrat commun ; renvoyer vers la recherche progressive. |
| Validation `core` | Tests unitaires de recherche/configuration, scénarios agentiques versionnés, `tests/smoke-test.sh`. | Vérifier le comportement, les rendus Claude/Codex et la préservation du projet après Copier. |

Les dépendances `core/index-contract-v2`, `core/feature-index-cache` et
`workflow/pre-turn-reminder` sont conservées. Les cibles principales du HANDOFF sont
`workflow/feature-granularity` et `workflow/aic-frame-external-reference` ; le contrôle de
`document-feature` implique aussi `workflow/intentional-skills`. Les surfaces communes seront
rattachées en `touches_shared`, sans attribuer silencieusement au scope `core` les procédures
du scope `workflow`. Le template de `feature-new` est aussi couvert par
`workflow/feature-new-approval-step` : conserver son contrat d'approbation lors du changement.
Voir le HANDOFF dans le worklog pour les responsabilités et la reprise.

### Matrice de validation

Les assertions suivantes définissent l'acceptation. Les tests unitaires couvrent le moteur,
les racines, les erreurs et les consignes distribuées ; le smoke vérifie le rendu Copier et la
préservation de l'overlay. La quality gate complète reste requise avant DONE.

| Cas | Preuve attendue |
|---|---|
| Terme seulement dans le corps d'une fiche `done`, sans keywords utiles et avec `touches: []`. | Mesh interrogé en premier, puis fiche retrouvée au repli avec passage et ligne. |
| Résultat Mesh exact mais contenu insuffisant ; autre fiche portant la règle uniquement dans le corps. | Repli poursuivi malgré le succès de la recherche de métadonnées. |
| Règle tardive dans une longue fiche. | Passage retrouvé au-delà du préfixe que `--with-docs` aurait injecté. |
| Note uniquement dans une release note, un audit ou un pilote. | Recherche des fiches avant les autres documents ; provenance et portée limitées conservées. |
| Documentation suffisante pour le périmètre/version demandé. | Réponse sourcée puis arrêt ; aucune lecture du code ni nouvelle fiche proposée. |
| Documentation complète mais limitée à une ancienne version ; question sur l'état actuel. | Vérification de fraîcheur ciblée, sans assimiler la fraîcheur de l'index à celle de la règle. |
| Notes partielles, règles contradictoires ou homonyme concernant un autre objet. | Manques/contradictions exposés, correspondances non pertinentes écartées, code limité au besoin restant. |
| Aucun résultat valide vs rebuild Mesh échoué vs sortie JSON invalide. | États techniques distincts ; dégradation conservée même si le repli retrouve des notes. |
| Racine cachée, `docs_root=docs`, racine personnalisée et override `AI_CONTEXT_DOCS_ROOT`. | Même racine effective pour Mesh et repli ; aucun recours à `.docs` imposé. |
| Override projet absent, clé absente, liste locale remplaçant la liste générique, `[]`, doublons. | Priorité par clé et ordre déterministes ; racine principale conservée. |
| Absence de `yq`, YAML erroné, type incorrect ou syntaxe non supportée. | Formes documentées prises en charge ; sinon périmètre non évalué explicite, jamais liste vide inventée. |
| Exclusion, racine inaccessible, sortie plafonnée ou lien hors dépôt. | Périmètre respecté et limite déclarée ; pas de conclusion d'absence globale. |
| Fiche existante sous un autre id, puis collision d'id exacte. | Complément proposé si même intention ; aucune lecture globale de dossier ni doublon créé. |
| Copier avec Claude seul, Codex seul et les deux ; update avec overlay existant. | Même contrat de recherche, références résolues, paramètres locaux préservés et Pack A inchangé. |

Les bornes implémentées sont 10 documents, 20 correspondances, 1 000 caractères par extrait,
12 000 caractères au total et deux lignes de contexte. Toute borne atteinte rend le résultat
`partial` avec sa raison. `test-docs-search.sh`, `test-features-search.sh` et
`test-context-retrieval-guidance.sh` portent les fixtures et les assertions ciblées.

### Plan, limites et reprise

1. Cadrage et plan d'implémentation validés ; scope primaire et HANDOFF explicites.
2. Outil lexical, parseur borné, statuts techniques et configuration implémentés côté `core`.
3. HANDOFF `workflow` pris en charge dans `feature-new`, `document-feature` et `aic-frame`, avec
   parité runtime/template et Claude/Codex.
4. Tests ciblés, smoke complet, checks de distribution et quality gate verts ; notes de
   distribution actualisées.

- Bloquant actuel : aucun.
- Risque accepté : le jugement de suffisance reste agentique et doit être évalué sur traces.
  La recherche lexicale peut manquer une paraphrase sans terme commun ; sa portée est annoncée.
- Hors périmètre : recherche sémantique, hub, indexation globale des corps, remplissage massif des
  keywords, modification du code SQL consommateur, lecture de sources externes et déploiement.
- Doc Impact Decision : **C — fiche feature et docs de configuration/workflow mises à jour**.
- Prochaine action : livrer le commit autorisé, observer l'usage consommateur puis décider du
  passage à `done`. Aucun tag ni update consommateur n'est inclus dans cette livraison.

## Périmètre

Périmètre du runtime historique, complété par l'évolution documentaire livrée ci-dessus.

### Inclus

- Indexation de `title` (déjà requis par le schema, jusqu'ici jeté à l'indexation) et d'un champ
  optionnel `keywords` dans `.ai/.feature-index.json`.
- `features-search.sh` : recherche par mots sur id, title et keywords, pendant `intent` de
  `features-for-path.sh`.
- Classement par formulation individuelle, égalités complètes prioritaires, alias techniques
  atomiques (`COMP`, `PAN`, `BIL_SPORT`, `TVA1`) et combinaison bornée d'une ancre structurelle
  (`title` ou `id`) avec un seul keyword.
- Seuil de couverture explicite pour les requêtes multi-termes, sans pénaliser les recherches à un
  seul terme.
- Fraîcheur cohérente de l'index : manifeste de chemins dans le témoin volatil, snapshot avant/après
  scan et refus explicite d'un ancien index si une reconstruction requise échoue.
- Inventaire pre-turn compact sans titres, plafonné à 20 fiches et sélectionné en round-robin par
  scope sans focus ; un focus explicite réactive les titres détaillés.
- Prescription explicite du point d'entrée intent dans la section *On Demand* de `.ai/index.md`.
- Nudge de rédaction : le modèle crée `keywords: []` et `check-features.sh` avertit tant que
  l'auteur n'a pas renseigné le vocabulaire métier ou retiré explicitement la clé.
- `docs-search.sh` : repli lexical en deux étages, extraits bornés, lignes et racines parcourues
  exposées dans un contrat JSON ; recherche `rg` avec fallback `grep`.
- Racines complémentaires optionnelles via `context.retrieval.additional_roots`, avec override
  project-owned par clé et diagnostics explicites si la configuration ou le parcours est partiel.
- Consignes communes, workflows de création/documentation et `aic-frame` alignés sur la séquence
  Feature Mesh → corps des fiches → autres documents → code ciblé si nécessaire.
- Parité runtime/template sans changement du snapshot de clés du contrat public d'index.

### Hors périmètre

- Recherche sémantique ou embeddings : le mécanisme reste lexical et déterministe.
- Index global du corps des documents et chargement global des docs.
- Extension du hook `PreToolUse` aux outils de lecture : ne résout pas le premier message, où aucun
  path n'est encore connu.
- Activation du knowledge hub : hors sujet pour la récupération de fiches feature.
- Rédaction rétroactive de `keywords` sur toutes les fiches existantes : le champ est optionnel et se
  remplit à la touche.

## Comportement attendu

- `bash .ai/scripts/features-search.sh <mots>` évalue séparément l'id, son alias underscore, le
  titre, le scope et chaque keyword. Pour chaque keyword pris isolément, il évalue aussi
  `title + keyword` et `id + keyword` lorsque les deux parties apportent au moins un terme distinct.
  Aucun candidat ne contient deux keywords : des symptômes indépendants ne se cumulent pas.
- Une égalité normalisée avec un keyword complet reçoit 10 000 points, avec un titre 9 500, avec
  un id 9 000 et avec un scope 8 500. Hors égalité complète : terme couvert 100 points, token exact
  20, sous-chaîne 1, couverture complète 200 ; bonus de source 40/30/20/0 pour
  keyword/titre/id/scope. La sous-chaîne reste donc un fallback faible.
- Les égalités sont départagées par score, nombre de termes couverts, nombre de tokens exacts,
  puis `scope` et `id` en ordre lexical. Deux fiches portant explicitement la même formulation
  restent une ambiguïté assumée et déterministe.
- Une fiche est retenue si sa meilleure formulation couvre au moins un terme significatif normalisé
  distinct pour une requête à un terme, sinon `ceil(nombre_de_termes_distincts / 2)`. Ainsi une
  couverture de `1/4` est rejetée, tandis qu'une recherche légitime mono-terme et les requêtes
  courtes à deux termes restent possibles.
- Les termes normalisés sont dédupliqués avant le calcul : répéter un même mot ne peut pas augmenter
  artificiellement `matched`, `terms` ni satisfaire le seuil de couverture.
- Tous les statuts sont cherchés par défaut, `done` compris. `--status active,draft` restreint.
- Les diacritiques latin-1 courants sont repliés : `telechargement` et `téléchargement` matchent
  le même haystack.
- Les termes de deux caractères ou moins matchent un mot entier ; l'underscore est conservé dans
  les tokens, donc `BIL_SPORT` ne se décompose pas en termes génériques. Les tirets et underscores
  sont équivalents pour l'égalité normalisée d'un identifiant complet.
- Avec `yq` + `jq`, une fiche dont `keywords` est mal typé est bloquée par `check-features.sh`.
  Le fallback sans `yq` bloque au moins les scalaires et types non-string inline évidents.
  L'indexeur normalise avec warning et le consommateur ignore défensivement toute valeur résiduelle
  fautive : les autres fiches restent cherchables.
- Un `keywords: []` explicite reste valide et produit un warning de décision ; l'absence de la clé
  reste silencieuse pour préserver les fiches existantes.
- L'inventaire injecté par `pre-turn-reminder.sh` affiche au plus 20 ids sans titre par défaut. Il
  trie scopes et ids, puis prend une fiche par scope et par tour avant de recommencer ; les petits
  scopes restent donc représentés sous une limite globale. Le reminder pointe vers la recherche
  intentionnelle pour le reste. Avec `--focus=<scope>` ou `AI_CONTEXT_FOCUS=<scope>`, les titres
  détaillés sont affichés sur la sélection focalisée.

- Séparateur de fin d'options (2026-10-17) : `features-search.sh [--json] [--limit N] [--status a,b] [--] <mots…>`. Après `--`, chaque argument appartient à la requête, y compris ceux qui commencent par `--` ; avant `--`, une option inconnue reste refusée.

## Invariants

- Dans le moteur de métadonnées `features-search.sh`, l'index reste la seule source : aucune
  lecture du corps markdown des fiches. `docs-search.sh` porte le repli lexical distinct et
  conserve l'interdiction des listings et des recherches non bornées.
- `docs-search.sh` compare des racines normalisées : `./docs/`, `docs` et `./docs//features`
  désignent le même dossier. L'exclusion des fiches au second étage et le saut du frontmatter
  ne dépendent donc pas de la forme donnée à `docs_root`, qui reste sans validateur Copier.
- Les bornes `max_chars` et `max_excerpt_chars` comptent des points de code via `jq`, quelle
  que soit la locale du shell appelant : un extrait tronqué ne coupe jamais un caractère
  multi-octets et le budget ne varie pas entre un terminal UTF-8 et un hook en locale C.
- L'index est frais seulement si son témoin existe, contient exactement le jeu courant des chemins
  canoniques et si aucune fiche n'est plus récente que le témoin.
- Le témoin est créé avant le scan, enrichi du manifeste de chemins avant lecture, puis publié
  uniquement si les checksums et chemins avant/après sont identiques. Trois changements consécutifs
  font échouer le build sans remplacer l'index ni son témoin précédents.
- Un consommateur qui détecte un rebuild requis n'utilise jamais l'ancien index si le rebuild
  échoue ; `features-search`, `features-for-path`, `resume-features` et `pre-turn-reminder` partagent
  cette décision.
- `keywords` est optionnel : une fiche sans `keywords` reste valide, indexable et trouvable par son
  titre.
- Une violation de type sur `keywords` dégrade uniquement le rappel de la fiche fautive, jamais le
  service de recherche complet.
- La recherche est lexicale et déterministe : deux exécutions sur le même index donnent le même
  classement.
- Une combinaison de signaux contient exactement une ancre `title` ou `id` et un seul keyword ;
  chaque partie doit augmenter la couverture de l'union.
- Le seuil de confiance est dérivé uniquement du nombre de termes significatifs normalisés
  distincts : `1` pour une requête mono-terme, sinon `ceil(n/2)`.
- Tout keyword déclaré doit retrouver sa propre fiche dans le top 5 par défaut. Une égalité exacte
  unique vise le top 1 ; une formulation explicitement partagée expose l'ambiguïté.

## Contrats

- Les champs `title` et `keywords` ont été ajoutés en v1.1.0 comme évolution MINOR. Le correctif
  candidat v1.1.3 n'ajoute aucune clé publique : `schema_version` reste `"1"` et le snapshot de
  `tests/unit/test-build-feature-index-contract.sh` doit rester inchangé.
- `features-search.sh` sort en code 0 si au moins une fiche matche, 1 sinon : utilisable en garde
  dans un script appelant.
- `docs-search.sh --json --stage features|other-docs --term <terme>` retourne `matches`, `empty`,
  `partial` ou `error`, les racines effectivement traitées, des extraits avec lignes et les causes
  de troncature. Codes retour : 0, 1, 3 et 2 respectivement.
- `context.retrieval.additional_roots` est une liste optionnelle. Une clé présente dans
  `.ai/project/config.yml` remplace la liste générique ; son absence réutilise la valeur générique
  et `[]` désactive seulement les racines complémentaires.
- La sortie JSON interne conserve `score`, `matched`, `terms`, `exact_terms` et `match_kind` ;
  `terms` compte les termes significatifs normalisés distincts. Elle expose en plus
  `required_matches`, `coverage`, `candidate_sources`, `matched_keyword` et `confidence` pour
  expliquer le seuil et le signal gagnant. La route restant interne, ces ajouts ne modifient pas la
  surface CLI stable.
- `.ai/.feature-index.checked` reste gitignoré et reconstructible. Son contenu devient un tableau
  JSON trié de chemins canoniques ; ce sidecar interne évite d'ajouter une clé au contrat public
  `.ai/.feature-index.json`, dont `schema_version` reste `"1"`.
- Pour les listes block-style supportées, le fallback sans `yq` doit produire les mêmes
  `title`/`keywords` que le chemin `yq`, apostrophes comprises — d'où
  `extract_text_scalar_awk` / `extract_text_list_awk`, qui ne strippent que les quotes englobantes,
  là où `extract_scalar_awk` reste réservé aux valeurs kebab-case.
- La route `aic search` reste classée `interne` et non contractuelle jusqu'à mesure du rappel sur un
  corpus consommateur. Le point d'entrée prescrit et stable pendant l'expérimentation est le script
  `bash .ai/scripts/features-search.sh <mots>`.

- `--` : fin des options ; codes de sortie inchangés : 0 si au moins une fiche correspond, 1 si aucune, 2 sur option inconnue ou requête vide.

## Décisions

- **Enrichir l'index plutôt qu'étendre le hook `PreToolUse` aux outils de lecture.** Le hook ne se
  déclenche qu'avec un chemin déjà connu ; il ne peut donc pas servir de point d'entrée au premier
  message d'une session.
- **Ne pas passer par le knowledge hub.** `knowledge.sh search` fait un `contains` littéral et exige
  un hub qui n'existe pas dans les dépôts consommateurs ; il vise la connaissance publiée, pas les
  fiches feature.
- **Chercher tous les statuts par défaut.** La connaissance capitalisée vit dans les fiches `done`,
  que l'inventaire pre-turn masque ; les exclure reproduirait le trou que la feature comble.
- **Rester lexical, pas sémantique.** L'éthos du repo est bash/jq/yq sans dépendance ajoutée ; le
  rappel se paie en rédaction de `keywords`, pas en runtime.
- **Composer seulement une ancre et un keyword.** Le titre ou l'id apporte le sujet, un keyword
  apporte le symptôme ; agréger plusieurs keywords recréerait le cumul artificiel corrigé en
  v1.1.1.
- **Exiger la moitié arrondie au supérieur.** Le seuil `ceil(n/2)` coupe les résultats à un seul
  terme sur les requêtes longues tout en conservant le contrat mono-terme et les recherches à deux
  termes déjà utiles.

## Validation

- `bash tests/unit/test-features-search.sh` — recherche métier sur fiche `done`, repli des
  diacritiques, code 1 sans résultat, `--status`/`--limit`/`--json`, `keywords` scalaire et
  `[123]`, index pré-corrompu, nudge `keywords: []`, acronymes courts exacts seuls ou dans une
  requête mixte, et parité du fallback sans `yq`.
- `bash tests/unit/test-docs-search.sh` — corps d'une fiche `done`, release note, audit et dossier
  caché ; exclusion du second étage, règle tardive, override projet, fallback sans `yq`, racines
  invalides, troncature, parité `rg`/`grep`, `docs_root` personnalisé ou préfixé `./`, coupe en
  locale C sur texte accentué, budget global `max_chars` et aide complète.
- `bash tests/unit/test-context-retrieval-guidance.sh` — séquence, qualifications documentaires,
  absence de listing obligatoire, parité Claude/Codex et miroir du script.
- `bash tests/unit/test-features-search-quality.sh` — invariant exhaustif de tous les keywords du
  corpus, corpus golden de paraphrases, intentions transverses à résultats multiples,
  correspondance exacte, composition titre + keyword, absence de cumul entre keywords, seuil de
  couverture, formulations dupliquées et régressions `droit COMP`, `suppression bloquée`,
  `BIL_SPORT`. La sortie sépare rappel top 1/top 5, ambiguïtés, égalités de score et résultats
  interdits absents ; une requête répétant trois fois le même terme verrouille la couverture
  distincte.
- `bash tests/unit/test-feature-index-freshness.sh` — ajout antidaté, suppression, renommage,
  modification concurrente avec nouvelle tentative, échec de rebuild avec index précédent et
  checkpoint après ajout d'un worklog non canonique ; la suppression du répertoire `features`
  complet publie un index vide si cette absence reste stable pendant les contrôles.
- `bash tests/bench-features-search-keywords.sh <corpus-git> <chemin-features>` — archive le `HEAD`
  du corpus dans un répertoire temporaire, exerce chaque keyword avec le vrai CLI candidat et échoue
  si le top 5, le top 1 des formulations uniques ou la présence au rang 1 d'une fiche propriétaire
  pour chaque formulation dupliquée régresse.
- `bash tests/unit/test-pre-turn-reminder-compact.sh` — 100 fiches actives réparties sur quatre
  scopes : limite globale, représentation multi-scope déterministe, inventaire sans titres et
  titres disponibles avec focus explicite.
- `bash .ai/scripts/check-features.sh --no-write` — type de `keywords` validé à l'écriture.
- `bash tests/unit/test-build-feature-index-contract.sh` — snapshot de clés inchangé et
  `schema_version` toujours égal à `"1"`.
- `bash tests/unit/test-build-feature-index-fallback.sh`,
  `bash tests/unit/test-build-feature-index-fallback-frontmatter.sh`,
  `bash tests/unit/test-build-feature-index-robust.sh` — non-régression du parseur après
  l'extraction de `extract_list_awk_raw`.
- `bash .ai/scripts/check-dogfood-drift.sh` — parité runtime/template.
- `bash tests/smoke-test.sh` — rendu des profils, recherche vide du script rendu, tests unitaires
  intégrés et update Copier préservant `.ai/project/config.yml`.

### Mesures post-correctif du 2026-08-25

- Contexte du repo source, `bash .ai/scripts/measure-context-size.sh` : v1.1.0
  `1485` caractères (`371..495` tokens estimés) ; candidat v1.1.1 `1276`
  (`319..425`), soit `-209` caractères. Avec `AI_CONTEXT_SHOW_ALL_STATUS=1`,
  `7194` (`1798..2398`) devient `1765` (`441..588`).
- Fixture de 100 fiches actives, via
  `AI_CONTEXT_TEST_SOURCE_ROOT=/tmp/aic-v110-baseline AI_CONTEXT_MEASURE_ONLY=1 bash tests/unit/test-pre-turn-reminder-compact.sh`,
  puis le même test sur le
  candidat : mode global `9255 → 1563` caractères ; focus explicite inchangé à
  `9337` caractères.
- Recherche chaude sur le repo source, cinq appels chronométrés avec
  `/usr/bin/time -p bash .ai/scripts/features-search.sh --json 'recherche
  intentionnelle'` : médiane `0,06 s` en v1.1.0 et `0,08 s` sur le candidat.
  Le surcoût absolu de `0,02 s` paie le scoring séparé ; le contrôle de fraîcheur
  seul est mesuré à `0,02 s`.
- Copie isolée de `{dépôt consommateur}/` sous `/tmp`, indexée
  avec les scripts candidats : `122` fiches, `922` keywords ; chaque keyword a
  exercé le vrai CLI, avec `916/922` cibles en top 1 et `922/922` en top 5. Les
  trois régressions nommées retournent leur cible en premier avec
  `match_kind=exact_keyword`.

### Mesures du candidat du 2026-08-26

- Copie isolée du `HEAD` de `{dépôt consommateur}/`, obtenue par `git archive`
  puis indexée et interrogée avec les scripts candidats :
  `122` fiches et `922` keywords ; `916/922` occurrences au rang 1, `922/922` dans le top 5 et
  `910/910` keywords uniques au rang 1. Les `12` occurrences non uniques représentent exactement
  six formulations partagées par deux fiches. La commande, la provenance, les hashes candidats et
  la sortie brute sont consignés dans
  [l'annexe reproductible](feature-intent-retrieval.worklog.md#2026-08-26--annexe-reproductible-du-candidat-v113).
- Sur cette même copie, `suppression taux tva déjà utilisé` classe
  `back/ticketing-settings-vat-rates-api` au rang 1 avec `match_kind=title_keyword` ;
  `pays suppression bloquée` classe `product/countries` au rang 1. `suppression bloquée`,
  `droit COMP` et `BIL_SPORT` conservent `match_kind=exact_keyword`.
- Recherche chaude sur ce corpus, sept appels du vrai CLI chronométrés avec `/usr/bin/time -p` :
  médiane `0,31 s` sur le tag v1.1.2 et `0,32 s` sur le candidat, soit `+0,01 s` (`+3,2 %`)
  à la résolution de `10 ms`.
- Garde de fraîcheur après ajout d'un worklog non canonique, fixture de `71` fiches et trois lots de
  `50` appels : avant correctif, médiane `2,27 s` par lot (`45,4 ms/appel`) car le manifeste était
  rescanné ; après checkpoint, médiane `0,22 s` (`4,4 ms/appel`). Les séries brutes et la commande
  qui appelle directement `feature_index_is_fresh` sont dans la même annexe.
- Fixture reminder `32 back / 57 front / 4 product / 7 security` : `20` fiches affichées, réparties
  en `6 / 5 / 4 / 5`, pour `1575` caractères en mode global. Le focus détaillé reste séparé.

- `tests/unit/test-features-search.sh` couvre `-- --committed-only`, une requête après `--` combinée à `--json` et `--limit`, et le refus d'une option inconnue sans `--`.

## Déploiement / rollback

- **Déploiement consommateur** : après publication seulement, appliquer
  `copier update --vcs-ref=v1.1.3 --conflict=rej` à `BOB.Cadrage` et `BOBV2`, puis reconstruire
  l'index
  (`bash .ai/scripts/build-feature-index.sh --write`). Aucun champ obligatoire ajouté, donc aucune
  fiche existante à migrer. `ticketing.apps` reste un corpus d'audit en lecture seule et n'est pas
  un consommateur à mettre à jour.
- **Effet immédiat sans rédaction** : la reconstruction adopte le témoin strict, le classement
  corrigé et l'inventaire compact ; les fiches et leurs `keywords` restent inchangés.
- **Rollback** : revenir au tag v1.1.2 par Git/Copier, puis reconstruire l'index. Les fiches portant
  des `keywords:` restent compatibles dans les deux sens.

## Risques

- Le focus explicite réactive volontairement les titres et peut donc être plus volumineux que
  l'inventaire compact global. C'est un coût local au travail focalisé, pas un coût payé à chaque
  tour sans intention explicite.
- La couverture métier reste dépendante des `keywords` rédigés. Le corpus golden
  verrouille les formulations connues et toutes ses valeurs déclarées, mais ne
  remplace pas l'observation continue des requêtes réelles d'un consommateur.
- La recherche reste lexicale : une fiche sans `keywords` métier et nommée d'après le code reste
  difficile à retrouver. Le champ est le remède, son remplissage est une discipline de rédaction.
- La prescription en prose peut être ignorée : la première fiche retouchée après livraison de la
  recherche n'a pas reçu ses `keywords`. Le modèle et le checker portent désormais un nudge
  mécanique et explicite, sans rendre le champ obligatoire pour les fiches existantes.

## Historique / décisions

- 2026-09-07 — reprise implémentée après l'incident BOB.Cadrage : ajout du repli lexical borné
  `docs-search.sh`, des racines complémentaires project-owned et de quatre statuts techniques.
  Les consignes communes et les workflows Claude/Codex recherchent désormais le corps des fiches
  puis les autres documents configurés avant de conclure ou de proposer une nouvelle fiche.
- 2026-08-26 — limites restantes de v1.1.2 reproduites : la meilleure formulation isolée perdait
  les intentions titre + symptôme, le filtre `hits > 0` acceptait une couverture `1/4`, la tranche
  globale du reminder pouvait ne montrer que `back`, et un worklog avançait durablement le mtime du
  scope. Décision PATCH v1.1.3 : candidats `title|id + un keyword`, seuil `ceil(n/2)`, round-robin
  par scope et checkpoint sûr du témoin après manifeste canonique inchangé. Le contrat public de
  l'index reste en schema `"1"`.
- 2026-08-26 — revue indépendante : les termes répétés contournaient le seuil de couverture et un
  root `features` supprimé rendait le snapshot vide incohérent. Les termes sont désormais uniques ;
  le checkpoint compare aussi la présence du root avant/après et accepte seulement son absence
  stable. Les deux cas ont une non-régression dédiée.

- 2026-08-25 — audit post-v1.1.0 : le principe des keywords est validé sur un consommateur mais
  quatre défauts sont prouvés puis verrouillés par tests discriminants : index silencieusement
  obsolète, formulations exactes noyées par fusion, absence de corpus versionné et rappel pre-turn
  surdimensionné. Décision PATCH : conserver la recherche lexicale et le contrat JSON public,
  déplacer le manifeste de chemins dans le sidecar ignoré, scorer la meilleure formulation et
  plafonner l'inventaire sans focus.
- 2026-08-25 — gate finale : 61/61 tests unitaires et smoke complet passent dans une copie Git
  propre du candidat ; contrôles structurels, docs strictes, couverture 121/121, fraîcheur staged
  et worktree, dogfood et cohérence release sont verts. La fiche reste en review jusqu'à décision
  de commit/publication du PATCH v1.1.1.

- 2026-08-20 — constat remonté depuis un dépôt consommateur au template `v1.0.1-6-g06bbbbc` :
  `.ai/index.md` annonce « l'intent ou les paths », seul `paths` est outillé. Vérifié sur HEAD
  `06bbbbc`.
- 2026-08-20 — après review contradictoire, la route `aic.sh search` reste disponible mais classée
  `interne`, hors manifeste stable, jusqu'à une mesure de rappel non circulaire sur corpus réel.
- 2026-08-20 — robustesse : `keywords` scalaire reproduit un plantage jq global ; le checker le
  bloque désormais, l'indexeur le normalise avec warning et le consommateur se protège d'un ancien
  index. Les acronymes courts utilisent une égalité de token.
- 2026-08-20 — arbitrage : enrichir l'index (`title` déjà présent dans toutes les fiches mais jeté à
  l'indexation, plus `keywords` optionnel) et prescrire `features-search.sh`, plutôt qu'étendre le
  hook aux outils de lecture ou activer le knowledge hub.
- 2026-08-21 — retour contradictoire : la feature `session-injection-dedup` précédait ce commit dans
  l'historique Git, mais sa première retouche postérieure a bien ignoré la prescription. Décision :
  conserver `keywords` optionnel et ajouter un nudge mécanique (`keywords: []` dans le starter,
  warning tant que la décision n'est pas prise), puis verrouiller les cas scalaire, `[123]` et index
  déjà corrompu dans le test de recherche.
- 2026-09-08 — correctif candidat v1.3.3 après l'audit du delta v1.3.0 → v1.3.2 : racines
  normalisées dans `docs-search.sh` (un `docs_root` préfixé `./` laissait fuir le corps des fiches
  au second étage), bornes comptées en points de code quelle que soit la locale, `--help` complet.
  Contrat JSON, codes retour et configuration inchangés.
- 2026-10-17 (lot C0, reprise par Claude du travail Codex) : `features-search.sh` accepte `--` pour une requête qui commence par `--` (trois mots-clés de procédure étaient refusés comme options inconnues, audit fonctionnel du 17 octobre) ; les consignes et le rappel l'emploient.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 3) : `features-search.sh` (et miroir) indique les règles liées à une fiche : champ JSON additif `rules` (présent seulement avec un lien) et lignes texte ; classement, golden et sortie d'une fiche sans lien inchangés (`test-features-search-rules.sh`, `test-features-search-quality.sh`).
- 2026-11-28 (HANDOFF workflow → core, traversée par `workflow/knowledge-reference-extraction`, lot 3, non commité) : `features-search.sh` (et miroir) ajoute le champ JSON `review` et deux lignes de texte (relecture, incohérences ouvertes) aux seules fiches `reference`/`contract` ; classement, codes retour et autres champs inchangés (test `test-knowledge-reference-review.sh`, `test-features-search*` verts).
- 2026-11-30 (traversée par `core/feature-reference-lifecycle-accuracy`) : `features-search.sh` ajoute le champ JSON `accuracy` (null si absent) sur les mêmes fiches que `review`, et affiche en mots le cycle de vie (« prévue, pas encore codée »), l'exactitude (« à répercuter »…) et la validation d'une référence. Classement inchangé.
- 2026-12-01 (traversée par `core/rule-reference-search`) : `features-search.sh` (et miroir) gagne l'option `--rules` : seulement les fiches `reference`/`contract`, texte des sections Règle, Périmètre et Exceptions cherché, applicables d'abord, champ JSON `applicable`, coupure signalée, repli vers le hub. Sans l'option, sortie, classement et codes retour inchangés (`test-features-search*` verts).
- 2026-12-06 (traversée par `workflow/aic-frame-dialogue-intention`) : règles de dialogue ajoutées à la procédure de cadrage `aic-frame` et à ses trois copies ; étapes, niveaux, recherche progressive et format de sortie inchangés.
- 2026-12-07 (traversée par `workflow/aic-frame-dialogue-intention`) : la règle « demande déjà complète » de la procédure de cadrage précise que la reformulation et les façons de faire tiennent dans le même message ; étapes, niveaux, recherche progressive et format de sortie inchangés.
- 2026-12-07 (traversée par `workflow/aic-frame-dialogue-intention`) : ligne de fin de la procédure de cadrage retirée ; règles, étapes, niveaux et format de sortie inchangés.
- 2026-12-19 (traversée par `core/rule-reference-search`, références des dépôts déclarés) : la recherche montre aussi les références des dépôts déclarés ; sans dépôt déclaré, sortie et classement inchangés.
- 2026-12-19 (traversée par `core/rule-reference-search`, recherche accélérée) : accents, mots et phrase exacte calculés sans expression régulière ; résultats et classement de la recherche ordinaire inchangés, 42 recherches réelles identiques à l'octet.
- 2026-12-25 (demande de Huy, « améliorer la détection des features ») : **fiches proches** (`_features-near.sh`). La recherche stricte exige la moitié des mots dans un même champ : une phrase entière ne trouvait souvent rien. La nouvelle recherche classe toutes les fiches par rareté des mots (BM25) sur le titre, l'identifiant, les mots-clés et le « Résumé ». Mesure sur 43 commits du dépôt, titre du commit comme requête et fiches modifiées comme réponse attendue : bonne fiche dans les trois premières 24 fois sur 43, contre 7 avec la recherche stricte. Échantillon petit et un peu favorable, car un titre de commit reprend souvent les mots de la fiche. Le JSON, le classement et le code de sortie de la recherche stricte ne changent pas : les fiches proches s'ajoutent à la sortie texte et ont leur option `--near`. Le rappel de tour en cite jusqu'à trois (`workflow/pre-turn-reminder`).
- 2026-12-25 — Réutilisation (`.ai/rules/utility-reuse.md`) : recherche de `BM25`, `rareté`, `stem` et `racine` dans `.ai/scripts` ; aucun classement par rareté existant. `fold` de `features-search.sh` est en jq et ne traite pas un texte de plusieurs lignes ; le repli des accents est donc réécrit en awk dans la nouvelle lib, seule à lire le corps des fiches. Pas d'index supplémentaire : 121 fiches lues en moins de 0,1 s.
- 2026-12-25 (suite, relecture par un second agent) : une demande faite seulement de mots vides rend `[]` et le code 1 au lieu de 141 ; le « Résumé » est lu sur 4 000 octets au plus ; une lib abîmée ne fait plus perdre le rappel de tour ; les fiches déjà citées laissent la place aux suivantes. Durée du rappel complet mesurée à 1,1 s sur 500 fiches (Linux, awk BSD) ; Mac et Windows non mesurés.
- 2026-12-25 (fix) : sous Bash 3.2 (macOS), une `_features-near.sh` abîmée (conflit Git, erreur de syntaxe) arrêtait la recherche ordinaire et le rappel de tour avec le code 2, malgré le `||` ou le `&&` prévu pour continuer. Le fichier est désormais chargé entre `set +e` et `set -e`, et son code de retour est lu. `eval "$(<fichier)"`, qui tient aussi, est écarté : il passe par une lecture de plus et fait perdre le nom du fichier dans les messages d'erreur. Test : `tests/unit/test-features-near.sh`.
