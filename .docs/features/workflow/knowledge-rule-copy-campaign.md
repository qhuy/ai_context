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
description: "Inventorie les copies d'une règle métier par des signatures déclarées sur sa référence, reprend seules les copies fidèles (renvoi et lien), remonte les divergences en questions métier groupées et signale les copies restantes sans lien."
depends_on:
  - workflow/knowledge-business-rule-links
  - workflow/knowledge-publish-search-link
  - core/knowledge-source-contract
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
  step: "lots 1 à 3 fusionnés dans main (PR 35 et 37), pas encore publiés ; niveaux 1 et 2 du plan de validation verts le 2026-11-28, après correction d'un plantage et d'une lenteur sur un gros projet"
  blockers: []
  resume_hint: "Reste le niveau 3 du plan (campagne réelle sur une famille, jugée par un humain), puis publication (aic-release) et clôture (feature-done)."
  updated: "2026-11-28"
---

# Campagne de reprise des règles métier recopiées dans les fiches

## Résumé

La v1.21.0 apprend aux agents à citer une règle métier au lieu de la
recopier, mais ne reprend une fiche existante que lorsqu'un agent repasse
dessus. Cette feature rend la reprise praticable sur tout un projet : on
retrouve les copies d'une règle, les copies fidèles deviennent un renvoi et
un lien sans intervention humaine fiche par fiche, les copies divergentes
deviennent des questions métier groupées, et une copie restante reste
visible tant qu'elle n'est pas traitée.

## Objectif

Une copie sans lien est invisible pour les contrôles actuels, qui ne voient
que les liens déclarés (`.ai/workflows/quality-gate.md:38`). Mesure bobv2 du
2026-11-26 : 4 copies de la règle « bénéficiaire », dont 3 divergentes,
trouvées à la main. Objectif : les trouver, les reprendre ou les remonter de
façon outillée, tracée et bornée.

## Périmètre

### Inclus

- Signatures déclarées sur une référence (fiche `reference`/`contract` ou
  règle du hub) : termes et valeurs qui trahissent une copie.
- Inventaire en lecture seule des copies probables d'une référence, y compris
  d'un dépôt voisin dont le poste indique le chemin (`.ai/neighbors.local`).
- Campagne par famille conduite par un agent : copie fidèle reprise (renvoi +
  `knowledge_applies`), divergence remontée, faux positif noté ; trace avant
  et après au fichier de pilotage.
- Contrôle des copies restantes dans la gate (informatif) et exception
  explicite « pas une copie ».
- MIGRATION : brancher une routine existante sur la campagne.

### Hors périmètre

- Trancher une divergence : toujours une décision métier.
- Lancer une campagne depuis `copier update`.
- Écrire dans un dépôt voisin.
- Similarité sémantique ou textuelle automatique.
- Adapter les prompts des routines des projets consommateurs.

### Granularité / nommage

L'id nomme le livrable : la campagne de reprise des copies. Les liens eux-mêmes
restent dans `workflow/knowledge-business-rule-links`.

## Invariants

- Une copie dont un seuil, une durée, une date ou une signature diffère de la
  référence n'est jamais reprise automatiquement.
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

## Comportement attendu

1. Le propriétaire d'une règle déclare ses signatures sur la référence.
2. `aic.sh knowledge copies <référence>` liste les fiches candidates (hors
   fiches liées, closes et la référence), avec passage, signatures trouvées et
   manquantes.
3. Un agent conduit la campagne d'une famille : chaque passage candidat est
   classé fidèle, divergent ou faux positif ; une copie jugée fidèle est
   contrôlée par `knowledge copies <référence> --check` et n'est écrite
   qu'après un code 0 (renvoi fixe sur la plage contrôlée et lien
   `knowledge_applies`, rien d'autre).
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
  manquantes, termes trouvés, passages contrôlés. Code 0 fidèle, 2 divergente,
  1 erreur (erreurs de la commande, argument mal formé, fin avant début, plage
  qui coupe un passage ou hors du corps, fiche inconnue ou exclue, référence
  sans `copy_values`).
- Écritures permises dans une fiche pendant une campagne (décision
  utilisateur du 2026-11-27), après un code 0 seulement : la plage contrôlée
  remplacée par « Applique la règle `<titre de la référence>`, voir le lien. »
  et la référence ajoutée à `external_refs.knowledge_applies` ; rien d'autre,
  même sur une fiche `done`. Divergence et faux positif : fiche intacte. Trace
  au fichier de pilotage seul.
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
  Ligne de gate : `aic.sh knowledge check-links --gate --copies`.
- L'inventaire force `AIC_COPY_ALL=0` : une variable d'environnement ne
  change jamais sa sortie.

## Validation

- Réponses attendues figées avant chaque essai.
- Corpus fictif : 100 % des copies connues trouvées ; aucune fiche liée ni
  close proposée ; chaque faux positif explicable par une signature.
- Une copie à seuil différent n'est jamais reprise.
- Après campagne, le contrôle ne signale plus que les divergences en attente
  et les faux positifs non déclarés.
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
