---
id: knowledge-business-rule-links
scope: workflow
title: Relier une fiche feature aux règles métier qu'elle applique ou propose de changer
status: active
type: feature
description: "Distingue la règle métier (fiche de référence du dépôt dont le code porte la règle, destination de toute nouvelle règle métier ; le hub de connaissances n'en reçoit plus) de l'intention livrable (fiche feature) par des liens additifs « applique » et « propose de changer », une recherche qui signale l'autorité et une recherche inverse des livrables impactés."
depends_on:
  - workflow/knowledge-publish-search-link
  - core/knowledge-source-contract
  - core/okf-strict-profile
  - core/rule-reference-search
touches:
  - .docs/features/workflow/knowledge-business-rule-links.md
  - .docs/features/workflow/knowledge-business-rule-links.worklog.md
  - .ai/workflows/business-knowledge.md
  - template/.ai/workflows/business-knowledge.md.jinja
  - .ai/workflows/business-knowledge-liens.md
  - template/.ai/workflows/business-knowledge-liens.md.jinja
  - .ai/workflows/business-knowledge-nouvelle.md
  - template/.ai/workflows/business-knowledge-nouvelle.md.jinja
  - .ai/workflows/business-knowledge-reference.md
  - template/.ai/workflows/business-knowledge-reference.md.jinja
  - .ai/workflows/business-knowledge-verification.md
  - template/.ai/workflows/business-knowledge-verification.md.jinja
  - .ai/workflows/business-knowledge-reprise.md
  - template/.ai/workflows/business-knowledge-reprise.md.jinja
  - tests/unit/test-knowledge-business-links.sh
  - tests/unit/test-business-knowledge-pointers.sh
  - tests/unit/test-knowledge-neighbor-repos.sh
  - tests/unit/test-features-search-rules.sh
  - .docs/pilots/0000-template-reprise.md
  - template/{{docs_root}}/pilots/0000-template-reprise.md.jinja
  - tests/fixtures/business-knowledge-corpus.sh
  - .docs/features/workflow/knowledge-business-rule-links/plan-de-validation.md
touches_shared:
  - .ai/scripts/knowledge.sh
  - template/.ai/scripts/knowledge.sh.jinja
product:
  initiative: product/knowledge-federation
  contribution: "Relie les fiches feature à une référence métier vérifiée (fiche de référence ; règles héritées du hub encore lisibles), sans second registre."
  evidence: "test-knowledge-business-links PASS ; évaluation comparative sur corpus fictif (voir ## Validation)."
keywords:
  - quelle règle métier s'applique
  - fiche métier ou fiche feature
  - feature applique une règle
  - feature propose de changer une règle
  - livrables impactés si une règle change
  - copie locale contradictoire d'une règle
  - règle vérifiée avec preuve
  - brouillon ou règle retirée non applicable
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: true
    ux: true
    api_contract: true
    rollout: true
    observability: false
progress:
  phase: review
  step: "Lot « une référence par règle métier » recalé sur le cycle planned de main (2026-11-30), en revue ; chantier liens v1.21 : lots 1 à 3 publiés (v1.21.0), niveau 2 du plan joué le 2026-11-28 : V1 à V5 verts, V6 partiel, V7 en échec."
  blockers: []
  resume_hint: "Livrer le lot « une référence par règle métier » (aic-ship) ; décider la correction de V6 (règle absente de features-for-path quand la fiche liée n'est pas première, script hors workflow) et de V7 (serveur de base documentaire, autre dépôt) ; corriger les défauts reportés en 1.21.1 (plan, section 0) ; niveau 3 ; puis clôture (feature-done)."
  updated: 2026-11-30
---

# Relier une fiche feature aux règles métier qu'elle applique ou propose de changer

## Résumé

Une fiche feature (profil OKF) décrit une intention livrable : ce qu'on livre,
ce que ça change et comment on sait que ça marche. Elle peut toucher plusieurs
métiers et n'est jamais découpée par domaine. Une règle métier répond à une
autre question : quelle règle s'applique, dans quel périmètre, avec quelles
exceptions. Depuis le 2026-11-29, toute règle métier repérée derrière une
intention a sa propre référence, même si un seul livrable l'applique : le
cadrage la repère, la référence est créée d'abord, et les livrables (pages,
API) la lient. Changer la règle donne alors, par `knowledge impacts`, la liste
des livrables liés à revoir (liste complète seulement si chaque livrable lie ses
règles ; sinon « livrables liés connus »). Depuis le 2026-12-01, toute
nouvelle règle métier va dans une fiche `reference` : le hub de connaissances
(`knowledge/<projet>/<id>.md`, contrat `core/knowledge-source-contract`,
`type: business_rule`) ne reçoit plus de nouvelle règle, et une règle qui s'y
trouve encore reste lisible et citable, mais sa migration n'a pas de
procédure : le cadrage s'arrête et demande à l'utilisateur. Les fiches feature citent
la référence par deux liens additifs et optionnels :

- `external_refs.knowledge_applies` : la feature applique la règle en vigueur ;
- `external_refs.knowledge_proposes` : la feature propose de changer la règle.
  Une proposition ne remplace jamais la règle en vigueur.

Quand la référence existe déjà comme fiche feature de type `reference` ou
`contract`, les mêmes liens la visent par `feature://<scope>/<id>` (ou
`feature://<dépôt>/<scope>/<id>` pour un autre dépôt) : la règle n'est pas
recopiée dans le hub. Aucun nouveau type de fiche, aucun second registre,
aucun champ obligatoire.

## Objectif

Permettre de répondre à trois questions sans dupliquer la règle :
« quelle règle s'applique ? » (recherche des fiches `reference` ou `contract`
par `features-search --rules`, puis des règles héritées du hub par `knowledge search`,
avec l'autorité affichée),
« que livre cette évolution ? » (recherche des fiches feature, inchangée) et
« quels livrables sont impactés si cette règle change ? » (recherche inverse
calculée depuis les liens, jamais maintenue à la main).

## Périmètre

### Inclus

- Convention de liens `knowledge_applies` / `knowledge_proposes` sous
  `external_refs`, qui reste un objet libre ; depuis le 2026-11-27 le schéma
  feature décrit ces deux clés facultatives, sans rien exiger.
- `knowledge link --relation applies|proposes` produit le bon extrait (hub
  seulement ; un lien `feature://` s'écrit à la main).
- `knowledge search` : tous les termes doivent figurer (au lieu de la phrase
  exacte, ce qui garde tous les anciens résultats), statut d'applicabilité et
  d'autorité par résultat, résultats applicables en tête, propositions de
  changement en cours signalées.
- `knowledge impacts <règle>` : livrables qui appliquent ou proposent de
  changer une règle, calculés depuis l'index des fiches.
- Cible `feature://` dans les mêmes liens : `impacts` la résout dans l'index
  des fiches (type, statut) ; `check-links` contrôle existence, statut et type.
- `knowledge check-links [--strict]` : liens inconnus, retirés, brouillons
  appliqués, copies locales citées à la place de la source, fiches citées
  inconnues, retirées, en brouillon ou qui ne sont pas de type
  `reference`/`contract`.
- `knowledge publish --type business_rule` : refusé (décision du
  2026-12-01, le hub ne reçoit plus de nouvelle règle métier) ; le message
  renvoie vers une fiche `reference` du dépôt dont le code porte la règle.
- Copie locale : `canonical_ref: knowledge://<projet>/<id>` ; la recherche
  renvoie à la source applicable et signale l'écart de résumé.
- Guide de rédaction `.ai/workflows/business-knowledge.md` (quand créer une
  fiche métier, quand s'en abstenir, deux exemples complets).
- Consigne des agents et routines automatiques (chercher la référence avant
  d'écrire une condition, un seuil ou un délai ; renvoi et lien, jamais un
  résumé ; priorité sur une consigne locale contraire), reprise opportuniste
  des fiches existantes avec fichier de pilotage des divergences, définition
  d'une référence vérifiée, cycle `proposes` → `applies`, cas multi-dépôts :
  dans le guide seul.
- Renvois d'une ligne vers le guide, au moment de l'action : procédures
  `document-feature`, `feature-new`, `feature-update`, `feature-done`,
  `feature-audit`, skills `aic-document-feature` et `aic-frame`, gabarit de
  fiche, modules de revue `business` et `documentation`, gates
  (`check-links` informatif en Phase 1).
- Dépôts voisins facultatifs (chemins propres à chaque poste, dans
  `.ai/neighbors.local` non versionné ou `AI_CONTEXT_NEIGHBOR_REPOS`) lus en lecture seule par `check-links` et `impacts` ; mode strict
  facultatif du projet (`knowledge.links_strict`, `check-links --gate`).
- `features-for-path.sh --with-docs` : une ligne « règle appliquée » ou
  « changement de règle proposé » par lien d'une fiche, comptée dans le
  budget, comme toute la sortie du contexte injecté (introduction, en-têtes,
  rappels, note) ; au-delà, un marqueur dit combien de règles manquent ;
  description des deux clés dans `feature.schema.json` ; avertissement non bloquant de
  `check-features` sur une forme de lien invalide.
- Renvois P2/P3 : `dev-plan.md`, skills `aic-dev`, `aic-pilot` (gabarit de
  reprise `.docs/pilots/0000-template-reprise.md`), `aic-status` (liens
  cassés, propositions en cours) et `aic-onboard` ; `features-search.sh`
  indique les règles liées (champ JSON additif `rules`) ; glossaire et
  `docs/getting-started.md`.

### Hors périmètre

- Cycle d'une règle nouvelle après sa création (validation `planned`,
  vérification contre le code, contrôle à la clôture, exactitude) : porté par
  `workflow/knowledge-rule-planned-then-verified`, livré ; ce lot y renvoie
  sans le redéfinir.
- Réécriture en masse des fiches existantes, nouveau type OKF : la reprise
  est opportuniste ; une divergence entre une copie et sa référence ne se tranche jamais d'après la seule formulation de l'une ou de l'autre, mais d'après le code (voir les décisions de cette fiche), la procédure de reprise relevant de `workflow/knowledge-rule-copy-campaign`.
- Porter `freshness.evidence` et `canonical_ref` dans `index.json` et dans
  `knowledge.schema.json` (scope core) : HANDOFF traité le 2026-11-26 dans
  `core/knowledge-source-contract`. Depuis, `knowledge.sh` lit ces deux champs
  dans l'index du hub ; il ne les lit plus dans le Markdown.
- Copie locale et source dans deux hubs différents.
- Écriture dans un dépôt voisin, découverte automatique des dépôts voisins,
  hub de connaissances d'un dépôt voisin : chaque poste indique les chemins à la main et
  lue en lecture seule, pour les liens `feature://` seulement.
- MCP et index des projets consommateurs : non modifiés, non validés.
- Détection sémantique d'une contradiction : seul l'écart de texte du résumé
  est détecté.

### Granularité / nommage

Une fiche, scope `workflow`, au-dessus de `workflow/knowledge-publish-search-link`
dont elle étend `knowledge.sh` (déclaré en `touches_shared`).

## Invariants

- Une fiche feature par intention livrable ; techniquement, les liens métier sont optionnels : une fiche existante sans lien reste valide, et aucun contrôle n'en exige pour une fiche existante (depuis le lot `workflow/rangement-regles-metier-et-decisions`, une fiche de type feature créée ou close répond sur ses règles métier : `knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, sauf dépôt qui pose `knowledge.rule_declaration: off`). La règle de cadrage est autre : toute nouvelle intention qui applique ou modifie une règle métier lie sa référence, créée d'abord si elle manque.
- Une fiche sans lien métier reste valide et ressort de `features-search`
  exactement comme avant : même classement, même sortie, aucune clé requise
  ajoutée au schéma feature (qui décrit seulement les deux clés facultatives) ;
  l'index des fiches ne change que sans yq, où il lit depuis le 2026-11-26 les
  listes sous `external_refs` comme yq.
- Une valeur qui porte déjà un schéma `xxx://` n'est jamais préfixée par
  `knowledge://` ; `knowledge://p/id` et `p/id` gardent leur sens.
- Le lien historique `external_refs.knowledge` reste lu, comme relation non
  qualifiée (`references`).
- Une fiche `reference` ou `contract` est « applicable » au statut `active`
  ou `done`, et « vérifiée » quand sa relecture est valide (guide,
  « Référence vérifiée »). Un brouillon ou une règle prévue ne l'est jamais.
- Une règle héritée du hub n'est « applicable » que si elle est `published`
  et n'est pas une copie locale. Un brouillon, une règle obsolète ou retirée
  ne l'est jamais. Elle n'est « vérifiée » que si `freshness.status: verified`
  et `freshness.evidence` non vide. La date d'import n'est jamais une preuve.
- Les liens inverses ne sont jamais écrits : `impacts` les calcule.
- Le guide est la source unique de la logique des liens ; ailleurs, un renvoi
  d'une ligne : le déclencheur et la section du guide, jamais la logique
  (`test-business-knowledge-pointers.sh` refuse toute suite de sept mots du
  guide dans une surface de renvoi).
- Lors de la reprise de l'existant, une copie qui diverge de sa référence se
  tranche d'après le code ; seul ce que le code ne permet pas de trancher reste
  ouvert, consigné sans bloquer. En développement, la référence publiée fait
  foi : un code qui s'en écarte est un défaut du livrable (guide, « Qui fait
  foi »).
- Toute règle métier a une seule référence ; un livrable la lie et ne la
  recopie jamais, même en résumé. Le comportement propre d'un écran ou d'une
  API (disposition, libellés, format de réponse) reste dans sa fiche.

## Décisions

- Option retenue : réutiliser le hub de connaissances avec des liens explicites,
  plutôt qu'une convention de rédaction seule (aucune autorité, aucune
  recherche inverse) ou un nouveau type de fiche (second registre, migration).
- Clés plates `knowledge_applies` / `knowledge_proposes` plutôt qu'un objet sous
  `knowledge` : la forme liste de `external_refs.knowledge` produite par
  `knowledge link` reste inchangée pour ses lecteurs actuels.
- Recherche du hub : passage de « la phrase entière doit figurer » à « tous les
  termes doivent figurer ». Toute entrée trouvée avant l'est encore.

- Liens vers une fiche (`feature://`) : la référence d'une règle partagée
  existe souvent déjà comme fiche `reference` ou `contract`, parfois dans un
  autre dépôt (constat sur un projet consommateur réel). Obliger à la recopier
  dans le hub créerait une seconde source de vérité ; les mêmes liens peuvent
  donc viser la fiche existante. Depuis le 2026-12-01, le hub ne reçoit plus
  de nouvelle règle métier : la référence est une fiche `reference` du dépôt
  dont le code porte la règle.
- Une référence par règle métier, même appliquée par un seul livrable
  (décision utilisateur du 2026-11-29) : le cadrage repère les règles derrière
  chaque intention et les fait exister avant les livrables, pour qu'un
  changement de règle désigne tous les livrables impactés (`knowledge
  impacts`). Écarté : garder la règle dans la fiche du livrable tant qu'elle
  n'est pas partagée (la règle reste noyée, et le jour où un second livrable
  l'applique il faut une reprise).
- Règle nouvelle, posée par l'intention elle-même : sa référence est rédigée au
  cadrage, avant le livrable, sans exception (décision utilisateur du
  2026-11-29, qui remplace « la fiche du livrable suffit sans code »). Elle
  suit la procédure « Rédiger une règle nouvelle » du guide : confirmation
  humaine, fiche `reference` créée dans sa propre tâche, validée par son
  propriétaire (statut `planned`), puis HANDOFF confirmé avant la fiche du
  livrable. La suite du cycle est celle de « Règle nouvelle, validée avant
  son code » (`workflow/knowledge-rule-planned-then-verified`).
- Règle codée dans un autre dépôt que celui qui l'applique : sa référence vit
  dans le dépôt dont le code la porte (décision utilisateur du 2026-12-01,
  après l'essai de cadrage sur un projet consommateur dont la règle est codée
  dans les procédures SQL d'un dépôt TFVC). Le projet qui l'applique s'y relie
  par un lien inter-dépôts et inscrit la référence « à créer dans le dépôt du code »
  comme préalable, sans écrire dans l'autre dépôt. Quand plusieurs dépôts en
  codent une partie, la référence va au dépôt dont le code produit le résultat
  de la règle (refus renvoyé, date ou état enregistré) ; un contrôle qui ne
  fait que le redoubler en amont, dans un autre dépôt, y est cité (cas de
  l'essai : contrôle d'âge redoublé en C#, date de fin calculée en SQL).
  Toute nouvelle règle métier va dans une fiche `reference`, même quand des
  projets sans dépôt commun appliquent la règle (décision utilisateur du
  2026-12-01, migration de l'ancien modèle vers les fiches de référence) : le
  hub ne reçoit plus de nouvelle règle métier ; une règle qui s'y trouve
  encore est un cas hérité, lisible et citable ; `knowledge copies --check`
  la refuse (code 3, motif `hub_rule_to_migrate`) et sa migration vers une
  fiche `reference` n'a pas de procédure : si elle devient nécessaire, le
  cadrage s'arrête et demande à l'utilisateur. Les autres outils du hub
  restent en place. Une fiche `contract` qui porte déjà une règle reste
  citable et utilisable ; elle ne reçoit pas de nouvelle règle métier. Écartés : le hub pour toute règle partagée (référence loin du code
  qui la vérifie) ; deux rangements séparés par un critère (chaque critère
  essayé a créé un cas limite, revues `2026-12-01-depot-du-code-4` à `-9`).
  Règle que plusieurs dépôts sans dépôt commun codent chacun de leur côté :
  cas non couvert, jamais rencontré ; le cadrage s'arrête et demande à
  l'utilisateur où ranger la référence (décision utilisateur du 2026-12-01).
  Règle nouvelle, encore sans code : sa référence est créée dans le dépôt qui
  la codera, désigné et confirmé au cadrage ; tant que ce dépôt n'est pas
  décidé, le cadrage s'arrête (décision utilisateur du 2026-12-01). Écarté :
  le dépôt où se fait le cadrage (référence à déplacer dès que le code
  atterrit ailleurs).
  Écarté : la ranger dans le
  projet qui l'applique (la relecture contre le code citerait un autre dépôt,
  et chaque projet appelant en créerait une).

## Comportement attendu

Voir `.ai/workflows/business-knowledge.md` pour la procédure et les exemples.

## Contrats

Liens dans une fiche feature (forme liste en bloc ou en ligne) :

```yaml
external_refs:
  knowledge_applies:
    - knowledge://crm/relance-eligibilite-produits
  knowledge_proposes: [knowledge://crm/remise-fidelite]
```

Champs optionnels d'une entrée du hub (au-delà du contrat core) :

```yaml
freshness:
  checked_at: 2026-11-20
  status: verified
  evidence: "Revue CRM du 2026-11-20, ticket CRM-412"
canonical_ref: knowledge://crm/relance-eligibilite-produits   # copie locale seulement
```

Champs ajoutés aux résultats `knowledge search --json` (additifs) :
`applicable` (booléen), `authority` (`reference`, `local_copy`, `draft`,
`deprecated`), `verification` (`verified`, `claimed_without_evidence`,
`unverified`, `stale`), `canonical_ref`, `divergence`, `pending_proposals`.

`knowledge impacts --json <règle>` : `{uri, known, status, impacts: [{feature,
status, relation, path}]}`.

Cible de lien vers une fiche, admise dans `knowledge_applies`,
`knowledge_proposes` et `knowledge` :

- `feature://<scope>/<id>` : fiche du dépôt courant ;
- `feature://<dépôt>/<scope>/<id>` : fiche d'un autre dépôt, résolue
  seulement quand le poste indique le chemin de ce dépôt et qu'il y est
  présent (voir « Dépôts voisins » ci-dessous).

`knowledge impacts --json feature://...` : `{uri, known, status, type,
target_kind: "feature"|"external_feature", repo, repo_available, impacts: [...]}`
(`known: null` pour un dépôt non déclaré ou illisible). Problèmes de
`check-links` pour une fiche résolue (locale ou d'un voisin présent) :
`unknown`, `retired` (`deprecated` ou `archived`), `applies_draft`,
`not_reference` (type ni `reference` ni `contract`) ; pour un dépôt non
déclaré : `external`, et déclaré mais illisible : `neighbor_unavailable`.
Comme les autres problèmes, ces deux-là font échouer `--strict`.

Règle unique des URI `feature://` (`check-links` et `impacts`) : 2 segments
(local) ou 3 (autre dépôt), chacun non vide et conforme à
`^[a-z0-9][a-z0-9._-]*$`. Sinon : problème `invalid` (« lien feature mal
formé »), bloquant en `--strict`, et `impacts` refuse la référence.

Dépôts voisins : leurs chemins dépendent du poste, ils ne sont jamais
versionnés. Source, par priorité :

1. variable `AI_CONTEXT_NEIGHBOR_REPOS`, paires `nom=chemin` séparées par `;`,
   prioritaire dès qu'elle est définie, même vide ;
2. sinon fichier `.ai/neighbors.local` (ignoré par Git), une ligne
   `nom=chemin` ; lignes vides et lignes qui commencent par `#` ignorées.

```text
# .ai/neighbors.local
autre-depot=../autre-depot
```

- Liste blanche : nom `^[a-z0-9][a-z0-9._-]*$`, un seul `=`, chemin non vide,
  sans guillemet ni espace au bord (espaces intérieurs admis). Chemin
  relatif : relatif à la racine du dépôt ; `~` : dossier personnel. Toute
  autre ligne ou paire, un nom en double ou invalide, un fichier illisible :
  `check-links` (avec ou sans `--gate`) et `impacts` s'arrêtent en erreur
  (`neighbor_repos_unreadable` en `--json`), jamais de ligne ignorée.
- Une clé `neighbor_repos:` hors commentaire dans `.ai/config.yml` ou
  `.ai/project/config.yml` arrête `check-links` et `impacts` avec la consigne
  de la déplacer dans `.ai/neighbors.local`. La configuration partagée ne
  garde que les trois réglages de la barrière : `knowledge.links_strict` et
  `knowledge.copies_strict` (défaut false ; env `AI_CONTEXT_KNOWLEDGE_LINKS_STRICT`,
  `AI_CONTEXT_KNOWLEDGE_COPIES_STRICT`), `knowledge.reviews_strict` (défaut true ;
  env `AI_CONTEXT_KNOWLEDGE_REVIEWS_STRICT`). Si la lecture d'un de ces réglages échoue (fichier de configuration présent mais illisible, et variable d'environnement du réglage non définie), `--gate` s'arrête en erreur, code 1.
  Contrat : `workflow/knowledge-publish-search-link`, « Réglages de `check-links --gate` ».
- Un dépôt voisin lit ses propres voisins dans son `.ai/neighbors.local`, en
  lecture seule ; la variable d'environnement ne vaut que pour le dépôt
  courant. Fichier absent : aucun voisin, sans message. Fichier refusé : ses
  voisins sont ignorés, avec le message du lecteur. Aucun script du voisin
  n'est exécuté : ses fiches et sa configuration sont copiées dans un dossier
  temporaire et lues par le constructeur d'index du dépôt courant ; le voisin
  n'est jamais écrit.
- `check-links` : pour `feature://<dépôt>/...` d'un dépôt indiqué et présent,
  mêmes problèmes qu'en local, avec `repo` ; indiqué mais illisible :
  `neighbor_unavailable` ; sans chemin : `external`. En `--strict`, tout lien
  vers un autre dépôt qui n'a pas pu être vérifié bloque : un lien
  `feature://<dépôt>/…` ne passe que si le dépôt est résolu et que la fiche
  citée y existe avec un statut et un type admis. Le message dit d'indiquer le
  chemin du dépôt dans `.ai/neighbors.local` ou `AI_CONTEXT_NEIGHBOR_REPOS`.
  Avec `--gate`, les liens ne bloquent que si `knowledge.links_strict` vaut vrai, les copies restantes (`--copies`) que si `knowledge.copies_strict` vaut vrai, et les règles non relues ou prévues (`--reviews`) bloquent sauf si `knowledge.reviews_strict` vaut faux.
- Hors Git (TFVC), exclure `.ai/neighbors.local` du contrôle de source avec le
  mécanisme du projet. Le fichier n'est pas suivi : un worktree ou un clone
  neuf ne l'a pas.
- `impacts --json feature://...` ajoute `repo`, `repo_available` et, par
  livrable, `repo` (`null` pour le dépôt courant). Une fiche est identifiée
  par (racine réelle du dépôt, scope, id) : les livrables du dépôt courant et
  de chaque voisin présent qui la citent sont listés, quel que soit le nom
  sous lequel chaque dépôt la cite.

Si l'index des fiches est indisponible (constructeur en échec), `impacts` et
`check-links` s'arrêtent en code non nul avec « index des fiches indisponible ».
`search` continue avec un avertissement sur stderr et sans propositions en cours.

## Validation

- `tests/unit/test-knowledge-business-links.sh` : compatibilité (ancienne fiche,
  lien historique, recherche du hub par phrase), autorité, impacts, liens
  cassés, refus de `knowledge publish --type business_rule` (simulation et
  écriture, aucun fichier écrit ; autres types inchangés).
- `tests/unit/test-business-knowledge-pointers.sh` : sections du guide citées
  présentes (runtime et miroir), renvoi vers le guide dans chaque procédure,
  skill, module de revue et gate concernés (et leurs miroirs), aucune recopie
  du guide, `check-links` cité par la gate, exemples du guide alignés sur « une
  référence par règle » (aucune formulation « reste dans l'OKF » ni « aucun
  lien »).
- `tests/unit/test-knowledge-neighbor-repos.sh` : sans chemin, liens
  `external` ; dépôt voisin présent (fiche absente, brouillon appliqué),
  illisible ou sans chemin (informatifs, bloquants en mode strict) ; impacts
  croisés depuis les deux dépôts ; fichier local et variable prioritaire ;
  lignes et paires refusées, doublon compris, avec échec de `check-links`,
  `--gate` et `impacts` ; clé restée dans la configuration versionnée
  refusée ; voisin à liste refusée ou absente ; voisin jamais exécuté ni
  écrit ; fichier local ignoré par Git (dépôt et modèle) ; ligne « règle
  appliquée » de `features-for-path --with-docs` et marqueur au-delà du
  budget ; avertissements de forme de `check-features`, non bloquants.
- `tests/unit/test-features-search-rules.sh` : champ `rules` et lignes texte
  pour une fiche liée (formes bloc et en ligne), classement identique avec et
  sans liens, sortie d'une fiche sans lien inchangée ;
  `test-features-search-quality.sh` (golden) inchangé.
- `tests/unit/test-knowledge-workflow.sh` et
  `tests/unit/test-knowledge-source-contract.sh` : non-régression du hub ; le
  premier vérifie aussi les réglages de `check-links --gate` et l'aide de
  `check-links` (cas listés dans la section Validation de
  `workflow/knowledge-publish-search-link`).
- Évaluation comparative existant / classement seul / séparation sur corpus
  fictif (`tests/fixtures/business-knowledge-corpus.sh`) : voir le worklog.
  Résultat : le classement seul laisse la copie contradictoire en tête et
  présente une règle retirée comme source ; la séparation corrige les deux.
- Non validé : MCP et index des projets consommateurs, corpus réel.

## Droits / accès

Aucun changement : `sensitivity` et `usable_by` restent ceux du contrat core.

## Données

Aucune donnée migrée. Les nouveaux champs sont optionnels ; `freshness.evidence`
et `canonical_ref` sont lus dans l'index du hub (contrat
`core/knowledge-source-contract`). L'index des fiches feature est lu en
mémoire, jamais réécrit.

## UX

La sortie texte de `knowledge search` ajoute une étiquette par résultat
(« règle applicable », « brouillon — non applicable », « copie locale —
source applicable : … », « vérification non prouvée ») et liste les
propositions de changement en cours.

## Déploiement / rollback

Runtime et miroir template dans le même changement. Rollback : retirer les
nouvelles sous-commandes ; les fiches qui portent des liens restent valides car
`external_refs` est un objet libre.

## Risques

- Coût : l'index du hub est reconstruit et revalidé à chaque recherche ; depuis
  le 2026-11-26 il est lu en une passe (core) : 2,4 s sur 1 000 règles, contre
  94,2 s avant sur la même machine.
- Sans `yq`, l'index des fiches lit lui-même les listes en bloc et en ligne
  sous `external_refs` (core, 2026-11-26) ; la lecture dédiée de `knowledge.sh`
  est retirée.
- Une règle que plusieurs dépôts sans dépôt commun codent chacun de leur
  côté n'a pas de rangement prévu : le cadrage s'arrête et l'utilisateur
  tranche. Si le cas se présente, il faudra décider du rangement et de la
  vérification de chaque code (les revues `2026-12-01-depot-du-code-6` à `-8`
  en décrivent les exigences).
- Un projet qui aurait des règles métier dans un hub ne peut plus lancer de
  campagne depuis elles, et la migration d'une règle du hub vers une fiche
  `reference` n'a pas de procédure : le cadrage s'arrête et l'utilisateur
  tranche. Un essai du 2026-12-01 a montré que `check-links` signale un lien
  `knowledge_applies` vers une entrée du hub passée à `deprecated` (code 1 en
  `--strict`), mais pas un lien `knowledge_proposes` ; si le cas se présente,
  la procédure et ce contrôle restent à écrire.
  Aucune règle métier n'a été trouvée dans un hub au 2026-12-01 (trois dépôts
  consommateurs regardés).

## Cross-refs

- HANDOFF workflow → core (`core/knowledge-source-contract`) : porter
  `freshness.evidence` et `canonical_ref` dans `knowledge.schema.json` et
  `index.json`, puis simplifier la lecture faite ici. Traité le 2026-11-26,
  avec l'accélération de la recherche du hub et, dans
  `core/feature-index-cache`, la lecture sans yq des listes sous
  `external_refs`.
- HANDOFF workflow → core (`core/aic-surface-canonical`) : pointer le guide
  depuis `README_AI_CONTEXT.md` et `.ai/index.md`. Traité dans la préparation
  de la v1.21.0 (commit b533859c).

## Historique / décisions

- 2026-11-26 : correction après relecture : échec explicite si l'index des
  fiches est indisponible, règle unique des URI `feature://` (`invalid`),
  lecture dédiée des listes en bloc sans `yq`.
- 2026-11-26 : liens `feature://` vers une fiche de référence existante
  (`impacts`, `check-links`, guide, tests).
- 2026-11-26 : création et V1 (liens, autorité, impacts, contrôle des liens,
  publication sans preuve non vérifiée, guide). Non commitée.
- 2026-11-27 : chantier liens v1.21, lot 3 : renvois `dev-plan`, `aic-dev`,
  `aic-pilot`, `aic-status`, `aic-onboard` ; gabarit de reprise ; règles liées
  dans `features-search.sh` ; glossaire et guide de démarrage ; un même dépôt
  déclaré sous deux noms n'est lu qu'une fois (réserve du lot 2).
- 2026-11-27 : chantier liens v1.21, lot 2 : dépôts voisins (`impacts`,
  `check-links`), `check-links --gate` et `knowledge.links_strict`, ligne de
  règle de `features-for-path --with-docs`, description des clés dans le
  schéma, avertissement de forme dans `check-features` (traces dans les fiches
  propriétaires des fichiers touchés).
- 2026-11-27 : chantier liens v1.21, lot 1 : sections « Agents et routines
  automatiques », « Référence vérifiée », « Cycle d'une proposition »,
  « Plusieurs dépôts » et « Reprise des fiches existantes » dans le guide ;
  renvois d'une ligne dans les procédures, skills, revue et gates (traces
  dans `workflow/intentional-skills`, `workflow/feature-id-naming-guard`,
  `quality/gate-strict-perimeter`, `core/aic-review-application-skill`,
  `workflow/feature-audit`) ; test des renvois.
- 2026-11-26 : HANDOFF core traité (fiches `core/knowledge-source-contract` et `core/feature-index-cache`) : `knowledge.sh` lit `freshness.evidence` et `canonical_ref` dans l'index du hub et ne relit plus lui-même les listes de liens sans yq ; recherche du hub 94,2 s → 2,4 s sur 1 000 règles. Comportement des tests inchangé.
- 2026-11-27 : quatrième ronde ciblée (constat N1 de la troisième relecture Codex, confirmé par une sonde : une accolade entre guillemets tronquait le chemin et masquait les dépôts suivants, `--gate` passait). Correction de la famille : le style flux est lu strictement, guillemets compris, et toute forme non comprise est refusée (code 3, `neighbor_repos_unreadable`) ; contrat ci-dessus mis à jour ; sept formes refusées et le cas de l'accolade citée ajoutés au test, qui échoue avec le lecteur précédent.
- 2026-11-27 : cinquième ronde ciblée (constat N1 de la relecture Codex de la quatrième ronde, confirmé par sonde : en style bloc, `"../b\"copy"` était lu `../b\` et `'../l''appli'` était lu `../l`, code 0 ; le voisin devenait indisponible et `--gate` passait). Décision de l'utilisateur : corriger puis publier. Les chaînes citées des deux styles sont décodées comme YAML et le style bloc refuse lui aussi toute forme non comprise ; contrat ci-dessus mis à jour ; test enrichi (dossiers réels contenant un guillemet et une apostrophe, huit formes du style bloc refusées), qui échoue avec le lecteur précédent.
- 2026-11-27 : sixième ronde, grammaire étroite validée par l'utilisateur après la cinquième relecture Codex (deux constats majeurs reproduits : `- ../b`, `? ../b`, `: ../b` lus comme chemins ; « # » cité dans une table en ligne refusé à tort) et trois rondes de suite sur le même lecteur. `knowledge.neighbor_repos` ne se lit plus qu'en bloc, une entrée par ligne, par liste blanche (contrat ci-dessus) ; le style en flux et le décodage des échappements sont retirés ; toute forme non reconnue est refusée avec la consigne d'écrire une entrée par ligne. Règle d'arrêt fixée d'avance avec l'utilisateur : publier si la relecture ne trouve aucun faux vert ; une réserve qui refuse à tort une configuration valide, ou mineure, part en 1.21.1.
- 2026-11-27 : septième ronde, décision de l'utilisateur après la sixième relecture Codex (clé `neighbor_repos:` répétée ou nue lue comme table vide) : fermer la famille des faux verts au niveau de la décision. Avec une liste de voisins déclarée, `neighbor_unavailable` et `external` font échouer le mode strict ; la clé répétée et la clé sans entrée sont refusées. Une sonde a montré que la clé citée ou suivie d'une espace avant « : » était encore lue comme « aucune liste » : toute mention non reconnue de la clé est refusée. Sans liste, comportement v1.20 inchangé.
- 2026-11-27 : huitième ronde, décision de l'utilisateur après la septième relecture Codex (clé déclarée deux fois sous deux écritures lue comme `{}`, `--gate` passait) : en mode strict, tout lien vers un autre dépôt non vérifié bloque, avec ou sans liste de voisins (remplace la condition « liste non vide » de la septième ronde). Le lecteur n'est pas durci davantage. Hors mode strict, rien ne change.
- 2026-11-27 : décision de l'utilisateur : les chemins des dépôts voisins dépendent du poste et sortent des fichiers versionnés. `knowledge.neighbor_repos` est retiré (jamais publié) au profit de `.ai/neighbors.local` et `AI_CONTEXT_NEIGHBOR_REPOS` ; les lecteurs YAML `_read_yaml_map` et `project_config_map`, sans autre appelant, sont supprimés avec le constat resté ouvert à la huitième relecture. Les entrées ci-dessus sur ce lecteur sont de l'historique.
- 2026-11-27 : neuvième relecture Codex (verdict formel `blocked`, aucun faux vert en mode strict, vérifié par sondes) : publication en v1.21.0 selon la règle d'arrêt de l'utilisateur ; reportés en 1.21.1 : détection de la clé `neighbor_repos` restante, morceaux ignorés par `AI_CONTEXT_NEIGHBOR_REPOS`, deux fiches et une phrase de MIGRATION encore incomplètes.
- 2026-11-28 : plan de test, de vérification et de validation ajouté en annexe (`knowledge-business-rule-links/plan-de-validation.md`) pour combler le « non validé » (projets consommateurs, corpus réel) ; bloc `progress` remis à jour (v1.21.0 publiée).
- 2026-11-28 : après la relecture Codex du plan (`go avec réserves`, preuve `knowledge-rule-copy-campaign/review/2026-11-28-plans-validation.md`) : les trois défauts reportés en 1.21.1 entrent dans le plan (section 0) et conditionnent la clôture ; la vérification du serveur de base documentaire reçoit une requête précise et un critère d'échec.
- 2026-11-28 : niveau 2 du plan de validation joué sur des copies jetables de bobv2 et bob-cadrage : V1 à V5 verts, V6 partiel (`features-for-path.sh --with-docs` perd la ligne « règle appliquée » quand la fiche liée n'est pas première du classement), V7 en échec (`read_feature` du serveur de base documentaire ne rend pas `external_refs`). `knowledge search` s'arrêtait en code 126 sur bobv2 (index des fiches de 1,4 Mo passé en argument de `jq`) : corrigé avec la fiche `workflow/knowledge-rule-copy-campaign`.
- 2026-11-30 (traversée par `workflow/knowledge-rule-planned-then-verified`, lot 2) : `.ai/workflows/business-knowledge.md` gagne la section « Cycle de vie et exactitude d'une référence » (règle validée avant son code, `planned`, vérifiée à la clôture ; `accuracy` ; contrôles `validation_invalid`, `applies_unverified`, `accuracy_mismatch`, option `--changed`).
- 2026-11-29 : décision utilisateur, une référence par règle métier, même appliquée par un seul livrable : le guide gagne la section « Règles métier derrière une intention » (repérer, chercher, créer d'abord, lier ; changement de règle ⇒ `knowledge impacts` donne les livrables à revoir) ; « Quand créer une fiche métier » et l'étape 4 de « Agents et routines automatiques » alignés ; renvois d'une ligne dans le cadrage (`aic-frame`), le pilotage (`aic-pilot`) et le plan de développement (`dev-plan.md`).
- 2026-11-29 : guide et gabarit de pilotage alignés sur la décision utilisateur « le code fait foi pendant la reprise » (portée par `workflow/knowledge-rule-copy-campaign`) : condition 3 (versions contradictoires) tranchée par le code, tableau « Reprise des fiches existantes » à cinq constats, constat de revue sur une copie remplacée sans trace ; gabarit à registres « Copies contredites par le code », « Cas que le code ne permet pas de trancher », « Références corrigées d'après le code », « Questions de consultation ». Test `test-business-knowledge-pointers.sh` aligné.
- 2026-11-29 : hors-périmètre aligné sur la décision « le code fait foi » (une divergence se tranche d'après le code, procédure dans `workflow/knowledge-rule-copy-campaign`), suite à la troisième revue croisée.
- 2026-11-29 : revues croisées du lot 1 : liste d'impacts bornée aux livrables liés connus, une seule autorité pendant le transfert d'une règle déjà écrite, exemples du guide et placement du hub alignés. Décision utilisateur sur la règle nouvelle : sa référence est rédigée au cadrage, avant le livrable, sans exception ; le statut « validée, à implémenter » et son contrôle à la clôture sont un lot suivant, à cadrer.
- 2026-11-30 : septième revue croisée (`review/2026-11-29-e3289a0b.md`, blocked, P1 récurrent) : décision utilisateur de retirer la promesse plutôt que d'outiller ; la fiche ne promet plus d'interdire le développement avant validation d'une règle nouvelle ; statut « validée », interdiction mécanique et contrôle à la clôture renvoyés à une fiche à cadrer ; description alignée sur le placement local par défaut (N1).
- 2026-11-30 : huitième revue (`review/2026-11-30-p1retire.md`, blocked ; provenance contradictoire dans le rapport : `crossed: yes` en en-tête, « non croisé » dans le texte) : procédure de rédaction d'une règle nouvelle absente ; ajout de « Rédiger une règle nouvelle » au guide (référence avant la fiche du livrable), renvois depuis `aic-frame` et `aic-pilot`, scénario de test ; preuves de revue du 2026-11-29 ajoutées au lot.
- 2026-11-30 : neuvième revue croisée (`review/2026-11-30-procedure.md`, blocked) : publication d'une règle nouvelle impossible avant la production, et deux scopes sous un seul accord. Décision utilisateur : brouillon validé (ligne « règle validée par », la fiche reste `draft` et fait foi pour le développement, publication après la mise en production) ; HANDOFF confirmé entre la référence et le livrable ; aucun outillage.
- 2026-11-30 : dixième revue croisée (`review/2026-11-30-brouillon-valide.md`, blocked) : clôture impossible avant la publication, et relais manquants après la production. Décision utilisateur : couper le lot 1 au brouillon validé ; le livrable se clôt en gardant `knowledge_proposes` ; publication après production et ses relais renvoyés au lot suivant. Espaces finaux retirés des dix rapports ajoutés par ce lot.
- 2026-11-30 : onzième revue croisée (`review/2026-11-30-lot1-coupe.md`, blocked) : ligne « Référence absente » du tableau de reprise sans placement local par défaut ; corrigée et testée ; avancement de la fiche daté du jour.
- 2026-11-30 : douzième revue croisée (`review/2026-11-30-placement.md`, blocked) : le schéma des fiches décrivait encore le passage à `knowledge_applies` à toute livraison ; description de `knowledge_proposes` alignée sur le brouillon validé (HANDOFF vers core, trace dans `core/index-contract-v2`), assertion ajoutée au test.
- 2026-11-30 : recalage sur origin/main, qui a livré `workflow/knowledge-rule-planned-then-verified` (statut `planned`, fichier de validation, contrôle à la clôture). Décision utilisateur : « Rédiger une règle nouvelle » garde la création et l'ordre des tâches (confirmation, référence d'abord, validation, HANDOFF, livrable) et renvoie au cycle de main ; le brouillon validé, l'exception de « Cycle d'une proposition » et celle du schéma (revue douze) sont retirés.
- 2026-11-30 : revue du recalage (`review/2026-11-30-recalage-main.md`, blocked) : la phrase générale de « Cycle d'une proposition » rattachait encore une référence nouvelle à la publication ; réservée aux règles déjà écrites dans une fiche, la règle nouvelle renvoyée à « Règle nouvelle, validée avant son code » (lien `knowledge_applies` dès le développement) ; assertion ajoutée au test.
- 2026-11-30 : décision utilisateur, « le code fait foi » vaut seulement pour la reprise de l'existant ; en développement, la référence publiée fait foi. Section « Qui fait foi » du guide ; condition 3, « Quand créer une fiche métier » et hors-périmètre bornés à la reprise.
- 2026-12-01 : essai de cadrage sur un projet consommateur (intention : afficher les enfants rattachés d'un client) : la règle était codée dans un autre dépôt, cas non prévu par « Créer la référence d'un projet ». Décision utilisateur : la référence vit dans le dépôt dont le code porte la règle ; guide (et miroir) complété, étape 2 de « Règles métier derrière une intention » étendue au dépôt du code.
- 2026-12-01 : revue `2026-12-01-depot-du-code` (blocked, trois constats) : ancienne règle de placement encore écrite dans « Quand créer une fiche métier » et le tableau de reprise, et exigée par `test-business-knowledge-pointers.sh` ; critère du dépôt canonique quand plusieurs dépôts codent la règle ; critère du plan de validation qui acceptait le code 1. Corrigés ; test étendu (ancienne formulation refusée, nouvelle exigée).
- 2026-12-01 : revue `2026-12-01-depot-du-code-2` (blocked) : ancienne règle encore écrite dans le résumé, « Agents et routines », l'exemple d'arrondi et « Plusieurs dépôts » (corrigés, test élargi à toute variante de l'ancienne formulation) ; règle nouvelle sans code : décision utilisateur, dépôt qui la codera, sinon arrêt du cadrage (guide, miroir, test).
- 2026-12-01 : revue `2026-12-01-depot-du-code-3` (blocked, deux constats) : description, décision « Liens vers une fiche » et exemple 1 du guide alignés sur le dépôt du code ; rapatriement réservé à une référence hébergée hors du dépôt du code ou à un code réellement transféré (guide, miroir, `workflow/knowledge-reference-extraction`) ; test élargi à la fiche et au rapatriement.
- 2026-12-01 : revue `2026-12-01-depot-du-code-4` (blocked, deux constats) : décision utilisateur, le dépôt du code prime sur le hub (hub réservé aux règles qu'aucun dépôt ne code seul ; résumé, décisions, guide, exemple 1 et miroir alignés) ; rapatriement réécrit en migration unique vers le dépôt du code, les autres projets ne mettant à jour que leur lien (guide et `workflow/knowledge-reference-extraction`) ; test étendu à cette fiche.
- 2026-12-01 : revue `2026-12-01-depot-du-code-5` (blocked, deux constats) : exemple 1 du guide rendu cohérent (règle codée séparément par deux projets, donc hub ; contre-exemple dans le dépôt du code) ; sonde du test à ancre de fin retirée, assertion sur l'exemple 1 ajoutée.
- 2026-12-01 : revue `2026-12-01-depot-du-code-6` (blocked, deux constats) : décision utilisateur, une règle du hub codée par plusieurs dépôts cite et fait vérifier chaque code, et une divergence la rend non applicable jusqu'à décision (guide « Contenu minimal d'une règle », exemple 1, miroir) ; ancienne formulation contrôlée dans le guide par le test.
- 2026-12-01 : revue `2026-12-01-depot-du-code-7` (blocked, deux constats) : ancienne formulation retirée des sections normatives des fiches et refusée par le test hors historique ; décision utilisateur, le contrôle outillé d'une preuve par dépôt (`knowledge copies --check` et publication) relève d'un lot séparé, limite consignée dans « Risques ».
- 2026-12-01 : revue `2026-12-01-depot-du-code-8` (blocked, un constat : l'outil ne vérifie pas chaque dépôt d'une règle du hub) : décision utilisateur, le changement est élagué plutôt qu'outillé. Le hub est réservé aux règles qui viennent d'un texte et non d'un code ; une règle codée séparément par plusieurs dépôts sans dépôt commun n'est pas couverte, le cadrage s'arrête et demande à l'utilisateur ; l'exigence « chaque code cité et vérifié » et la limite correspondante sont retirées ; l'exemple 1 du guide devient une règle contractuelle.
- 2026-12-01 : revue `2026-12-01-depot-du-code-9` (blocked : règle du hub venue d'un texte, mais campagne fondée sur le code) : décision utilisateur, la fiche `reference` devient la seule maison des règles métier et le hub ne reçoit plus de nouvelle règle (migration de l'ancien modèle) ; une règle héritée du hub se migre avant toute campagne ; guide, modèle, exemple 1 (fiche `reference` du dépôt du CRM) et test alignés ; limite de l'outil consignée dans « Risques ».
- 2026-12-01 : revue `2026-12-01-depot-du-code-10` (blocked, deux constats) : `knowledge copies --check` refuse désormais toute règle héritée du hub (code 3, motif `hub_rule_to_migrate`, script, modèle, aide et `test-knowledge-copy-campaign.sh`) ; formulation « seule maison » remplacée par « toute nouvelle règle métier va dans une fiche `reference` », une fiche `contract` qui porte déjà une règle restant citable (décision utilisateur : pas de migration des fiches `contract` dans ce changement).
- 2026-12-01 : revue `2026-12-01-depot-du-code-11` (go avec réserves, un constat majeur) : pour une règle héritée du hub, `copies --check` rend la suite « migrer la référence » (JSON et texte) au lieu de « vérifier la référence », qui ne pouvait jamais la débloquer ; aide, guide et test alignés.
- 2026-12-01 : revue `2026-12-01-depot-du-code-12` (blocked, deux constats de texte) : description et contribution produit de `workflow/knowledge-reference-extraction` alignées sur le dépôt du code, garde du test élargie à ces variantes ; suite « migrer la référence » ajoutée au contrat de campagne et au tableau « Retrouver » du guide, avec assertions.
- 2026-12-01 : revue `2026-12-01-depot-du-code-13` (blocked, un constat) : objectif, invariants et tableau « Retrouver » du guide alignés sur la recherche en deux temps (fiches `reference` ou `contract` d'abord, règles héritées du hub ensuite) et sur des critères d'applicabilité distincts pour les fiches et pour le hub hérité.
- 2026-12-01 : revue `2026-12-01-depot-du-code-14` (blocked, constat N1 : la recherche des fiches de référence n'était pas fiable) : traité par `core/rule-reference-search` (commit 149463b1, option `features-search.sh --rules`), sur lequel ce lot est posé ; le guide (« Agents et routines automatiques » étape 1, « Règles métier derrière une intention » étape 2, tableau « Retrouver »), son modèle, l'objectif de la fiche et `test-business-knowledge-pointers.sh` citent désormais `features-search.sh --rules -- <termes>` ; exemple 1 du guide retrouvé par ses termes de règle, de périmètre et d'exception (dépôt jetable).
- 2026-12-01 : revue `2026-12-01-depot-du-code-15` (blocked, deux constats ; constat N1 de la revue 14 levé) : « Cycle d'une proposition » du guide et de son modèle, une règle héritée du hub est migrée en fiche `reference` au lieu d'être republiée. Sur décision de l'utilisateur, `knowledge publish` refuse désormais `--type business_rule` en simulation comme en écriture, avec renvoi vers une fiche `reference` (script, modèle, aide, guide, `test-knowledge-business-links.sh`) ; les autres types gardent leur comportement.
- 2026-12-01 : revue `2026-12-01-depot-du-code-16` (blocked ; refus de publication levé, un constat de procédure maintenu, un constat mineur) : « Rapatrier une référence hébergée ailleurs » (guide et modèle) remplace aussi le lien `knowledge://<projet>/<id>` d'une règle héritée du hub, une proposition gardant sa relation ; section Validation de la fiche et corpus de campagne alignés sur le refus de publication et le code 3. Règle d'arrêt atteinte (deux passes) : le scénario de test complet demandé pour une proposition vers une règle du hub, sans cas réel connu, est soumis à l'utilisateur.
- 2026-12-01 : troisième passe de revue `2026-12-01-depot-du-code-17`, autorisée par l'utilisateur au-delà de la règle des deux passes, sans scénario de test pour une proposition vers une règle du hub (aucun lien vers le hub dans les projets consommateurs au 2026-12-01) : verdict `blocked`, ce seul scénario restant demandé ; restes de texte corrigés (historique de `workflow/knowledge-publish-search-link`, en-tête de `test-knowledge-business-links.sh`). Suite soumise à l'utilisateur.
- 2026-12-01 : suite de la revue `2026-12-01-depot-du-code-17` (constat P2 : scénario de test complet de la migration d'une règle du hub). Essai sur dépôt jetable : `check-links --strict` échoue (code 1, `applies_deprecated`) sur un lien `knowledge_applies` vers une entrée du hub passée à `deprecated`, mais ne signale pas un lien `knowledge_proposes` ; l'interdiction demandée exigerait du code nouveau. Décision de pilotage déléguée par l'utilisateur : élaguer plutôt que coder, faute de cas réel. La migration d'une règle du hub sort de ce lot : guide et modèle (« Quand créer une fiche métier », « Rapatrier une référence hébergée ailleurs », « Cycle d'une proposition », campagne), messages et aide de `copies --check`, tests, fiche (décisions, « Risques ») et fiche de campagne disent qu'elle n'a pas de procédure et que le cadrage s'arrête et demande à l'utilisateur. Quatrième passe `2026-12-01-depot-du-code-18` lancée ensuite ; son verdict fait foi.
- 2026-12-01 (finalisation v1.27.0) : réserve de la revue `2026-12-01-depot-du-code-18` levée : `next` d'une règle héritée du hub vaut `s'arrêter et demander` dans la sortie JSON de `copies --check`, le guide (procédure et tableau « Retrouver », et son miroir), la fiche de campagne, le corpus et les tests ; le tableau ne demande plus de migrer la règle (revue `2026-12-01-finalisation-3`, constat N1), le test interdit l'ancienne formulation. Notés sans correction faute de cas réel : `check-links` ne signale pas un lien `knowledge_proposes` vers une entrée `deprecated` du hub (aucun projet n'a de lien vers le hub) ; `check-review-evidence.sh` trie les rapports par nom, si bien que le message « le plus récent » peut désigner `depot-du-code.md` avant `-18` (sans effet sur la décision).
- 2026-12-03 (traversée par `workflow/knowledge-reference-extraction`) : le guide (et son miroir) gagne une sous-section « Rédaction » des références, documentaire seulement ; les liens `knowledge_applies` et `knowledge_proposes`, les contrôles et les sorties de cette fiche sont inchangés.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : `check-links --declaration` exige la réponse sur les règles métier à la création et à la clôture d'une fiche de type feature ; la proposition vers une référence à créer dans un dépôt déclaré est acceptée jusqu'à la clôture ; `knowledge_none` (motif) est ajouté ; le champ reste facultatif dans le schéma.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, revue du lot) : le guide précise que le contrôle lit la version de travail, que les liens vers le hub doivent exister et qu'une erreur du contrôle arrête le commit.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : le guide dit que le verdict est un code de retour, que la clôture n'est exigée que par l'appel explicite de `feature-done`, et que le commit juge l'index.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, quatrième passe) : `.ai/workflows/business-knowledge.md` touché pour le contrôle de déclaration des règles métier (lectures isolées, commit jugé sur l'index ou sur la baseline) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, cinquième passe) : `.ai/workflows/business-knowledge.md` touché pour le contrôle de déclaration des règles métier (au commit, configuration, fiches et hub du dépôt courant lus dans l'index) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, sixième passe) : `.ai/workflows/business-knowledge.md` touché pour le contrôle de déclaration des règles métier (ancien champ knowledge, lecture dans l'index selon la racine de la cible) ; sans changement du comportement de cette fiche.
- 2026-12-28 : guide en une page d'entrée et cinq annexes, sans consigne retirée (plan 3.1) ; les renvois « guide, section » restent valables par le tableau « Où lire la suite ».
