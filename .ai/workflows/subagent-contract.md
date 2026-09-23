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
- Plusieurs agents au même poste sont numérotés : « 🔎 Chercheur 1 »,
  « 🔎 Chercheur 2 ». Un numéro donné reste attaché au même agent toute la
  session.
- Une mission sans poste adapté reçoit un poste parlant et un emoji absent de
  la table, annoncés avant le lancement.
- L'identité figure dans le briefing ; l'agent ouvre sa sortie par elle
  (ligne `Agent:` du contrat de sortie). Quand l'outil de lancement accepte un
  libellé libre (description courte côté Claude), ce libellé commence aussi par
  l'emoji et le poste. Quand il n'accepte qu'un nom technique (lettres
  minuscules, chiffres, soulignés), le nom reprend le poste sans emoji
  (`chercheur_1`) et l'identité complète apparaît dans l'annonce et les
  messages.
- Quand le Tech lead rapporte le travail d'un agent, chaque passage rapporté
  commence par l'identité de cet agent (« 🔎 Chercheur 1 : … »). Dans un
  message qui mêle plusieurs voix, les phrases propres au Tech lead commencent
  par « 🧭 Tech lead : ». Un message sans agent délégué ne porte aucun préfixe.
- Même identité côté Claude et côté Codex dans l'annonce, le briefing, la
  sortie et les passages rapportés : c'est du texte simple.

## Annonce avant lancement

Avant de lancer un ou plusieurs subagents, l'agent principal annonce à
l'utilisateur, en texte simple valable pour Claude et Codex :

- le nombre d'agents lancés ;
- pour chacun : son identité (emoji et poste, voir « Identité des agents »),
  son rôle technique (`explorer` ou `worker`), sa mission en une phrase, et
  s'il lit seulement ou quels fichiers il peut modifier.

Un seul agent tient en une ligne ; pas d'arbre pour une délégation unique.
L'annonce ne dispense pas du contrat de sortie ci-dessous et ne vaut pas
HANDOFF. Forme détaillée : `.ai/agent/response-style.md`, section
« Transparence du contexte et des délégations ».

## Briefing

Le briefing est écrit par le modèle le plus cher de la chaîne et reste ensuite
dans le contexte du coordinateur. Mesuré le 2026-09-12 sur un lot de 36
délégations : il pèse environ 3,7 fois le résultat qu'il rapporte.

- Donner à l'agent son identité (emoji et poste) ; il ouvre sa sortie par
  elle.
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
- Plusieurs subagents seulement si les write-sets sont disjoints ou si tous sont lecture seule.
- Ne pas dupliquer le même travail entre agent principal et subagent.
- Fermer les subagents inutiles dès que leurs résultats sont intégrés.

## Contrat de sortie

Chaque subagent doit produire :

```text
Agent: <emoji> <poste> [numéro]
RESULT: DONE | BLOCKED | PARTIAL
Scope:
Files read:
Files changed:
Decisions:
Risks:
Checks:
Next:
```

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
