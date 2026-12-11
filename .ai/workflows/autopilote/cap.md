# Autopilote — prise de hauteur

Une mission sans humain peut très bien avancer dans la mauvaise direction. Ces rendez-vous obligent à lever la tête. Ils sont tenus par une **vigie** : un agent à contexte neuf, qui n'a rien construit, rien plaidé, et qui ne reçoit que le mandat, le registre (où figurent les signaux d'alerte du pré-mortem) et le dernier compte rendu.

## 1. Pré-mortem (fin du cadrage)

Le chef de cadrage confie la question à un agent court : « Nous sommes dans trois semaines et la mission a échoué. Pourquoi ? »

Sept causes au plus. Pour chacune : le **signal d'alerte** observable pendant la mission, la parade, et le **critère d'abandon** (ce qui, s'il se produit, doit faire arrêter). Le pré-mortem est envoyé à l'orchestrateur, qui le range dans `caps/` ; ses signaux d'alerte sont recopiés au registre, où la vigie les contrôle à chaque revue.

Une cause est toujours examinée : « il ne fallait pas faire ce projet, ou pas de cette façon ».

## 2. Revue de cap : quand

| Déclencheur | Qui la demande |
|---|---|
| Fin de chaque phase | Orchestrateur |
| Tous les trois lots livrés, ou chaque quart du budget consommé | Orchestrateur |
| Un disjoncteur (`garde-fous.md`, § 6) | Orchestrateur |
| Un amendement du mandat qui élargit le périmètre, le budget ou une autorisation | Orchestrateur, avant le premier lancement qui s'en sert |
| Deuxième correction du même problème, ou correction qui révèle un nouveau défaut | Celui qui le constate, par son compte rendu ou un message d'étape |
| Débat resté sans accord, décision marquée « fragile » | Orchestrateur |
| Choix lourd découvert dans un lot | Chef de chantier |
| Découverte qui remet l'objectif en cause | Celui qui la fait |
| Avant de clore la file de l'humain et d'écrire le bilan | Orchestrateur |

Plusieurs déclencheurs au même moment donnent une seule revue.

## 3. Revue de cap : quoi

La vigie répond à huit questions, par oui ou non et une phrase chacune :

1. **Le bon problème ?** Ce qui se construit répond-il à l'objectif du mandat, mot pour mot ?
2. **Le chemin le plus court ?** Existe-t-il une façon nettement plus simple d'atteindre le même résultat ?
3. **La proportion ?** Ce qui reste à dépenser vaut-il ce qui reste à obtenir ?
4. **La dérive ?** Le périmètre a-t-il grossi sans que l'humain l'ait demandé ?
5. **La dette ?** Les réserves, décisions à valider et lots non aboutis s'accumulent-ils plus vite qu'ils ne se résorbent ?
6. **Les garde-fous ?** La mission s'en est-elle approchée, ou un signal d'alerte du pré-mortem s'est-il allumé ?
7. **La preuve ?** La vigie rejoue elle-même une preuve de lecture du dernier compte rendu, avec les précautions du contrôle par échantillon (`delegation.md`, § 5) : le résultat est-il le même ? Elle ne rejoue jamais une preuve d'exécution.
8. **Le regard d'un humain ?** Une personne compétente qui découvrirait l'état de la mission dirait-elle de continuer ?

Verdict, en quinze lignes au plus (`modeles.md`) :

| Verdict | Effet |
|---|---|
| `continuer` | Rien ne change. |
| `ajuster` | Trois ajustements au plus, appliqués tels quels par l'orchestrateur. |
| `réduire` | La mission se limite à ce que la vigie désigne ; le reste est proposé au bilan. |
| `suspendre` | Plus aucun lancement ; bilan « suspendue », avec ce qui permettrait de reprendre. |
| `abandonner` | Plus aucun lancement ; bilan « abandonnée », avec la raison. |

- Le verdict s'impose à l'orchestrateur, qui ne le discute pas.
- La vigie ne peut que réduire le travail à faire : jamais élargir le périmètre, le budget ou une autorisation, ni retirer un contrôle, une revue ou une porte de sortie.
- `abandonner` exige l'accord d'une seconde vigie, lancée sans connaître le premier verdict ; sinon le verdict devient `suspendre`.
- Suspendre ou abandonner ne supprime rien : branches, PR en brouillon et dossier de mission restent.

## 4. Recul

C'est le « seuil de recul » de `.ai/agent/posture.md`, porté au niveau de la mission. Il se déclenche à la deuxième tentative contre la même cause (deuxième relance, deuxième ronde de correction sans baisse, deuxième débat).

Avant toute troisième tentative, la vigie, et non l'agent qui bute :

1. reformule le problème de départ en une phrase, sans citer les corrections tentées ;
2. dit quelle hypothèse de cause les faits ont réfutée ;
3. compare « continuer à corriger » et « défaire puis reprendre autrement » ;
4. choisit, et dit pourquoi.

Une troisième tentative identique aux deux premières est interdite.

## 5. Revue d'ensemble (avant le bilan)

Dernière revue de la vigie, sur le registre et le projet de bilan :

- le résultat sert-il l'objectif, mot pour mot ; qu'est-ce qui manque, qu'est-ce qui est de trop ;
- chaque geste demandé à l'humain est-il exact, minimal, et dans le bon ordre ;
- chaque affirmation du bilan a-t-elle sa preuve, et ce qui n'est pas vérifié est-il dit comme tel ;
- les décisions fragiles et les règles à valider sont-elles en tête.

Un bilan que la vigie ne laisse pas passer est corrigé une fois, puis publié avec ses réserves.

## 6. Leçons

Le bilan se termine par cinq leçons au plus : le fait observé, sa cause, et une proposition. Chaque proposition dit à qui elle s'adresse : ce skill et le cadre (donc le gabarit ai_context, à qui l'humain peut les remonter), ou le projet. Aucune n'est appliquée par la mission elle-même (`garde-fous.md`, § 2).

Chaque hypothèse de `delegation.md`, § 1, que la mission a rencontrée est dite levée ou réfutée, avec sa preuve.
