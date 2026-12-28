# Worklog — quality/gate-strict-perimeter

## 2026-10-06 — fraîcheur de QUALITY_GATE

- Le contrat de preuve de revue accepte le repli à un seul fournisseur explicitement marqué ; le périmètre strict et ses règles restent inchangés.

## 2026-09-02 — correctif du périmètre strict de la gate

- Hypothèse vérifiée avant écriture : `template/.github/workflows/ai-context-check.yml.jinja` place les deux `--strict` dans un bloc `{% if adoption_mode == 'strict' %}` (lignes 114-125 du gabarit), alors que `template/.ai/workflows/quality-gate.md.jinja:19-20` les écrivait en dur. Aucun autre fichier de `template/.ai/` n'utilisait de conditionnelle `adoption_mode`.
- Levier 1 — les deux lignes de Phase 1 rendent `--strict` seulement en `adoption_mode: strict`, avec un commentaire de ligne qui nomme le mode actif ; note ajoutée après le bloc pour dire que ces checks photographient le dépôt, pas la session.
- Levier 2 — la Phase 3 prend en première étape `check-feature-docs.sh --strict <scope/id>`, bloquant dans tous les modes, formulation déjà employée par `feature-done.md:64,72` et `document-feature.md:217`.
- Phase 4 : la ligne de rapport repo-wide passe en `✅ / ⚠️` hors mode strict et une ligne dédiée au check ciblé est ajoutée. Une règle non négociable interdit désormais de transformer un constat repo-wide en fail de session.
- Parité runtime/template tenue à la main puis vérifiée par rendu Copier réel des deux profils : runtime identique au rendu `standard`, rendu `strict` conforme, aucun Jinja non résolu.
- `.ai/quality/QUALITY_GATE.md` (et son gabarit) : la ligne « Complétude fiche » et la puce fraîcheur distinguent maintenant le ciblé bloquant avant DONE du repo-wide réservé à la CI source et à `adoption_mode: strict`.
- Nouveau test `tests/unit/test-quality-gate-adoption-mode.sh` : garde statique toujours active, volets rendu et comportement court-circuités proprement si `copier` est absent (la CI ne l'installe pas).
- Résidu connu : le repo source garde un strict repo-wide inconditionnel dans sa propre CI, donc une session locale ai_context peut désormais rendre GO sur un dépôt que la CI refuserait. Baseline du jour verte (`--strict` repo-wide `✅ PASS`), l'écart est ouvert mais non actif.

## 2026-09-02 — corrections issues de la revue applicative

- Finding major : la prose du rendu non strict promettait « jamais de fail repo-wide », faux pour une fiche `status: done` incomplète — `check-feature-docs.sh:201-202` (sections) et `:241` (placeholders) bloquent une fiche close même en mode par défaut. Reproduit sur le rendu `standard` : `❌ FAIL`, exit 1. Six emplacements précisés (note Phase 1, ligne de rapport Phase 4 en `✅ / ⚠️ / ❌`, règle non négociable, `QUALITY_GATE.md:62`, § Invariants et § Comportement attendu de cette fiche), sur les deux faces du miroir.
- Test : troisième fixture `status: done` incomplète (`level: brief`, section Historique / décisions absente) — le mode par défaut doit échouer avec elle et repasser sans elle.
- Finding minor : provenance des chiffres consommateur (19 fiches, 137 sections, 3 placeholders, 18 `draft`) explicitée dans la fiche et le CHANGELOG — mesures rapportées depuis `bobv2-cadrage`, non ré-exécutées depuis le repo source.

## 2026-09-07 — couverture incidente (workflow/agent-behavior)

- La gate et son template adaptent uniquement la restitution : verdict d'abord, rapport complet conservé et rubriques vides omises dans le message.
- Les conditions `adoption_mode`, les checks ciblés et repo-wide, ainsi que les critères `GO`/`NO-GO`, restent inchangés. Validation du lot suivie dans `workflow/agent-behavior`.

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `.ai/quality/QUALITY_GATE.md`, `template/.ai/quality/QUALITY_GATE.md.jinja`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.

## 2026-09-23 15:02 — DONE

### Evidence
- Tests : `bash tests/unit/test-quality-gate-adoption-mode.sh` ✅ (garde statique des deux faces du miroir, rendus Copier standard/strict, comportement sur fiche draft incomplète)
- Structure : `bash .ai/scripts/check-dogfood-drift.sh` ✅ ; `bash .ai/scripts/check-feature-docs.sh --strict quality/gate-strict-perimeter` ✅
- Non bloquant, à observer : confirmation chez un consommateur que la gate rendue ne FAIL plus (le correctif est commité et couvert par le test de rendu).

### Résumé livré
- La quality gate ne bloque plus, hors `adoption_mode: strict`, sur des constats repo-wide hérités : seul le check ciblé de la Phase 3 et les fiches `done` incomplètes bloquent ; rendu Copier standard et strict cohérents.

### Commit suggéré
`docs(quality): clore la fiche gate-strict-perimeter`

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

`QUALITY_GATE.md` et `quality-gate.md` : ligne « Profondeur de la revue », issue `insufficient` et ligne `review-level` du rapport. Le périmètre `--strict` (ciblé `<scope/id>` bloquant, repo-wide selon `adoption_mode`) est inchangé.

## 2026-10-06 — aic-dev sans cockpit AI Debate (surface traversée)

- Mention de la revue `risky` sans cockpit (revue adverse, croisée si possible, sinon « revue non croisée ») ajoutée à ce fichier partagé ; cette fiche n'évolue pas. Référence : [workflow/aic-dev-skill](../workflow/aic-dev-skill.md).

## 2026-11-23 — non-régression de la gate en `--reuse`, non-relance de `base-non-creee`

- `quality-gate.md` (Phase 3 bis) lance `check-baseline-regression.sh --reuse` et écrit ses limites ; `QUALITY_GATE.md` (point 6 de la preuve) cite `--reuse` et la non-relance de `inconclusive reason=base-non-creee`, qui reste NO-GO. Le périmètre de la gate ne change pas : ces deux contrôles restent bloquants dans tous les modes. Origine : lot 1 de [quality/allegement-regles-fin-de-tache](allegement-regles-fin-de-tache.md).

## 2026-11-23 — définition de référence des états de fin de tâche dans la gate

- En-tête de `quality-gate.md` : le « Goal » est raccourci et suivi de la définition de référence des trois états ; `QUALITY_GATE.md` la résume et y renvoie. Aucune exigence de la gate ne change. Origine : lot 2 de [quality/allegement-regles-fin-de-tache](allegement-regles-fin-de-tache.md).

## 2026-11-23 — gate proportionnée (`quality/allegement-regles-fin-de-tache`, lot 4, surface traversée)

- `quality-gate.md` : la définition des états distingue « sans suite complète » (Modification vérifiée) et « suite complète comprise » (Prêt à livrer) ; paragraphe « Gate proportionnée » avec cinq protections ; Phase 3 bis et rapport : non-régression `non lancée — réservée à « Prêt à livrer »` (ℹ️), jamais verte. `QUALITY_GATE.md` : en-tête, ligne « Non-régression » de la table et point 6. Expérience accordée par Huy le 2026-11-23 (« lance le lot 4 après la fusion ») : « Modification vérifiée » ne lance plus la suite complète, « Prêt à livrer » la garde. Détail, retour en arrière et protocole de mesure dans la fiche porteuse.

## 2026-11-24 — liste de la gate proportionnée réduite (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Décision de Huy du 2026-11-24 après la mesure du lot 4 (« go, on garde et on réduit la liste ») : en « Modification vérifiée », la gate ne demande plus à l'agent que les tests du périmètre touché et la décision d'impact doc ; les autres protections sont nommées avec ce qui les garantit, et `aic-ship` lance désormais `check-dogfood-drift.sh` et `check-text-hygiene.sh` dans le dépôt source. `quality-gate.md` : Phases 1 à 3 bis réservées à « Prêt à livrer » ; le comportement repo-wide et ciblé de la Phase 1 et de la Phase 3 ne change pas. Détail : fiche porteuse, section Lot 4b.

## 2026-11-24 — gate : garant `aic-ship` reformulé (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

La gate (et son gabarit) dit désormais que `aic-ship` applique les mêmes Phases 1 à 3 qu'elle ; CHANGELOG du lot 4b mis à jour en conséquence. Aucun script modifié. Détail : fiche porteuse, section Lot 4b.

## 2026-12-26 — état sans-module

- `quality-gate` accepte `sans-module` dans un projet sans relectures croisées. Le périmètre strict ne change pas (`core/noyau-et-modules`).

## 2026-12-27 — essai réel signalé en fin de tour

- `QUALITY_GATE.md` et `quality-gate.md` : preuve « Essai réel » ajoutée à la gate proportionnée. Les contrôles stricts ne changent pas.

## 2026-12-28 — déléguer et livrer plus court

- (porteur `quality/gate-rapide`) Phrase répétée sur le contrôle ciblé retirée ; la Phase 3 et les règles finales la gardent.
