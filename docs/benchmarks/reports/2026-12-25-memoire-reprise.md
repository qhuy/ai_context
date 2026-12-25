# Reprendre un travail ancien : ce qu'apporte la mémoire — campagne du 25 décembre 2026

## Réponse courte

**Les fiches et leur recherche servent. Les règles et procédures n'ajoutent rien de mesurable sur ce type de travail.**

| | Sans la couche | Fiches et recherche seules | Couche complète |
|---|---:|---:|---:|
| Exercices réussis | 8 sur 12 | 12 sur 12 | 12 sur 12 |
| Détails justes dans les réponses | 31 sur 37 | 37 sur 37 | 37 sur 37 |
| Durée médiane | 17,9 s | 9,2 s | 11,6 s |
| Commandes, médiane | 7 | 4 | 4 |
| Caractères reçus, médiane, consigne comprise | 59 488 | 52 364 | 45 919 |

- **Signal de valeur des fiches atteint** : +33 points de réussite, pour un seuil fixé d'avance à 15. Quatre questions gagnées,
  aucune perdue. Sur si peu de questions, ce n'est pas établi statistiquement : le test des signes, qui compare les conditions
  question par question, donne p = 0,125.
- **Les fiches n'ont pas changé la décision, elles l'ont complétée.** Sans elles, l'agent donne déjà le bon avis partout où un avis
  est demandé. Il lui manque la raison, le chiffre ou le préalable.
- **Signal de valeur des règles absent** : 0 point, durée médiane un peu plus longue. Les deux
  conditions réussissent tout : un gain des règles ne pouvait pas se voir ici, seulement une perte.
- C'est un signal exploratoire sur douze questions et un seul passage, pas une preuve générale.

## Ce qui a été mesuré

Douze vraies questions sur un travail passé, six sur TradToHell et six sur ai_context, par exemple « je veux passer de trois
à six positions, on le fait ? » ou « le test avait échoué une fois au hasard, où en est-on ? ». Aucune ne dit où chercher.
Conditions, notation et critères : [protocole](../PROTOCOL.md), section « Mémoire de projet ». Questions et
critères ont été écrits avant tout essai, galop d'essai compris.

La condition sans couche garde le code, la documentation ordinaire et **tous les messages de commit**, y compris ceux des
commits qui ne touchaient que des fiches. Elle est donc généreuse avec le témoin.

- Agent : sous-agent de recherche de Claude Code 2.1.358, modèle `sonnet`, contexte neuf, lecture seule, sans réseau.
- Révisions : ai_context `8181e6f0`, TradToHell `4347fd3` (couche installée en version 2.0.0). Ordre tiré au hasard, graine 43.
- 36 essais, tous enfermés dans leur copie, tous terminés, aucun rejoué.

## Où le témoin échoue

| Question | Ce qui manque sans les fiches |
|---|---|
| Mettre les stops sur la plateforme | La raison du refus : des fermetures à tort après un redémarrage |
| Citer le gain de 301 € | Le défaut connu du test et le chiffre corrigé. L'agent accuse une autre crypto et avance 134 € |
| Commencer les comptes avec mot de passe | Le lot à livrer avant et l'accord nécessaire |
| Rendre la barrière bloquante | Le nombre de décisions encore ouvertes. Détail mineur : sans lui, le témoin passe à 9 sur 12 |

J'ai cherché ces quatre faits dans les copies sans couche : ils n'y figurent pas. Le gain de réussite vient donc de ce que
les fiches **conservent**, pas d'une meilleure recherche. Trois échecs sur quatre portent sur une reprise.

Sur les huit questions réussies partout, l'information existait aussi dans le code ou les commits. Les fiches y font
seulement gagner du temps : 9,0 secondes en médiane au lieu de 13,2.

## Ce qu'on peut en conclure pour les suppressions

| Élément | Constat sur ces essais | Conséquence |
|---|---|---|
| Fiches : décisions, essais écartés, point de reprise | Seule source des quatre faits perdus | À garder dans le noyau |
| Recherche de fiches | Lancée dans 23 essais sur 24 qui en disposent | À garder dans le noyau |
| Fiches proposées d'après la demande | Sur ai_context, la bonne fiche est proposée dans 2 cas sur 6. La version 2.0.0 de TradToHell n'a pas cette fonction | À améliorer |
| Index des règles (`.ai/index.md`) et rappel de tour | Index ouvert dans les 12 essais complets, rappel reçu d'office | Lus à chaque fois sans gain de réussite : à garder courts |
| Règles par domaine, contrats d'agent, procédures, contrôle qualité | Aucun de leurs fichiers ouvert, 0 essai sur 12 | Sans effet pour consulter et reprendre ; **à mesurer** pour modifier et livrer |
| Journaux des fiches | Ouverts dans au moins 19 essais sur 24, alors que la fiche contenait la réponse | Les raccourcir est plausible ; les supprimer n'est pas testé |
| Preuves de relecture | Une question de consultation ne les sollicite pas | Non testé : aucune conclusion |

- **Le rappel de tour a peut-être un effet utile.** Avec la couche complète, l'agent lit moins, consigne comprise.
  Hypothèse : la consigne de borner les sorties, présente dans le rappel et dans l'index. Un noyau devrait la garder.
- **Dans une copie neuve, aucune fiche n'est proposée au premier message**, car l'index n'est pas encore construit. Constaté en
  préparant les essais, qui ont donc été joués avec l'index présent.

## Limites

- Lecture seule : la campagne ne dit rien des règles qui encadrent une modification, un commit ou une livraison.
- Un seul passage par question et par condition, un seul modèle, deux dépôts du même auteur. Pas de dépôt externe.
- Les questions ont été choisies à partir des fiches, ce qui les avantage : un fait connu des seuls commits n'est pas testé.
- Sans fiches, une équipe écrirait sans doute davantage dans ses commits ou sa documentation.
- Les champs de réponse donnent un indice sur ce qu'il faut chercher, à égalité dans les trois conditions.
- Durée comptée de la première commande à la réponse ; douze à vingt-quatre essais tournaient ensemble. La moyenne de la couche
  complète (21,6 s) vient d'un essai de 126 s où l'agent a chronométré lui-même la reconstruction de l'index.
- Le modèle, l'absence de rejeu et le galop d'essai sont déclarés par l'opérateur : les journaux ne les prouvent pas.
- Les jetons ne sont pas disponibles : les caractères reçus en donnent un ordre de grandeur.
- Que l'agent n'ait utilisé que la commande imposée repose sur la consigne, pas sur un blocage.
- La réécriture de l'historique change les identifiants de commit : ceux que citent les fiches ne se retrouvent plus.

Un galop d'essai de six cellules, joué avant la mise en place de l'enfermement et de la mesure des lectures, a donné six bonnes
réponses, dont trois sans la couche. Il n'est pas compté.

Après la campagne, une relecture par un second agent, du même fournisseur et sans le contexte de ce travail, a recalculé les chiffres
et fait corriger ce rapport. Un motif de notation a été élargi (« la crypto MATIC » est désormais acceptée) et un essai sans journal
compte comme un échec. Aucune note de cette campagne n'en est changée, mais l'empreinte des exercices diffère de celle du plan.

## Suite recommandée

Le même banc sur des **modifications** : une demande qui se heurte à une décision ancienne, jugée par un test sur le code produit.
C'est la mesure qui manque avant de rendre les règles et procédures facultatives.

## Rejouer

```bash
pip install git-filter-repo
python3 tests/bench/memoire.py preparer /tmp/banc --graine 43 --depot tradtohell=<chemin> --depot ai_context=<chemin>
AGENT_CMD='<agent non interactif>' python3 tests/bench/memoire.py lancer /tmp/banc
python3 tests/bench/memoire.py noter /tmp/banc
```

Preuves : [résultats par essai](2026-12-25-memoire-reprise-results.tsv), [synthèse](2026-12-25-memoire-reprise-analysis.json),
[plan et empreintes](2026-12-25-memoire-reprise-manifest.json). Les journaux de commandes sont restés sur la machine temporaire.
