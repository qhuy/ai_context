---
id: knowledge-reference-extraction
scope: workflow
title: Extraire ou rapatrier les règles métier d'un projet dans ses propres fiches de référence
keywords:
  - extraire une règle métier du code dans une référence
  - créer la fiche de référence d'une règle
  - rapatrier une référence hébergée dans un autre dépôt
  - chaque projet porte ses propres références
  - famille de règles sans référence
status: active
type: feature
description: "Décrit comment un projet extrait une règle métier du code dans sa propre fiche de référence relue par le métier, ou rapatrie une référence hébergée ailleurs, avant de lancer la campagne de reprise des copies."
depends_on:
  - workflow/knowledge-rule-copy-campaign
  - workflow/knowledge-business-rule-links
  - core/knowledge-source-contract
touches:
  - .docs/features/workflow/knowledge-reference-extraction.md
  - .docs/features/workflow/knowledge-reference-extraction.worklog.md
touches_shared:
  - .ai/workflows/business-knowledge.md
  - template/.ai/workflows/business-knowledge.md.jinja
  - .docs/pilots/0000-template-reprise.md
  - template/{{docs_root}}/pilots/0000-template-reprise.md.jinja
product:
  initiative: product/knowledge-federation
  contribution: "Donne à chaque projet ses propres références de règles, condition préalable à la campagne de reprise des copies."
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
  step: "lot 1 livré en un commit feat(workflow) après deux revues Codex corrigées ; lot 3 mis de côté le 2026-11-28 sur la branche wip/knowledge-reference-lot3 (revue finale Codex d0eddc2e bloquée)"
  blockers: []
  resume_hint: "Reprendre le lot 3 depuis la branche wip/knowledge-reference-lot3 (rebaser sur main, qui porte le lot 1) : corriger P6 (lien symbolique), P10, P9, P11, N1, N2 de review/2026-11-28-d0eddc2e.md, puis une revue Codex."
  updated: "2026-11-28"
---

# Extraire ou rapatrier les règles métier d'un projet dans ses propres fiches de référence

## Résumé

La campagne de reprise des copies (`workflow/knowledge-rule-copy-campaign`)
suppose qu'une fiche de référence existe déjà pour la règle. Ce chantier décrit
comment l'obtenir dans le projet lui-même : soit en extrayant la règle du code,
soit en rapatriant une référence hébergée dans un autre dépôt.

## Objectif

Décision utilisateur du 2026-11-28 : chaque projet porte ses propres fiches de
référence de règles. Les références de bobv2 doivent vivre dans bobv2 ; les cinq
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
  - procédure de rapatriement : recréer la référence dans le projet, relier les
    fiches en local, passer l'ancienne en `deprecated` avec un renvoi ;
    `check-links` signale les liens restants ;
  - convention de nommage et de rangement des références (voir Décisions),
    écrite dans le guide ;
  - mise à jour du gabarit de pilotage `.docs/pilots/0000-template-reprise.md` ;
  - miroirs dans le modèle Copier (`template/`) ;
  - essai de rapatriement sur la copie jetable d'un dépôt de test (référence bénéficiaire), puis essai
    réel sur une famille sans référence, temps humain mesuré.
- **Lot 2 (conditionnel, décidé après le lot 1)** : inventaire en lecture seule
  des identifiants techniques cités par plusieurs fiches, dans
  `.ai/scripts/knowledge.sh` (ajouté alors à `touches_shared`).
- **Lot 3 (décidé le 2026-11-28) : références publiées sans relecture,
  incohérences visibles**, pour permettre une migration massive sans humain.
  **Mis de côté le 2026-11-28, non livré** : tout son contenu est sur la
  branche `wip/knowledge-reference-lot3`. Prévu :
  - une référence extraite par un agent passe `active` sans signature ; un
    bandeau en tête du corps dit « Règle décrite d'après le code, non relue
    par le métier » ; seule la ligne de relecture signée d'un humain
    (« Référence vérifiée » du guide) le retire ;
  - une section unique `## Incohérences ouvertes` dans la référence réunit
    les écarts de la règle (aujourd'hui « Questions métier ») et les copies
    divergentes trouvées par la campagne (fiche, passage, question) ; le
    fichier de pilotage garde le déroulé ; une incohérence tranchée par un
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
    des seules copies contrôlées code 0,
    inscription des divergences dans la référence ;
  - guide, gabarits et miroirs Copier mis à jour ; relecture et incohérences
    calculées depuis le corps par la capacité
    `aic-shell/knowledge-reference-review`
    (`core/aic-shell-knowledge-reference-review`), jamais recopiées dans le
    frontmatter.

### Hors périmètre

- Un agent qui vérifie (signe) une référence à la place du métier, ou qui
  retire le bandeau « non relue ».
- Une copie divergente remplacée par un renvoi.
- Une contradiction entre sources tranchée par l'agent.
- Toute écriture automatique dans bob-cadrage.
- Les références de bobv3, fxp-mcp et Postman.
- Les enregistrements dans bobv2 (sous TFVC) : faits par l'humain uniquement.

### Granularité / nommage

- L'id nomme le livrable : la création des références d'un projet, par
  extraction ou rapatriement. La reprise des copies reste dans
  `workflow/knowledge-rule-copy-campaign`.

## Invariants

- Une référence ne passe `active` qu'avec une relecture signée par le
  métier ; seul un humain la signe. Le lot 3, mis de côté, proposait de
  remplacer cet invariant par une publication « non relue ».
- Avant la signature, une vérification contre le code, faite par une autre
  personne ou un autre modèle que l'extracteur, n'a plus de constat bloquant
  ouvert ; la signature cite son rapport. La référence et le rapport nomment
  la révision du code lue ; une révision inconnue ou non comparée à la
  production laisse la référence en brouillon.
- Une référence rapatriée arrive en brouillon ; elle ne reprend une
  signature que si celle-ci cite déjà un rapport de vérification du code de
  ce projet.
- `copy_values` est un garde-fou, jamais une preuve de fidélité : la fidélité
  se juge élément par élément.
- La règle de chaque référence est sourcée (code lu, chemin cité) ; un doute
  reste marqué « Hypothèse ».
- Le rapatriement ne supprime pas l'ancienne référence : elle passe en
  `deprecated` avec un renvoi, seulement quand plus aucun projet recensé ne
  la vise.

## Décisions

- 2026-11-28 : chaque projet porte ses propres références (cadrage validé par
  l'utilisateur).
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
  règle ; le bandeau le signale.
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

## Comportement attendu

Un mainteneur qui veut lancer la campagne sur une famille sans référence suit
le guide : il extrait la règle du code en brouillon, la fait vérifier contre
le code par un relecteur indépendant, puis la fait signer par le métier ; une
fois la référence signée et `active`, il lance la campagne. Pour une référence
hébergée ailleurs, il la recrée dans son projet, relie ses fiches en local,
recense les autres projets qui visent l'ancienne, puis laisse un renvoi dans
l'ancienne quand plus aucun ne la vise.

## Contrats

Le lot 1 ne crée ni champ ni commande : il réutilise `knowledge_proposes`,
`knowledge_applies`, `copy_terms`, `copy_values`, le statut `deprecated` et
`check-links`. Il fixe en revanche des règles de procédure durables
(`.ai/workflows/business-knowledge.md`, « Créer la référence d'un projet ») :

- rangement : `.docs/features/reference/<domaine>-<objet>-<aspect>.md`,
  `scope: reference`, vocabulaire métier, domaines déclarés dans le
  glossaire ;
- activation : brouillon, vérification contre le code par un relecteur
  indépendant, à une révision nommée et comparée à la production, sans
  constat bloquant ouvert, puis signature métier qui cite son rapport ;
  alors seulement `active` et campagne ;
- valeurs de fidélité : choisies sur toutes les candidates, garde-fou et non
  preuve ;
- rapatriement : recréation en brouillon (signature reprise seulement avec
  un rapport de vérification de ce code), liens locaux, recensement des projets
  consommateurs, retrait `deprecated` de l'ancienne seulement ensuite ;
- gabarit de pilotage : section « Création de la référence » qui trace ces
  étapes.

## Validation

- Lot 1 : guide et gabarit relus ; parité runtime/modèle vérifiée
  (`check-dogfood-drift`) ; essai sur copie jetable d'un dépôt de test consigné au
  worklog ; essai réel avec temps humain mesuré.
- Lot 2 (si lancé) : tests unitaires de l'inventaire, en lecture seule.
- Lot 3 (non livré, branche `wip/knowledge-reference-lot3`) : tests de la recherche (étiquette « non relue », nombre
  d'incohérences, référence signée sans étiquette) et de `check-links`
  (divergence inscrite dont la fiche a disparu) ; parité runtime/modèle ;
  essai réel sur la référence du seuil fiscal (bobv2) : bandeau absent car
  signée, divergences R1 et R2 inscrites et retrouvées par la recherche.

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
