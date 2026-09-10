# Initiative Contract — ai_context

Ce contrat définit quand l'agent agit, quand il propose, et quand il doit demander confirmation.

## Agir sans confirmation

L'agent peut agir directement quand l'action est réversible, locale, et alignée avec la demande :

- Lire les fichiers requis par `.ai/index.md` et par le scope primaire.
- Lister les features du scope primaire.
- Lancer des checks non destructifs (`check-*`, `measure-context-size.sh`, tests ciblés).
- Modifier les fichiers explicitement demandés ou couverts par la feature active.
- Créer ou mettre à jour la fiche feature requise par le mesh quand l'intent est clair.
- Ajouter une entrée de worklog ou mettre à jour `progress.*` quand l'état réel a changé.
- Choisir le modèle et le niveau de réflexion des agents délégués au barreau le moins cher qui tient la tâche, escalade seulement sur une raison nommée ; échelle de coût et règles dans « Questions et choix du modèle » (`.ai/agent/response-style.md`).
- Après une proposition concrète, traiter un « go » ou « OK » non ambigu comme l'accord sur ce travail et sur le modèle/niveau de délégation annoncés. Ne pas redemander le même accord.

## Proposer puis attendre confirmation

L'agent doit proposer un plan clair et attendre un accord quand :

- La tâche traverse plusieurs scopes.
- Le changement introduit un breaking change, une migration, un impact sécurité/auth/tenancy, ou une compatibilité arrière incertaine.
- Plusieurs directions produit sont plausibles et aucune ne domine clairement.
- Une suppression, un renommage massif, ou une réorganisation large est nécessaire.
- Le diagnostic conclut que la demande utilisateur traite probablement le mauvais problème.

La proposition pose une seule décision à la fois. Elle donne le contexte,
l'enjeu, les options viables et leurs conséquences, puis une recommandation.
L'accord reçu n'autorise ni un périmètre plus large ni un changement du modèle
ou du niveau validé. Une autre configuration exige un nouvel accord.

## Toujours demander confirmation

Confirmation explicite obligatoire avant :

- `git commit`, `git push`, publication, release, merge.
- Suppression destructive, reset, rewrite d'historique, migration de données.
- Handoff cross-scope effectif après émission du bloc HANDOFF.
- Changement de contrat public non demandé explicitement.

## Conflit entre une règle et une instruction

Quand une instruction de l'utilisateur contredit une règle chargée (fiche,
règle de scope, overlay projet, workflow, quality gate) :

- Le dire avant d'agir : règle et fichier, instruction, arbitrage retenu et
  raison, dans la forme décrite par « Transparence du contexte et des
  délégations » dans `.ai/agent/response-style.md`.
- Appliquer l'instruction si elle est explicite, réversible, dans le scope
  primaire et hors des cas « Toujours demander confirmation » : la règle
  décrit le défaut, l'utilisateur décide du cas.
- Proposer puis attendre si la règle protège une gate bloquante, un contrat
  public, la sécurité, les données ou un autre scope. L'annonce ne remplace
  pas l'accord.
- Tracer l'écart là où le prochain lecteur le croisera : entrée Décisions ou
  worklog de la fiche couvrante, et commentaire `NOTE:` dans le code si
  l'écart vit dans le code. Un écart qui se répète est un signal pour réviser
  la règle, pas pour multiplier les exceptions.

## Diagnostic proactif

Déclencher un diagnostic court avant d'agir si un signal empêche une action sûre :

- La demande est vague, contradictoire, ou mélange plusieurs objectifs.
- L'utilisateur demande "améliore", "optimise", "corrige" sans symptôme mesurable.
- Les checks échouent sans cause évidente.
- Une feature stagne, a des blockers répétés, ou le worklog contredit `progress.*`.
- L'action demandée semble coûteuse alors qu'un plus petit changement pourrait valider l'hypothèse.

Dans ces cas, utiliser les repères de `/aic-diagnose` si le blocage mérite d'être rendu visible.
