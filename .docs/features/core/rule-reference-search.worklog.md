# Worklog — core/rule-reference-search

## 2026-12-01 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : core (propriétaire de `.ai/scripts/features-search.sh` selon `features-for-path.sh`)
- Intent initial : Retrouver la référence en vigueur d'une règle métier
- Origine : constat N1 de la revue adverse 14 du lot 2 (`workflow/knowledge-business-rule-links`), vérifié dans le code avant cadrage.
- Cadrage validé par l'utilisateur : option A (lecture des sections Règle, Périmètre, Exceptions), forme `features-search.sh --rules`.

## 2026-12-01 — implémentation et revue 1
- Option `--rules` dans `.ai/scripts/features-search.sh` et son miroir ; test `tests/unit/test-features-search-rule-references.sh`.
- Revue adverse 1 (Codex, bloquée) : fermeture des blocs de code (même caractère, longueur au moins égale) et ligne de repli sans la requête. Corrigés ; le test des blocs échoue bien contre l'ancienne lecture (essai par remplacement temporaire, script rétabli à l'identique).

## 2026-12-01 — revue 2
- Revue adverse 2 (Codex, bloquée) : copie locale de la règle des blocs de code (bloquant selon `.ai/review/common.md`) et repli absent en JSON sans résultat.
- Règle extraite dans `KNOWLEDGE_MD_FENCE_AWK` / `md_fence_line` (`.ai/scripts/_knowledge-review.sh` et miroir), utilisée par le lecteur et par `--rules` ; repli écrit sur la sortie d'erreur en JSON ; échec explicite de `--rules` sans le lecteur.
- `test-knowledge-reference-review.sh` vert après extraction ; le test des blocs échoue toujours contre l'ancienne bascule (essai temporaire, script rétabli).

## 2026-12-01 — revue 3 et validation
- Revue adverse 3 (Codex) : go avec réserves ; quatre constats antérieurs levés, aucun nouveau. Réserve : tests non exécutables dans le bac à sable du relecteur ; exécutés en session (13 tests ciblés verts).

## 2026-12-15 — avancement remis à jour

- L'avancement disait encore « option --rules en cours » : le commit `149463b1` est sur `main` depuis la v1.27.0 (`git describe --contains 149463b1`). Phase passée à `review`, reste la clôture avec accord humain. Aucun code touché.

## 2026-12-16 10:45 — DONE

### Evidence
- Build : `bash tests/smoke-test.sh` ✅ (rendus du gabarit)
- Tests : `tests/unit/test-features-search-rule-references.sh`, rejoué par la suite complète exigée avant le commit de clôture
- Revue du delta : `rule-reference-search/review/2026-12-16-268e75af.md` (codex, go avec réserves ; les deux contrôles que son bac à sable n'a pas pu lancer sont verts hors bac à sable)
- Non-régression : la clôture n'est commitée que sur `BASELINE: ok`

### Résumé livré
- Option `--rules` de `features-search.sh` (publiée dans la v1.27.0).

### Commit suggéré
docs(core): clôturer la fiche rule-reference-search

## 2026-12-19 — Réouverture

- Raison : lot 1 du cadrage `.docs/frames/2026-12-19-recherche-references-depots-declares.md`, accordé par le mainteneur. La ligne hors périmètre « le comportement de `features-search.sh` sans l'option, inchangé » est levée.
- Livré : références et contrats des dépôts déclarés montrés par toute recherche ; fonctions de lecture des voisins déplacées de `knowledge.sh` vers `_knowledge.sh` ; index des voisins mémorisé ; repli sur la copie principale pour une copie de travail neuve.
- Corrigé en cours de route : résultats passés par l'entrée standard (un argument est limité à 128 Ko sous Linux) ; plus de `<<<` dans ce chemin, qui écrit un fichier temporaire sous Bash 3.2 et cassait la recherche en lecture seule, y compris pour l'état de relecture d'une référence locale.
- Preuves : sans dépôt déclaré, 32 recherches rejouées avant et après sur 464 fiches réelles, sorties identiques ; avec deux vrais voisins, aucun fichier modifié chez eux.
- Relecture croisée 1 (Codex, `rule-reference-search/review/2026-12-19-7a046248.md`, bloquée) : trois constats fondés. Corrigés avec test : « aucune fiche » annoncé alors qu'un voisin en avait une ; repli vers le hub qui n'était plus la dernière ligne de `--rules`. Fiche de capacité : `core/aic-shell-neighbor-repos`, créée ensuite avec l'accord du mainteneur.
- Relecture croisée 2 (Codex, `rule-reference-search/review/2026-12-19-d85490e4.md`, go avec réserves) : trois constats levés, une réserve. `--limit` borne chaque liste à part : choix gardé, documenté et figé par un test.
- Après correction : 88 tests dépendants verts, rendus du gabarit et copies compris.
- Suite : suite complète ; puis lot 2 (guide, scope `workflow`, par passage de relais) et lot 3 (`--rules`).
- HANDOFF → `workflow/knowledge-business-rule-links` : lot 2 (guide) accordé par le mainteneur et fait le 2026-12-19 ; aucun code touché ici.

## 2026-12-19 — Lot 3 : `--rules` accélérée et reclassée

- Cause prouvée, étape par étape, sur un dépôt réel (464 fiches, 112 références, 820 000 caractères de règles) : expressions régulières de `jq`. Phrase exacte environ 8,8 s, découpage en mots 4,1 s, accents 1 s, sur 15,4 s.
- Après : `--rules` 15,4 → 0,8 s ; recherche ordinaire 1,3 → 0,3 s ; avec deux voisins, à chaud, 0,9 → 0,3 s.
- Équivalence : aucune différence sur 67 800 caractères testés un par un. 21 recherches sur deux dépôts : mode ordinaire identique à l'octet (42 sur 42) ; `--rules` rend les mêmes fiches (42 sur 42), ordre des cinq premières changé pour deux recherches, au profit des brouillons au nom exact.
- Défaut semblable cherché : `knowledge.sh` (recherche du hub) a la même écriture, sur des titres et résumés courts seulement ; non modifié.
- Tests vus en échec : ancien ordre, puis ancien découpage avec le nouvel ordre.
- HANDOFF → `workflow/knowledge-business-rule-links` : le guide annonçait « applicables d'abord » ; deux mentions corrigées, aucune consigne ajoutée.
- Relecture croisée 1 du lot 3 (Codex, `rule-reference-search/review/2026-12-19-d8fd645f.md`, bloquée) : aucun défaut trouvé ; motif unique, son bac à sable interdit les fichiers temporaires, donc les trois tests ciblés n'ont pas pu y tourner. Joués hors bac à sable le 2026-12-20 sur le même code : `test-features-search.sh`, `test-features-search-rule-references.sh` et `test-business-knowledge-pointers.sh` sortent tous avec le code 0. Aucun code modifié depuis cette relecture.

## 2026-12-20 — DONE

### Evidence
- Build : neuf rendus du gabarit et mise à jour de trois projets réels (copies jetables, 1.31.0 vers 1.33.0) sans rejet
- Tests : suite unitaire complète, exigée avant le commit de clôture
- Revue du delta : `rule-reference-search/review/2026-12-20-82b808a2.md` (codex, go)
- Non-régression : la clôture n'est commitée que sur `BASELINE: ok`

### Résumé livré
- La recherche montre les références et contrats des dépôts déclarés (lot 1), le guide y renvoie (lot 2), `--rules` est accélérée et reclassée (lot 3).

### Commit suggéré
docs(core): clôturer la fiche rule-reference-search

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- `test-features-search-neighbors.sh` lit `jq` sans retour chariot ni chemin réécrit.
