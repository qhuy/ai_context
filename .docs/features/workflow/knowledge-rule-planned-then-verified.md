---
id: knowledge-rule-planned-then-verified
scope: workflow
title: Valider une règle métier avant son code, la vérifier à la clôture et suivre son exactitude
keywords:
  - règle validée à implémenter
  - aucun développement avant validation de la règle
  - clôture bloquée règle non vérifiée
  - règle métier nouvelle sans code
  - exactitude déclarée contredite
  - règle en conflit
  - règle à répercuter sur les livrables
status: done
type: feature
description: "Fait contrôler par check-links le cycle d'une référence de règle métier : trace de validation d'une règle planned, blocage de la clôture d'un livrable qui applique une règle encore planned, contradictions certaines de l'exactitude déclarée, limitées au changement en cours ; procédure et scénarios complets."
depends_on:
  - core/feature-reference-lifecycle-accuracy
  - workflow/knowledge-business-rule-links
  - workflow/knowledge-reference-extraction
touches:
  - .docs/features/workflow/knowledge-rule-planned-then-verified.md
  - .docs/features/workflow/knowledge-rule-planned-then-verified.worklog.md
  - tests/unit/test-knowledge-rule-lifecycle.sh
touches_shared:
  - .ai/scripts/knowledge.sh
  - template/.ai/scripts/knowledge.sh.jinja
  - .ai/scripts/auto-worklog-flush.sh
  - template/.ai/scripts/auto-worklog-flush.sh.jinja
  - .ai/scripts/auto-progress.sh
  - template/.ai/scripts/auto-progress.sh.jinja
  - .ai/scripts/resume-features.sh
  - template/.ai/scripts/resume-features.sh.jinja
  - .ai/workflows/business-knowledge.md
  - template/.ai/workflows/business-knowledge.md.jinja
  - .ai/workflows/feature-done.md
  - template/.ai/workflows/feature-done.md.jinja
  - .ai/workflows/quality-gate.md
  - template/.ai/workflows/quality-gate.md.jinja
product: {}
external_refs: {}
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
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-11-30 ; reste hors dépôt : HANDOFF vers le serveur de consultation"
  updated: 2026-11-30
---

# Valider une règle métier avant son code, la vérifier à la clôture et suivre son exactitude

## Résumé

Une règle métier nouvelle reçoit sa référence au cadrage. Validée par son
propriétaire, elle passe `planned` : les livrables l'appliquent et le
développement peut commencer. Cette fiche fait contrôler ce cycle par
`aic.sh knowledge check-links`, que la gate lance déjà : trace de
validation, blocage de la clôture d'un livrable qui applique une règle
encore `planned`, contradictions certaines de l'exactitude déclarée. Elle
décrit le cycle dans la procédure des règles métier. Cadrage :
`.docs/frames/2026-11-29-regle-validee-a-implementer.md`.

## Objectif

L'exception « la fiche suffit, la référence est extraite à la livraison » a
été bloquée en revue croisée : rien ne garantissait l'extraction. Le
remplaçant doit être un contrôle exécuté, pas une consigne lue par l'agent.
La gate passe avant que la fiche soit `done` (`.ai/workflows/feature-done.md:20-41`) ;
le contrôle lit donc `progress.phase`, que la clôture exige à `review` ou
`done` (`feature-done.md:15`).

## Périmètre

### Inclus

- `check-links --reviews` : problèmes `validation_invalid`,
  `applies_unverified`, `accuracy_mismatch` ; exclusion de `planned` des
  manques « non relue » ; `knowledge_applies` vers `planned` accepté.
- Option `check-links --changed` : `accuracy_mismatch` et
  `validation_invalid` bloquent seulement pour une référence modifiée par le
  changement en cours, et sont signalés sinon.
- `knowledge impacts` : statut et exactitude de la référence ; livrables en
  phase `review`/`done` qui seraient bloqués.
- `auto-worklog-flush.sh`, `auto-progress.sh`, `resume-features.sh` :
  `planned` traité comme ouvert.
- `.ai/workflows/business-knowledge.md` : section « Cycle de vie et
  exactitude d'une référence » ; une ligne de renvoi en Phase 3 de
  `.ai/workflows/feature-done.md`.
- Scénarios de bout en bout (règle nouvelle, reprise).

### Hors périmètre

- Schéma, `check-features.sh`, lecteur de la trace, recherche, migration :
  `core/feature-reference-lifecycle-accuracy`.
- Serveur de consultation : HANDOFF vers son dépôt après ce lot.
- Règles du hub.

### Granularité / nommage

L'id nomme le cycle contrôlé : une règle prévue (`planned`), puis vérifiée
contre le code.

## Invariants

- Aucun livrable ne se clôture en appliquant une règle `planned`.
- L'agent ne pose jamais `aligned` et ne sort jamais seul de `conflict`.
- Le contrôle ne relève que des contradictions certaines ; il ne juge pas
  l'alignement du code.
- Une contradiction sur une référence que le changement ne touche pas ne
  bloque pas la gate de ce changement.

## Décisions

- Contrôle dans `check-links`, famille `--reviews` (bloquante par défaut,
  `knowledge.reviews_strict`), plutôt que dans `feature-done.md` : une
  procédure n'est pas un contrôle exécuté.
- `applies_unverified` bloque le livrable en cours de clôture quel que soit
  `--changed` : c'est lui qui est dans le changement.
- Liste des fichiers du changement : réutiliser `changed_files_for_report`
  (`.ai/scripts/aic.sh:266`) après lecture de `.ai/rules/utility-reuse.md`.
- Passage `planned` → `active` (revue adverse du 2026-11-30) : la
  validation préalable porte sur le texte, pas sur le code ; elle ne
  remplace pas la relecture métier. Après implémentation, la règle suit
  l'un des deux parcours existants d'« Extraire une règle du code »,
  étape 5 : **signée** (relecture signée du propriétaire citant le rapport
  de vérification ; pas de bandeau) ou **non relue** (relecture croisée
  valide, bandeau, section des incohérences, `accuracy: to_validate`).
  Aucune exception nouvelle dans le contrôle des relectures.
- Bandeau « non relue » et exactitude : le bandeau est compatible avec
  `to_validate` et avec `conflict` (un conflit sur une référence non relue
  est un cas normal, que l'agent ne peut pas résoudre en retirant le
  bandeau). Discordance : bandeau présent avec `to_propagate` ou `aligned` ;
  bandeau absent avec `to_validate` sur une référence `active`.
- Fenêtre de migration : l'absence d'`accuracy` est signalée sans bloquer
  par `check-features.sh` seul ; `check-links` ne produit aucun problème pour
  une exactitude absente, même avec `--changed` (`.ai/scripts/knowledge.sh:782-784`).
  Cela vaut jusqu'à la version qui rend le champ requis (décision de version
  ultérieure, comme pour `type`).
- Appel de la gate : `.ai/workflows/quality-gate.md:38` (et son miroir)
  passe `--changed`, pour que l'invariant « une référence hors du changement
  ne bloque pas » tienne dans l'appel réel. Fichier du scope `quality` :
  HANDOFF explicite, une ligne seulement.
- 2026-11-30, plan (réserve N1 de la revue du cadrage) : `--changed` prend
  l'union des fichiers indexés, modifiés et non suivis, car `check-links`
  lit l'arbre de travail ; une référence y entre par sa fiche ou par un
  fichier de son dossier `<id>/`. Réutilisation (`.ai/rules/utility-reuse.md`) :
  `changed_files_for_report` (`.ai/scripts/aic.sh:266`) examiné et écarté
  (fichiers indexés seuls dès qu'il en existe). `vcs_staged_paths` et
  `vcs_pending_paths` (`.ai/scripts/_vcs.sh`) sont réutilisés pour TFVC,
  mais pas pour git : ils rendent une liste vide sans erreur quand git
  échoue (revue adverse du 2026-11-30, passe 1) ; sous git, `knowledge.sh`
  appelle `git diff --cached`, `git diff` et `git ls-files --others` en
  vérifiant chaque code. Liste illisible : `--changed` est ignoré, une erreur
  est annoncée et tout reste bloquant, jamais « rien n'est touché ».
- 2026-11-30, plan : statut, type, exactitude et phase viennent de l'index
  des fiches (lecture YAML de `build-feature-index.sh`) ; la trace de
  validation vient du lecteur strict du lot core
  (`knowledge_reference_review_json`). Aucun second lecteur.
- 2026-11-30, plan : « décision consignée » = trace de validation valide ;
  « relecture signée » = relecture métier valide du lecteur (`reviewed`).
  Pour une règle `planned`, `validation_invalid` couvre seul l'absence de
  décision. Une exactitude absente ne produit aucun problème dans
  `check-links` (`check-features.sh` la signale déjà).
- 2026-11-30, plan : `applies_unverified` n'est émis qu'avec `--reviews`
  et compte dans la famille des relectures (`knowledge.reviews_strict`) ;
  sans `--reviews`, `knowledge_applies` vers une règle `planned` reste
  accepté.
- 2026-11-30, plan : reliquat du lot core, `audit-features.sh` filtre les
  statuts `active` et `draft` en dur ; il appartient à
  `core/dogfood-runtime-sync`, hors de cette fiche : signalé, non traité.
- 2026-11-30, release v1.25.0 : reliquat `audit-features.sh` traité par
  `core/dogfood-runtime-sync` (PR 48) ; `planned` compte désormais comme
  ouvert. Décision « fenêtre de migration » corrigée : seul
  `check-features.sh` signale une exactitude absente, comme le disait déjà
  le plan ci-dessus (constat de la revue adverse de la release).

## Comportement attendu

- Un livrable en phase `review` qui applique une référence `planned` fait
  échouer `check-links --gate --reviews` ; une fois la référence vérifiée
  et passée `active`, la même gate passe.
- Une référence `planned` sans trace valide : `validation_invalid`, motif
  indiqué.
- Une référence `aligned` qui porte une incohérence ouverte :
  `accuracy_mismatch`, bloquant si elle est dans le changement, signalé
  sinon.

## Contrats

- `applies_unverified` : livrable dont `progress.phase` vaut `review` ou
  `done`, ou dont `status` vaut `done`, avec `knowledge_applies` vers une
  référence `planned`.
- `accuracy_mismatch`, motifs : incohérence ouverte avec `aligned` ou
  `to_propagate` ; `aligned` avec un `knowledge_proposes` ouvert ou un
  statut `planned` ; `aligned` ou `to_propagate` sans relecture signée ni
  décision consignée ; bandeau « non relue » présent avec `to_propagate` ou
  `aligned`, ou absent avec `to_validate` sur `active`. Une `accuracy`
  absente ne produit aucun problème dans `check-links` ; seul
  `check-features.sh` la signale, sans bloquer, pour une référence `active`
  ou `planned`, pendant la fenêtre de migration.
- `validation_invalid` : motifs du lecteur du lot core.
- `--changed` : portée du blocage, pas de la détection.

## Validation

- `tests/unit/test-knowledge-rule-lifecycle.sh`, scénario règle nouvelle :
  `draft`/`to_validate` → livrable en `knowledge_proposes` → validation
  (`planned`/`to_propagate`) → `knowledge_applies` → livrable en `review` →
  gate bloquée → vérification et relecture → `active` → gate verte →
  `done` → décision humaine `aligned`.
- Scénario reprise : `active`/`to_validate` → copie divergente →
  `conflict` → décision → `to_propagate` → campagne → `aligned`.
- Cas limites : texte modifié après validation ; validateur « claude » ;
  `aligned` avec incohérence, dans et hors du changement ; deux livrables
  sur la même règle ; `planned` puis `archived` ; `reviews_strict: false`.
- `tests/unit/test-knowledge-business-links.sh`, tests du worklog et de la
  progression, `check-dogfood-drift`, `check-feature-docs --strict`.
- `tests/unit/test-knowledge-rule-lifecycle.sh` entre dans `touches` à sa
  création (un chemin absent fait échouer `check-features.sh`).

## Droits / accès

Sans objet : aucun acteur ni permission ; la validation métier est une
trace signée, contrôlée dans sa forme (voir Contrats).

## Données

Sans objet : aucun stockage nouveau ; les champs sont ceux du lot core.

## UX

Sans objet : sorties de commande en ligne, libellés en français simple.

## Observabilité

Sans objet : les problèmes sont rendus par `check-links` (texte et `--json`).

## Déploiement / rollback

- Même version mineure que le lot core.
- Un dépôt voisin non mis à jour ne bloque pas une clôture sur une règle
  `planned` : risque accepté, documenté dans la procédure.
- Rollback : retirer les trois problèmes et l'option ; la gate redevient
  celle d'avant.

## Risques

- Un second livrable en phase `review` est bloqué tant que la règle reste
  `planned` : voulu.
- `aligned` affirme ce que les outils ne vérifient pas : engagement humain
  signé, assumé.
- `.ai/workflows/feature-done.md` appartient à `workflow/intentional-skills` :
  une ligne seulement, HANDOFF explicite.

## Cross-refs

- `core/feature-reference-lifecycle-accuracy` : fournit les champs et le
  lecteur de la trace.
- `workflow/knowledge-business-rule-links` : contrôle des liens étendu.
- `workflow/knowledge-reference-extraction` : la vérification contre le
  code (étape 4) fait passer `planned` à `active`.
- `workflow/knowledge-reference-staleness` : une référence périmée pourrait
  repasser `to_validate`, à arbitrer dans cette fiche.

## Historique / décisions

- 2026-11-29 : fiche créée depuis le cadrage
  `.docs/frames/2026-11-29-regle-validee-a-implementer.md`, sur confirmation
  de l'utilisateur.
- 2026-11-30 : lot 2 implémenté par `aic-dev` (contrôle du cycle et de
  l'exactitude dans `check-links --reviews`, option `--changed`, `impacts`,
  `planned` ouvert pour le worklog, la progression et la reprise, procédure
  et scénarios) ; en revue.
- 2026-11-30 : clôture (`feature-done`) après fusion de la PR et publication en v1.25.0.
- 2026-11-30 (traversée par `workflow/knowledge-rule-copy-campaign`, décision utilisateur « le code tranche ») : « Reprise d'une règle existante » amendée dans le guide et son miroir : une copie que le code contredit est remplacée sans ouvrir `conflict` ; une référence que le code contredit est corrigée d'après lui et repasse `to_validate` ; seul un code qui ne permet pas de trancher ouvre `conflict`. Contrôles de cette fiche inchangés.
