---
id: read-only-checks-contract
scope: quality
title: Contrat read-only des checks et diagnostics
status: done
depends_on:
  - core/index-contract-v2
  - quality/doctor
  - quality/doc-freshness
  - quality/review-delta-uncommitted-coverage
touches:
  - .ai/scripts/check-feature-coverage.sh
  - template/.ai/scripts/check-feature-coverage.sh.jinja
  - .github/workflows/ai-context-check.yml
  - template/.github/workflows/ai-context-check.yml.jinja
  - .ai/workflows/quality-gate.md
  - template/.ai/workflows/quality-gate.md.jinja
  - MIGRATION.md
  - tests/unit/test-read-only-checks-contract.sh
  - .docs/features/quality/read-only-checks-contract.md
  - .docs/features/quality/read-only-checks-contract.worklog.md
touches_shared:
  - CHANGELOG.md
  - docs/upgrading.md
  - .ai/scripts/aic.sh
  - template/.ai/scripts/aic.sh.jinja
  - .ai/scripts/check-features.sh
  - template/.ai/scripts/check-features.sh.jinja
  - README_AI_CONTEXT.md
  - template/README_AI_CONTEXT.md.jinja
  - tests/smoke-test.sh
  - tests/unit/**
  - .ai/scripts/check-feature-freshness.sh
  - template/.ai/scripts/check-feature-freshness.sh.jinja
  - .ai/scripts/doctor.sh
  - template/.ai/scripts/doctor.sh.jinja
  - .ai/scripts/pr-report.sh
  - template/.ai/scripts/pr-report.sh.jinja
  - .ai/scripts/review-delta.sh
  - template/.ai/scripts/review-delta.sh.jinja
product:
  initiative: product/ai-context-stability-migration
  contribution: "Rend les checks et diagnostics fiables pour les projets existants en supprimant les écritures implicites."
  evidence: "Tests no-write, CI --no-write, docs migration/downstream et rapports product alignés."
keywords:
  - doctor ne répare jamais sans option explicite
  - --no-write comme mode de validation du mesh
  - aic.sh ship et diagnose n'écrivent jamais l'index
  - message actionnable plutôt qu'une écriture silencieuse
  - modes mutants nommés et documentés explicitement
  - OK ne veut pas dire réparé mais diagnostiqué
  - bascule du comportement par défaut à la release N+1
external_refs:
  frame: ".docs/frames/2026-05-14-ai-context-stability-migration.md"
doc:
  level: full
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: true
    observability: false
progress:
  phase: done
  step: "contrat read-only livré : diagnostics, rapports, aic, CI et provider VCS validés no-write"
  blockers: []
  resume_hint: "aucune action immédiate ; traiter la dépréciation du comportement legacy check-features dans une release dédiée si nécessaire"
  updated: 2026-07-03
type: feature
---

# Contrat read-only des checks et diagnostics

## Résumé

Définir et appliquer un contrat clair pour les commandes de diagnostic, review et checks : par défaut, elles ne doivent pas modifier le repo. Les écritures, réparations ou rebuilds de cache doivent être explicites.

## Objectif

Restaurer la confiance dans les outils qualité de `ai_context`. Un humain ou un agent doit pouvoir lancer un diagnostic ou une review sans créer ou modifier `.ai/.feature-index.json`, ni retoucher des artefacts repo-local par surprise.

## Périmètre

### Inclus

- Cartographier les scripts qui écrivent ou reconstruisent l'index implicitement.
- Définir quels scripts sont read-only par contrat : `doctor`, `review-delta`, `pr-report`, `check-feature-freshness`, quality gate et scripts product si consommés côté quality.
- Définir les modes explicites : `--write`, `--repair`, `--rebuild-index`, `--apply` ou commandes dédiées.
- Ajouter des tests de non-écriture.
- Documenter les warnings/deprecations pour les projets downstream.

### Hors périmètre

- Redéfinir le format de l'index : couvert par `core/index-contract-v2`.
- Fusionner `review-delta` et `pr-report` : chantier à cadrer séparément, même si les tests read-only doivent préparer la fusion.
- Refaire l'ensemble de la CI : couvert par une future feature `quality/test-suite-reorg`.

### Granularité / nommage

Cette feature couvre le contrat d'effet de bord des commandes qualité. Elle ne doit pas absorber les refactors de logique métier des rapports.

## Invariants

- Un check ou diagnostic ne modifie pas le repo sans option explicitement mutante.
- Les modes mutants doivent être nommés, documentés et testés.
- Les commandes qualité doivent rester utilisables par Claude, Codex, autres agents et humains.
- Les erreurs doivent être actionnables : si un index manque, la commande explique quoi lancer plutôt que l'écrire silencieusement.
- Les hooks Git et CI restent la garantie stable, pas les prompts agent.

## Décisions

- Le défaut futur doit être non mutant pour les diagnostics.
- Les commandes qui réparent ou écrivent doivent être séparées ou porter un flag explicite.
- Toute transition cassante doit passer par une phase warning/compat.
- Les tests doivent vérifier l'état Git ou les mtimes des artefacts sensibles avant/après exécution.
- Les rapports quality ciblés utilisent un index temporaire généré via stdout de `build-feature-index.sh`.
- `check-features.sh --no-write` est le mode de validation mesh à utiliser par `doctor`, le quality gate et la CI.
- Le comportement historique de `check-features.sh` sans option reste mutable pour préserver les usages existants pendant la transition.

## Comportement attendu

- `doctor.sh` diagnostique sans reconstruire l'index.
- `review-delta.sh` produit un rapport sans écrire l'index.
- `check-feature-freshness.sh --warn` et `--staged --strict` ne modifient pas le repo.
- `check-feature-coverage.sh` ne modifie pas le repo.
- `pr-report.sh` ne modifie pas le repo.
- `aic.sh status`, `aic.sh ship`, `aic.sh frame` et `aic.sh diagnose` ne reconstruisent pas l'index implicitement.
- Le quality gate peut lire l'état, mais ne doit pas corriger ou régénérer silencieusement.
- Si un cache est absent ou stale, les commandes affichent une action explicite.

## Contrats

- Contrat read-only : aucune écriture hors fichiers temporaires système nettoyés.
- Contrat mutable : toute écriture repo-local passe par un flag ou une commande nommée.
- Contrat downstream : les anciens comportements implicites ont un warning avant changement de défaut.
- Contrat CI : les checks lancés en CI ne doivent pas modifier le workspace sauf étape explicitement dédiée.

## Validation

- Test no-write sur `doctor.sh`.
- Test no-write sur `review-delta.sh`.
- Test no-write sur `check-feature-freshness.sh --warn`.
- Test no-write sur `check-feature-freshness.sh --staged --strict`.
- Test no-write sur `check-feature-coverage.sh`.
- Test no-write sur `pr-report.sh`.
- Test no-write sur la surface publique `aic.sh status`, `aic.sh ship`, `aic.sh frame` et `aic.sh diagnose`.
- Test CI dédié aux commandes read-only et au contrat d'index.
- Test absence d'index : message actionnable, pas écriture silencieuse.
- Test présence d'index stale : warning ou action explicite selon le contrat retenu.
- Documentation migration mise à jour si un comportement par défaut change.
- Clôture 2026-07-03 : `bash tests/unit/test-read-only-checks-contract.sh` PASS après ajout de `_vcs.sh` dans la fixture provider VCS ; `bash tests/unit/test-product-reports-read-only.sh` PASS ; `bash .ai/scripts/check-features.sh --no-write` PASS.

## Droits / accès

Non requis.

Les scripts concernés ne doivent pas nécessiter de réseau, secret ou accès externe. Ils ne doivent pas modifier les hooks Git ou configs locales sans demande explicite.

## Données

- Données lues : Git status/diff/log, fiches feature, index feature, config `.ai/config.yml`, workflows et scripts.
- Données sensibles : aucune attendue.
- Données écrites : aucune en mode read-only ; uniquement cache ou réparations explicites en mode mutable.

## UX

Les messages doivent éviter l'ambiguïté :

- `OK` signifie que la commande a lu et diagnostiqué, pas qu'elle a réparé.
- Si une action est nécessaire, afficher la commande exacte.
- Si un comportement legacy est utilisé, afficher une dépréciation claire pendant la phase de transition.

## Observabilité

Non requis comme observabilité runtime.

Les preuves attendues sont les tests no-write, les sorties de checks et les entrées de migration/changelog.

## Déploiement / rollback

- Release N : ajouter warnings et modes explicites tout en conservant le comportement legacy si nécessaire.
- Release N+1 : basculer les diagnostics en read-only par défaut.
- Release N+2 : retirer les écritures implicites legacy.
- Rollback : flag legacy temporaire ou commande de rebuild explicite documentée.

## Risques

- Les projets downstream peuvent dépendre d'un rebuild implicite de l'index.
- Un mode read-only strict peut rendre certains diagnostics moins pratiques si l'index manque.
- Les tests no-write peuvent être fragiles si des scripts écrivent dans des traces ignorées.
- Le chantier touche plusieurs scripts qualité et doit rester séparé des refactors de rapport.

## Cross-refs

- `core/index-contract-v2` : définit le contrat de lecture/écriture de l'index.
- `quality/doctor` : diagnostic local à rendre réellement non destructif.
- `quality/doc-freshness` : check clé qui doit rester fiable avant commit.
- `quality/review-delta-uncommitted-coverage` : report review qui doit analyser sans muter.
- `product/ai-context-stability-migration` : initiative de stabilisation et migration.

## Historique / décisions

- 2026-12-21 (traversée par `quality/review-evidence-gate`, correction du guide de migration TFVC) : MIGRATION, entrée « Projet TFVC » : une panne de l'analyse de la commande avec un réglage lisible n'est plus rangée parmi les réglages illisibles ; rien d'autre ne change.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC) : MIGRATION : entrée de la barrière TFVC ; la barrière n'écrit que son journal `.ai/.barriere.journal`, ignoré, et seulement depuis le hook.
- 2026-05-14 : création suite à l'initiative `product/ai-context-stability-migration`.
- 2026-05-14 : décision de bloquer l'implémentation sur un contrat d'index v2 clair.
- 2026-05-14 : première implémentation. `check-feature-freshness`, `check-feature-coverage`, `review-delta` et `pr-report` lisent un index temporaire non repo-local ; `doctor`, `quality-gate` et la CI utilisent `check-features.sh --no-write`. Ajout de `tests/unit/test-read-only-checks-contract.sh`.
- 2026-05-14 : arbitrage AI Debate `0016` : la correction `aic.sh` est ajoutée au plan. `aic.sh status`, `ship`, `frame` et `diagnose` utilisent un index temporaire et `check-features.sh --no-write`; la surface publique ne reconstruit plus `.ai/.feature-index.json` implicitement.
- 2026-07-03 : DONE documentaire. Le contrat read-only tient après le passage provider VCS ; la fixture de test copie `_vcs.sh` et garde une fiche OKF complète (`type: feature`), sans écriture de `.ai/.feature-index.json`.
- 2026-09-11 (HANDOFF quality → quality, fix `quality/doc-freshness` — cascade sans coverer exact) : `check-feature-freshness.sh` (+ miroir) touché uniquement par un commentaire corrigé sur `blocking_coverers` et un message d'erreur `--strict` rendu prescriptif. Le contrat read-only (aucune écriture de `.ai/.feature-index.json` par les checks) n'est pas modifié ; entrée de fraîcheur au strict nécessaire (tie exact de rang avec `quality/doc-freshness` et `core/vcs-provider-abstraction` sur ce fichier).
- 2026-10-04 (traversée par `quality/review-evidence-gate`) : `quality-gate.md` (+ miroir) lance deux contrôles supplémentaires, eux aussi sans écriture dans le dépôt (le seul effet de bord est un worktree temporaire de base, supprimé en fin, et des blobs git pour l'index temporaire de l'empreinte) ; contrat read-only des autres checks inchangé. Ligne dans la fiche, worklog scellé.
- 2026-10-04 (release v1.8.0) : section MIGRATION `v1.7 → v1.8` ajoutée (aucune migration de données ; `aic-ship` exige une preuve de revue, clés optionnelles `quality.full_test_cmd`, `debate.*`, `delivery.pr_create_cmd`).
- 2026-10-04 (release v1.9.0) : section MIGRATION `v1.8 → v1.9` ajoutée (preuves sans `level:` = trivial ; `source: session` réservée au trivial ; `doc.requires` en ligne illisible).
- 2026-10-04 (release v1.9.1) : section MIGRATION `v1.9 → v1.9.1` ajoutée (aucune migration ; `docs_root` non canonique et ignoré reste en erreur explicite).
- 2026-10-05 (release v1.10.0) : section MIGRATION `v1.9.1 → v1.10.0` ajoutée (aucune migration de données ; clé `debate.max_iterations`, grille v3 par défaut, `quality.full_test_cmd` absent fait proposer la session d'aic-dev).
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.ai/workflows/quality-gate.md` (et miroirs du modèle) reformulés — la consigne ambiguë « Avant DONE » devient trois états de fin de tâche (Lecture terminée, Modification vérifiée, Prêt à livrer) ; contrat propre à cette fiche inchangé.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, correctif des hooks qui dépassent leur délai) : `check-feature-freshness.sh` (+ jinja) lit l'index en cache s'il est frais ; il lit l'index en cache via `feature_index_is_fresh … readonly` (aucune écriture : ni balayage, ni checkpoint du témoin ; vérifié par `test-hook-index-bounded-refresh.sh`). Contrôles : `test-hook-index-bounded-refresh.sh`, mesure avant/après sur copie de bob-cadrage.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `.ai/workflows/quality-gate.md`, `MIGRATION.md`. Comportement propre à cette fiche inchangé.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, revue du lot) : la gate n'exige la déclaration que pour une fiche close ou qu'on clôt ; une simple retouche n'y contrôle que les liens du changement.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : la gate ne porte plus l'exigence de déclaration (elle ne distingue pas clôture et retouche) ; `feature-done` seul la porte.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : la section du lot décrit le verdict par code de retour (0, 10, 11) et la clôture par l'appel explicite de `feature-done`.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, quatrième passe) : `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (lectures isolées, commit jugé sur l'index ou sur la baseline) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, cinquième passe) : `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (au commit, configuration, fiches et hub du dépôt courant lus dans l'index) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, sixième passe) : `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (ancien champ knowledge, lecture dans l'index selon la racine de la cible) ; sans changement du comportement de cette fiche.
- 2026-12-20 — surface traversée : release v1.33.0 (MIGRATION) ; aucun changement de comportement de cette fiche.
- 2026-12-20 (HANDOFF core → quality, porteur `core/aic-surface-canonical`) : la Phase 1 de `quality-gate.md` (et son miroir) lance `bash .ai/scripts/aic.sh ship` au lieu d'une liste de douze commandes ; `aic.sh ship` lance plus de contrôles, tous en lecture seule ; il n'écrit toujours pas l'index (`test-read-only-checks-contract.sh`).
- 2026-12-20 (HANDOFF core → quality, porteur `core/aic-surface-canonical`, code de retour) : `aic.sh ship` rend 1 quand un contrôle bloquant échoue, et la Phase 1 de `quality-gate.md` (et son miroir) décide sur ce code ; toujours aucune écriture (`test-read-only-checks-contract.sh`).
- 2026-12-20 (traversée par `core/aic-surface-canonical`, contrôles des règles, lot 2) : `MIGRATION.md` annonce deux refus par hook Git et deux signalements ; les contrôles restent en lecture seule.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière au commit) : `check-delivery-barrier.sh check --staged` est en lecture seule ; avec `--hook`, donc seulement au commit, il écrit son journal et son reçu dans le dossier Git, jamais dans l'arbre de travail.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière à l'envoi) : `aic.sh ship` lance aussi `check-delivery-barrier.sh check`, sans journal ni écriture dans l'arbre de travail ; `pre-push` écrit seulement le journal du dossier Git. `MIGRATION.md` annonce la barrière à l'envoi.
- 2026-12-22 (traversée par `quality/review-evidence-gate`, lot 2 du registre des relectures) : MIGRATION et CHANGELOG, une entrée « relecture non attestée » (attestation par le registre du poste, jamais un refus) ; rien d'autre ne change.
- 2026-12-22 — surface traversée : préparation de la version 2.0.0 (MIGRATION) ; aucun changement de comportement de cette fiche.
- 2026-12-22 (traversée par `quality/doctor`, contrôle des hooks Git) : `doctor.sh` contrôle chaque hook livré dans le dossier que Git utilise ; aucun changement de comportement de cette fiche.
- 2026-12-28 (traversée par `quality/review-evidence-gate`, gestes de contournement notés) : `MIGRATION.md` gagne une entrée « quatre gestes notés » ; aucun changement de comportement de cette fiche.
