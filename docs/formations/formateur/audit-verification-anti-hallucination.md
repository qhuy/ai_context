# Point 3 — Audit de nos techniques de vérification : comment on s'assure que l'IA n'hallucine pas

> Audit sur pièces du dépôt ai_context v1.15.0, le 26 octobre 2026. Chaque mécanisme est classé selon qu'il est **mécanique** (un script le vérifie, même entrée même résultat) ou **procédural** (l'agent est censé l'appliquer, et un humain peut le contrôler). Cette distinction est le cœur de l'audit : une règle procédurale n'arrête pas une hallucination, elle la rend visible.

---

## 1. Le constat de départ

On ne peut pas empêcher un modèle de produire une affirmation plausible mais fausse. C'est une propriété du modèle, pas un bug. ai_context n'essaie donc pas de rendre l'agent infaillible. Il travaille sur quatre fronts :

1. **Réduire les occasions d'inventer** : donner le bon contexte avant que l'agent n'en ait besoin.
2. **Rendre chaque affirmation vérifiable** : une discipline de preuve, avec des étiquettes obligatoires.
3. **Vérifier mécaniquement ce qui peut l'être** : des gates qui bloquent le commit, la fin de tour et la livraison.
4. **Faire relire par quelqu'un d'autre** : une revue indépendante, proportionnée au risque, rattachée au changement exact.

Et un cinquième front, plus rare : **mesurer** que tout cela sert à quelque chose.

---

## 2. Inventaire des mécanismes

### Front 1 — Réduire les occasions d'inventer

| Mécanisme | Ce qu'il fait | Nature |
|---|---|---|
| Fiche injectée avant édition | Le hook avant outil injecte la fiche qui couvre le fichier que l'agent va modifier. L'agent lit le contrat réel au lieu de le deviner. | Mécanique (hook, Claude Code) |
| Recherche avant investigation | Règle : avant d'investiguer un sujet, chercher dans les fiches par intention. Les fiches terminées portent la connaissance capitalisée. | Procédurale, outillée (`features-search.sh`) |
| Pas de sortie non bornée | Règle : filtrer, compter, lire un extrait. Un dump reste dans le contexte et dégrade le raisonnement jusqu'à la fin de la session. | Procédurale, rappelée à chaque tour |
| Rappel des règles à chaque tour | Le hook de début de tour réinjecte les règles dures et l'inventaire des features actives. | Mécanique (hook, Claude Code et Codex) |

**Verdict** : solide côté Claude Code, partiel côté Codex, absent côté Cursor et Copilot. La règle de recherche avant investigation repose sur l'agent.

### Front 2 — Rendre chaque affirmation vérifiable

| Mécanisme | Ce qu'il fait | Nature |
|---|---|---|
| Trois étiquettes obligatoires | Toute affirmation de fonctionnement est **Prouvée** (fichier et ligne, commande et sortie, doc officielle, mesure), **Hypothèse** (avec ce qui la confirmerait) ou **À vérifier** (bloquante si elle change la décision). L'affirmation nue est interdite. | Procédurale |
| Quatre sources de preuve | Un « Prouvé » dit par quelle source : interface observée, réponse d'API, état persisté, code lu. Chacune prouve une chose et pas une autre. Une écriture exige deux sources dont l'état persisté. Une conclusion tirée du code « attend une exécution ». | Procédurale |
| Chiffres publiés | Un chiffre dans un artefact durable est re-mesuré après la dernière édition, publié avec sa commande et son contexte, jamais recopié d'une session antérieure. | Procédurale |
| Réutilisation d'une preuve | Une preuve reste valable tant que les chemins qu'elle couvre n'ont pas bougé ; périmètre nommé, invalidation explicite ; les checks déterministes de la gate se rejouent toujours. Registre de reprise dans un fichier `checkpoint.md`. | Procédurale |
| Ligne « Sources : » | Toute réponse fondée sur le projet se termine par la liste des fiches, fichiers et commandes réellement utilisés. | Procédurale, rappelée à chaque tour |
| Fin de tâche en trois états | « Lecture terminée », « Modification vérifiée », « Prêt à livrer ». L'agent doit dire dans quel état il rend la main, et seul le dernier autorise commit ou PR. | Procédurale |

**Verdict** : c'est le front le plus riche et le plus dépendant de l'agent. Aucun script ne vérifie qu'une phrase porte une étiquette ou qu'une ligne « Sources » est présente. L'intérêt est ailleurs : ces règles rendent l'hallucination **détectable par un humain en une lecture**. Une affirmation sans étiquette ni source est, par contrat, suspecte.

### Front 3 — Vérifier mécaniquement

| Mécanisme | Ce qu'il fait | Nature |
|---|---|---|
| Fraîcheur au commit | Un fichier couvert par une fiche ne se commite pas sans sa fiche ou son worklog. Hook git, donc valable pour tous les outils et les humains. | Mécanique |
| Fraîcheur en fin de tour | Même contrôle quand l'agent veut clore sa réponse ; s'il échoue, l'agent est renvoyé travailler avec la raison. Les écritures automatiques de la fin de tour sont signalées. | Mécanique (Claude Code, Codex) |
| Empreinte du delta | Une somme de contrôle du changement exact. | Mécanique |
| Preuve de revue rattachée au delta | Une revue est un fichier déposé dans le dossier de la fiche avec l'empreinte du changement relu, son niveau et son verdict. La livraison refuse le feu vert si l'empreinte ne correspond plus au changement courant. | Mécanique |
| Niveau de revue par risque | Trivial, standard ou risqué, calculé depuis les fichiers touchés. Une lecture impossible donne une erreur, jamais un niveau par défaut. La preuve doit couvrir le niveau. | Mécanique |
| Non-régression hors cadrage | Suite complète de tests sur la branche, puis sur la base si elle est rouge. Régression et non-concluant bloquent ; préexistant est accepté et nommé. Le cache des résultats est invalidé par empreinte. | Mécanique |
| Lignes contractuelles de commit | Un projet peut exiger des lignes obligatoires dans chaque message de commit, vérifiées par le hook. | Mécanique, optionnel |
| Auto-progression prudente | Un commit de documentation seule ne fait plus passer une fiche à « en cours ». | Mécanique |

**Verdict** : c'est là que l'hallucination est réellement arrêtée, mais seulement sous une forme précise : **la divergence entre ce que le code fait et ce que la documentation ou la revue en dit**. Les gates ne jugent pas la vérité d'une fiche ; elles exigent qu'elle ait été touchée, qu'une revue existe pour ce changement exact, et que les tests n'aient pas régressé.

### Front 4 — Faire relire par quelqu'un d'autre

| Mécanisme | Ce qu'il fait | Nature |
|---|---|---|
| Revue adverse croisée | La revue est demandée à **l'autre fournisseur** (Claude relu par Codex, Codex relu par Claude). Raison documentée : un agent qui relit son propre travail partage les angles morts qui l'ont produit. | Mécanique dans l'orchestration, procédurale dans le contenu |
| Repli annoncé | Si l'autre fournisseur ne répond pas, l'auteur est rappelé dans un processus neuf sans son historique, et la preuve porte « revue non croisée ». Une sortie inexploitable ne vaut jamais feu vert. | Mécanique |
| Débat pour le risqué | Pour un changement risqué, revue par débat arbitré, avec un plafond d'itérations. | Mécanique dans l'orchestration |
| Grille de défauts | Douze défauts types, sévérité plafonnée, restitution en deux axes (métier, standards). | Procédurale |

**Verdict** : la relecture par un autre modèle est la seule technique qui attaque l'hallucination **à la source**, en cassant la corrélation entre celui qui écrit et celui qui relit. Elle dépend d'une seconde CLI installée et authentifiée ; sans elle, on retombe sur une auto-relecture, honnêtement étiquetée.

### Front 5 — Mesurer

| Mécanisme | Ce qu'il fait | Nature |
|---|---|---|
| Tests des vérificateurs | Les scripts de contrôle ont leurs propres tests unitaires (fraîcheur, empreinte, preuve de revue, non-régression, revue adverse…). Les vérificateurs sont eux-mêmes vérifiés. | Mécanique, CI |
| Banc de mesure avec et sans ai_context | Initiative pour prouver, de façon rejouable par un tiers, qu'ai_context améliore le taux de succès d'un agent sur une suite de tâches figée. Un résultat négatif doit être publié tel quel. | En cours (phase revue) |
| Mesures de coût du contexte | Les gains annoncés (déduplication, rappel borné) sont mesurés et datés dans les fiches. | Procédurale, documentée |

**Verdict** : le banc de mesure est la pièce qui manque encore. Aujourd'hui, la valeur anti-hallucination d'ai_context est argumentée et outillée, pas démontrée par une campagne complète.

---

## 3. Ce que l'audit relève comme limites

À dire honnêtement en formation.

1. **La discipline de preuve n'est pas mécanisée.** Rien n'empêche l'agent d'écrire « le hook bloque » sans source. La règle permet à l'humain de le voir, pas de l'empêcher. Il faut donc que les humains lisent les réponses avec cette grille.
2. **Les gates vérifient la présence, pas la vérité.** La fraîcheur exige qu'une fiche soit touchée, pas qu'elle dise vrai. La quality gate le dit elle-même : « confirmer que la fiche raconte le vrai contrat » est une décision humaine.
3. **Tout est contournable par un humain.** `git commit --no-verify`, la variable qui coupe la gate de fin de tour, l'opt-out de la revue adverse. C'est voulu (travail en cours, urgence), mais c'est une porte.
4. **La couverture dépend de l'outil.** Claude Code a tout ; Codex l'essentiel ; Cursor et Copilot n'ont que les hooks git. Un développeur sous Copilot n'a ni fiche injectée ni gate de fin de tour.
5. **La revue croisée dépend d'une seconde CLI.** Sans elle, la revue est une auto-relecture dans un processus neuf, étiquetée comme telle. C'est mieux que rien, ce n'est pas indépendant.
6. **L'effet de la compaction n'est pas documenté.** Quand la fenêtre de contexte est résumée, on ne sait pas précisément ce qui survit des injections. Hypothèse à vérifier.
7. **La preuve de valeur n'est pas finie.** Le banc de mesure est en phase de revue ; aucune campagne complète publiée à ce jour.

---

## 4. Comment on s'en sert, concrètement

Pour un développeur de l'équipe, « s'assurer que l'IA n'hallucine pas » se résume à cinq gestes :

1. **Exiger l'étiquette.** À chaque affirmation de fonctionnement sans source, demander : prouvé, hypothèse ou à vérifier ? Ne jamais répondre « ok » à une affirmation nue.
2. **Lire la ligne « Sources »** en fin de réponse. Si elle manque sur une réponse fondée sur le projet, la réponse n'est pas conforme.
3. **Laisser les gates travailler.** Ne pas contourner un commit refusé : corriger la fiche. Ne pas couper la gate de fin de tour sauf travail en cours assumé.
4. **Demander une revue au bon niveau** avant de livrer, et vérifier que la preuve de revue porte l'empreinte du changement courant. Si la preuve dit « non croisée », le savoir.
5. **Rejouer les chiffres.** Tout nombre qu'on publie se re-mesure avec sa commande. On ne recopie pas.

---

## Sources

- `.ai/workflows/evidence-discipline.md` : étiquettes, chiffres publiés, réutilisation d'une preuve, nature de la preuve (quatre sources).
- `.ai/quality/QUALITY_GATE.md` : frontière auto/humain, lignes « Revue du delta exact », « Profondeur de la revue », « Non-régression hors cadrage ».
- `.docs/features/quality/review-evidence-gate.md` : empreinte, preuve de revue, non-régression, fin de tâche en trois états.
- `.docs/features/quality/review-depth-by-risk.md` : trois niveaux, erreur plutôt que niveau par défaut.
- `.docs/features/core/aic-review-adverse-ai.md` : revue par l'autre fournisseur, repli « non croisée », opt-out.
- `.docs/features/workflow/stop-turn-doc-gate.md` : gate de fin de tour.
- `.docs/features/workflow/agent-behavior.md` : ligne « Sources », transparence du contexte chargé.
- `.docs/features/product/agent-efficacy-benchmark.md` : banc de mesure, phase `review`, résultat négatif publiable.
- `.docs/features/core/session-injection-dedup.md` et `.ai/scripts/features-for-path.sh` : injection avant édition.
- `CHANGELOG.md` § 1.12.0 à 1.15.0 : trois états, ligne Sources, avertissements de revue non bloquants, auto-progression.
- `tests/unit/` : 97 tests unitaires le 26 octobre 2026, dont ceux des vérificateurs cités (`ls tests/unit | wc -l`).
- `.claude/settings.json` : événements de hooks (vérifiés le 12 octobre, inchangés dans le diff depuis).
