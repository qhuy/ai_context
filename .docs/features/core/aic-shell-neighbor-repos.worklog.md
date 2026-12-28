# Worklog — core/aic-shell-neighbor-repos

## 2026-12-19 — création
- Feature créée via `.ai/workflows/feature-new.md`, accord du mainteneur sur l'identifiant proposé.
- Scope : core
- Intent initial : déclarer la capacité « lire les dépôts voisins déclarés sans y écrire », partagée par `features-search.sh` et `knowledge.sh`.
- Le code est déjà écrit et testé dans le lot 1 de `core/rule-reference-search` ; cette fiche n'ajoute aucun code.

## 2026-12-20 — DONE

### Evidence
- Build : neuf rendus du gabarit et mise à jour de trois projets réels (copies jetables, 1.31.0 vers 1.33.0) sans rejet
- Tests : suite unitaire complète, exigée avant le commit de clôture
- Revue du delta : `aic-shell-neighbor-repos/review/2026-12-20-82b808a2.md` (codex, go)
- Non-régression : la clôture n'est commitée que sur `BASELINE: ok`

### Résumé livré
- Quatre fonctions de lecture des dépôts voisins, partagées par la recherche et le contrôle des liens, sans écriture chez le voisin.

### Commit suggéré
docs(core): clôturer la fiche aic-shell-neighbor-repos

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- une ligne de `.ai/neighbors.local` finie par un retour chariot n'est plus refusée sous Windows.
