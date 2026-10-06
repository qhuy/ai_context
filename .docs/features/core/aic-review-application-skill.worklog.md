# Worklog — core/aic-review-application-skill

## 2026-10-06 — relecture non croisée explicite

- Le contrat `aic-review` demande l'autre fournisseur s'il répond, sinon rappelle l'auteur dans un contexte neuf et marque la preuve « revue non croisée ».
- Une sortie vide, tronquée ou en erreur reste impropre à un verdict `go`.

## 2026-06-10 — création

- Feature créée via `.ai/workflows/feature-new.md`
- Scope : core
- Intent initial : Revue applicative métier modulaire
- Décision : enrichir `aic-review` avec des modules de revue ciblés plutôt que
  créer un nouveau skill public.

## 2026-06-10 — implémentation contrat applicatif

- Ajout du contrat canonique `.ai/review/application-review.md`.
- Ajout des modules de revue : socle commun, métier/fonctionnel,
  documentation, C#, React et Python.
- Ajout du miroir template sous `template/.ai/review/**`.
- Alignement des wrappers `aic-review` Claude et Codex, runtime et template,
  pour déléguer au contrat partagé.
- Décision : le déclenchement autonome est autorisé à l'entrée en review et
  attendu avant ship, mais pas branché sur le hook `Stop`.

## 2026-06-10 — HANDOFF vers workflow

- HANDOFF explicite : l'intégration bloquante dans `aic-ship` et
  `feature-done` appartient au scope `workflow/intentional-skills`.
- Besoin transmis : faire vérifier par `aic-ship` qu'une revue applicative
  récente existe ou lancer `aic-review`, puis exiger cette evidence lors de la
  clôture de feature.
- Raison : éviter de mélanger l'évolution modulaire `aic-review` avec la
  procédure de livraison et de clôture.

## 2026-06-10 — dogfooding aic-review

- Revue applicative lancée sur le delta courant avec le nouveau contrat
  `.ai/review/application-review.md`.
- Correction issue de la revue : conserver la lecture de
  `.ai/quality/QUALITY_GATE.md` dans `aic-review` pour éviter une régression de
  recommandations de checks.
- Correction issue de la revue : passer la fiche en `status: active` et déclarer
  `workflow/intentional-skills` dans `depends_on`, car les wrappers Claude/Codex
  existants font partie de cette surface intentionnelle.

## 2026-07-03 — done

- Intent : clôturer le livrable core de revue applicative modulaire.
- Fichiers/surfaces : `.docs/features/core/aic-review-application-skill.md`, `.docs/features/core/aic-review-application-skill.worklog.md`.
- Décision : statut `done` pour la surface core ; l'intégration stricte dans `aic-ship` et `feature-done` reste le HANDOFF workflow déjà consigné, pas un changement à mélanger ici.
- Validation : `bash .ai/scripts/aic.sh review --help` ; `bash .ai/scripts/check-dogfood-drift.sh` ; `bash .ai/scripts/check-feature-docs.sh --strict core/aic-review-application-skill` ; `bash tests/unit/test-review-delta-shared.sh` ; `bash tests/unit/test-review-delta-uncommitted.sh` ; parité `cmp` runtime/template pour les wrappers `aic-review` et `.ai/review/application-review.md`.
- Next : aucune action core immédiate ; reprendre côté `workflow/intentional-skills` si l'evidence de revue doit devenir bloquante dans ship/done.

## 2026-07-03 — reprise HANDOFF feature-audit
- Intent : traiter le HANDOFF `workflow/feature-audit` sans rouvrir de skill procédural public.
- Fichiers/surfaces : `.agents/skills/aic-review/workflow.md`, `.claude/skills/aic-review/workflow.md`, templates associés, fiche core.
- Décision : `aic-review` charge `.ai/workflows/feature-audit.md` seulement pour router les cas rétro-doc/orphelins/resync ; le skill reste lecture seule et n'exécute pas `--apply`.
- Validation : `bash .ai/scripts/check-feature-docs.sh --strict core/aic-review-application-skill`; `bash .ai/scripts/check-dogfood-drift.sh`; `bash .ai/scripts/check-features.sh --no-write`; `bash .ai/scripts/check-feature-freshness.sh --worktree --strict`.
- Next : revenir au scope `workflow/feature-audit` dans un tour séparé pour lever le blocker et clôturer la fiche.

## 2026-07-06 — couverture incidente (workflow/evidence-discipline)
- workflow.md des skills d'analyse (aic-review/diagnose/pilot/frame, Claude+Codex+templates) : une règle non négociable « discipline de preuve » ajoutée — toute affirmation prouvée (source citée) ou étiquetée Hypothèse / À vérifier. Aucun changement du contrat propre de cette fiche. Validation portée par `workflow/evidence-discipline`.

## 2026-09-07 — HANDOFF workflow/agent-behavior : revue lisible

- Présentation conversationnelle adaptative, sans rubriques vides ni récapitulatif répété. Le contrat de chaque constat et les critères de verdict sont préservés ; le rapport détaillé reste accessible si nécessaire.
- Aucun changement du déclenchement, de la lecture seule, des contrôles ou de la logique de revue. Validation de parité et de rendu portée par la refonte de restitution autorisée.

## 2026-09-15 — HANDOFF core/aic-review-adverse-ai : providers VCS dans la section « Reviewer adverse »

- La section « Reviewer adverse » du contrat précise désormais les providers couverts : périmètre et relevé d'intégrité passent par `_vcs.sh`, donc Git et TFVC. En TFVC le périmètre est celui des pending changes, `--base/--head` n'existe pas (`mode-non-supporte`) et un `tf status` en échec produit `perimetre-indisponible` plutôt qu'une revue sur périmètre vide.
- Quatre raisons de repli ajoutées à la liste du contrat : `provider-non-supporte`, `depot-git-absent`, `perimetre-indisponible`, `mode-non-supporte`. `integrite=` peut désormais valoir `inconnue` quand le relevé est impossible.
- Aucun changement du contrat de constat, des critères de verdict, du déclenchement ni de la lecture seule : seules les conditions d'exécution du reviewer adverse sont précisées.

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `.ai/review/common.md`, `template/.ai/review/common.md.jinja`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.

## 2026-09-22 — Réouverture (`status: active`, phase `review`) pour le lot smells / axes (frame `2026-09-22-revue-smells-axes`)

Réouverture explicite au titre de `.ai/workflows/feature-done.md` § NON-NEGOTIABLE (worklog scellé : toute reprise repasse la fiche en `status: active` avec une nouvelle phase, documentée ici). Re-clôture en fin de lot : voir l'entrée « Clôture » ci-dessous.

## 2026-09-22 — Module smells agnostique et restitution par axes

Ajout de `.ai/review/smells.md` (+ miroir jinja) toujours chargé comme `common.md`, contrat de chargement et contrat de synthèse mis à jour dans `application-review.md` (+ miroir) pour une restitution en deux axes non reclassables `Métier`/`Standards` avec une seule décision globale ; fiche gardée `status: done`, aucun wrapper `aic-review` touché.

## 2026-09-22 — Clôture (retour `status: done`, phase `done`)

Evidence re-mesurée en session après les corrections issues de la revue adverse : `check-feature-docs.sh --strict core/aic-review-application-skill` PASS, `check-feature-freshness.sh --staged --strict` OK, `check-dogfood-drift.sh` OK, `check-runtime-template-mirror.sh` OK, `check-skills-parity.sh` PASS, `check-shims.sh` PASS, `check-ai-references.sh` PASS, `check-feature-coverage.sh` OK (0 orphelin), `tests/unit/test-adverse-review.sh` PASS ; `tests/smoke-test.sh` PASS (exécuté par le sous-agent d'implémentation). Revue adverse Codex (`adverse-review.sh --adverse=codex --staged`, gpt-5.6-sol) : verdict `blocked`, cinq constats vérifiés contre le code et traités — axe unique par constat (priorité fiche → Métier), réouverture documentée au lieu d'une fiche `done` modifiée en silence, prompt adverse rétabli pour `business.md`/`documentation.md`, validation du miroir attribuée au bon check, frame rafraîchie. Miroirs jinja identiques octet pour octet. Lignes documentaires posées dans les fiches `.md` de `core/aic-review-adverse-ai`, `core/dogfood-runtime-sync` et `workflow/aic-frame-external-reference`, leurs worklogs scellés laissés intacts.

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

Le workflow `aic-review` (Claude et Codex) calcule d'abord le niveau de revue exigé (`review-level.sh`, jamais abaissé) et l'écrit dans la restitution ; `risky` exige un débat, `standard` une passe adverse déposée, `trivial` une relecture en session déposée. Contrat de revue inchangé.

## 2026-10-06 — aic-dev sans cockpit AI Debate (surface traversée)

- Mention de la revue `risky` sans cockpit (revue adverse, croisée si possible, sinon « revue non croisée ») ajoutée à ce fichier partagé ; cette fiche n'évolue pas. Référence : [workflow/aic-dev-skill](../workflow/aic-dev-skill.md).
