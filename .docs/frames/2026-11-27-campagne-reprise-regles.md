---
frame_id: 2026-11-27-campagne-reprise-regles
status: draft
scope_probable: workflow
route: feature
level: high
evidence:
  - .ai/workflows/business-knowledge.md (« Reprise des fiches existantes » : reprise opportuniste, sans campagne)
  - MIGRATION.md v1.20.0 → v1.21.0 (« aucune campagne à lancer »)
  - .ai/workflows/quality-gate.md:38 (check-links ne voit que les liens déclarés)
  - .ai/scripts/docs-search.sh (recherche bornée dans le corps des fiches, extraits)
  - mesure bobv2 du 2026-11-26 : famille « bénéficiaire », 4 copies dont 3 divergentes, trouvées à la main
next_hint: confirmer l'id proposé, puis feature-new ; lot 1 = inventaire
---

# v1.22 — campagne de reprise des règles métier recopiées

## Objectif

Après une mise à jour d'ai_context, un projet doit pouvoir reprendre toutes
ses copies de règles métier, famille par famille, sans que l'humain parcoure
les fiches : les copies fidèles deviennent un renvoi et un lien, les copies
divergentes deviennent des questions métier groupées, et une copie oubliée
reste visible tant qu'elle n'est pas traitée.

Résultat vérifiable : sur un corpus figé (fictif, puis la famille
« bénéficiaire » de bobv2 en lecture seule), la campagne trouve toutes les
copies connues, reprend seule les copies fidèles, remonte chaque divergence en
question, et un contrôle signale toute copie restante sans lien.

## Challenge

- Le vrai manque n'est pas la règle de rédaction (couverte en v1.21.0) mais
  l'absence de détection : une copie sans lien est invisible pour les
  contrôles, qui ne voient que les liens déclarés.
- « Tout automatique » est faux pour les divergences : elles exigent une
  décision métier. L'automatisation porte sur l'inventaire, la reprise des
  copies fidèles et la préparation des questions.
- Juger « fidèle » est le point dangereux : un agent peut déclarer équivalente
  une copie subtilement différente. D'où une double barrière : jugement de
  l'agent et contrôle mécanique des éléments déclarés (seuils, durées, dates,
  termes signatures) ; au moindre écart, la copie est traitée comme divergente.
- Aucune fiche existante à reprendre : `features-search` ne trouve que
  `workflow/knowledge-business-rule-links` (les liens, pas la campagne).
  Fiche distincte, qui en dépend.
- Pas de lancement par `copier update` : une mise à jour de gabarit ne lance
  pas de travail d'agent. Le déclenchement automatique passe par une routine
  du projet (comme la routine bobv2) qui appelle la campagne.

## Décisions de cadrage (recommandées)

1. **Détection par signatures déclarées sur la référence**, pas par
   ressemblance libre. Une référence (fiche `reference`/`contract` ou règle
   du hub) porte une liste courte de signatures : termes et valeurs qui
   trahissent une copie (« 48 h », « bénéficiaire modifiable »). Précis,
   explicable, maîtrisé par le propriétaire de la règle. Une suggestion de
   signatures à partir du titre et des mots-clés aide à amorcer. Écarté :
   similarité textuelle automatique (bruit, non explicable, coûteuse).
2. **Inventaire en lecture seule** : `aic.sh knowledge copies <référence>`
   réutilise `docs-search.sh` sur le corps des fiches ; il exclut les fiches
   déjà liées, la référence elle-même et les fiches closes ; il donne pour
   chaque candidat le passage, les signatures trouvées et celles qui
   manquent. Fonctionne aussi pour une référence d'un dépôt voisin.
3. **Campagne par famille, conduite par un agent, tracée** : une section
   « Campagne de reprise » du guide (source unique, pas de nouvelle
   procédure recopiée). Pour chaque candidat : fidèle (jugement + contrôle
   mécanique) → renvoi + `knowledge_applies`, avant/après consignés au
   fichier de pilotage ; divergente → copie laissée, question groupée au
   fichier de pilotage ; faux positif → noté, aucune écriture. L'humain
   relit le fichier de pilotage et le delta de la campagne, pas chaque fiche.
4. **Contrôle des copies restantes** : `check-links --copies` (ou section du
   même rapport) liste les fiches qui portent une signature d'une référence
   sans lien vers elle. Informatif dans la gate ; jamais bloquant par défaut
   (faux positifs possibles). Une fiche peut déclarer qu'elle n'est pas une
   copie (exception explicite, relue en revue) pour faire taire un faux
   positif.
5. **Déclenchement** : la campagne est un geste appelable par une routine
   (une famille par passage, bornée) ; MIGRATION v1.22 décrit comment
   brancher une routine existante. La reprise des prompts de routine locaux
   reste une action du projet.

## Impacts probables

| Surface | Changement |
|---|---|
| `.ai/scripts/knowledge.sh` + miroir | commande `copies`, option de contrôle des copies |
| `.ai/scripts/docs-search.sh` | réutilisé tel quel (à vérifier : filtre par fiche et exclusions) |
| schémas (`feature.schema.json`, `knowledge.schema.json`) | champ des signatures, exception « pas une copie » |
| `.ai/workflows/business-knowledge.md` + miroir | section « Campagne de reprise », renvoi depuis « Reprise des fiches existantes » |
| `.docs/pilots/0000-template-reprise.md` + miroir | colonnes avant/après et verdict par candidat |
| `.ai/workflows/quality-gate.md`, `QUALITY_GATE.md` | ligne informative du contrôle des copies |
| skills `aic-pilot`, `aic-status` (4 copies chacun) | renvoi d'une ligne vers la campagne |
| tests | inventaire, contrôle mécanique, campagne sur corpus, parité template |
| `MIGRATION.md`, `CHANGELOG.md` | v1.22, branchement d'une routine |

Compatibilité : additif. Sans signature déclarée, rien ne change ; les
consommateurs v1.21 restent valides.

## Incertitudes

| Incertitude | Catégorie | Traitement |
|---|---|---|
| Rappel réel des signatures sur bobv2 (les 4 copies connues sont-elles toutes trouvées ?) | À valider plus tard | mesure en lecture seule avant le lot 2, réponses attendues figées avant l'essai |
| Coût de l'inventaire sur 437 fiches | Hypothèse de travail | `docs-search` est borné ; mesurer |
| Fiabilité du jugement « fidèle » par un agent | Risque accepté | double barrière + trace avant/après + relecture humaine du delta de campagne |
| Écriture dans un espace TFVC par une routine | Hors périmètre | décision du projet consommateur |

## Hors périmètre

- Trancher une divergence (toujours une décision métier).
- Lancer une campagne depuis `copier update`.
- Écrire dans un dépôt voisin.
- Similarité sémantique automatique.

## Plan en trois lots (une seule version 1.22)

1. **Inventaire** : signatures sur la référence (schémas), `knowledge copies`,
   tests sur corpus fictif ; mesure en lecture seule sur bobv2.
2. **Campagne** : section du guide, contrôle mécanique de fidélité, gabarit de
   pilotage enrichi, renvois `aic-pilot`/`aic-status` ; essai complet sur
   corpus fictif (fidèle, divergente, faux positif, dépôt voisin).
3. **Contrôle des copies restantes** : option de `check-links`, ligne de
   gate, exception « pas une copie » ; MIGRATION et CHANGELOG.

## Critères d'acceptation

- Corpus fictif : 100 % des copies connues trouvées ; aucune fiche déjà liée
  ni close proposée ; chaque faux positif explicable par une signature.
- Une copie dont un seuil diffère n'est jamais reprise automatiquement.
- Après campagne, `check-links --copies` ne signale plus que les divergences
  en attente et les faux positifs non déclarés.
- Toute reprise automatique laisse au fichier de pilotage la fiche, le texte
  avant, le renvoi après et la référence.
- Sans signature déclarée : sorties v1.21 identiques (non-régression).

## Proposition de fiche

- `workflow/knowledge-rule-copy-campaign` — « Campagne de reprise des règles
  métier recopiées dans les fiches »
- `depends_on` : `workflow/knowledge-business-rule-links`,
  `workflow/knowledge-publish-search-link`, `core/knowledge-source-contract`
- `touches` : fiche et worklog, test(s) dédiés, section du guide (partagée
  avec `knowledge-business-rule-links`) ; `touches_shared` : `knowledge.sh`
  et miroir, schémas, gabarit de pilotage.
