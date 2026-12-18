---
frame_id: "2026-12-10-allegement-suite-complete"
status: "done"
scope_probable: "quality"
route: "feature"
level: "high"
evidence: "Mesures du 2026-12-10 sur le poste du mainteneur (16 cœurs, Docker actif, une machine virtuelle Windows active) : 19 tests longs joués un par un ; journaux .rc de 37 suites complètes du 3 au 9 décembre ; /usr/bin/time et sample sur la suite de conformité ; essais des 176 variantes en file glissante, hors dépôt ; rejeu de la suite sur trois anciens états du dépôt. Détail au § Mesures."
next_hint: "Lots 1 et 2 faits et vérifiés le 2026-12-10 sur la branche ccr-903b811a-vbuab1 : suite complète de 1 573 s à 548-593 s (trois suites vertes sous dix minutes). Lot 1 commité (074302be). Reste à décider : l'option 3 (travail sur test-starter-engine, qui borne désormais la suite)."
created_at: "2026-12-10"
updated_at: "2026-12-10"
---

# Cadrage — alléger la suite complète de tests

## Intention

Demande de Huy, le 2026-12-09 : une correction de quinze lignes (commit `6e9b45d9`) a demandé
26 minutes de suite complète avant de pouvoir être livrée. Il veut ramener ce délai à quelque
chose de raisonnable, sans retirer aucune protection.

Reformulation : la suite complète (`bash tests/run-unit-tests.sh`) doit rester la preuve exigée
avant tout commit (`.ai/workflows/quality-gate.md:62`), mais elle ne doit plus coûter une
demi-heure pour un petit changement. La fiche `quality/gate-rapide` promettait une suite bornée
par son test le plus long, alors d'environ 40 secondes (`gate-rapide.md:203`).

Problème réel, établi par la mesure : la suite n'est pas lente dans son ensemble. Elle attend
**un seul test**, `tests/unit/test-starter-api-contract.sh`, et ce test est lent à cause d'**une
recherche répétée** dans le programme qu'il exerce, pas à cause du nombre de ses contrôles.

## Niveau de cadrage

Niveau : `high`.

- La cause est dans du code livré aux projets consommateurs (`template/infra/conformance/`).
- Le lanceur de la suite et la règle de livraison sont des surfaces de contrôle du dépôt.
- Deux fiches et deux scopes sont concernés (`core` et `quality`).

## Objectif

- Une suite complète verte en moins de dix minutes sur le poste du mainteneur après le lot 1,
  mesurée sur trois exécutions, contre 26 minutes aujourd'hui.
- Aucun contrôle retiré : les 176 variantes défectueuses restent toutes jouées et toutes rouges
  sous l'exigence qu'elles violent.
- La fiche `quality/gate-rapide` dit de nouveau la vérité sur la durée, et un test qui dérive se
  voit dès la suite suivante.

## Non-objectifs

- Sélectionner les tests selon les fichiers modifiés, ou mémoriser les résultats test par test :
  déjà refusé (`gate-rapide.md:127-132`), aucun élément nouveau ne lève ce refus.
- Sortir des tests de la suite pour les jouer plus tard ou ailleurs.
- Changer la règle « suite complète avant tout commit ».
- Toucher aux suites des projets consommateurs.

Anti-objectif : une suite plus rapide parce qu'elle prouve moins.

## Mesures

Toutes les durées « seul » sont du 2026-12-10, un test à la fois, sur le poste du mainteneur.
Les durées « en parallèle » sont la moyenne des quatre suites complètes vertes du 2026-12-09
(12 h 34, 13 h 00, 13 h 58, 18 h 13), lues dans leurs fichiers `.rc`. La suite complète n'a pas
été relancée le 10 : quatre mesures de la veille existent, et une cinquième aurait chargé
26 minutes un poste partagé avec d'autres sessions.

### 1. Durée des tests longs, seuls puis en parallèle

| Test | Seul | En parallèle | Écart |
|---|---|---|---|
| `test-starter-api-contract` | 1 539 s | 1 494 s | −3 % |
| `test-starter-engine` | 444 s | 438 s | −1 % |
| `test-starter-dotnet-api` | 338 s | 313 s | −7 % |
| `test-tech-stack-presets` | 259 s | 260 s | 0 % |
| `test-dev-report` | 247 s | 304 s | +23 % |
| `test-dogfood-drift-extra` | 132 s | 205 s | +55 % |
| `test-dev-batch` | 114 s | 159 s | +39 % |
| `test-hook-index-bounded-refresh` | 99 s | 102 s | +3 % |
| `test-adverse-review` | 95 s | 120 s | +26 % |
| `test-starter-go-api` | 68 s | 121 s | +78 % |
| `test-project-overlay` | 65 s | 128 s | +97 % |
| `test-targeted-regressions` | 65 s | 123 s | +89 % |
| `test-starter-python-api` | 51 s | 101 s | +98 % |
| `test-knowledge-reference-review` | 42 s | 84 s | +100 % |
| `test-starter-flutter-app` | 41 s | 92 s | +124 % |
| `test-knowledge-copy-campaign` | 37 s | 66 s | +78 % |
| `test-aic-tmp` | 36 s | 69 s | +92 % |
| `test-knowledge-copy-control` | 34 s | 63 s | +85 % |
| `test-review-level` | 30 s | 65 s | +117 % |

Réserve : les cinq dernières mesures « seul » ont tourné pendant une pointe d'indexation du
disque par le système (charge moyenne de 18 au lieu de 4 à 6) ; elles sont peut-être un peu
hautes.

Constats :

- Les cinq tests les plus longs durent autant seuls qu'en parallèle : leur lenteur leur est
  propre. Le parallélisme ne ralentit que les tests courts, sans effet sur la durée de la suite.
- Suite du 2026-12-09 à 18 h 13 : 143 tests, 5 385 secondes cumulées, 1 573 secondes de durée.
  Dix-neuf tests dépassent une minute et pèsent 4 330 secondes, soit 80 % du cumul (le message
  de départ donnait 18 tests et 73 % ; le recomptage sur les fichiers `.rc` donne 19 et 80 %).
- Dans cette suite, 142 tests sur 143 étaient finis à 8 min 55 s (535 s). Les 17 minutes
  suivantes n'ont attendu que `test-starter-api-contract`.
- Les tests longs partent tard : le lanceur suit l'ordre alphabétique, et les tests `starter`
  n'ont démarré qu'entre 86 et 134 secondes après le début.
- Sur les 37 suites complètes dont les journaux restent sur le disque (du 3 au 9 décembre), les
  26 qui contiennent `test-starter-api-contract` l'ont toutes comme test le plus long, entre
  1 440 et 6 090 secondes.

### 2. Où part le temps dans `test-starter-api-contract` (1 539 s, seul)

| Étape | Durée | Part |
|---|---|---|
| Rendu `copier` et compilation Go | 6 s | 0,4 % |
| Tests unitaires Go, `go vet`, `gofmt` | 10 s | 0,6 % |
| Linter du contrat et ses 17 contrats fautifs | 1 s | 0,1 % |
| Suite jouée en file sur le serveur conforme (17 exécutions) | 190 s | 12 % |
| Suite contre une adresse (`run`) | 26 s | 2 % |
| Profils `core` et `full` (3 exécutions) | 92 s | 6 % |
| **176 variantes défectueuses, par lots de dix** | **1 014 s** | **66 %** |
| `make check` du projet rendu, sous Docker, deux fois | 198 s | 13 % |

Le rendu et la compilation ne comptent pas. Le temps part dans environ 200 exécutions complètes
de la suite de conformité.

Une exécution de la suite sur le serveur conforme, chronométrée par `/usr/bin/time -l` :

| Programme | Durée réelle | Temps de calcul | Contrôles verts |
|---|---|---|---|
| Actuel | 54,7 s | 34,0 s | 171 |
| Copie de travail A : passage en minuscules fait une seule fois par relecture | 47,1 s | 24,4 s | 171 |
| Copie de travail B : recherche dans les journaux neutralisée (plafond théorique, jamais une option) | 25,3 s | 3,0 s | 171 |

Cause prouvée : après chacun des 171 contrôles, `scanLogs` relit tout le journal du serveur,
le décode une seconde fois, puis y recherche chaque secret et chaque donnée personnelle connus
depuis le début ; pour chaque donnée personnelle, il repasse en plus tout le journal en
minuscules (`template/infra/conformance/logs.go:66-104`, appelé par `suite.go:194`). Le journal
et la liste des secrets grossissent ensemble : le coût croît comme le carré du nombre de
contrôles. Un échantillonnage de vingt secondes (`sample`) attribue environ 85 % du temps de
calcul à la recherche de sous-chaînes et au passage en minuscules. La copie B le confirme :
sans cette recherche, le calcul tombe de 34 à 3 secondes.

Plancher d'une exécution : environ 25 secondes, dû à des attentes fixes sur l'expiration réelle
de jetons de deux secondes (`cases_web.go:481`, `543`, `993` : 11 secondes par passe, deux
passes).

Deuxième cause, d'ordonnancement : les 176 variantes partent par lots de dix, et chaque lot
attend sa variante la plus lente (`test-starter-api-contract.sh:373-379`).

Essais des 176 variantes hors dépôt, seules sur le poste, verdicts comparés un à un :

| Essai | Durée de la phase | Variantes rouges comme attendu |
|---|---|---|
| Aujourd'hui : lots de dix (mesure dans le test, seul) | 1 014 s | 176 sur 176 |
| File glissante de seize, programme actuel | 530 s | 176 sur 176 |
| File glissante de seize, copie de travail A | 428 s | 176 sur 176 |

Le gain plafonne tant que le calcul reste lourd : 176 exécutions à 34 secondes de calcul font
environ cent minutes de processeur.

### 3. Depuis quel commit la promesse n'est plus tenue

La dérive s'est faite en deux temps. Les trois premières lignes viennent des fiches ; les trois
suivantes sont des suites complètes rejouées le 2026-12-10 sur une copie de l'ancien état du
dépôt (`git archive`, hors dépôt) ; la dernière est la mesure du test seul.

| État du dépôt | Tests | Durée de la suite | Test le plus long | Source |
|---|---|---|---|---|
| 2026-10-05, `c6c0f6c4` | 82 | 44 à 47 s | `test-adverse-review`, ≈ 40 s | Fiche `quality/gate-rapide`, journal de travail lignes 29 et 174 |
| 2026-10-09 | 87 | 57 à 61 s | non relevé | Journal de travail de `workflow/aic-dev-skill`, lignes 10 et 315 |
| 2026-11-01, `0d3158bb` | 99 | 162 s (3 rouges dus à la copie) | `test-hook-index-bounded-refresh`, 97 s | Rejeu |
| 2026-11-24, `b62fdc3d` | 109 | 125 s, verte | `test-hook-index-bounded-refresh`, 98 s | Rejeu |
| 2026-11-24, `8ee05f5e` | 110 | 128 s, verte | `test-dev-report`, 110 s | Rejeu |
| 2026-11-27, `567ec6ea` | — | ≈ 25 min | `test-starter-api-contract`, 1 539 s | Test seul, sur un code inchangé depuis ce commit |

- **La promesse d'environ 40 secondes n'est plus tenue au plus tard depuis le commit `0d3158bb`
  du 1er novembre 2026.** Ce commit crée `test-hook-index-bounded-refresh`, qui dure 97 secondes
  à lui seul ; la suite passe alors à environ deux minutes. Entre le 9 octobre et le
  1er novembre, aucune mesure n'existe : la rupture peut être un peu antérieure.
- **Le passage à 25 minutes date du commit `567ec6ea` du 27 novembre 2026**, qui crée
  `test-starter-api-contract` avec ses 176 variantes. Le programme qu'il exerce
  (`template/infra/conformance/`, `tests/conformance/`) n'a qu'un seul commit, celui-là : la
  durée mesurée aujourd'hui vaut donc pour ce jour-là, à l'étape `make check` près (198 s), qui
  s'est alourdie le lendemain avec le commit `0234c55e`.
- La fiche `core/starter-api-contract` annonçait à la conception « exec complet ≈ 1 s, test du
  gabarit ≈ 40 s » (journal de travail, ligne 56). Les 32 rondes de relecture ont ensuite ajouté
  la fouille des journaux après chaque contrôle ; une première correction de performance a
  ramené le passage conforme de 136 à 23 secondes (ligne 308), puis les rondes suivantes l'ont
  fait remonter à 45 secondes, sans qu'aucune durée de suite ne soit plus relevée.
- Non mesuré : l'état du 26 novembre (`ce136dca`, création de `test-starter-engine`).
  Hypothèse : la suite durait alors environ sept minutes, puisque ce test en dure 444 aujourd'hui.

Aucun contrôle n'a signalé cette dérive : la fiche portait une durée, pas le lanceur.

## Challenge IA

- **Le problème déclaré est-il le vrai problème ?** En partie. « La suite est trop longue »
  est exact, mais la cause n'est ni le nombre de tests ni la règle de livraison : c'est un test,
  et dans ce test une recherche répétée. Alléger la règle ou trier les tests aurait masqué le
  défaut sans le corriger.
- **Fiche existante à reprendre ?** Oui, deux. `core/starter-api-contract` couvre le test et la
  suite de conformité (`features-for-path.sh`) ; `quality/gate-rapide` couvre le lanceur et
  porte la promesse de durée. Aucune fiche nouvelle n'est nécessaire.
- **Faut-il découper ?** Oui : un lot par scope, dans l'ordre cause puis garde-fou.
- **Angle mort.** Le défaut touche aussi les projets consommateurs : leur `make check` joue la
  même suite de conformité et paie les mêmes 34 secondes de calcul par exécution.
- **Famille du défaut.** `scanAnswers` (`suite.go:824`) et la fouille des métriques
  (`logs.go:231`) suivent le même schéma « tout relire après chaque contrôle » ; à examiner dans
  le même lot. Hypothèse : leur poids est faible, l'échantillon les montre peu.

## Analyse technique

Surfaces probables :

- `template/infra/conformance/logs.go` (recherche dans les journaux), éventuellement
  `suite.go` (appel après chaque contrôle) et leurs tests Go.
- `tests/unit/test-starter-api-contract.sh` (file glissante, exécutions du serveur conforme
  lancées ensemble, compte de variantes vérifié).
- `tests/run-unit-tests.sh` et `tests/unit/test-run-unit-tests.sh` (ordre de départ, signal des
  tests lents).
- Fiches `core/starter-api-contract` et `quality/gate-rapide`, avec leurs journaux de travail.

Contrats touchés :

- Aucun changement de sortie de la suite de conformité : mêmes lignes `PASS`, `FAIL`,
  `VERDICT`, mêmes codes de sortie.
- Sortie du lanceur : la ligne finale `UNIT_TESTS:` reste inchangée ; un éventuel signal de
  test lent s'ajoute avant elle, sans changer le code de sortie.

Compatibilité :

- Projets consommateurs : ils reçoivent la suite de conformité corrigée à leur prochaine mise à
  jour ; elle devient plus rapide, sans changement de verdict.
- Le dossier `template/infra/conformance/` n'a pas de copie côté dépôt source : pas de
  parité à maintenir pour ce fichier.
- Bash 3.2 et Git Bash : la file glissante passe par `xargs -P`, déjà utilisé par le lanceur.

## Scénario nominal

1. Lot 1 : la recherche dans les journaux ne relit que ce qui est nouveau, puis les variantes
   partent en file glissante. Le test passe de 25 minutes à moins de 9.
2. La suite complète dure alors le temps de `test-starter-engine` (444 s) plus le retard de
   départ, soit environ 9 minutes ; environ 7 min 30 s une fois les tests longs lancés en
   premier.
3. Lot 2 : le lanceur part des tests les plus longs, signale tout test qui dépasse un seuil, et
   la fiche `quality/gate-rapide` est corrigée.

## Cas limites

- Un secret écrit dans le journal **avant** d'être connu de la suite : une recherche limitée
  aux nouveaux octets le manquerait. Tout secret nouvellement appris doit être recherché dans
  le journal entier.
- Un secret coupé entre deux relectures du journal : la recherche doit reprendre avec un
  recouvrement au moins égal à la longueur du plus long secret.
- Un journal remplacé ou supprimé à l'arrêt (variantes `log-removed-at-stop`,
  `stderr-removed-at-stop`) : la relecture ne doit pas supposer que le fichier ne fait que
  grandir.
- Valeurs écrites avec des échappements JSON (variantes `*-escaped`) et données personnelles
  dans une autre casse : les deux formes restent recherchées.
- Seize exécutions en même temps dans un test, pendant que quinze autres tests tournent : une
  attente fixe ne doit pas faire rougir un contrôle sur un poste chargé.

## Options

Les durées de suite sont des estimations bâties sur les mesures ci-dessus ; la colonne « Base »
dit ce qui est mesuré.

| Option | Ce qui change | Suite complète | Base du chiffre | Protection |
|---|---|---|---|---|
| 0. Ne rien changer | Rien | 26 min | Mesuré, quatre suites | Inchangée |
| 1. Ordonnancement seul | File glissante pour les variantes ; tests longs lancés en premier | ≈ 17 à 18 min | Variantes mesurées à 530 s ; le reste du test inchangé (525 s) | Inchangée : mêmes 176 variantes, mêmes verdicts (176 sur 176 à l'essai) |
| 2. Cause corrigée, puis ordonnancement | Recherche dans les journaux sans relecture complète ; option 1 | ≈ 9 min, puis ≈ 7 min 30 s avec les tests longs en premier | Bornes mesurées : 25 s par exécution au mieux, 47 s avec la correction minimale ; 142 autres tests finis à 8 min 55 s | Inchangée si la recherche trouve exactement les mêmes valeurs : les 176 variantes le prouvent d'elles-mêmes |
| 3. Option 2, puis les quatre tests suivants | Découper ou paralléliser `starter-engine`, `starter-dotnet-api`, `tech-stack-presets`, `dev-report` | ≈ 4 à 5 min | Cumul hors test du contrat : 3 900 s sur 16 cœurs, soit 244 s au mieux | À prouver test par test : aucun contrôle ne doit se perdre dans un découpage |

Détail de l'estimation de l'option 2 pour `test-starter-api-contract` : 16 s de préparation ;
environ 150 s d'exécutions sur le serveur conforme au lieu de 308 ; 130 à 300 s de variantes
selon la taille de la file (Hypothèse, à mesurer : le calcul devenant léger, la file peut
dépasser seize) ; environ 150 s de `make check`. Total : 7 à 10 minutes, soit l'ordre de
grandeur de `test-starter-engine`.

Ce que chaque option coûte :

- **Option 1** : deux fichiers de test, aucun code livré. Demi-journée. Gain limité à un tiers,
  et la suite reste à plus d'un quart d'heure.
- **Option 2** : du Go dans la suite de conformité, donc une relecture adverse d'un code qui a
  déjà demandé 32 rondes. Un à deux jours. C'est la seule option qui supprime la cause, et elle
  profite aussi aux projets consommateurs.
- **Option 3** : quatre tests de 600 à 1 000 lignes à restructurer, avec pour chacun la preuve
  que le nombre de contrôles ne baisse pas. Plusieurs jours. À décider après avoir mesuré le
  résultat de l'option 2.

Options écartées :

- **Sélection par impact ou mémoire par test** : déjà refusée ; la grille du cockpit n'accepte
  que la commande complète (`gate-rapide.md:127-132`). Rien de nouveau ne lève ce refus.
- **Jouer les tests lourds ailleurs** (intégration continue, nuit) : retire la protection au
  moment du commit ; l'intégration continue du dépôt ne tourne pas.
- **Réduire les 176 variantes ou n'en jouer qu'un échantillon** : retire une protection.
- **Limiter chaque variante à son exigence** (`--only`) : change ce qui est prouvé ; le test
  vérifie déjà à part que `--only` se comporte différemment.
- **Raccourcir les attentes fixes de jetons** : la durée de vie d'un jeton se compte en
  secondes entières ; risque de contrôles instables pour onze secondes par passe.
- **Plus de tests en même temps** (`--jobs`) : le calcul cumulé est la limite, pas le nombre
  de places.

## Préconisations

1. **Corriger la cause d'abord** (option 2, lot 1, scope `core`, fiche
   `core/starter-api-contract`). C'est la solution la plus simple qui règle le problème :
   l'option 1 seule est plus simple encore, mais laisse la suite à plus d'un quart d'heure.
2. **Ordonnancement et vérité de la fiche ensuite** (lot 2, scope `quality`, fiche
   `quality/gate-rapide`) : tests longs lancés en premier, signal quand un test dépasse un
   seuil, promesse de durée corrigée avec les mesures de ce cadrage.
3. **Décider de l'option 3 sur mesure**, après le lot 1.

Le passage du scope `core` au scope `quality` entre les deux lots est un changement de scope :
il demande un HANDOFF explicite, confirmé par Huy.

## Plan

Lot 1 — `core/starter-api-contract` :

1. Écrire d'abord les tests Go des cas limites (secret appris après son écriture, secret coupé
   entre deux relectures, journal remplacé, formes échappées, casse) ; ils passent sur le
   programme actuel.
2. Rendre la recherche incrémentale dans `logs.go` ; examiner `scanAnswers` et la fouille des
   métriques ; mêmes tests verts.
3. Comparer, avant et après, les lignes `PASS` et `FAIL` de la suite sur le serveur conforme et
   sur les 176 variantes : ensembles identiques.
4. Dans le test : file glissante pour les variantes, exécutions du serveur conforme lancées
   ensemble, et vérification que le nombre de variantes jouées vaut le nombre déclaré.
5. Mesurer le test seul, puis la suite complète trois fois ; consigner dans le journal de la
   fiche.

Lot 2 — `quality/gate-rapide` :

1. Lancer d'abord les tests les plus longs (liste tenue dans le lanceur, comme `SERIAL_TESTS`).
2. Afficher, avant la ligne finale, les tests qui dépassent un seuil ; simple signal, sans
   changer le code de sortie, pour ne pas rendre la suite dépendante du poste.
3. Corriger la fiche : durée réelle, test le plus long, mesures et date ; retirer « ~40 s ».

## Critères d'acceptation

- Trois suites complètes vertes consécutives en moins de 10 minutes sur le poste du mainteneur
  après le lot 1.
- `test-starter-api-contract` annonce toujours 176 variantes rouges, et échoue si ce nombre
  baisse.
- Une exécution de la suite de conformité sur le serveur conforme consomme moins de 6 secondes
  de calcul (34 aujourd'hui), avec 171 contrôles verts.
- Les ensembles de lignes `PASS` et `FAIL` sont identiques avant et après, serveur conforme et
  176 variantes.
- Cinq exécutions consécutives de `test-starter-api-contract` vertes pendant qu'une suite
  complète tourne (aucun rouge intermittent).
- La fiche `quality/gate-rapide` ne contient plus de durée non mesurée.

## Checks prévus

- `go vet ./... && go test -count=1 ./...` dans `template/infra/conformance`.
- `bash tests/unit/test-starter-api-contract.sh`, puis avec `AIC_STARTER_LIVE=1`.
- `bash tests/unit/test-run-unit-tests.sh` (lot 2).
- `bash tests/run-unit-tests.sh` trois fois, durées relevées.
- `bash .ai/scripts/check-baseline-regression.sh --reuse`, `check-feature-docs.sh --strict` sur
  les deux fiches, `check-feature-freshness` sur l'index préparé.

## Incertitudes

| Catégorie | Point | Décision |
|---|---|---|
| Levé le 2026-12-10 | Périmètre validé par Huy | Option 2 (§ Décision) |
| Hypothèse de travail | Une recherche incrémentale approche le plafond mesuré de 25 s et 3 s de calcul par exécution | À mesurer à l'étape 2 du lot 1 ; la correction minimale mesurée donne déjà 47 s et 24 s |
| Hypothèse de travail | La file des variantes peut dépasser seize une fois le calcul léger | À mesurer à l'étape 4 du lot 1 |
| Hypothèse de travail | `make check` passe de 198 à environ 150 s, parce qu'il joue la même suite de conformité | À mesurer ; non décomposé dans ce cadrage |
| Risque accepté | Du code livré aux consommateurs change pour une raison de durée | Verdicts comparés ligne à ligne ; les 176 variantes sont la preuve |
| À valider plus tard | Seuil du signal de test lent (lot 2) | À proposer avec les mesures du lot 1 |
| À valider plus tard | Option 3 | Après mesure de la suite à la fin du lot 1 |

## Impact documentaire

- `core/starter-api-contract` : § Décisions (recherche incrémentale, file glissante), journal de
  travail avec les mesures ; sa ligne de performance (`worklog:56`, « exec complet ≈ 1 s, test
  ≈ 40 s ») est périmée et doit être datée comme telle.
- `quality/gate-rapide` : § Risques (ligne 203), § Comportement attendu (ordre de départ, signal
  de test lent), § Historique.

## Constats annexes, hors périmètre

- **Conteneurs PostgreSQL laissés actifs.** Après les mesures, `docker ps` montre six conteneurs
  `proj-…-postgres-1` encore en marche, dont cinq antérieurs à ce cadrage : l'étape `make check`
  des tests `starter` démarre PostgreSQL et ne l'arrête pas hors du volet réel. À traiter à part.
- **`test-hook-index-bounded-refresh` dure 97 à 99 secondes** depuis sa création, seul comme en
  parallèle : probablement des attentes fixes. Hypothèse, non examinée ; candidat de l'option 3.
- **Deux fiches couvrent `.docs/frames/**`** (`core/dogfood-runtime-sync`,
  `workflow/aic-frame-external-reference`) : leur historique n'a pas été modifié pour ce
  cadrage daté, qui n'en change pas le comportement.

## Décision

Le 2026-12-10, Huy a validé l'option 2, « cause d'abord », et demandé de mener le travail dans
la branche `ccr-903b811a-vbuab1`, où la version v1.31.1 a été intégrée. L'option 3 reste à
décider après la mesure de la suite à la fin du lot 1.

Résultat du lot 1, mesuré le 2026-12-10 : le test du contrat d'API passe de 1 539 s à
331-356 s lancé seul, et la suite complète de 1 573 s à 623 s, 639 s et 605 s (trois suites
vertes de 143 tests). Le critère « moins de dix minutes » n'est pas tenu par le lot 1 seul :
l'estimation de 9 minutes était optimiste de 5 à 39 s. La suite est désormais bornée par
`test-starter-engine` (500 à 534 s), qui démarre environ 100 s après le début ; le lot 2
(tests longs en premier) reste donc nécessaire. Détail dans le journal de travail de
`core/starter-api-contract`.

Résultat du lot 2, mesuré le même jour : tests longs en tête de file, signaux des tests lents
et des restes Docker ; trois suites vertes de 143 tests en 548 s, 555 s et 593 s. Le critère
« trois suites vertes sous dix minutes » est tenu, de 7 s pour la plus lente. Le gain du lot 2
est de 12 à 84 s, moins que les 100 s attendus : lancés ensemble, les tests longs se gênent.
La suite finit maintenant trois secondes après `test-starter-engine` (545 à 590 s). Détail
dans le journal de travail de `quality/gate-rapide`.

## Sources

- Fiches : `quality/gate-rapide` (lignes 127-132, 203 ; journal de travail lignes 28-33 et
  173-174) ; `core/starter-api-contract` (journal de travail lignes 56, 118, 308, 509).
- Code : `tests/run-unit-tests.sh:75-77, 172-173` ; `tests/unit/test-starter-api-contract.sh:364-379` ;
  `template/infra/conformance/logs.go:66-104` ; `suite.go:194` ; `cases_web.go:481, 543, 993`.
- Commandes : `bash tests/unit/<test>.sh` un par un avec horodatage ; `/usr/bin/time -l` et
  `sample` sur `conformance exec` ; `git log --diff-filter=A` sur les tests ; lecture des
  fichiers `.rc` de `$TMPDIR/unit-tests.*`.
- Règle : `.ai/workflows/quality-gate.md:62-66`.
