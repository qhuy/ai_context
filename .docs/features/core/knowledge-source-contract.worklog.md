# Worklog — core/knowledge-source-contract

## 2026-07-03 — création

- Feature créée via `.ai/workflows/document-feature.md`
- Scope : core
- Intent initial : livrer le contrat executable du hub knowledge Git/Markdown.
- Source produit : HANDOFF `product/knowledge-federation` -> `core`.
- Décision : demarrer par schema + validation + index derive, sans workflow publish/search ni backend central.
- Validation prevue : test unitaire cible, check strict fiche, dogfood drift, gate repo.

## 2026-07-03 — livraison

- Intent : livrer le contrat core minimal pour une knowledge source Git/Markdown.
- Fichiers/surfaces : `.ai/schema/knowledge.schema.json`, `.ai/scripts/_knowledge.sh`, `.ai/scripts/check-knowledge.sh`, `.ai/scripts/build-knowledge-index.sh`, miroir `template/.ai/**`, test `tests/unit/test-knowledge-source-contract.sh`.
- Décision : hub root contenant `knowledge/<source_project>/<id>.md`, `index.json` derive a la racine en mode `--write`, absence de `knowledge/` acceptee comme hub vide.
- Validation : `bash -n` scripts + test ; `jq` schemas ; `bash tests/unit/test-knowledge-source-contract.sh` PASS ; `bash .ai/scripts/check-knowledge.sh` PASS ; `bash .ai/scripts/build-knowledge-index.sh | jq ...` PASS ; `bash tests/unit/test-template-jinja-raw-braces.sh` PASS ; `bash .ai/scripts/check-feature-docs.sh --strict core/knowledge-source-contract` PASS ; `bash .ai/scripts/check-feature-freshness.sh --worktree --strict` PASS ; `bash .ai/scripts/check-dogfood-drift.sh` PASS.
- Next : reprendre le HANDOFF workflow via `workflow/knowledge-publish-search-link` pour exposer `publish`, `search`, `link`, `import` au-dessus de ce contrat.

## 2026-08-21 — helper mtime du contrat rendu portable

- Audit pré-release des variantes de `stat` après deux échecs Ubuntu : le test knowledge essayait encore la syntaxe BSD avant GNU. GNU `stat -f %m` peut réussir avec un rapport multi-ligne, ce que la simple comparaison d'égalité ne révélait pas.
- Correction : priorité à `stat -c %Y`, fallback BSD/macOS `stat -f %m`, avec assertion explicite que les deux timestamps sont numériques.
- Aucun changement du builder knowledge ni de son index ; test ciblé et suite CI portent la validation.

## 2026-11-26 — Réouverture : champs optionnels dans l'index et recherche du hub accélérée

- Origine : HANDOFF workflow → core de `workflow/knowledge-business-rule-links` (commit 0a6a68e1), qui lisait `freshness.evidence` et `canonical_ref` dans le Markdown faute de les trouver dans `index.json`, et constatait une recherche du hub à 111 s sur 1 000 règles.
- Mesure de départ (`/usr/bin/time -p`, hub généré de 1 000 règles hors dépôt, statuts, preuves et copies variés) : `knowledge search` 94,2 s, dont 93 s pour `build-knowledge-index.sh` (environ cent processus par fiche) ; index des fiches 0,4 s ; yq 5 ms par appel.
- Décision : corriger la construction plutôt qu'ajouter un cache. L'index reste reconstruit et revalidé à chaque recherche, le Markdown reste la seule source ; pas d'invalidation de cache à garantir.
- Réalisé : `knowledge_collect_records` (un awk pour tout le hub, mêmes règles de lecture que les helpers historiques), validation par enregistrement aux messages identiques, contrôle YAML groupé avec repli fiche par fiche ; `build-knowledge-index.sh` et `check-knowledge.sh` passés dessus ; `freshness.evidence` et `canonical_ref` reportés dans l'index et décrits dans le schéma ; `knowledge.sh` simplifié.

## 2026-11-26 — Clôture

- Clôture : tests ciblés verts (test-knowledge-source-contract, test-knowledge-workflow, test-knowledge-business-links, tests build-feature-index) ; check-dogfood-drift, check-features, check-feature-docs --strict, check-feature-freshness --worktree --strict OK ; shellcheck sans avertissement nouveau. Suite complète (check-baseline-regression) : 110/111, seul échec test-check-text-hygiene, causé par les chemins personnels des deux comptes rendus de relecture ajoutés par 0a6a68e1, fichiers non modifiés ici. Aucun commit.
- Comparaison différentielle ancien/nouveau : 27 hubs piégés, avec et sans yq, 54 cas identiques ; bash 3.2 vérifié. Non vérifié localement : awk de la CI Linux (mawk/gawk absents de la machine).
- Suite relancée après intégration d'origin/main (eaaf069a, chemins personnels des comptes rendus corrigés par la feature workflow) : 111/111, `BASELINE: ok reason=suite-verte`.
- Relecture croisée Codex : passes 1 et 2 « blocked » (preuves `review/2026-11-26-7bfed60e.md`, `review/2026-11-26-fa8378e7.md`). Corrigés : doc de la fiche workflow ; capacité déclarée dans la fiche dédiée `core/aic-shell-knowledge-frontmatter-records` (dont ce contrat dépend). Non traité sur décision de l'utilisateur : troncature au « # » entre guillemets, préexistante, notée en suite séparée dans § Risques.
- Troncature au « # » entre guillemets corrigée à la demande de l'utilisateur (« Oui, corrige tout ») : `knowledge_strip_scalar` et la lecture en une passe partagent `KNOWLEDGE_STRIP_SCALAR_AWK` ; test « PR #12 » ; seul écart différentiel : `title: "'abc'"` lu `'abc'` comme yq. Tests du périmètre verts ; suite complète et relecture croisée à relancer.
- Relecture croisée finale Codex : « go avec réserves » (`review/2026-11-26-17b22d6e.md`). Réserve ouverte, suite séparée : apostrophes YAML doublées et guillemets échappés (`'L''audit #123'`, `"Revue \"PR\" #123"`) font encore prendre un guillemet interne pour le guillemet fermant ; à traiter avec des cas dédiés dans les deux lecteurs. Suite complète 111/111, smoke PASS.

## 2026-11-26 — Réouverture : échappements entre guillemets

- Réserve « go avec réserves » de `review/2026-11-26-17b22d6e.md` : `'L''audit #123'` était lu `L''audit` et `"preuve \"CRM\" #412"` perdait son identifiant, tout en comptant comme une preuve renseignée.
- Réalisé : `KNOWLEDGE_STRIP_SCALAR_AWK` parcourt la valeur caractère par caractère ; `''` entre apostrophes, `\"` et `\\` entre guillemets doubles sont décodés, puis seul le vrai guillemet fermant compte ; la coupe au « # » ne vaut plus que pour une valeur sans guillemets fermés. Autres échappements gardés tels quels (inchangé).
- Preuves : 15 valeurs comparées à `yq '.k'`, identiques ; test du contrat étendu (quatre fiches, preuve et titre, lecteurs historiques, lecture en une passe, index, et yq quand présent), qui échoue sur l'ancien lecteur ; `knowledge search` affiche `preuve : L'audit #123`.

## 2026-11-26 — Clôture (échappements)

- Tests verts avec et sans yq dans le PATH (yq retiré du PATH par un dossier de liens) : test-knowledge-source-contract, test-knowledge-workflow, test-knowledge-business-links, test-build-feature-index-fallback-frontmatter.
- Contrôles : check-dogfood-drift, check-features --no-write, check-feature-docs --strict (deux fiches core), check-feature-freshness --worktree --strict, Phase 1 de la gate (shims, skills, config agents, références, couverture, largeur des touches, hygiène du texte) : tous OK ; shellcheck : seul l'avertissement SC2034 préexistant.
- Validation de livraison : smoke-test PASS ; `check-baseline-regression.sh --reuse` : `BASELINE: ok reason=suite-verte`, 111/111.
- Relecture croisée Codex (gpt-5.6-sol, high, `--previous` sur 17b22d6e) : « go avec réserves », preuve `review/2026-11-26-14d99210.md` ; réserve P3 levée ; seul constat nouveau (mineur) : cette entrée renvoyait vers des résultats absents, corrigé ici. Non vérifié localement : awk de la CI Linux (mawk/gawk absents). Aucun commit.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-knowledge-source-contract.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-26 — surface traversée par `core/feature-mesh`

- `_knowledge.sh` traite un autre yq que la v4 comme absent : plus de fiche de connaissance « invalide » à tort. Détail et preuves : journal de `core/feature-mesh`, même date.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- `_knowledge.sh` touché pour la liste des dépôts voisins sous Windows ; contrat des règles inchangé.
