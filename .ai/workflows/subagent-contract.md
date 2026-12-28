# Procédure interne — subagent-contract

Contrat de toute délégation, pour Claude, Codex et les autres. Il ne remplace ni les
fiches, ni les contrôles, ni les passages de relais.

## Quand déléguer

Une tâche autonome, bornée et utile, qui ne bloque pas la prochaine décision
(« Frontière de délégation », `.ai/agent/response-style.md`). Jamais : le choix du
scope primaire, la création du HANDOFF, une écriture dans un scope non confirmé, une
correction dont le résultat bloque l'action suivante.

- Par défaut, 0 ou 1 agent. Plusieurs seulement s'ils lisent tous, ou si leurs
  fichiers à modifier et leurs besoins sont disjoints. Une procédure à plusieurs
  agents prévoit un repli à un seul et le rend visible.
- Ne pas refaire en session le travail confié. Fermer un agent dès son résultat jugé
  suffisant.
- Chantier réparti en plusieurs lots : `.ai/workflows/subagent-lots.md`.

## Identité des agents

Chaque agent porte un emoji et un poste, les mêmes d'une session à l'autre, pour que
l'utilisateur sache toujours qui parle.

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

- **Poste** : la mission le décide, pas le type d'agent proposé par l'outil. Sans
  poste adapté, un poste parlant et un emoji absent de la table, annoncés avant.
- **Identité complète** « <emoji> <poste> (<sujet>, <modèle>, <niveau>) » dans
  l'annonce, le briefing et le premier retour, par exemple « 🔎 Chercheur (pages,
  Sonnet 5, niveau moyen) » ; ensuite « 🔎 Chercheur (pages) ». Le sujet est
  obligatoire et distingue deux agents au même poste, un numéro si le sujet est aussi
  le même. Modèle et niveau : ceux demandés au lancement, jamais devinés.
- **Avis** : chaque passage rapporté commence par l'identité de son auteur, et les
  phrases propres au Tech lead par « 🧭 Tech lead : ». Un message sans agent délégué
  ni avis de profil ne porte aucun préfixe.
- **Libellé de lancement** : il commence par l'emoji et le poste. Si l'outil n'accepte
  qu'un nom technique (Codex), poste et sujet en minuscules sans accents, reliés par
  des soulignés (`chercheur_pages`), puis `_2`, `_3` en cas de doublon ; l'identité
  complète reste dans l'annonce et les messages.

## Annonce avant lancement

Dire à l'utilisateur, en texte simple, le nombre d'agents, puis pour chacun son
identité complète, sa mission en une phrase, et s'il lit seulement ou quels fichiers
il peut modifier. Un seul agent tient en une ligne. L'annonce ne vaut pas HANDOFF.

## Briefing

Donner l'identité, des pointeurs (chemins, question précise, fichiers modifiables et
interdits, contrôles attendus) et la forme de sortie. Ne pas recopier ce que l'agent
peut lire lui-même : un briefing reste dans le contexte du coordinateur. Grouper les
missions voisines, car chaque agent recharge son contexte de départ.

- **`explorer`** : lecture seule, question précise. Rend la réponse, les fichiers
  consultés et les incertitudes. Ni modification, ni patch non demandé.
- **`worker`** : fichiers modifiables explicites et disjoints. Rend les fichiers
  modifiés, les décisions, les risques et les contrôles lancés ou non. N'annule pas le
  changement d'un autre, n'écrit pas hors de son lot, ne change pas de scope.

## Contrat de sortie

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

- Rapporter chaque retour dès qu'il arrive et dire combien d'agents restent en cours.
- Le trier, même s'il est seul : une ligne, un verdict et sa raison.
  ✅ **suffisant** : on peut avancer. 🔁 **à continuer** : nommer ce qui manque.
  ⛔ **bloqué** : dire ce qui manque ; une décision ou un accès se demande à
  l'utilisateur.
- Ce verdict décide de la suite, même contre l'état annoncé par l'agent (`RESULT:`).
  N'agir sur un sujet qu'après son ✅ ; les autres sujets avancent.
- **Pas de relecture de contrôle** : le contrat de sortie porte déjà les fichiers, les
  décisions et les contrôles. Relire seulement si une preuve annoncée manque, si un
  contrôle est rouge, ou si le coordinateur doit modifier ces fichiers.

## Reprendre ou relancer un agent

- **Continuer** l'agent existant si l'outil le permet et que tout tient : un manque
  nommé de sa propre mission, sur des fichiers qu'il a déjà lus, juste après son
  retour, et pas plus de deux fois.
- **Lancer un agent neuf** dans les autres cas : autre étape après `DONE`, deux
  reprises déjà faites, longue attente. Son brief est court : branche, chemin du
  retour précédent, constats à traiter par leur numéro, fichiers modifiables,
  contrôles attendus. Une règle de projet qui impose « la même session corrige ses
  constats » cède, sauf raison nommée ; la signaler.
- **Plafond d'historique : environ 250 000 jetons.** Au-delà, le coordinateur ouvre une
  session neuve avec un texte de reprise, et un agent rend la main (`PARTIAL`, avec ce
  qui reste). Un gros travail se découpe donc en étapes confiées à des agents courts.
  Sans affichage de la taille, rendre la main à la fin de l'étape en cours si l'on
  doute. Mesures : fiche `workflow/subagent-contract`.

## Cross-scope

Un agent qui découvre un besoin hors scope arrête d'écrire hors scope et le remonte ;
l'agent principal produit un HANDOFF explicite, et la session cible reprend après
confirmation.

Option de chantier autonome : pour un périmètre que la fiche annonce, l'ordre
des lots ou un lot complémentaire remplace la confirmation ; ailleurs, blocage
(`.ai/workflows/dev-chantier.md`).
