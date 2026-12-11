# Autopilote — arbitrage par débat

L'humain ne tranche pas pendant la mission. Un débat contradictoire prend sa place pour **choisir**, jamais pour **valider** : la décision est inscrite, réversible, et soumise à l'humain dans le bilan.

## 1. Classer la décision

Trois questions, dans cet ordre :

1. Touche-t-elle à ce que `garde-fous.md`, § 2, réserve à l'humain, sort-elle du mandat, ou serait-elle impossible à défaire par un simple changement dans le dépôt (elle engage un tiers, détruit une information, ou produit un effet hors du dépôt) ? Si oui : niveau 3.
2. Engage-t-elle au-delà de la tâche en cours (contrat partagé, données, interface publique, dépendance nouvelle, règle métier, architecture) et coûterait-elle plus d'une journée de travail d'agent à défaire ? Si oui : niveau 2.
3. Existe-t-il au moins deux options sérieuses dont le choix change le résultat ? Si oui : niveau 1. Sinon : niveau 0.

| Niveau | Nature | Qui tranche | Trace |
|---|---|---|---|
| 0 | Local, réversible, une seule option sérieuse | L'agent, seul | Une ligne dans son compte rendu |
| 1 | Structurant, réversible | Débat court : deux avocats, un juge, un tour | Six lignes et un dossier de débat |
| 2 | Structurant, coûteux à défaire | Débat complet : trois positions, une réplique, un juge et un contre-juge | Six lignes, dossier de débat, marque « à valider en priorité » |
| 3 | Irréversible, ou hors mandat | Personne dans la mission | Recommandation préparée, file de l'humain |

En cas de doute entre deux niveaux, le plus haut s'applique. Le juge contrôle d'abord le classement et la liste des options : s'il trouve le niveau trop bas, il le relève, et un niveau 3 arrête le débat ; il peut ajouter une option oubliée. Aucun débat, quel qu'en soit le résultat, n'autorise un acte de niveau 3.

Dans un lot de chantier, le classement de `.ai/workflows/dev-chantier.md` s'applique seul ; un choix de niveau 2 qui y apparaît est en plus signalé à l'orchestrateur.

## 2. Les rôles

| Rôle | Fait | Ne fait pas |
|---|---|---|
| Greffier (celui qui porte la question) | Prépare le dossier, lance les agents, inscrit la décision | Ne plaide pas, ne juge pas, ne dit pas sa préférence |
| Avocat | Défend la position qu'on lui attribue, du mieux possible | Ne choisit pas sa position, ne voit pas l'ouverture des autres |
| Juge | Tranche selon la grille | N'a ni plaidé, ni préparé le dossier, ni construit ce qui est jugé |
| Contre-juge (niveau 2) | Tranche de son côté, sans connaître le premier verdict | Idem |

Tous sont des agents à contexte neuf. Le juge tourne un barreau au-dessus des avocats (`delegation.md`, § 4). Un autre fournisseur de modèles n'est employé que sur accord exprès (`garde-fous.md`, § 3).

## 3. Le déroulé

1. **Dossier** (quarante lignes au plus, `modeles.md`) : la question en une phrase ; l'objectif du mandat, mot pour mot ; les faits, chacun avec sa source ; les options, deux au moins, dont « ne rien faire ou reporter » au niveau 2 ; ce qu'on ne sait pas.
2. **Ouvertures**, en parallèle. Chaque avocat rend : sa position, trois arguments au plus avec leur preuve, les faiblesses de sa propre position, ce qui le ferait changer d'avis. Un avocat peut contester le dossier (fait faux, option oubliée) : le juge statue d'abord sur ce point.
3. **Répliques** (niveau 2 seulement) : chaque avocat lit les ouvertures des autres et répond une fois.
4. **Verdict** (quinze lignes au plus). Le juge reçoit les positions sous les étiquettes A, B, C, sans savoir quel agent ni quel modèle les a écrites. Il rend : la note de chaque option sur la grille, l'option retenue, la meilleure objection restante, les conditions qui feraient rouvrir la décision, et sa confiance (forte, moyenne, faible).
5. **Inscription** : la décision en six lignes, plus le dossier de débat complet, envoyés à l'orchestrateur qui les range dans `debats/`.

Le juge peut, une fois par débat, ordonner une **preuve d'abord** : une mesure ou un essai borné, confié à un seul agent court, dont le résultat s'ajoute au dossier avant le verdict.

Le juge refuse un **faux débat** (une seule option sérieuse, ou des options qui ne diffèrent pas dans leurs effets) : la décision redescend au niveau 0.

## 4. La grille du juge

| Critère | Question |
|---|---|
| Garde-fous | L'option en enfreint-elle un ? Si oui, elle est éliminée, sans note. |
| Objectif | Sert-elle l'objectif du mandat, mot pour mot ? |
| Réversibilité | Que coûte-t-il de la défaire, et qui peut le faire ? |
| Risque | Que se passe-t-il si elle est fausse, et qui le subit ? |
| Preuve | Ses arguments reposent-ils sur des faits vérifiés ou sur des hypothèses ? |
| Coût | En lancements, en délai, en entretien futur. |
| Simplicité | Est-ce le chemin le plus court qui tient ? |

À notes proches, l'option la plus réversible l'emporte. Une confiance faible est dite, jamais maquillée.

## 5. Sans accord

Il n'y a pas d'accord quand le juge se dit incapable de trancher, ou quand juge et contre-juge retiennent des options différentes.

1. Un second débat, une seule fois, avec un dossier neuf qui cite le premier, ses verdicts et ce qui a manqué.
2. Toujours sans accord : l'option la plus réversible est retenue et marquée **fragile**. Elle passe en tête des décisions à valider et déclenche une revue de cap.

Aucun agent n'inscrit d'arbitrage au nom de l'humain pour sortir d'un désaccord.

## 6. La décision inscrite

Six lignes, dans cet ordre et avec ces intitulés, qui sont ceux du cadre :

```
- La question :
- Le choix retenu :
- Pourquoi :
- L'option écartée :
- Si vous refusez :
- Où le voir :
```

« Si vous refusez » dit ce que l'humain devra défaire, et ce que cela coûte. « Où le voir » pointe le dossier de débat et le fichier, le commit ou la PR concernés. Le désaccord restant et les conditions de réouverture figurent dans le dossier de débat.

## 7. Règle métier décidée par débat

Une règle métier que seul l'humain devrait fixer (un seuil, un critère, une limite) passe par un débat de niveau 2, qui en donne une proposition. Sa référence reste `accuracy: to_validate` : la mission ne la dit jamais validée.

Par défaut, le code qui dépend de cette règle n'est pas écrit : le cadre veut une règle validée avant son code (`.ai/workflows/business-knowledge.md`). Seul l'accord « règles métier déléguées » (`garde-fous.md`, § 3) permet de coder dessus ; chaque lot concerné le signale alors avant fusion, et rien d'irréversible ne s'appuie sur la règle (`garde-fous.md`, § 4).

## 8. Cockpit de débat du cadre

Si un cockpit AI Debate est configuré (`debate.cockpit_path`), il peut porter le débat (`new`, `run`, `status`). Hypothèse : son emploi hors d'un lot n'est pas éprouvé. La commande `arbitrate`, qui inscrit un arbitrage humain, reste interdite.
