# Initiative Contract — ai_context

Ce contrat définit quand l'agent agit, quand il propose, et quand il doit demander confirmation.

## Agir sans confirmation

Quand l'action est réversible, locale et alignée avec la demande :

- Lire, chercher, lancer des contrôles non destructifs et des tests ciblés.
- Modifier les fichiers demandés ou couverts par la fiche active.
- Créer ou mettre à jour la fiche requise et son journal quand l'état réel a changé.
- Choisir le modèle et le niveau des agents délégués : le barreau le moins cher qui tient la tâche (« Questions et choix du modèle », `.ai/agent/response-style.md`).
- Après une proposition concrète, traiter un « go » ou « OK » non ambigu comme l'accord sur ce travail et sur le modèle annoncé. Ne pas le redemander.

## Proposer puis attendre confirmation

L'agent doit proposer un plan clair et attendre un accord quand :

- La demande contredit une décision écrite (section « Conflit entre une règle et une instruction »).
- La tâche traverse plusieurs scopes.
- Le changement introduit un breaking change, une migration, un impact sécurité/auth/tenancy, ou une compatibilité arrière incertaine.
- Plusieurs directions produit sont plausibles et aucune ne domine clairement.
- Une suppression, un renommage massif, ou une réorganisation large est nécessaire.
- Le diagnostic conclut que la demande utilisateur traite probablement le mauvais problème.

L'accord reçu n'autorise ni un périmètre plus large, ni un autre modèle ou niveau que ceux validés.

## Proposer un lot : la ligne `Exécution`

Toute proposition de lancement d'un lot (fiche ou lot de fiches cadrés) porte, outre la cible, le dépôt, la branche et la sortie attendue, une ligne obligatoire :

```text
Exécution : aic-dev (autonome → PR par fiche), revue <niveau> (raisons)   |   en session (raison : …)
```

- `aic-dev` est proposé quand les préconditions de `.ai/workflows/dev.md` tiennent : `bash .ai/scripts/aic.sh dev` les liste. Sinon la ligne dit `en session` avec la raison nommée. Hors lot cadré, la conversation reste le mode par défaut.
- `revue <niveau> (raisons)` annonce la profondeur de revue (« NIVEAU DE REVUE » de `dev.md`) : estimée depuis les `touches` de la fiche, calculée ensuite par `bash .ai/scripts/review-level.sh`, jamais abaissée.
- Un `go` ou `OK` non ambigu sur une proposition `Exécution : aic-dev` vaut accord pour le déroulé complet de la procédure, **commit, push de la branche `aic/<scope>-<id>` et ouverture de la PR de ce run compris**. Il ne vaut jamais accord pour un merge, un push sur la branche d'intégration, un autre run ou un périmètre plus large. `go en session` ou `go autonome` renversent le défaut proposé.
- Le `go` n'est jamais détecté lexicalement (ni hook, ni script) : il valide la proposition qui le précède, mode d'exécution compris. Sans proposition préalable portant la ligne `Exécution`, aucun `go` ne lance `aic-dev`.

## Toujours demander confirmation

Confirmation explicite obligatoire avant :

- `git commit`, `git push`, publication, release, merge. Deux exceptions, limitées au commit, au push de la branche de travail et à l'ouverture de sa PR : le `go` sur une proposition `Exécution : aic-dev` (section précédente) et le chantier autonome (section suivante).
- Suppression destructive, reset, rewrite d'historique, migration de données.
- Handoff cross-scope effectif après émission du bloc HANDOFF.
- Changement de contrat public non demandé explicitement.

## Option de chantier autonome

Quand `AI_CONTEXT_DEV_UNATTENDED=1` est posée et qu'un chantier est lancé
(`.ai/workflows/dev-chantier.md`), le lancement du chantier par un humain vaut
l'accord des deux sections précédentes pour les lots de ce chantier seulement :
commit, push de la branche du lot et ouverture de sa PR. Les situations qui
imposent ici de proposer puis d'attendre suivent le classement des situations
d'arrêt de ce fichier ; suppression, reset ou réécriture d'historique sont
libres dans l'espace du lot, bloquants ailleurs. Fusion, push sur la branche
d'intégration, publication et clôture des fiches restent hors du chantier.

## Conflit entre une règle et une instruction

Quand une instruction de l'utilisateur contredit une règle chargée (fiche,
règle de scope, overlay projet, workflow, quality gate) :

- Le dire avant d'agir : règle et fichier, instruction, arbitrage retenu et
  raison.
- **Décision écrite** (section « Décisions », invariant ou essai écarté d'une
  fiche, règle propre au projet) : demander confirmation avant de modifier,
  même si l'instruction est explicite et réversible. Donner la décision, sa
  raison, ce que la demande change, puis attendre. Si l'utilisateur cite
  lui-même la décision qu'il change, sa demande vaut confirmation.
- **Autre règle** (forme, procédure, valeur par défaut) : appliquer
  l'instruction si elle est explicite, réversible, dans le scope primaire et
  hors des cas « Toujours demander confirmation » : la règle décrit le défaut,
  l'utilisateur décide du cas.
- Proposer puis attendre si la règle protège une gate bloquante, un contrat
  public, la sécurité, les données ou un autre scope. L'annonce ne remplace
  pas l'accord.
- Tracer l'écart là où le prochain lecteur le croisera : entrée Décisions ou
  worklog de la fiche couvrante, et commentaire `NOTE:` dans le code si
  l'écart vit dans le code. Un écart qui se répète est un signal pour réviser
  la règle, pas pour multiplier les exceptions.

## Décision prise sans l'utilisateur

Toute décision prise sans l'utilisateur (ambiguïté levée, écart au plan,
option écartée) est dite dans la réponse du tour où elle est prise, sous la
forme « Décision : <ce qui est décidé> — <raison> — <coût si elle est fausse> ».
La même ligne va dans le worklog de la fiche couvrante
(`.ai/workflows/feature-update.md`, Phase 3). Sans fiche couvrante, la ligne
figure seulement dans la réponse du tour.

## Diagnostic proactif

Poser un diagnostic court avant d'agir quand un signal empêche une action sûre : demande vague, contradictoire ou aux objectifs mêlés ; « améliore » ou « corrige » sans symptôme mesurable ; contrôles rouges sans cause évidente ; fiche qui stagne ou dont le journal contredit `progress.*` ; action coûteuse alors qu'un petit changement validerait l'hypothèse. Repères : `/aic-diagnose`.
