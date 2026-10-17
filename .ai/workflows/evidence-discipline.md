# Procédure interne — evidence-discipline

**Goal** : éliminer les suppositions des sorties d'agent — toute affirmation de fonctionnement porte sa preuve ou son étiquette d'incertitude.

**Role** : Contrat transverse. S'applique à toute analyse, review, diagnostic, cadrage ou affirmation sur le comportement d'un système (code, outil, API, doc).

## Règle

Une affirmation de fonctionnement (« X fait Y », « le hook bloque », « cette lib supporte Z ») n'est recevable que sous l'une de ces trois formes :

| Étiquette | Exigence |
|---|---|
| **Prouvé** | source vérifiable citée : fichier:ligne lu, commande exécutée avec sa sortie, doc officielle (URL), mesure |
| **Hypothèse** | marquée explicitement comme telle, avec ce qui la confirmerait ou l'infirmerait |
| **À vérifier** | inconnue nommée ; BLOQUANTE si elle peut changer la décision, la route ou le DONE |

Interdit : l'affirmation nue — un fonctionnement énoncé comme un fait sans source ni étiquette.

## Chiffres publiés

Un chiffre écrit dans un artefact durable (CHANGELOG, fiche, worklog, message de commit, rapport) est une affirmation comme une autre — et la plus facile à recopier sans la vérifier. Trois exigences s'ajoutent :

| Exigence | Règle |
|---|---|
| **Fraîcheur** | re-mesurer APRÈS la dernière édition susceptible de changer la valeur. Une valeur recalculée de tête depuis une mesure antérieure n'est pas une mesure. |
| **Contexte** | publier la commande exacte et l'endroit où elle a tourné (repo source, scaffold rendu, worktree). Deux contextes donnent deux valeurs différentes, toutes deux « vraies ». |
| **Provenance** | un chiffre hérité d'un autre agent ou d'une session antérieure est re-exécuté avant publication, ou cité avec sa commande et sa date. Jamais recopié tel quel. |

Corollaire : « mesure reproductible » n'est pas une formule de style, c'est un engagement — si la commande n'est pas dans le texte, le chiffre n'est pas reproductible.

## Réutilisation d'une preuve

Une preuve d'exécution (test vert, parcours vérifié, check passé) reste valable
tant que le delta qu'elle couvre n'a pas bougé. La rejouer par principe coûte
autant que la première fois et n'apporte rien de plus.

Les états de fin de tâche restent distincts. « Lecture terminée » signifie que
la tâche n'a modifié durablement aucun fichier du dépôt, ni par édition ni par commande (tests compris) ; les fichiers temporaires et caches internes des commandes de lecture ne comptent pas ; en cas de doute, la traiter comme une modification ; aucune validation de livraison. « Modification vérifiée »
exige la validation complète actuelle après toute modification, y compris sans
commit. « Prêt à livrer » conserve cette validation complète sans allègement.

| Exigence | Règle |
|---|---|
| **Périmètre nommé** | réutiliser une preuve suppose de dire ce qu'elle couvre : chemins, commit ou périmètre exact. Une preuve sans périmètre ne se réutilise pas. |
| **Invalidation explicite** | dès qu'un de ces chemins change, la preuve est périmée et se rejoue. Le doute sur le périmètre vaut invalidation. |
| **Validation complète à rejouer** | les checks déterministes de la quality gate (`.ai/workflows/quality-gate.md`) se rejouent avant d'annoncer « Modification vérifiée » et restent requis pour « Prêt à livrer », même si rien n'a bougé. Une preuve d'exécution antérieure (build, tests, parcours) reste réutilisable pour ces états aux deux conditions ci-dessus, citée avec son périmètre, sa date et sa commande. |

Une preuve héritée d'un autre agent se réutilise aux mêmes conditions, avec sa
date et sa commande : la règle de provenance ci-dessus ne change pas.

Une preuve réutilisée se consigne avec trois champs : ce qu'elle prouve, le
périmètre qu'elle couvre (chemins ou commit) et ce qui l'invalide. Une preuve
sans ces trois champs se rejoue. Après une reprise ou une compaction de
contexte, relire ce registre plutôt que de rejouer par principe.

### Registre de reprise

Le registre des preuves réutilisables a un emplacement : `.docs/features/<scope>/<id>/checkpoint.md`, document de support à rédacteur unique (l'agent principal), une page. Il porte : scope et lot actif ; dernière référence de comparaison (baseline, révision, date) ; preuves avec périmètre couvert, date, fichiers modifiés depuis, état valide/invalidée ; services et URL réellement utilisés ; tenant et profil ; fixtures possédées et leur preuve de nettoyage ; blocages réels ; prochaine action exacte. Il se met à jour aux frontières de lot et avant chaque fin de session.

Le registre est un repère, jamais une preuve : « fichiers modifiés depuis » se calcule (`git diff --name-only <rev-preuve> -- <chemins couverts>` plus les fichiers non suivis), il ne s'estime pas ; une fixture sans preuve de nettoyage empêche « Modification vérifiée » et « Prêt à livrer ». `feature-resume` le lit avant le worklog quand il existe.

## Nature de la preuve

Un « Prouvé » dit aussi par quelle source. Quatre sources répondent à quatre questions différentes et aucune ne remplace automatiquement une autre :

| Source | Prouve | Ne prouve pas |
|---|---|---|
| Interface observée | ce que l'utilisateur voit | l'état persisté, la réponse transportée |
| Réponse d'API | statut, corps, en-têtes transportés | le rendu, l'état persisté |
| État persisté (lecture seule) | ce qui est enregistré | que l'utilisateur a pu l'obtenir |
| Code lu | le contrat attendu | ce qui s'est exécuté avec la configuration réelle |

Une écriture se prouve par au moins deux sources dont l'état persisté ; un échec d'interface après une écriture déclenche la lecture de l'état persisté avant toute autre action, car l'écriture peut avoir réussi. Une conclusion de code s'étiquette comme telle et attend une exécution.

## Application

- Le niveau de preuve suit l'enjeu : une exploration tolère des hypothèses étiquetées ; une décision d'architecture, un contrat, « Modification vérifiée » ou « Prêt à livrer » exigent du **Prouvé**.
- Une hypothèse ne peut pas rester une hypothèse si elle a une probabilité crédible de changer le scope, la route, le DONE ou la validation (règle d'`aic-frame`, généralisée ici).
- Vérifier coûte moins cher que corriger : lire le fichier, lancer la commande, fetcher la doc AVANT d'affirmer.
- Les artefacts durables portent leurs preuves : section Validation des fiches (sorties de commandes datées), colonne `evidence` des registres, `evidence` des frames.

## Précédents internes (la règle généralise l'existant)

- `aic-frame` : table des incertitudes (Bloquant maintenant / Hypothèse de travail / Risque accepté / À valider plus tard).
- Registre natif `.ai/native-context-support.tsv` : statut `confirmed` impossible sans colonne `evidence`.
- Quality gate : evidence (build/tests) exigée avant « Modification vérifiée » et conservée pour « Prêt à livrer ».

## Enforcement

- **Comportemental** : hard rule injectée à chaque tour (`.ai/reminder.md`) et portée par `AGENTS.md` (tous agents).
- **Structurel** : les skills d'analyse (`aic-review`, `aic-diagnose`, `aic-pilot`, `aic-frame`) exigent l'étiquetage dans leurs règles non négociables.
- **Limite assumée** : la véracité d'une affirmation n'est pas vérifiable mécaniquement — aucun gate bash ne le prétend, et les hooks LLM-juges restent interdits (`codex-hooks-parity`). Ce contrat est une discipline outillée, pas une garantie machine.
