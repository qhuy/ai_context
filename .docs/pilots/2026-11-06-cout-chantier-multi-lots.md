---
pilot_id: "2026-11-06-cout-chantier-multi-lots"
status: "active"
source: "Constat transmis le 2026-11-06 par la session de coordination : migration Bob v2 → Bob v3 du sous-menu « Placement / Produit > Produits » (dépôt ticketing.apps, coordonnée depuis bob-cadrage avec le skill bobv3-migrate-feature). Demande du mainteneur : corriger la cause à la source, dans ai_context."
scope_primary: "workflow"
created_at: "2026-11-06"
updated_at: "2026-11-06"
active_item: "M1 à M6 livrés dans subagent-contract ; M7 en handoff core ; B1 en handoff bob-cadrage"
active_question: "Sur le prochain chantier en plusieurs lots, mesurer avec `aic usage-claude` le nombre de revues par lot, les reprises d'agent et la consommation des agents de code, pour confirmer ou corriger les estimations ci-dessous."
next_hint: "Les règles vivent dans `.ai/workflows/subagent-contract.md`, section « Chantier en plusieurs lots » et « Reprendre ou relancer un agent ». Rien ne prend effet côté Bob v3 tant que le skill bobv3-migrate-feature garde sa règle « les correctifs sont faits par la même session d'implémentation » (handoff B1)."
---

# Pilot 2026-11-06-cout-chantier-multi-lots — Coût d'un chantier en plusieurs lots

## Intention

Une migration réelle en quatre lots parallèles a consommé environ 3,2 millions de
jetons rien que pour ses quatre agents de code, et 21 revues adverses. Le but est
qu'un chantier de ce type coûte nettement moins cher sans perdre de contrôle
qualité, en corrigeant les règles du template plutôt que le seul skill consommateur.

Ce pilot complète `2026-09-12-cout-execution-agents` : celui-ci mesurait le coût
d'une délégation isolée (briefing, contexte de départ, réglages) ; celui-là porte
sur ce qui se passe **entre** les délégations d'un chantier long (reprises,
boucles de revue, lots parallèles, travail mécanique du coordinateur).

## Constat d'entrée (rapporté, non re-mesuré ici)

Source : message de la session de coordination du 2026-11-06. Les chiffres sont
ceux que les agents ont eux-mêmes rapportés ; ils n'ont pas été recalculés dans
ce dépôt.

- Cinq sous-agents Sonnet, niveau `high` : quatre codent une page chacun en
  parallèle dans des worktrees séparés, un joue des scénarios navigateur.
- Consommation rapportée des quatre agents de code : environ 670 k, 850 k, 900 k
  et 820 k jetons. **À vérifier** : ces totaux incluent très probablement les
  lectures de cache, qui pèsent environ 98 % des entrées d'un délégué
  (registre du 2026-09-12, tableau « subagent »). Ils mesurent donc surtout la
  taille du contexte relu à chaque appel, multipliée par le nombre d'appels.
- Chaque correction de revue est renvoyée au **même** agent (règle du skill de
  migration), dont le contexte grossit à chaque reprise.
- 21 revues adverses croisées ; le lot L1 en a eu 6 avant « go avec réserves ».
  Les constats reviennent souvent dans la même famille (brouillon d'éditeur
  persisté par onglet : réponse tardive, remontage de page, envoi en double).
  La cause commune n'est extraite en capacité partagée qu'après plusieurs tours ;
  entre-temps les autres lots ont recopié le mécanisme, ce que la règle de
  réutilisation signale alors en bloquant.
- Le coordinateur, sur le modèle le plus cher, fait lui-même les fusions et
  conflits, les gates, la lecture des revues, la recette API et SQL, les
  checkpoints et les PR. Son contexte devient très long et doit être rechargé.
- Les agents ne lancent que des tests ciblés ; la suite complète, lancée plus
  tard, rattrape plusieurs oublis (test global de résolution des traductions),
  ce qui coûte un cycle de plus à chaque fois.
- Aucune session séparée n'est utilisée.

## Diagnostic, cause par cause

Pour chaque cause : la règle existait-elle, et pourquoi n'a-t-elle pas agi ?

### D1 — Reprises successives du même agent

**Règle existante, et elle poussait dans le mauvais sens.** Le contrat de
délégation disait « Continuer avant de relancer » sans aucune limite
(`.ai/workflows/subagent-contract.md`, section « Retour et tri », avant ce
changement), et la fiche `workflow/subagent-contract` le répétait dans son
comportement attendu. La raison donnée (« il garde ce qu'il a déjà lu ») est
juste pour une relance courte, juste après le retour. Elle devient fausse pour
un agent qui a fini son lot : chaque appel suivant relit tout son historique,
et l'attente d'une revue (borne par défaut de 420 secondes dans
`adverse-review.sh`) dépasse probablement la durée de vie du cache, ce qui fait
repayer cet historique au prix fort (**Hypothèse** sur la durée de vie du cache,
à vérifier par la mesure). Le skill de migration imposait en plus la même
session pour les correctifs ; la règle du template ne le contredisait pas.

### D2 — Revues adverses en série

**Règle existante, mais dans une couche que le chantier n'a pas traversée.**
`aic-dev` borne déjà la boucle : `go` ou `go avec réserves` continue, une seule
ronde de correction, un second `blocked` rend la main à l'humain
(`.ai/workflows/dev.md`, étape 5, et `dev-annexe.md`, « Ronde de correction »).
Le chantier appelait `adverse-review.sh` directement depuis le skill de
migration, sans passer par `aic-dev`. Hors `aic-dev`, rien ne bornait la série :
`aic-review` et la quality gate exigent une revue liée à l'empreinte exacte du
delta (`check-review-evidence.sh`), donc chaque correction appelle une revue
complète neuve. Un relecteur qui relit tout repart de zéro et trouve de
nouveaux constats à chaque lecture ; le prompt de `adverse-review.sh` ne
connaît pas la revue précédente.

### D3 — Même famille de constats qui revient

**Absente.** Aucune règle ne demande de reconnaître qu'un constat appartient à
une famille déjà vue et d'en traiter la cause commune. La règle de réutilisation
(`.ai/rules/utility-reuse.md`) n'agit qu'au moment de la revue, une fois les
copies écrites.

### D4 — Lots parallèles qui recopient le même mécanisme

**Partiellement couverte.** La section « Lot » d'`aic-dev` exige des write-sets
disjoints et l'ordre « contrat d'abord » (`dev-annexe.md`, « Lot »). Elle ne dit
rien d'une capacité dont plusieurs lots ont besoin sans qu'elle soit encore
écrite : les fichiers étaient disjoints, le besoin ne l'était pas.

### D5 — Coordinateur cher qui fait le travail mécanique

**Règle existante, introuvable au bon moment.** La frontière de délégation
(`.ai/agent/response-style.md`) dit bien qu'une session sur un modèle cher ne
justifie pas d'y faire tout le travail. Mais elle se lit « avant toute tâche »
et « avant une clôture significative » : dans un chantier long, la décision se
prend au premier message, puis les étapes mécaniques (fusion, gate, recette,
PR) arrivent une à une sans nouvelle évaluation. Le contrat de délégation, lu au
moment de déléguer, ne disait rien du rôle du coordinateur entre deux
délégations.

### D6 — Tests ciblés seulement chez les agents

**Absente côté agent.** `aic-ship` demande les tests ciblés (étape 3) et la
suite complète passe par `check-baseline-regression.sh` à la gate. Le contrat
de sortie d'un worker demande « checks lancés ou non lancés » sans exiger la
suite complète. Or celle-ci coûte du temps, pas des jetons : le script rend une
seule ligne (`BASELINE: ok|preexisting|regression|…`).

### D7 — Aucune session séparée

**Pas une cause en soi.** Une session séparée consomme autant qu'un sous-agent
pour le même travail. Son intérêt est ailleurs : ses allers-retours ne passent
pas par le coordinateur, et l'humain peut la piloter. Le même gain s'obtient
avec un sous-agent si le lot porte sa propre boucle et ne rend qu'un retour
court (voir M1). Les sessions séparées n'existent que dans certains outils
(application Claude) ; le contrat reste valable pour Claude et Codex.

## Carte des sujets

| ID | Sujet | Statut | Scope probable | Route | Preuve attendue |
|---|---|---|---|---|---|
| M1 | Le lot porte sa boucle (code, tests, suite complète, revue, une ronde, PR prête) et rend un retour court ; le coordinateur arbitre | review | workflow | fix (`subagent-contract`) | retours de lot de quelques lignes sur le prochain chantier |
| M2 | Reprendre ou relancer : agent neuf avec brief court après un retour DONE, après deux reprises ou après une longue attente | review | workflow | fix (`subagent-contract`) | aucune correction de revue renvoyée à l'agent d'implémentation |
| M3 | Boucle de revue bornée hors `aic-dev` : une revue par lot au moyen qu'exige son niveau, `go avec réserves` livre, une ronde, second `blocked` à l'humain | review | workflow | fix (`subagent-contract`) | revues par lot ≤ 2 sur le prochain chantier |
| M4 | Famille de constats récurrente ⇒ cause commune extraite une fois, lots en cours prévenus | review | workflow | fix (`subagent-contract`) | aucune copie du même mécanisme signalée par utility-reuse |
| M5 | Lot de tête avant le parallèle quand plusieurs lots partagent un besoin | review | workflow | fix (`subagent-contract`, `aic-dev-skill`) | capacités partagées extraites avant le lancement parallèle |
| M6 | Suite complète lancée par le worker avant DONE, retour sur une ligne | review | workflow | fix (`subagent-contract`) | aucun cycle rouvert par la suite complète au moment de l'intégration |
| M7 | Revue de vérification : le relecteur reçoit la revue précédente, vérifie ses constats et range les nouveaux par famille | handoff | core (`aic-review-adverse-ai`) | handoff | option dans `adverse-review.sh`, test unitaire, prompt borné |
| B1 | Retirer « les correctifs sont faits par la même session d'implémentation » du skill bobv3-migrate-feature | handoff | hors ai_context | handoff bob-cadrage | skill aligné sur M2 et M3 |

## Ce qui a été écarté, et pourquoi

- **Un seuil chiffré de taille de contexte pour relancer un agent.** Les outils
  n'affichent pas tous la taille du contexte d'un agent, et les totaux rapportés
  mélangent lectures de cache et écritures. Le seuil retenu est observable sans
  outil : retour DONE, nombre de reprises, attente longue. Un seuil en jetons
  pourra s'ajouter après mesure.
- **Une seule revue par lot, sans exception.** Elle laisserait passer une
  correction de bloquant non relue. La règle garde une seconde revue après une
  ronde, et s'arrête là.
- **Confier aussi la résolution des conflits de fusion à un agent léger.** Un
  conflit entre deux lots est souvent un choix de conception : il reste au
  coordinateur. Seule la fusion sans conflit et l'application d'une résolution
  décidée sont déléguées.
- **Imposer les sessions séparées.** Le gain vient du retour court, pas du type
  d'outil (D7). Elles restent une option quand l'humain veut piloter un lot.
- **Interdire le parallélisme.** Les lots disjoints gagnent du temps ; le
  problème venait du besoin partagé non extrait (D4), traité par le lot de tête.
- **Un « test global léger » propre au template.** Le template ne connaît pas
  les tests du projet ; il réutilise la suite complète déjà configurée
  (`quality.full_test_cmd`) au lieu d'ajouter une seconde clé.

## Estimation de l'économie

**Hypothèse — non mesurée.** Elle se confirmera avec `aic usage-claude` sur le
prochain chantier comparable (consommation par agent, nombre de revues, nombre
de reprises).

| Levier | Effet attendu sur un chantier comme celui-ci |
|---|---|
| M2 (agent neuf au lieu de reprises) | les agents de code passent d'environ 700–900 k à environ 300–500 k jetons chacun, soit 40 à 55 % de moins sur environ 3,2 M |
| M3 + M4 (revues bornées, cause commune) | de 21 revues à environ 8 à 10 (une ou deux par lot) ; chaque revue évitée économise aussi la ronde de correction qu'elle aurait déclenchée |
| M5 (lot de tête) | supprime les copies du même mécanisme et les revues bloquantes qu'elles déclenchent dans les autres lots |
| M6 (suite complète par l'agent) | supprime le cycle « intégration rouge, retour à l'agent » ; coût en jetons quasi nul, coût en temps de la suite |
| M1 (coordinateur qui arbitre) | contexte du coordinateur plusieurs fois plus court ; évite le rechargement complet observé |

Ordre de grandeur global : **environ 40 à 60 % de jetons en moins** sur
l'ensemble du chantier, à contrôle qualité égal (même gate, même preuve de revue
liée à l'empreinte exacte, même arrêt humain sur un second `blocked`).

## Question active

Contexte affiché :

- M7 (revue de vérification dans `adverse-review.sh`) est le levier le plus fort
  sur D2 mais touche le scope `core` ; il est transmis par handoff.
- B1 doit être appliqué dans bob-cadrage pour que M2 et M3 prennent effet sur
  les migrations Bob v3.

Question à traiter maintenant :

- Ouvrir M7 dans une tâche du scope `core` maintenant, ou attendre la mesure du
  prochain chantier ?

## Décisions actées

| Date | Item | Décision | Raison | Suite |
|---|---|---|---|---|
| 2026-11-06 | fiche | Reprendre `workflow/subagent-contract` au lieu de créer une fiche | B0 (`.ai/guardrails.md`) gèle les nouvelles fiches `workflow/*` ; la règle fautive (D1) vit dans ce contrat | Décision tracée dans la fiche |
| 2026-11-06 | M1–M6 | Nouvelle section « Chantier en plusieurs lots » et règle « Reprendre ou relancer » dans le contrat de délégation | Le contrat est lu au moment de déléguer, donc au bon moment pour chaque étape du chantier (D5) | Miroir template, rappel dans `rules/workflow.md`, `response-style.md` et l'annexe `aic-dev` |
| 2026-11-06 | M7 | Transmis au scope `core` | `adverse-review.sh` et le contrat de relecteur appartiennent à `core/aic-review-adverse-ai` et `core/aic-review-application-skill` | Handoff ci-dessous |
| 2026-11-06 | B1 | Transmis à bob-cadrage | Le skill de migration contredit M2 ; ai_context ne modifie pas les dépôts consommateurs | Note dans le dossier partagé de la session de coordination |

## Handoffs

```text
HANDOFF
  from_scope: workflow
  to_scope: core
  status: prêt
  files_touched: []
  pending:
    - adverse-review.sh : option qui reçoit la preuve de revue précédente ; le prompt demande de vérifier chaque constat précédent (levé ou non), de signaler tout nouveau constat bloquant prouvé en le classant (introduit par la correction, révélé par elle, ou manqué au premier passage), et de rattacher chaque constat à une famille (« famille récurrente : … ») ; l'en-tête de preuve garde l'empreinte exacte du delta complet
    - .ai/review/application-review.md, section « Reviewer adverse » : rappeler la boucle bornée (une revue, une ronde, arrêt humain) pour tout appelant
    - .claude/skills/aic-review/workflow.md et .agents/skills/aic-review/workflow.md : même rappel
    - test unitaire tests/unit/test-adverse-review.sh et miroir template
  risks:
    - niveau de revue « risky » attendu (script de revue)
    - la revue de vérification ne doit jamais abaisser le niveau exigé, réutiliser une preuve d'un autre delta, ni taire un bloquant prouvé manqué au premier passage

HANDOFF
  from_scope: workflow (ai_context)
  to_scope: bob-cadrage (skill bobv3-migrate-feature, references/modes.md)
  status: prêt
  files_touched: []
  pending:
    - remplacer « les correctifs sont faits par la même session d'implémentation » par la règle « Reprendre ou relancer un agent » d'ai_context
    - faire porter à chaque lot sa propre boucle et un retour court (section « Chantier en plusieurs lots »)
    - lot de tête avant le parallèle quand plusieurs pages partagent un mécanisme (brouillon persisté par onglet)
  risks:
    - ne pas toucher à la migration en cours
```

## Suivi d'exécution

| Item | Action liée | Owner | Statut | Validation |
|---|---|---|---|---|
| M1–M6 | Contrat de délégation et rappels | workflow/subagent-contract | review | quality gate du dépôt ; preuve live sur le prochain chantier |
| M7 | Revue de vérification | core/aic-review-adverse-ai | handoff | à ouvrir |
| B1 | Skill de migration | bob-cadrage | handoff | à appliquer côté consommateur |

## Validation de clôture

- M1 à M6 observés sur un chantier réel en plusieurs lots, avec la mesure
  `aic usage-claude` avant/après.
- M7 livré ou explicitement abandonné dans le scope `core`.
- B1 appliqué ou refusé côté bob-cadrage.

## Next hint

Sur le prochain chantier en plusieurs lots, relever par lot : nombre de revues,
nombre de reprises d'agent, consommation de chaque agent de code
(`aic usage-claude`), cycles rouverts par la suite complète. Comparer aux
chiffres d'entrée de ce pilot et corriger l'estimation.
