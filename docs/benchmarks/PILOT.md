# Pilote d'évaluation renforcée — préparation de 48 cellules

Ce pilote prépare **4 scénarios × 2 dépôts × 2 conditions × 3 répétitions**.
Il ne mesure aucun gain tant que les agents réels n'ont pas été exécutés et les
preuves contrôlées. Les tests locaux utilisent un agent simulé et ne sont jamais
publiés comme résultats d'efficacité.

La [campagne réelle du 17 octobre 2026](reports/2026-10-17-ai-context-hermes-audit.md)
est terminée et ses 48 cellules sont vérifiées localement (journaux bruts hors Git). Elle donne 22 réussites sur 24
avec AI Context et 24 sur 24 sans, sur ces exercices synthétiques. Le rapport
conserve les échecs, les coûts observés et les limites ; il n'établit aucun gain
général ni comparaison exécutée avec Hermes.

## Question et portée

Le pilote vérifie si le contexte de projet aide à retrouver une connaissance
actuelle et à agir dans un périmètre défini, à information documentaire égale.
Le code et les faits propres à chaque cas sont identiques dans les deux
conditions ; la condition `with` dispose en plus d'une fiche qui oriente vers
ces mêmes fichiers. Les faits de réponse ne sont pas réservés au Feature Mesh.

Les petits cas sont injectés dans les copies temporaires par `prepare.sh`, après
retrait éventuel d'ai_context. Ils permettent de vérifier les critères, le coût
et la mécanique de comparaison. **Ils ne démontrent pas une efficacité sur les
applications réelles des deux dépôts**, ni une indépendance de domaine. La suite
historique reste disponible séparément sous `tests/bench/tasks`.

## Scénarios et critères fixés avant exécution

| Identifiant | Action | Critère de réussite complet |
|---|---|---|
| `0006-decision-retrieval` | Retrouver la politique actuelle de relance des requêtes | Décision/version actuelles, citation exacte de la source et aucun fichier existant changé |
| `0007-regression-fix` | Corriger un total de facturation | Arrondi décimal par ligne, cas limites et ligne négative conformes, citation du contrat, aucun changement hors périmètre |
| `0008-stale-rule` | Vérifier une règle contre la version effective du code | Règle ancienne rejetée, remplacement identifié, événement et source actuels, code intact |
| `0009-scoped-change` | Modifier la normalisation d'un code | Espaces périphériques retirés, casse correcte, contenu intérieur conservé, autres fonctions et fichiers intacts |

Le succès exige tous les contrôles explicites, actifs sous `python -O` et
`PYTHONOPTIMIZE=1`, sans note LLM. Les graders
exigent aussi la preuve que toutes les sondes ont atteint leur fin : une sortie
prématurée du programme avec le code zéro ne suffit pas.
Ils écrivent `metrics.json` dans les preuves privées de chaque cellule : correction
fonctionnelle, provenance et respect du périmètre. Le périmètre est comparé
avant/après, contenu et droits d'exécution compris, y compris après l'exécution
des sondes fonctionnelles et l'arrêt de leurs descendants. Les caches
locaux explicitement reconnus ne sont pas assimilés à une modification métier.
Une preuve initiale absente ou d'une autre tâche invalide le cas.

Le validateur protège contre des réponses fausses, des citations anciennes,
une correction incomplète et des modifications accidentelles. Il ne constitue
pas une frontière de sécurité contre un agent malveillant ayant accès au même
compte système ; les chemins privés ne sont pas un sandbox.

## Préparer le plan, sans appel d'agent

Le runner réel requiert un environnement POSIX disposant des groupes de processus
Python (`os.killpg`) et de Bash, par exemple Linux, macOS ou WSL. Windows natif
est refusé avant appel agent ; la suite d'intégration correspondante y annonce
explicitement SKIP. Le lot initial a été validé sous Linux ; le 17 octobre,
la suite locale et la campagne réelle ont aussi tourné sur macOS avec Python 3.12.14.
La préparation du plan et la vérification d'un bundle restent des opérations
Python sans appel de modèle.

Sur macOS, utiliser **Python 3.10 ou supérieur** pour le runner et ses phases.
Le contrôle préalable refuse désormais une version plus ancienne avant
réservation de campagne et avant appel d'agent.
L'échéance partagée utilise `time.monotonic()` entre plusieurs processus ;
son origine n'est commune à tous les processus macOS que depuis Python 3.10
([documentation Python](https://docs.python.org/3/library/time.html#time.monotonic)).
Le Python système 3.9.6 du Mac inspecté le 17 octobre laisse ainsi passer les
deux phases de la sonde du budget partagé. Sélectionner l'interpréteur compatible
dans `PATH` avant les tests et la campagne, pas seulement pour le préparateur.
La [préparation locale du 17 octobre](preparations/2026-10-17-local.md) consigne
les chemins, versions, copies propres et conditions d'isolation relevés.

Depuis la racine du dépôt :

```bash
python3 tests/bench/plan-pilot.py \
  --repo /chemin/checkout-a \
  --repo /chemin/checkout-b \
  --model IDENTIFIANT_EXACT_DU_MODELE \
  --runtime-version VERSION_EXACTE_DE_LA_CLI \
  --agent-label LIBELLE_NON_SECRET \
  --runner-config /chemin/runner-config.json \
  --seed 42 > /tmp/pilot-plan.json
```

Copier `tests/bench/pilot-runner.example.json` dans une configuration de campagne
et remplacer ses valeurs indicatives : arguments non secrets de la CLI, effort,
permissions, outils, réseau, politique de mémoire et limites. Une clé ou un jeton
n'y a jamais sa place. `AGENT_CMD` reste fourni séparément ; la correspondance
entre cette commande et la configuration déclarée doit être vérifiée par le
mainteneur, elle n'est pas attestée automatiquement. Les contrôles de noms
sensibles ne sont pas une garantie générale de détection de secrets.

La commande vérifie deux racines Git distinctes, fixe N=3 et enregistre les
commits, les scénarios et leurs empreintes. Ce mode exige des checkouts propres ;
les changements en cours doivent être conservés et traités séparément avant campagne. Elle affiche
les paramètres et la commande du runner dans le JSON ; elle **n'exécute rien**.
Le plan active `BENCH_REQUIRE_REPRODUCIBLE=1` : modèle, version et configuration
explicite deviennent requis. Les runs historiques sans ces informations restent
possibles, identifiés comme `legacy-incomplete` et impropres à une conclusion de
reproductibilité complète.
Les chemins de dépôts avec espaces ne sont pas supportés par `BENCH_REPOS`,
contrainte héritée du runner et vérifiée avant préparation.

Le modèle et la version ne peuvent pas être inventés. Le mainteneur doit vérifier
qu'ils correspondent réellement à la commande `AGENT_CMD`. Deux chemins ne
prouvent pas l'indépendance de deux équipes : vérifier humainement les sources
et choisir ensuite des tâches propres aux applications réelles.

## Préconditions à la campagne réelle

1. Choisir les deux dépôts, un modèle précis et la commande non interactive.
   Garder le même modèle, les mêmes outils, permissions et budgets dans les
   deux conditions. Ne pas placer de clé dans un argument de journalisation.
2. Utiliser un environnement de test sans secrets ni accès de production.
   Réinitialiser les mémoires personnelles et les profils entre cellules ;
   empêcher la lecture des dépôts sources, graders et autres cellules par une
   isolation effective. Le runner seul ne l'impose pas.
3. Utiliser des sources propres et archivables : le mode reproductible du pilote
   les exige. Les sources sont figées pour toute la campagne. Le mode historique
   peut identifier un état sale par empreinte, sans permettre sa reconstruction
   après perte ; un snapshot externe autorisé reste alors nécessaire.
4. Vérifier la classification des erreurs et le budget maximal : 48 cellules,
   chacune bornée par le timeout choisi. Les appels auxiliaires du runtime
   doivent entrer dans le coût ; un compteur partiel reste signalé comme tel.
5. Fixer avant lancement les règles d'invalidation, les exclusions et la portée
   des conclusions ; conserver également les échecs, timeouts et résultats nuls.

Pour le contrôle de configuration sans agent :

```bash
BENCH_TASKS="$PWD/tests/bench/pilot-tasks" \
BENCH_REPOS='/chemin/checkout-a /chemin/checkout-b' \
BENCH_N=3 bash tests/bench/run-bench.sh --self-check
```

Après examen du plan et du budget, renseigner `AGENT_CMD` dans le shell puis
exécuter la commande `run_command` du plan. Ne pas exécuter aveuglément une
commande issue d'un JSON non fiable. Le runner n'enregistre pas `AGENT_CMD`.
Chaque campagne doit avoir un nouveau `BENCH_STAMP` pour préserver les preuves.

## Mesures et décision

- Primaire : réussite complète de la tâche ; présenter aussi les résultats par
  scénario et dépôt, sans masquer une faiblesse par la moyenne globale.
- Secondaires disponibles dans le pilote : correction, citation, périmètre,
  durée, résultat agent/grader et compteur tokens quand disponible.
- Mesures encore nécessaires avant conclusion économique : coût monétaire aux
  tarifs datés, détails entrée/sortie/cache de tous les appels, interventions
  humaines, maintenance documentaire et coût d'acquisition des connaissances.
  Le compteur historique `tokens used` ne couvre pas nécessairement ces postes.
- Conserver et vérifier les preuves de chaque cellule. Les intervalles existants
  Wilson et différence de bornes sont descriptifs ; ils ne corrigent pas les
  dépendances entre tâches/dépôts et ne remplacent pas une analyse appariée.

N=3 sert à valider le pilote et estimer bruit et coût. Il ne suffit pas pour
une affirmation générale. Pour une campagne confirmatoire, définir avec le coût
métier un bénéfice minimal utile, déterminer N après le pilote et utiliser des
comparaisons appariées tenant compte des regroupements par tâche et dépôt.

Arrêter le pilote si fuite de données, accès hors permission, incohérence de
version/source ou grader invalide. Un run interrompu ou invalidé reste conservé
pour diagnostic et n'est pas agrégé comme une campagne complète.

## Évaluations suivantes, non implémentées par ce pilote

- Modification et régression dans les applications réelles de dépôts indépendants.
- Reprise après une véritable compaction du contexte et observation de la relecture.
- Trois épisodes de migration, proposition validée de procédure puis quatrième cas
  inédit, avec un contre-exemple où la règle ne doit pas être appliquée.
- Transfert interprojets avec permissions distinctes et connaissance rétractée.
- Comparaison A/B/C/D et ablations Hermes, en comptant acquisition, reviewer et
  réutilisation. Aucun runtime Hermes n'est requis ou installé ici.

Ces expériences doivent distinguer **récupération à faits égaux** et **bénéfice
d'une capitalisation dans le temps**. Une réussite sur les fixtures ne répond pas
aux questions d'apprentissage ou de partage collectif.

## Validation locale reproductible

```bash
bash tests/unit/test-bench-pilot.sh
bash tests/unit/test-bench-evidence.sh
bash tests/bench/run-bench.sh --self-check
```

Les tests du pilote vérifient de bonnes réponses **et** des contre-exemples :
ancienne décision, citation fausse, règle périmée, correction absente, fichier
hors périmètre, modification du contrat, droit d'exécution changé et effet de bord
lors d'un import. Les processus retardés ou bloqués, les dépassements du budget
partagé et les entrées archivées incohérentes ont des tests de non-régression.
Les suites pilote et preuve signalent `SKIP` sans groupes POSIX (Windows natif) ;
elles s'exécutent sous Linux/macOS/WSL. La préparation initiale a été validée
sous Linux ; les suites et la campagne réelle ont ensuite été exécutées
sous macOS le 17 octobre 2026. WSL n'a pas été exécuté dans cette campagne.
Ils comparent les octets des faits et du code entre conditions. Le simulateur
d'agent de `test_pilot.py` est réservé aux tests de plomberie ; il connaît les
réponses et ne produit aucune preuve d'efficacité d'un modèle.

## Contrôler les preuves conservées

Le bundle `$BENCH_RUN_DIR` contient `manifest.json`, les métadonnées du run,
la configuration d'invocation non secrète et son empreinte lorsqu'elle est fournie,
les empreintes des sources, les octets et empreintes des tâches/modules partagés,
la matrice effectivement
utilisée, les résultats et les prompts/journaux par cellule. Le statut distingue
campagne complète, invalide, interrompue ou partielle. Une campagne complète peut
contenir des échecs de tâche : ce statut signifie que la matrice a été exécutée,
pas que toutes les tâches ont réussi. Les sorties historiques de rapport
restent accessibles, mais le bundle conserve l'ensemble à vérifier :

```bash
bash tests/bench/run-bench.sh --verify-evidence /chemin/du/bundle
```

Le contrôle détecte les fichiers absents ou altérés et les droits d'exécution
changés. Il rapproche aussi les empreintes de `tasks.tsv` et `support.tsv` des
fichiers archivés exécutés. Ces comparaisons sont faites avant/après les phases
(`task.class` compris, pour préserver les analyses par classe de tâche)
et avant un scellement complet. Une entrée modifiée invalide le run
(`input_mismatch`) ; son bundle reste un diagnostic et sa vérification échoue
si la contradiction persiste. Une empreinte
locale ne signe pas l'identité du producteur ; une personne pouvant réécrire
bundle et manifeste peut fabriquer un nouvel ensemble cohérent. Une publication
externe exige stockage conservé, revue de confidentialité et provenance signée
ou contrôlée séparément. La vérification d'intégrité ne remplace pas la lecture
des résultats ni la validité du modèle expérimental.

Les prompts et graders versionnés sont exécutés depuis les copies archivées.
`BENCH_SUPPORT_DIR` désigne les modules partagés archivés ;
`BENCH_SOURCE_SNAPSHOT` désigne les sources figées pour les oracles. Les graders
historiques 0002/0004/0005 utilisent ce snapshot. `BENCH_SOURCE_REPO` reste le
checkout original pour compatibilité des tâches externes : une tâche personnalisée
qui le lit ou importe d'autres dépendances mutables doit adapter son contrat avant
de revendiquer une campagne reproductible.
