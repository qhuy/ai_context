# Worklog — core/feature-reference-lifecycle-accuracy

## 2026-11-29 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : core
- Intent initial : Cycle de vie et exactitude d'une référence de règle métier dans le schéma des fiches
- Cadrage : `.docs/frames/2026-11-29-regle-validee-a-implementer.md` (lot 1 sur 2)

## 2026-11-30 — aic-dev : plan et implémentation
- Worktree `aic/core-feature-reference-lifecycle-accuracy` depuis `origin/main`, BASE_SHA=944379824a4920d9e12eb30bc3138f81c13793e1.
- Préconditions : fiche stricte verte et présente sur la base ; `BASELINE: planned` ; sonde `risky` : claude:opus:high et codex:gpt-6-astra:high disponibles.
- Plan suivi : `feature-reference-lifecycle-accuracy/plan.md` (9 étapes, contrat du schéma d'abord).
- conventions= (aucun fichier `back.md`, `front.md`, `architecture.md`, `security.md`, `tech-*.md`, `stack-*.md` sous `.ai/rules/`) ; règles lues : `.ai/rules/core.md`, `.ai/rules/utility-reuse.md`.
- Réutilisation : empreinte (`knowledge_reference_fingerprint`), confinement (`knowledge_review_report_path`), en-tête (`knowledge_review_report_field`) et table des fournisseurs (`knowledge_review_provider`) de `_knowledge-review.sh` ; énumération `ACCURACY_ENUM` sur le modèle de `TYPE_ENUM` ; migration créée sur le modèle de `migrate-okf-type.sh`.
- Surfaces : schéma + miroir, gabarit + miroir, `_lib.sh`, `check-features.sh`, `build-feature-index.sh`, `_knowledge-review.sh`, `features-search.sh`, `aic.sh`, `migrate-all.sh`, nouveau `migrate-reference-accuracy.sh`, miroirs template ; tests.
- Hypothèse du plan vérifiée : aucune référence de règle métier dans ce dépôt (`aic.sh migrate reference-accuracy` à blanc : rien à compléter).
- Hors périmètre relevé : `audit-features.sh` filtre `active`/`draft` en dur (reliquat noté dans la fiche) ; lecteurs du scope workflow traités par le lot 2.

### Comportements et validation → tests
| Comportement / contrôle | Test |
|---|---|
| Référence `planned` + `to_propagate` passe `check-features.sh` | `tests/unit/test-reference-lifecycle-accuracy.sh::valeurs et combinaisons admises` |
| `planned` sur une fiche `feature` refusé ; `accuracy` sur un livrable refusé | `tests/unit/test-reference-lifecycle-accuracy.sh::restriction de type` |
| Valeur hors énumération, clé dupliquée, combinaisons refusées | `tests/unit/test-reference-lifecycle-accuracy.sh::énumération / combinaisons` |
| Absence d'`accuracy` informative (référence active/planned, contrat métier ; rien sur contrat technique ni brouillon) | `tests/unit/test-reference-lifecycle-accuracy.sh::fenêtre de migration` |
| Index : champ `accuracy`, trois chemins de lecture | `tests/unit/test-reference-lifecycle-accuracy.sh::index` ; `tests/unit/test-build-feature-index-contract.sh` |
| La reprise (`aic.sh`) liste une référence `planned` comme ouverte | `tests/unit/test-reference-lifecycle-accuracy.sh::aic.sh` |
| Trace de validation : valide, absente, en-tête incomplet, empreinte différente, validateur « claude », bloc de code, autre fiche | `tests/unit/test-reference-validation-trace.sh` |
| `features-search.sh` affiche « prévue, pas encore codée » et « à répercuter » | `tests/unit/test-reference-validation-trace.sh::recherche` |
| Migration : chaque cas, jamais `aligned`, relance sans effet, `migrate plan` | `tests/unit/test-reference-accuracy-migration.sh` ; `tests/unit/test-migration-orchestrator.sh` |
| `check-dogfood-drift`, `check-feature-docs --strict` | gate (étape 4) |
- Cas de la trace de validation placés dans un test dédié (`test-reference-validation-trace.sh`) plutôt que dans `test-knowledge-reference-review.sh`, dont le seul propriétaire est `workflow/knowledge-reference-extraction` : pas d'édition hors scope.
- Non-régression 1 : `regression` (test-knowledge-rule-copies : condition `allOf` sur le statut illisible par son évaluateur → règle planned laissée à check-features.sh ; test-surface-manifest : manifeste mis à jour, ajout compatible MINOR). Correction unique appliquée.

## 2026-11-30 — aic-dev : revue risky et ronde de correction
- Niveau recalculé : `risky` (schéma, gate `check-features.sh`, contrats). Sonde : claude:opus:high et codex:gpt-6-astra:high disponibles.
- Cas D « diff supérieur à 120 000 octets » (140 695 octets) avant tout débat ; décision humaine du 2026-11-30 : revue adverse croisée par Codex (gpt-6-astra, high) sur le delta complet, sans débat.
- Revue 1 : `blocked` (crossed=yes, intégrité intacte). Constat bloquant : `validator:` et `decision:` de la trace de validation acceptaient des valeurs YAML vides de sens (`null`, `~`, commentaire seul, `[]`, chaîne d'espaces).
- Ronde de correction (unique) : nouvelle aide `knowledge_review_report_field_filled` dans `_knowledge-review.sh` et son miroir ; ces valeurs donnent `validation_problem: entete_incomplet`.

| Comportement | Test |
|---|---|
| Validateur ou décision nuls, commentaire seul, collection, bloc, alias, chaîne vide ou d'espaces : trace refusée | `tests/unit/test-reference-validation-trace.sh::valeurs YAML vides de sens` |
| Valeurs entre guillemets ou suivies d'un commentaire : trace valide | `tests/unit/test-reference-validation-trace.sh::guillemets` |

## 2026-11-30 — aic-dev : seconde revue et format strict
- Revue 2 : `blocked` (crossed=yes, intégrité intacte). P1 non levé : échappements (`"\u0020\t"`) et étiquettes (`!!null null`) acceptés ; N1 : `validator: "claude" # commentaire` non reconnu comme modèle. Famille : champs YAML lus comme du texte brut.
- Cas D « second blocked » ; décision humaine du 2026-11-30 : « Format strict », seconde ronde autorisée.
- Correction : `knowledge_review_report_scalar` remplace l'aide précédente ; une seule occurrence de la clé, chaîne simple, guillemets sans antislash ni guillemet doublé, commentaire final toléré, au moins un caractère alphanumérique ASCII ; tout le reste vaut `entete_incomplet`. La valeur lue sert aussi à reconnaître un validateur modèle. Fiche mise à jour (§ Contrats, § Validation).

| Comportement | Test |
|---|---|
| Échappements, étiquettes, ancres, alias, élément de liste, `: ` dans une valeur nue, guillemet doublé, `"null"` : trace refusée | `tests/unit/test-reference-validation-trace.sh::valeurs YAML vides de sens` |
| Validateur modèle entre guillemets suivi d'un commentaire : `validateur_modele` | `tests/unit/test-reference-validation-trace.sh::modèle commenté` |
| Clé `decision:` dupliquée : `entete_incomplet` | `tests/unit/test-reference-validation-trace.sh::clé dupliquée` |

## 2026-11-30 — aic-dev : troisième revue et en-tête en liste blanche
- Revue 3 : `blocked` (crossed=yes, intégrité intacte). P1 et N1 précédents levés. Nouveau bloquant : une clé écrite autrement (`"decision": null`, `decision : null`) échappait au contrôle d'unicité. Mineur : `okf-strict-profile` attribuait la restriction de `planned` à une règle `allOf`.
- Cas D ; décision humaine du 2026-11-30 : dernière ronde, en-tête en liste blanche ; un nouveau `blocked` arrête définitivement le run.
- Correction : `knowledge_review_report_scalar` exige un en-tête fermé par `---` dont chaque ligne non vide et hors commentaire s'écrit `clé: valeur` (clé en minuscules, chiffres ou `_`) ; sinon `entete_incomplet`. Phrase d'`okf-strict-profile` corrigée ; fiche mise à jour (§ Contrats, § Validation).

| Comportement | Test |
|---|---|
| Clé entre guillemets, espace avant les deux-points, indentation, majuscule, clé complexe, flux, liste, clé sans valeur : `entete_incomplet` | `tests/unit/test-reference-validation-trace.sh::clé écrite autrement` |
| En-tête non fermé : trace refusée | `tests/unit/test-reference-validation-trace.sh::en-tête non fermé` |
| Commentaire et ligne vide dans l'en-tête : trace valide | `tests/unit/test-reference-validation-trace.sh::en-tête commenté` |

## 2026-11-30 — aic-dev : quatrième revue, reprise en session
- Revue 4 : `blocked` (crossed=yes, intégrité intacte). P1 à P4 précédents levés. Nouveau bloquant : `kind:` et `reference_sha256:` restaient lus par la première occurrence ; `kind: validation` puis `kind: review`, ou deux empreintes, donnaient une trace valide.
- Arrêt définitif du run selon la règle convenue ; décision humaine du 2026-11-30 : « Go », reprise en session pour corriger ce doublon puis livrer.
- Correction : `kind` et `reference_sha256` lus par `knowledge_review_report_scalar` dans `knowledge_validation_problem` (runtime et miroir) ; fiche mise à jour (§ Contrats, § Validation). Mutation vérifiée : chaque nouveau test échoue avec l'ancienne lecture.

| Comportement | Test |
|---|---|
| Clé `kind:` dupliquée : `entete_incomplet` | `tests/unit/test-reference-validation-trace.sh::doublon kind` |
| Clé `reference_sha256:` dupliquée : `entete_incomplet` | `tests/unit/test-reference-validation-trace.sh::doublon empreinte` |

## 2026-11-30 — aic-dev : cinquième revue et livraison
- Revue 5 : `blocked` (crossed=yes, intégrité intacte). P1 à P5 levés. Nouveau bloquant : `decision: a:<tabulation>b`, en-tête YAML invalide, donnait une trace valide.
- Décision humaine du 2026-11-30 : « Corriger et livrer, merge et push », sans nouvelle revue Codex.
- Correction : une valeur nue contenant deux-points suivi d'une espace ou d'une tabulation vaut `entete_incomplet` (runtime et miroir) ; fiche mise à jour (§ Contrats). Mutation vérifiée : le nouveau test échoue avec l'ancienne règle.

| Comportement | Test |
|---|---|
| Valeur nue `a:<tabulation>b` pour le validateur ou la décision : `entete_incomplet` | `tests/unit/test-reference-validation-trace.sh::valeurs YAML vides de sens` |
| Même valeur entre guillemets : trace valide | `tests/unit/test-reference-validation-trace.sh::décision citée avec tabulation` |

## 2026-11-30 — aic-dev : PR ouverte
- Étape 7, niveau `risky` (schéma, migration, contrôles modifiés).
- Revue : adverse croisée par Codex, cinq passes ; la dernière (`blocked`) portait sur l'empreinte précédente et son unique constat (deux-points suivi d'une tabulation) est corrigé sans nouvelle relecture, sur décision humaine. Aucune preuve `go` n'est déposée pour le delta livré.
- Gate 16/16 et non-régression complète vertes sur le delta livré.

### À vérifier avant merge
- [ ] Correction « deux-points suivi d'une tabulation » non relue par Codex.
- [ ] Fiches co-propriétaires non tracées listées dans la PR.

- URL de la PR : https://github.com/qhuy/ai_context/pull/46

## 2026-11-30 12:07 — DONE

### Evidence
- Build : sans objet (scripts shell et documentation).
- Tests : `bash .ai/scripts/aic-release.sh` sur la branche de version v1.25.0 ✅ (126 passed, smoke-test et rendus Copier PASS).
- Revue du delta : `.docs/features/core/feature-reference-lifecycle-accuracy/review/2026-11-30-67e328d9.md` (claude, go, niveau trivial).
- Non-régression : `check-baseline-regression.sh --reuse` → ok (suite verte ; un premier passage avait vu `test-feature-index-freshness` échouer par aléa de minutage, vert trois fois sur trois seul).

### Résumé livré
- Statut `planned` et champ `accuracy` dans le schéma, contrôlés par `check-features.sh`.
- Lecteur strict de la trace de validation ; index, recherche et reprise à jour.
- Migration `aic migrate reference-accuracy` (jamais `aligned`).
- Fusionné par qhuy/ai_context#46, publié en v1.25.0 ; reliquat `audit-features.sh` traité par qhuy/ai_context#48.

### Résidus
- Case « correction deux-points suivi d'une tabulation non relue par Codex » restée ouverte avant la fusion.

### Commit suggéré
docs(core): clôturer la fiche feature-reference-lifecycle-accuracy

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-reference-accuracy-migration.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- test adapté à Git Bash, mêmes vérifications ailleurs : `test-reference-accuracy-migration.sh`.
