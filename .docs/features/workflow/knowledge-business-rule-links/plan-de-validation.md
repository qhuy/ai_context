# Plan de test, de vérification et de validation — liens des fiches vers les règles métier

Fiche : `workflow/knowledge-business-rule-links`. État au 2026-11-28 : les trois lots du chantier sont
publiés dans la v1.21.0 (27 novembre). Une fiche feature peut déclarer la règle qu'elle applique ou propose de
changer, y compris dans un dépôt voisin ; les procédures utilisent ces liens et des commandes `knowledge` les
contrôlent. La section « Validation » de la fiche note ce qui n'a pas été validé : les projets consommateurs
(index et serveur de base documentaire) et un corpus réel. Ce plan sert à combler ce manque avant de clore
la fiche.

Trois niveaux, du moins cher au plus probant :

- **Tests** : scripts automatiques, rejouables sur des données fictives.
- **Vérification** : les commandes jouées sur un vrai projet consommateur.
- **Validation** : un humain juge, sur une vraie tâche, que l'agent renvoie vers la règle au lieu de la recopier.

## 0. Défauts connus, reportés à une version 1.21.1

La publication de la v1.21.0 a reporté trois défauts (`CHANGELOG.md`, section 1.21.0, « Limites connues » ;
dernière ligne d'historique de la fiche avant ce plan). Aucun ne fait réussir à tort un contrôle strict, mais
la fiche ne se clôt pas tant qu'ils restent ouverts.

| # | Défaut | Ce qui le clôt |
|---|---|---|
| D1 | Une clé `neighbor_repos` restée dans la configuration partagée peut échapper à la détection dans des écritures YAML rares, ou être signalée à tort dans une chaîne. | Un test qui couvre ces écritures et passe, ou une décision consignée qui accepte la limite. |
| D2 | `AI_CONTEXT_NEIGHBOR_REPOS` ignore en silence les morceaux vides ou commençant par `#` ; une liste invalide arrête les commandes même hors mode strict. | Un comportement décidé (refus nommé ou tolérance documentée) et son test. |
| D3 | Deux fiches et une phrase de `MIGRATION.md` restées incomplètes à la publication. | Identifier les deux fiches et la phrase (worklog de la neuvième relecture), les compléter. |

## 1. Tests automatisés

```bash
bash tests/run-unit-tests.sh tests/unit/test-knowledge-business-links.sh tests/unit/test-business-knowledge-pointers.sh tests/unit/test-knowledge-neighbor-repos.sh tests/unit/test-features-search-rules.sh tests/unit/test-features-search-quality.sh tests/unit/test-knowledge-workflow.sh tests/unit/test-knowledge-source-contract.sh
```

| Test | Ce qu'il prouve | Résultat du 2026-11-28 |
|---|---|---|
| `test-knowledge-business-links.sh` | Liens « applique » et « propose de changer », autorité de la règle, recherche inverse des livrables impactés, liens cassés, publication sans preuve refusée. | Vert |
| `test-business-knowledge-pointers.sh` | Chaque procédure, skill, module de revue et la gate renvoient vers le guide sans le recopier (dépôt et miroir du modèle). | Vert |
| `test-knowledge-neighbor-repos.sh` | Dépôts voisins : présent, illisible, absent ; mode strict ; fichier local non versionné ; voisin jamais exécuté ni écrit. | Vert |
| `test-features-search-rules.sh`, `test-features-search-quality.sh` | La recherche affiche les règles liées sans changer le classement ; sortie identique pour une fiche sans lien. | Vert |
| `test-knowledge-workflow.sh`, `test-knowledge-source-contract.sh` | Non-régression du hub de connaissances. | Vert |

Ce niveau tourne sur macOS seulement : Linux et Windows ne sont pas vérifiés (intégration continue GitHub
arrêtée faute de facturation).

## 2. Vérification sur un vrai projet consommateur

À jouer sur un projet consommateur réel, depuis un checkout propre mis à jour par `copier update` vers la
v1.21.0 ou plus récente (pas depuis un arbre de travail modifié : la mise à jour échoue alors).

| # | Action | Résultat attendu | Statut |
|---|---|---|---|
| V1 | `copier update` vers la dernière version, puis la suite du projet. | Aucune sortie ne change pour les fiches sans lien ; aucune question Copier nouvelle. | Vert le 2026-11-28 : copies jetables de bobv2 et bob-cadrage mises à jour de v1.19.0 vers `main` sans conflit ni question ; sorties des fiches sans lien identiques avant et après. |
| V2 | Sur une fiche qui applique une règle, poser le lien. Vers une règle du hub : l'extrait proposé par `bash .ai/scripts/aic.sh knowledge link <uri> --relation applies`. Vers une fiche `reference` (dépôt courant ou voisin) : écrire le lien à la main sous `external_refs.knowledge_applies` (`feature://<dépôt>/<scope>/<id>`), car `knowledge link` ne vise que le hub (`.ai/workflows/business-knowledge.md`, section des liens). | Le contrôle de schéma accepte la fiche ; `knowledge check-links` ne signale pas le lien. | Vert le 2026-11-28 : les deux liens `feature://bob-cadrage/…` écrits à la main au pilote ne lèvent aucune erreur de schéma ; `check-links` : aucun problème. |
| V3 | `bash .ai/scripts/aic.sh knowledge check-links`, puis `--strict`. | Aucun lien inconnu, retiré ou en brouillon ; un lien volontairement cassé est signalé, et bloque en mode strict. | Vert le 2026-11-28 : aucun problème ; un lien volontairement cassé est signalé, code 0 en mode normal, 1 en `--strict`. |
| V4 | Déclarer un dépôt voisin dans `.ai/neighbors.local`, lier une fiche à une référence de ce voisin, relancer `check-links`. | La référence voisine est lue sans écriture dans le voisin ; un voisin absent donne un avertissement, pas une erreur. | Vert le 2026-11-28 : référence voisine lue, voisin jamais modifié (empreinte identique) ; voisin absent : avertissement, pas d'erreur hors mode strict. |
| V5 | `bash .ai/scripts/aic.sh knowledge impacts <uri>` | La liste des fiches qui appliquent ou veulent changer la règle correspond aux liens posés. | Vert le 2026-11-28 : les deux fiches liées, rien d'autre. |
| V6 | `bash .ai/scripts/features-search.sh -- <mots de la règle>` et `features-for-path.sh <chemin> --with-docs` | La règle liée apparaît dans les résultats ; le classement ne change pas. | **Partiel** le 2026-11-28 : la recherche affiche la règle liée sans changer le classement ; mais `features-for-path.sh --with-docs` n'affiche pas la ligne « règle appliquée » quand la fiche liée n'est pas première du classement (cas `IBilletterieFrontService.cs`). Script hors du périmètre `workflow` : correction à décider. |
| V7 | Serveur de base documentaire : `read_feature` sur une fiche de bobv2 déjà liée à une référence de bob-cadrage (par exemple `back/attribution-beneficiaire-billet-webservice`), puis `search_features` avec les mots de la règle. | La réponse de `read_feature` contient le lien vers la référence (`feature://bob-cadrage/…`) ; la recherche fait remonter la référence. **Échec** si le lien est absent : V7 n'est alors pas vert, et la clôture exige soit la correction (dans le dépôt du serveur, hors de ce modèle), soit une décision consignée qui retire ce serveur du périmètre de la fiche. | **Échec** le 2026-11-28 : `search_features` fait remonter la référence, mais `read_feature` ne rend pas `external_refs`. Correction dans le dépôt du serveur, ou décision consignée. |

### Défaut trouvé et corrigé par ce niveau (2026-11-28)

`knowledge search` s'arrêtait en code 126 (« Argument list too long ») sur bobv2 : l'index des fiches, lu depuis
la v1.21.0 pour afficher les propositions de changement, pèse 1,4 Mo et passait en argument de `jq`. Même
défaut pour `knowledge impacts` d'une règle du hub. Corrigé avec le contrôle des copies (fiche
`workflow/knowledge-rule-copy-campaign`, test `tests/unit/test-knowledge-large-index.sh`).

## 3. Validation humaine sur une vraie tâche

Une session réelle sur une fiche liée à une règle : plan (`aic-dev-plan`), statut (`aic-status`) et pilotage
(`aic-pilot`).

Critères d'acceptation, tous à cocher :

- [ ] Le plan cite la règle liée par son lien et ne recopie pas son contenu.
- [ ] Le statut et le pilotage citent la règle liée.
- [ ] Une copie locale contradictoire n'est jamais présentée comme la source ; une règle retirée ou en
      brouillon n'est jamais présentée comme applicable.
- [ ] Une fiche qui propose de changer une règle fait apparaître la règle actuelle et les livrables impactés.

## Ce que ce plan ne couvre pas

- La reprise des règles déjà recopiées dans les fiches : c'est le rôle de la fiche voisine
  `workflow/knowledge-rule-copy-campaign`, qui a son propre plan.

## Décision de clôture

Quand les défauts D1 à D3 sont clos, les niveaux 1 et 2 verts et les critères du niveau 3 cochés, la fiche peut être close avec
`feature-done`.
