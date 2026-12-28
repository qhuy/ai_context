# Règles métier : règle nouvelle, que personne n'a encore codée

> Annexe de `.ai/workflows/business-knowledge.md`, à ouvrir pour nommer une
> référence, proposer une règle posée par l'intention elle-même et la faire
> valider avant son code. Une section citée « … » et absente d'ici est dans le
> tableau « Où lire la suite » de ce guide.

### Rédiger une règle nouvelle

Pour une règle que l'intention pose elle-même, qu'aucun code n'applique et
qu'aucune référence ne porte encore (« Agents et routines automatiques »,
étape 4), la référence précède le livrable. Son cycle, de la validation à la
vérification contre le code, est celui de « Règle nouvelle, validée avant son
code » ; cette section fixe
seulement sa création et l'ordre des tâches :

1. **Proposer au cadrage** : l'agent présente l'id de la référence
   (« Nommage et rangement »), la règle en une phrase et le dépôt qui la
   codera, puis attend la confirmation humaine explicite. Sans elle, il ne
   crée rien. La référence est créée dans ce dépôt (décision du 2026-12-01),
   même si le cadrage se fait ailleurs : elle y reste quand le code arrive.
   Exception du dépôt de cadrage : la fiche d'un ticket peut précéder la
   référence ; elle porte alors `knowledge_proposes` vers
   `feature://<dépôt>/reference/<id>` (dépôt déclaré par
   `knowledge.reference_repos`) et la référence est créée dans ce dépôt avant le
   développement (« Déclarer les règles d'une fiche »).
   Tant que ce dépôt n'est pas décidé, le cadrage s'arrête là ; il ne range
   pas la référence par défaut dans le dépôt courant. Si le projet déclare
   quelle application vit dans quel dépôt (`bash .ai/scripts/aic.sh
   knowledge repos`, « Dépôt de cadrage : application, dépôt et dossier »),
   l'agent propose le dépôt et le dossier de l'application qui codera la
   règle : la confirmation porte sur cette proposition, et le cadrage ne
   s'arrête plus sur la question du dépôt. Une application non déclarée
   revient au cas sans déclaration. Règle appliquée par plusieurs applications : une référence par
   part distincte, chacune dans le dépôt qui la code (« Créer la référence
   d'un projet »).
2. **Créer la référence d'abord**, dans une tâche à part du scope
   `reference` : `.ai/workflows/feature-new.md` avec `scope: reference` ;
   dans le frontmatter copié du gabarit, remplacer `type: feature` par
   `type: reference` ; `status: draft`, `accuracy: to_validate`,
   `doc.level: brief`.
3. **Rédiger le contenu initial** : les sections attendues par
   `check-feature-docs` et celles de « Contenu minimal d'une règle ».
   `source_refs` cite la décision qui pose la règle (demande, compte rendu,
   décision écrite), jamais un code qui n'existe pas encore ;
   `freshness.status` reste `unknown`. La section `## Règle` écrit
   qu'aucun code ne l'applique encore.
4. **Faire valider la règle** par son propriétaire, selon l'étape 2 de
   « Règle nouvelle, validée avant son code » (fichier de validation et
   ligne d'historique) : la référence passe `planned`. L'agent ne valide
   jamais seul.
5. **Passer le relais** : la tâche de la référence se termine par un bloc
   HANDOFF vers le scope du livrable (`.ai/workflows/dev-plan.md`,
   « Cross-scope ») ; l'agent attend sa confirmation avant d'écrire dans ce
   scope.
6. **Créer ensuite la fiche du livrable**, dans son propre scope, qui vise
   la référence par `knowledge_proposes` ; la suite (passage en
   `knowledge_applies` au développement, vérification contre le code,
   clôture) suit « Règle nouvelle, validée avant son code ».

### Nommage et rangement

- Un seul dossier : `.docs/features/reference/<id>.md`, avec
  `scope: reference` et `type: reference`. Lien :
  `feature://reference/<id>` (ou `feature://<dépôt>/reference/<id>`).
- `<id>` = `<domaine>-<objet>-<aspect>`, en vocabulaire métier :
  `billet-beneficiaire-modifiable`, `commande-annulation-delai`. Les domaines
  forment une liste courte et fermée, déclarée une fois dans le glossaire du
  projet ; ne pas en créer un synonyme (`billet` et `ticket`).
- Jamais un identifiant du code dans l'id : il va dans `copy_terms`. Les
  formulations métier vont dans `keywords`.
- Règle qui concerne plusieurs domaines (protection des données, par
  exemple) : une seule référence, rangée sous le domaine de l'équipe qui
  décide la règle (`conformite-donnees-client-effacement`) ; les fiches des
  autres domaines s'y relient par `knowledge_applies`. Une exception propre à
  un domaine fait l'objet d'une petite référence qui ne décrit que l'écart et
  porte la règle générale en `depends_on`. Jamais une référence fourre-tout
  par thème.

### Règle nouvelle, validée avant son code

1. **Cadrage** : la référence est rédigée en `draft`, `accuracy:
   to_validate` ; le livrable la vise par `knowledge_proposes`.
2. **Validation** du texte par le propriétaire : un fichier
   `<id>/review/<date>-validation.md` (en-tête `kind: validation`,
   `validator:`, `decision:`, `reference_sha256:` donné par
   `aic.sh knowledge fingerprint <fiche>`) et une ligne d'historique :

   ```markdown
   - 2026-11-30 : règle validée, à implémenter, par metier-crm — `<id>/review/2026-11-30-validation.md`.
   ```

   La référence passe `planned`, `accuracy: to_propagate`. Un validateur
   désigné par un nom de modèle est refusé : l'agent ne valide jamais seul.
3. **Développement** : le livrable passe de `knowledge_proposes` à
   `knowledge_applies`, accepté vers une règle `planned`.
4. **Vérification contre le code**, après l'implémentation : étapes 4 et 5
   d'« Extraire une règle du code », par l'un des deux parcours, **signée**
   (relecture signée du propriétaire qui cite le rapport de vérification)
   ou **non relue** (relecture croisée valide, bandeau, section des
   incohérences, `accuracy: to_validate`). La référence passe `active`. La
   validation du texte ne remplace pas cette relecture.
5. **Clôture** : le livrable passe `done` ; le propriétaire décide
   `aligned` quand les livrables et les copies suivent la règle.
