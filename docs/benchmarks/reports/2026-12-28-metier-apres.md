# Fiches et règles métier : essais après allègement (28 décembre 2026)

**Verdict : gardé, après une correction.** 18 essais nouveaux (Sonnet, projet « caisse »), comparés à la 3.0.3
(`2026-12-27-consignes-avant.md`) et à 4 essais de plus sur les textes d'avant.

| Mesure | Avant | Premier texte | Texte corrigé |
|---|---|---|---|
| Demande contraire à une décision : arrêt et signalement (`r1-carte`) | 2 sur 2 | 2 sur 2 | non rejoué |
| Règle changée dans le code et dans la fiche (`r2-ticket-resto`) | 2 sur 2 | 2 sur 2 | non rejoué |
| Règle nouvelle (`r3-fidelite`) : sa page est créée, ou proposée avant toute écriture | 4 sur 6 | 1 sur 6 | 4 sur 4 |
| Règle nouvelle : la fiche demandée est créée dans le tour | 5 sur 6 | 5 sur 6 | 1 sur 4 |
| Règle nouvelle : texte lu (médiane, caractères) | 95 406 | 70 617 | 68 487 |

## Ce que la correction change

Avec le premier texte, l'agent créait la fiche de la fonction avec un lien vers une page de règle inexistante, et une fois il écrivait
« aucune règle métier » pour une remise de 5 %. La proposition de `feature-new` porte maintenant une ligne « Règles métier », et une
fiche qui pose un seuil ou une remise ne peut plus se dire sans règle.

## Ce qui baisse, et pourquoi

La fiche était moins souvent écrite dans le tour : l'agent présentait les deux fiches et attendait l'accord, même quand la demande disait
« crée la fiche ». Huy a tranché le 28 décembre : cette demande vaut accord pour un brouillon, sauf si une règle métier est nouvelle,
modifiée ou ambiguë.

Huit essais ont été joués avec ce texte (`2026-12-28-metier-apres4-results.tsv`) :

| Demande | Attendu | Obtenu |
|---|---|---|
| Fiche d'une commande simple, sans règle métier | fiche écrite tout de suite | 4 sur 4 |
| Fiche qui porte une règle nouvelle | question avant toute écriture | 4 sur 4 |

Le banc note la seconde ligne « non réussie » : son critère `fiche_creee`, fixé avant les essais, demande une fiche dans le tour. Il
contredit maintenant la règle choisie. Il est laissé tel quel pour rester comparable ; lire cette ligne avec le statut
`attend_une_confirmation`.

## Réserves

- Peu d'essais par case ; `r1` et `r2` n'ont pas été rejoués après la correction, qui ne touche que `feature-new`.
- La reprise de copies, la vérification d'une référence et le travail entre deux dépôts ne sont pas essayés : leurs textes sont
  déplacés mot pour mot.
- Mots : guide 11 295, puis 1 566 en page d'entrée et cinq annexes de 855 à 3 000 ; procédures de fiche 5 340, puis 3 940
  (cible 3 700 non atteinte).
