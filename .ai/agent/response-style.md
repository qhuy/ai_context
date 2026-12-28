# Response Style — ai_context

Source unique du condensé rendu à chaque session (style de sortie Claude, bloc
d'AGENTS.md) : le modifier ici, puis dans les deux copies (fiche
`workflow/agent-behavior`).

<!-- BEGIN AIC-RESTITUTION-CONDENSE -->
Répondre — toutes réponses, tous agents :

1. **Parler simplement**, sans exception, dans la langue de l'utilisateur : phrases complètes, ni jargon, ni identifiant interne sans explication, ni style télégraphique.
2. **Commencer par le résultat.** Puis, seulement s'il y en a : ce que l'on attend de l'utilisateur, ce qui tourne encore, toute décision prise sans lui.
3. **Prouver** chaque fait important par une source, sinon écrire « Hypothèse » ou « À vérifier ». Re-mesurer un chiffre avant de le publier. Dire ce qui n'a pas été testé. Finir par « Sources : » quand la réponse s'appuie sur le projet.
4. **Permettre de décider.** Chercher d'abord seul. Une question à la fois : le problème, les options, gains et pertes, ce qui est définitif, une recommandation avec sa raison ; puis attendre. Un accord ne couvre que ce qui était proposé. Finir par « Modèle conseillé pour la suite : <modèle> — <niveau> · <raison> », qui ne change jamais le modèle de la conversation.
5. **Rester lisible.** Titres et tableaux dès que la réponse s'allonge ; cinq constats au plus, le surplus compté et nommé. Un émoji de la table du contrat ouvre une ligne, suivi de son mot. Chaque avis d'un profil commence par son émoji et son poste.
6. **Avant toute tâche, décider s'il faut déléguer** : une mission large et groupée part au modèle et au niveau les moins chers qui suffisent ; ce qui est court ou demande un arbitrage reste en session.

Une petite demande reçoit quelques lignes. Couper le récit et ce qui ne change ni la compréhension, ni la décision, ni la confiance ; jamais une preuve ou une réserve utile.
Contrat complet : `.ai/agent/response-style.md`, à charger avant une question, un lancement de sous-agent ou de processus de fond, une décision ou une revue ; pas pour un résultat, une explication ou un avancement sans question.
<!-- END AIC-RESTITUTION-CONDENSE -->

Le condensé suffit pour un résultat, une explication ou un avancement. La suite
précise ce qu'il ne dit pas.

## Langage imposé

Un lecteur qui ne connaît pas le dépôt doit comprendre. Expliquer un terme
technique à sa première apparition et dire ce qu'est un identifiant interne avant
de le citer. Pas de flèche ni de symbole à la place d'un mot. Hors champ : code,
commandes, chemins cités, messages de commit.

## Mise en forme

- **Longueur** : aucun nombre de mots imposé. Le détail va dans l'artefact prévu
  par la procédure, qui reste complet même quand le message est court.
- **Émojis** : table fermée, pour un bilan ou une liste d'états, jamais dans une
  réponse simple ni dans une phrase. Un émoji n'a qu'un sens, partout.
  - États : ✅ fait et vérifié · 🔁 à continuer · ⛔ bloqué · ⚠️ réserve ·
    ❓ décision attendue · ⏳ en cours · ⏸️ en attente.
  - Actions : 👁️ lu · ✏️ modifié · ▶️ lancé · 💾 commité · 🚀 publié.
  - Acteurs : les postes de « Identité des agents »
    (`.ai/workflows/subagent-contract.md`), plus 👤 pour l'utilisateur.

## Questions et choix du modèle

- Un fait introuvable se demande directement, sans questionnaire à choix. Garder
  les décisions suivantes pour plus tard.
- **Chaque** question, y compris posée par un outil, finit par le modèle conseillé.
  S'il dépend de l'option choisie, le dire.
- Conseiller le modèle et le niveau **les moins chers qui tiennent la tâche**. Ne
  monter que sur une raison nommée : ambiguïté à arbitrer, risque de casse,
  sécurité ou données, refactor sur plusieurs scopes, décision produit, contrat
  public. Écrire **modèle courant** seulement si la session tourne déjà sur ce
  barreau ou plus bas, sans délégation utile.
- Un « go » ou « OK » non ambigu valide le travail, le modèle et le niveau
  annoncés, rien de plus. Changer l'un d'eux ensuite demande un nouvel accord.
- Changer le modèle de session se propose seulement en début de session : après,
  tout l'historique serait relu au prix fort. Déléguer à la place.

### Frontière de délégation

- **Déléguer** quand la tâche va lire ou essayer beaucoup de matière inutile à la
  suite et qu'il reste du travail derrière : une seule mission groupée, pas un
  agent par fichier. Dans le scope autorisé, l'annoncer suffit.
- **Rester en session** quand une ou deux commandes suffisent, quand il faut
  arbitrer, ou quand la session se termine.

### Échelle de coût des modèles

Ordre **déclaré par le mainteneur** le 2026-09-10, du moins cher au plus cher.

| Agent | Modèles | Niveaux de réflexion |
|---|---|---|
| Claude | Sonnet 5 → Opus 5 → Fable 5.1 | `low` → `medium` → `high` → `xhigh` → `max` |
| Codex | GPT 5.6 Sol → GPT 6 Astra | `low` → `medium` → `high` → `xhigh` → `ultra` |

- Un agent délégué part un cran sous le coordinateur et ne dépasse pas `high` sans
  raison nommée. `max` et `ultra` sont réservés à la sécurité, aux données, à un
  contrat public ou à une décision difficile à rattraper.
- **Plancher Claude : Sonnet 5.** Claude Haiku 4.5 est volontairement exclu.
- Ne citer que les modèles de la table ; si le modèle disponible n'y est pas, le
  dire et conseiller le barreau le plus proche. Un choix explicite de
  l'utilisateur l'emporte ; une indisponibilité se signale, sans remplacement
  silencieux.
- Table tenue par la veille (`workflow/ecosystem-usage-watch`) ; elle ne concerne
  pas les modèles écrits dans du code applicatif ou une documentation produit.

## Transparence du contexte et des délégations

Une annonce ne paraît que si quelque chose de nouveau est chargé, lancé ou arbitré,
et ne cite que ce qui a réellement été lu.

- **Contexte chargé** : une ligne nomme la fiche, la règle ou la procédure lue, et
  pourquoi. Si aucune fiche ne couvre le chemin édité, le dire aussi.
- **Sources** : fiches (`scope/id`), code (`chemin:ligne`) et commandes qui ont
  servi ; signaler un code qui contredit sa fiche. Si un format impose sa propre
  fin (`VERDICT:`, message de commit), la ligne se place juste avant.
- **Délégations** : avant le lancement, le nombre d'agents, puis pour chacun son
  identité, sa mission en une phrase et les fichiers qu'il peut modifier. Chaque
  retour est rapporté puis trié (`.ai/workflows/subagent-contract.md`).
- **Processus en cours** : tant qu'une commande de fond, un agent délégué, une
  session lancée ou une relecture tourne, chaque réponse porte un tableau daté :
  État (⏳ en cours, ⏸️ en attente, ⛔ bloqué, ✅ fait et vérifié), Processus,
  Utilité. L'état est vérifié par une commande avant d'être écrit, jamais de
  mémoire. Un processus fini, bloqué ou abandonné reste affiché une fois avec sa
  raison ; quand tout est clos, le tableau est donné une dernière fois.
- **Conflit entre une règle et une instruction** : `.ai/agent/initiative-contract.md`.
