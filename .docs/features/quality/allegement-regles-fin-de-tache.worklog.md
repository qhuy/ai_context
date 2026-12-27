# Worklog — quality/allegement-regles-fin-de-tache

## 2026-11-23 — création (cadrage seul)

- Intent : cadrer l'allègement des règles de fin de tâche après la campagne de diagnostic du 2026-11-23 (`docs/benchmarks/reports/2026-11-23-retrait-mesh-rules.md`). Aucun fichier de règle, de script ni de gabarit modifié.
- Vérifié avant écriture : aucune fiche existante (`features-search.sh -- allègement règles gate chargement` : aucun résultat) ; propriétaires de chaque surface via `features-for-path.sh`, d'où `touches_shared` seul.
- Recomptage local des journaux du bundle privé (ignoré par git) : médianes 5,5 contre 5 commandes avant la première modification ; 18 contre 2 après, dans `ai_context` ; `BASELINE: inconclusive reason=base-non-creee` dans 10 essais `ai_context` sur 12 en condition `with` ; `dev.md` lue dans 4 essais `with` sur 24. Heuristique, non versionnée.
- Écarts avec le brief : `.ai/reminder.md` porte les états à la ligne 6 (pas 7) ; ils figurent aussi dans `QUALITY_GATE.md:5`, `evidence-discipline.md:37` et la copie Copilot, et le test en exige treize fichiers ; les médianes recomptées diffèrent légèrement des chiffres du brief (6 contre 5, 12 à 17 contre 2 à 3).
- Arbitrage ouvert : accord de Huy sur le lot 4.

## 2026-11-23 — relecture Codex, passe 1 (go avec réserves)

- Constat endossé : la fiche traduisait `base-non-creee` par « base introuvable ». Le script distingue `skipped reason=base-introuvable` (aucune base) de `inconclusive reason=base-non-creee` (échec de `git worktree add`). Fiche corrigée : cause Git laissée en hypothèse, scénarios de test existants cités.

## 2026-11-23 — relecture Codex, passe 2 (go avec réserves, mineure)

- Réserve endossée : le critère du lot 4 ne disait pas à quel état la régression doit être refusée. Précisé : protections documentaires dès « Modification vérifiée », suite complète au plus tard à « Prêt à livrer ».

## 2026-11-23 — relecture Codex, passe 3 : verdict go

- Preuve déposée sous `allegement-regles-fin-de-tache/review/2026-11-23-7cb5b416.md` (chemins personnels retirés). Les passes 1 et 2 (go avec réserves) sont traitées plus haut.
- Les index de fiches ont été régénérés par `aic.sh migrate okf-indexes --apply` ; cela corrige aussi des écarts préexistants (statuts, deux fiches absentes) dans les index core, product et workflow.

## 2026-11-23 — validation complète

- Gate : `check-baseline-regression.sh --base=origin/main` rend `preexisting` (rouge identique sur la base et la branche : `test-compiled-feature-matchers` et `test-bench-evidence`, sans lien avec cette fiche). `check-dogfood-drift.sh`, `check-shims.sh`, `check-feature-freshness.sh --staged --strict`, `check-feature-docs.sh --strict`, `check-text-hygiene.sh` et `check-review-evidence.sh --staged --require-delta` : verts.

## 2026-11-23 — lot 1 implémenté

- Accord de Huy : « Oui, lancer le lot 1 ». Point « À vérifier » tranché : aucun fichier ignoré sous `.docs/features` (`git ls-files -o -i --exclude-standard -- .docs/features` vide, `git check-ignore --no-index` rend 1), donc `--reuse` sert dans `ai_context`.
- Preuve d'usage, copie propre détachée sur `88d7b53` : `check-baseline-regression.sh` rend `preexisting` en 294 s ; `--reuse` rend la même ligne avec `reused=` en 0,32 s. Une première tentative lancée dans le worktree de travail a été arrêtée : les éditions en cours auraient changé l'empreinte entre les deux appels.
- Consignes modifiées (surfaces et gabarits) : gate, `QUALITY_GATE.md`, `feature-done.md`, `dev.md` étape 4.2, `aic-ship` étape 5 (deux copies). Test : `tests/unit/test-task-completion-states.sh`, vu rouge avant les consignes, vert après. Entrée CHANGELOG sous [Unreleased].
- Fait appris : `base-non-creee` n'arrive que si la branche est rouge (le script ne crée la base qu'à ce moment) ; la consigne demande donc de lire `branch_log=` une fois.
- Relecture Codex (`gpt-6-astra`, croisée, niveau `risky`) : **go** sans constat, passe unique. Preuve : `allegement-regles-fin-de-tache/review/2026-11-23-94a93a7a.md` (chemins personnels retirés).
- Validation : `tests/run-unit-tests.sh` 103/104 (seul échec `test-compiled-feature-matchers`, rouge connu sur la base ; `test-bench-evidence`, annoncé rouge, passe ici), `tests/smoke-test.sh` PASS, `check-dogfood-drift.sh`, `check-skills-parity.sh`, `check-shims.sh`, `check-feature-docs.sh --strict`, `check-text-hygiene.sh`, `check-feature-freshness.sh --staged --strict` verts. Ligne de worklog ajoutée à `quality/gate-strict-perimeter` à la demande du contrôle de fraîcheur.

## 2026-11-23 — lot 2 implémenté

- Demande de Huy : « lance le lot 2 ». Définition complète des trois états réunie en tête de `.ai/workflows/quality-gate.md` (nuances des autres copies ajoutées d'abord : docs impactées, seul état, accord humain, sans allègement) ; `index.md`, `QUALITY_GATE.md`, `evidence-discipline.md` et leurs gabarits réduits à un résumé et un renvoi. `AGENTS.md`, Copilot et le rappel de tour inchangés (précédent de mai).
- Octets : −196 (`index.md`), −146 (`QUALITY_GATE.md`), −213 (`evidence-discipline.md`), +173 (gate) ; gain de taille quasi nul pour une tâche qui lit l'index et la gate. Une première version de la gate ajoutait +374 : resserrée.
- Test `test-task-completion-states.sh` : vu rouge avant les réécritures, vert après.
- Questionnaire de comportement avant/après (approximation) : Codex 2/2 juste des deux côtés, Claude 1/1 des deux côtés. Sondes « avant » sur une copie détachée de `71560ac`, supprimée ensuite ; sondes « après » dans le worktree, sans édition pendant leur exécution.
- Relecture Codex (`gpt-6-astra`, croisée, niveau `risky`) : **go** sans constat, passe unique ; réserve notée par Codex et déjà écrite dans la fiche : le questionnaire n'est pas une tâche réelle. Preuve : `allegement-regles-fin-de-tache/review/2026-11-23-03a52606.md` (chemins personnels retirés).
- Validation : `tests/run-unit-tests.sh` 102/104 (échecs `test-compiled-feature-matchers`, rouge connu, et `test-bench-evidence`, rouge connu sur la base, qui attend un fichier 2 s sous charge, ligne 454) ; `tests/smoke-test.sh` PASS ; dérive, parité, shims, `check-feature-docs --strict`, hygiène du texte, fraîcheur stagée stricte verts.

## 2026-11-23 — lot 3 implémenté

- HANDOFF vers `workflow/agent-behavior` accepté par Huy : « Lancer le lot 3 ». Le détail (déclencheur, table des sections, mesure avant/après) est dans la décision du 2026-11-23 et le worklog de `workflow/agent-behavior`.
- Cette fiche : `progress` (lots 1 à 3 faits, lot 4 en attente de l'accord de Huy), phrase de résumé, ligne d'Historique qui renvoie à `agent-behavior`. Entrée CHANGELOG sous [Unreleased] > « Changé ».
- Relecture Codex (`gpt-6-astra`, croisée, niveau `risky`) : **go** sans constat, passe unique. Limite notée par Codex : il n'a pas pu exécuter le test shell (fichiers temporaires interdits) ni reproduire les mesures de comportement. Preuve : `allegement-regles-fin-de-tache/review/2026-11-23-19735783.md` (chemins personnels retirés).
- Validation : `tests/smoke-test.sh` PASS ; `tests/run-unit-tests.sh` 100/105 sous la charge de la relecture. Seul rouge persistant : `test-compiled-feature-matchers` (rouge connu sur la base). Quatre échecs de délai (`test-bench-evidence`, `test-feature-index-freshness`, `test-features-for-path-session-dedup`, `test-hook-index-bounded-refresh`) passent relancés seuls. `check-feature-freshness --staged --strict` vert.

## 2026-11-23 — lot 4 implémenté (expérience)

- Accord explicite de Huy : « lance le lot 4 après la fusion ». Remplace la décision du 2026-10-17 (`quality/review-evidence-gate`), marquée « remplacée », non effacée.
- `quality-gate.md` (source des états) : « Modification vérifiée » sans suite complète, « Prêt à livrer » suite complète comprise ; paragraphe « Gate proportionnée » avec les cinq protections et leurs contrôles ; Phase 1 lance `check-dogfood-drift.sh` et `check-text-hygiene.sh` quand ils existent (dépôt source), car ils ne tournaient sinon qu'en CI. `QUALITY_GATE.md`, `evidence-discipline.md`, `index.md`, `AGENTS.md`, Copilot, rappel de tour (français et anglais) alignés, gabarits compris.
- Non modifiés : `feature-done`, `aic-ship`, `aic-dev` (livraison), consigne des workers de `subagent-contract.md`, sections historiques de `MIGRATION.md` et `docs/upgrading.md`. Aucun script.
- Test `test-task-completion-states.sh` étendu ; vu rouge sur l'ancienne ligne d'`AGENTS.md` et sur une protection retirée. Cas d'échec injectés (relecture périmée, gabarit dérivé, fiche invalide) refusés sans suite complète.
- Retour en arrière et protocole de campagne (non lancé, `ai_context` seul, bases `<fusion>^1` et `<fusion>`, 24 essais par bras) écrits dans la fiche.
- Relecture Codex (`gpt-5.6-sol`, réflexion `high`, croisée, niveau `risky`, `adverse-review.sh`) : six passes. Passes 1 à 5 « go avec réserves », tous constats corrigés : garde `if [ -f … ]; then …; fi` (la forme `[ -f ] &&` rendait 1 sans le script, sondé 0/0/1 après), retour en arrière restreint aux fichiers documentaires du lot sur copie propre, métadonnées de reprise des deux fiches (phase `review`, « livré » réservé à la fusion), condition de phase B et section Validation de `review-evidence-gate` marquées remplacées, « Comportement attendu » complété, ligne « Gate à rejouer selon l'état » renommée. Passe 6 : **go** sans constat. Preuve : `allegement-regles-fin-de-tache/review/2026-11-23-6d8c1b75.md` (chemins personnels retirés).
- Validation : `tests/run-unit-tests.sh` 105/105 (les deux rouges connus de la base, `test-compiled-feature-matchers` et `test-bench-evidence`, passent ici) ; `tests/smoke-test.sh` PASS ; dérive, shims, hygiène, `check-feature-docs --strict` des deux fiches et fraîcheur stagée stricte verts.

## 2026-11-24 — mesure du lot 4 sur le banc d'essai

- Protocole suivi tel qu'écrit (section « Protocole de la campagne du lot 4 » ; la variante « copie de la base créée », citée dans les réserves générales de Mesure de contrôle, n'en fait pas partie et n'a pas été mesurée : le rapport le dit et ne présente pas la campagne comme suffisante pour décider) : fusion `9d3c31c`, A = `e3587a6`, B = `9d3c31c` ; `git diff --stat` limité aux 30 fichiers du lot, harnais identique (`git diff --quiet A B -- tests/bench` = 0), `22aa948` ancêtre de B. Copies détachées `aic-avant-lot4` et `aic-apres-lot4`, harnais lancé depuis un troisième worktree détaché à B, un seul lancement, `BENCH_N=6` (accepté par le mode reproductible), graine 42, 300 s, lanceur et configuration du 23/11 (empreintes inchangées).
- Avant le lancement : sonde réelle du modèle (`gpt-5.6-sol`, medium, réponse « OK »), sonde par le lanceur (modèle listé, connexion ChatGPT), `--self-check` (96 essais annoncés), répétition sans agent (16 essais, aucune erreur de préparation, pas de `.git` dans les copies, `VERIFY OK`).
- Campagne : 21 h 40 → 0 h 23, 96 essais, sortie 0, superviseur jamais déclenché ; 1 dépassement sur le bras A (seuil de relance : plus de 3), 2 sur `with` B, aucun ailleurs. `--verify-evidence` : `VERIFY OK` (704 fichiers) avant et après déplacement dans le dossier privé.
- Analyse par le script versionné `tests/bench/cost_analysis.py` (rééchantillonnage stratifié par exercice, 10 000 tirages, graine 42 ; décision d'emplacement dans la fiche `product/agent-efficacy-benchmark`). Défauts trouvés et corrigés avant publication : une commande écrite sur plusieurs lignes n'était pas comptée (après correction, le compte égale les marqueurs `exec` dans les 96 essais) ; la relecture Codex a montré que la reconnaissance des lancements par expression régulière comptait des lectures (remplacée par un découpage façon shell), puis qu'un appel repéré n'est pas une exécution (ajout des exécutions observées, lues dans les lignes que les scripts impriment, et du compte des appels conditionnels).
- Résultat : surcoût net du lot 4 sur le banc (+30 s, +8,7 commandes, +9 262 jetons par essai, intervalles hors de zéro, témoin centré sur zéro) ; règle suivie (non-régression exécutée : 0 essai dans B, 10 dans A) ; plus de contrôles exécutés dans B, mais tous finissent sur une erreur d'environnement du bac à sable (`REVIEW_EVIDENCE: error reason=empreinte-indisponible`, `❌ copier introuvable`, `Abort trap: 6`), dans A comme dans B : le banc mesure leur coût, pas leur efficacité. Seuil de rentabilité estimé (hypothèse) : une non-régression à plus d'environ 72 s. Détail et limites : rapport `docs/benchmarks/reports/2026-11-24-mesure-lot4-gate-proportionnee.md`.
- Décision de Huy reçue avant la fusion (transmise par la session de pilotage) : « go, on garde et on réduit la liste ». Inscrite dans la conclusion du rapport, l'Historique et les métadonnées de reprise de la fiche. Règles non modifiées ici ; la réduction de la liste est confiée à une session séparée.

## 2026-11-24 — lot 4b implémenté (liste réduite)

- Décision de Huy : « go, on garde et on réduit la liste », après la mesure du lot 4 (+30 s, +8,7 commandes, +9 262 jetons par essai avec la couche ; l'agent déroulait la liste des cinq protections).
- Garants lus pour chaque protection (table de la section Lot 4b) : fraîcheur par les hooks de fin de tour (Claude, Codex quand ses hooks sont actifs) et `commit-msg` → `check-commit-features.sh:224` ; preuve de relecture, contrats de fiche, gabarits et dérive par « Prêt à livrer » (gate, `feature-done`, `aic-ship`, suite complète qui lance `check-dogfood-drift.sh` sur une copie du dépôt). Le hook `commit-msg` ne fait qu'avertir sur la preuve de relecture ; la CI tourne après le push : ni l'un ni l'autre ne compte. Le banc lance Codex avec `--disable hooks` (aucun hook n'y tourne ; les traces de `stop-doc-gate` dans les journaux sont des lectures de fichiers).
- Gardés dans la liste de l'agent : tests du périmètre touché, décision d'impact doc.
- `quality-gate.md`, `QUALITY_GATE.md`, `evidence-discipline.md`, `index.md`, `AGENTS.md`, Copilot, rappel de tour (français et anglais) et gabarits ; `test-task-completion-states.sh` adapté, quatre contrôles négatifs rouges ; `check-dogfood-drift.sh` vert.
- Protocole de remesure écrit avant le lancement : A = `F^1` (et non `9d3c31c`, car `main` a reçu d'autres fusions depuis), B = `F`.
- Relecture Codex 1 (`gpt-5.6-sol` high, croisée, `risky`, empreinte `2762a176`) : **blocked**, quatre constats. (1) « Comportement attendu » et « Validation » de la fiche disaient encore le lot 4 : réécrits. (2) La dérive n'était pas garantie sur la voie `aic-ship` (`test-project-overlay.sh` s'ignore sans Copier) : `aic-ship` lance maintenant `check-dogfood-drift.sh` et `check-text-hygiene.sh` (dépôt source, échec ⇒ NO-GO), et l'hygiène du texte sort donc aussi de la liste de l'agent. (3) Rapport du lot 4 absent du dépôt : il est fusionné par la session de mesure (branche `docs/mesure-lot4`) ; ce lot ne fusionne qu'après lui. (4) « (gate proportionnée) » accolé aux contrôles réservés : devient « (hors gate proportionnée) ». Test étendu en conséquence, contrôles négatifs rouges.
- Relecture Codex 2 (empreinte `ebdc84d5`) : **blocked** ; P2 et P4 levés. Corrigés : résumé de la fiche mis à jour (mesure du lot 4 faite, lot 4b) ; `aic-ship` lance aussi `check-skills-parity.sh`, `check-agent-config.sh` et `check-feature-docs.sh --strict <scope/id>` (nouveau bloquant révélé : ces protections n'étaient pas garanties sur sa voie) ; « trois actions » → « deux » dans un worklog ; espaces finaux des en-têtes de preuve retirés. P3 (rapport du lot 4) : en attente de la fusion de la session de mesure.
- Injections du 2026-11-24 (restaurées ensuite) : parité des compétences rompue → `check-skills-parity.sh` rc=1 ; `.codex/hooks.json` invalide → `check-agent-config.sh` rc=1 ; titre « Comportement attendu » renommé → `check-feature-docs.sh --strict` rc=1. Les trois contrôles ajoutés à `aic-ship` refusent donc chaque cas.
- Relecture Codex 3 (branche entière contre `origin/main` après intégration du rapport, empreinte `297779fa`) : **blocked** ; P1 à P4, P6 et P7 levés. P5 (même famille) : `aic-ship` n'appliquait qu'une partie de la validation complète. Correction de fond : l'étape 2 applique les Phases 1 à 3 de la gate, comme `feature-done` ; la liste partielle ajoutée aux passes 1 et 2 est retirée.
- Relecture Codex 4 (empreinte `a823d620`) : **go**, tous constats levés. Preuves des quatre passes sous `allegement-regles-fin-de-tache/review/2026-11-24-*.md` (chemins personnels retirés).

## 2026-11-24 — remesure du lot 4b sur le banc d'essai

- Campagne lancée et analysée dans une session séparée, selon le protocole de la section Lot 4b (A = `27c7970`, parent 1 de la fusion du lot 4b ; B = `9e18e59`). 96 essais, `gpt-5.6-sol` medium, 300 s, graine 42 ; un dépassement de délai dans A (0007), pas de relance à 600 s. Preuves : `VERIFY OK` sur 707 fichiers, aucune erreur d'infrastructure.
- Résultat : le surcoût du lot 4 disparaît. `with` B − `with` A = −78,5 s (162,4 s → 83,9 s), −10,75 commandes, −13 968 jetons par essai, intervalles hors de zéro ; témoin `without` centré sur zéro (−4,5 s). Réussite 23 sur 24 (A) contre 24 sur 24 (B). B n'appelle plus aucun script `check-*` (A : 6,3 par essai) et lit encore la gate dans 16 essais sur 24 (A : 24).
- Limites écrites dans le rapport : le banc désactive les hooks et n'atteint jamais « Prêt à livrer » (garanties non exercées) ; les exercices n'ont pas de suite de tests (action « tests du périmètre » non observée) ; les valeurs de A diffèrent de celles du lot 4 (base `27c7970` au lieu de `9d3c31c`, autres fusions entre-temps, identiques dans A et B).
- Rapport et preuves publiés sous `docs/benchmarks/reports/2026-11-24-mesure-lot4b-protections-reduites*` (rapport, résultats bruts, analyse JSON, copie du manifeste). Fiche mise à jour : Historique, section Lot 4b (résultat), métadonnées de reprise.
- Relecture Codex du rapport de remesure (`gpt-5.6-sol`, réflexion `high`, croisée, niveau `risky`, trois passes) : passe 1 `go avec réserves` (empreinte `9d8711b7`, deux constats : une ligne de worklog annonçait des relectures sans preuve, formulation trop forte sur le témoin de bruit), passe 2 `go avec réserves` (empreinte `d706f716`, métadonnées de reprise de `product/agent-efficacy-benchmark` à jour), passe 3 **go** (empreinte `23d77750`), tous constats levés. Preuves sous `allegement-regles-fin-de-tache/review/2026-11-24-{9d8711b7,d706f716,23d77750}.md` (chemins personnels retirés). Limite notée par Codex : les comptes tirés des journaux privés ne se recalculent qu'avec le paquet local.

## 2026-12-20 — contrôles structurels lancés par une seule commande

- Reçu de `core/aic-surface-canonical` (HANDOFF du 2026-12-20, lot à deux domaines validé par le mainteneur). La Phase 1 de `quality-gate.md` et son miroir demandent une commande, `aic.sh ship`, au lieu de douze ; les lignes correspondantes du tableau de la Phase 4 sont reprises de sa sortie. Aucun contrôle retiré, natures inchangées.
- Taille de la procédure (caractères) : 12 112 → 10 797 dans le dépôt, 12 848 → 10 938 dans le gabarit.
- Les assertions qui lisaient la liste dans la procédure lisent désormais la commande : `test-quality-gate-adoption-mode.sh`, `test-task-completion-states.sh`, `test-business-knowledge-pointers.sh`.
- Gates proportionnée et « Prêt à livrer » inchangées : `aic.sh ship` n'est demandé que pour « Prêt à livrer ».

## 2026-12-20 — `aic.sh ship` bloque par son code de retour

- Reçu de `core/aic-surface-canonical` (HANDOFF du 2026-12-20) : la Phase 1 ne demande plus de lire le tableau pour décider ; un code non nul vaut NO-GO. Les avertissements restent affichés et à citer.

## 2026-12-27 — essai réel signalé en fin de tour

- Plan 3.1, étape 3 : essai réel, texte dans l'index et le contrôle qualité, signalement en fin de tour. Détail dans `workflow/stop-turn-doc-gate`.
