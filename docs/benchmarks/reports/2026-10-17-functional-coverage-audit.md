# Couverture fonctionnelle d'AI Context et compatibilité locale Hermes

**La recherche des mots-clés renseignés fonctionne largement. Cela ne prouve
pas un gain global pour l'agent : le pilote de 48 cellules reste négatif.**
Ce complément distingue les fonctions présentes, les mesures locales et les
bénéfices encore inconnus. Il prolonge le [rapport de décision](2026-10-17-ai-context-hermes-audit.md)
sans lancer de nouvelle campagne de modèle, acheter des crédits ou changer
les moteurs AI Context et Hermes. Les [données calculées](2026-10-17-functional-coverage-analysis.json)
conservent les mesures et empreintes des sources.

## Ce qui est couvert

| Dimension | Force vérifiée | Faiblesse ou limite | Niveau de preuve |
|---|---|---|---|
| Efficacité globale | Réponses fonctionnelles et sourcées dans les 23 cellules notées avec AI Context | 22 réussites complètes sur 24 contre 24 ; temps moyen multiplié par 4,29 ; compteur de tokens multiplié par 3,19 sur les 23 paires disponibles | Campagne réelle, quatre exercices synthétiques, pas une généralisation |
| Recherche documentaire | Fiche attendue dans les cinq premières pour 643 occurrences sur 646 dans AI Context et 1 098 sur 1 100 dans Bob | Mots-clés connus du système ; trois erreurs de lecture des arguments et ambiguïtés décrites ci-dessous | Mesure déterministe sur les deux corpus figés |
| Questions inédites | Un jeu de référence de recherche existe ; son test passe dans la suite locale | Onze requêtes de référence ne mesurent pas le rappel sur les formulations spontanées d'utilisateurs | `tests/fixtures/features-search-golden.json` ; journal de suite locale |
| Reprise et fraîcheur technique | Le consommateur refuse l'ancien index après échec de reconstruction | Une ancienne fiche conserve un contrat contraire ; la fraîcheur technique ne garantit pas la vérité du texte | Code et contradiction documentaire cités ci-dessous |
| Traçabilité | Décisions, sources et état sont des documents versionnés, utilisables par plusieurs outils | Leur bénéfice après interruption, compaction et changement de personne reste inconnu | `.docs/features/core/feature-mesh.md:51-83` ; pas de mesure longitudinale |
| Respect du périmètre | Contrôles et correcteurs détectent les débordements | Dans le pilote, une suite générale provoque une écriture parasite ; une autre cellule atteint le délai après les contrôles | Deux journaux analysés dans le rapport principal ; échecs conservés |
| Volume du rappel initial | 2 259 caractères par défaut sur l'état audité | Ce n'est pas tout le contexte ; le compteur optionnel exact est cassé | Mesure locale et sonde de branche ci-dessous |
| Connaissances partagées | Publication, recherche, lien et import existent | Fraîcheur déclarative, droits non appliqués par les étiquettes, retrait non filtré automatiquement | `.docs/features/workflow/knowledge-publish-search-link.md:50-118` ; `.ai/scripts/knowledge.sh:148-155,353-396` |
| Compatibilité Hermes | Le chargeur installé accepte le fichier d'entrée du projet | Aucun agent Hermes exécuté ; respect des consignes, coût et qualité encore inconnus | Sonde locale isolée sans fournisseur de modèle |
| Apprentissage | Hermes possède mémoire, propositions de compétences et registre réversible | Aucun bénéfice net d'apprentissage mesuré ; les approbations d'écriture sont désactivées dans les réglages actuels | Sources et configuration locale sélectionnée ; aucun historique personnel lu |

La suite générale passe sur 89 scripts. Elle étaye les contrats qu'elle teste,
pas la vérité de tous les documents ni le rendement du produit. Le journal est
conservé sous `runs/local-preparation-20261017-3093kqz7/logs/final-gate/full-suite-branch.log`.

## Recherche sur l'ensemble des mots-clés renseignés

Commande réutilisée :

```bash
bash tests/bench-features-search-keywords.sh <clone-figé> .docs/features
```

Le script extrait les fiches du commit source dans un dossier temporaire et
utilise le moteur candidat sans le modifier (`tests/bench-features-search-keywords.sh:39-71`).
Les sources sont les mêmes que celles du pilote : AI Context `ed852fcc875fcb564397047ce62dcd5545f8f4c5`
et Bob `6e09f9e0ed71b94e7d79806de8ccfdf4519e38d4`.

| Corpus | Fiches indexées | Occurrences de mots-clés | Fiche dans les cinq premières | Première place, requêtes à propriétaire unique selon le test | Erreurs de recherche |
|---|---:|---:|---:|---:|---:|
| AI Context | 84 | 646 | 643, soit 99,54 % | 641 sur 644 | 3 |
| Bob | 123 | 1 100 | 1 098, soit 99,82 % | 906 sur 907 | 0 |

Ces pourcentages mesurent la cohérence de l'index avec ses propres mots-clés.
Ils ne sont ni un taux de réussite de tâche ni une mesure de recherche
sémantique indépendante. Deux listes mal formées de Bob sont normalisées par
le constructeur ; les termes invalides exclus ne sont pas comptés. Les deux
commandes retournent le code 1 : les écarts ne sont pas masqués. Elles ont
tourné simultanément ; leurs durées ne servent pas à comparer les performances.

Les trois erreurs AI Context sont les phrases commençant par `--committed-only`,
`--include-docs` et `--no-write`. Le parseur les traite comme des options
inconnues et n'offre pas de séparateur de fin d'options
(`.ai/scripts/features-search.sh:39-60`). Cela gêne précisément la recherche
de procédures de commande.

Un diagnostic ciblé de 85 requêtes ambiguës, avec le moteur inchangé, explique
les deux omissions de Bob : `GetCustomerInformations` appartient à sept fiches,
mais la sortie par défaut en montre cinq. La recherche n'a pas perdu ces
connaissances ; elle n'explicite pas suffisamment l'ambiguïté dans ce résultat
limité. La requête `Sage` place la fiche attendue en deuxième position : le
comptage du test distingue la casse, tandis que la recherche rapproche aussi
une autre fiche portant cet alias. Aucun ajustement du moteur ni nouveau
score officiel n'est introduit après ce diagnostic.

Les journaux sont dans `runs/local-preparation-20261017-3093kqz7/logs/coverage-audit/` ;
le diagnostic est dans `keyword-diagnostics/result.json` du même dossier privé.

## Mesure du contexte et contradiction documentaire

`bash .ai/scripts/measure-context-size.sh` mesure **2 259 caractères** :
1 412 statiques et 847 d'inventaire. Avec `AI_CONTEXT_SHOW_ALL_STATUS=1`, le
total devient **2 453**. La dépendance de comptage exacte n'est pas installée ;
les fourchettes affichées restent des estimations. Les hooks étaient désactivés
dans la campagne : ces volumes ne peuvent pas expliquer directement ses tokens.

Une dépendance factice, limitée au processus de sonde, rend seulement l'import
possible pour exercer la branche optionnelle. Le script échoue alors avec
`line 44: $1: unbound variable` : `exact_tokens` exige un argument mais son
appel n'en passe aucun (`.ai/scripts/measure-context-size.sh:43-69`). Aucun
token réel n'est mesuré par cette sonde. Le compteur CLI de la campagne est
indépendant de cet outil et reste valide. La correction doit aussi vérifier
le passage du texte à Python, avant de promettre une mesure exacte.

L'ancienne fiche de reprise demande encore de garder le comportement tolérant
en cas d'échec (`.docs/features/workflow/resume-index-freshness.md:69,83`).
Le code actuel refuse au contraire l'ancien index et sort en erreur
(`.ai/scripts/resume-features.sh:45-54`), conformément au contrat plus récent
(`.docs/features/core/feature-intent-retrieval.md:385-387`). Il faut signaler
explicitement le remplacement de cette ancienne décision. C'est une
contradiction documentaire démontrée, pas un défaut du refus actuel du cache.

## Hermes réellement installé

Le dépôt local officiel est à la version **0.22.2**, commit
`d923a5eb487a17c0a68801bba9ef0f56c81040a8`, et reste propre. La version est
confirmée par Git et `install-stamp.json`. La référence documentaire initiale
0.21.7 du rapport principal est distincte de cette installation vérifiée.

L'inspection ne lit que les clés de configuration utiles, sans identifiants,
historique ou souvenirs personnels. La découverte des compétences projet est
activée par défaut, mais la liste des projets approuvés est vide : les
compétences AI Context ne sont donc pas actuellement approuvées. Mémoire et
profil utilisateur sont activés. Les approbations `memory.write_approval` et
`skills.write_approval` sont absentes et valent `false`. La revue automatique
vaut `true` par défaut. Les valeurs et leur résolution sont dans
`hermes_cli/config_defaults.py:811,1311,1455,1477` du commit installé.

Une sonde appelle uniquement `agent.prompt_builder.build_context_files_prompt`
avec le répertoire du projet, un profil vide et le chargement personnel
désactivé. Elle utilise l'environnement de dépendances existant, sans lancer
le démarrage CLI. Le résultat contient les **1 968 caractères** du fichier
`AGENTS.md`, dans un bloc de **2 079 caractères**. Aucun fournisseur de modèle
n'est appelé. Le contrôle Python refuse dix tentatives d'opérations pendant
l'initialisation : huit créations de dossiers, un sous-processus et une
lecture sensible. Ces refus limitent la portée du test ; ce n'est pas une
exécution normale du profil personnel. Le chargeur fonctionne sous ces
contraintes, sans preuve que l'agent suivra ensuite le lien vers `.ai/index.md`.

Sources installées : `agent/prompt_builder.py:1722,1852-1882` ; sources
[épinglées du chargeur](https://github.com/NousResearch/hermes-agent/blob/d923a5eb487a17c0a68801bba9ef0f56c81040a8/agent/prompt_builder.py#L1722)
et [valeurs par défaut](https://github.com/NousResearch/hermes-agent/blob/d923a5eb487a17c0a68801bba9ef0f56c81040a8/hermes_cli/config_defaults.py#L1311).
La trace est `hermes-offline-context-probe-with-dependencies.json` dans la
préparation privée. Aucun réglage ni fichier Hermes n'est changé.

## Conséquences pour la décision

Conserver les documents et la recherche existants est rationnel ; leur gain
net pour l'agent reste à démontrer. Réparer les erreurs d'arguments, expliciter
les ambiguïtés et rendre l'instrumentation fiable sont des améliorations
concrètes avant toute extension de moteur. La contradiction documentaire
montre aussi le besoin de retrait ou de remplacement explicite des décisions.

Pour Hermes, commencer par le contexte projet et des lectures ciblées, puis
mesurer le comportement. Ne pas approuver d'un bloc toutes les compétences.
Avant un essai contrôlé, rendre explicites la revue automatique, l'écriture
des souvenirs et les droits des outils. Ne pas faire évoluer AI Context en
deuxième mémoire autonome : il reçoit les leçons validées et sourcées ; le
runtime propose et expérimente. Le bénéfice sur une tâche inédite, après
comptage de l'acquisition et de la validation, reste à mesurer.
