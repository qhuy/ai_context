# AI Context Index — ai_context

> Template copier pour industrialiser le contexte des agents IA

Entrée unique des agents. Mode par défaut : **lean context**. Vocabulaire du
framework (Pack A, shim, touches, HANDOFF, frame, OKF, dogfood...) : voir
[`GLOSSARY.md`](../GLOSSARY.md).

## Pack A — always load

Lire uniquement ceci au démarrage :

- Requête utilisateur.
- Ce fichier (`.ai/index.md`).
- `git status --short`.
- Fichiers d'implémentation les plus proches, trouvés par `rg` ciblé.

Invariants :
- Un scope primaire par tâche. Cross-scope ⇒ `HANDOFF` explicite + confirmation.
- Ne charger que le contexte nécessaire. Pas de docs/catalog/index/cache/logs/full diff par défaut, ni sortie de commande non bornée : filtrer ou compter avant de lire.
- Avant `feat:` : une fiche `.docs/features/<scope>/<id>.md` doit être créée ou mise à jour.
- Fin de tâche, trois états : **Lecture terminée** (aucune modification durable du dépôt ; en cas de doute, c'est une modification) sans validation de livraison ; **Modification vérifiée**, même sans commit : gate proportionnée (tests du périmètre et docs impactées), sans suite complète ; **Prêt à livrer**, seul état qui autorise commit, PR ou `feature-done` après accord humain : validation complète, suite complète comprise. Définition de référence : `.ai/workflows/quality-gate.md`.
- Commits en français.

## Commit & Doc Level

Choisir le type de commit selon l'intention :

- `feat:` : nouveau comportement utilisateur, agent, workflow ou contrat ; exige une fiche feature créée ou mise à jour dans le même commit.
- `fix:` : correction d'un comportement cassé ou dangereux ; rattacher à une fiche existante si un `touches:` couvre la surface.
- `refactor:` : restructuration sans changement de comportement attendu ; documenter l'impact dans le worklog de la feature couvrante.
- `chore:` : maintenance, outillage ou métadonnées sans effet produit direct ; pas de contournement pour livrer une vraie feature sans fiche.
- `docs:` : documentation seule ; utiliser si le delta ne modifie ni comportement runtime ni contrat.

`doc.level` :

- `brief` : changement interne étroit, faible risque, sans nouveau contrat durable.
- `standard` : défaut pour une feature ou un contrat maintenu.
- `full` : surface critique, sécurité, données, rollout, observabilité, API stable ou impact multi-scope.

## Scope Routing

Ne charge `.ai/rules/<scope>.md` que si le scope est clair et utile à l'édition.
Si le scope est incertain, utiliser cette table puis charger **un seul** fichier de scope.

| Scope | Quand charger |
|---|---|
| `core` | Règles propres au scope `core` |
| `quality` | Règles qualité spécifiques au projet, près de la fin d'une modification ou d'une livraison |
| `workflow` | Routage ou procédure si le flux est ambigu |
| `product` | Initiative, roadmap, décision produit, traceability |

## Project Overlay

Si `.ai/project/index.md` existe, le lire maintenant. Ne pas précharger le reste de `.ai/project/**` : ce fichier projet décide seul quelles règles locales charger. Si ce fichier route un path vers `.ai/project/<scope>/index.md`, charger cet index de scope sur match de path — descente d'un niveau, par pointeur explicite, jamais de récursion aveugle.

## Capacités techniques

Avant toute création ou extension d'utilitaire (même fonction locale), lire
`.ai/rules/utility-reuse.md` : rechercher dans le Feature Mesh et le code,
justifier réutiliser/étendre/créer et respecter la racine canonique du projet.
Le périmètre d'édition ne limite pas la recherche de réutilisation.

## On Demand

- Feature docs : charger seulement si l'intent ou les paths matchent une feature. Deux points d'entrée, jamais de listing de dossiers ni de `rg` à l'aveugle sur les fiches :
  - par intention, quand le sujet est formulé en mots et qu'aucun chemin n'est connu : `bash .ai/scripts/features-search.sh -- <mots>` ;
  - par chemin, dès qu'un fichier est identifié : `bash .ai/scripts/features-for-path.sh <path> --with-docs`.
- Avant d'investiguer un sujet susceptible d'être déjà documenté (diagnostic, cadrage, revue, question métier), lancer la recherche Feature Mesh par intention : les fiches `done` portent la connaissance capitalisée et sont masquées de l'inventaire pre-turn. Un JSON vide valide signifie « aucun candidat par métadonnées » ; une erreur technique de recherche ne prouve rien sur la documentation disponible.
- Si les candidats sont absents ou ne suffisent pas, chercher les termes précis dans le corps des fiches avec `bash .ai/scripts/docs-search.sh --json --stage features --term <terme>`, puis seulement dans le reste des racines documentaires configurées avec `--stage other-docs`. Le script parcourt explicitement les dossiers cachés configurés ; ne pas remplacer ce repli par un `rg` non borné depuis la racine.
- Lire d'abord les extraits retournés, puis uniquement les documents nécessaires. Qualifier la preuve : **documentation suffisante** si elle répond et reste applicable ; **notes partielles** si elle laisse un manque, une contradiction ou un doute de fraîcheur ; **rien trouvé dans le périmètre recherché** seulement si les deux étages ont terminé sans erreur ni troncature. Les états `partial` et `error` décrivent une recherche incomplète, jamais une absence de documentation.
- Réutiliser une documentation suffisante. Consulter le code seulement pour combler un manque, résoudre une contradiction ou vérifier la fraîcheur nécessaire. Avant de proposer une nouvelle fiche, effectuer ces recherches pour identifier une fiche existante à compléter.
- Fiche rédigée, sujet destiné à être redemandé en vocabulaire métier : renseigner `keywords:` dans le frontmatter. Le titre et l'id ne suffisent pas quand la fiche est nommée d'après le code.
- `depends_on` : suivre seulement les dépendances nécessaires à la décision ou à l'édition.
- Quality gate : charger `.ai/quality/QUALITY_GATE.md` ou `.ai/workflows/quality-gate.md` près de la fin d'une modification ou d'une livraison, ou tôt pour tâches risquées (contrat, doc canonique, sécurité, DB).
- Agent guidance : `.ai/agent/*` est optionnel, jamais Pack A.
- Guardrails projet : charger `.ai/guardrails.md` seulement pour cadrage produit, non-goals ou glossaire métier.
- Knowledge hub : utiliser `bash .ai/scripts/aic.sh knowledge <publish|search|link|import|freshness>` seulement si l'intent porte sur publication, recherche, lien ou import de connaissance durable ; `knowledge copies` et `check-links --copies` retrouvent les copies d'une règle (`.ai/workflows/business-knowledge.md`). Une fiche qui applique ou veut changer une règle métier suit `.ai/workflows/business-knowledge.md`.
- Legacy/local rules : charger seulement le pointeur ou fichier local qui matche les paths touchés.
- Catalogues, références, worklogs, changelogs, skills, indexes générés, caches et diffs complets : recherche ciblée uniquement.

## Exclusions

Pour la récupération de contexte Codex, ne pas dupliquer la liste ici : appliquer `.ai/context-ignore.md`.
