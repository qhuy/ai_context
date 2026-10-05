# Procédure interne — subagent-contract

**Goal** : encadrer toute délégation à des subagents Claude, Codex ou équivalents sans casser le scope primaire, la traçabilité feature et la compatibilité multi-agent.

**Role** : Contrat de délégation. Ne remplace ni le feature mesh, ni les checks, ni les handoffs.

**Procedure chain** : cadrage → **`.ai/workflows/subagent-contract.md`** → délégation bornée → intégration → docs/checks.

## Quand déléguer

Déléguer seulement si la tâche parallèle est autonome, bornée et utile sans bloquer la prochaine décision de l'agent principal.

Ne pas déléguer :

- la décision de scope primaire ;
- la création du HANDOFF ;
- une écriture dans un scope non confirmé ;
- une correction urgente dont le résultat bloque l'action suivante.

## Identité des agents

Chaque agent porte un emoji et un poste, pour que l'utilisateur sache toujours
qui parle et qui répond. La distribution est fixe, pour qu'on reconnaisse un
poste d'une session à l'autre.

| Emoji | Poste | Rôle technique | Missions typiques |
|---|---|---|---|
| 🧭 | Tech lead | session principale | coordonne, arbitre, répond à l'utilisateur |
| 🔎 | Chercheur | explorer | retrouver du code, une doc, la cause d'un problème |
| 🏛️ | Architecte | explorer | concevoir un plan, comparer des options |
| 🧐 | Relecteur | explorer | relire du code, auditer, contre-vérifier un constat |
| 🛡️ | Expert sécurité | explorer | revue de sécurité, données sensibles |
| 📊 | Analyste | explorer | mesurer, compter, chiffrer un coût |
| 🛠️ | Développeur | worker | écrire ou corriger du code |
| 🧪 | Testeur | worker | écrire et lancer des tests |
| ✍️ | Rédacteur | worker | écrire ou mettre à jour la documentation |

- La mission décide du poste, pas le type d'agent proposé par l'outil. Un
  agent qui lit seulement prend un poste `explorer` ; un agent qui écrit prend
  un poste `worker` (voir « Rôles »).
- L'identité complète s'écrit « <emoji> <poste> (<sujet>, <modèle>,
  <niveau>) », par exemple « 🔎 Chercheur (pages, Sonnet 5, niveau moyen) ».
  Le sujet, en un ou deux mots, dit sur quoi l'agent travaille et distingue
  deux agents au même poste. Un numéro ne s'ajoute que si deux agents
  partagent aussi le sujet.
- Le sujet est obligatoire. Le modèle et le niveau sont ceux réellement
  demandés au lancement ; chacun s'écrit seulement s'il est connu, sans être
  deviné. Exemple quand le niveau n'a pas été choisi : « 🔎 Chercheur (pages,
  Sonnet 5) ».
- L'identité complète figure dans l'annonce et dans le premier retour de
  l'agent ; ensuite, la forme courte « 🔎 Chercheur (pages) » suffit.
- Une mission sans poste adapté reçoit un poste parlant et un emoji absent de
  la table, annoncés avant le lancement.
- L'identité figure dans le briefing ; l'agent ouvre sa sortie par elle
  (ligne `Agent:` du contrat de sortie). Quand l'outil de lancement accepte un
  libellé libre (description courte côté Claude), ce libellé commence aussi par
  l'emoji et le poste. Quand il n'accepte qu'un nom technique (lettres
  minuscules, chiffres, soulignés), le nom reprend le poste et le sujet sans
  emoji, en minuscules sans accents, les espaces remplacés par des soulignés
  (`chercheur_pages`, `chercheur_export_video`). Si deux agents auraient le
  même nom, ajouter `_2`, `_3` ; un nom donné reste le même toute la session.
  L'identité complète apparaît alors dans l'annonce et les messages.
- Quand le Tech lead rapporte le travail d'un agent, chaque passage rapporté
  commence par l'identité de cet agent (« 🔎 Chercheur (pages) : … »). Dans un
  message qui mêle plusieurs voix, les phrases propres au Tech lead commencent
  par « 🧭 Tech lead : ». Un message sans agent délégué ne porte aucun préfixe.
- Même identité côté Claude et côté Codex dans l'annonce, le briefing, la
  sortie et les passages rapportés : c'est du texte simple.

## Annonce avant lancement

Avant de lancer un ou plusieurs subagents, l'agent principal annonce à
l'utilisateur, en texte simple valable pour Claude et Codex :

- le nombre d'agents lancés ;
- pour chacun : son identité complète (emoji, poste, sujet, puis modèle et
  niveau s'ils sont connus, voir « Identité des agents »), son rôle technique (`explorer` ou `worker`), sa mission en une phrase, et
  s'il lit seulement ou quels fichiers il peut modifier.

Un seul agent tient en une ligne ; pas d'arbre pour une délégation unique.
L'annonce ne dispense pas du contrat de sortie ci-dessous et ne vaut pas
HANDOFF. Forme détaillée : `.ai/agent/response-style.md`, section
« Transparence du contexte et des délégations ».

## Briefing

Le briefing est écrit par le modèle le plus cher de la chaîne et reste ensuite
dans le contexte du coordinateur. Mesuré le 2026-09-12 sur un lot de 36
délégations : il pèse environ 3,7 fois le résultat qu'il rapporte.

- Donner à l'agent son identité complète (voir « Identité des agents ») ; il
  ouvre sa sortie par elle, sans y ajouter un modèle ou un niveau qu'il ne
  connaît pas.
- Donner des pointeurs, pas du contexte recopié : chemins, question précise,
  write-set, forme de sortie attendue. L'agent lit lui-même ce qu'il lui faut.
- Ne pas recopier un extrait déjà lisible depuis un chemin cité.
- Grouper les missions voisines : chaque agent lancé recharge son contexte de
  départ avant d'agir.

## Rôles

### Explorer

- Lecture seule.
- Question précise.
- Sortie : réponse, fichiers consultés, incertitudes.
- Interdit : modification, suggestion de patch non demandée, exploration large.

### Worker

- Write-set explicite et disjoint.
- Contexte minimal : objectif, paths autorisés, fichiers interdits, checks attendus.
- Sortie : fichiers modifiés, décision prise, risques, checks lancés ou non lancés.
- Interdit : revert de changements tiers, édition hors assignation, changement de scope sans HANDOFF.

## Limites de fanout

- Par défaut : 0 ou 1 subagent.
- Un agent est le cas général ; un second agent améliore éventuellement la
  contre-vérification mais son absence ne bloque jamais un workflow. Toute
  procédure multi-agent définit un repli à un agent et le rend visible.
- Plusieurs subagents seulement si les write-sets sont disjoints ou si tous sont lecture seule.
- Ne pas dupliquer le même travail entre agent principal et subagent.
- Fermer un subagent dès que son résultat est intégré et jugé ✅ suffisant
  (voir « Retour et tri ») ; un agent en 🔁 reste ouvert pour être continué.

## Contrat de sortie

Chaque subagent doit produire :

```text
Agent: <emoji> <poste> (<sujet>[, <modèle>][, <niveau>])
RESULT: DONE | BLOCKED | PARTIAL
Scope:
Files read:
Files changed:
Decisions:
Risks:
Checks:
Next:
```

Les crochets marquent les champs à omettre quand ils ne sont pas connus.

## Retour et tri

- **Retour au fil de l'eau** : dès que l'outil prévient le coordinateur qu'un
  agent a terminé, le coordinateur rapporte ce retour sans attendre les
  autres, et dit combien d'agents restent en cours. Si l'outil ne prévient
  pas, rapporter chaque retour au moment où il est récupéré.
- **Tri de chaque retour**, même pour un agent unique : une ligne par agent,
  avec un verdict et sa raison. Le verdict ne résume pas le retour déjà
  rapporté.
  - ✅ **suffisant** : la réponse permet d'avancer ; dire pourquoi en quelques
    mots.
  - 🔁 **à continuer** : il manque quelque chose ; nommer les cibles précises
    de la suite.
  - ⛔ **bloqué** : l'agent ne peut pas conclure ; dire ce qui manque. Si c'est
    une décision ou un accès, le demander à l'utilisateur.
- **Le verdict du coordinateur décide de la suite**, même quand il diffère de
  l'état annoncé par l'agent (ligne `RESULT:`) : un agent qui se dit terminé
  peut être 🔁 à continuer, et un agent partiel peut suffire.
- **Agir sujet par sujet** : n'agir sur un sujet qu'après son ✅. Les sujets
  déjà ✅ et la réflexion du coordinateur avancent pendant qu'un autre sujet
  est en 🔁.
- **Continuer avant de relancer** : un 🔁 s'adresse à l'agent existant quand
  l'outil le permet (côté Claude, un message à un agent encore ouvert). Il
  garde ce qu'il a déjà lu, alors qu'un nouvel agent recharge tout son
  contexte de départ. Lancer un nouvel agent seulement si le premier est
  fermé ou si l'outil ne permet pas de le continuer ; lui donner alors des
  pointeurs vers le premier retour, pas son contenu recopié.
- Le tri ne change pas le nombre d'agents : « Limites de fanout » reste la
  règle. Il juge la réponse de l'agent, pas ses fichiers : « Relecture après
  délégation » reste valable.

## Relecture après délégation

Le coordinateur ne relit pas le write-set d'un délégué pour contrôler son
travail : le contrat de sortie ci-dessus porte déjà les fichiers modifiés, les
décisions et les checks. Il relit seulement quand une preuve annoncée manque,
quand un check est rouge, ou quand il doit lui-même éditer ces fichiers.

## Cross-scope

Si un subagent découvre un besoin hors scope :

1. Il stoppe les écritures hors scope.
2. Il remonte le besoin à l'agent principal.
3. L'agent principal produit un HANDOFF explicite.
4. La session cible reprend seulement après confirmation.

## Validation

- Vérifier que Pack A ne charge pas ce fichier par défaut.
- Vérifier que les features impactées documentent les décisions.
- Lancer les checks ciblés avant ship.
