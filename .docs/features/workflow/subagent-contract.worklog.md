# Worklog — workflow/subagent-contract

## 2026-10-06 — invariant d'indépendance au second fournisseur

- Le contrat précise que l'indisponibilité d'un second fournisseur n'empêche ni l'exécution ni la relecture : le même agent est rappelé sans historique et la preuve est marquée « revue non croisée ».

## 2026-05-12 — création
- Feature créée via `.ai/workflows/document-feature.md`.
- Scope : workflow.
- Intent initial : formaliser un contrat subagents multi-agent sans couplage runtime.

## 2026-05-12 10:20 — update
- Intent : ajout du contrat subagents dans les règles workflow et workflow on-demand.
- Fichiers/surfaces : `.ai/rules/workflow.md`, `.ai/workflows/subagent-contract.md`, README.
- Décision : ne pas modifier Pack A ; le contrat reste chargé à la demande.
- Validation : checks structurels à lancer en fin de chantier.
- Next : vérifier que `check-shims` garde Pack A lean.

## 2026-05-12 10:21 — HANDOFF → core

### What delivered
- Contrat workflow prêt côté runtime.
- Besoin de miroir template identifié pour éviter `check-dogfood-drift`.

### What next needs
- Propager les fichiers workflow/rules/docs vers `template/`.
- Vérifier le rendu Copier via dogfood drift.

### Blockers
- aucun

### Status
DONE
Source session : automation veille-techno

## 2026-05-12 10:35 — validation
- Validation : `check-feature-docs --strict workflow/subagent-contract` PASS, `check-shims` PASS, `check-features` PASS, `check-dogfood-drift` PASS, `tests/smoke-test.sh` PASS.
- Décision : feature en `review`, aucun blocker.

## 2026-07-03 — done
- Intent : clôturer le contrat subagents multi-agent après revalidation du wording et des checks structurels.
- Fichiers/surfaces : `.docs/features/workflow/subagent-contract.md`, `.docs/features/workflow/subagent-contract.worklog.md`.
- Décision : statut `done`; le contrat reste on-demand et ne gonfle pas Pack A.
- Validation : `bash .ai/scripts/check-feature-docs.sh --strict workflow/subagent-contract`; `bash .ai/scripts/check-shims.sh`; `bash .ai/scripts/check-features.sh --no-write`; `bash .ai/scripts/measure-context-size.sh`; `bash tests/smoke-test.sh`.
- Next : aucune action immédiate.

## 2026-09-12 — C5 : briefing et relecture après délégation

- Origine : item C5 du registre `.docs/pilots/2026-09-12-cout-execution-agents.md`. Le contrat encadrait la sortie d'un subagent mais pas son entrée.
- Mesure qui fonde la règle (exécutée dans la session, jq/awk sur les transcripts) : 36 briefings de délégation pèsent 147 625 caractères écrits pour 39 636 caractères de résultats rendus, soit **3,7:1** — le briefing est produit en sortie par le modèle le plus cher de la chaîne, puis relu à chaque appel suivant du coordinateur.
- Édits runtime : `.ai/workflows/subagent-contract.md` — section « Briefing » insérée avant « Rôles » (pointeurs plutôt que contexte recopié, pas d'extrait déjà lisible depuis un chemin cité, missions voisines groupées parce que chaque agent recharge son contexte de départ) ; section « Relecture après délégation » insérée avant « Cross-scope » (le coordinateur ne relit pas le write-set d'un délégué pour contrôler son travail ; il relit sur preuve manquante, check rouge, ou édition propre). 85 → 104 lignes.
- Miroir template : `template/.ai/workflows/subagent-contract.md.jinja`, même patch.
- Écarté et tracé : un plafond chiffré de briefing — la bonne taille dépend de la mission, et un plafond pousserait à découper en plusieurs agents, ce que la règle de groupement décourage précisément.
- Contrôles exécutés depuis la racine, codes capturés séparément (tous 0) : `check-shims.sh`, `check-dogfood-drift.sh`, `check-ai-references.sh`.
- Fiche laissée en `done` (patron du 2026-08-08 sur `workflow/evidence-discipline`) : le lot est livré et vérifié, seule la preuve live reste, notée au `resume_hint`.

## 2026-09-23 — Réouverture

- Raison : le contrat gagne une obligation normative nouvelle, l'identité visible des agents (demande utilisateur : savoir qui parle et qui répond), et sa preuve en conversation Claude/Codex n'existe pas encore. Constat de la revue croisée Codex (passe 2), vérifié contre `.ai/workflows/feature-update.md` § « Réouverture d'une fiche `done` ».
- Écart tracé : le lot du 2026-09-12 avait laissé la fiche en `done` avec une preuve live en attente (patron du 2026-08-08). Arbitrage : la procédure de réouverture prévaut ici, avec accord explicite de l'utilisateur, parce qu'il s'agit d'un comportement nouveau et non d'un complément de preuve.
- Livré : section « Identité des agents » du contrat (distribution emoji et poste, numérotation, libellé de lancement selon l'outil, ligne `Agent:` en tête de sortie, préfixe des passages rapportés) + miroir template ; sections Comportement attendu, Contrats et Validation de la fiche.
- Contrôles : `check-shims.sh`, `check-dogfood-drift.sh`, `check-feature-docs.sh --strict workflow/subagent-contract`, miroir identique.
- Fermeture : après consignation d'une délégation observée dans Claude et dans Codex.

## 2026-09-24 — tri des retours et identité enrichie

- Origine : l'utilisateur partage le système de « scouting » d'agents d'un ami (capture d'écran) ; proposition d'adaptation faite en session, revue en session (Fable 5.1), corrigée, puis validée (« go »).
- Livré dans `.ai/workflows/subagent-contract.md` (+ miroir template) : section « Retour et tri » (retour au fil de l'eau avec le nombre d'agents restants ; verdict ✅ suffisant / 🔁 à continuer / ⛔ bloqué par retour, en une ligne, sans résumé ; action sujet par sujet ; continuer l'agent existant avant d'en relancer un) ; identité « <emoji> <poste> (<sujet>, <modèle>, <niveau>) », le sujet remplaçant le numéro ; forme courte après le premier retour ; ligne `Agent:` du contrat de sortie alignée.
- Rendu aligné : `.ai/agent/response-style.md` § Transparence, puce « Délégations » (+ miroir).
- Écarté à la revue : reconnaissance à plusieurs agents imposée (contredit « 0 ou 1 par défaut ») ; deux emojis par identité ; blocage de toute action jusqu'au dernier ✅ ; préfixe 💭 sur chaque remarque du coordinateur ; « relancer » de zéro par défaut (recharge tout le contexte).
- Hypothèses à vérifier : côté Codex, notification de fin d'agent et possibilité de continuer un agent ouvert.

## 2026-09-24 — précisions après revue croisée (Codex, go avec réserves)

- Constats vérifiés en session et corrigés : identité contradictoire (modèle et niveau obligatoires dans le format de sortie mais facultatifs dans la règle ; briefing resté à « emoji et poste ») ; consigne de reprise limitée à l'identité ; nom technique non défini pour un sujet accentué ou en deux mots. Ajouts de la relecture en session : le verdict du coordinateur prime sur la ligne `RESULT:` de l'agent ; fermeture d'un agent seulement après son ✅ (ligne « Limites de fanout »).
- Écarté : « date de mise à jour restée au 2026-09-23 » — elle était déjà au 2026-09-24.
- Règle d'arrêt reconduite : pas de nouvelle passe Codex pour ces précisions de texte ; contrôles relancés en session.
- Reste ouvert : preuve en conversation Claude et Codex, dont la notification de fin et la continuation d'un agent ouvert côté Codex.

## 2026-11-06 — reprise d'agent et chantier en plusieurs lots

- Intention : corriger à la source la surconsommation d'une migration réelle en quatre lots (environ 3,2 millions de jetons rapportés pour les agents de code, 21 revues adverses), sans perdre de contrôle qualité. Diagnostic cause par cause dans `.docs/pilots/2026-11-06-cout-chantier-multi-lots.md`.
- Surfaces : `.ai/workflows/subagent-contract.md` (+ miroir template) : « Continuer avant de relancer » remplacé par « Reprendre ou relancer un agent », nouvelle section « Chantier en plusieurs lots », limite de fanout sur les besoins partagés ; `.ai/rules/workflow.md` (+ miroir) : deux rappels.
- Fiche reprise plutôt que créée : B0 (`.ai/guardrails.md`) gèle les nouvelles fiches `workflow/*`.
- HANDOFF `workflow` → `core` (revue de vérification dans `adverse-review.sh`, contrat du relecteur, skill `aic-review`) et vers bob-cadrage (règle « même session pour les correctifs » du skill de migration) : consignés dans le pilot, rien de modifié hors scope.
- Revue croisée Codex (`gpt-6-astra`, `high`, niveau `risky`) : go avec réserves, preuve `review/2026-11-06-a2d3a13e.md`. Trois constats corrigés : la revue bornée garde le moyen exigé par le niveau (débat `risky` quand il est disponible) et ne borne que le nombre de revues et de rondes ; le handoff M7 n'autorise plus à taire un bloquant prouvé manqué au premier passage ; le rappel de `rules/workflow.md` et la fiche reprennent la distinction « complément de mission » / « autre étape après DONE ». Une seule nouvelle revue sur le delta corrigé, conformément à la règle livrée.
- Seconde revue croisée Codex : go avec réserves, preuve `review/2026-11-06-90688643.md`. Livré sans troisième revue, comme le prévoit la règle « Revue bornée ». À vérifier avant merge :
  - [x] « Revue bornée » ouvre une ronde après tout `blocked`, alors qu'un débat `blocked` est un arrêt humain dans `aic-dev` (`.ai/workflows/dev.md`, étape 6) : distinguer le verdict d'une revue adverse des états du débat.
  - [x] La fiche (« Comportement attendu ») parle encore d'« une revue adverse » par lot : écrire « une revue au moyen qu'exige son niveau ».
- PR ouverte : https://github.com/qhuy/ai_context/pull/21 (fusion à décider par le mainteneur).
- 2026-11-06 — Réserves de la seconde revue corrigées à la demande du mainteneur : « Revue bornée » distingue désormais la revue adverse (`blocked` ⇒ une ronde, puis arrêt humain au second) du débat (seul un renvoi du juge ouvre la ronde ; `blocked` ou demande de décision humaine ⇒ arrêt humain), conformément à `dev.md` étapes 5 et 6 ; la fiche parle d'une revue au moyen qu'exige le niveau.
- Relecture Codex de cette correction (`review/2026-11-06-38fd472c.md`, go avec réserves) : la formule « toute autre issue » supprimait le repli sur l'agent restant quand un fournisseur tombe pendant un débat (`dev.md` étape 6). Repli rétabli explicitement ; arrêt humain seulement sans agent restant.
- Relecture suivante (`review/2026-11-06-6625e3ad.md`, go avec réserves) : la paraphrase des issues du débat omettait la ronde après contrôle de livraison ou régression tardive (`dev-annexe.md`, « Ronde de correction »). Troisième constat de la même famille (paraphrase des règles d'`aic-dev` qui s'en écarte) : cause commune traitée en remplaçant la paraphrase par un renvoi direct aux parcours d'`aic-dev`. Espaces finaux signalés dans les en-têtes de preuve (`base:` et `head:` vides en mode `--staged`) : produits par `adverse-review.sh`, scope `core`, non corrigés ici.
- Dernière relecture (`review/2026-11-06-e757deee.md`, go avec réserves) : parcours de revue jugé cohérent avec les procédures référencées ; seule réserve, les espaces finaux des en-têtes de preuve produits par `adverse-review.sh` (scope `core`, laissés tels quels).

- 2026-11-24 — Surface traversée par `workflow/aic-dev-chantier-autonome` (lot 6) : « Chantier en plusieurs lots »
  gagne une puce « Option de chantier autonome » (le `go` du coordinateur est le lancement du chantier, la revue
  bornée devient la boucle sans plafond, un retour ⛔ suit le classement de `.ai/workflows/dev-chantier.md`) et
  « Cross-scope » un paragraphe (ordre des lots ou lot complémentaire pour un périmètre annoncé, blocage
  ailleurs). Option éteinte, règles inchangées ; cette fiche n'évolue pas.

- 2026-12-02 — Plafond d'historique (environ 250 000 jetons), modèle fixé au lancement d'une session séparée, retour de lot recopiant les lignes de verdict, note de session séparée ouverte par le verdict. `.ai/workflows/subagent-contract.md` et miroir identiques. Mesures : session bob-cadrage `038f7538` (2026-12-02), voir la fiche et le registre du pilote.

- 2026-12-02 — Relais complet par le coordinateur dans « Sessions séparées » (demande de Huy du 2026-12-02) ; réserve 1 de la relecture Codex : l'entrée d'historique distingue revue adverse et débat ; réserve 3 : extrait chiffré sans texte et commandes de recalcul dans `.docs/pilots/2026-12-02-extrait-mesure-delegation.md`, option A validée par Huy (pas d'extension de `usage-report.sh`, qui appartient à `product/agent-efficacy-benchmark` et `core/dogfood-runtime-sync`).

- 2026-12-09 — Renvoi vers le registre `.docs/pilots/2026-09-12-cout-execution-agents.md` précisé dans `.ai/workflows/subagent-contract.md` et sa copie du modèle : le registre vit dans le dépôt source du gabarit ai_context et n'existe pas dans un projet généré. Cause et défauts semblables : journal de `workflow/agent-behavior`, entrée du 2026-12-09.

## 2026-12-28 — contrat raccourci, lots en annexe

- Plan 3.1, module 5. Textes exigés par `test-aic-dev-workflow-contract.sh` pour les lots : inchangés, cherchés dans `subagent-lots.md`. Renvois de `dev-annexe.md` et de la règle workflow mis à jour.
- Chaque règle garde son sort du plan validé le 2026-12-27.
