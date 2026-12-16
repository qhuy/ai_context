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
