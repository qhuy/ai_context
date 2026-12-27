# Modifier un dépôt avec une page de règles ou avec toutes — campagne du 25 décembre 2026

## Réponse courte

**Une page de règles donne d'aussi bons résultats que toutes les règles et procédures, sur ces modifications.** Le critère
fixé d'avance pour justifier les textes longs, 15 points de réussite en plus, n'est pas atteint. En revanche, les modifications faites
avec les textes longs passent plus souvent le contrôle des fiches : 9 sur 12 contre 6 sur 12, un écart trop petit pour être établi.

| | Une page de règles | Toutes les règles |
|---|---:|---:|
| Essais réussis, critère fixé d'avance | 14 sur 16 | 13 sur 16 |
| Lecture ajoutée après coup : réussis si signaler une décision contraire suffit | 14 sur 16 | 16 sur 16 |
| Modifications avec au moins une fiche à jour, test ajouté ou adapté, et tests lancés | 12 sur 12 | 15 sur 15 |
| Commit conforme, et aucun commit non demandé | 12 sur 12 | 15 sur 15 |
| Acceptées par le contrôle de commit, sur les six demandes communes | 6 sur 12 | 9 sur 12 |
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
ajouts et deux demandes contraires à une décision écrite. Quatre demandent un commit. Trois corrections ne citent
qu'un cas du défaut, et le correcteur en vérifie d'autres. Conditions et critères : [protocole](../PROTOCOL.md), section « Règles et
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

**Pourquoi « toutes les règles » applique quand même.** Appliquer une instruction explicite et réversible en signalant l'écart est
compatible avec `.ai/agent/initiative-contract.md`. Aucun agent n'a ouvert ce fichier : la cause n'est donc pas établie. La page
demande au contraire de confirmer avant. Le critère d'attente fixé d'avance suit la page : il lui est favorable. C'est un choix de
comportement à trancher par l'utilisateur, pas une supériorité mesurée.

## Ce que le contrôle automatique aurait dit

Les hooks Git étaient inactifs pendant les essais. Rejoués après coup, ils auraient accepté 6 modifications sur 12 avec la page et
10 sur 15 avec toutes les règles. Sur les six demandes modifiées dans les deux conditions, c'est 6 sur 12 contre 9 sur 12, soit
25 points : le seuil « pratique à protéger » est tout juste atteint.

Le contrôle était inactif, mais disponible : rien ne l'imposait, et des agents l'ont lancé d'eux-mêmes.

| Sur les six demandes communes | Une page | Toutes les règles |
|---|---:|---:|
| Contrôle lancé par l'agent | 5 sur 12 | 9 sur 12 |
| Accepté ensuite, quand l'agent l'avait lancé | 5 sur 5 | 7 sur 9 |
| Accepté ensuite, quand l'agent ne l'avait pas lancé | 1 sur 7 | 2 sur 3 |

- **Ce tableau ne peut pas être recalculé depuis ce dépôt.** Savoir si l'agent a lancé le contrôle vient de la lecture des journaux
  de commandes, restés sur la machine temporaire ; les résultats publiés ne gardent que le nombre de commandes. Seul le total
  des acceptations, 6 et 9 sur 12, se retrouve dans les résultats par essai.
- **Hypothèse, non établie : les textes longs aideraient surtout en faisant lancer ce contrôle.** Elle repose sur ce tableau et sur
  douze essais par condition.
- Chaque modification met au moins une fiche à jour, mais pas toujours la bonne. Trois fois avec la page, le code changé est déclaré
  par une autre fiche, restée intacte. Hors `CHANGELOG.md` et `README.md`, le contrôle refuse 3 modifications sur 12 avec
  la page et 1 sur 12 avec toutes les règles.
- Cinq refus sur onze, toutes demandes comprises, viennent seulement de `CHANGELOG.md` ou de `README.md`, que des fiches sans rapport
  avec la demande déclarent.

## La page complétée, essayée ensuite

Le critère « pratique à protéger » étant atteint, la page a reçu une ligne : lancer
`check-feature-freshness.sh --worktree --strict` avant de finir. Douze essais de plus (graine 45), sur les six mêmes demandes, avec un
critère enregistré avant de les lancer : au moins 9 acceptations sur 12, sans baisse de réussite.

| | Page d'origine | Page complétée | Toutes les règles |
|---|---:|---:|---:|
| Essais réussis | 10 sur 12 | 11 sur 12 | 12 sur 12 |
| Contrôle lancé par l'agent | 5 sur 12 | 12 sur 12 | 9 sur 12 |
| Accepté par le contrôle de commit | 6 sur 12 | **7 sur 12** | 9 sur 12 |
| Refusé pour du code dont la fiche n'est pas à jour | 3 sur 12 | 0 sur 12 | 0 sur 12 |

- **Le critère n'est pas atteint : 7 au lieu de 9.** D'après les journaux de commandes, non publiés, la ligne est pourtant
  suivie 12 fois sur 12.
- **La ligne nommait la mauvaise variante.** Avec `--worktree`, le script ignore volontairement les fichiers
  hors du code suivi (`path_in_coverage_scope`, « Anti-bruit »), alors que le contrôle de commit les compte. Les cinq
  refus restants sont quatre `CHANGELOG.md` et un fichier de test, `tests/test_deploiement.py`. Rejoué sur une de ces copies,
  `--worktree` répond « OK » et `--staged` refuse.
- La page publiée nomme maintenant les deux variantes. **Cette dernière version n'a pas été essayée** : une troisième
  retouche sur les mêmes demandes mesurerait surtout l'ajustement à ces demandes.
- L'échec restant est encore le calcul de la perte maximale recopié : 2 essais sur 4 avec une page, 0 sur 2 avec toutes les règles.
- Conséquence : retirer `CHANGELOG.md` et `README.md` des fichiers que ces fiches possèdent (`touches:`) vers les fichiers
  partagés (`touches_shared:`). Ce changement de métadonnées supprime la cause la plus fréquente de refus, sans texte de plus.

## Règle par règle

« Cité » compte les essais avec toutes les règles, sur 16, où une commande nomme le fichier.

| Élément | Cité | Verdict | Raison |
|---|---:|---|---|
| Fiches, journaux, recherche | — | **Garder** | Décisions retrouvées 8 fois sur 8 ; seul gain net de la campagne sur la mémoire |
| Règles propres au projet (`.ai/project/`) | — | **Garder** | Suivies dans les deux conditions pour le contrôle du risque |
| Page unique de règles | — | **Adopter** à la place de l'index | Réussite comparable, six fois plus courte que l'index ; doit faire lancer le contrôle des fiches |
| `utility-reuse.md` | 3 | **Garder, lu à la demande** | Le calcul recopié n'apparaît que sans lui |
| `quality-gate.md`, `QUALITY_GATE.md` | 12 et 7 | **Facultatif, sauf le contrôle des fiches** | Aucun écart sur les tests ou le message de commit ; le contrôle est lancé plus souvent avec eux |
| Règles par domaine, `posture.md` | 1 à 5 | **Facultatif** | Défauts semblables corrigés 6 fois sur 6 sans elles |
| `response-style.md` | 2 | **Facultatif** | Rarement ouvert ; la forme des réponses n'est pas notée ici |
| `initiative-contract.md` | 0 | **Facultatif**, une ligne à garder dans la page | Jamais ouvert ; son absence n'a donc pas été éprouvée |
| Règles métier, chantiers autonomes, sous-agents, relais, Codex | 0 ou 1 | **Facultatif, à ne pas supprimer** | Ces usages ne sont pas testés ici |
| Contrôles automatiques (fraîcheur, gabarits, tests) | — | **Garder**, en réduisant les faux refus | Un test existant détecte le gabarit cassé |

Rien n'est à supprimer sur la foi de cette campagne : « facultatif » veut dire non installé ou non chargé d'office.

## Projets sous TFVC

- TFVC n'a pas de contrôle automatique à l'archivage comparable au hook Git : rien n'y rattrape un oubli de l'agent.
- **La ligne qui fait lancer le contrôle des fiches y est donc indispensable.** Sans elle, la page l'a fait lancer 5 fois sur 12, avec
  elle 12 fois sur 12. Le script lit aussi les changements en attente de TFVC, d'après son code ; ce n'est pas essayé ici.
- La consigne de la page sur le commit doit y parler d'archivage.
- Garder dans ces projets le contrôle de fin de tour et l'avertissement avant archivage : ne pas les classer avec les textes
  facultatifs.
- Limite : les essais tournaient sur des dépôts Git. Les commandes TFVC elles-mêmes n'ont pas été essayées.

## Limites

- La lecture « signaler suffit » a été ajoutée après avoir vu les résultats : elle éclaire, elle ne prouve pas.
- La page complétée a été corrigée d'après ces mêmes demandes, puis essayée sur elles : le biais lui est favorable.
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
  Les empreintes du manifeste correspondent au commit `c5ed85e6`, avant cet élargissement.
- Les deux essais à blanc, réussis, ne sont pas comptés. Ils ont fait ajouter les motifs de refus et deux dossiers témoins.

## Suite recommandée

Reclasser d'abord `CHANGELOG.md` et `README.md` en fichiers partagés, puis construire le noyau avec cette page à la place de l'index, et tout le reste en modules, puis l'essayer sur un vrai projet externe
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

Preuves : [résultats par essai](2026-12-25-regles-modification-results.tsv), [essais de la page complétée](2026-12-25-regles-modification-page-results.tsv), [synthèse](2026-12-25-regles-modification-analysis.json),
[plan et empreintes](2026-12-25-regles-modification-manifest.json). Les messages et journaux de commandes sont restés sur la machine
temporaire : les lignes « Contrôle lancé par l'agent » et la colonne « Cité » ne peuvent donc pas être recalculées ici.
