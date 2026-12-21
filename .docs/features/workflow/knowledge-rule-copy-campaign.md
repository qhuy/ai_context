---
id: knowledge-rule-copy-campaign
scope: workflow
title: Campagne de reprise des règles métier recopiées dans les fiches
keywords:
  - reprendre les règles recopiées dans les fiches
  - inventaire des copies d'une règle métier
  - fiche qui recopie une règle sans lien
  - migrer les fiches vers les liens de règles
  - campagne de reprise par famille de règles
status: active
type: feature
description: "Inventorie les copies d'une règle métier par des signatures déclarées sur sa référence vérifiée contre le code, et les reprend par campagne : copie fidèle et copie que le code contredit remplacées par un renvoi et un lien (ancien texte et lignes de code consignés pour la seconde), cas que le code ne tranche pas laissé intact et ouvert ; signale les copies restantes sans lien."
depends_on:
  - workflow/knowledge-business-rule-links
  - workflow/knowledge-publish-search-link
  - core/knowledge-source-contract
  - core/aic-shell-knowledge-reference-review
touches:
  - .docs/features/workflow/knowledge-rule-copy-campaign.md
  - .docs/features/workflow/knowledge-rule-copy-campaign.worklog.md
  - tests/unit/test-knowledge-rule-copies.sh
  - tests/unit/test-knowledge-copy-campaign.sh
  - tests/unit/test-knowledge-copy-control.sh
  - tests/fixtures/knowledge-copies-corpus.sh
  - tests/unit/test-knowledge-large-index.sh
  - .docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md
touches_shared:
  - .ai/scripts/knowledge.sh
  - template/.ai/scripts/knowledge.sh.jinja
  - .ai/workflows/business-knowledge.md
  - template/.ai/workflows/business-knowledge.md.jinja
  - .ai/schema/feature.schema.json
  - template/.ai/schema/feature.schema.json
  - .ai/schema/knowledge.schema.json
  - template/.ai/schema/knowledge.schema.json
  - .docs/pilots/0000-template-reprise.md
  - template/{{docs_root}}/pilots/0000-template-reprise.md.jinja
  - tests/fixtures/business-knowledge-corpus.sh
product:
  initiative: product/knowledge-federation
  contribution: "Rend la reprise des règles recopiées praticable sur tout un projet, au lieu d'attendre qu'un agent repasse sur chaque fiche."
  evidence: "Lot 1 mesuré le 2026-11-27 : corpus fictif conforme aux réponses figées ; famille « bénéficiaire » de bobv2 en lecture seule, les deux fiches qui portaient la règle retrouvées, 4 faux positifs expliqués, 3 s pour 437 fiches (worklog)."
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: false
    observability: false
progress:
  phase: review
  step: "lots 1 à 3 fusionnés dans main (PR 35 et 37), pas encore publiés ; niveaux 1 et 2 du plan de validation verts le 2026-11-28 ; chantier « le code fait foi » (décisions du 2026-11-29 et du 2026-11-30 : copie contredite par le code remplacée avec trace, référence vérifiée et applicable exigée par copies --check, code 3 sinon) indexé, revues croisées traitées, en attente du commit ; valeurs-repères écrites comme le code et la référence, issue « même sens, autre écriture : liée sans retouche » (décision du 2026-12-02), en demande de fusion"
  blockers: []
  resume_hint: "Commiter le chantier « le code fait foi » après accord (preuve de revue du delta indexé), puis niveau 3 du plan (campagne réelle sur une famille, jugée par un humain), publication (aic-release) et clôture (feature-done)."
  updated: "2026-12-02"
---

# Campagne de reprise des règles métier recopiées dans les fiches

## Résumé

La v1.21.0 apprend aux agents à citer une règle métier au lieu de la
recopier, mais ne reprend une fiche existante que lorsqu'un agent repasse
dessus. Cette feature rend la reprise praticable sur tout un projet : on
retrouve les copies d'une règle, les copies fidèles deviennent un renvoi et
un lien sans intervention humaine fiche par fiche, et une copie restante
reste visible tant qu'elle n'est pas traitée. Depuis le 2026-11-29, le code
fait foi pendant la reprise : une copie qui contredit le code est elle aussi
remplacée par le lien, son ancien texte est consigné automatiquement, et
l'écart devient la question lisible dans la section « Copies remplacées » de
la référence, sans bloquer la reprise ni compter comme incohérence. Seul un
cas que le code ne permet pas de trancher laisse la copie intacte et ouvre
une incohérence.

## Objectif

Une copie sans lien est invisible pour les contrôles actuels, qui ne voient
que les liens déclarés (`.ai/workflows/quality-gate.md:38`). Mesure bobv2 du
2026-11-26 : 4 copies de la règle « bénéficiaire », dont 3 divergentes,
trouvées à la main. Objectif : les trouver, les reprendre ou les remonter de
façon outillée, tracée et bornée, selon trois issues : copie fidèle reprise,
copie que le code contredit reprise avec trace, cas que le code ne tranche
pas laissé intact et ouvert.

## Périmètre

### Inclus

- Signatures déclarées sur une référence (fiche `reference`/`contract` ou
  règle du hub) : termes et valeurs qui trahissent une copie.
- Inventaire en lecture seule des copies probables d'une référence, y compris
  d'un dépôt voisin dont le poste indique le chemin (`.ai/neighbors.local`).
- Campagne par famille conduite par un agent : copie fidèle ou copie qui
  contredit le code reprise (renvoi + `knowledge_applies`), ancien texte et
  lignes de code consignés pour la seconde, faux positif noté ; trace avant
  et après au fichier de pilotage.
- Contrôle des copies restantes dans la gate (informatif) et exception
  explicite « pas une copie ».
- MIGRATION : brancher une routine existante sur la campagne.

### Hors périmètre

- Trancher un cas que le code ne permet pas de trancher (code illisible,
  chemins contradictoires, production différente de la révision lue) :
  toujours une décision métier, consignée sans bloquer la campagne.
- Lancer une campagne depuis `copier update`.
- Écrire dans un dépôt voisin.
- Similarité sémantique ou textuelle automatique.
- Adapter les prompts des routines des projets consommateurs.

### Granularité / nommage

L'id nomme le livrable : la campagne de reprise des copies. Les liens eux-mêmes
restent dans `workflow/knowledge-business-rule-links`.

## Invariants

- La vérité vient du code (décision utilisateur du 2026-11-29) : une copie
  n'est remplacée par le lien que si la référence est vérifiée contre le code
  pour son contenu actuel ; `copies --check` le contrôle lui-même et rend le
  code 3, sans consigne de remplacement, sinon.
- Une copie dont un seuil, une durée, une date ou une signature diffère de la
  référence n'est jamais effacée sans trace : son texte exact, les lignes de
  code qui la contredisent (`fichier:ligne`) et la question de consultation
  sont consignés avant le remplacement.
- Aucune question n'arrête la reprise automatique : un écart est consigné et
  signalé à qui consulte la référence : une copie remplacée dans sa section « Copies remplacées » (le renvoi de la fiche cite l'ID), un cas non tranchable dans « Incohérences ouvertes », dont la recherche donne le nombre et les identifiants.
- Aucune écriture hors du dépôt courant.
- Sans signature déclarée, les sorties v1.21 sont identiques.
- Toute reprise automatique laisse au fichier de pilotage la fiche, le texte
  avant, le renvoi après et la référence.

## Décisions

- Détection par signatures déclarées sur la référence, pas par ressemblance
  libre : précise, explicable, maîtrisée par le propriétaire de la règle.
  Écarté : similarité textuelle (bruit, non explicable, coûteuse).
- Jugement « fidèle » à double barrière : jugement de l'agent et contrôle
  mécanique des éléments déclarés ; au moindre écart, la copie est divergente.
- Inventaire sans `docs-search.sh`, constat du lot 1 : il est borné par
  conception (état `partial` au-delà de 10 documents ou 20 extraits) alors
  qu'un inventaire doit être exhaustif. Réutilisés : index des fiches, lecture
  des liens et des dépôts voisins de `knowledge.sh`.
- Signatures en deux listes plates (décision utilisateur du 2026-11-27).
  Écartés : liste unique (copies fidèles partielles classées divergentes),
  objet imbriqué (extension du lecteur YAML écrit à la main).
- Procédure dans le guide `.ai/workflows/business-knowledge.md` (source
  unique), pas dans une nouvelle procédure.
- Contrôle des copies restantes informatif, jamais bloquant par défaut.
- Pendant la reprise, le code fait foi, pas la référence ni le métier
  (décision utilisateur du 2026-11-29) : copie conforme au code, lien ; copie
  qui contredit le code, lien et ancien texte consigné ; référence qui
  contredit le code, corrigée d'après le code puis nouveau rapport scellé
  avant toute autre reprise sur elle ; seul cas ouvert, le code qui ne permet
  pas de trancher. Écarté : remonter chaque copie divergente en question
  métier avant reprise (bloquait la reprise sur la décision d'un humain).
- Une valeur-repère `copy_values` est la valeur du code, écrite comme la
  référence la note, jamais comme les copies (décision utilisateur du
  2026-12-02). Le contrôle compare des écritures, pas le sens : une copie
  classée divergente (code 2) n'est pas jugée fausse, son sens se compare à
  celui de la référence. Même sens, valeur écrite autrement ou tue : la copie
  est liée sans retouche. Écarté : retirer une valeur que les copies écrivent
  de plusieurs façons ; sans valeur déclarée, `--check` rend le code 1 et
  aucune copie contredite par le code n'est remplaçable (constat du
  2026-12-02 sur deux campagnes d'un projet consommateur, worklog).
- Une copie que le code contredit est une copie périmée, pas un désaccord
  sur la règle : elle ne fait pas passer la règle `conflict` (décision
  utilisateur du 2026-11-30, « le code tranche », contre la reprise décrite
  par `workflow/knowledge-rule-planned-then-verified`). Seul un code qui ne
  permet pas de trancher ouvre une incohérence ; `aligned` reste une
  décision du propriétaire.
- Hors reprise, pendant le développement, la référence publiée fait foi, ou
  la référence validée (`planned`) d'une règle nouvelle (décision utilisateur du
  2026-11-30) : un code qui s'en écarte est un défaut
  du livrable, et changer la règle passe par une proposition ; guide, « Qui
  fait foi ».
- Les écarts sont consignés automatiquement et deviennent la question posée
  à la consultation (décision utilisateur du 2026-11-29) : ligne `R<n>` dans
  `## Copies remplacées` de la référence, qui n'est pas une incohérence
  (décision du 2026-11-30), et renvoi de la fiche reprise qui cite cet ID.

## Comportement attendu

1. Le propriétaire d'une règle déclare ses signatures sur la référence.
2. `aic.sh knowledge copies <référence>` liste les fiches candidates (hors
   fiches liées, closes et la référence), avec passage, signatures trouvées et
   manquantes.
3. Un agent conduit la campagne d'une famille : chaque passage candidat est
   classé fidèle, divergent ou faux positif ; chaque copie est contrôlée par
   `knowledge copies <référence> --check`. Code 0 : renvoi fixe sur la plage
   contrôlée et lien `knowledge_applies`, rien d'autre. Code 2 : l'agent
   compare d'abord le sens de la copie à celui de la référence ; même sens,
   valeur écrite autrement ou tue, il pose le lien sans retoucher le texte.
   Sinon il compare la copie au code ; si le code la contredit, il consigne
   l'ancien texte (champ `before` du contrôle) et les lignes de code, puis écrit le
   renvoi qui cite l'écart et le lien ; si le code ne permet pas de trancher,
   la fiche reste intacte et l'écart est consigné en incohérence ouverte.
   Si c'est la référence qui contredit le code, elle est corrigée et
   revérifiée avant toute autre reprise sur elle.
4. La gate signale les fiches qui portent une signature sans lien vers la
   référence ; une fiche peut déclarer qu'elle n'est pas une copie.

## Contrats

- Signatures sur une référence (schémas feature et knowledge) : deux listes
  de premier niveau, `copy_terms` (repérage) et `copy_values` (fidélité), une
  valeur par ligne `  - texte`, liste blanche de caractères (lettres sans
  accent, lettres latines accentuées U+00C0 à U+00FF hors `×` et `÷`, `Œ`,
  `œ`, `Ÿ`, chiffres, espace et `' . , % / ( ) + _ -` ; même liste dans le
  lecteur et les deux schémas), 3 à 80 caractères ; forme en ligne, clé en
  double et liste vide refusées. Lues par un lecteur dédié, jamais par
  l'index des fiches ni par le lecteur du hub.
- Exception « pas une copie » (décision utilisateur du 2026-11-27) :
  `external_refs.knowledge_not_copy`, liste de références de même forme que
  `knowledge_applies`, posée sur la fiche repérée à tort ; la fiche sort de
  l'inventaire de cette référence (motif `not_copy`) et du contrôle des
  copies restantes, `--check` la refuse ; jamais citée comme règle appliquée.
  Vaut pour toute la fiche.
- Commande `knowledge copies <référence> [--json]` : lecture seule ; code 1 si
  la référence est inconnue, n'est pas une `reference`/`contract` (fiche) ou
  une `business_rule` (hub), est une copie locale du hub (`canonical_ref` :
  la commande se lance sur la source), est retirée, ne déclare aucun terme ou
  des signatures refusées, si son dépôt voisin n'est pas indiqué ou illisible,
  ou si l'index est indisponible. Recherche dans le corps seul, passage par
  passage (lignes consécutives non vides ; une ligne de tableau, d'élément de
  liste ou de titre ouvre un passage ; blancs normalisés), chaque passage
  rendu avec `line` et `end_line` ; exclusions listées à part avec leur motif
  (`reference`, `linked`, `closed` = `deprecated`/`archived`, jamais `done`).
- Contrôle de fidélité
  `knowledge copies <référence> --check <fiche>:<début>-<fin> [--json]` : lecture seule ; la plage, faite de passages
  entiers du corps d'une fiche inventoriable du dépôt courant, est celle que
  l'agent remplacera ; valeurs cherchées passage par passage puis réunies sur
  la plage, chaque valeur délimitée (ni précédée ni suivie d'une lettre,
  accents compris, d'un chiffre ou d'un `_` collé à elle, même après une
  ponctuation finale ; nombre non prolongé par `.` ou `,` suivi d'un
  chiffre : « 48 h » n'est pas dans « 148 h » ni « 0,48 h », « version 2. »
  pas dans « version 2.1 » ; hors ASCII, tout caractère est une lettre sauf
  une liste fermée de bornes : espaces insécables, « », ‘ ’ “ ”, – —, …).
  Sortie : verdict `fidèle` ou `divergente`, valeurs trouvées et
  manquantes, termes trouvés, passages contrôlés, texte exact de la plage
  (`before`, lignes brutes, à recopier au registre) et suite à donner
  (`next` : `confirmer puis remplacer`, le contrôle ne voyant que les valeurs déclarées et le jugement de l'agent restant requis, `comparer au code` pour une divergente, `vérifier la référence`, ou `s'arrêter et demander` pour une règle héritée du hub, que rien ne débloque et dont la migration n'a pas de procédure). Code 0 fidèle, 2 divergente,
  3 référence non vérifiée contre le code (quel que soit le verdict, aucune
  reprise), 1 erreur (erreurs de la commande, argument mal formé, fin avant
  début, plage qui coupe un passage ou hors du corps, fiche inconnue ou
  exclue, référence sans `copy_values`, vérification de la référence
  impossible).
- Vérification de la référence par `--check` (revue
  `2026-11-30-extraction`), champ `reference_verification` (`type`,
  `verified`, `problems`) : fiche du dépôt courant (`local`) ou d'un dépôt
  voisin indiqué dans `.ai/neighbors.local` (`neighbor`), vérifiée quand elle
  est relue par le métier (rapport scellé par l'empreinte et cité par la
  signature) ou, publiée non relue, quand elle a une relecture croisée valide
  (rapport scellé, relecteur d'un autre fournisseur que l'extracteur, bandeau
  « non relue » et section des incohérences : décision utilisateur du
  2026-11-30, parcours sans humain de `workflow/knowledge-reference-extraction`),
  et sans aucun problème des règles de `check-links --reviews`, appliquées
  dans le dépôt de la référence sans `--changed` (motif `review_missing` si
  aucune des deux relectures n'est valide), et applicable : statut `active`
  ou `done` (motif `reference_not_applicable` pour un brouillon ou une règle
  prévue) ; règle héritée du hub (`hub`), toujours refusée depuis le
  2026-12-01 (motif `hub_rule_to_migrate` : sa migration en fiche
  `reference` n'a pas de procédure, la campagne s'arrête et demande à
  l'utilisateur), ses autres défauts restant signalés (`reference_not_applicable`,
  `freshness_unverified`, `evidence_missing`). Le code 3 a été
  préféré à une simple valeur de `next` : un appelant qui teste le code 0 ou
  2 ne reprend jamais une copie d'une référence non vérifiée.
- Écritures permises dans une fiche pendant une campagne (décisions
  utilisateur du 2026-11-27 et du 2026-11-29), seulement sur une plage
  contrôlée (code 0 ou 2) d'une référence vérifiée contre le code : la plage
  remplacée par « Applique la règle `<titre de la référence>`, voir le lien. »
  (code 0) ou par « Applique la règle `<titre de la référence>`, voir le
  lien. L'ancien texte de cette fiche contredisait le code : écart `<ID>` de
  la référence. » (code 2, copie contredite par le code), et la référence
  ajoutée à `external_refs.knowledge_applies` ; rien d'autre, même sur une
  fiche `done`. Cas que le code ne permet pas de trancher, et faux positif :
  fiche intacte. Trace au fichier de pilotage ; pour une copie contredite, une
  ligne `R<n>` dans `## Copies remplacées` de la référence ; pour un cas non
  tranchable, une ligne `copie` dans `## Incohérences ouvertes`.
- Conditions des schémas : `copy_values` exige `copy_terms`
  (`dependentRequired`) ; avec `copy_terms`, `type` vaut `reference` ou
  `contract` (fiche), `business_rule` sans `canonical_ref` (hub).
- Option `check-links --copies` : ajoute un problème `unlinked_copy` (fiche,
  référence, passages) par candidate de l'inventaire de chaque référence
  signée (`copy_terms`) du dépôt courant, des dépôts voisins indiqués sur le
  poste et du hub ; une référence lisible dont l'inventaire échoue donne
  `copies_unavailable` avec le motif. Un voisin illisible est ignoré (décision
  utilisateur du 2026-11-27) : aucune ligne de copie, aucun code changé, ses
  copies ne sont pas contrôlées ; le contrôle des liens le signale dès qu'une
  fiche le cite. Un seul nom par checkout voisin (le premier du fichier), un
  nom vers le dépôt courant ignoré. Les index (fiches, voisins, hub) sont
  construits une fois pour toutes les références ; résultats identiques à
  `knowledge copies` référence par référence. Sans l'option, sortie
  inchangée. Codes : `--gate --copies` ne rend 1 pour les copies que si
  `knowledge.copies_strict` vaut `true` (`AI_CONTEXT_KNOWLEDGE_COPIES_STRICT`),
  `links_strict` ne réglant que les liens ; `--strict --copies` compte tout.
  Si la lecture d'un de ces réglages échoue (fichier de configuration présent mais illisible, et variable d'environnement du réglage non définie), `--gate` s'arrête en erreur, code 1.
  Contrat : `workflow/knowledge-publish-search-link`, « Réglages de `check-links --gate` ».
  Ligne de gate : `aic.sh knowledge check-links --gate --copies`.
- L'inventaire force `AIC_COPY_ALL=0` : une variable d'environnement ne
  change jamais sa sortie.

## Validation

- Réponses attendues figées avant chaque essai.
- Corpus fictif : 100 % des copies connues trouvées ; aucune fiche liée ni
  close proposée ; chaque faux positif explicable par une signature.
- Barrière de vérification couverte par
  `tests/unit/test-knowledge-copy-campaign.sh` : code 3 et aucune consigne de
  remplacement, en JSON comme en texte, pour une référence locale non
  vérifiée, une référence non relue à la relecture croisée bloquée ou sans
  bandeau, une référence voisine au rapport périmé et toute règle du hub,
  même publiée et vérifiée (`hub_rule_to_migrate`) ; codes 0 et 2
  une fois la référence vérifiée ; une panne, une sortie illisible ou vide de
  `check-links --reviews` n'est jamais prise pour une vérification réussie ;
  codes 0 et 2 pour une référence publiée non relue avec une relecture
  croisée valide ; code 3 pour une référence vérifiée mais au statut
  `draft` ou `planned`, et pour une règle du hub en brouillon.
- Trois issues couvertes par `tests/unit/test-knowledge-copy-campaign.sh` :
  copie fidèle reprise seulement sur une référence vérifiée ; copie que le
  code contredit reprise seulement après la trace écrite dans le corpus
  (registre du fichier de pilotage et ligne de « Copies remplacées »), avec
  une valeur lue à la ligne de code citée et une source présente dans le
  rapport scellé ; cas non tranchable laissé intact.
- Après campagne, le contrôle ne signale plus que les cas que le code ne
  permet pas de trancher et les faux positifs non déclarés.
- Non-régression : sorties v1.21 identiques sans signature.
- Mesure en lecture seule sur la famille « bénéficiaire » de bobv2.
- Gros projet : `tests/unit/test-knowledge-large-index.sh` (index des fiches et liste des copies au-delà du plafond d'arguments d'une commande, préfiltre de l'inventaire).

## Risques

- Risques connus : jugement « fidèle » d'un agent trop permissif (atténué par
  la double barrière et la relecture humaine du delta de campagne) ; rappel
  insuffisant des signatures (mesuré sur bobv2).
- Décisions ouvertes : aucune.
- Rappel bobv2 porté par un seul terme technique et précision de 2 fiches sur
  6 : le choix des signatures décide de la qualité de l'inventaire.
- Coût de `check-links --copies`, mesuré le 2026-11-27 sur 300 fiches
  fictives : 1,1 s pour 1 référence signée, 2,9 s pour 10, 9,1 s pour 40 (43 s
  pour 40 avant le partage des index). Le coût reste proportionnel au nombre de
  références, chaque référence relisant les fiches.
- Points à revalider : coût sur un projet réel de plusieurs centaines de
  fiches et plusieurs dizaines de références signées.

## Cross-refs

- `workflow/knowledge-business-rule-links` : liens, guide, `check-links`,
  fichier de pilotage ; la campagne les utilise sans les changer.
- `workflow/knowledge-publish-search-link` : commandes du hub (`knowledge`).
- `core/knowledge-source-contract` : contrat des règles du hub (signatures).

## Historique / décisions

- 2026-11-27 : créée après cadrage (`.docs/frames/2026-11-27-campagne-reprise-regles.md`), cible v1.22, trois lots : inventaire, campagne, contrôle des copies restantes.
- 2026-11-27 : lot 1 (inventaire) implémenté hors commit : signatures `copy_terms`/`copy_values` (schémas feature et knowledge), commande `knowledge copies`, corpus figé (`tests/fixtures/knowledge-copies-corpus.sh`), mesure bobv2 en lecture seule conforme aux six réponses figées (worklog).
- 2026-11-27 : corrections après le passage 1 de relecture adverse (bloquant) : référence du hub limitée aux `business_rule` qui ne sont pas des copies locales, liste blanche explicite des lettres accentuées (lecteur et schémas), aide `--json`, recherche par passage, manifeste de surface à 8 motifs (ajout MINOR).
- 2026-11-27 : lot 2 (campagne) implémenté hors commit : réserves 1 et 2 du passage 2 (conditions des schémas, plage de lignes en sortie texte), contrôle `knowledge copies --check` (codes 0, 2, 1), section « Campagne de reprise d'une famille » du guide, gabarit de pilotage enrichi (classement des candidates, trace avant/après), renvois d'une ligne dans `aic-pilot` et `aic-status`, essai complet sur le corpus (`tests/unit/test-knowledge-copy-campaign.sh`).
- 2026-11-27 : lot 2, corrections des passages 1 à 3 de relecture adverse (bloquants) : valeurs `copy_values` cherchées délimitées des deux côtés, nombre non prolongé par `.` ou `,` suivi d'un chiffre ; sur décision de l'utilisateur, tout caractère non ASCII compte comme lettre sauf une liste fermée de bornes (espaces insécables, « », ‘ ’ “ ”, – —, …), pour que le doute penche vers « divergente » ; quatrième passage accordé à titre exceptionnel.
- 2026-11-27 : lot 3 (contrôle des copies restantes) implémenté hors commit : exception `external_refs.knowledge_not_copy` (décision utilisateur), `check-links --copies` et ligne de gate `--gate --copies` (bloquante seulement avec `knowledge.copies_strict: true`), `AIC_COPY_ALL` neutralisé dans l'inventaire, aide `aic.sh`, index, README, MIGRATION et CHANGELOG.
- 2026-11-27 : lot 3, après le passage 1 de relecture adverse (bloquant) : sur décision de l'utilisateur, un dépôt voisin illisible est ignoré par `check-links --copies` ; un seul nom par checkout voisin ; index partagés entre références ; portée précisée au CHANGELOG.
- 2026-11-27 : lot 3, passage 2 de relecture adverse `go avec réserves` sans défaut ; avant livraison, traces ajoutées chez les propriétaires des fichiers partagés (HANDOFF workflow → core et quality, accord utilisateur) et exemples à chevrons des Contrats remis sur une ligne ; passage 3 accordé pour relire ce contenu.
- 2026-11-28 : clôturée (feature-done) après la fusion des trois lots dans main (PR qhuy/ai_context#35 et #37). Suites hors fiche : mesure en lecture seule du contrôle des copies restantes sur un projet réel, publication dans la prochaine version.
- 2026-11-28 : rouverte (`status: active`, phase `review`) à la demande de l'utilisateur, selon `.ai/workflows/feature-update.md` § Réouverture : la clôture ci-dessus (PR qhuy/ai_context#39) et le passage à `active` de la branche `docs/plans-validation-chantiers` ont été faits en parallèle ; les essais du niveau 2 sur un vrai projet ont ensuite trouvé deux défauts (plantage et lenteur sur un gros projet), et le plan de validation n'est pas fini (campagne réelle, publication).
- 2026-11-28 : fiche passée de `draft` à `active` (lots 1 à 3 fusionnés dans main, PR 35 et 37, non publiés dans une version) ; plan de test, de vérification et de validation ajouté en annexe (`knowledge-rule-copy-campaign/plan-de-validation.md`).
- 2026-11-28 : niveau 2 du plan de validation joué sur des copies jetables de bobv2 et bob-cadrage, V1 à V6 verts. Deux défauts corrigés dans `knowledge.sh` : les gros volumes (index des fiches de 1,4 Mo, liste des copies) passent par un flux au lieu d'un argument de `jq`, ce qui supprime un arrêt en code 126 de `check-links --copies`, `knowledge search` et `knowledge impacts` ; un préfiltre ne lit passage par passage que les fiches qui portent un morceau de terme (40 références : 35 s → 17,8 s, sorties identiques). Test `test-knowledge-large-index.sh`.
- 2026-11-29 : décision utilisateur, le code fait foi pendant la reprise : une copie qui contredit le code est remplacée par le lien, son ancien texte et les lignes de code consignés automatiquement (ligne `copie remplacée` dans les incohérences ouvertes de la référence, renvoi qui la cite) ; l'écart devient la question montrée à la consultation, sans bloquer la reprise ; une référence qui contredit le code est corrigée puis revérifiée ; seul cas ouvert, le code qui ne permet pas de trancher. `--check` rend le texte exact de la plage (`before`) et la suite à donner (`next`).
- 2026-11-29 : seconde revue croisée Codex, deux constats corrigés : `next` d'une copie fidèle devient `confirmer puis remplacer` (le contrôle ne voit que les valeurs déclarées, le jugement de l'agent reste requis) ; la question d'un écart est lisible dans la section « Incohérences ouvertes » de la référence, la recherche ne rendant qu'un signal avec renvoi.
- 2026-11-29 : troisième revue croisée Codex, deux constats corrigés : l'essai de campagne exige désormais une référence vérifiée contre le code (rapport scellé, `check-links --reviews` sans problème), une ligne de code citée qui porte la valeur de la référence, et laisse la fiche intacte sinon ; l'ancienne règle « une divergence n'est jamais tranchée par un agent » de `workflow/knowledge-business-rule-links` est bornée (le code tranche).
- 2026-11-30 : décision utilisateur, le code fait foi seulement pendant la reprise ; en développement, la référence publiée fait foi. Section « Qui fait foi » du guide (et miroir) et test associé ; chantier recalé sur le lot 1 de `workflow/knowledge-business-rule-links` (procédure « Rédiger une règle nouvelle », liste des livrables liés connus, placement local par défaut).
- 2026-11-30 : décision utilisateur « le code tranche » : la phrase « Reprise d'une règle existante » du guide (livrée par `workflow/knowledge-rule-planned-then-verified`) est amendée : une copie que le code contredit est remplacée sans ouvrir `conflict` ; une référence que le code contredit est corrigée d'après lui et repasse `to_validate` ; seul un code qui ne permet pas de trancher ouvre `conflict`. Chantier posé sur le commit du lot 1 (16346272).
- 2026-11-30 : revue `2026-11-30-code-tranche` (blocked, cinq constats) : section « Copies remplacées » de la référence, hors incohérences ouvertes et hors empreinte (`_knowledge-review.sh` et miroir) ; description, objectif, invariants et validation alignés sur les trois issues ; test de campagne renforcé (référence vérifiée avant toute reprise, valeur lue à la ligne citée, source présente dans le rapport, trace écrite dans le corpus avant le remplacement).
- 2026-11-30 : revue `2026-11-30-copies-remplacees` (blocked, quatre constats) : contrat d'empreinte de `core/aic-shell-knowledge-reference-review` mis à jour ; source cherchée dans le seul rapport cité par la signature ; texte d'avant rangé dans un bloc délimité repéré par l'ID (gabarit, guide, miroirs, test) ; scénario « code non tranchable » testé (fiche intacte, incohérence et registre renseignés).
- 2026-11-30 : revue `2026-11-30-extraction` (blocked, cinq constats) : `copies --check` vérifie la référence avant toute consigne de remplacement (code 3, `next` `vérifier la référence`, champ `reference_verification`) pour les trois types acceptés (locale, dépôt voisin, hub) ; liste des trois sections exclues de l'empreinte énoncée une seule fois dans le guide ; test de campagne durci (panne de `check-links` ou de `jq`, sortie non numérique) ; tableau « Retrouver » aligné sur les codes 0, 2 et 3.
- 2026-11-30 : revue `2026-11-30-verification-reference` (blocked, un constat) : la vérification exigeait une signature métier, contre le parcours sans humain de `workflow/knowledge-reference-extraction`. Décision utilisateur du 2026-11-30 : une relecture croisée valide (autre fournisseur que l'extracteur, rapport scellé par l'empreinte, bandeau « non relue » et section des incohérences) vaut vérification pour la campagne, au même titre que la signature métier.
- 2026-11-30 : revue `2026-11-30-relecture-croisee` (go avec réserves, deux constats) : aide générale de `knowledge.sh` alignée (code 3, trois sections exclues de l'empreinte) ; dépendance `core/aic-shell-knowledge-reference-review` déclarée.
- 2026-11-30 : revue `2026-11-30-reserves-aide` (blocked, deux constats) : `copies --check` exige aussi une référence applicable (fiche `active` ou `done`, règle du hub `published`), sinon code 3 et motif `reference_not_applicable` ; commentaire de contrat du corpus (`tests/fixtures/knowledge-copies-corpus.sh`) aligné sur le code 3 et les trois issues de la campagne.
- 2026-12-01 : revue `2026-11-30-reference-applicable` (go avec réserves, un constat mineur) : gabarit de pilotage (et miroir) complété du code 3 et de sa consigne d'arrêt.
- 2026-12-01 : revue `2026-12-01-gabarit-code-3` (go avec réserves, un constat mineur) : bloc de suivi (`progress.step`, `resume_hint`, `updated`) mis à jour sur le chantier « le code fait foi ».
- 2026-12-01 : critères du niveau 3 du plan de validation alignés sur « le code fait foi » (code 2 remplaçable si le code contredit la copie, code 3 bloquant, référence corrigée d'après le code) ; critère « référence vérifiée contre le code avant la campagne » ajouté ; une règle héritée du hub se migre en fiche `reference` avant la campagne (`workflow/knowledge-business-rule-links`).
- 2026-12-01 (traversée par `workflow/knowledge-business-rule-links`, revue `2026-12-01-depot-du-code-10`) : `knowledge copies --check` refuse toute règle héritée du hub (code 3, motif `hub_rule_to_migrate`) ; le hub ne reçoit plus de nouvelle règle métier et une règle qui s'y trouve se migre en fiche `reference` avant la campagne. Contrat, aide et `test-knowledge-copy-campaign.sh` alignés.
- 2026-12-01 (traversée par `workflow/knowledge-business-rule-links`, revues `2026-12-01-depot-du-code-11` et `-12`) : pour une règle héritée du hub, `copies --check` rend la suite « migrer la référence » ; contrat de `next` et tableau « Retrouver » du guide alignés.
- 2026-12-01 (traversée par `workflow/knowledge-business-rule-links`, revue `2026-12-01-depot-du-code-16`) : commentaire et tableau du corpus `tests/fixtures/knowledge-copies-corpus.sh` alignés sur le code 3 des règles du hub (verdict conservé, motif `hub_rule_to_migrate`).
- 2026-12-01 (traversée par `workflow/knowledge-business-rule-links`, revue `2026-12-01-depot-du-code-17`) : pour une règle héritée du hub, `copies --check` (suite en texte, détail du motif `hub_rule_to_migrate`, aide) dit que sa migration n'a pas de procédure et demande de s'arrêter et d'interroger l'utilisateur ; code 3, motif et `next` inchangés ; plan de validation aligné.
- 2026-12-01 (traversée par `workflow/knowledge-business-rule-links`) : suite `next` d'une règle héritée du hub renommée `s'arrêter et demander` dans le contrat de `--check`.
- 2026-12-02 : décision utilisateur, les valeurs-repères `copy_values` sont celles du code, écrites comme la référence les note, jamais comme les copies ; le code 2 du contrôle demande de comparer le sens et ne dit pas que la copie est fausse ; nouvelle issue de l'étape 6 du guide, « même sens, autre écriture » : la copie est liée sans retouche. Guide, suite en texte de `copies --check`, gabarit de pilotage et leurs miroirs alignés ; assertion ajoutée dans `test-knowledge-copy-campaign.sh`. Logique et codes de `--check` inchangés.
