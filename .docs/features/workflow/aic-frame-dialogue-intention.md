---
id: aic-frame-dialogue-intention
scope: workflow
title: Dialogue de cadrage — faire dire l'intention, comparer les façons de faire, distinguer propos et propositions
keywords:
  - reformuler la demande avant de cadrer
  - question ouverte sur le pourquoi
  - anti-objectifs
  - comparer deux ou trois façons de faire
  - propos de l'utilisateur et propositions de l'agent
  - test de fin de cadrage
  - superpowers brainstorming
status: active
type: feature
description: "La procédure de cadrage fait reformuler la demande, demander le pourquoi, comparer les façons de faire et séparer ce que l'utilisateur a dit de ce que l'agent propose."
depends_on:
  - workflow/aic-frame-external-reference
touches:
  - .agents/skills/aic-frame/workflow.md
  - .claude/skills/aic-frame/workflow.md
  - template/.agents/skills/aic-frame/workflow.md.jinja
  - template/.claude/skills/aic-frame/workflow.md.jinja
  - tests/unit/test-aic-frame-dialogue-intention.sh
touches_shared:
  - CHANGELOG.md
product: {}
external_refs:
  github: "https://github.com/obra/superpowers/blob/main/skills/brainstorming/SKILL.md"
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
  step: "règles livrées ; crédit retiré du texte diffusé sur décision de l'utilisateur"
  blockers: []
  resume_hint: "Lot 2 (relecture du cadrage par un agent neuf) non commencé : à cadrer séparément."
  updated: "2026-12-07"
---

# Dialogue de cadrage — faire dire l'intention, comparer les façons de faire, distinguer propos et propositions

## Résumé

La procédure de cadrage `aic-frame` gagne huit règles de dialogue. Elles servent
à comprendre ce que l'utilisateur veut vraiment avant de planifier, et à rendre
visibles les choix que l'agent fait à sa place.

## Objectif

Avant ce lot, la procédure demandait d'« identifier le problème réel » sans dire
comment s'y prendre face à l'utilisateur. L'agent pouvait donc deviner le besoin,
proposer des choix avant d'avoir compris la raison de la demande, et présenter
ses propres compléments comme s'ils venaient de l'utilisateur. Les huit règles
donnent des gestes précis et des critères vérifiables à la place d'intentions.

## Périmètre

### Inclus

- Reformuler la demande, puis inviter à corriger.
- Demander le pourquoi par une question ouverte, sans choix proposés, en disant
  ce que la réponse changera.
- Relever les anti-objectifs : ce qui ferait de la livraison un échec même si
  elle fonctionne.
- Critère de question : ne demander que ce qui change ce qui sera construit et
  que ni la demande ni le dépôt ne tranchent.
- Comparer les façons de faire dans un message à part, pour les niveaux
  `standard` et `high`.
- Séparer ce que l'utilisateur a dit de ce que l'agent propose.
- Monter d'un niveau quand le travail grossit en cours de cadrage.
- Test de fin : un développeur compétent pourrait tirer un plan du cadrage sans
  revenir vers l'utilisateur.
- Deux cas limites : demande déjà complète, cadrage sans interlocuteur.

### Hors périmètre

- La relecture du cadrage par un agent neuf (second lot, à cadrer séparément).
- Le prototype jetable hors procédure : il contredit l'interdiction d'écrire du
  code pendant le cadrage et l'obligation de fiche.
- L'onglet de maquettes dans le navigateur : il suppose un serveur local.
- La restitution par tranches de 200 à 300 mots de la source : elle heurte la
  règle contre les récapitulatifs répétés.

## Invariants

- Les quatre copies de la procédure restent alignées : Claude et Codex
  identiques, modèle et dépôt identiques aux chemins variables près.
- Une seule question à la fois, terminée par le modèle conseillé pour la suite
  (`.ai/agent/response-style.md`).
- Pas de code dans le cadrage, pas de fiche sans confirmation humaine.
- Les phrases déjà vérifiées par les tests existants restent présentes.

## Décisions

- **Adapter plutôt qu'installer superpowers à côté** : sa compétence de cadrage
  impose d'enchaîner sur sa propre compétence de plan et écrit dans son propre
  dossier, ce qui contournerait les fiches et les contrôles d'ai_context.
- **Adapter plutôt que traduire mot à mot** : les exemples et le rythme de
  restitution de la source ne sont pas repris.
- **Comparaison des façons de faire limitée aux niveaux `standard` et `high`**,
  et seulement quand la suite est une construction : un cadrage `low` ou une
  suite documentaire n'a pas d'alternatives à comparer.
- **Pas de crédit dans le texte diffusé** (décision de l'utilisateur,
  2026-12-07) : les règles s'inspirent de la source sans en copier le texte.
  La ligne de crédit en fin de procédure et le fichier d'avis de tiers, posés
  à la création du lot, sont retirés. Risque accepté par l'utilisateur : si l'adaptation était
  jugée une reprise substantielle, l'avis de licence manquerait dans le modèle
  diffusé. La provenance reste consignée dans cette fiche et dans son journal,
  qui ne sont pas diffusés aux projets installés.
- **Le critère de question prime sur la question du pourquoi** (relecture du
  2026-12-07) : une raison devinable se demande quand même, sauf si la réponse
  ne changerait rien à ce qui sera construit. Sans cela, les deux règles
  donnaient des ordres contraires.
- **La demande déjà complète prime sur la reformulation en attente et sur le
  message à part** (finition du 2026-12-07, accord de l'utilisateur) : la
  reformulation et les façons de faire restent, mais dans le même message que
  le cadrage, sans échange supplémentaire.
- Aucun utilitaire créé ni étendu : le lot ne touche que du texte et un test.

## Comportement attendu

Lors d'un cadrage, l'agent redit la demande avec ses propres mots et invite à
corriger. Si la raison de la demande n'a pas été dite, il la demande par une
question ouverte. Il ne pose une question que si la réponse change ce qui sera
construit ; ce critère vaut aussi pour la question du pourquoi. Avant le plan, il présente deux ou trois façons de faire avec leur
coût et en recommande une. Dans sa restitution, il sépare ce que l'utilisateur a
dit de ce qu'il a complété lui-même.

Si tout est déjà dans la demande, l'agent n'ouvre pas de dialogue : il place sa
reformulation en tête du cadrage sans attendre de correction et présente les
façons de faire dans le même message. S'il n'a pas
d'interlocuteur, il écrit sa question comme une incertitude classée au lieu de
l'attendre ; au niveau `low`, qui n'a pas ce classement, il la marque `À valider`.

Conséquence assumée : un cadrage `standard` ou `high` peut prendre un ou deux
échanges de plus qu'avant.

## Contrats

- Procédure : `.claude/skills/aic-frame/workflow.md` et ses trois copies.
- Les huit règles sont vérifiées par leur formulation dans
  `tests/unit/test-aic-frame-dialogue-intention.sh`.

## Validation

- `bash tests/unit/test-aic-frame-dialogue-intention.sh` : les huit règles et les
  deux cas limites figurent dans les quatre copies.
- `bash tests/unit/test-context-retrieval-guidance.sh` et
  `bash tests/unit/test-business-knowledge-pointers.sh` : les phrases déjà
  vérifiées restent présentes, copies Claude et Codex identiques.
- `bash .ai/scripts/check-skills-parity.sh` et
  `bash .ai/scripts/check-dogfood-drift.sh`.

## Risques

- Risques connus : la procédure s'allonge de quinze lignes, relues à chaque
  cadrage.
- Décisions ouvertes : aucune. La question de l'avis de licence dans les projets
  installés est tranchée par la décision « Pas de crédit dans le texte diffusé » ;
  elle n'a pas reçu de validation juridique.
- Points à revalider : effet réel sur la qualité des cadrages, non mesuré.

## Cross-refs

- `workflow/aic-frame-external-reference` : fiche qui a posé les étapes, les
  niveaux et l'artefact durable que ce lot complète sans les modifier.

## Historique / décisions

- 2026-12-06 : création après comparaison avec la compétence `brainstorming` de
  superpowers (version 7.0.2, licence MIT). Lot 1 sur deux.
- 2026-12-07 : l'utilisateur décide de retirer le crédit du texte diffusé (ligne de fin de procédure, fichier d'avis de tiers, journal des versions). Voir la section Décisions.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `.agents/skills/aic-frame/workflow.md`, `.claude/skills/aic-frame/workflow.md`. Comportement propre à cette fiche inchangé.
