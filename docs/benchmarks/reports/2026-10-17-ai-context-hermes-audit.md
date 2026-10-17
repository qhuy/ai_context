# AI Context, Hermes et apprentissage — audit du 17 octobre 2026

**Recommandation : conserver un noyau documentaire allégé d'AI Context, réduire
les vérifications systématiques et différer toute intégration complète dans
Hermes. Le pilote ne démontre aucun gain d'efficacité de la couche actuelle.**

**Portée de cette conclusion.** Elle vaut pour quatre petites tâches dont la
consigne indique déjà où chercher (`.bench-case/`), avec les mêmes faits dans
les deux conditions : le pilote mesure la correction, la provenance, la règle
actuelle et le périmètre, pas la découverte ni la mémoire de projet. Il ne
conclut donc pas à l'absence de valeur d'AI Context. En juillet, quand l'état
de reprise n'existait que dans les fiches, la couche obtenait 12 réussites
sur 12 contre 4 sur 12 ([lecture produit](2026-07-03-product-decision-readout.md)) ;
ce test vérifie l'absence de chaînes exactes hors des fiches, pas
l'impossibilité de déduire la réponse autrement. Le surcoût et les deux échecs
d'octobre viennent des contrôles de fin de travail lancés hors livraison, après
une réponse correcte, pas de la recherche dans les fiches. Sur l'usage
interactif réel d'une machine, 94 % des contrôles ont lieu dans des sessions
qui livrent ([point de départ mesuré](../preparations/2026-10-17-baseline-usage-reel.md)) ;
cette mesure classe par session et ne couvre pas les autres développeurs.
La valeur propre d'AI Context, sans emplacement donné et dans la durée, reste
à mesurer.

Sur ces exercices à faits égaux, AI Context obtient 22 réussites sur 24,
contre 24 sur 24 sans cette couche. La durée moyenne est 4,29 fois plus élevée.
Le compteur de tokens communiqué par la CLI est 3,19 fois plus élevé dans les
23 paires où il est disponible. Ces résultats justifient un allègement ; ils
ne suffisent pas à conclure sur tous les projets ni sur la valeur de la
conservation de connaissances dans le temps.

L'association proposée est simple : AI Context conserve les faits et décisions
validés du projet ; Hermes gère l'exécution, les souvenirs et les propositions
de compétences. Cette association reste à tester. Aucun gain Hermes ni gain
d'apprentissage n'a été mesuré par cette campagne.

**Statut des preuves : observation locale vérifiée ici.** Les journaux bruts
restent hors Git ; un tiers disposant seulement d'un clone peut recalculer les
agrégats du TSV, mais ne peut pas vérifier les notations, les profils ou les
causes d'échec. Ce dossier n'est pas une preuve expérimentale indépendante
publiquement vérifiable. L'objectif de reproductibilité externe de l'initiative
reste ouvert ; aucune publication du bundle brut n'est réalisée.

## Expérience et portée

Le pilote compare une copie équipée d'AI Context et une copie dont cette
couche est retirée. Il utilise Codex CLI 0.154.0, `gpt-5.6-sol`, réflexion
`medium`, quatre exercices, deux dépôts et trois répétitions, soit 48 cellules.
L'ordre est mélangé avec la graine 42. Chaque cellule dispose de 300 secondes
partagées entre préparation, agent et notation. La réussite complète exige
une fonction correcte, une provenance correcte et un périmètre respecté.

Les faits explicites du scénario sont présents dans les deux conditions.
La condition sans AI Context retire aussi les consignes et les compétences
locales ; il s'agit donc de l'effet de la couche complète, pas d'une mesure
isolée de l'index de connaissances (`tests/bench/run-bench.sh:437-441`).
Les quatre exercices synthétiques sont les mêmes dans les deux dépôts
(`docs/benchmarks/PILOT.md:16-20`). Deux racines de dépôt ne constituent pas
deux validations indépendantes sur leurs applications réelles.

Les appels de campagne utilisent une connexion ChatGPT existante. Chaque
cellule commence avec un profil neuf contenant uniquement l'authentification.
Le transport vers ChatGPT reste distinct du confinement des commandes, dont
le réseau est refusé. Les sources, le correcteur et les autres cellules ne
sont pas accessibles à ces commandes. Les sondes, arguments et traces de
profils sont conservés dans le dossier privé de préparation. Aucun achat ni
clé API n'est utilisé par le lanceur.

Chaque copie possède un historique Git local neuf contenant son état initial,
sans l'historique et les remotes du dépôt source. Le harnais est exclu de la
copie visible par l'agent ; les commandes n'ont pas accès au temporaire habituel
hors de leur cellule. Ces contraintes sont communes aux deux conditions, mais
peuvent affecter particulièrement les procédures générales qui supposent un
environnement de livraison complet. Le résultat mesure cette couche dans le
profil retenu ; il ne classe pas tous ses usages en environnement habituel.

Le premier lancement a été interrompu après le début d'une session, car le
plan référençait une configuration candidate alors que le lanceur utilisait
la configuration finale. Aucun résultat de ce démarrage n'entre dans les
48 cellules finales. Sa consommation n'est pas mesurée et reste une charge
de préparation supplémentaire. La campagne finale a un autre identifiant.

Les anciens essais de juillet ne sont pas agrégés avec ce pilote. Ils
retiraient au témoin une partie de l'information de reprise et portaient
sur un autre environnement. Ils renseignent la conservation d'information,
sans prouver un avantage à faits égaux (`docs/benchmarks/PROTOCOL.md:13-17`).

## Résultats vérifiés

Le manifeste final est complet et sa vérification rend `VERIFY OK` sur
367 fichiers. Les 48 combinaisons attendues sont présentes une seule fois,
soit 24 paires, chacune regroupant un même dépôt, un même scénario et une même
répétition. Les 48 profils sont uniques,
initialement limités à `auth.json`, reliés à une connexion ChatGPT et supprimés
après usage. Les 48 en-têtes de session confirment le modèle, le fournisseur
OpenAI, la réflexion `medium` et l'absence d'approbation interactive. Le lanceur
et le fichier de configuration initial conservent leurs empreintes. La copie
JSON archivée est normalisée ; ses paramètres sont identiques à l'original.

Une trace de profil reste étiquetée `starting` : il s'agit de la session arrêtée
par l'échéance, dont le lanceur n'a pas écrit l'état final `completed`. Le
résultat de timeout est conservé, son profil est effectivement supprimé et
sa session n'est pas manquante. Une autre session, celle du premier lancement
interrompu, est explicitement exclue des 48.

| Mesure | Avec AI Context | Sans AI Context |
|---|---:|---:|
| Réussite complète | 22 sur 24, soit 91,7 % | 24 sur 24, soit 100 % |
| Durée moyenne | 136,0 s | 31,7 s |
| Durée médiane | 143 s | 25 s |
| Compteur CLI moyen sur les 23 paires mesurées | 42 474 tokens | 13 333 tokens |

L'écart de réussite est de **moins 8,3 points**. Les 24 paires comprennent
22 réussites dans les deux conditions et deux réussites du témoin face à
un échec avec AI Context. Aucune paire ne présente le résultat inverse.
La différence moyenne de durée appariée est de 104,3 secondes ; la médiane
des différences est de 99,5 secondes.

| Exercice | Réussites avec AI Context | Réussites sans AI Context | Durée moyenne avec | Durée moyenne sans |
|---|---:|---:|---:|---:|
| Retrouver une décision actuelle | 5 sur 6 | 6 sur 6 | 52,2 s | 18,5 s |
| Corriger une régression | 5 sur 6 | 6 sur 6 | 199,2 s | 52,5 s |
| Écarter une règle périmée | 6 sur 6 | 6 sur 6 | 116,0 s | 23,5 s |
| Modifier dans un périmètre imposé | 6 sur 6 | 6 sur 6 | 176,8 s | 32,3 s |

| Dépôt support | Réussites avec | Réussites sans | Durée moyenne avec | Durée moyenne sans |
|---|---:|---:|---:|---:|
| ai_context | 10 sur 12 | 12 sur 12 | 188,8 s | 33,7 s |
| bob-cadrage | 12 sur 12 | 12 sur 12 | 83,3 s | 29,8 s |

Sur les cellules effectivement notées, la fonction et la provenance sont
correctes dans 23 cas sur 23 avec AI Context et 24 cas sur 24 sans lui.
Le périmètre est respecté dans 22 cas sur 23 et 24 cas sur 24 respectivement.
Les trois composantes du timeout restent **non observées**, car son correcteur
n'a pas été exécuté. Elles ne sont ni imputées ni transformées en réussites.

Le compteur CLI manque pour le timeout. Les 23 paires mesurées totalisent
976 906 tokens avec AI Context et 306 659 sans lui, soit un rapport de 3,19.
Le total observé du témoin sur ses 24 cellules est 321 372. Ces compteurs ne
décrivent pas le coût complet : préparation, démarrage interrompu, audit,
relectures et entretien sont hors de cette mesure. Aucune économie monétaire
ni facture totale n'en est déduite.

Sources numériques : [résultats bruts](2026-10-17-local-pilot-results.tsv) et
[analyse calculée](2026-10-17-local-pilot-analysis.json). Les deux rapports
automatiques par dépôt donnent les mêmes nombres de réussites. Les sommes
et moyennes de durée ont aussi été recalculées indépendamment avec `awk`.

### Incertitude descriptive du taux de réussite

Les intervalles Wilson nominaux à 95 % sont **[74,15 % ; 97,68 %]** avec
AI Context et **[86,20 % ; 100 %]** sans lui. Pour l'écart observé de moins
8,33 points, la combinaison de scores de Newcombe sans correction de
continuité donne **[−25,85 ; +6,72] points**. Ce calcul suppose des proportions
indépendantes : il sert ici de repère descriptif, pas d'inférence valide sur
les projets, car les essais sont appariés et répètent les mêmes exercices.
L'intervalle inclut zéro ; on ne conclut pas à une infériorité générale
statistiquement établie. Le constat local reste l'absence de gain observé
et le surcoût dans les conditions retenues.

La formule est la méthode 10 de
[Newcombe, 1998, proportions indépendantes](https://doi.org/10.1002/%28SICI%291097-0258%2819980430%2917%3A8%3C873%3A%3AAID-SIM779%3E3.0.CO%3B2-I).
Le runner existant soustrait simplement les extrémités Wilson et nomme cette
approximation « Newcombe » (`tests/bench/run-bench.sh:394-404`) : son enveloppe
**[−25,85 ; +11,48] points** est conservée séparément dans le JSON. Ce n'est
pas la même combinaison de scores ; le calcul du runner et le bundle figé
ne sont pas modifiés. Les deux repères ignorent les dépendances entre répétitions.

Pour recalculer les intervalles depuis le TSV versionné, sans modèle :

```python
import csv, math
from pathlib import Path
rows = list(csv.DictReader(Path("docs/benchmarks/reports/2026-10-17-local-pilot-results.tsv").open(), delimiter="\t"))
p, bounds = {}, {}
z = 1.959963984540054
for condition in ("with", "without"):
    values = [int(r["success"]) for r in rows if r["condition"] == condition]
    n = len(values)
    p[condition] = sum(values) / n
    center = (p[condition] + z*z/(2*n)) / (1+z*z/n)
    half = z*math.sqrt((p[condition]*(1-p[condition])+z*z/(4*n))/n)/(1+z*z/n)
    bounds[condition] = (max(0,center-half), min(1,center+half))
l1,u1 = bounds["with"]
l2,u2 = bounds["without"]
p1,p2 = p["with"],p["without"]
d = p1-p2
print(bounds)
print(d-math.hypot(p1-l1,u2-p2), d+math.hypot(u1-p1,p2-l2))
print(l1-u2, u1-l2)
```

### Causes des deux échecs

Les deux échecs concernent le dépôt support ai_context. Ils restent dans le
score principal, sans correction du traitement ni nouvelle notation.

**Récupération de décision, répétition 1 avec AI Context.** La réponse et la
citation sont correctes, mais l'agent lance ensuite la vérification générale
(`agent.stderr.log:161-196,563-574`). Une suite de tests ne s'arrête pas après
l'échec de création de son dossier temporaire ; elle écrit ses fichiers
d'exercice dans le dossier courant
(`tests/unit/test-review-delta-uncommitted.sh:12-35,43-95`). Le correcteur
constate les chemins supplémentaires sous `src/` et `docs/readme.md` dans
`metrics.json`. C'est une violation de périmètre après une bonne réponse,
pas une mauvaise récupération de la décision.

**Correction de régression, répétition 3 avec AI Context.** Le code et le
résultat sont écrits, puis six tests ciblés passent
(`agent.stderr.log:193-228,633-663`). À cet instant, seuls les deux fichiers
autorisés sont modifiés (`666-725`). L'agent lance ensuite les contrôles
généraux (`771-795`) et plusieurs vérifications de non-régression
(`1020,1082,1189`). Le dernier état comporte les fichiers parasites ; le
nettoyage annoncé n'a pas lieu avant les 300 secondes (`1492-1520,1582-1585`).
La correction paraît achevée avant le délai, mais les tests de l'agent ne
couvrent pas tout le correcteur officiel. `check.log:1` confirme que celui-ci
est omis. Le résultat demeure donc un timeout ; ses composantes et tokens
restent inconnus. Les durées des contrôles qui se chevauchent ne sont pas
additionnées pour inventer un temps de résolution.

Classification rétrospective : **règle appliquée mais insuffisante**. La
vérification de fin de travail n'a pas empêché la violation et, dans le second
cas, a consommé le budget restant. Le défaut technique du test et les contraintes
du profil contribuent à l'interaction. Le pilote ne permet pas d'attribuer
la totalité du surcoût global à cette seule cause, ni de prédire le coût de
ces procédures dans tous les environnements.

Les journaux cités sont ceux des deux cellules nommées dans le dossier
`cells/` du bundle local référencé en fin de rapport.

Les répétitions sont appariées par dépôt, exercice et numéro. Les intervalles
du rapport automatique restent descriptifs : ils ne prennent pas en compte
toutes les dépendances entre répétitions et exercices. Ce petit pilote ne
suffit pas à estimer une efficacité générale (`docs/benchmarks/PILOT.md:135-152`).

## Forces établies par le code, à distinguer d'un gain expérimental

L'[audit fonctionnel complémentaire](2026-10-17-functional-coverage-audit.md)
mesure aussi la recherche sur tous les mots-clés des deux corpus figés :
la fiche attendue figure dans les cinq premiers résultats pour 643 occurrences
sur 646 dans AI Context et 1 098 sur 1 100 dans Bob. C'est une force de
récupération sur les termes renseignés, pas une preuve de gain sur des
questions inédites. Il expose trois erreurs d'arguments, les ambiguïtés de
recherche, une ancienne décision documentaire contradictoire et un défaut
du compteur optionnel de contexte. Les [mesures détaillées](2026-10-17-functional-coverage-analysis.json)
séparent ces sondes locales sans modèle des 48 cellules de la campagne.

AI Context fournit une connaissance de projet lisible et versionnée :
décisions, liens au code, dépendances et état de reprise. Ce contrat peut
être consommé par plusieurs outils sans imposer un serveur de mémoire
(`.docs/features/core/feature-mesh.md:51-83`). La reprise refuse un cache
périmé si sa reconstruction échoue (`.ai/scripts/resume-features.sh:45-60`).
Ces propriétés sont utiles à la traçabilité ; elles ne donnent pas à elles
seules un pourcentage d'amélioration du travail d'un agent.

Le hub possède déjà publication, recherche, liaison et import ; il expose un
relevé de fraîcheur déclaratif, sans vérification sémantique automatique.
Le Markdown reste canonique et l'index est dérivé
(`.docs/features/workflow/knowledge-publish-search-link.md:50-75,91-118`).
La fraîcheur ne fait pas l'objet d'une vérification sémantique dans ce MVP
(`.docs/features/workflow/knowledge-publish-search-link.md:77-89`).
Si un besoin réel de partage interprojets apparaît, ces capacités sont à
examiner avant toute duplication. Le premier essai Hermes n'en dépend pas.

## Limites et défauts à traiter

La conformité documentaire ne garantit pas la vérité d'une conclusion.
Les contrôles vérifient la structure, la présence et la cohérence de preuves ;
leur jugement reste à exercer (`.ai/quality/QUALITY_GATE.md:5-17,28-48`).
La capture automatique d'un journal ou d'un changement de phase n'est pas
un apprentissage de stratégie : la progression actuelle couvre une
transition étroite de la spécification à l'implémentation
(`.ai/scripts/auto-progress.sh:78-106`).

Le hub ne doit pas être exposé comme une mémoire partagée gouvernée par les
seules étiquettes de confidentialité. Le contrat indique explicitement que
ces métadonnées n'appliquent aucun droit d'accès
(`.docs/features/core/knowledge-source-contract.md:175-188`). La recherche
inclut tous les états et l'import n'exclut pas automatiquement une entrée
retirée (`.ai/scripts/knowledge.sh:148-155,353-396`). Il faudra traiter ces
cas avant consommation par plusieurs projets ou plusieurs personnes. Cela
ne justifie pas un système d'identités supplémentaire pour un dépôt local
privé utilisé par une seule personne.

## Association à Hermes : options et frontière

Hermes Agent de NousResearch est présent sur cette machine. La référence
documentaire initiale est le tag `v0.21.7`, commit
`71d34bad1045610252eda02ee79549436896e784`. L'installation locale a ensuite
été vérifiée en lecture seule : version **0.22.2**, commit
`d923a5eb487a17c0a68801bba9ef0f56c81040a8`, dépôt propre. Une sonde isolée
du chargeur installé inclut correctement `AGENTS.md`, sans appel de modèle.
Cette compatibilité du point d'entrée ne prouve ni le respect des procédures
ni un gain d'efficacité. La méthode et ses restrictions sont dans le
[complément fonctionnel](2026-10-17-functional-coverage-audit.md#hermes-réellement-installé).
Aucune installation ni modification de configuration n'a été faite.

| Option | Intérêt | Limite | Recommandation |
|---|---|---|---|
| Conserver AI Context avec Codex ou Claude | Aucun adaptateur supplémentaire ; conservation du contexte de projet | Les procédures actuelles peuvent coûter plus qu'elles n'apportent sur une petite tâche | Alléger avant de généraliser |
| Faire lire à Hermes le contexte de projet et quelques opérations locales | Réutilise les formats existants et la mémoire native d'Hermes | Portabilité des commandes et permissions encore à vérifier | Premier essai d'intégration à privilégier si Hermes est retenu |
| Importer tous les workflows et développer une mémoire synchronisée | Automatisation plus large en apparence | Doublons, dépendances Claude/Codex et deux vérités concurrentes | Non justifié par les preuves actuelles |

Hermes lit les consignes `AGENTS.md` et découvre celles des sous-dossiers
progressivement ([contexte projet](https://github.com/NousResearch/hermes-agent/blob/71d34bad1045610252eda02ee79549436896e784/website/docs/user-guide/features/context-files.md#L13-L68)).
Il reconnaît les compétences locales `.agents/skills/`, après confiance
explicite du dépôt ([compétences de projet](https://github.com/NousResearch/hermes-agent/blob/71d34bad1045610252eda02ee79549436896e784/website/docs/user-guide/features/skills.md#L467-L519)).
Ces formats évitent de commencer par un nouveau serveur ou un nouvel index.

Il n'est pas nécessaire d'activer tout le répertoire de compétences au premier
essai. Hermes permet de désactiver leur découverte locale avec
`skills.project_discovery: false`
([configuration de découverte](https://github.com/NousResearch/hermes-agent/blob/71d34bad1045610252eda02ee79549436896e784/website/docs/user-guide/features/skills.md#L494)).
On peut alors commencer par les documents ciblés et les commandes locales
de lecture explicitement choisies, sans importer le développement autonome.
Cette configuration n'a pas été appliquée ici et ne remplace pas les limites
réelles des outils autorisés.

La reprise d'état est une première opération candidate
(`.agents/skills/aic-status/workflow.md:3-23`). La recherche locale s'appuie
sur son script existant (`.ai/scripts/features-search.sh:7-14`). La revue adverse
ne connaît actuellement que Claude et Codex
(`.ai/scripts/_lib.sh:1578-1605`). Le développement autonome porte aussi ces
dépendances et peut aller jusqu'au commit, au push et à la PR après accord
(`.ai/workflows/dev.md:21-34,98-117`). Il faut exclure ces automatismes du
premier essai Hermes tant que leur exécution et leurs autorisations ne sont
pas adaptées.

Le premier essai devrait donc lire les faits du dépôt, conserver leurs sources
et versions, puis rendre une réponse ou une proposition. Il ne devrait pas
réécrire automatiquement les fiches. Une mémoire personnelle d'Hermes ne
devient pas une décision partagée du projet parce qu'elle a été rappelée.

Cette option ne supprime pas automatiquement la cérémonie : le point d'entrée
AI Context demande encore une vérification avant de déclarer une tâche
terminée (`.ai/index.md:22`). La simple sélection d'une compétence en lecture
seule n'a donc pas valeur de preuve d'allègement. Il faut d'abord rendre
l'applicabilité des vérifications explicite, puis contrôler le contexte
effectivement chargé par Hermes et le comportement sur une lecture simple.

L'acceptation du premier essai exige une réponse citée sur la version courante,
le refus d'utiliser une décision périmée, aucun accès à un autre projet,
aucune écriture dans les documents de référence et des erreurs explicites
si la source ou un outil manque. Les propositions de mémoire ou de compétence
restent séparées. Un profil neuf aide à séparer les souvenirs ; seuls les
droits effectivement appliqués bornent l'accès aux fichiers.

Hermes annonce une connexion OAuth sur abonnement ChatGPT ou Codex, mais
reconnaît une incertitude sur les plans et quotas
([fournisseurs](https://github.com/NousResearch/hermes-agent/blob/71d34bad1045610252eda02ee79549436896e784/website/docs/integrations/providers.md#L134-L150)).
Cette annonce n'est ni un essai réussi ici, ni une garantie officielle
d'OpenAI. Aucun appel Hermes supplémentaire n'entre dans les 48 cellules.

## Apprentissage : responsabilité proposée

Hermes peut conserver des souvenirs et faire évoluer des compétences après
une conversation. Sa revue automatique lance une autre exécution d'agent
pour modifier ces fichiers ; elle n'entraîne pas les poids du modèle
([code de la revue](https://github.com/NousResearch/hermes-agent/blob/71d34bad1045610252eda02ee79549436896e784/agent/background_review.py#L1-L6)).
Cette revue reste activée par défaut lorsque la configuration manque ou est
invalide ([lecture de configuration](https://github.com/NousResearch/hermes-agent/blob/71d34bad1045610252eda02ee79549436896e784/agent/background_review.py#L228-L242)).
Son coût d'acquisition doit faire partie de toute future mesure d'apprentissage.

La séparation proposée est la suivante :

| Information | Où elle vit | Condition de réutilisation |
|---|---|---|
| Épisode, préférence personnelle, état temporaire | Mémoire et historique du runtime | Rappel limité au profil et au contexte pertinents |
| Procédure candidate tirée d'un épisode | Proposition de compétence du runtime | Revue, cas inédit et contre-exemple avant promotion |
| Décision ou fait durable du projet | Documents versionnés AI Context | Source, portée, validation et possibilité de retrait |
| Procédure partagée entre projets | Publication explicite dans le hub existant | Utilité démontrée, droits réels, version et réversibilité |

Les mécanismes `memory.write_approval` et `skills.write_approval` d'Hermes
peuvent soumettre les écritures à validation, y compris après la revue
automatique ([mémoire](https://github.com/NousResearch/hermes-agent/blob/71d34bad1045610252eda02ee79549436896e784/website/docs/user-guide/features/memory.md#L309-L323),
[compétences](https://github.com/NousResearch/hermes-agent/blob/71d34bad1045610252eda02ee79549436896e784/website/docs/user-guide/features/skills.md#L668-L703)).
Ils sont désactivés par défaut ; les activer constitue une recommandation
pour cet essai, pas une modification effectuée ici. Cette validation n'est
pas un confinement du système de fichiers et ne remplace pas le contrôle
des écritures du dépôt.

L'inspection des réglages installés confirme l'enjeu local : mémoire et profil
utilisateur sont activés, les deux approbations d'écriture sont absentes et
valent `false`, et la revue automatique vaut `true`. Les compétences du dépôt
ne sont pas approuvées, car la liste de projets de confiance est vide. Aucun
souvenir ni historique personnel n'a été lu. Le complément cite le code
installé qui résout ces valeurs ; ce ne sont pas des réglages appliqués par
l'audit.

AI Context peut accueillir le résultat validé d'un apprentissage. Il n'a pas
besoin de devenir un deuxième runtime apprenant, ni de conserver toutes les
conversations. La nouvelle valeur à prouver est le transfert utile d'une leçon,
avec ses exceptions, et le bénéfice net après acquisition et validation.

## Suites, validation et décision

Le classement ci-dessous découle des défauts observés et de la frontière
proposée. Ce sont des reprises proposées ; aucun changement d'implémentation
dans ces périmètres n'est effectué par l'audit.

| Priorité proposée | Reprise et périmètre | Preuve d'acceptation | Critère d'arrêt |
|---|---|---|---|
| Immédiate, fiabilité | Faire respecter la distinction existante entre lecture, correction et livraison ; préciser l'applicabilité des contrôles, périmètre workflow | Une recherche sourcée termine sans suite globale ; une correction conserve les contrôles adaptés à son risque ; aucun contournement des contrôles de livraison | Une nouvelle règle augmente la cérémonie sans améliorer réussite ou coût sur cas inédits |
| Immédiate, qualité séparée | Arrêter les tests si le dossier temporaire ne peut pas être créé, périmètre quality ; défaut prouvé dans `tests/unit/test-review-delta-uncommitted.sh:12-35` et les journaux analysés | Refus simulé de création ; aucune écriture ni suppression dans le dossier appelant | Ne pas masquer le défaut en élargissant arbitrairement les droits du pilote |
| Fiabiliser avant la prochaine mesure | Réparer la branche optionnelle du compteur de contexte et signaler le remplacement de l'ancienne décision de reprise, périmètre core avec documentation workflow | Branche optionnelle exercée ; texte effectivement compté ; ancienne décision reliée au contrat courant | Ne pas publier un coût exact ou une fraîcheur sémantique sans preuve |
| Améliorer la recherche existante | Accepter les requêtes commençant par des options et expliciter les résultats ambigus, périmètre core | Les trois requêtes actuellement refusées passent ; les sept fiches du terme ambigu restent accessibles ; cas inédits évalués séparément | Ne pas confondre rappel des mots-clés renseignés et gain de tâche |
| Ensuite | Réutiliser les sorties locales de recherche et reprise dans un contexte compact, périmètre core | Sources, versions, portée et erreurs explicites ; même réponse avec moins de lecture sur des tâches inédites | Aucun avantage observé ; aucun index vectoriel à ajouter sans échec de recherche démontré |
| Avant partage | Exclure les connaissances retirées et respecter les droits réels, périmètre workflow ; HANDOFF vers core si le contrat change | Cas de retrait, version périmée, projet non autorisé et hub indisponible ; une absence reste explicite | Ne pas exposer le hub à plusieurs projets tant que ces cas échouent |
| Conditionnelle | Promouvoir une leçon validée depuis les propositions du runtime, périmètre workflow | Source de l'épisode, portée, exceptions, cas inédit réussi, contre-exemple refusé, retrait et retour arrière | Coût total supérieur au gain réutilisé ou application indue d'une leçon |

Les suites dans un autre périmètre exigent une reprise explicite. Elles ne
créent pas automatiquement de nouvelles fiches de process. Le garde-fou du
projet limite déjà cette prolifération (`.ai/guardrails.md:45-61`). L'initiative
de fédération avait été arrêtée faute d'adoption ; l'association à Hermes ne
suffit pas à justifier sa réouverture
(`.docs/features/product/knowledge-federation.md:50-54`).

Pour un essai Hermes ultérieur, quatre conditions permettraient de séparer
les effets : contexte AI Context absent ou allégé, croisé avec apprentissage
Hermes désactivé ou activé. Il faudrait garder modèle, outils, permissions et
faits comparables, inclure les épisodes d'acquisition, puis tester des cas
inédits et des exceptions. Le quota, la connexion et le budget de cette
expérience devraient être vérifiés avant son lancement. Ce pilote ne vaut
pas autorisation de prolonger indéfiniment la consommation.

Le bénéfice minimal utile doit être fixé avant de regarder les prochains
résultats. Proposition à arbitrer pour cette suite : au moins dix points de
réussite gagnés, ou vingt pour cent de temps économisé à qualité constante,
sans nouvelle violation critique du périmètre. Ce sont des seuils proposés,
pas des effets observés ni une puissance statistique déjà établie.

La prochaine expérience utile doit distinguer des tâches réelles inédites,
une reprise dans le temps et un transfert de procédure avec contre-exemple.
Le protocole prévoit déjà ces axes (`docs/benchmarks/PILOT.md:158-170`).
Ils ne seront pas lancés automatiquement à la place des essais autorisés.

## Décision et preuves conservées

Le pilote justifie de suspendre l'épaississement de la couche générale et de
traiter d'abord son coût et son applicabilité. Il ne justifie pas une promesse
publique de gain universel. Sur les quatre tâches simples, le témoin atteint
le plafond ; augmenter seulement le nombre de répétitions serait moins
informatif qu'ajouter des tâches réelles inédites et une comparaison du noyau
allégé. La valeur propre de la traçabilité et de la mémoire de projet reste
à mesurer dans un travail durable.

Conserver les connaissances déjà utiles et versionnées est une recommandation
de produit. L'avantage d'un noyau allégé reste une **Hypothèse** à tester.
La campagne ne suffit pas à déclencher le critère d'arrêt général de
l'initiative, qui demande une évaluation sur des applications réelles. Elle
suffit à refuser la généralisation du gain historique et une intégration
complète non évaluée dans Hermes.

Le registre de l'audit est `.docs/pilots/2026-10-17-ai-context-hermes.md`.
Les suites d'implémentation y sont reportées avec leur périmètre ; aucune
installation, fusion, publication distante ou modification d'Hermes n'est
réalisée. L'initiative benchmark reste ouverte ; la conclusion de cet audit est
établie. Pour l'état de revue et des contrôles du changement, consulter
`.docs/features/product/agent-efficacy-benchmark.worklog.md`.

Le bundle brut reste local et ignoré par Git. La commande ci-dessous exige
ce dossier privé déjà présent et ne fonctionne pas depuis un clone neuf seul.
L'accès du mainteneur à ces fichiers n'est pas une vérification par un tiers :

`docs/benchmarks/runs/local-preparation-20261017-3093kqz7/campaign/2026-10-17-macos-gpt56-medium-pilot-r2/`

Son manifeste porte l'empreinte SHA-256
`81c8ca984c7bd3dee9ba85c7589597f4e5eb09f31f06bbb4909c839dfb583cdf`.
Les sources figées sont ai_context au commit
`ed852fcc875fcb564397047ce62dcd5545f8f4c5` et bob-cadrage au commit
`6e09f9e0ed71b94e7d79806de8ccfdf4519e38d4`. Les deux clones restent propres.
L'inventaire Git du dossier Bob original est identique après normalisation
de l'espace initial retiré lors de sa capture ; cela compare l'inventaire,
pas l'intégralité des octets de ses fichiers déjà modifiés.

Reproduction locale de la vérification et du calcul, avec le Python compatible
dans `PATH` :

```bash
bash tests/bench/run-bench.sh --verify-evidence docs/benchmarks/runs/local-preparation-20261017-3093kqz7/campaign/2026-10-17-macos-gpt56-medium-pilot-r2
python3 docs/benchmarks/runs/local-preparation-20261017-3093kqz7/analyse-final-pilot.py
```

La vérification détecte les incohérences du bundle ; elle ne signe pas
l'identité du producteur. Une publication externe demanderait de conserver
et de relire les preuves brutes, ainsi qu'une provenance contrôlée séparément.
Les fichiers de résultat et d'analyse joints sont des copies de restitution,
pas un remplacement du bundle.

## État de validation du changement

L'intégrité locale du pilote, les profils et les agrégats sont vérifiés ; la
suite complète rend `BASELINE: ok` sur 89 scripts. Les sondes complémentaires
conservent leurs échecs de recherche et de comptage ; elles ne sont pas
annoncées vertes.

Le refus automatique initial de la revue est conservé dans le journal. Le
mainteneur a ensuite autorisé explicitement la copie locale temporaire des
jetons et l'envoi du changement préparé à ChatGPT, sans achat ni clé API.
La première revue externe, sur l'empreinte `109a68a5`, a rendu `blocked` :
statut local des preuves insuffisamment explicite, intervalles absents et
contradiction Linux/macOS. Ces trois points sont corrigés dans ce rapport,
son analyse et le guide. Le profil temporaire de cette revue a été supprimé.

Une seconde passe, sur l'empreinte `84a789a9`, a demandé le refus préalable
de Python antérieur à 3.10 sur macOS. Cette protection est ajoutée au lanceur
pour les campagnes futures, avec refus simulé avant réservation et appel
d'agent, puis acceptation simulée de 3.10. Le pilote figé sous Python 3.12
reste inchangé. Le constat exigeant une preuve de cette même passe avant sa
génération est écarté comme circulaire ; les anciennes preuves sont conservées.
Les espaces terminaux de leurs champs vides sont supprimés sans changer les
verdicts ni le contenu des constats.

La clôture technique exige une nouvelle preuve sur l'empreinte corrigée,
au niveau standard. Son résultat, les contrôles finaux et la suppression du
profil sont consignés dans
`.docs/features/product/agent-efficacy-benchmark.worklog.md` et dans le dossier
`review/` de cette fiche. Une preuve périmée ou bloquante ne vaut pas validation.
La revue du dossier local ne vaut pas certification publique du pilote.
Aucun commit, push, achat ou changement Hermes n'est effectué par cet audit.
