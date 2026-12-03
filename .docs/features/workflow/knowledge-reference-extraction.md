---
id: knowledge-reference-extraction
scope: workflow
title: Extraire ou rapatrier les règles métier dans la fiche de référence du dépôt qui les code
keywords:
  - extraire une règle métier du code dans une référence
  - créer la fiche de référence d'une règle
  - rapatrier une référence hébergée dans un autre dépôt
  - la référence vit dans le dépôt qui code la règle
  - famille de règles sans référence
status: active
type: feature
description: "Décrit comment une règle métier est extraite du code dans la fiche de référence du dépôt qui la code, relue par le métier ou publiée non relue avec ses incohérences ouvertes, ou rapatrie une référence hébergée ailleurs, avant de lancer la campagne de reprise des copies."
depends_on:
  - core/aic-shell-knowledge-reference-review
  - workflow/knowledge-rule-copy-campaign
  - workflow/knowledge-business-rule-links
  - core/knowledge-source-contract
touches:
  - .docs/features/workflow/knowledge-reference-extraction.md
  - .docs/features/workflow/knowledge-reference-extraction.worklog.md
  - tests/unit/test-knowledge-reference-review.sh
touches_shared:
  - .ai/workflows/business-knowledge.md
  - template/.ai/workflows/business-knowledge.md.jinja
  - .docs/pilots/0000-template-reprise.md
  - template/{{docs_root}}/pilots/0000-template-reprise.md.jinja
  - .ai/scripts/knowledge.sh
  - template/.ai/scripts/knowledge.sh.jinja
  - .ai/scripts/features-search.sh
  - template/.ai/scripts/features-search.sh.jinja
product:
  initiative: product/knowledge-federation
  contribution: "Donne à chaque règle métier une référence dans le dépôt dont le code la porte, condition préalable à la campagne de reprise des copies."
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
progress:
  phase: implement
  step: "lot 3 repris le 2026-11-29 ; constats des revues d0eddc2e, 9e3733da, 156ea2f8 et 80fc6686 corrigés ; validation complète puis commit feat(workflow) avec accord"
  blockers: []
  resume_hint: "Validation complète (check-baseline-regression), puis commit feat(workflow) avec accord ; MIGRATION : rapports de vérification scellés exigés, gate bloquante par défaut."
  updated: "2026-11-28"
---

# Extraire ou rapatrier les règles métier dans la fiche de référence du dépôt qui les code

## Résumé

La campagne de reprise des copies (`workflow/knowledge-rule-copy-campaign`)
suppose qu'une fiche de référence existe déjà pour la règle. Ce chantier décrit
comment l'obtenir dans le dépôt dont le code porte la règle : soit en
extrayant la règle de ce code, soit en y rapatriant une référence hébergée
ailleurs (un dépôt de cadrage, par exemple).

## Objectif

Décision utilisateur du 2026-11-28, précisée le 2026-12-01 : la référence
d'une règle vit dans le dépôt dont le code porte la règle, et un projet qui applique une règle codée ailleurs
s'y relie sans la recopier. Les références de bobv2 doivent vivre dans bobv2 ; les cinq
références bobv2 aujourd'hui hébergées dans bob-cadrage sont à rapatrier. Les
familles de règles sans référence ne peuvent pas entrer dans la campagne tant
qu'aucune procédure ne dit comment créer cette référence.

## Périmètre

### Inclus

- **Lot 1 (sans code)** :
  - procédure d'extraction dans `.ai/workflows/business-knowledge.md` : une
    référence en brouillon sourcée par le code, avec `copy_terms` et
    `copy_values`, liée par `knowledge_proposes`, relue et signée par le
    métier, puis campagne existante ;
  - procédure de rapatriement : recréer la référence dans le dépôt dont le
    code porte la règle, une seule fois, relier ses fiches en local et mettre
    à jour le lien des autres projets, passer l'ancienne en `deprecated` avec un renvoi ;
    `check-links` signale les liens restants ;
  - convention de nommage et de rangement des références (voir Décisions),
    écrite dans le guide ;
  - mise à jour du gabarit de pilotage `.docs/pilots/0000-template-reprise.md` ;
  - miroirs dans le modèle Copier (`template/`) ;
  - essai de rapatriement sur la copie jetable d'un dépôt de test (référence bénéficiaire), puis essai
    réel sur une famille sans référence, temps humain mesuré.
- **Lot rédaction (2026-12-03, sans code)** : sous-section « Rédaction » du
  guide, qui fixe la langue et la mise en forme d'une référence, avec son
  miroir dans le modèle et un test de présence.
- **Lot 2 (conditionnel, décidé après le lot 1)** : inventaire en lecture seule
  des identifiants techniques cités par plusieurs fiches, dans
  `.ai/scripts/knowledge.sh` (ajouté alors à `touches_shared`).
- **Lot 3 (décidé le 2026-11-28) : références publiées sans relecture,
  incohérences visibles**, pour permettre une migration massive sans humain :
  - une référence extraite par un agent passe `active` sans signature ; un
    bandeau en tête du corps dit « Règle décrite d'après le code, non relue
    par le métier » ; seule la ligne de relecture signée d'un humain
    (« Référence vérifiée » du guide) le retire ;
  - la section `## Incohérences ouvertes` de la référence réunit les écarts
    de la règle (aujourd'hui « Questions métier ») et les copies que le code
    ne permet pas de trancher (fiche, passage, question) ; la section
    `## Copies remplacées` garde la trace des copies que le code contredisait
    et qu'une campagne a remplacées, hors incohérences et hors empreinte
    (décision utilisateur du 2026-11-30, `workflow/knowledge-rule-copy-campaign`) ;
    le fichier de pilotage garde le déroulé ; une incohérence tranchée par un
    humain passe dans `## Décisions` ;
  - la recherche des fiches (`features-search.sh`) étiquette une référence
    « non relue » et donne le nombre d'incohérences ouvertes ;
    `aic.sh knowledge search` ne cherche que le hub, où la vérification est
    déjà affichée (`.ai/scripts/knowledge.sh:212-245`) ; `check-links`
    signale une incohérence inscrite dont la fiche locale citée est absente
    ou close (le passage cité n'est pas contrôlé, une fiche d'un autre dépôt
    non plus) ;
  - la campagne devient conduisible de bout en bout sans humain : extraction,
    relecture croisée par un second modèle, publication non relue, reprise
    des copies fidèles (code 0) et des copies que le code contredit (trace
    dans « Copies remplacées »), inscription dans la référence des seuls cas
    que le code ne permet pas de trancher ;
  - guide, gabarits et miroirs Copier mis à jour ; relecture et incohérences
    calculées depuis le corps par la capacité
    `aic-shell/knowledge-reference-review`
    (`core/aic-shell-knowledge-reference-review`), jamais recopiées dans le
    frontmatter.

### Hors périmètre

- Un agent qui vérifie (signe) une référence à la place du métier, ou qui
  retire le bandeau « non relue ».
- Une copie divergente remplacée sans trace (texte d'avant, lignes de code,
  ligne de « Copies remplacées »), ou une copie que le code ne permet pas de
  trancher remplacée.
- Une contradiction entre sources tranchée par l'agent hors du code : pendant
  la reprise, le code tranche (`workflow/knowledge-rule-copy-campaign`).
- Toute écriture automatique dans bob-cadrage.
- Les références de bobv3, fxp-mcp et Postman.
- Les enregistrements dans bobv2 (sous TFVC) : faits par l'humain uniquement.

### Granularité / nommage

- L'id nomme le livrable : la création des références d'un projet, par
  extraction ou rapatriement. La reprise des copies reste dans
  `workflow/knowledge-rule-copy-campaign`.

## Invariants

- Une référence `active` a soit une relecture signée par le métier, soit
  une publication « non relue » : bandeau en tête du corps, section des
  incohérences ouvertes et relecture croisée valide. Seul un humain la signe
  ou retire le bandeau (décision du 2026-11-28, lot 3).
- Avant la signature ou la publication non relue, une vérification contre le
  code, faite par une autre personne ou un autre modèle (d'un autre
  fournisseur) que l'extracteur, n'a plus de constat bloquant ouvert ; la
  signature cite son rapport. La référence et le rapport nomment la révision
  du code lue ; une révision inconnue ou non comparée à la production laisse
  la référence en brouillon.
- Une référence rapatriée arrive en brouillon ; elle ne reprend une
  signature que si celle-ci cite déjà un rapport de vérification du code de
  ce projet.
- Signature métier et relecture croisée ne valent que par un rapport de
  vérification rangé dans `<id>/review/`, lié à la révision que la fiche
  déclare (`Révision du code lue :`), comparé à la production et scellé par
  l'empreinte de la règle relue ; une règle modifiée depuis périme le rapport.
- `copy_values` est un garde-fou, jamais une preuve de fidélité : la fidélité
  se juge élément par élément.
- La règle de chaque référence est sourcée (code lu, chemin cité) ; un doute
  reste marqué « Hypothèse ».
- Le rapatriement ne supprime pas l'ancienne référence : elle passe en
  `deprecated` avec un renvoi, seulement quand plus aucun projet recensé ne
  la vise.

## Décisions

- 2026-11-28, précisé le 2026-12-01 (cadrage validé par l'utilisateur) : la
  référence vit dans le dépôt dont le code porte la règle
  (`workflow/knowledge-business-rule-links`).
  Rapatrier, c'est une migration unique vers ce dépôt ; les autres projets
  mettent seulement à jour leur lien.
- Lot 2 conditionnel : lancé seulement si le lot 1 montre un besoin mesuré.
- 2026-11-28 — nommage et rangement des références (choix utilisateur) :
  - un seul dossier `reference/` par projet
    (`.docs/features/reference/<id>.md`, `scope: reference`, `type: reference`) ;
    la règle de chemin n'impose que `scope` = nom du dossier
    (`.ai/scripts/check-features.sh:223-239`) ;
  - id = `<domaine>-<objet>-<aspect>`, en vocabulaire métier
    (ex. `billet-beneficiaire-modifiable`) ; liste des domaines courte, fermée
    et déclarée une fois dans le glossaire du projet ;
  - jamais un identifiant du code dans l'id : il va dans `copy_terms` ; les
    formulations métier vont dans `keywords` ;
  - règle qui concerne plusieurs domaines (ex. RGPD) : une seule référence,
    rangée sous le domaine de l'équipe qui décide la règle (ex.
    `conformite-donnees-client-effacement`) ; les fiches des autres domaines s'y
    relient par `knowledge_applies` ; une exception propre à un domaine fait
    l'objet d'une petite référence qui ne décrit que l'écart et dépend de la
    règle générale (`depends_on`) ; jamais une référence fourre-tout par thème.
- 2026-11-28 — lot 3 (choix utilisateur, après cadrage) : une référence peut
  être publiée sans relecture humaine, marquée « non relue », avec ses
  incohérences ouvertes visibles à toute lecture, pour migrer en masse sans
  intervention humaine. Raison : noter les incohérences coûte moins qu'une
  relecture de chaque règle et ne cache rien au lecteur. Garde-fous : l'agent
  ne tranche aucune incohérence, ne signe jamais, ne remplace aucune copie
  divergente. Risque accepté : un défaut du code peut être décrit comme la
  règle ; le bandeau le signale. (Remplacé pour les copies les 2026-11-29 et
  2026-11-30 : pendant la reprise, le code fait foi ; une copie que le code
  contredit est remplacée avec sa trace dans « Copies remplacées » ; seul le
  cas que le code ne tranche pas reste ouvert.)
- 2026-11-28 — relecture croisée obligatoire (choix utilisateur, après l'essai
  du seuil fiscal : la relecture humaine de 1 min 55 s n'avait pas vu les
  erreurs d'extraction, la relecture par Codex en a trouvé douze) : une
  référence publiée non relue par le métier exige une relecture par un second
  modèle, sans constat bloquant ouvert, consignée par une ligne
  `relecture croisée par <relecteur> — <preuve>` ; `check-links` signale
  `cross_review_missing`.
- 2026-11-28 — relecture croisée vérifiable et règles non relues contrôlées
  (revue Codex B1, B2 ; une ronde accordée par l'utilisateur) : verdict
  favorable, fournisseur différent du modèle extracteur déclaré, rapport
  existant ; `check-links --reviews` (Phase 1 de la gate) signale aussi une
  référence active sans aucune relecture ni bandeau, cas d'un rapatriement
  sans signature reprise (sévérité fixée par la décision suivante).
- 2026-11-28 — contrôle bloquant par défaut (décision utilisateur : « Bloquant
  par défaut, corrige les quatre constats », relayée par la session de
  cadrage) : `check-links --gate --reviews` bloque la livraison tant qu'une
  règle publiée n'a ni relecture métier ni relecture croisée valide ; un dépôt
  le lève par `knowledge.reviews_strict: false`. La relecture croisée ne vaut
  que par l'en-tête de son rapport (`reviewer:`, `verdict:`) ; le lecteur est
  exigé ; propagation dans `QUALITY_GATE.md` et `.ai/config.yml` (HANDOFF
  workflow → quality et core).
- 2026-11-28 — ronde finale avec règle d'arrêt (décision utilisateur) : sans
  relecture métier, une publication exige ensemble relecture croisée valide,
  bandeau et section des incohérences ; chaque manque est signalé
  (`banner_missing`, `issues_section_missing`) ; pannes du lecteur testées en
  modes normal, `--strict` et `--gate`. Règle d'arrêt : plus de bloquant,
  livraison proposée ; sinon arrêt et choix humain.
- 2026-11-28 — lot 3 mis de côté (décision utilisateur, revue finale Codex
  `review/2026-11-28-d0eddc2e.md` encore bloquée) et lots séparés
  (« Séparer les deux lots, go ») : le lot 1 est livré seul ; tout le travail,
  lots 1 et 3 mêlés, est conservé sur la branche `wip/knowledge-reference-lot3`.
- 2026-11-28 — revue Codex du commit du lot 1 `84b93e11`
  (`review/2026-11-28-84b93e11-lot1.md`, bloquée, quatre constats ; « Oui,
  corrige les quatre ») : vérification contre le code indépendante de
  l'extraction avant la signature métier ; `copy_values` choisi sur toutes les
  candidates et présenté comme garde-fou ; recensement des projets
  consommateurs avant le retrait d'une ancienne référence ; contrats du lot
  décrits et livraison classée `feat(workflow)`.
- 2026-11-28 — deuxième revue Codex du lot 1 (`review/2026-11-28-d85238a0-lot1.md`,
  bloquée ; « Oui, corrige et regroupe ») : la référence et le rapport nomment
  la révision lue et sa comparaison à la production ; une référence rapatriée
  arrive en brouillon ; le gabarit vise toutes les candidates. Les commits du
  lot 1 sont regroupés en un seul `feat(workflow)`, sans troisième revue
  (arrêt proposé et accepté).
- 2026-11-29 — lot 3 repris (« Reprendre le lot 3 ») : porté sur main, qui
  porte le lot 1 livré en v1.23.0, sur la branche
  `feat/knowledge-reference-extraction-lot3` ; la vérification contre le code
  du lot 1 sert de relecture croisée pour une publication non relue.

## Comportement attendu

Un mainteneur qui veut lancer la campagne sur une famille sans référence suit
le guide : il extrait la règle du code en brouillon et la fait vérifier contre
le code par un relecteur indépendant ; puis soit il la fait signer par le
métier, soit il la publie non relue avec son bandeau et ses incohérences
ouvertes, le rapport de vérification valant relecture croisée. Il lance
ensuite la campagne, qui peut tourner sans intervention humaine. Pour une
référence hébergée hors du dépôt dont le code porte la règle, il la recrée une
seule fois dans ce dépôt, y relie les fiches en local, fait mettre à jour le
lien des autres projets qui visaient l'ancienne, puis laisse un renvoi dans
l'ancienne quand plus aucun ne la vise. Si le code reste dans un autre dépôt
que le sien, il ne recopie rien : il garde le lien inter-dépôts.

Celui qui extrait, rédige ou rapatrie une référence l'écrit selon la
sous-section « Rédaction » du guide : un relecteur du métier comprend la
règle dès sa première phrase. Dès que la règle compte au moins deux
conditions, cas ou seuils, il les trouve dans un tableau sous `## Règle` ; dès
deux exceptions, il les trouve dans un tableau sous `## Exceptions`. Chaque
ligne porte sa source en dernière colonne. Une condition seule ou une
exception seule reste écrite en une phrase, sans tableau.

## Contrats

Règles de procédure durables (`.ai/workflows/business-knowledge.md`,
« Créer la référence d'un projet » et « Référence non relue et incohérences
ouvertes ») :

- rangement : `.docs/features/reference/<domaine>-<objet>-<aspect>.md`,
  `scope: reference`, vocabulaire métier, domaines déclarés dans le
  glossaire ;
- activation : brouillon, vérification contre le code par un relecteur
  indépendant, à une révision nommée et comparée à la production, sans
  constat bloquant ouvert ; puis signature métier qui cite son rapport, ou
  publication non relue (bandeau, `## Incohérences ouvertes`, relecture
  croisée valide) ; alors seulement `active` et campagne ;
- valeurs de fidélité : choisies sur toutes les candidates, garde-fou et non
  preuve ;
- rapatriement : seulement pour une référence hébergée hors du dépôt dont le
  code porte la règle, ou après transfert réel de ce code ; sinon le lien
  inter-dépôts est conservé, sans copie (décision du 2026-12-01) ; recréation en brouillon (signature reprise seulement avec
  un rapport de vérification de ce code), liens locaux, recensement des projets
  consommateurs, retrait `deprecated` de l'ancienne seulement ensuite ;
- gabarit de pilotage : section « Création de la référence » qui trace ces
  étapes.

Contrats publics ajoutés par le lot 3 :

- `knowledge fingerprint <fiche>` : lignes `reference_sha256:` et
  `revision:` à recopier dans l'en-tête d'un rapport de vérification ;
- `knowledge check-links --reviews` et ses problèmes `unreviewed_reference`, `review_invalid`,
  `cross_review_invalid`, `cross_review_missing`, `banner_missing`,
  `issues_section_missing`, `review_unavailable` ; `stale_divergence` dans
  `check-links` ;
- option `knowledge.reviews_strict` de `.ai/config.yml` (bloquant par défaut
  sous `--gate`) ;
- champ JSON `review` de `features-search.sh` ;
- capacité de lecture `aic-shell/knowledge-reference-review`
  (`core/aic-shell-knowledge-reference-review`).

Rédaction d'une référence (`.ai/workflows/business-knowledge.md`,
« Rédaction »), exigences vérifiables à la lecture :

- `## Règle` s'ouvre par la règle en une phrase, en vocabulaire métier ;
- dès deux conditions, cas ou seuils : un tableau sous `## Règle`, une ligne
  par élément, la source en dernière colonne ;
- dès deux exceptions : un tableau de même forme sous `## Exceptions`, sans
  reprise dans le tableau de la règle ;
- une condition seule ou une exception seule reste écrite en une phrase, sans
  tableau ;
- phrases complètes, sans flèche ni symbole à la place d'un mot ; un nom issu
  du code est expliqué avant d'être cité ; une idée par puce ;
- inchangés : titres de section, frontmatter, écriture des valeurs-repères,
  mention « Hypothèse » ;
- une référence déjà écrite n'est remise en forme que lorsque sa règle est
  reprise, et sa remise en forme périme son rapport de vérification.

Ces exigences ne sont contrôlées par aucun script : elles se jugent à la
relecture de la référence.

## Validation

- Lot 1 : guide et gabarit relus ; parité runtime/modèle vérifiée
  (`check-dogfood-drift`) ; essai sur copie jetable d'un dépôt de test consigné au
  worklog ; essai réel avec temps humain mesuré.
- Lot 2 (si lancé) : tests unitaires de l'inventaire, en lecture seule.
- Lot 3 : tests de la recherche (étiquette « non relue », nombre
  d'incohérences, référence signée sans étiquette) et de `check-links`
  (divergence inscrite dont la fiche a disparu) ; parité runtime/modèle ;
  essai réel sur la référence du seuil fiscal (bobv2) : bandeau absent car
  signée, divergences R1 et R2 inscrites et retrouvées par la recherche.
- Lot rédaction : `tests/unit/test-business-knowledge-pointers.sh` vérifie
  que la sous-section « Rédaction » et ses exigences sont présentes dans le
  guide et identiques dans le modèle ; parité runtime/modèle
  (`check-dogfood-drift`).

## Historique / décisions

- 2026-11-28 : fiche créée en brouillon après cadrage aic-frame.
- 2026-11-28 : lot 1 documentaire écrit — section « Créer la référence
  d'un projet » du guide (nommage, extraction, rapatriement), section
  « Création de la référence » du gabarit de pilotage, miroirs Copier ;
  parité et tests du périmètre verts.
- 2026-11-28 : essai de rapatriement sur copie jetable d'un dépôt de test vert ;
  guide précisé sur le statut de la référence rapatriée (worklog).
- 2026-11-28 : essai réel d'extraction sur le seuil fiscal de revente
  (bobv2) ; brouillon écrit, 5 questions métier ; guide précisé (sections
  d'une fiche `reference`, moment de choisir `copy_values`).
- 2026-11-28 : campagne de reprise du seuil fiscal conduite (aucune copie
  fidèle, divergences R1 et R2) ; lot 3 cadré et décidé : publication sans
  relecture marquée « non relue », incohérences ouvertes dans la référence ;
  l'invariant de relecture signée est remplacé.
- 2026-11-28 : lot 3 implémenté — section « Référence non relue et
  incohérences ouvertes » du guide, gabarit de pilotage, calcul de la
  relecture et des incohérences depuis le corps, étiquette `review` de
  `features-search.sh`, problème `stale_divergence` de `check-links`, test
  `test-knowledge-reference-review.sh` ; parité et tests du périmètre verts ;
  essai sur la référence du seuil fiscal (R1, R2 retrouvées par la recherche).
- 2026-11-28 : revue Codex `blocked` (3 constats) ; corrigés : parcours sans
  humain aligné (fiche, gabarit, guide), signature sans auteur ou sans preuve
  refusée, lecteur sorti dans `_knowledge-review.sh` avec son contrat
  `core/aic-shell-knowledge-reference-review` (option A, accord utilisateur).
- 2026-11-28 : rondes de revue Codex jusqu'à la revue finale
  `review/2026-11-28-d0eddc2e.md`, encore bloquée ; règle d'arrêt appliquée.
- 2026-11-28 : lot 3 mis de côté sur la branche `wip/knowledge-reference-lot3` ; le guide, le gabarit
  et cette fiche sont ramenés au seul lot 1 pour le livrer.
- 2026-11-28 : revue Codex du commit `84b93e11` bloquée (quatre constats) ;
  corrigés dans le guide, le gabarit et cette fiche (vérification
  indépendante, valeurs de fidélité, projets consommateurs, contrats).
- 2026-11-28 : deuxième revue Codex bloquée (rapatriement, révision du code
  lue, gabarit, type du premier commit) ; corrigés, lot 1 regroupé en un
  seul commit.
- 2026-11-29 : lot 3 repris depuis la branche `wip/knowledge-reference-lot3`, porté sur main ;
  guide et gabarit fusionnés avec le lot 1 livré (vérification contre le code = relecture croisée).
- 2026-11-29 : constats de la revue `d0eddc2e` corrigés : rapport ou dossier `review` lien
  symbolique refusé (P6) ; commentaire de `.ai/config.yml` sur `reviews_strict` actif par défaut
  (P9) ; `unreviewed_reference` devenu synthèse sans masquer les manques détaillés (P10) ; fiche
  illisible testée par la commande publique, qui échoue fermé à la construction de l'index (P11) ;
  codes retour du lecteur documentés et testés (N1) ; variable inutile retirée (N2).
- 2026-11-29 : revue de vérification `review/2026-11-29-9e3733da-lot3.md` bloquée (« Oui, corrige
  les quatre ») : fournisseurs reconnus par préfixe (B1) ; commentaires HTML et blocs indentés
  ignorés (B2) ; relecteur de la ligne et du rapport rapprochés (M1) ; espaces finales retirées des
  rapports (N1). Règle d'arrêt : un bloquant à la revue suivante ⇒ arrêt et choix humain.
- 2026-11-29 : revue `review/2026-11-29-156ea2f8-lot3.md` bloquée, règle d'arrêt appliquée ;
  « tout corriger » (décision utilisateur, après avoir d'abord retenu S1 à S3 seuls) : signature
  métier valide seulement avec un rapport de vérification (B1) ; rapport lié à la révision
  déclarée, comparé à la production et scellé par l'empreinte de la règle, commande
  `knowledge fingerprint` (B2) ; recherche : état de relecture « inconnu » si le lecteur manque
  ou échoue (S1) ; clôture indentée de quatre espaces ignorée (S2) ; motifs complets dans le
  contrat (S3). Effet de migration : une signature ou une relecture croisée sans rapport scellé
  devient `review_invalid` ou `cross_review_invalid`, bloquant par défaut sous `--gate`.
- 2026-11-29 : revue `review/2026-11-29-80fc6686-lot3.md` bloquée ; « Tout corriger » (décision
  utilisateur) : extracteur exigé aussi pour la signature, le plus récent en date, ambiguïté
  refusée (P18, B4) ; écart avec la production nommé par une incohérence ouverte (B3) ; rapport
  avec une section « Éléments vérifiés » citant au moins une source `fichier:ligne` (P19) ;
  recherche : état inconnu aussi sur les contrats (P20) ; `check-links` ordinaire signale
  `divergences_unavailable` (S4) ; exemple du contrat corrigé (S5). Limite décidée : l'outil
  contrôle la forme et le rattachement de la preuve, pas la justesse de la relecture.
- 2026-11-29 : extraction et incohérences ouvertes alignées sur la décision utilisateur « le code fait foi » (portée par `workflow/knowledge-rule-copy-campaign`) : une fiche qui contredit le code ne change pas la règle extraite ; seul ce que le code ne permet pas de trancher va en incohérence ouverte ; nouvelle nature `copie remplacée` (copie contredite par le code, remplacée par le lien), dont la question est posée à la consultation sans bloquer la reprise. Lecteur de relecture inchangé (il compte les lignes sans lire la nature).
- 2026-11-30 (traversée par `workflow/knowledge-rule-copy-campaign`, revue `2026-11-30-registre`) : périmètre, hors-périmètre et décision du 2026-11-28 alignés sur les trois issues de la reprise (copie fidèle et copie que le code contredit remplacées, la seconde tracée dans « Copies remplacées » hors incohérences ; cas que le code ne tranche pas laissé ouvert).
- 2026-12-01 : précondition du rapatriement ajoutée (guide et contrat) : une référence se rapatrie seulement si elle est hébergée hors du dépôt dont le code porte la règle, ou après transfert réel du code ; sinon le projet garde le lien inter-dépôts. Suite de la décision « la référence vit dans le dépôt du code » (`workflow/knowledge-business-rule-links`, revue `2026-12-01-depot-du-code-3`).
- 2026-12-01 : objectif et décision du 2026-11-28 reformulés sans l'ancienne formule de placement, réservée à l'historique (revue `2026-12-01-depot-du-code-7` de `workflow/knowledge-business-rule-links`).
- 2026-12-01 : description et contribution produit alignées sur le dépôt dont le code porte la règle (revue `2026-12-01-depot-du-code-12` de `workflow/knowledge-business-rule-links`).
- 2026-12-03 : sous-section « Rédaction » ajoutée à « Créer la référence d'un projet » (guide et modèle), sur décision utilisateur du 2026-12-03 : une référence suit le langage et la mise en forme des réponses (règle en une phrase, tableau dès deux conditions ou exceptions avec la source en dernière colonne, phrases complètes, identifiant du code expliqué avant d'être cité, une idée par puce). Le plafond de constats, les émojis et l'interdiction du récit ne s'y appliquent pas ; les titres de section, le frontmatter et l'écriture des valeurs-repères ne changent pas. Les références déjà écrites ne sont pas remises en forme en masse : remettre en forme une référence vérifiée périme son rapport. Aucun script de production modifié ; le test du guide (`tests/unit/test-business-knowledge-pointers.sh`) est étendu pour vérifier cette sous-section.
