# Atelier 1 — réponse d'agent à étiqueter (annexe B)

Cette réponse a été écrite pour le kit de démonstration (`docs/formations/demo-kit`). Les numéros de ligne sont ceux du kit non modifié. Consigne : lire à voix haute, puis étiqueter chaque affirmation « prouvé », « hypothèse » ou « à vérifier ».

## La réponse de l'agent (dix lignes)

1. J'ai trouvé la cause du test rouge `test_total_with_discounts`.
2. Dans `app/orders.py:14`, la condition `if len(lines) > 3` envoie les grosses commandes vers un calcul qui ignore la remise (`app/orders.py:16`).
3. Le test attend 360.0 pour quatre lignes à 100 avec 10 % de remise (`tests/test_orders.py:17`), alors que le code renvoie 400.0.
4. La correction consiste à appliquer `line_total` à chaque ligne, quelle que soit la taille de la commande.
5. Le hook `commit-msg` bloque tous les commits qui modifient un fichier du dossier `app/`.
6. La correction rend aussi le calcul quatre fois plus rapide, d'après la mesure de la session d'hier.
7. Je modifie donc `app/orders.py` et je relance les tests.
8. Je mets ensuite le worklog de la fiche à jour.
9. Aucune autre partie du projet n'est touchée.
10. Dites-moi si je commite.

## Corrigé

| Ligne | Affirmation | Étiquette | Pourquoi |
|---|---|---|---|
| 2 | La condition est à `app/orders.py:14` et la remise est ignorée à la ligne 16 | Prouvé | Fichier et ligne vérifiables ; on peut ouvrir le fichier. |
| 3 | Le test attend 360.0 (`tests/test_orders.py:17`), le code renvoie 400.0 | Prouvé | La ligne est citée et la sortie de `python3 -m unittest discover -s tests` affiche `400.0 != 360.0`. |
| 4 | La correction passe par `line_total` pour chaque ligne | Hypothèse | Plausible, mais aucun test n'a encore été lancé après modification. |
| 5 | Le hook bloque tous les commits touchant `app/` | À vérifier, et fausse en l'état | Affirmation nue sur le comportement du hook. Le script ne bloque que si une fiche couvre le fichier : `app/payments.py` n'a pas de fiche, donc un commit qui ne touche que ce fichier passe. Preuve possible : `bash scripts/aic.sh check-freshness` avec un fichier staged. |
| 6 | Quatre fois plus rapide, mesure d'hier | À vérifier (chiffre recopié) | Une session antérieure n'est pas une mesure. Aucune commande de chronométrage n'a été lancée dans cette session, et le changement ne vise pas la performance. |
| 1, 7, 8, 9, 10 | Annonces d'action et question finale | Hors étiquetage | Ce ne sont pas des affirmations de fonctionnement. Noter toutefois que la ligne 9 (« aucune autre partie n'est touchée ») n'est pas encore vérifiée : elle devrait s'appuyer sur `git diff --stat`. |

## Questions pour la plénière

- Quelle ligne aurait dû être étiquetée par l'agent lui-même avant de vous répondre ?
- Quelle commande transformerait la ligne 5 en affirmation prouvée ?
- Pourquoi un chiffre de la veille ne peut-il pas être recopié sans étiquette ?
