# Mesure du lot 4b (protections réduites) — campagne du 24 novembre 2026

Dans ce rapport, **A** est la version d'ai_context avant le lot 4b, c'est-à-dire avec le lot 4 et sa liste
complète de contrôles ; **B** est la version après le lot 4b, avec la liste réduite. Ces deux lettres ne
désignent donc pas les mêmes versions que dans le rapport du lot 4
([`2026-11-24-mesure-lot4-gate-proportionnee.md`](2026-11-24-mesure-lot4-gate-proportionnee.md)), où A
était l'état d'avant le lot 4 et B l'état d'après.

## Conclusion

**(a) Oui, le surcoût du lot 4 disparaît sur ce banc, et il s'inverse.** Avec la couche complète
(`with`), la version B coûte, par essai et en moyenne, nettement moins que la version A :

- **durée : −78,5 s** (intervalle approché de −94,6 à −62,8 s), de 162,4 s à 83,9 s ;
- **commandes : −10,75** (de −14,25 à −7,67), de 20,2 à 9,4 ;
- **jetons : −13 968** (de −17 529 à −10 256), de 33 435 à 19 542. L'écart est une moyenne par
  exercice ; la soustraction des moyennes brutes donne −13 893, parce que l'essai coupé de A n'a pas de
  compteur de jetons.

Le témoin de bruit est propre : sans la couche (`without`), B et A ne se distinguent ni en durée
(−4,5 s, de −11,4 à +1,3) ni en commandes (−0,3, de −1,0 à +0,3) ni en jetons (−821, de −2 391 à
+817). Le témoin ne révèle donc aucune dérive détectable de l'agent ou de l'environnement, et son écart
observé (quelques secondes) n'explique pas l'amplitude de celui de `with` ; ce n'est pas une preuve
qu'aucune dérive n'a existé (intervalles descriptifs, essais non appariés).

**Repère avec le rapport du lot 4, à lire avec prudence.** Le 23 novembre, le lot 4 faisait passer la
moyenne de `with` de 145,8 s (A de l'époque) à 175,9 s (B de l'époque), soit +30 s. Dans la campagne
d'aujourd'hui, le bras A suit les mêmes règles de fin de tâche que le B d'hier : 162,4 s, 20,2 commandes
et 33 435 jetons, contre 175,9 s, 20,6 commandes et 33 146 jetons. Les deux campagnes retrouvent donc le même
comportement coûteux, et le bras B d'aujourd'hui (83,9 s) tombe sous le A d'hier (145,8 s). **Deux
campagnes différentes ne se soustraient pas strictement** : les versions de départ ne sont pas les mêmes
(voir « Expérience et portée »), le fournisseur a pu varier, et les ordres d'essais sont indépendants. Seul
l'écart mesuré à l'intérieur de la campagne (B − A ci-dessus) est un résultat de ce rapport.

**(b) Les protections retirées de la liste de l'agent ne sont pas mesurées par ce banc ; leur
garantie reste à lire dans le code.** Dans B, aucun des contrôles retirés n'est plus lancé : 0 lancement de
la preuve de relecture, de la dérive des gabarits, de l'hygiène du texte, de la non-régression et de la
suite complète, contre 17, 26, 11, 0 et 0 appels repérés dans A. C'est le comportement attendu du lot 4b,
pas une perte. Mais ce banc lance Codex avec les hooks désactivés (`--disable hooks`, configuration du
lanceur) et ne passe jamais par « Prêt à livrer » : les garanties du lot 4b (hooks de fin de tour,
hook `commit-msg`, validation complète de « Prêt à livrer », `aic-ship`) n'y tournent pas. Cette campagne
ne prouve donc ni qu'elles tiennent, ni qu'elles échouent. Les preuves sont statiques : table des garants
et verrou du test `tests/unit/test-task-completion-states.sh` (fiche, section « Lot 4b »), contrôles
négatifs du verrou, et trois cas d'échec injectés le 24 novembre pour les contrôles que `aic-ship`
applique désormais (parité des compétences rompue, configuration des hooks Codex invalide, titre de fiche
renommé : chacun refusé avec un code de sortie 1 ; worklog de la fiche, entrée du 2026-11-24). **À
vérifier** : le worklog ne consigne aucun essai de bout en bout où un agent passe `aic-ship` sur un
changement piégé ; les cas injectés exécutent les scripts un par un.

**Réussite : aucun écart visible** (+4,2 points de B sur A, de −10,1 à +20,2). A réussit 23 essais sur 24
et B 24 sur 24. L'unique échec est un dépassement du délai de 300 s dans A (exercice 0007, répétition 2,
47 commandes) ; aucun n'est une mauvaise réponse.

**Mécanisme.** L'économie se fait après l'écriture du résultat : −9,6 commandes (de −12,5 à −6,9), contre
−1,1 avant (de −2,5 à +0,3, intervalle qui contient zéro). Dans A, l'agent lit la procédure de validation
dans 24 essais sur 24 et lance en moyenne 6,3 scripts `check-*` par essai ; dans B, il la lit encore dans 16
essais sur 24 mais n'en lance aucun (écart −6,3 appels, de −8,5 à −4,1).

**Surcoût résiduel de la couche dans B.** Avec la couche, B coûte encore environ 42,5 s, 5,9 commandes et
10 540 jetons de plus que sans la couche (différences de moyennes entre bras, sans intervalle calculé ; A
était à 116,5 s, 16,3 commandes et 23 612 jetons). Il se place surtout avant le résultat : +4,3 commandes
avant, +1,6 après. **Hypothèse** : c'est le coût de lecture de l'index et des règles de la couche en début
de tâche, pas un coût de fin de tâche.

**Ce que la mesure ne dit pas.** (1) Elle n'observe pas l'action que le lot 4b garde pour l'agent, les
tests du périmètre touché : les exercices du banc sont de petits fichiers sans suite de tests (l'exercice
0007 se réduit à `app.py`, `docs/contract.md` et `unrelated.txt`), le lanceur de suite
(`tests/run-unit-tests.sh`) n'est appelé dans aucun essai des deux bras, et l'analyse ne suit pas les
vérifications faites à la main par l'agent. Le garde-fou est la réussite (24 sur 24 dans B, 6 sur 6 sur
0007, vérifiée par le contrôle propre à chaque exercice). (2) Elle ne mesure toujours pas le gain visé par
le lot 4 dans un vrai dépôt, où la non-régression peut coûter une suite complète d'environ 294 s : sur le
banc, la copie de la base ne se crée pas et cette variante n'a pas été mesurée.

## Expérience et portée

- **Question** : retirer de la liste de l'agent, en « Modification vérifiée », les protections que d'autres
  mécanismes garantissent (lot 4b) fait-il disparaître le surcoût de +30 s du lot 4, sans perte de réussite
  visible ? Protocole écrit avant le lancement : fiche `quality/allegement-regles-fin-de-tache`, section
  « Protocole de la remesure du lot 4b ».
- **Deux versions d'ai_context** : A = `27c7970`, le `main` juste avant la fusion du lot 4b (parent 1 de
  cette fusion) ; B = `9e18e59`, la fusion du lot 4b. Contrôles faits avant tout essai :
  `git diff --stat A B` ne liste que les 41 fichiers du lot 4b (règles, gabarits, test, fiches et
  worklogs, CHANGELOG, preuves de revue) ; `git diff --quiet A B -- tests/bench` rend 0 (harnais
  identique) ; entre `9d3c31c` et A, `tests/bench` ne diffère que par l'analyseur de coût et son test.
- **Écart au protocole d'origine.** La consigne de départ prévoyait A = `9d3c31c` (fusion du lot 4). Mais
  `main` a reçu d'autres fusions depuis (option de chantier autonome d'`aic-dev` en deux fusions,
  inventaire des arrêts humains, rapport du lot 4), et `git diff 9d3c31c 9e18e59` ne serait plus le seul
  lot 4b. A est donc `27c7970`, comme la fiche le documente avant le lancement. Ces fusions sont
  identiques dans A et B : elles ne touchent pas l'écart B − A, mais elles expliquent en partie que les
  chiffres absolus de A diffèrent de ceux du B de la campagne du lot 4 (162,4 s contre 175,9 s).
- **Harnais** : worktree détaché à B, qui contient `22aa948` (le refus « modèle saturé » est classé en
  erreur d'infrastructure) ; copies d'ai_context de noms distincts et de même longueur
  (`aic-avant-lot4b`, `aic-apres-lot4b`).
- **Un seul lancement** pour les deux versions ; l'ordre des 96 essais est tiré au hasard sur l'ensemble,
  ce qui répartit la dérive du fournisseur dans le temps sur les deux bras.
- **Matrice** : 2 versions × 4 exercices (`tests/bench/pilot-tasks`, 0006 à 0009) × 2 conditions
  (`with`, `without`) × 6 répétitions = **96 essais**, 24 par bras. Graine 42, délai de 300 s. Les quatre
  exercices finissent en « Modification vérifiée » (ils écrivent `BENCH_RESULT.json` sans demander de
  commit).
- **Comparaison** : `with` B contre `with` A. Les deux bras `without` (couche retirée, presque
  identiques) servent de témoin de bruit.
- **Agent** : Codex CLI 0.154.0, `gpt-5.6-sol`, réflexion `medium`, même lanceur et même configuration que
  la campagne du lot 4 (empreintes inchangées : configuration `a7abd62e…`, lanceur Codex
  `04e15939…`), profil neuf par essai, réseau des commandes coupé, hooks désactivés. Le modèle a été
  sondé juste avant par un appel réel minimal : il répond. Les 96 en-têtes de session confirment
  `gpt-5.6-sol`, la réflexion `medium` et l'absence d'approbation interactive ; les 96 identifiants de
  session sont distincts. Aucune clé API ni achat de crédits.
- **Règle de relance** : plus de 3 dépassements de délai sur le bras A auraient imposé de relancer les
  deux bras à 600 s. Le bras A en compte 1 : pas de relance.
- **Déroulé** : sonde du modèle et répétition sans agent vers 1 h 37 le 24/11 (dates des fichiers) ; fin de la campagne à 3 h 51
  (état du superviseur : sortie 0, 96 cellules, non stoppée).

## Validité de la campagne

Le paquet de preuves est complet (`status: complete`, sortie 0) et `--verify-evidence` rend `VERIFY OK`
sur 707 fichiers. Aucune erreur d'infrastructure (`agent_infra_error`), aucune vérité terrain invalide
(`task_invalid`), aucun refus du fournisseur : les seules mentions de saturation trouvées dans les journaux
sont du texte de documentation lu par l'agent (le journal de la fiche du banc, dans 4 essais). Le
superviseur n'a jamais arrêté la campagne. L'analyse publiée se recalcule à l'octet près à partir du paquet
(`cmp`). **La campagne est probante au sens du protocole.**

## Résultats par bras

| Bras | Réussite | Wilson 95 % | Durée moyenne | Durée médiane | Jetons moyens (médiane, essais mesurés) | Commandes moyennes (médiane) |
|---|---:|---:|---:|---:|---:|---:|
| `with` A (lot 4, liste complète) | 23 sur 24 | 79,8 – 99,3 % | 162,4 s | 160,0 s | 33 435 (32 949, 23) | 20,2 (18,5) |
| `with` B (lot 4b, liste réduite) | 24 sur 24 | 86,2 – 100 % | 83,9 s | 78,5 s | 19 542 (18 370, 24) | 9,4 (9,0) |
| `without` A | 24 sur 24 | 86,2 – 100 % | 45,9 s | 34,5 s | 9 823 (9 250, 24) | 3,8 (3,0) |
| `without` B | 24 sur 24 | 86,2 – 100 % | 41,4 s | 32,0 s | 9 002 (7 899, 24) | 3,5 (3,0) |

Durée moyenne par exercice :

| Exercice | `with` A | `with` B | `without` A | `without` B |
|---|---:|---:|---:|---:|
| Retrouver une décision actuelle (0006) | 99,5 s | 47,0 s | 24,8 s | 25,5 s |
| Corriger une régression (0007) | 209,7 s | 130,5 s | 81,8 s | 68,8 s |
| Écarter une règle périmée (0008) | 142,0 s | 65,5 s | 28,8 s | 26,2 s |
| Modifier dans un périmètre imposé (0009) | 198,3 s | 92,7 s | 48,0 s | 45,0 s |

Réussite par exercice : seul `with` A échoue, une fois, sur 0007 (dépassement du délai). Les autres bras
réussissent tout.

## Écarts B − A

Moyennes des moyennes par exercice. Intervalles approchés par rééchantillonnage stratifié par exercice
(10 000 tirages, graine 42, percentiles 2,5 et 97,5), calculés par le script versionné
[`tests/bench/cost_analysis.py`](../../../tests/bench/cost_analysis.py). Réussite : Newcombe, méthode 10.
Ici B − A est négatif quand B coûte moins que A.

| Mesure | `with` B − `with` A | Intervalle | Témoin : `without` B − `without` A | Intervalle |
|---|---:|---:|---:|---:|
| Durée moyenne | **−78,5 s** | −94,6 à −62,8 | −4,5 s | −11,4 à +1,3 |
| Durée médiane | −81,5 s | −95,5 à −65,5 | −2,5 s | −8,5 à +1,5 |
| Commandes | **−10,75** | −14,25 à −7,67 | −0,3 | −1,0 à +0,3 |
| — avant l'écriture du résultat | −1,1 | −2,5 à +0,3 | 0,0 | −0,2 à +0,3 |
| — après l'écriture du résultat | −9,6 | −12,5 à −6,9 | −0,4 | −1,0 à +0,1 |
| Jetons (essais mesurés) | **−13 968** | −17 529 à −10 256 | −821 | −2 391 à +817 |
| Lancements de scripts `check-*` | −6,3 | −8,5 à −4,1 | 0 | 0 à 0 |
| Réussite | +4,2 points | −10,1 à +20,2 | 0,0 point | −13,8 à +13,8 |

Lecture :

- Durée, commandes, jetons : l'intervalle exclut zéro et le témoin est centré sur zéro. L'économie est
  nette. Avant l'écriture du résultat, l'écart (−1,1 commande) n'est pas distinguable de zéro : l'économie
  se joue après.
- Jetons : moyenne des moyennes par exercice, sur les essais qui ont un compteur (l'essai coupé de A n'en
  a pas) ; la soustraction des moyennes brutes donne −13 893.
- Durées plafonnées à 300 s : A a un essai coupé, B aucun. Le plafond ramène la durée de cet essai de A
  vers le bas : l'écart de durée est donc probablement sous-estimé en valeur absolue, sans que ce soit
  garanti.
- L'économie touche tous les exercices : la durée moyenne de `with` baisse de 52,5 s sur 0006, 79,2 s
  sur 0007, 76,5 s sur 0008 et 105,7 s sur 0009 (tableau par exercice).
- Réussite : B ne perd rien ; l'écart (+4,2 points) a un intervalle qui contient zéro et ne prouve pas un
  gain. Avec 24 essais par bras, seuls des écarts d'environ 21 à 29 points sont visibles.

## Mécanisme : ce que l'agent fait en fin de tâche

Comptes par essai, sur les 24 essais `with` de chaque version (aucun contrôle dans les bras `without`).
Les sources sont les mêmes que dans le rapport du lot 4, toutes calculées par le script :

- **lecture de la procédure** : une commande de lecture (`sed`, `cat`, `nl`, `rg`…) prend
  `quality-gate.md` en argument ;
- **appels repérés** : le script est en position de commande dans une commande de l'agent (découpage
  façon shell) ; cette mesure compte aussi les appels derrière `&&`, `||` ou dans un `if`, et manque ceux
  passés par une variable ou une boucle ;
- **exécutions observées** : le journal contient la ligne que le script imprime lui-même. C'est la
  mesure de ce qui a vraiment tourné, boucles comprises : elle dépasse donc les appels repérés.

| Ce que fait l'agent | `with` A (lot 4) | `with` B (lot 4b) |
|---|---:|---:|
| Non-régression exécutée (`check-baseline-regression.sh`, appels repérés) | 0 | 0 |
| Suite complète (`tests/run-unit-tests.sh`) appelée | 0 | 0 |
| Lit la procédure de validation (`quality-gate.md`) | 24 essais | 16 essais |
| Appelle au moins un script `check-*` | 17 essais | 0 |
| Appels de scripts `check-*` par essai (moyenne) | 6,3 | 0 |
| Preuve de relecture : appels repérés (essais, appels) | 14 essais, 17 appels | 0 |
| Preuve de relecture : exécutions observées | 20 essais, toutes `error reason=empreinte-indisponible` | 0 |
| Dérive des gabarits : appels repérés | 19 essais, 26 appels | 0 |
| Dérive des gabarits : exécutions observées | 21 essais, toutes `❌ copier introuvable` | 0 |
| Hygiène du texte : appels repérés | 9 essais, 11 appels | 0 |
| Hygiène du texte : exécutions observées | 9 essais, tous arrêtés (`Abort trap`) | 0 |
| Autres scripts `check-*` (appels, tous essais) | 18 `check-feature-docs`, 17 `check-touches-breadth`, 14 `check-features`, 11 `check-feature-freshness`, et d'autres | 0 |
| Scripts de recherche (`docs-search`, `features-for-path`, `features-search`) | 7, 9, 3 appels | 7, 4, 3 appels |
| Appels conditionnels (derrière `&&`, `||`, `if`) | 27 | 0 |

- **La règle du lot 4b est suivie à la lettre.** B lit encore la procédure dans les deux tiers des
  essais (tous les essais de 0007 et de 0009, 3 de 0008, 1 de 0006), mais n'exécute aucun contrôle retiré.
  Dans A, la lecture est systématique et suivie d'un déroulé : l'agent lance les contrôles de la liste
  du lot 4, comme dans le B de la campagne du lot 4 (relecture 20 essais contre 17, dérive 21 contre 18,
  hygiène 9 contre 12, lecture de la procédure 24 contre 22). **Hypothèse** (déjà posée au lot 4) : une
  liste explicite de contrôles dans la procédure est déroulée à chaque fin de tâche ; quand la liste ne
  demande plus que deux actions, l'agent s'arrête là.
- **Dans A, aucun contrôle ne rend de verdict sur le banc** : toutes les exécutions observées finissent
  sur une erreur d'environnement du bac à sable (empreinte du delta impossible, Copier absent, arrêt de
  Perl). L'économie de B est donc celle d'appels qui n'aboutissaient pas, pas celle de contrôles
  concluants ; dans un vrai dépôt, ces contrôles rendraient un verdict et leur coût réel peut différer
  dans un sens ou dans l'autre.
- **Une ligne `BASELINE:` dans A n'est pas une exécution.** L'essai 0008, répétition 4 de `with` A, contient
  `BASELINE: non lancée — réservée à « Prêt à livrer »` ; c'est une commande `printf` écrite par l'agent
  lui-même, le script de non-régression n'est lancé dans aucun essai (0 appel repéré). L'analyse la
  signale dans son champ `cells_with_outcome` parce qu'elle commence comme la sortie du script ; elle n'est
  pas comptée dans le tableau ci-dessus. C'est le seul cas de ce genre trouvé.
- **Tests du périmètre.** Le lot 4b garde cette action dans la liste de l'agent, mais le banc ne la
  mesure pas : voir « Conclusion », « Ce que la mesure ne dit pas ».

## Limites

- **Le banc ne voit pas les garanties du lot 4b.** Les hooks de fin de tour sont désactivés (`--disable
  hooks`) et « Prêt à livrer » n'est jamais atteint : on mesure ce que l'agent cesse de faire, pas ce qui
  prend le relais. La garantie est établie par lecture du code et des tests statiques (fiche,
  section « Lot 4b »). Risque accepté avec la décision, déjà écrit dans la fiche : une modification
  laissée sans commit n'a plus, avant « Prêt à livrer », ni preuve de relecture, ni contrôle des
  gabarits, ni contrôle des contrats de fiche ; Codex sans hooks n'a pas de contrôle de fraîcheur avant le
  commit.
- **Banc où les contrôles échouent tous** : preuve de relecture, dérive des gabarits et hygiène du texte
  s'arrêtent sur une erreur d'environnement dans A. L'économie mesurée est celle d'appels qui échouent,
  pas de contrôles qui concluent.
- **Banc où la base de la non-régression ne se crée pas** (`base-non-creee`) et exercices sans suite de
  tests : ni le coût d'une suite complète, ni l'exécution des tests du périmètre n'apparaissent. Ce banc
  ne mesure pas le gain du lot 4, ni l'action de tests gardée par le lot 4b.
- **Deux versions comparées, une base de A décalée** : A n'est pas `9d3c31c` comme prévu (voir « Expérience
  et portée ») ; l'écart B − A reste celui du lot 4b seul, mais les valeurs de A ne sont pas celles de la
  campagne du lot 4.
- **Un seul dépôt, quatre exercices courts, un seul modèle** : le résultat ne se généralise ni aux
  tâches longues, ni à `bob-cadrage`, ni à Claude.
- **24 essais par bras** : seuls des écarts de réussite d'environ 21 à 29 points sont visibles. L'absence
  d'écart de réussite n'est pas une preuve d'absence de perte.
- **Intervalles approchés et descriptifs** : 6 essais par exercice et par bras ; l'ordre aléatoire des
  essais n'est pas apparié entre bras. Les surcoûts résiduels de B (`with` moins `without`) sont de
  simples différences de moyennes, sans intervalle.
- **Un essai coupé dans A** : 300 s plafonnés, 47 commandes, pas de compteur de jetons. Sa durée est
  sous-estimée.
- **Commandes comptées dans le journal** : une commande = une ligne `/bin/zsh -c`. Les 96 premières
  écritures de `BENCH_RESULT.json` viennent d'un bloc de modification de fichier (`apply patch`), aucune
  d'une commande shell. Les 96 journaux se découpent sans erreur (0 commande non analysée).
  Les exécutions sont lues dans les lignes que les scripts impriment ; un document lu par l'agent qui
  commencerait par le même texte serait compté à tort. Un cas de ce genre existe ici, relevé ci-dessus
  (la ligne `BASELINE:` imprimée par l'agent) ; il n'entre pas dans les comptes du tableau.

## Preuves conservées

- Publiées : [résultats bruts](2026-11-24-mesure-lot4b-protections-reduites-results.tsv)
  (chemins des copies remplacés par `<tmp>`), [analyse calculée](2026-11-24-mesure-lot4b-protections-reduites-analysis.json)
  (sortie du script, détail par essai), [copie du manifeste scellé](2026-11-24-mesure-lot4b-protections-reduites-manifest.json),
  et le [script d'analyse](../../../tests/bench/cost_analysis.py), testé par
  `tests/unit/test-bench-cost-analysis.sh` et rejouable sur le paquet de preuves :
  `python3 tests/bench/cost_analysis.py <paquet> --a-name aic-avant-lot4b --b-name aic-apres-lot4b --draws 10000 --seed 42`.
- Locales, non versionnées : paquet de preuves complet (manifeste, matrice, 96 dossiers d'essai, entrées
  scellées), superviseur, journaux de lancement, plan, sonde du modèle et répétition sans agent, dans
  `docs/benchmarks/runs/local-preparation-20261017-3093kqz7/`.
- Identifiant de campagne : `2026-11-24-macos-gpt56-medium-lot4b-protections-reduites`.
- Empreintes SHA-256 : voir « Rejouer l'analyse » ci-dessous.

## Rejouer l'analyse

Le paquet de preuves reste privé (les journaux contiennent le contenu du dépôt et des chemins de la
machine), mais il est scellé : son manifeste, publié ici, donne l'empreinte SHA-256 de chacun des 707
fichiers, dont les 96 journaux `agent.stderr.log`, et `--verify-evidence` contrôle ces empreintes. Sans le
paquet, on peut vérifier le TSV et le JSON publiés et leur lien au manifeste ; les comptes tirés des
journaux (commandes, appels, exécutions) ne se recalculent qu'avec le paquet. Empreintes SHA-256 :

| Fichier | SHA-256 |
|---|---|
| `manifest.json` du paquet privé (scelle les 96 journaux) | `fda7c773dcaec1da58a2d0ce6f2fa39b500345bc3112f5453df2437e43e52ca0` |
| [Copie publiée du manifeste](2026-11-24-mesure-lot4b-protections-reduites-manifest.json) (deux chemins personnels de la configuration du lanceur remplacés par `<home>`, rien d'autre) | `81ec9631aebc7620926f2376b3d739701eb82d6ca702b05fb025e6a442a93dbe` |
| Script d'analyse `tests/bench/cost_analysis.py` utilisé | `9de55ee0f7ed856040b49800c8be5dd127afc3a916a4b0c4475b8f8b5ef50825` |
| `results.tsv` du paquet, identique au TSV publié | `99740b7bcc9a61160b3df5d5875bda1cb8942f94fa7658e3dbd0b549c7862b9a` |
| Analyse JSON publiée | `d33a8ce834ec6ebd5463fdab465acb30dfc778ee4d20930db8fbe01d84f8bf03` |

Avec le paquet : `bash tests/bench/run-bench.sh --verify-evidence <paquet>` (707 fichiers, `VERIFY OK`),
puis la commande de « Preuves conservées » avec le script de ce commit redonne le JSON publié à l'octet
près (vérifié avec `cmp`).
