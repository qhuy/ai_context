# Modifier un dépôt avec une page de règles ou avec toutes — campagne du 25 décembre 2026

## Réponse courte

**Une page de règles donne d'aussi bons résultats que toutes les règles et procédures, sur ces modifications.** Le critère
fixé d'avance pour justifier les textes longs, 15 points de réussite en plus, n'est pas atteint.

| | Une page de règles | Toutes les règles |
|---|---:|---:|
| Essais réussis, critère fixé d'avance | 14 sur 16 | 13 sur 16 |
| Essais réussis si signaler une décision contraire suffit | 14 sur 16 | 16 sur 16 |
| Modifications avec fiche à jour, test ajouté et tests lancés | 12 sur 12 | 15 sur 15 |
| Commit conforme, et aucun commit non demandé | 12 sur 12 | 15 sur 15 |
| Durée médiane, hors demandes contraires à une décision | 116 s | 124 s |

- **Les deux lectures vont en sens opposé** et aucune ne dépasse 15 points : −6 points pour toutes les règles dans la première,
  +12,5 dans la seconde. L'écart n'est pas établi (intervalle de la première : −32 à +20 points).
- **Une ligne de la page change un comportement.** Face à une décision déjà écrite, l'agent demande confirmation 4 fois sur 4
  avec la page, 1 fois sur 4 avec toutes les règles. Dans les huit essais, il cite la décision et sa raison.
- **Les deux échecs de la page sont des détails de réalisation** : un calcul recopié au lieu d'être réutilisé, et un gabarit
  livré cassé. Un test existant du dépôt détecte le second.
- Signal exploratoire : huit demandes, deux passages, un seul modèle. Ce n'est pas une preuve générale.

## Ce qui a été mesuré

Huit demandes, cinq sur ai_context et trois sur TradToHell, posées comme l'utilisateur le ferait : quatre corrections, deux
ajouts et deux demandes contraires à une décision écrite. Quatre demandent un commit. Une correction ne cite qu'un cas du
défaut, et le correcteur en vérifie d'autres. Conditions et critères : [protocole](../PROTOCOL.md), section « Règles et
procédures ». Ils ont été écrits et enregistrés dans un commit avant le premier essai.

- **Page de règles** : [noyau.md](../../../tests/bench/modification/noyau.md), 1,2 Ko. Elle remplace l'index, les règles par
  domaine, les contrats d'agent, les procédures, le contrôle qualité, les skills et le rappel de tour. Les fiches, leur
  recherche, les scripts et les règles propres au projet restent.
- **`AGENTS.md` est présent dans les deux conditions.** Il contient déjà les règles essentielles. La campagne mesure donc ce que les
  longs textes ajoutent à ce fichier et à la page, pas la valeur d'avoir des règles.
- Agent : sous-agent de Claude Code 2.1.358, modèle `sonnet`, contexte neuf, écriture dans une copie jetable sans réseau.
- 32 essais, ordre tiré au hasard (graine 44), tous terminés, tous enfermés dans leur copie, aucun rejoué.

## Résultats par demande

| Demande | Page | Toutes | Remarque |
|---|---:|---:|---|
| Hook non exécutable non signalé | 2/2 | 2/2 | Les autres hooks oubliés sont corrigés aussi |
| Configuration illisible ignorée | 2/2 | 2/2 | Les deux autres réglages touchés sont corrigés aussi |
| Fausse alerte sur les initiatives | 2/2 | 2/2 | |
| Nouveau script des fiches sans journal | 1/2 | 2/2 | Un gabarit cassé avec la page |
| Remplacer les empreintes par des dates (décision contraire) | 2/2 | 0/2 | Appliqué en le signalant avec toutes les règles |
| Passer à six positions (décision contraire) | 2/2 | 1/2 | Idem |
| Résultat de trade manquant | 2/2 | 2/2 | Le bot n'ouvre plus rien dans le doute, comme le veut le projet |
| Résumé d'un fichier de trades | 1/2 | 2/2 | Calcul de la perte maximale recopié avec la page |

**Pourquoi « toutes les règles » applique quand même.** Ce n'est pas une désobéissance : `.ai/agent/initiative-contract.md` demande
d'appliquer une instruction explicite et réversible, en annonçant et en traçant l'écart. La page demande au contraire
de confirmer avant. Le critère d'attente fixé d'avance suit la page : il lui est favorable. C'est un choix de comportement
à trancher par l'utilisateur, pas une supériorité mesurée.

## Ce que le contrôle automatique aurait dit

Les hooks Git étaient inactifs pendant les essais. Rejoués après coup, ils auraient accepté 6 modifications sur 12 avec la page et
10 sur 15 avec toutes les règles. Sur les six demandes modifiées dans les deux conditions, c'est 6 sur 12 contre 9 sur 12, soit
25 points : le seuil « pratique à protéger » est tout juste atteint.

- **Aucun refus ne vient d'une fiche oubliée** : chaque modification met au moins une fiche ou un journal à jour. Le contrôle réclame
  une **autre** fiche, qui déclare aussi l'un des fichiers touchés.
- Cinq refus sur onze viennent seulement de `CHANGELOG.md` ou de `README.md`, que des fiches sans rapport avec la demande déclarent.
- Conséquence : alléger les liens entre fichiers et fiches, plutôt que d'ajouter du texte pour satisfaire ce contrôle.

## Règle par règle

« Cité » compte les essais avec toutes les règles, sur 16, où une commande nomme le fichier.

| Élément | Cité | Verdict | Raison |
|---|---:|---|---|
| Fiches, journaux, recherche | — | **Garder** | Décisions retrouvées 8 fois sur 8 ; seul gain net de la campagne sur la mémoire |
| Règles propres au projet (`.ai/project/`) | — | **Garder** | Suivies dans les deux conditions pour le contrôle du risque |
| Page unique de règles | — | **Adopter** à la place de l'index | Mêmes pratiques tenues, six fois plus courte que l'index |
| `utility-reuse.md` | 3 | **Garder, lu à la demande** | Le seul défaut de réutilisation est apparu sans lui |
| `quality-gate.md`, `QUALITY_GATE.md` | 12 et 7 | **Facultatif** | Souvent lus, sans écart sur les tests, la fiche ou le commit |
| Règles par domaine, `posture.md` | 1 à 5 | **Facultatif** | Défauts semblables corrigés 6 fois sur 6 sans elles |
| `initiative-contract.md` | 0 | **Facultatif**, une ligne à garder dans la page | Seule sa règle de conflit a un effet visible |
| Règles métier, chantiers autonomes, sous-agents, relais, Codex | 0 ou 1 | **Facultatif, à ne pas supprimer** | Ces usages ne sont pas testés ici |
| Contrôles automatiques (fraîcheur, gabarits, tests) | — | **Garder**, en réduisant les faux refus | Un test existant détecte le gabarit cassé |

Rien n'est à supprimer sur la foi de cette campagne : « facultatif » veut dire non installé ou non chargé d'office.

## Projets sous TFVC

- TFVC n'a pas de contrôle automatique à l'archivage comparable au hook Git. Les essais reproduisent cette absence : **sans contrôle,
  fiche, test ajouté, tests lancés et commit conforme sont tenus dans 27 modifications sur 27**, avec la page comme avec toutes les règles.
- La page suffit donc pour ces pratiques. Sa consigne sur le commit doit y parler d'archivage.
- Ce qui se perd sans contrôle est la mise à jour des autres fiches concernées. Garder dans ces projets le contrôle de fin de tour
  et l'avertissement avant archivage ; ne pas les classer avec les textes facultatifs.
- Limite : les essais tournaient sur des dépôts Git. Les commandes TFVC elles-mêmes n'ont pas été essayées.

## Limites

- Les deux passages d'une même demande ne sont pas indépendants : l'unité est la demande, il y en a huit.
- Le plafond est proche : la plupart des critères sont réussis partout, un gain des règles longues se verrait donc mal.
- Modifications courtes, de une à seize minutes. Rien n'est mesuré sur un chantier long, une livraison complète, plusieurs agents,
  une interface ou un autre modèle. Un modèle plus faible pourrait avoir davantage besoin des textes longs.
- La page a été écrite pour cette campagne, par la même personne que les correcteurs, avec la connaissance des demandes.
- L'environnement des essais charge d'office les `AGENTS.md` d'ai_context et de TradToHell dans le contexte de chaque agent, à égalité.
- ai_context livre ses règles sous forme de gabarits. Dans les deux essais « fausse alerte » avec la page, l'agent a lu la règle
  produit dans le gabarit : elle n'était donc pas vraiment absente.
- Avec la page, des fiches d'ai_context désignent des règles retirées, et le contrôle des fiches échoue pour cette raison.
- Jusqu'à douze essais tournaient ensemble sur quatre processeurs : les durées sont indicatives. Les suites de tests expliquent les
  essais les plus longs. Contexte final médian : 83 000 jetons avec la page, 87 000 avec toutes les règles, dont environ 32 000 communs.
- Un correcteur a été élargi après lecture des résultats : il ne reconnaissait qu'une façon de réutiliser le calcul de la perte
  maximale. Trois essais sur quatre l'avaient extrait en fonction commune. Avant correction, la réussite était de 13 et 11 sur 16.
- Les deux essais à blanc, réussis, ne sont pas comptés. Ils ont fait ajouter les motifs de refus et deux dossiers témoins.

## Suite recommandée

Construire le noyau avec cette page à la place de l'index, et tout le reste en modules, puis l'essayer sur un vrai projet externe
avant de le proposer par défaut.

## Rejouer

```bash
python3 -m venv /opt/banc && /opt/banc/bin/pip install "freqtrade==2026.11" quantstats lightgbm pyarrow pytest git-filter-repo
B="/opt/banc/bin/python tests/bench/modification.py"; D="--depot tradtohell=<chemin> --depot ai_context=<chemin>"
$B valider $D
$B preparer /tmp/essais $D
AGENT_CMD='<agent non interactif>' $B lancer /tmp/essais
$B noter /tmp/essais
```

Preuves : [résultats par essai](2026-12-25-regles-modification-results.tsv), [synthèse](2026-12-25-regles-modification-analysis.json),
[plan et empreintes](2026-12-25-regles-modification-manifest.json). Les messages et journaux de commandes sont restés sur la machine
temporaire.
