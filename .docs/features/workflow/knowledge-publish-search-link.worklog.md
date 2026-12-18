# Worklog — workflow/knowledge-publish-search-link

## 2026-07-03 — création

- Feature créée via `.ai/workflows/document-feature.md`
- Scope : workflow
- Intent initial : exposer publish/search/link/import au-dessus du contrat core knowledge.
- Source produit : HANDOFF `product/knowledge-federation` -> `workflow`.
- Dépendance : `core/knowledge-source-contract` livré.
- Décision : publication explicite via `publish --apply`; `link` et `import` non-mutants en MVP.
- Validation prevue : test unitaire cible, routage `aic.sh`, dogfood drift, gate repo.

## 2026-07-03 — implémentation initiale

- Fichiers/surfaces : `.ai/scripts/knowledge.sh`, `template/.ai/scripts/knowledge.sh.jinja`, `.ai/scripts/aic.sh`, `template/.ai/scripts/aic.sh.jinja`, `tests/unit/test-knowledge-workflow.sh`.
- Décision : `knowledge.sh` porte la logique workflow ; `aic.sh` route seulement `knowledge`.
- Comportement : `publish` dry-run par defaut, `publish --apply` ecrit la fiche et regenere l'index, `search`/`link`/`import`/`freshness` restent non-mutants.
- Validation partielle : `bash -n` scripts PASS ; `bash tests/unit/test-knowledge-workflow.sh` PASS ; `bash tests/unit/test-template-jinja-raw-braces.sh` PASS ; `bash .ai/scripts/check-dogfood-drift.sh` PASS.
- Gate : `check-feature-freshness --worktree --strict` signale le routage `aic.sh` comme impact core `aic-surface-canonical` et `vcs-provider-abstraction`; worklogs core a documenter dans le meme changement.

## HANDOFF — workflow -> core

- Feature source : `workflow/knowledge-publish-search-link`
- Status : routage `aic.sh knowledge` implemente et teste.
- Contexte : `aic.sh` est une surface core canonique et couverte aussi par `core/vcs-provider-abstraction`; le changement n'ajoute pas de comportement VCS, mais modifie la surface CLI publique.
- Fichiers touchés : `.ai/scripts/aic.sh`, `template/.ai/scripts/aic.sh.jinja`.
- Travail restant : documenter l'impact minimal dans les worklogs `core/aic-surface-canonical` et `core/vcs-provider-abstraction`.
- Contrats / décisions : dispatch vers `knowledge.sh`; aucune logique knowledge inlinée dans `aic.sh`.
- Risques : oublier de tracer la surface publique aic ou rouvrir inutilement le scope core.
- Validation attendue : freshness worktree/staged stricte verte après worklogs core.
- Resume hint : ne pas ajouter d'autre changement core ; seulement tracer le routage.

## 2026-07-03 — livraison

- Intent : clôturer le flux `aic knowledge` après validation du MVP CLI.
- Fichiers/surfaces : `.ai/scripts/knowledge.sh`, `template/.ai/scripts/knowledge.sh.jinja`, `.ai/scripts/aic.sh`, `template/.ai/scripts/aic.sh.jinja`, `tests/unit/test-knowledge-workflow.sh`, fiche/worklog workflow, worklogs core du routage.
- Décision : `publish --apply` reste la seule action mutante ; `link` et `import` restent non-mutants et affichent la provenance `knowledge://...`.
- Validation : `bash -n` scripts PASS ; `bash tests/unit/test-knowledge-workflow.sh` PASS ; `bash tests/unit/test-template-jinja-raw-braces.sh` PASS ; `bash .ai/scripts/check-dogfood-drift.sh` PASS ; `bash .ai/scripts/check-feature-docs.sh --strict workflow/knowledge-publish-search-link` PASS ; `bash .ai/scripts/check-feature-freshness.sh --worktree --strict` PASS.
- Cross-scope : impact `aic.sh` documenté dans `core/aic-surface-canonical.worklog.md` et `core/vcs-provider-abstraction.worklog.md`; aucun autre changement core.
- Next : garder `product/knowledge-federation` actif pour la preuve publish/search/link sur deux projets réels ; suite technique possible en `quality/knowledge-freshness-checks`.

## 2026-07-07 — couverture incidente audit
- `aic.sh` touché pour nettoyage de fichiers temporaires. Aucun changement du dispatch `knowledge`.
- Validation portée par `core/aic-surface-canonical`; test knowledge à relancer dans la suite si nécessaire.

## 2026-08-21 — nettoyage publish portable sous Bash 5

- Constat dans la suite Ubuntu de la PR : le premier `knowledge publish` dry-run échoue au retour avec `tmp_hub: unbound variable`, alors que Bash 3.2 local passe.
- Cause : `run_publish` pose un `trap RETURN` pour `candidate`, puis `validate_candidate_file` le remplace par un second `trap RETURN` capturant `tmp_hub`. Sous Bash 5, ce trap interne reste actif au retour suivant, hors de la portée de sa variable locale.
- Correction : les deux fonctions s'exécutent dans leur propre sous-shell et nettoient leur temporaire via `trap EXIT`. Le `mv` du mode `--apply` reste compatible : le cleanup final sur le path devenu absent est sans effet.
- Validation prévue : test workflow complet, syntaxe Bash 3.2, shellcheck, miroir Copier/dogfood, puis suite Ubuntu.

## 2026-12-02 — Script traversé par la campagne de reprise (valeurs-repères)
- `knowledge.sh` (et miroir), changé par `workflow/knowledge-rule-copy-campaign` : la suite en texte de `copies --check` pour un verdict divergent nomme l'issue « même sens que la référence, autre écriture : poser le lien sans retoucher le texte ». Verdicts, codes de sortie et champ `next` inchangés ; publication, recherche et liens de cette fiche non touchés.

- 2026-12-08 — surface traversée : `.ai/scripts/knowledge.sh` reçoit la commande `repos` et le motif `part` de `copies` (`workflow/knowledge-reference-repo-routing`) ; publish, search et link inchangés.

- 2026-12-09 — surface traversée : `.ai/scripts/knowledge.sh`, motif `part` de `copies` restreint aux références et contrats, liste vide `[]` acceptée par `repos` (`workflow/knowledge-reference-repo-routing`) ; publish, search et link inchangés.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/knowledge.sh`, `template/.ai/scripts/knowledge.sh.jinja`, `tests/unit/test-knowledge-workflow.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.
