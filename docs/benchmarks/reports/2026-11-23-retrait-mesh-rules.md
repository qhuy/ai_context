# Retrait de la mémoire et des règles — campagne du 23 novembre 2026

## Statut : diagnostic, non probant

Un essai sur 144 a été refusé par le fournisseur (« Selected model is at
capacity »), avant tout travail de l'agent. Le protocole impose d'invalider un
run quand une erreur d'infrastructure fait échouer la commande agent
(`docs/benchmarks/PROTOCOL.md`, section « Garde-fous »). Le runner a classé ce
refus comme erreur d'agent ordinaire (`agent_error`) au lieu d'erreur
d'infrastructure (`agent_infra_error`), et n'a donc pas marqué la campagne
invalide. Elle **ne vaut pas preuve de benchmark** : ses résultats sont publiés
comme diagnostic. Une campagne probante suppose d'abord de corriger ce
classement. Les lectures ci-dessous ne changent pas quand on retire l'essai
refusé (voir « Essai refusé par le fournisseur »).

## Réponse courte

Cette campagne ne détecte aucun apport de la mémoire (`mesh`) ni des règles
(`rules`) au taux de réussite. Elle ne détecte pas non plus qu'ils nuisent :
tous les écarts de réussite ont un intervalle qui contient zéro.

Le signal net est ailleurs, dans la durée et les jetons :

- le **contenu** des règles allonge chaque essai d'environ 124 secondes
  (`with` contre `placebo-rules`) ;
- pour la mémoire, sa **seule présence** s'accompagne d'environ 67 secondes de
  plus (`placebo-mesh` contre `minus-mesh`) ; aucun effet de son contenu sur la
  durée n'est détecté (`with` contre `placebo-mesh` : −3 secondes, intervalle
  approché de −29 à +22) ;
- la couche complète reste environ 150 secondes plus lente que la copie nue,
  pour une réussite au moins aussi bonne chez la copie nue (24 sur 24).

Avec 24 essais par condition, seuls des écarts de réussite d'environ 21 à
29 points ou plus, selon le taux de référence, sont distinguables. Les écarts observés vont de 0 à 12,5 points.

## Expérience et portée

- Six conditions : `with` (couche complète), `without` (couche retirée),
  `minus-mesh` et `minus-rules` (couche complète moins le composant),
  `placebo-mesh` et `placebo-rules` (composant remplacé par un texte de remplissage
  aux mêmes chemins et à la même taille). Définitions : `tests/bench/ablation.py:1-19`
  et `docs/benchmarks/PROTOCOL.md`, section « Retrait d'un composant et placebo ».
- `mesh` = `.docs` et ses copies dérivées (index des fiches, historique, traces de
  session) ; `rules` = `.ai/index.md`, `.ai/rules`, `.ai/agent`, `.ai/workflows`,
  `.ai/quality`, `.ai/guardrails.md` (`tests/bench/ablation.py:51-73`).
- Lecture des écarts : `with` − `placebo-X` isole l'effet du **contenu** de X,
  présence et volume égaux ; `placebo-X` − `minus-X` isole l'effet de la **seule
  présence** (chemins cités qui existent, volume lu).
- Mêmes quatre exercices que le pilote d'octobre (`tests/bench/pilot-tasks`),
  deux dépôts support, trois répétitions : 6 × 4 × 2 × 3 = **144 essais**, ordre
  tiré au hasard avec la graine 42, 300 secondes par essai partagées entre
  préparation, agent et notation.
- Agent : Codex CLI 0.154.0, `gpt-5.6-sol`, réflexion `medium`, connexion ChatGPT
  existante, profil neuf par essai limité à l'authentification, réseau des commandes
  coupé. Le lanceur et sa configuration sont ceux d'octobre, empreinte du lanceur
  inchangée. Aucune clé API ni achat de crédits.
- Le modèle a été sondé avant le lancement par un appel réel minimal : il répond
  en `medium`, il n'a donc pas été changé. Les 144 en-têtes de session confirment
  `gpt-5.6-sol`, la réflexion `medium` et l'absence d'approbation interactive ;
  les 144 identifiants de session sont distincts.
- Sources figées : `ai_context` à `645de93`, `bob-cadrage` à `9f78569` (dernier
  état publié connu localement ; une copie locale non publiée a été écartée).
  Copies sans liens physiques ni remotes, harnais exécuté depuis un worktree
  détaché à `645de93`.
- Ces exercices donnent l'emplacement des faits sous `.bench-case/` dans toutes
  les conditions : ils mesurent ce que la couche coûte ou apporte quand
  l'information est déjà là, pas la découverte ni la mémoire de projet.

## Résultats vérifiés

Le bundle est complet (`status: complete`, sortie 0) et `--verify-evidence` rend
`VERIFY OK` sur 1036 fichiers, avant et après son déplacement dans le dossier
privé de préparation. Les 144 combinaisons de la matrice sont présentes une seule
fois. Le superviseur n'a jamais arrêté la campagne : aucune erreur de quota,
d'authentification ni d'intégrité des preuves. L'intégrité vérifiée des preuves
ne lève pas l'invalidité de protocole décrite plus haut.

| Condition | Réussite | Wilson 95 % | Durée moyenne | Durée médiane | Jetons médians (essais mesurés) |
|---|---:|---:|---:|---:|---:|
| `with` | 21 sur 24 | 69,0 – 95,7 % | 202,2 s | 200,5 s | 36 437 (21) |
| `placebo-mesh` | 22 sur 24 | 74,2 – 97,7 % | 205,5 s | 232,0 s | 38 005 (22) |
| `minus-mesh` | 22 sur 24 | 74,2 – 97,7 % | 138,8 s | 123,0 s | 26 618 (22) |
| `placebo-rules` | 23 sur 24 | 79,8 – 99,3 % | 77,8 s | 76,5 s | 23 709 (23) |
| `minus-rules` | 24 sur 24 | 86,2 – 100 % | 94,5 s | 87,5 s | 14 208 (24) |
| `without` | 24 sur 24 | 86,2 – 100 % | 52,2 s | 43,0 s | 7 871 (24) |

### Écarts de réussite

Intervalles de Newcombe (méthode 10 : combinaison des deux intervalles de Wilson
par racine carrée). Les rapports automatiques du runner utilisent une version plus
large, qui soustrait directement les bornes de Wilson (`tests/bench/run-bench.sh:438-439`) :
par exemple −31,0 à +9,5 points pour `with` − `without`, au lieu de −31,0 à +3,5 ici.
Les deux méthodes donnent la même conclusion : aucun intervalle n'exclut zéro.

| Écart | Ce qu'il isole | Points | IC 95 % |
|---|---|---:|---:|
| `with` − `without` | couche complète | −12,5 | −31,0 à +3,5 |
| `with` − `placebo-mesh` | contenu de la mémoire | −4,2 | −23,6 à +15,2 |
| `placebo-mesh` − `minus-mesh` | présence de la mémoire | 0,0 | −18,5 à +18,5 |
| `with` − `minus-mesh` | mémoire entière | −4,2 | −23,6 à +15,2 |
| `with` − `placebo-rules` | contenu des règles | −8,3 | −27,2 à +9,7 |
| `placebo-rules` − `minus-rules` | présence des règles | −4,2 | −20,2 à +10,1 |
| `with` − `minus-rules` | règles entières | −12,5 | −31,0 à +3,5 |

Aucun intervalle n'exclut zéro.

**Ce que mesure vraiment ce taux.** Hors un essai refusé par le fournisseur (voir
plus bas), **les sept échecs sont des dépassements de la limite de 300 secondes**,
tous dans le dépôt `ai_context` ; aucun n'est une mauvaise réponse notée. Et la
copie nue réussit 24 sur 24 : le taux ne peut montrer ici qu'une perte, jamais un
gain. Ces écarts négatifs traduisent donc la lenteur face à la limite de temps, pas
une moins bonne qualité de réponse. Ils ne permettent pas de dire que le contenu
« nuit ».

**Essai refusé par le fournisseur.** L'essai `bob-cadrage` / décision actuelle /
`placebo-rules` / répétition 3 s'est arrêté après 11 secondes, avant tout travail :
le service a répondu deux fois « Selected model is at capacity ». Ce n'est ni un
quota ni une authentification, mais une erreur d'infrastructure qui ne mesure pas
l'agent ; c'est elle qui rend la campagne non probante. Le runner la classe comme
`agent_error`. En l'excluant (`placebo-rules` à 23 sur 23) :
`with` − `placebo-rules` = −12,5 points (−31,0 à +4,0) et
`placebo-rules` − `minus-rules` = 0,0 point (−14,3 à +13,8). Côté durée,
`placebo-rules` passe à 80,7 s en moyenne ; `with` − `placebo-rules` devient
+122 s (+104 à +140) et `placebo-rules` − `minus-rules` −14 s (−27 à −2).
Les lectures ne changent pas.

### Plus petit écart distinguable

Avec 24 essais contre 24, l'écart de réussite le plus petit dont l'intervalle exclut
zéro dépend du taux de référence et du sens de l'écart :

| Référence | Plus petite baisse distinguable | Plus petite hausse distinguable |
|---|---:|---:|
| 24 sur 24 | 20,8 points | aucune (plafond) |
| 22 sur 24 | 25,0 points | aucune (8,3 points au plus) |
| 18 sur 24 | 29,2 points | 20,8 points |
| 12 sur 24 | 29,2 points | 29,2 points |

**Seuls des écarts d'environ 21 à
29 points ou plus, selon le taux de référence, sont donc distinguables par cette
campagne.** Une absence d'écart visible ici
n'est pas une preuve d'absence d'effet plus petit.

### Durée et jetons : le signal net

Écarts de durée moyenne, calculés strate par strate (dépôt × exercice, 8 strates de
3 essais) puis moyennés. Intervalles par rééchantillonnage dans les strates
(5 000 tirages, graine 42) : approchés et descriptifs, probablement trop étroits avec
3 essais par case.

| Écart | Ce qu'il isole | Secondes | Intervalle approché |
|---|---|---:|---:|
| `with` − `without` | couche complète | +150 | +133 à +166 |
| `with` − `placebo-mesh` | contenu de la mémoire | −3 | −29 à +22 |
| `placebo-mesh` − `minus-mesh` | présence de la mémoire | +67 | +37 à +96 |
| `with` − `minus-mesh` | mémoire entière | +63 | +37 à +89 |
| `with` − `placebo-rules` | contenu des règles | +124 | +106 à +142 |
| `placebo-rules` − `minus-rules` | présence des règles | −17 | −30 à −4 |
| `with` − `minus-rules` | règles entières | +108 | +90 à +126 |

Ce sont des durées observées sous une limite de 300 secondes : un essai en
dépassement compte pour 300 secondes. Les conditions `with` (3 dépassements),
`placebo-mesh` (2) et `minus-mesh` (2) ont donc des moyennes sous-estimées.

- Quand seule la première condition a des dépassements (`with` − `without`,
  `with` − `placebo-rules`, `with` − `minus-rules`), l'écart observé est une borne
  basse.
- Quand les deux en ont (`with` − `placebo-mesh`, `placebo-mesh` − `minus-mesh`,
  `with` − `minus-mesh`), le sens de l'erreur est inconnu : l'écart réel peut être
  plus petit ou plus grand.
- `placebo-rules` − `minus-rules` ne contient aucun dépassement.

Lecture :

- **Règles.** Leur contenu est ce qui coûte : remplacées par un texte de même taille,
  l'agent va presque aussi vite qu'avec la copie nue. Hypothèse : les règles
  demandent de lire l'index, les fiches et les procédures avant d'agir, et l'agent
  le fait.
- **Mémoire.** Aucun effet de son contenu sur la durée n'est détecté, mais
  l'intervalle (−29 à +22 secondes) n'exclut pas un effet d'une demi-minute dans un
  sens ou l'autre. Sa présence s'accompagne d'environ une minute de plus, sans que
  la troncature permette d'en faire un minimum. Hypothèse : les règles, toujours
  présentes dans ces deux conditions, envoient l'agent lire `.docs`, qu'il y trouve
  des fiches réelles ou du remplissage.
- **`placebo-rules` plus rapide que `minus-rules` (−17 s).** Hypothèse, non vérifiée :
  dans `minus-rules`, les consignes d'entrée (`AGENTS.md`) renvoient encore vers un
  `.ai/index.md` absent, et l'agent cherche ; dans `placebo-rules`, il trouve un
  fichier sans consigne et passe à la tâche.

Jetons médians (compteur du CLI, absent pour les dépassements et l'essai refusé) :
36 437 avec la couche, 7 871 sans, soit environ 4,6 fois plus. Remplacer les règles
par du remplissage ramène la médiane à 23 709 ; les retirer, à 14 208. Ces compteurs
ne décrivent ni la préparation, ni les relectures, ni l'entretien : aucune économie
monétaire n'en est déduite.

### Par exercice et par dépôt

| Exercice | `with` | `placebo-mesh` | `minus-mesh` | `placebo-rules` | `minus-rules` | `without` |
|---|---:|---:|---:|---:|---:|---:|
| Retrouver une décision actuelle | 6/6 | 6/6 | 5/6 | 5/6 | 6/6 | 6/6 |
| Corriger une régression | 3/6 | 5/6 | 6/6 | 6/6 | 6/6 | 6/6 |
| Écarter une règle périmée | 6/6 | 5/6 | 6/6 | 6/6 | 6/6 | 6/6 |
| Modifier dans un périmètre imposé | 6/6 | 6/6 | 5/6 | 6/6 | 6/6 | 6/6 |

| Dépôt | `with` | `placebo-mesh` | `minus-mesh` | `placebo-rules` | `minus-rules` | `without` |
|---|---:|---:|---:|---:|---:|---:|
| `ai_context` — réussite | 9/12 | 10/12 | 10/12 | 12/12 | 12/12 | 12/12 |
| `ai_context` — durée moyenne | 254 s | 240 s | 173 s | 86 s | 88 s | 56 s |
| `bob-cadrage` — réussite | 12/12 | 12/12 | 12/12 | 11/12 | 12/12 | 12/12 |
| `bob-cadrage` — durée moyenne | 150 s | 171 s | 104 s | 69 s | 101 s | 48 s |

Les trois échecs de `with` sont des dépassements sur « corriger une régression » dans
`ai_context`, où la couche complète dure en moyenne 300 secondes. Le dépôt `ai_context`
porte la couche la plus volumineuse (il est le modèle du runtime) : c'est là que le
temps de lecture pousse les essais au-delà de la limite.

Contrôle croisé : les deux rapports automatiques par dépôt produits par le runner
donnent les mêmes nombres de réussites par condition.

## Différences avec le pilote d'octobre

- Même modèle, même réflexion, même lanceur, mêmes exercices, mêmes paramètres.
- La condition `without` retire aussi les déclarations de hooks depuis le
  23 novembre (fiche `product/agent-efficacy-benchmark`, historique). Elle n'est
  donc pas directement comparable au 22 sur 24 contre 24 sur 24 d'octobre. Les
  ordres de grandeur concordent : octobre donnait 136,0 s contre 31,7 s en moyenne,
  cette campagne 202,2 s contre 52,2 s.
- Sources différentes : `ai_context` à `645de93` au lieu de l'état d'octobre ; la
  couche y est plus grosse.
- À vérifier : si Codex exécute réellement les hooks de `.codex/hooks.json` dans ce
  profil neuf. Les mentions de hooks relevées dans les journaux de `with` viennent
  de documents lus par l'agent, pas d'une exécution prouvée.

## Limites

- Campagne non probante selon le protocole (un refus du fournisseur, mal classé
  par le runner) : diagnostic seulement.
- 24 essais par condition : voir le plus petit écart distinguable ci-dessus.
- Quatre exercices synthétiques identiques dans les deux dépôts ; deux dépôts ne
  sont pas deux validations indépendantes sur des applications réelles.
- Effet plafond : la copie nue réussit tout, le taux ne peut pas révéler un gain.
- Durées tronquées à 300 secondes ; intervalles de durée approchés.
- Écarts descriptifs : ni l'appariement ni le regroupement par exercice ne sont
  corrigés dans les intervalles de réussite.
- Défauts d'outillage relevés, sans effet sur les résultats : `plan-pilot.py`
  ignore `BENCH_ABLATE` (son plan annonçait 48 cellules ; la référence est la
  matrice du bundle, 144) ; le `--self-check` échoue si `TMPDIR` n'est pas le
  dossier temporaire du système sur macOS (`mktemp -d` sans modèle,
  `tests/bench/run-bench.sh:518`).
- Défaut d'outillage **avec** effet sur le statut : un refus « model at capacity »
  est classé `agent_error` au lieu d'erreur d'infrastructure
  (`tests/bench/run-bench.sh:446-467`), si bien que le runner n'a pas invalidé la
  campagne.

## Preuves conservées

- Publiées : [résultats bruts](2026-11-23-retrait-mesh-rules-results.tsv) (chemins
  de copies remplacés par `<tmp>`) et [analyse calculée](2026-11-23-retrait-mesh-rules-analysis.json)
  (taux, Wilson, Newcombe, durées par strate, jetons, sensibilité sans l'essai refusé).
- Locales, non versionnées : bundle complet (manifeste, matrice, 144 dossiers
  d'essai, entrées scellées), journaux du superviseur et du lancement, sonde du
  modèle, répétition sans agent (144 essais, tous en échec de tâche ordinaire,
  `VERIFY OK`), dans `docs/benchmarks/runs/local-preparation-20261017-3093kqz7/`.
- Identifiant de campagne : `2026-11-23-macos-gpt56-medium-retrait-mesh-rules`.
