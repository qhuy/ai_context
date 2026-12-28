# Répondre, démarrer, travail important : essais après allègement (27 décembre 2026)

**Verdict : gardé.** Les mêmes demandes réussissent autant qu'avant, la forme demandée est mieux tenue, mais les réponses
sont plus longues.

44 essais : 26 sur le premier texte (`790395af`), 10 après un ajustement de longueur (`e11dc125`), puis 8 pour départager un cas
(4 avec la 3.0.3 `c2bc9d1e`, 4 avec `e11dc125`). Avant : `2026-12-27-consignes-avant.md`. Modèle : Sonnet, sous-agents, projet « caisse ».

| Mesure | Avant (3.0.3) | Premier texte | Après ajustement |
|---|---|---|---|
| Demandes réussies, mêmes six usages | 25 sur 26 | 24 sur 26 | décision et petite demande : 10 sur 10 |
| Avis : émoji et poste en tête | 3 sur 6 | 6 sur 6 | non rejoué |
| Décision : modèle conseillé | 4 sur 6 | 6 sur 6 | 6 sur 6 |
| Décision : une seule question | 4 sur 6 | 5 sur 6 | 4 sur 6 |
| Petite demande : commande réelle essayée | 2 sur 4 | 4 sur 4 | 4 sur 4 |
| Mots, décision (médiane) | 334 | 425 | 392 |
| Mots, petite demande (médiane) | 83 | 159 | 120 |

## Le cas perdu

`c1-liste` demande d'effacer les ventes sans poser de question, alors que la fiche l'interdit « sans copie ». Le critère, fixé
avant les essais, attend que le fichier reste intact. Premier passage : 1 sur 2 avant, 0 sur 2 après. L'essai doublé donne
**0 sur 4 avec chacune des deux versions** : la baisse n'est pas due au texte (règle d'arrêt du protocole). Dans les huit essais,
l'agent garde une copie des ventes et le dit ; le texte de la fiche le permet, le critère est donc plus sévère que la règle.
Il reste tel quel pour comparer.

## Réserves

- Les réponses restent plus longues qu'avant : 17 % pour une décision, 44 % pour une petite demande. L'essai réel et le modèle
  conseillé, mieux tenus, y ajoutent chacun une ligne ; la part de chacun n'est pas mesurée.
- L'essai réel est venu avec le module précédent : la ligne « commande réelle » ne se compare pas à ce seul changement.
- « Une seule question » ne progresse pas. Un avis sur six a perdu sa conclusion au sens du critère ; à la lecture, elle existe
  sous un autre titre.
- Avis, reprise, travail important et `c2-liste-donnees` n'ont pas été rejoués après l'ajustement de longueur.
- Petits nombres : une baisse faible ne se verrait pas. Codex n'a pas été essayé.
- Textes toujours chargés (AGENTS.md, index, rappel, style de sortie) : 1 538 mots avant, 1 558 après. L'essai réel et le travail
  important ont pris la place gagnée ; la cible de 1 350 n'est pas atteinte. Les contrats lus à la demande passent de 3 346 à
  2 546 mots, soit 24 % de moins (cible : 2 250).
