# Questionnaire aux développeurs — brouillon du 17 octobre 2026

**Brouillon à valider par le mainteneur avant envoi ; Claude ne contacte
personne.** Ce questionnaire complète les mesures de la reprise
([registre](2026-10-17-reprise-excellence.md)) : la mesure d'usage réel ne lit
que les transcriptions d'une seule machine et ne dit rien de l'expérience des
développeurs, ni de leur maîtrise de ce que fait l'agent.

## Texte à envoyer

> Bonjour,
>
> Nous améliorons AI Context et nous voulons partir de votre usage réel, pas
> de nos hypothèses. Cinq questions, cinq minutes environ. Des réponses courtes
> suffisent ; un exemple concret vaut mieux qu'une appréciation générale. Vous
> pouvez répondre sans donner votre nom.
>
> 1. **Surprise.** Ces dernières semaines, qu'est-ce que l'agent a fait qui vous
>    a surpris : un fichier modifié sans que vous l'ayez demandé, un contrôle
>    lancé, un commit refusé, autre chose ?
> 2. **Lenteur.** Qu'est-ce qui vous ralentit le plus quand vous travaillez avec
>    AI Context ? Si possible, une situation précise.
> 3. **Contournement.** Y a-t-il des règles ou des étapes que vous contournez ou
>    que vous sautez ? Lesquelles, pourquoi, et qu'est-ce que cela a changé :
>    rien de visible, ou un problème ensuite (erreur, régression, perte de temps) ?
> 4. **Aide réelle.** Dans quelle situation AI Context vous a-t-il vraiment aidé :
>    retrouver une décision, reprendre un travail interrompu, éviter une erreur ?
>    Décrivez la tâche, sans nom de personne.
> 5. **Maîtrise.** Qu'est-ce que vous ne comprenez pas dans ce que fait AI Context,
>    ou que vous aimeriez contrôler vous-même ?
>
> Merci !

## Usage prévu des réponses

| Question | Ce qu'elle alimente |
|---|---|
| 1 Surprise | Visibilité des écritures automatiques (lot O4) et critère « visible du développeur » de la grille de tri |
| 2 Lenteur | Priorité de la phase B (allègement de la validation des modifications), à croiser avec la mesure par tâche |
| 3 Contournement | Règles à examiner : contournée sans conséquence signalée, candidate à l'allègement ; contournée avec un problème signalé ensuite, besoin de garde-fou |
| 4 Aide réelle | Types de situations où AI Context aide ; ils orientent la famille F5 du benchmark de valeur propre (cadrage sur la branche locale `claude/benchmark-valeur-propre`, non intégré), dont les tâches précises seront choisies à part avec le mainteneur |
| 5 Maîtrise | Documentation et messages à clarifier |

## Règles de traitement

- **Stockage** : les réponses brutes restent hors du dépôt, chez le mainteneur
  seul, et sont supprimées dès la consolidation faite (au plus tard un mois après
  la clôture du questionnaire).
- **Consolidation** : on ne consigne que des regroupements (thème, nombre de
  réponses qui le citent, exemple reformulé). Avant de consigner un exemple, on
  retire ou généralise tout ce qui désigne une personne, un dépôt, une date ou un
  incident unique ; un exemple qui reste reconnaissable dans une petite équipe
  n'est pas consigné.
- **Poids** : les réponses étant anonymes, on ne sait pas combien de personnes
  citent un thème. Un thème cité par plusieurs réponses est donc un signal à
  confirmer (mesure d'usage, journaux, échange avec l'équipe) avant de changer
  une priorité ; il ne la change jamais seul.
- **Aucune donnée nominative** : le questionnaire ne demande ni nom, ni dépôt, ni
  date ; le choix des tâches à rejouer dans le benchmark se fait à part, avec le
  mainteneur, hors de ce questionnaire.

## À décider avant envoi

- **Canal** : un formulaire qui n'enregistre pas l'identité, ou un envoi nominatif
  (courriel, messagerie). Dans le second cas, les réponses ne sont pas anonymes et
  le texte ne doit plus le promettre.
- **Notice aux répondants** : ajouter au texte envoyé qui lit les réponses (le
  mainteneur seul), la date de clôture, et la date de suppression des réponses
  brutes (au plus tard un mois après la clôture).
