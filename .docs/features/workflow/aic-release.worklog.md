# Worklog — workflow/aic-release

## 2026-07-24 10:00 — spec / cadrage initial
- Fiche créée depuis le pilotage `workflow/aic-pilot` (item P9b, dépendance P9a levée).
- Cadrage : deux livrables — `aic-release.sh` (checklist RELEASE.md automatisée) et une entrée `_migrations` native dans `copier.yml` câblée sur v0.14.0.
- next : lire RELEASE.md en entier, vérifier `_migrations` (schéma Copier réel via lecture du code source installé, pas mémoire), implémenter, tester empiriquement chaque hypothèse à risque.

## 2026-07-24 10:45 — implement / migration native
- Lu le code source Copier installé (`_template.py`/`_main.py`) pour le schéma `_migrations` réel (format moderne dict `version`/`command`/`when`, extra_vars préfixées `_`).
- Découverte critique via repro empirique : le scénario `v0.11.0 → HEAD` (celui du smoke `[28c/28]`) produit de vrais fichiers `.rej` (7 fichiers) ; `aic migrate plan` sort alors en erreur (exit 1). Sans garde-fou, la migration native aurait fait échouer `copier update` lui-même.
- Décision : commande `bash .ai/scripts/aic.sh migrate plan || true` — lecture seule (respecte l'invariant `core/migration-orchestrator`) et non bloquante.
- `copier.yml` : entrée `_migrations` ajoutée avec commentaire explicite (why : stage after obligatoire, read-only, non-bloquant).

## 2026-07-24 11:15 — implement / aic-release.sh puis correction du faux pas
- `aic-release.sh` écrit, câblé dans `aic.sh` (route `release`), templaté vers `template/.ai/scripts/aic-release.sh.jinja`.
- Bug détecté en testant RELEASE.md §2 empiriquement : `--data agents=codex` (scalaire) rejeté par Copier 9.14.3 (`ValueError: Not a YAML list`). Corrigé dans RELEASE.md et dans le script (`agents=[codex]`).
- `bash .ai/scripts/aic-release.sh` (run complet) a détecté une vraie régression : `test-dogfood-drift-extra.sh` FAIL. Root cause : `aic-release.sh` n'était pas encore mirroré → `check-dogfood-drift.sh` le signalait comme extra-runtime.
- En creusant la remédiation, réalisation d'un problème plus profond : `RELEASE.md` et `check-release-coherence.sh` (dont `aic-release.sh` dépend directement) sont TOUS DEUX source-only, jamais rendus aux consommateurs. Câbler `aic-release.sh` dans `aic.sh` + le templater aurait livré à chaque consommateur une commande qui plante (`check-release-coherence.sh` introuvable chez eux).
- Corrigé : `aic-release.sh` rendu source-only (retiré de `template/`, retiré du dispatch `aic.sh` source ET template, ajouté à l'ignore-list `dogfood-runtime-lib.sh`). Assertion smoke-test correspondante retirée (testait le mauvais artefact au mauvais endroit).
- Smoke-test complet PASS après correction ; assertion `[28c/28]` étendue pour prouver que la migration native est bien jouée (« migrations post-Copier » présent dans le log `copier update`, capturé avant sa suppression).
- next : gates finaux + commit.

## 2026-07-24 — couverture incidente (v1.0, retrait gemini)
- `copier.yml` : choix `gemini` retiré + commentaire de décision. Aucun changement de `aic-release.sh` ni de l'entrée `_migrations`.

## 2026-07-24 — couverture incidente (v1.0, gemini déprécié + TFVC)
- `copier.yml` : `gemini` remis dans `choices` mais déprécié (help explicite) ; help de `vcs_provider` requalifié (couvert e2e, renvoi vers la procédure d'update workspace TFVC). Aucun changement de `aic-release.sh` ni de l'entrée `_migrations`.

## 2026-07-24 — sync avec RELEASE.md §2 (profil tfvc)
- Écart détecté en lançant `aic-release.sh` en fin de chantier : RELEASE.md §2 listait 8 profils depuis l'ajout du profil `tfvc` (B4), mais le script n'en rendait que 7 — le commentaire prétendait pourtant être un « miroir exact ». Le check `check-release-coherence` ne couvre pas ce type de drift (il compare CHANGELOG↔PROJECT_STATE et copier.yml↔variables.md).
- Corrigé : `render_profile "tfvc" "vcs_provider=tfvc"` ajouté, commentaire reformulé en rappel de synchronisation explicite. Vérifié : les 8 profils rendent.

## 2026-08-07 — remédiation quality gate documentaire
- Intent : supprimer le faux placeholder détecté par `check-feature-docs --strict` dans une fiche `done`.
- Correction : l'exemple inline `copier update <chemin>` est remis sur une seule ligne ; le check retire désormais correctement le code entre backticks avant de chercher les placeholders.
- Validation : `check-feature-docs.sh --strict workflow/aic-release` PASS ; aucun changement runtime.

## 2026-10-04 — couverture incidente (workflow/aic-dev-skill)

`copier.yml` : le message de fin liste le onzième skill `aic-dev`. Le processus de release, `aic-release.sh` et `RELEASE.md` ne changent pas ; les lignes CHANGELOG et MIGRATION de `aic-dev` sont proposées dans le worklog de `workflow/aic-dev-skill` pour la release v1.8.0.

## 2026-10-05 — couverture incidente (`quality/gate-rapide`)

`aic-release.sh` §1 : la suite unitaire complète (`tests/run-unit-tests.sh`) tourne avant le smoke, qui ne la rejoue plus ; en échec, journal conservé et lignes `FAIL` affichées, la checklist échoue. `--skip-smoke` ne saute que le smoke.

## 2026-10-18 — Réouverture
- Raison : proposition 2 de l'essai 1 du moteur auto-évolutif (dossier hors Git `docs/benchmarks/runs/2026-10-18-essai-evolution/`), acceptée par le mainteneur : rendre visible le retard de version d'AI Context dans ses projets (branches principales en v1.13.0, v1.13.0, v1.11.0, v1.7.0 pour v1.14.0 publiée). Toutes les mises à jour sont faites par le mainteneur : la vue lui est destinée, d'où une commande source-only appelée en fin d'`aic-release.sh`, générique (dossier en paramètre, aucun chemin personnel), non distribuée dans un premier temps.
- Revue Codex 1 (blocked) : trace de réutilisation absente (consignée en Décisions), sous-dossier d'un dépôt parent pris pour un projet, commandes d'aide non échappées, documents temporaires shell malgré le contrat de lecture seule. Trois corrections de code déléguées à Sonnet avec tests de non-régression (vérifiés en session : test vert, aucune occurrence de `<<`, exécution avec `TMPDIR` inexistant rc=0).
- Revue Codex 2 (go avec réserves) : commande proposée sur une branche autre que celle analysée, échec de `git status` lu comme « propre », troisième livrable absent du résumé et du périmètre. Corrigés (code délégué à Sonnet, fiche en session) ; sur le parc réel, quatre projets sur sept, placés sur une branche de travail, ne reçoivent plus de commande mais une ligne d'information.
- Revue Codex 3 (go avec réserves) : commande proposée sur une branche suivie mais en avance, en retard ou divergente ; §8 non annoncé dans la fiche. Corrigés : commande seulement si HEAD égale la référence lue, sinon ligne demandant de synchroniser. Parc réel après correction : aucun des sept projets n'est directement à jour-able (trois à synchroniser, quatre sur une branche de travail).
- Revue Codex 4 (go avec réserves) : motif `--match` vide accepté (corrigé, code 2, test), mots-clés de recherche ajoutés ; fiche de capacité pour deux fonctions privées non créée, écart arbitré et consigné en Décisions.
- Revue Codex 5 (go avec réserves, 2026-10-18-b9e6426b.md) : boucle arrêtée, le seul constat majeur répète l'écart arbitré (fiche de capacité). Réserves mineures connues, non traitées dans ce lot : `AIC_FLEET_ROOT` découpé avec expansion des motifs (un dossier contenant `*`, `?` ou `[` peut être élargi ; `--root` n'est pas concerné) ; section Déploiement / rollback à compléter (retrait atomique : appel §8, script, trois déclarations source-only).

## 2026-10-18 — DONE

### Evidence
- Tests : `bash tests/unit/test-aic-fleet-status.sh` ✅ ; suite complète `check-baseline-regression.sh` → `BASELINE: ok reason=suite-verte`
- Revue du delta : `.docs/features/workflow/aic-release/review/2026-10-18-b9e6426b.md` (codex, go avec réserves)
- Non-régression : ok
- Lecture seule prouvée sur le parc réel (commit, état et date d'index identiques avant et après).

## 2026-10-18 — Réouverture
- Raison : la mise à jour du parc en v1.15.0 a montré que `ticketing.apps` intègre sur `source` (l'état du parc lisait `master`, d'où une mise à jour partie de la mauvaise branche et 8 conflits) et que l'état du parc avant le tag compare à la version précédente. Autopilote confié par le mainteneur (point 3).
- Revue Codex 1 (blocked) : contrat de la fiche encore décrit comme une exécution automatique (corrigé), version visée pouvant être un tag déjà publié (corrigé : CHANGELOG retenu seulement si son tag n'existe pas, sinon marqueur ; test `test-aic-release-fleet-cmd.sh`), branche passée telle quelle à Git (corrigé : `git check-ref-format --branch`). Suite complète : un premier passage a refusé de démarrer (`--jobs` reçu à 0, cause non établie), le second est vert (95 sur 95).
- Revue Codex 2 (blocked) : recherche de réutilisation consignée (`split_list` créée et justifiée, `shell_quote` supprimée au profit de `printf '%q'`) ; `--print-fleet-cmd` ajouté à l'aide, au contrat et testé.
- Revue Codex 3 (go avec réserves, `2026-10-18-c5e5a5b6`) : boucle arrêtée. Réserves connues : `--print-fleet-cmd` sans racine affiche une commande sans `AIC_FLEET_ROOT` (marqueur à ajouter) ; `split_list` reste une fonction locale sans fiche de capacité (même arbitrage que pour `yaml_field` et `read_branch`, à trancher par le mainteneur) ; `--print-fleet-cmd` agit au moment de sa lecture dans la boucle d'arguments ; la fiche est restée `done` pendant la correction, réouverture et clôture tracées ici.

## 2026-10-18 — DONE

### Evidence
- Tests : `test-aic-fleet-status.sh` et `test-aic-release-fleet-cmd.sh` ✅ ; suite complète `check-baseline-regression.sh` → `BASELINE: ok reason=suite-verte` (95 sur 95, second passage ; le premier a refusé de démarrer, `--jobs` reçu à 0, cause non établie)
- Revue du delta : `.docs/features/workflow/aic-release/review/2026-10-18-c5e5a5b6.md` (codex, go avec réserves)

## 2026-10-28 — garde-fou du modèle des sous-agents (surface traversée)

- `copier.yml` : seul le texte du message de fin d'installation change ; préparation de la release v1.16.0 (CHANGELOG, MIGRATION, PROJECT_STATE) selon `RELEASE.md`. Référence : [workflow/agent-model-guard](../workflow/agent-model-guard.md) ; cette fiche n'évolue pas.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `.ai/scripts/aic-fleet-status.sh`, `tests/unit/test-aic-fleet-status.sh`, `tests/unit/test-aic-release-fleet-cmd.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-18 — aic-fleet-status sans here-string (core/tubes-lecteur-sortie-precoce)

- Les cinq lecteurs qui sortaient tôt de `aic-fleet-status.sh` lisent désormais toute leur entrée, sans `<<<` : le script reste utilisable sans dossier temporaire (`test-aic-fleet-status`, ligne 441). Aucun changement de comportement.

## 2026-12-27 — contrôles GitHub allégés

- (porteur `quality/gate-rapide`, § Lot 4) § 6 : le tag se pose après `controles-github.sh`. `aic-release.sh` joue toujours la suite sur le poste quand on le lance.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- `aic-fleet-status.sh` empêche la réécriture de `révision:chemin`.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- `test-aic-fleet-status.sh` : le cas du dossier nommé avec `*` ne tourne pas sous Windows, qui interdit ce nom.
