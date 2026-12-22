---
decision: sha256:8d9925d64c0a0af48e04d508797acc328d875998a15b4521369048075e42bc82
decision_ref: .docs/frames/2026-12-20-barriere-obligatoire-au-commit.md#D1
reviewer: codex
verdict: défavorable
source: adverse-review
mode: decision
crossed: yes
model: gpt-5.6-sol
effort: high
duration_s: 73
---
## Objection

Contexte chargé : décision D1, contrat des blocages et mécanisme de preuve de relecture ; aucun sous-agent.

La recommandation A repose sur un fait faux : ranger une preuve dans une fiche ne garantit pas que cette fiche « possède » le changement. Sans fiche indiquée, le contrôle cherche dans tous les dossiers et retient la première preuve portant l’empreinte exacte ; il ne vérifie aucun lien entre son dossier et les fichiers modifiés (`.ai/scripts/check-review-evidence.sh:50`, `.ai/scripts/check-review-evidence.sh:232-261`). Il précise même qu’il ne juge pas la justesse de la relecture (`.ai/scripts/check-review-evidence.sh:36-38`).

Les chiffres 90 sur 216 et 5 sur 216 restent une hypothèse : leurs données sont hors dépôt et aucun nouveau rejeu n’a été effectué (`.docs/frames/2026-12-20-barriere-obligatoire-au-commit.md:40-45`, `.docs/frames/2026-12-20-barriere-obligatoire-au-commit.md:405-408`).

Enfin, dire que C « ne change rien à aujourd’hui » est faux. Le commit ne signale actuellement que l’absence de relecture (`.githooks/commit-msg:7-20`). Les blocages ne sont affichés que pour les fiches ou journaux eux-mêmes indexés (`.ai/scripts/aic.sh:819-833`). Les afficher pour toutes les fiches liées aux fichiers apporterait donc déjà une couverture nouvelle.

## Coût si la décision est fausse

A crée une barrière facile à contourner : déposer la même preuve dans une autre fiche déplace le blocage contrôlé. Elle peut aussi refuser un commit à cause d’un blocage d’avancement sans rapport avec le contenu exact. Le dépôt décrit ces blocages comme une liste courte destinée à la reprise de la fiche, pas comme des interdictions de commit (`.docs/FEATURE_TEMPLATE.md:50`, `.docs/FEATURE_TEMPLATE.md:212`). Le résultat serait à la fois de faux refus et une fausse assurance.

## Meilleur argument contre la recommandation

L’option absente est de séparer les blocages d’avancement des blocages explicites de livraison. Seuls ces derniers pourraient refuser, avec un lien vérifiable vers le changement ; les autres seraient signalés. Tant que ce contrat n’existe pas, C est la solution transitoire la moins chère et la seule qui respecte « bloquer si c’est sûr ».

Sources : fichiers cités ; commandes de lecture `git status --short`, `rg`, `nl -ba` et `sed`. Lecture terminée, sans modification ni test.

VERDICT: défavorable