---
id: decision-trace-format
scope: workflow
title: Format imposé des décisions prises par l'agent — décision, raison, coût si elle est fausse
keywords:
  - décision prise sans l'utilisateur
  - raison et coût si la décision est fausse
  - ambiguïté levée, écart au plan, option écartée
  - ligne Décision du journal de bord
  - annonce dans la réponse du tour
  - superpowers executing-plans ruling
status: active
type: feature
description: "Une décision que l'agent prend sans l'utilisateur s'écrit sous une forme imposée, dans la réponse du tour et dans le journal de bord de la fiche."
depends_on: []
touches:
  - tests/unit/test-decision-trace-format.sh
touches_shared:
  - .ai/workflows/feature-update.md
  - template/.ai/workflows/feature-update.md.jinja
  - .ai/workflows/document-feature.md
  - template/.ai/workflows/document-feature.md.jinja
  - .ai/agent/initiative-contract.md
  - template/.ai/agent/initiative-contract.md.jinja
  - CHANGELOG.md
product: {}
external_refs:
  github: "https://github.com/obra/superpowers/blob/main/skills/executing-plans/SKILL.md"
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
  phase: review
  step: "format livré ; crédit retiré du texte diffusé sur décision de l'utilisateur"
  blockers: []
  resume_hint: "Livré sur la branche de travail ; reste à observer le respect de la forme par les agents."
  updated: "2026-12-07"
---

# Format imposé des décisions prises par l'agent — décision, raison, coût si elle est fausse

## Résumé

Quand l'agent tranche sans l'utilisateur, il l'écrit sous une forme unique :
« Décision : ce qui est décidé — la raison — le coût si elle est fausse ». La
ligne figure dans sa réponse du tour et dans le journal de bord de la fiche.

## Objectif

Avant ce lot, le modèle d'entrée du journal de bord prévoyait une ligne libre
« décision prise, si relevant ». Rien n'obligeait à donner la raison, ni à dire
ce que la décision coûterait si elle se révélait fausse. Rien n'obligeait non
plus à la dire à l'utilisateur au moment où elle était prise. Une décision de
l'agent pouvait donc rester invisible, ou visible sans que l'on sache quoi
revérifier en priorité. La forme imposée rend chaque décision lisible et
classable par son risque.

## Périmètre

### Inclus

- La ligne « Décision : » du modèle d'entrée du journal de bord, avec ses trois
  parties obligatoires.
- Les cas visés : ambiguïté levée, écart au plan, option écartée.
- Le même format dans le modèle d'entrée de la procédure de documentation de
  fiche, qui portait une seconde ligne de décision libre.
- Le report dans la section Décisions de la fiche quand la décision engage
  durablement la fonctionnalité.
- L'annonce de la décision dans la réponse du tour où elle est prise.

### Hors périmètre

- Une ligne d'achèvement écrite par un script seulement quand les tests
  passent : idée distincte, non retenue dans ce lot.
- Un contrôle automatique des journaux de bord existants : les anciennes
  entrées restent telles quelles.
- Un registre de décisions séparé des fiches : la fiche et son journal restent
  le seul endroit.

## Invariants

- Le journal de bord reste en ajout seul.
- La copie du dépôt et la copie du modèle diffusé restent identiques, au nom du
  projet et au dossier des fiches près.
- Les décisions qui demandent un accord (plusieurs scopes, suppression, contrat
  public) restent soumises à « Proposer puis attendre confirmation » : la forme
  imposée ne remplace pas l'accord.

## Décisions

- **Annonce et trace** (approche B retenue par l'utilisateur) : la décision est
  dite dans la réponse du tour et écrite dans le journal, pas seulement écrite.
  Une décision seulement écrite n'est lue que par celui qui ouvre le journal.
- **Trois parties obligatoires** : sans le coût si la décision est fausse, le
  lecteur ne sait pas quelles décisions revérifier d'abord.
- **Règle d'annonce dans le contrat d'initiative**, à côté de la règle sur les
  écarts entre une règle et une instruction : c'est là que l'agent lit ce qu'il
  peut faire sans confirmation.
- **Ligne omise quand il n'y a pas de décision** : proposition de l'agent, pour
  éviter une ligne vide dans chaque entrée.
- **Fichiers modifiés déclarés comme surfaces partagées** : les deux procédures
  appartiennent déjà à `workflow/intentional-skills` (et, pour la documentation
  de fiche, à `workflow/feature-id-naming-guard`) ; le contrat d'initiative
  appartient à `workflow/agent-behavior`.
- **Sans fiche couvrante, annonce seule** (relecture du 2026-12-07) : la ligne
  reste dans la réponse du tour ; aucune fiche n'est créée pour l'accueillir.
- **Un seul format dans tout le dépôt** (relecture du 2026-12-07) : la procédure
  de documentation de fiche gardait une ligne « Décision » libre et obligatoire ;
  elle est alignée.
- **Pas de crédit dans le texte diffusé** (décision de l'utilisateur,
  2026-12-07) : les règles s'inspirent de la source sans en copier le texte.
  Le fichier d'avis de tiers, complété à la création du lot, est retiré. Risque accepté par l'utilisateur : si l'adaptation était
  jugée une reprise substantielle, l'avis de licence manquerait dans le modèle
  diffusé. La provenance reste consignée dans cette fiche et dans son journal,
  qui ne sont pas diffusés aux projets installés.
- Aucun utilitaire créé ni étendu : le lot ne touche que du texte et un test.

## Comportement attendu

Quand l'agent lève seul une ambiguïté, s'écarte du plan ou écarte une option, il
écrit dans sa réponse une ligne « Décision : ce qui est décidé — la raison — le
coût si elle est fausse ». Il ajoute la même ligne à l'entrée du journal de bord
de la fiche. Si la décision engage durablement la fonctionnalité, il la reporte
aussi dans la section Décisions de la fiche.

Une entrée de journal sans décision ne porte pas cette ligne. Quand aucune fiche
ne couvre le travail, la ligne figure seulement dans la réponse du tour.

## Contrats

- Modèle d'entrée du journal de bord : `.ai/workflows/feature-update.md`,
  Phase 3, et sa copie sous `template/`.
- Règle d'annonce : `.ai/agent/initiative-contract.md`, section « Décision prise
  sans l'utilisateur », et sa copie sous `template/`.
- Second modèle d'entrée aligné : `.ai/workflows/document-feature.md`, Phase 3,
  et sa copie sous `template/`.
- Formulations vérifiées par `tests/unit/test-decision-trace-format.sh`.

## Validation

- `bash tests/unit/test-decision-trace-format.sh` : le format figure dans les
  six fichiers (trois dans le dépôt, trois dans le modèle) ; la règle d'annonce,
  dans les deux copies du contrat d'initiative.
- `bash tests/unit/test-task-completion-states.sh` et
  `bash tests/unit/test-business-knowledge-pointers.sh` : les phrases déjà
  vérifiées dans ces deux procédures restent présentes.
- `bash .ai/scripts/check-dogfood-drift.sh`.

## Risques

- Risques connus : une ligne « Décision : » écrite par habitude pour des choix
  sans enjeu alourdirait les réponses ; les trois cas visés bornent l'usage.
- Décisions ouvertes : aucune.
- Points à revalider : respect réel de la forme par les agents, non mesuré ;
  aucun contrôle automatique ne le vérifie.

## Cross-refs

- `workflow/agent-behavior` : fiche du contrat d'initiative, qui reçoit la règle
  d'annonce.
- `workflow/intentional-skills` : fiche de la procédure de mise à jour de fiche,
  qui reçoit le format.
- `workflow/aic-frame-dialogue-intention` : premier lot repris de superpowers.

## Historique / décisions

- 2026-12-07 : création après comparaison avec la ligne `Ruling:` de la
  compétence `executing-plans` de superpowers (version 7.0.2, licence MIT).
- 2026-12-07 : l'utilisateur décide de retirer le crédit du texte diffusé (fichier d'avis de tiers, journal des versions). Voir la section Décisions.

- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le journal garde aussi les décisions numérotées retirées d'une fiche à sa clôture (entrée « Décisions retirées de la fiche ») ; ce n'est pas un registre séparé, la ligne « Décision » reste la forme des décisions de l'agent.
