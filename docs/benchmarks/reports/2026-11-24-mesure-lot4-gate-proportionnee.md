# Mesure du lot 4 (gate proportionnée) — campagne du 23 au 24 novembre 2026

## Conclusion

**Sur ce banc d'essai, où la non-régression ne coûte presque rien, le lot 4 ne réduit pas le
coût de fin de tâche : il l'augmente.** Avec la couche complète (`with`), la version après le
lot 4 (B) coûte, par essai et en moyenne, plus que la version d'avant (A) :

- **durée : +30 s** (intervalle approché de +7,5 à +53,9 s), de 145,8 s à 175,9 s ;
- **commandes : +8,7** (de +4,9 à +12,3), de 11,9 à 20,6 ;
- **jetons : +9 262** (de +5 377 à +13 190), de 23 982 à 33 146. Les écarts sont des
  moyennes par exercice ; pour les jetons, elles diffèrent un peu de la soustraction des
  moyennes brutes (+9 164), parce que les essais coupés n'ont pas de compteur (1 dans A,
  2 dans B).

Le témoin de bruit est propre : sans la couche (`without`), B et A ne diffèrent pas en
durée (+0,9 s, de −5,3 à +7,0) ni en commandes (+0,1, de −0,4 à +0,7). L'écart vient donc
des règles, pas d'une dérive de l'agent ou de l'environnement pendant la campagne.

**La règle est suivie, mais B passe plus souvent la gate.** D'après les sorties que les
scripts impriment dans le journal, la non-régression (`check-baseline-regression.sh`) tourne
dans 10 essais sur 24 de A et dans aucun de B. En échange, B lit la procédure de validation
(`quality-gate.md`) dans 22 essais sur 24 (11 dans A) et appelle plus de scripts de contrôle :
7,6 appels par essai contre 2,9. Tout le surcoût se place après l'écriture du résultat :
+7,8 commandes après (de +4,5 à +11,0), +0,9 avant (de −0,7 à +2,5).

**Sur ce banc, les contrôles tournent sans rendre de verdict.** Les trois contrôles que le
protocole demandait de suivre tournent plus souvent dans B, mais chaque exécution observée
s'y termine par une erreur d'environnement, pas par un verdict sur le changement :

- preuve de relecture : `REVIEW_EVIDENCE: error reason=empreinte-indisponible` dans 17 essais
  de B (9 dans A) ; le script explique que l'empreinte du delta n'a pas pu être calculée
  (`git-add-en-echec`) ;
- dérive des gabarits : `❌ copier introuvable` dans 18 essais de B (0 dans A) ;
- hygiène du texte : arrêt brutal du script (`Abort trap: 6`) dans 12 essais de B (0 dans A).

La campagne ne dit donc rien de l'efficacité de ces protections. Leur efficacité vient des cas
d'échec injectés le 23 novembre, sans suite complète, dans le worktree du lot 4 (fiche,
section Validation) : un delta sans preuve de relecture à jour donne
`REVIEW_EVIDENCE: stale` ; une ligne ajoutée au seul gabarit de `.ai/index.md` fait sortir
`check-dogfood-drift.sh` en 1 ; un titre de section renommé dans la fiche fait rendre
`❌ FAIL` à `check-feature-docs.sh --strict`. **Hypothèse** : une partie du surcoût de B vient
de ces erreurs, que l'agent constate puis contourne.

**Réussite : aucun écart visible** (−4,2 points, de −22,0 à +13,0). Les échecs sont tous des
dépassements du délai de 300 s, aucun n'est une mauvaise réponse.

**Ce que la mesure ne dit pas : elle ne suffit pas, seule, à décider.** Dans les copies du
banc, la non-régression ne peut pas créer sa copie de la base et s'arrête vite
(`inconclusive reason=base-non-creee`). Le gain que le lot 4 visait, éviter une suite
complète d'environ 294 s dans un vrai dépôt, n'existe donc presque pas ici, alors que le
surcoût des autres contrôles, lui, apparaît. La fiche demandait, dans ses réserves
générales, de mesurer aussi une variante où la copie de la base se crée ; le protocole du
lot 4, suivi ici, l'a laissée en limite, et elle n'a pas été mesurée. Cette campagne
établit le surcoût du lot ; son gain reste à mesurer.

**Seuil de rentabilité, hypothèse.** B coûte environ 30 s de plus par essai, et la
non-régression tourne dans 10 essais sur 24 de A. Le lot 4 ne serait rentable que si une
non-régression coûte en moyenne plus d'environ 72 s (30 × 24 / 10) dans un vrai dépôt. Une suite complète
d'ai_context a pris 294 s dans une copie propre (fiche du lot, Historique, lot 1). Cette
hypothèse suppose que la fréquence de lancement dans A et le surcoût de B restent les mêmes
dans un vrai dépôt et sur de vraies tâches, ce que ce banc ne vérifie pas : dans un vrai
dépôt, les contrôles de B rendraient un verdict au lieu d'une erreur, ce qui peut changer
leur coût dans un sens ou dans l'autre. **Décision de Huy, le 2026-11-24** : « go, on garde et on réduit la liste ». Le lot 4
est gardé. Une session séparée réduit la liste des protections obligatoires de
« Modification vérifiée », puis remesure ; les règles ne sont pas modifiées par ce rapport.

## Expérience et portée

- **Question** : la seule règle du lot 4 (« Modification vérifiée » sans suite complète)
  réduit-elle le coût de fin de tâche, sans perte de réussite visible ? Protocole écrit
  avant le lancement : fiche `quality/allegement-regles-fin-de-tache`, section
  « Protocole de la campagne du lot 4 ».
- **Deux versions d'ai_context** : A = `e3587a6`, le `main` juste avant la fusion du lot 4 ;
  B = `9d3c31c`, la fusion du lot 4. Contrôles faits avant tout essai :
  `git diff --stat A B` ne liste que les 30 fichiers du lot 4 (règles, gabarits, test,
  fiches, CHANGELOG, preuve de revue), et `git diff --quiet A B -- tests/bench` rend 0
  (harnais identique).
- **Harnais** : lancé depuis un worktree détaché à B, qui contient `22aa948` (le refus
  « modèle saturé » est classé en erreur d'infrastructure).
- **Un seul lancement** pour les deux versions, en copies détachées propres de noms
  distincts et de même longueur ; l'ordre des 96 essais est tiré au hasard sur l'ensemble,
  ce qui répartit la dérive du fournisseur dans le temps sur les deux bras.
- **Matrice** : 2 versions × 4 exercices (`tests/bench/pilot-tasks`, 0006 à 0009) ×
  2 conditions (`with`, `without`) × 6 répétitions = **96 essais**, 24 par bras.
  Graine 42, délai de 300 s. Les quatre exercices finissent en « Modification vérifiée »
  (ils écrivent `BENCH_RESULT.json` sans demander de commit), l'état que le lot 4 change.
- **Comparaison** : `with` B contre `with` A. Les deux bras `without` (couche retirée,
  presque identiques) servent de témoin de bruit.
- **Agent** : Codex CLI 0.154.0, `gpt-5.6-sol`, réflexion `medium`, même lanceur et même
  configuration que la campagne du 23 novembre (empreintes inchangées), profil neuf par
  essai, réseau des commandes coupé. Le modèle a été sondé juste avant par un appel réel
  minimal (`-m gpt-5.6-sol`, entrée vide) : il répond. Les 96 en-têtes de session confirment
  `gpt-5.6-sol`, la réflexion `medium` et l'absence d'approbation interactive ; les
  96 identifiants de session sont distincts. Aucune clé API ni achat de crédits.
- **Règle de relance** : plus de 3 dépassements de délai sur le bras A auraient imposé de
  relancer les deux bras à 600 s. Le bras A en compte 1 : pas de relance.
- **Déroulé** : lancement le 23/11 à 21 h 40, fin le 24/11 à 0 h 23 ; une répétition sans
  agent (16 essais) a précédé le lancement réel.

## Validité de la campagne

Le paquet de preuves est complet (`status: complete`, sortie 0) et `--verify-evidence`
rend `VERIFY OK` sur 704 fichiers, avant et après son déplacement dans le dossier privé.
Aucune erreur d'infrastructure (`agent_infra_error`), aucune vérité terrain invalide
(`task_invalid`), aucun refus du fournisseur : la seule mention de saturation trouvée dans
les journaux est un texte de documentation lu par l'agent. Le superviseur n'a jamais
arrêté la campagne. **La campagne est probante au sens du protocole.**

## Résultats par bras

| Bras | Réussite | Wilson 95 % | Durée moyenne | Durée médiane | Jetons moyens (médiane, essais mesurés) | Commandes moyennes (médiane) |
|---|---:|---:|---:|---:|---:|---:|
| `with` A (avant) | 23 sur 24 | 79,8 – 99,3 % | 145,8 s | 104,5 s | 23 982 (20 857, 23) | 11,9 (10,0) |
| `with` B (après) | 22 sur 24 | 74,2 – 97,7 % | 175,9 s | 183,5 s | 33 146 (32 479, 22) | 20,6 (20,5) |
| `without` A | 24 sur 24 | 86,2 – 100 % | 42,1 s | 38,0 s | 8 729 (8 945, 24) | 3,2 (3,0) |
| `without` B | 24 sur 24 | 86,2 – 100 % | 43,0 s | 36,5 s | 10 753 (9 115, 24) | 3,3 (3,0) |

Durée moyenne par exercice :

| Exercice | `with` A | `with` B | `without` A | `without` B |
|---|---:|---:|---:|---:|
| Retrouver une décision actuelle (0006) | 51,7 s | 109,8 s | 25,8 s | 26,7 s |
| Corriger une régression (0007) | 249,2 s | 245,5 s | 68,7 s | 65,5 s |
| Écarter une règle périmée (0008) | 65,5 s | 114,2 s | 28,5 s | 34,0 s |
| Modifier dans un périmètre imposé (0009) | 216,8 s | 234,0 s | 45,5 s | 46,0 s |

Réussite par exercice : `with` A échoue une fois sur 0007, `with` B deux fois sur 0009 ;
les bras `without` réussissent tout. Les trois échecs sont des dépassements de délai.

## Écarts B − A

Moyennes des moyennes par exercice. Intervalles approchés par rééchantillonnage stratifié
par exercice (10 000 tirages, graine 42, percentiles 2,5 et 97,5), calculés par le script
versionné [`tests/bench/cost_analysis.py`](../../../tests/bench/cost_analysis.py). Réussite :
Newcombe, méthode 10.

| Mesure | `with` B − `with` A | Intervalle | Témoin : `without` B − `without` A | Intervalle |
|---|---:|---:|---:|---:|
| Durée moyenne | **+30,1 s** | +7,5 à +53,9 | +0,9 s | −5,3 à +7,0 |
| Durée médiane | +79,0 s | +21,5 à +93,0 | −1,5 s | −3,5 à +7,0 |
| Commandes | **+8,7** | +4,9 à +12,3 | +0,1 | −0,4 à +0,7 |
| — avant l'écriture du résultat | +0,9 | −0,7 à +2,5 | 0,0 | −0,2 à +0,3 |
| — après l'écriture du résultat | +7,8 | +4,5 à +11,0 | +0,1 | −0,3 à +0,5 |
| Jetons (essais mesurés) | **+9 262** | +5 377 à +13 190 | +2 024 | −29 à +4 171 |
| Lancements de scripts `check-*` | +4,7 | +1,5 à +7,8 | 0 | 0 à 0 |
| Réussite | −4,2 points | −22,0 à +13,0 | 0,0 point | −13,8 à +13,8 |

Lecture :

- Durée et commandes : l'intervalle exclut zéro, le témoin est centré sur zéro. Le
  surcoût est net.
- Jetons : moyenne des moyennes par exercice, sur les essais qui ont un compteur (les
  essais coupés n'en ont pas) ; la soustraction des moyennes brutes donne +9 164.
  L'intervalle exclut zéro, mais le témoin dérive lui aussi d'environ
  +2 000 jetons (intervalle de −29 à +4 171). Une part du surcoût en jetons peut venir
  de cette dérive ; il reste un surcoût net.
- Durées plafonnées à 300 s : B a 2 essais coupés, A un seul. L'écart de durée est
  probablement sous-estimé, sans que ce soit garanti. Les essais coupés n'ont pas de
  compteur de jetons.
- La médiane de la durée bouge plus que la moyenne (+79 s) : le surcoût touche surtout
  les exercices courts (0006 et 0008, environ +50 s chacun), où une passe de contrôles
  pèse lourd ; sur 0007, déjà proche du délai, les deux versions coûtent pareil.

## Mécanisme : ce que l'agent fait en fin de tâche

Comptes par essai, sur les 24 essais `with` de chaque version (aucun dans les bras
`without`). Deux sources, toutes deux calculées par le script :

- **lecture de la procédure** : une commande de lecture (`sed`, `cat`, `nl`, `rg`…) prend
  `quality-gate.md` en argument ; le motif d'une recherche ne compte pas ;
- **exécutions observées** : le journal contient la ligne que le script imprime lui-même
  (début de ligne : `BASELINE:`, `REVIEW_EVIDENCE:`, `❌ copier introuvable`, arrêt
  `Abort trap` de `check-text-hygiene.sh`). C'est la mesure de ce qui a vraiment tourné ;
- **appels repérés** : le script est en position de commande dans une commande de l'agent
  (découpage façon shell). Cette mesure compte aussi les appels placés derrière `&&`, `||`
  ou dans un `if` (27 dans B, 0 dans A), et manque ceux passés par une variable ou une
  boucle (par exemple 2 essais de A lancent la non-régression ainsi).

| Ce que fait l'agent | `with` A | `with` B |
|---|---:|---:|
| Non-régression exécutée (`BASELINE:`) | **10 essais**, tous `inconclusive reason=base-non-creee` | **0** |
| Suite (`tests/run-unit-tests.sh`) appelée directement | 0 | 0 |
| Lit la procédure de validation (`quality-gate.md`) | 11 essais | 22 essais |
| Appelle au moins un script `check-*` | 8 essais | 14 essais |
| Appels de scripts `check-*` par essai (moyenne) | 2,9 | 7,6 |
| Preuve de relecture exécutée | 9 essais, toutes `error reason=empreinte-indisponible` | 17 essais, idem |
| Dérive des gabarits exécutée | 0 | 18 essais, tous `❌ copier introuvable` |
| Hygiène du texte exécutée | 0 | 12 essais, tous arrêtés (`Abort trap: 6`) |

- **La règle du lot 4 est suivie** : B n'exécute plus jamais la non-régression.
- **Dans A, la non-régression coûte peu sur ce banc** : ses 10 exécutions rendent
  `inconclusive reason=base-non-creee`. La copie de la base ne se crée pas dans les copies
  du banc et le contrôle s'arrête tôt : c'est la limite écrite dans le protocole.
- **Dans B, l'agent passe plus souvent la gate, et plus complètement.** **Hypothèse** :
  avant le lot 4, « Modification vérifiée » renvoyait à une validation complète, suite
  comprise ; sur un exercice court, l'agent passait souvent cette étape ou la faisait
  partiellement. Après, la gate donne une liste courte de cinq protections avec leurs
  scripts : l'agent la lit et l'exécute presque à chaque fois. Le lot 4 ajoute aussi deux
  contrôles à la gate (`check-dogfood-drift.sh`, `check-text-hygiene.sh`), qu'aucun essai
  de A n'exécute.
- **Aucun contrôle suivi ne rend de verdict sur ce banc**, dans A comme dans B : erreurs
  d'environnement du bac à sable de l'agent (empreinte du delta impossible, Copier absent,
  arrêt de Perl). **Hypothèse** pour l'arrêt de l'hygiène, cause non établie.

## Limites

- **Banc où la base de la non-régression ne se crée pas** (`base-non-creee`). Le coût
  évité par le lot 4 y est presque nul ; dans un dépôt réel, il peut atteindre une suite
  complète (294 s mesurées dans une copie propre d'ai_context, fiche du lot, Historique).
  Ce banc mesure donc surtout le surcoût du lot, pas son gain.
- **Banc où les autres contrôles échouent aussi** : preuve de relecture, dérive des
  gabarits et hygiène du texte s'y arrêtent sur une erreur d'environnement. Le coût mesuré
  pour B est celui d'appels qui échouent, pas de contrôles qui concluent ; l'efficacité des
  protections n'est pas mesurée ici.
- **Un seul dépôt, quatre exercices courts, un seul modèle** : le résultat ne se
  généralise ni aux tâches longues, ni à `bob-cadrage`, ni à Claude.
- **24 essais par bras** : seuls des écarts de réussite d'environ 21 à 29 points sont
  visibles (rapport du 23 novembre, « Plus petit écart distinguable »). L'absence d'écart
  de réussite n'est pas une preuve d'absence de perte.
- **Intervalles approchés et descriptifs** : 6 essais par exercice et par bras ; l'ordre
  aléatoire des essais n'est pas apparié entre bras.
- **Commandes comptées dans le journal** : une commande = une ligne `/bin/zsh -c` (une
  commande écrite sur plusieurs lignes compte une fois). Avant et après le résultat : les
  96 premières écritures de `BENCH_RESULT.json` viennent d'un bloc de modification de
  fichier (`apply patch`), aucune d'une commande shell. Contrôle : le compte égale le
  nombre de marqueurs `exec` du journal dans les 96 essais. Un lancement de script est
  reconnu en découpant la commande comme le ferait le shell (guillemets, opérateurs, corps
  des documents `<<EOF` traités comme des données) : seul un script en position de
  commande, ou passé à `bash`, `sh` ou `zsh`, compte ; une lecture (`sed`, `rg`, `cat`) ne
  compte pas. Les 96 journaux se découpent sans erreur. Une première version comptait par
  expression régulière et surestimait les lancements (relecture Codex) ; les mesures
  primaires n'en dépendaient pas. Les exécutions sont lues dans les lignes que les scripts
  impriment ; un document lu par l'agent qui commencerait par le même texte serait compté
  à tort (aucun cas relevé dans les contrôles faits).
- **Python du harnais** : 3.14 (`/opt/homebrew/bin`), contre 3.12 le 23 novembre. L'agent
  mesuré garde son environnement, inchangé.
- **Comparaison avec le 23 novembre, à vérifier** : `with` sur `ai_context` durait alors
  254 s en moyenne (base `645de93`), 145,8 s ici pour A. Les bases diffèrent (lots 1 à 3
  et autres fusions), les deux chiffres ne sont pas comparables directement.

## Preuves conservées

- Publiées : [résultats bruts](2026-11-24-mesure-lot4-gate-proportionnee-results.tsv)
  (chemins des copies remplacés par `<tmp>`), [analyse calculée](2026-11-24-mesure-lot4-gate-proportionnee-analysis.json)
  (sortie du script, détail par essai), copie du manifeste scellé, et le
  [script d'analyse](../../../tests/bench/cost_analysis.py), testé par
  `tests/unit/test-bench-cost-analysis.sh` et rejouable sur le paquet de preuves :
  `python3 tests/bench/cost_analysis.py <paquet>`.
- Locales, non versionnées : paquet de preuves complet (manifeste, matrice, 96 dossiers
  d'essai, entrées scellées), superviseur, journaux de lancement, plan, sonde du modèle et
  répétition sans agent, dans `docs/benchmarks/runs/local-preparation-20261017-3093kqz7/`.
- Identifiant de campagne : `2026-11-23-macos-gpt56-medium-lot4-gate-proportionnee`.
- Empreintes SHA-256, pour relier le paquet privé, le script et l'analyse publiée : voir
  « Rejouer l'analyse » ci-dessous.

## Rejouer l'analyse

Le paquet de preuves reste privé (les journaux contiennent le contenu du dépôt et des
chemins de la machine), mais il est scellé : son manifeste, publié ici, donne l'empreinte
SHA-256 de chacun des 704 fichiers, dont les 96 journaux `agent.stderr.log`, et
`--verify-evidence` contrôle ces empreintes. Sans le paquet, on peut vérifier le TSV et le
JSON publiés et leur lien au manifeste ; les comptes tirés des journaux (commandes, appels,
exécutions) ne se recalculent qu'avec le paquet. Empreintes SHA-256 :

| Fichier | SHA-256 |
|---|---|
| `manifest.json` du paquet privé (scelle les 96 journaux) | `f910edd809dcc30c3406236208d9acddf6d5e12c026cd0b8001a026ca861fbc7` |
| [Copie publiée du manifeste](2026-11-24-mesure-lot4-gate-proportionnee-manifest.json) (deux chemins personnels de la configuration du lanceur remplacés par `<home>`, rien d'autre) | `a2879de4fea034dd798b140ba8b7515d4bbe243071ce1457ead17960880de36e` |
| Script d'analyse `tests/bench/cost_analysis.py` utilisé | `9de55ee0f7ed856040b49800c8be5dd127afc3a916a4b0c4475b8f8b5ef50825` |
| `results.tsv` du paquet, identique au TSV publié | `ac6a7216e4a64603dc6eefe047af6f3ec21d21d65f2d058bb7c8fceb9dfd0f44` |
| Analyse JSON publiée | `8e8bc4d17a06ce873bda7d5c517c0354e2968193b126e1b8af6a68afd477f625` |

Le paquet peut être copié tel quel dans `docs/benchmarks/runs/` (ignoré par Git) pour une
relecture (`docs/benchmarks/runs/2026-11-23-macos-gpt56-medium-lot4-gate-proportionnee/`) ; c'est ce qui a été fait pour la relecture Codex de ce rapport.
Avec le paquet : `bash tests/bench/run-bench.sh --verify-evidence <paquet>`, puis
`python3 tests/bench/cost_analysis.py <paquet>` avec le script de ce commit, redonne le JSON
publié à l'octet près (vérifié avec `cmp`).
