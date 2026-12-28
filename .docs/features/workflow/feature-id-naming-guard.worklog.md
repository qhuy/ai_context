# Worklog — workflow/feature-id-naming-guard

## 2026-09-01 — création

- Feature créée via `.ai/workflows/feature-new.md`
- Scope : workflow
- Intent initial : garde-fou de nommage des ids de fiche (id = périmètre engagé, jamais le non-couvert) + re-présentation obligatoire si l'id change après un go
- Origine : cadrage `aic-frame` niveau high, déclenché par un incident réel projet consommateur (bob-cadrage) — id renommé post-go vers la cause racine non couverte
- Proposition validée par l'utilisateur (« go ») avant écriture

## 2026-09-01 — update
- Intent : insertion des deux clauses (nommage sémantique de l'id, invalidation du go si l'id change) dans les procédures de création
- Fichiers/surfaces : .ai/workflows/feature-new.md, .ai/workflows/document-feature.md, .docs/FEATURE_TEMPLATE.md, .claude/skills/aic-frame/workflow.md, .agents/skills/aic-frame/workflow.md + les 5 miroirs template/*.jinja
- Décision : insertions tenues à 1-2 lignes par point d'ancrage ; texte strictement identique entre les 4 copies aic-frame
- Validation : check-dogfood-drift PASS, check-features PASS, check-feature-docs --strict PASS
- Next : aic-ship (quality gate + commit feat(workflow))

## 2026-09-01 — fix post-review
- Intent : corriger la réserve [minor] d'aic-review — la fiche promettait la re-présentation pour « id (ou scope/périmètre) », la clause feature-new P2 ne nommait que l'id.
- Fichiers/surfaces : .ai/workflows/feature-new.md + template/.ai/workflows/feature-new.md.jinja (clause élargie : id, scope, périmètre, touches).
- Décision : élargissement côté clause (plutôt que resserrage de la fiche) — l'auto-correction agent d'un élément structurant post-go redemande validation.
- Validation : check-dogfood-drift, check-feature-freshness --staged --strict au commit.
- Next : push des 3 commits ; acceptance comportementale sur les prochains cadrages réels.

## 2026-09-07 — couverture incidente (core/feature-intent-retrieval)

- Les dix surfaces de création/cadrage sont touchées pour imposer une recherche progressive avant proposition.
- La direction sémantique de l'id et la re-présentation après changement structurant restent inchangées.
- Validation ciblée : `test-context-retrieval-guidance.sh` PASS ; cette entrée ne clôt pas la feature active.

## 2026-09-07 — couverture incidente (workflow/agent-behavior)

- La présentation de `aic-frame` et `document-feature`, sur leurs copies Claude/Codex et templates, devient adaptée au message.
- Les règles de nommage, de re-présentation après changement d'id et de confirmation avant création restent inchangées. Validation du lot suivie dans `workflow/agent-behavior`.

## 2026-09-17 — Contrat de réutilisation technique

Surface liée : `.docs/FEATURE_TEMPLATE.md`, `template/{{docs_root}}/FEATURE_TEMPLATE.md.jinja`.
Le changement étend le mesh avec capabilities et la recherche, ajoute le contrôle
des racines/fournisseurs et le contrat de revue commun. Détails et validations :
`workflow/utility-capability-reuse`. Aucun changement de logique métier.

## 2026-09-23 — Édition coordonnée du workflow aic-frame (lot pistes 2-3)
- `.claude/skills/aic-frame/workflow.md` et ses trois copies, déclarés en `touches:` de cette fiche, reçoivent trois clauses portées par `workflow/aic-frame-external-reference` (challenge lexical, explorer avant de demander, critères `adr`). Aucune clause de nommage d'id modifiée ; la re-présentation après `go` reste inchangée. Acceptation comportementale de cette fiche toujours à observer.

- 2026-12-06 — surface traversée : `template/.claude/skills/aic-frame/workflow.md.jinja`, règles de dialogue du cadrage ajoutées (`workflow/aic-frame-dialogue-intention`) ; aucun changement de comportement de cette fiche.

- 2026-12-07 — surface traversée : `.ai/workflows/document-feature.md` et sa copie du modèle, ligne « Décision » du modèle d'entrée alignée sur la forme imposée (`workflow/decision-trace-format`) ; aucune clause de nommage modifiée.

- 2026-12-07 — surface traversée : `template/.claude/skills/aic-frame/workflow.md.jinja`, règle « demande déjà complète » précisée (`workflow/aic-frame-dialogue-intention`) ; aucune clause de nommage modifiée.

- 2026-12-07 — surface traversée : `template/.claude/skills/aic-frame/workflow.md.jinja`, ligne de fin de procédure retirée (`workflow/aic-frame-dialogue-intention`) ; aucune clause de nommage modifiée.

- 2026-12-20 — surface traversée : `feature-new.md` (et miroir), la liste « À éviter » des ids `passage`, `global`, `misc`, `common` est remplacée par un renvoi au refus de `check-features.sh` (`core/feature-mesh`) ; aucune autre clause de nommage modifiée.

- 2026-12-20 — correction de l'entrée précédente : `check-features.sh` fait un **signalement** des ids `passage`, `global`, `misc`, `common`, pas un refus.

- 2026-12-20 — contrôles des règles, lot 2 : les cinq exemples d'ids de `feature-new.md` et de `.docs/FEATURE_TEMPLATE.md` (et miroirs) passent des tirets bas, refusés par `check-features.sh`, aux tirets simples ; `test-id-schema-checker-parity.sh` les rejoue par le vrai contrôle.

## 2026-12-11 — update
- Intent : trancher la valeur du go quand l'utilisateur demande un réexamen de l'id avec son go et que l'agent, après examen, garde l'id présenté.
- Fichiers/surfaces : `.ai/workflows/feature-new.md` (Phase 2) et son gabarit ; étape `route=feature` des quatre copies du workflow `aic-frame` (`.claude`, `.agents` et leurs gabarits).
- Décision : le go reçu reste valable si le réexamen garde la proposition présentée, l'agent l'annonçant en une ligne (id conservé + raison) — la validation ne tombe que si un élément structurant change, et l'utilisateur a donné son go en demandant lui-même l'examen — si elle est fausse, une fiche est créée sous un id que l'utilisateur aurait voulu rediscuter, à renommer après coup.
- Validation : `dogfood-update.sh --apply`, `check-dogfood-drift.sh`, `check-skills-parity.sh`, `check-features.sh --no-write`.
- Next : observer sur un cadrage réel qu'un agent neuf annonce « id conservé » sans redemander de go ; le compte rendu d'essai du 2026-12-11 cité dans la demande est absent du dépôt.

## 2026-12-11 — update (corrections après relecture)
- Intent : appliquer les quatre constats mineurs de la relecture contradictoire du jour (`review/2026-12-11-c3d28fb4.md`, verdict go).
- Fichiers/surfaces : quatre copies du workflow `aic-frame` (la phrase devient mot pour mot celle de `feature-new`, « proposition telle que présentée » au lieu de « id présenté ») ; fiche : sections Décisions, Comportement attendu, Contrats, Validation, Historique et suivi d'avancement.
- Validation : `dogfood-update.sh --apply`, `check-dogfood-drift.sh`, `check-skills-parity.sh`, `check-features.sh --no-write`, `check-feature-docs.sh --strict workflow/feature-id-naming-guard`, relecture de vérification.

## 2026-12-12 — update
- Intent : fermer les deux constats restants de la relecture de vérification du 2026-12-11 (`review/2026-12-11-76ff86a4.md`, N1 et N2).
- Fichiers/surfaces : quatre copies du workflow `aic-frame`, étape `route=feature` ; fiche : Contrats, Décisions, Historique.
- Décision : étendre la re-présentation du cadrage à scope, périmètre et touches plutôt que restreindre la fiche à l'id — la fiche et `feature-new` posent déjà la règle large, le cadrage était la copie étroite — si elle est fausse, une re-présentation d'une ligne de trop quand seul le périmètre bouge.
- Décision : le 2026-12-11, aligner mot pour mot la phrase « réexamen » du cadrage sur celle de `feature-new` plutôt qu'écrire « même règle » dans la fiche — une phrase identique se vérifie par recherche exacte et ne peut pas diverger en portée — si elle est fausse, quatre copies à retoucher ensemble.
- Validation : `dogfood-update.sh --apply`, `check-dogfood-drift.sh`, `check-skills-parity.sh`, `check-features.sh --no-write`, `check-feature-docs.sh --strict`, relecture contradictoire, suite complète.

## 2026-12-12 — update (corrections après relecture)
- Intent : appliquer les constats N3 et N4 de la relecture `review/2026-12-12-4511585f.md` (verdict go) ; famille récurrente « fiche oubliée après correction », traitée par une relecture complète de l'en-tête et des sections Comportement attendu, Contrats et Validation.
- Fichiers/surfaces : fiche seule — `step` et `resume_hint`, scénario d'acceptation « élément structurant changé, id inchangé », conduite correspondante dans Comportement attendu, ligne Contrats de `feature-new` complétée par « touches ».
- Validation : `check-features.sh --no-write`, `check-feature-docs.sh --strict`, relecture de vérification, puis suite complète avant commit.

## 2026-12-25 — update (reprise de la PR 78 sur la version 2.1.1)
- Intent : intégrer à `main` le travail de la PR 78, en conflit depuis le lot des règles métier du 2026-12-18.
- Fichiers/surfaces : les mêmes que la PR 78. Dans les quatre copies d'`aic-frame`, seule la clause sur l'id est reprise ; la ligne voisine sur les références métier reste celle de `main`. Dans la fiche et ce journal, les entrées des deux côtés sont gardées.
- Décision : une nouvelle PR remplace la PR 78 (accord de l'utilisateur du 2026-12-25) ; aucune clause n'est réécrite. Les relectures des 2026-12-11 et 2026-12-12 portent sur l'ancien delta : elles restent dans la PR 78 et ne sont pas recopiées ici.
- Relecture : agent indépendant en contexte neuf, non croisée (CLI de relecture non connectée dans ce conteneur). Constat levé : entrées ajoutées au `CHANGELOG.md`. Constat N5 du 2026-12-12 levé aussi : le scénario d'acceptation « élément structurant » cite le scope.

## 2026-12-26 — renvoi déplacé

- Seul le renvoi vers la recherche documentaire change dans `aic-frame/workflow.md` ; la règle de nommage est intacte (`core/noyau-et-modules`).

## 2026-12-27 — surface traversée par `core/noyau-et-modules`

- Les renvois à un fichier de module dépendent du module installé, ou le nomment. Texte inchangé quand tous les modules sont installés, sauf la mention du module dans le schéma des fiches. Aucun changement de comportement.

## 2026-12-28 — fiches et règles métier plus courtes

- (porteur `workflow/knowledge-business-rule-links`) `feature-new.md` raccourci : règle « l'id nomme le périmètre engagé » et validation qui tombe après un changement structurant conservées ; `document-feature.md` garde la règle en une parenthèse et renvoie à `feature-new`.
