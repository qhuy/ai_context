# Ownership AI Context

Ce repo sépare les fichiers gérés par le template `ai_context` des fichiers propres au projet.

## Upstream-managed

Ces fichiers viennent du template et peuvent évoluer lors de `copier update` :

- `.ai/index.md`
- `.ai/rules/**`
- `.ai/workflows/**`
- `.ai/scripts/**`
- `.ai/templates/**`
- `.ai/agent/**`
- `.ai/quality/**`
- `.ai/schema/**`
- `.ai/config.yml`
- `.ai/context-ignore.md`
- `.ai/modules.tsv` : liste des modules, installés ou non, et de leurs fichiers. Pour changer de modules, changer la réponse `modules` par `copier update --conflict=rej`, jamais ce fichier.
- `.ai/reminder.md`
- Shims générés : `AGENTS.md`, `CLAUDE.md`, `.github/copilot-instructions.md`, `.cursor/rules/**`
- Runtime généré : `.githooks/**`, `.github/workflows/**`, `.claude/**`, `.agents/**`

## Project-owned

Ces fichiers appartiennent au repo consommateur :

- `.ai/project/**`
- `.ai/project/config.yml` si présent : override project-owned lu par les checks pour `coverage.roots`, `coverage.extensions`, `coverage.exclude_dirs` et autres paramètres locaux. Inclut `features.vcs_tracked` (défaut `true`) : à `false`, les gates de fraîcheur lisent les fiches sur disque et non dans le delta VCS (mode « fiches hors VCS »). Pour `context.retrieval.additional_roots`, une clé projet présente remplace entièrement la liste générique ; `[]` désactive les racines complémentaires.
- `AGENTS.md` si le projet choisit volontairement de diverger du shim généré
- Documentation métier du repo : specs, ADR, docs produit, docs architecture et guides internes hors runtime template
- Fiches feature et worklogs sous `.docs/features/**`

## Comportement attendu avec Copier

`copier update` met à jour les fichiers upstream-managed et laisse `.ai/project/**` au projet. Le template configure `.ai/project/**` en `skip_if_exists` et ne scaffold pas ce dossier par défaut.

Si une règle locale a été écrite dans un ancien fichier template comme `.ai/rules/<scope>.md` ou un fichier legacy de type `.ai/workflow/L1_*`, migrer le contenu spécifique au projet vers `.ai/project/**`, puis garder dans le fichier géré seulement une règle générique ou un pointeur court.

Entrée recommandée :

```text
.ai/project/index.md
```

Les agents lisent `.ai/project/index.md` seulement s'il existe. Ils ne chargent pas récursivement `.ai/project/**` ; l'index projet liste les fichiers locaux utiles selon la tâche.

Les scripts ne chargent pas tout l'overlay, mais certains lisent explicitement `.ai/project/config.yml` quand il existe. Cette configuration projet prime sur `.ai/config.yml` pour les paramètres locaux de coverage. `docs-search.sh` applique cette précédence à la seule clé `context.retrieval.additional_roots`, sans fusion implicite entre listes projet et générique.

## Registre de scopes

`.ai/project/<scope>/` est le pendant project-owned de `.ai/rules/<scope>.md` (upstream-managed, intouchable sans drift). Chaque scope du projet (app, couche, préoccupation) peut posséder son propre dossier avec un `index.md` privé jouant le rôle de routeur + manifeste : paths du scope, conventions durables, pointeurs vers éléments volatils. Voir `.ai/templates/project-overlay/README.md` pour le contrat de forme complet.
