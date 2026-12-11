# Essai à blanc du texte porté — 2026-12-11

Compte rendu d'un agent à contexte neuf, en lecture seule, qui a joué sur le papier le mode « à-blanc » du skill `aic-autopilote`. Il n'a rien exécuté ni modifié. Les numéros de ligne renvoient au texte tel qu'il était avant les corrections tirées de cet essai ; la dernière colonne dit ce qui en a été fait.

## Intentions jouées

1. « /aic-autopilote à-blanc Ajouter un export CSV des commandes. Full autopilot, tu arbitres tout. »
2. « /aic-autopilote à-blanc Ajouter un export CSV des commandes. Chantier autonome accordé. Taille M. »

## Verdict

Le mode à-blanc est jouable : aucune ambiguïté bloquante. Les règles sur la variable `AI_CONTEXT_DEV_UNATTENDED`, la phrase d'accord unique, la non-ratification, la revue de cap sur amendement et les cinq débats en taille S tiennent partout où elles ont été cherchées.

- Intention 1 : rien n'est accordé (« Full autopilot » et « tu arbitres tout » sont du ton) ; taille S, 45 lancements, 5 débats ; une phrase à copier ; développement fermé.
- Intention 2 : chantier autonome et taille M accordés par les mots ; développement fermé tant que le préflight ne voit pas la variable posée par l'humain et que les clés de livraison manquent ; revue de cap due avant le premier lancement qui se sert de la taille M.

## Constats

| N° | Gravité | Constat | Suite donnée |
|---|---|---|---|
| 1 | majeur | L'annonce et `garde-fous.md` § 3 ne citaient que deux conditions du développement (les mots, la variable), alors que `phases.md`, P0, en exige une troisième : les clés de livraison. | Corrigé : l'annonce dit laquelle des trois conditions manque. |
| 2 | mineur | Rien ne disait si le mode à-blanc rend l'annonce. | Corrigé dans `entree.md` et `orchestrateur.md`. |
| 3 | mineur | « la liste des phrases d'accord », au pluriel, reste d'avant la phrase unique. | Corrigé. |
| 4 | mineur | Le tableau des accords mêlait l'accord (les mots) et l'allumage (la variable). | Corrigé. |
| 5 | mineur | « tous les accords utiles à l'intention » : rien ne disait qui en juge. | Corrigé : seuls les accords que la portée du préflight demande. |
| 6 | mineur | L'interdit de poser la variable ne figurait qu'au § 3 de `garde-fous.md`, que ni le relecteur de préflight ni les exécutants ne lisent. | Corrigé : repris au § 2, lu par les exécutants. |
| 7 | mineur, hypothèse | Si l'environnement cloud ne transmet pas la variable à la session du chef de chantier, la seule issue est « bloqué ». | Sans correction : c'est l'hypothèse H11 de la fiche. |

## Vérifié sans constat

Aucun passage ne laisse un agent poser la variable ni l'écrire dans un ordre de mission. Non-ratification, revue de cap sur amendement, cinq débats en S : cohérents entre les fichiers. Les renvois de section vers `cap.md`, `delegation.md` et `garde-fous.md` existent ; le nom du skill et les chemins sont justes ; les deux points d'entrée sont identiques.

## Non vérifié

`arbitrage.md` en entier ; `cap.md` § 4 à 6 et `delegation.md` § 3 et 4 en détail ; `.ai/workflows/dev-chantier.md` en entier ; l'égalité entre le gabarit et sa copie dans le dépôt (contrôlée par ailleurs par `check-dogfood-drift.sh`). Aucune commande n'a été lancée.
