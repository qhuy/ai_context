# Worklog — core/tubes-lecteur-sortie-precoce

> Journal append-only. Ne jamais réécrire l'historique ; ajouter en bas.

## 2026-12-18 — cause prouvée et correction

Contexte : la publication v1.32.0 était bloquée, `bash .ai/scripts/aic-release.sh`
ne donnant jamais une suite complète entièrement verte (rouges différents à
chaque passage, tous verts seuls).

Preuves :
- Les commandes internes `echo` et `printf` de bash 3.2 écrivent par morceaux
  dans un tube, même pour 125 octets : un lecteur déjà en attente reçoit une
  lecture partielle 10 fois sur 200 avec `echo`, 102 fois sur 200 avec `printf`,
  0 fois sur 200 avec `cat <<<"$x"`.
- Essai minimal sous `set -euo pipefail`, en-tête de 406 lignes, `grep` déjà en
  attente des données : `echo "$fm" | grep -qE "^type:"` annonce la clé absente
  198 fois sur 200 (`PIPESTATUS` = `141 0`), `grep -qE "^type:" <<<"$fm"` 0 fois
  sur 200.
- `check-features.sh` réel, fiche dont l'en-tête fait 300 Ko : id, scope, title,
  status, type, depends_on et touches annoncés manquants, 3 passages sur 3 ;
  après correction, PASS 3 sur 3 (0,85 s).
- Journal d'une suite rouge du jour : `dev-batch.sh: line 362: printf: write
  error: Broken pipe` (test-dev-batch). `test-surface-manifest` relève de la même
  famille dans le test lui-même (ligne 87, `printf '%s\n' "$help_out" | grep -qE`).
- Copie instrumentée de `test-reference-accuracy-migration`, 48 boucles en
  parallèle : 177 échecs sur 288, tous des clés annoncées manquantes par
  `check-features` (même famille). L'échec « conflict attendu, vu '' » ne s'est
  reproduit ni en 128 passes (16 boucles) ni en 288 passes (48 boucles).

Correction (lignes modifiées, une ligne par endroit) :
- Modèle `template/.ai/scripts/*.jinja` : 89 lignes dans 26 fichiers
  (37 réécrites en `<<<`, 44 dont le lecteur lit désormais toute son entrée,
  8 à la main : `batch_field`, `ls-remote`, `check-feature-docs`, trois
  empreintes de `_lib.sh`, `check-commit-features` ligne 60, `check-features`
  ligne 199).
- Runtime `.ai/scripts/` : 95 lignes dans 28 fichiers (les 89 du modèle par
  `dogfood-update.sh --apply`, plus 6 dans les scripts sans modèle :
  `aic-fleet-status.sh` 5, `check-runtime-template-mirror.sh` 1).
- Tests : 476 lignes corrigées dans 81 fichiers (211 en `<<<`, 260 dont le
  lecteur lit toute son entrée, 5 à la main), plus 3 lignes de diagnostic dans
  `test-reference-accuracy-migration` (affiche la sortie de la migration en cas
  d'échec).
- Aucun autre script shell concerné (`.githooks`, `template/.githooks`, kit de
  formation, script projet).
- Nouveau test `tests/unit/test-pipefail-early-reader.sh` : rouge sur
  `origin/main` (sept clés manquantes, quarante lignes signalées par la garde),
  vert après correction.

Moratoire `CONTRIBUTING.md` : correction de défaut, remplacement ligne pour
ligne (aucune ligne ajoutée au runtime) ; pas d'extension du moteur.

Reste ouvert : cause de « conflict attendu, vu '' » non prouvée (aucun tube sur
le chemin de la migration ; scripts non modifiés pendant la suite rouge de
15 h 05, dernière écriture 12 h 24).

## 2026-12-18 — suite complète n° 1 : un rouge causé par la correction

- Suite 1 (`bash tests/run-unit-tests.sh`) : 146 tests, 145 verts, 1 rouge,
  1 634 s. Rouge constant (aussi dans la suite 2) : `test-aic-fleet-status`,
  ligne 441, refuse tout `<<` dans `aic-fleet-status.sh`, qui doit fonctionner
  sans dossier temporaire. La réécriture automatique y avait placé cinq `<<<`.
- Correction : ces cinq endroits gardent le tube, avec un lecteur qui lit toute
  son entrée (`grep -xF … >/dev/null`, `awk '!done { print } … { done = 1 }'`,
  `sed -n '1p'` inchangé). Aucun autre script ne porte cette interdiction.
- Décompte du runtime inchangé (95 lignes), dont 5 qui gardent leur tube.
- `test-aic-fleet-status` et `test-pipefail-early-reader` : 2 verts sur 2.

## 2026-12-18 — suite n° 1 verte, intégration de `main` (PR 79)

- Suite 1 sur `637b5fec` : `UNIT_TESTS: ok total=146 passed=146 failed=0`,
  1 655 s. `test-starter-api-contract` vert avec Go 1.27.4 dans le modèle
  (Go installé sur la machine : 1.27.5). Suite 2 annulée avant démarrage :
  la version doit contenir la PR 79 (Go 1.27.5, allègement de la suite).
- PR 79 fusionnée dans `main` (`6ac03d49`) sur demande de Huy, puis `main`
  intégré dans la branche. Quatorze conflits : treize journaux (deux entrées
  gardées, par ordre de date) et `tests/unit/test-starter-api-contract.sh`
  (version de `main`, `head -5` remplacé par `sed -n '1,5p'`).
- Code arrivé avec la PR 79 : un autre tube du même genre,
  `tests/unit/test-check-baseline-regression.sh` ligne 223 (`| head -1`),
  remplacé par `sed -n '1p'`. Sans effet sur le résultat aujourd'hui (la
  substitution sert d'argument, son code de sortie n'est pas lu) ; corrigé
  pour garder la règle unique. `test-pipefail-early-reader` vert après
  intégration.

## 2026-12-18 21:55 — DONE

### Evidence
- Build : `bash .ai/scripts/aic-release.sh` ✅ (smoke-test, huit rendus Copier, cohérence) ; rendu mobile à la main ✅
- Tests : `bash tests/run-unit-tests.sh` ✅ (146 passed) sur l'état de clôture ; `tests/unit/test-pipefail-early-reader.sh` ✅
- Revue du delta : `.docs/features/core/tubes-lecteur-sortie-precoce/review/2026-12-18-d18f4c21.md` (claude, go ; niveau trivial)
- Non-régression : `BASELINE: ok reason=suite-verte`. Un premier passage a rendu `regression` pendant que la fiche et la preuve de revue étaient écrites dans le dossier testé ; journaux effacés, test non identifié ; suite rejouée sans écriture concurrente : verte, puis `ok`.

### Résumé livré
- Tous les tubes dont le lecteur sort tôt sous `pipefail` remplacés (modèle, runtime, tests), plus celui arrivé avec la PR 79.
- Test de garde `test-pipefail-early-reader` ; `aic-fleet-status.sh` garde ses tubes, sans `<<<`.
- Publié dans v1.32.0 (`849ad83e`).
- Reste sans cause prouvée : l'échec isolé « conflict attendu, vu '' » de `test-reference-accuracy-migration` (Risques).

### Commit suggéré
docs(core): clôturer la fiche tubes-lecteur-sortie-precoce
