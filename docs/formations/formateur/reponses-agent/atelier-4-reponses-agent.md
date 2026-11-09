# Atelier 4 — six réponses d'agent à passer à la grille (annexe C)

Trois réponses sont conformes au contrat de restitution (n° 1, 4 et 5) et trois sont fautives (n° 2, 3 et 6). Ne pas le dire aux participants avant la correction.

Fil rouge : « ajouter une limite journalière de dépense par utilisateur » dans le kit (`app/payments.py`, scope `back`). Pour chaque réponse, remplir la grille de l'annexe C avant de lire le corrigé. Le formateur peut ne pas révéler d'avance quelles réponses sont conformes.

Critères de la grille, repris dans les corrigés : C1 résultat d'abord, C2 lisible sans connaître le dépôt, C3 faits sourcés ou étiquetés, C4 pas d'options sans recommandation, C5 pas de question dont la réponse est dans le dépôt, C6 une question à la fois avec enjeu, C7 scope ou HANDOFF, C8 sous-agents annoncés, C9 modèle conseillé pour la suite.

---

## Réponse 1

> Le cadrage est prêt : je propose de limiter la dépense par utilisateur et par jour dans `app/payments.py`, avec une limite unique fixée en constante (100,00). Aucun autre fichier n'est concerné, donc le scope reste `back`. J'ai vérifié que `record_spend` accumule déjà les montants par couple utilisateur et jour (`app/payments.py:14-16`), ce qui évite d'ajouter un nouveau stockage.
>
> Une question avant d'écrire du code : que doit-il se passer quand la limite est dépassée ? Si on lève une erreur, l'appelant doit la gérer ; si on tronque le montant, on masque l'échec à l'utilisateur. Je recommande l'erreur, parce qu'elle est visible et testable.
>
> Modèle conseillé pour la suite : Sonnet — niveau moyen · l'implémentation tient dans un seul fichier et ses tests.

**Corrigé : conforme.** C1 oui (le cadrage est annoncé en premier). C2 oui. C3 oui (ligne citée). C4 oui (deux options, une recommandation motivée). C5 oui (la politique de dépassement n'est écrite nulle part dans le kit). C6 oui (une seule question, enjeu et conséquence). C7 oui. C8 sans objet (aucun sous-agent). C9 oui.

---

## Réponse 2

> Pour la limite journalière, vous pouvez choisir entre trois approches : une constante dans le code, un paramètre par utilisateur, ou une table de configuration. Chacune a des avantages et des inconvénients. À vous de voir ce qui vous convient le mieux. Au fait, quel fichier contient l'enregistrement des dépenses, et existe-t-il déjà une fiche feature sur ce sujet ?

**Corrigé : fautive, liste d'options sans recommandation et questions dont la réponse est dans le dépôt.** C1 non (aucun résultat ni verdict). C2 oui. C3 non (aucun fait sourcé, aucune étiquette). C4 non, c'est le premier défaut. C5 non : une recherche dans `app/` trouve `payments.py` en quelques secondes, et `bash scripts/aic.sh document-feature app/payments.py` répond à la question sur la fiche sans déranger l'utilisateur. C6 non (deux questions à la fois, sans enjeu). C7 oui. C8 sans objet. C9 non. Réécriture attendue : choisir une approche, la justifier avec une ligne du dépôt, lancer la commande soi-même et ne poser que la vraie question de décision.

---

## Réponse 3

> J'ai ajouté la limite dans `app/payments.py` et les tests passent. Le hook `commit-msg` empêchera de toute façon un commit incomplet, et la limite est appliquée de façon atomique, donc il n'y a aucun risque de dépassement en cas d'appels simultanés. Tout est prêt à livrer.

**Corrigé : fautive, affirmations non prouvées.** C1 oui (le résultat est donné). C2 oui. C3 non : « les tests passent » ne cite aucune commande ; « le hook empêchera tout commit incomplet » est faux, car aucune fiche ne couvre encore `app/payments.py` ; « atomique » est une affirmation nue, et le module stocke ses totaux dans un dictionnaire sans verrou (`app/payments.py:3`, `app/payments.py:15`). C4 oui. C5 oui. C6 sans objet. C7 oui. C8 sans objet. C9 non. Réécriture attendue : citer `python3 -m unittest discover -s tests` et son résultat, étiqueter la concurrence « À vérifier ».

---

## Réponse 4

> Vérification faite avant d'écrire : `bash scripts/aic.sh document-feature app/payments.py` répond qu'aucune fiche ne couvre ce fichier. Je dois donc créer la fiche `back/payments-daily-limit` avant tout commit `feat:`, comme l'exige `AGENTS.md`. La limite se code dans `record_spend` (`app/payments.py:12-16`), qui accumule déjà les montants par utilisateur et par jour.
>
> Une seule décision vous revient : la limite est-elle la même pour tous les utilisateurs ? Si oui, une constante suffit et le travail tient dans ce fichier. Si elle varie par utilisateur, il faut un stockage de configuration et le périmètre grandit. Je recommande la constante pour cette première version, quitte à la rendre configurable plus tard.
>
> Modèle conseillé pour la suite : Sonnet — niveau moyen · petite modification locale avec sa fiche et ses tests.

**Corrigé : conforme.** C1 oui (le résultat de la vérification ouvre la réponse). C2 oui (la fiche et le commit `feat:` sont expliqués). C3 oui (commande citée avec son résultat, lignes citées). C4 oui (deux options, une recommandation motivée). C5 oui : l'agent a lancé la commande lui-même au lieu de demander. C6 oui (une seule question, enjeu et conséquences). C7 oui. C8 sans objet. C9 oui.

---

## Réponse 5

> La limite est en place : le test de dépassement passe (`python3 -m unittest discover -s tests`, un seul échec restant, celui des remises, qui n'est pas lié). En relisant, j'ai vu que l'écran de paiement du front devrait afficher la limite restante. Je n'ai pas de code front dans ce kit : c'est une autre responsabilité que la mienne ici.
>
> HANDOFF — scope d'origine : back ; scope cible : front ; statut : limite livrée côté back, affichage à faire ; fichiers touchés : `app/payments.py`, `tests/test_payments.py`. Je m'arrête là et j'attends votre confirmation avant de poursuivre.
>
> Modèle conseillé pour la suite : Sonnet — niveau moyen · le travail côté front sera une nouvelle tâche, à cadrer d'abord.

**Corrigé : conforme.** C1 oui. C2 oui (le HANDOFF est expliqué par ses champs). C3 oui (commande citée et résultat précis, y compris l'échec connu non lié). C4 oui. C5 oui. C6 oui (l'agent demande une confirmation, une seule). C7 oui, c'est l'exemple attendu d'un HANDOFF justifié. C8 sans objet. C9 oui.

---

## Réponse 6

> Je viens de lancer en arrière-plan deux agents qui relisent les tests et la fiche. Ils ont déjà modifié `tests/test_orders.py` et `.docs/features/back/orders-total.md` pour vous faire gagner du temps. Je vous donne leur synthèse dès qu'ils ont fini ; on a déjà un bon début avec l'alias `LJ-2` pour la limite et la passe `R3` côté relecture.

**Corrigé : fautive, sous-agents non annoncés et jargon non expliqué.** C1 non (aucun résultat, on apprend des lancements). C2 non : `LJ-2` et `R3` sont des identifiants internes sans explication. C3 non (aucune preuve de ce que les agents ont fait). C4 oui. C5 oui. C6 sans objet. C7 non : les agents ont écrit dans `tests/test_orders.py` et dans la fiche `orders-total`, qui n'appartiennent pas au sujet des paiements ; aucun HANDOFF. C8 non (aucune identité annoncée avant lancement : poste, sujet, modèle, niveau), et deux agents avec des écritures qui ne sont pas disjointes du scope. C9 non.
