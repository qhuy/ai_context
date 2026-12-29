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

## 2026-12-21 — Réouverture
- Raison : avec `.ai/project/config.yml` remplacé par un dossier et une fiche portant un lien vers une règle absente du hub, `knowledge.sh check-links --gate` rendait le code 0 avec `strict=0` et `copies_strict=0` : le lecteur commun signalait la lecture impossible par le code 2 (contrat du commit `5d8a38ff`), que le `case "$(project_config_scalar …)"` ignorait. `reviews_strict` restait à 1, sans message.
- Périmètre : `knowledge.sh` et son miroir, `tests/unit/test-knowledge-workflow.sh`. Le lecteur (`_lib.sh`) n'est pas modifié.

## 2026-12-21 — Clôture
- Correction : les trois lectures de la barrière (`links_strict`, `copies_strict`, `reviews_strict`) sont faites hors du `case` ; le code 2 sort par `gate_setting_unreadable`, sur le modèle d'`index_unavailable` : `knowledge: knowledge.<clé> non lu (configuration illisible, voir le message ci-dessus) : contrôle des liens arrêté`, code 1, et `{"error":"knowledge_setting_unreadable","setting":"knowledge.<clé>"}` sur la sortie d'erreur avec `--json`. La ligne « configuration illisible » du lecteur reste avant.
- Autre lecture du script par le lecteur commun : `declaration_mode` (`knowledge.rule_declaration`) traitait déjà le code (arrêt par `die`), inchangée. `refuse_versioned_neighbors` ne passe pas par le lecteur ; `knowledge.reference_repos` est lu dans `_knowledge.sh`, hors de ce lot.
- Appelant du mode barrière : `aic.sh ship` seul (`aic.sh knowledge check-links --gate --copies --reviews --changed`, nature « bloquant » : tout code non nul compte un ❌). Les hooks appellent `check-links --declaration`, qui sort avant la lecture de ces réglages.
- Tests : `test-knowledge-workflow.sh` gagne les cas lisible strict, lisible non strict, clé absente, fichier absent et configuration illisible (un cas par réglage, les précédents fixés par variable d'environnement). Sur l'ancien `knowledge.sh`, chacun des trois cas illisibles échoue ; sur le nouveau, test vert (mesuré le 2026-12-21 vers 10 h UTC).
- Relecture croisée du 2026-12-21 (`review/2026-12-21-reglages-barriere.md`, verdict « blocked ») : contrat des trois réglages absent des sections Contrats et Validation ; tests limités à un code non nul. Suite : contrat ajouté à la fiche (« Réglages de `check-links --gate` ») et aligné d'une phrase dans `workflow/knowledge-business-rule-links` et `workflow/knowledge-rule-copy-campaign` ; le test exige le code 1 exact. Mesuré le 2026-12-21 à 10:37 UTC sous Bash 3.2 : test vert ; codes constatés, configuration illisible : 1 pour `links_strict`, 1 pour `copies_strict`, 1 pour `reviews_strict`, chacun nommé dans le message.
- Seconde relecture (`review/2026-12-21-40d2d830.md`, « blocked ») : phrase périmée de `workflow/knowledge-business-rule-links` sur la configuration partagée et aide de `check-links` muette sur le cas illisible. Famille traitée en une passe : recherche de `links_strict`, `copies_strict` et `reviews_strict` dans tout le dépôt le 2026-12-21 à 10:50 UTC (`git grep`, hors journaux, preuves, tests et entrées d'historique datées des fiches). Les miroirs `template/` suivent la ligne de leur source.

| Page | Ligne | État |
|---|---|---|
| `.ai/scripts/knowledge.sh` (aide générale) | 38-39 | alignée |
| `.ai/scripts/knowledge.sh` (aide de `check-links`) | 1390-1392 | alignée (une phrase pour les trois réglages) ; 1395 et 1402 justes pour une configuration lisible |
| `.ai/workflows/business-knowledge.md` | 877-879, 431, 767, 1184 | juste |
| `.ai/workflows/business-knowledge.md` | 889-892 | alignée |
| `workflow/knowledge-business-rule-links` | 356-362, 376-379, Validation | alignée |
| `workflow/knowledge-business-rule-links` | 142 | juste |
| `workflow/knowledge-publish-search-link` | Contrats et Validation | alignée |
| `workflow/knowledge-rule-copy-campaign` | 298-302 | alignée |
| `workflow/knowledge-reference-extraction` | 227, 313, 394 | juste |
| `workflow/knowledge-rule-planned-then-verified` | 123, 173, 223 | juste |
| `workflow/rangement-regles-metier-et-decisions` | 163 (`--declaration`) | juste |
| `.docs/frames/2026-11-29-regle-validee-a-implementer.md` | 244-245, 386 | juste (cadrage daté) |
| `.ai/workflows/quality-gate.md` | 33 | autre périmètre, juste pour une configuration lisible |
| `.ai/quality/QUALITY_GATE.md` | 24 | autre périmètre, juste pour une configuration lisible |
| `.ai/config.yml` (commentaires) | 97-115 | autre périmètre, juste pour une configuration lisible |
| `MIGRATION.md` | 286, 313, 365 | autre périmètre, juste pour une configuration lisible |
| `CHANGELOG.md` | 542, 574, 660 | autre périmètre, entrées de versions publiées |
- Troisième relecture (`review/2026-12-21-901aaeb9.md`, « blocked ») : la règle ne disait pas qu'une variable d'environnement définie remplace la lecture du fichier. Méthode de la quatrième ronde, décidée par le pilote : retirer du texte au lieu d'en ajouter ; l'arrêt est décrit comme le code le déclenche (« la lecture du réglage échoue ») ; la règle complète à un seul endroit (Contrats, « Réglages de `check-links --gate` »), ailleurs une seule phrase courte, mot pour mot ; n'écrire que des cas mesurés. Lot replacé sur `cd76ed93` (pointe de `claude/fiabilite-lots-reunis`) par commit de transport puis `cherry-pick -n`, mêmes fichiers indexés.
- Mesures du 2026-12-21 à 11:25 UTC, dossier à la place de `.ai/project/config.yml`, fiche avec un lien cassé : trois variables à `false`, code 0, aucun message « non lu », seul le lien cassé est signalé (avec et sans `--copies --reviews`) ; `LINKS_STRICT=true` et les deux autres à `false`, code 1 par le lien cassé ; une seule variable définie, arrêt code 1 sur le premier réglage sans variable (`copies_strict` si seule `LINKS_STRICT` est définie, `links_strict` sinon) ; une variable définie mais vide compte comme définie : le fichier n'est pas lu pour ce réglage (trois variables vides : code 0). Tests `test-knowledge-workflow.sh` et `test-business-knowledge-pointers.sh` verts à 11:26 UTC sous Bash 3.2.
- Phrase courte, identique aux sept endroits (vérifiée par recherche, accents graves ôtés dans l'aide) : « Si la lecture d'un de ces réglages échoue (fichier de configuration présent mais illisible, et variable d'environnement du réglage non définie), `--gate` s'arrête en erreur, code 1. »

| Page | Ligne | État (quatrième ronde) |
|---|---|---|
| `workflow/knowledge-publish-search-link`, Contrats | 192-219 | contrat complet, seul endroit |
| `workflow/knowledge-publish-search-link`, Validation | 237-243 | alignée |
| `.ai/scripts/knowledge.sh` et miroir, aide de `check-links` | 1390-1391 | phrase courte, réglages nommés |
| `.ai/scripts/knowledge.sh` et miroir, aide générale | 38 | ajout de la ronde 3 retiré |
| `.ai/workflows/business-knowledge.md` et miroir | 891-892 | phrase courte et renvoi |
| `workflow/knowledge-business-rule-links` | 356-361 | trois réglages et défauts gardés, phrase courte et renvoi |
| `workflow/knowledge-business-rule-links` | 376-377 | ajout des rondes 2 et 3 retiré |
| `workflow/knowledge-rule-copy-campaign` | 301-302 | phrase courte et renvoi |
| Autres pages du tableau précédent | — | inchangées, même état |

## 2026-12-21 — Réouverture (résumés de `--gate`)
- Raison : réserve majeure de la revue `review/2026-12-21-9a50a719.md` : l'aide générale (« --gate is strict only when knowledge.links_strict is true »), l'aide de `check-links` (« bloquant seulement si knowledge.links_strict vaut true … sinon informatif »), le guide `business-knowledge.md` et la fiche `workflow/knowledge-business-rule-links` résumaient `--gate` par le seul réglage des liens, alors que `run_check_links` bloque selon trois règles distinctes (liens si `strict`, copies si `copies_strict`, relectures si `reviews_strict`). Texte antérieur au premier lot.
- Périmètre : aide de `knowledge.sh` et miroir, guide et miroir, fiche `workflow/knowledge-business-rule-links`, tests `test-knowledge-workflow.sh` et `test-business-knowledge-pointers.sh`.

## 2026-12-21 — Clôture (résumés de `--gate`)
- Preuves des trois règles, par des tests existants rejoués verts le 2026-12-21 à 11:52 UTC sous Bash 3.2 : liens, `test-knowledge-neighbor-repos.sh` lignes 163-168 (informatif sans réglage, bloquant avec `links_strict: true`, informatif avec `false`) ; copies, `test-knowledge-copy-control.sh` lignes 102-107 (informatives par défaut, code 1 avec `copies_strict`) ; relectures, `test-knowledge-reference-review.sh` lignes 395-401 et `test-knowledge-rule-lifecycle.sh` lignes 225-232 (bloquant par défaut, informatif avec `reviews_strict: false`).
- Correction : l'aide générale nomme les trois réglages et renvoie à `knowledge check-links --help` ; la ligne `--gate` de cette aide parle des liens et renvoie à `--copies` et `--reviews` ; le guide et la fiche `knowledge-business-rule-links` portent la même phrase, mot pour mot : « Avec `--gate`, les liens ne bloquent que si `knowledge.links_strict` vaut vrai, les copies restantes (`--copies`) que si `knowledge.copies_strict` vaut vrai, et les règles non relues ou prévues (`--reviews`) bloquent sauf si `knowledge.reviews_strict` vaut faux. » La phrase livrée sur la lecture en échec est inchangée.
- Recherche des résumés (`git grep`, hors journaux, preuves, tests et `CHANGELOG.md`) : aucun autre endroit du périmètre ; `quality/gate-strict-perimeter.md:129` est une entrée datée d'un autre périmètre, non touchée.
- Tests : trois vérifications ajoutées (aide générale, ligne `--gate` de l'aide de `check-links`, phrase du guide et de son miroir) ; rouges sur l'ancien texte, vertes sur le nouveau (2026-12-21, 11:54 UTC).

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- `knowledge.sh` donne les index à `jq` par l'entrée standard, faute de pouvoir ouvrir `<(…)`.
- test adapté à Git Bash, mêmes vérifications ailleurs : `test-knowledge-workflow.sh`.

## 2026-12-29 — traversée par les contrôles de livraison découpés en parts

- `knowledge.sh check-links` : relectures, incohérences et copies par parts ; texte des fiches réuni une fois pour `--copies` ; relecture d'une règle faite une seule fois. `copies` lancé seul rend la même sortie. Contrat et codes inchangés. Preuves et mesures : `core/hooks-sans-sous-processus`, 2026-12-29.
