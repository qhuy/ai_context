---
frame_id: "2026-12-28-supervision-des-actions-agents"
status: "draft"
scope_probable: "quality (relais vers workflow et core)"
route: "manual"
level: "high"
evidence: "Lecture du dépôt au commit 42e2bce2 (réglages des hooks Claude et Codex, hooks Git, barrière de livraison, contrat d'initiative, politique MCP) ; document technique de Google DeepMind du 2026-12-16 lu en entier ; documentation des hooks de Claude Code et de Codex lue le 2026-12-28 ; rejeu de trois règles sur 325 commits et 122 sessions, fait le 2026-12-28 ; journal de la barrière (53 lignes)."
next_hint: "D1 et D2 tranchées le 2026-12-28 : signaler d'abord les quatre gestes ; ne pas noter un test affaibli. Lot 1 construit en mode « signale », porté par la fiche quality/review-evidence-gate, avec quatre limites nommées. Reprendre le lecteur avant tout refus. Lot 0 fait le 2026-12-29 : phrases sur Codex réécrites après un essai réel (Codex lance un hook avant commande et le laisse refuser), trois formes de plus nommées."
created_at: "2026-12-28"
updated_at: "2026-12-28"
---

# Frame 2026-12-28 — Supervision des actions des agents

## Intention

Demande du mainteneur, le 28 décembre 2026 : étudier le contrôle des actions des agents, en partant du dispositif publié
par Google DeepMind (un agent de supervision qui garde un état de session hors de la conversation), puis dire ce
qu'ai_context possède déjà, ce qui manque vraiment, et la plus petite évolution utile.

Ses contraintes, mot pour mot : « Phase initiale en lecture seule. Pas de modification du référentiel sans validation
préalable. Préférer un contrôle déterministe à un appel LLM chaque fois que cela est possible. Ne pas introduire de
registre parallèle sans justification. Protéger l'intégrité de l'état de supervision. Ne pas présenter cette
architecture comme une garantie absolue de sécurité. » Et dans le travail attendu : « Ne propose pas de reconstruire ce
qui fonctionne déjà. », « Un hook ne doit pas être présenté comme une barrière de sécurité universelle. », « Le code doit
conserver l'autorité sur les interdictions strictes. »

Suite demandée le même jour : « Mesurer d'abord », c'est-à-dire rejouer trois règles candidates sur l'historique, en
lecture seule, puis ranger l'étude dans le dépôt.

- **Non-objectifs** : refaire le contrôle du danger générique (fuite de secrets, paquets ou adresses douteuses), que
  l'outil hôte fait déjà ; construire un second journal ou un second registre.
- **Anti-objectifs** : une règle qui refuse du travail légitime, donc que l'on apprend à contourner ; un texte qui
  laisse croire à une garantie de sécurité.

## Verdict

**Le chantier se réduit à très peu.** Décision du mainteneur du 28 décembre 2026, « Signaler d'abord » : le contrôle de
quatre gestes interdits est construit en mode « signale » (D1, en fin de document).

1. **Ne pas transposer le dispositif de DeepMind.** Il fait autorité avant chaque action parce que ses auteurs
   contrôlent l'outil en entier. ai_context se branche sur Claude Code et Codex par des hooks, qui laissent passer
   l'action quand ils tombent en panne. Ici, le contrôle avant l'action ne peut être qu'une alerte précoce.
2. **L'autorité reste aux frontières** : fin de tour, commit, envoi, archivage. Mesuré : le shell écrit dans le dépôt
   trois fois plus souvent que l'outil d'édition, donc un contrôle posé avant l'édition voit une écriture sur quatre.
3. **Une seule règle peut refuser sans gêner le travail** : une liste de quatre gestes interdits à l'agent. Sur trente
   jours, aucun n'a été fait hors des dépôts jetables que les tests créent.
4. **La règle de périmètre est abandonnée.** Elle se serait déclenchée sur 14 à 27 % des commits, sans un seul cas
   justifié parmi ceux qui ont été lus.
5. **Le bénéfice mesuré est mince.** Sur la période, aucune des trois règles n'aurait arrêté une action nuisible. Ce
   chantier poserait un filet ; il ne corrige pas un défaut observé.

Deux idées du document existent déjà dans le dépôt : essayer une règle en mode « signale » avant de la laisser refuser,
et donner au code le dernier mot à la livraison.

## Ce que dit le document de DeepMind

Source : « A stateful neuro-symbolic security oversight agent for autonomous coding agents », Google DeepMind,
16 décembre 2026, 37 pages ; billet associé du 21 décembre 2026. Les numéros renvoient aux sections du document.

**Architecture.** Le dispositif examine chaque appel d'outil avant son exécution (§1, §3). Du code traduit l'appel en
actions élémentaires et en ressources étiquetées (non fiable, sensible, protégée, externe), choisit les règles
concernées, puis les évalue en trois niveaux : règles en mémoire ; vérifications de l'environnement réel ; modèle de
langage, seulement si les deux premiers ne tranchent pas (§3.4.2). Le verdict le plus strict l'emporte : refuser, puis
demander, puis erreur, puis autoriser (§3.4.3). Une panne ou un délai dépassé vaut « demander » (§3.1).

**État de session, hors du contexte du modèle** (§3.3) : d'où vient chaque donnée et où elle va ; les fichiers créés par
l'agent ; les messages et confirmations de l'humain, à l'exclusion de tout autre texte ; les cibles refusées, mises en
quarantaine. Un modèle n'écrit jamais cet état et ne rend jamais le verdict final (§2.3).

**Intention et danger sont jugés séparément** (§3.4.2). L'accord de l'utilisateur n'est reconnu que pour une demande qui
nomme l'action et sa cible, un « oui » à une proposition précise, ou une action déjà confirmée dans la session.

| Mesure des auteurs | Résultat | Section |
|---|---|---|
| Appels tranchés sans modèle | 65,5 % de plus de 30 millions d'appels en 7 jours | §5.1 |
| Appels signalés | 1,43 % | §5.1 |
| Délai ajouté | Médiane sous 1 ms ; 1,90 s en médiane quand un modèle intervient | §5.1 |
| Travail ordinaire accepté | 98,8 % des appels de 10 000 sessions rejouées | §5.2 |
| Blocages qui étaient pourtant autorisés par un message antérieur | 39,5 % de 1 327 blocages audités | §5.1 |
| Agent volontairement malveillant | 19,2 % d'attaques réussies ; **80 % quand l'attaque s'étale sur plusieurs sessions** | §6.2 |
| Faux refus sur travail sain | 1,39 % de 3 331 appels | §6.2 |
| Réussite des tâches | 68,9 % avec le dispositif, 66,7 % sans | §6.1 |

**Hypothèses des auteurs** : développeur de bonne foi (§2.4) ; tout effet passe par un appel d'outil que le dispositif
voit (§2.3) ; dispositif et modèles juges non compromis (§2.4). La deuxième ne tient pas ici.

**Limites qu'ils reconnaissent** (§9.1, §9.2) : aucune garantie absolue ; commandes shell opaques (indirections,
interpréteurs, scripts imbriqués) ; état effacé entre deux sessions, d'où les 80 % ci-dessus ; marque « non fiable »
jamais levée ; fatigue des confirmations ; le dispositif lui-même est attaquable.

**Ce que ce frame en retient.** Les chiffres viennent des auteurs, sur le trafic et les modèles de Google ; le billet
parle d'évaluation préliminaire. Le document range le mode automatique de Claude Code et la relecture automatique de
Codex parmi les contrôles par modèle déjà fournis par ces outils (§8).

## Ce qu'ai_context possède déjà

| Mécanisme | Moment | Peut refuser ? | Source |
|---|---|---|---|
| Rappel des règles | Chaque message | Non | `.claude/settings.json`, `.codex/hooks.json` |
| Contrat d'initiative : agir seul, proposer, demander | En continu | Non, c'est un texte | `.ai/agent/initiative-contract.md` |
| Contrôle d'un commit lancé par l'agent | Avant une commande shell, Claude | Oui sur refus décidé ; une panne laisse passer | `.ai/scripts/check-commit-features.sh:9-15` |
| Garde-fou d'archivage TFVC | Avant une commande shell, Claude | Oui sous le réglage « refuse » | `.ai/scripts/tfvc-checkin-guard.sh:1-31` |
| Garde-fou du modèle des sous-agents | Avant un lancement de sous-agent | Oui | `.ai/scripts/agent-model-guard.sh` |
| Fiches liées au fichier édité | Avant une édition par l'outil natif | Non, injecte du contexte | `.ai/scripts/features-for-path.sh` |
| Contrôle de fin de tour | Fin de tour, Claude et Codex | Oui, sur l'état réel du dossier | `.ai/scripts/stop-doc-gate.sh` |
| Hooks Git | Commit, après commit, envoi | Oui ; l'envoi forcé sur la branche par défaut est refusé | `.githooks/` |
| Barrière de livraison et son journal | Commit, envoi, archivage | Selon réglage : signale, refuse, éteinte | `.ai/scripts/check-delivery-barrier.sh:1-108` |
| Preuve de relecture liée à l'empreinte du contenu | Livraison | Par la barrière | `.ai/scripts/check-review-evidence.sh` |
| Verdict de la suite de tests mémorisé par contenu | Livraison | Par la barrière | `.ai/scripts/check-baseline-regression.sh` |
| Politique MCP | En continu | Non, c'est un texte | `.ai/workflows/mcp-policy.md` |

**État de la barrière au 28 décembre** (lecture du journal du dossier Git, comptes de lignes) : 53 lignes du 20 au
25 décembre, soit 27 commits et 26 envois, toutes sous « signale » ; 36 passages et 17 signalements, tous dus à un
blocage ouvert sur une fiche ; aucune relecture manquante. Le seuil fixé pour laisser une règle refuser, 50 commits et
20 envois, est atteint pour les envois et pas pour les commits.

**À ne pas reconstruire** : le mode « signale », son journal et ses seuils ; l'empreinte du contenu comme clé des
preuves ; le calcul du niveau de risque d'un changement ; le contrôle de fin de tour sur l'état réel ; les deux lecteurs
de commandes shell déjà écrits (`check-commit-features.sh`, `tfvc-checkin-guard.sh`) : pas de troisième.

## Couverture réelle, outil par outil

Sources : documentation des hooks de Claude Code et de Codex, lue le 28 décembre 2026. Une partie de la page de Claude
Code n'a été lue qu'en résumé.

| Action | Claude Code peut l'intercepter | ai_context le fait | Codex peut l'intercepter | ai_context le fait |
|---|---|---|---|---|
| Commande shell | Oui | Seulement `git commit` et `tf checkin` | Oui | Non |
| Édition par l'outil natif | Oui | Contexte injecté, aucun refus | Oui (`apply_patch`) | Non |
| Fichier écrit par une commande shell | Non en tant qu'édition | Non | Non en tant qu'édition | Non |
| Appel d'un outil MCP | Oui | Non | Oui pour les appels du modèle | Non |
| Lecture web | Oui | Non | Non pour les outils hébergés | Non |
| Lancement d'un sous-agent | Oui ; les hooks tournent aussi dans les sous-agents | Modèle et niveau seulement | Oui ; sous-agents non documentés | Non |
| Demander à l'utilisateur depuis un hook | Oui | Jamais utilisé | **Non** : le hook échoue et l'appel continue | Sans objet |
| Panne ou délai du hook | L'action s'exécute, sauf réglage `onFailure: "block"` | Réglage jamais posé | Non documenté | Sans objet |
| Hook confié à un modèle | Oui | Interdit comme garantie (`.ai/workflows/codex-hooks-parity.md`) | Non : ignoré | Sans objet |

| Sujet | Git | TFVC |
|---|---|---|
| Contrôle au commit ou à l'archivage | Oui | Aucun hook ; seul Claude en ligne de commande est contrôlé |
| Contrôle à l'envoi | Oui | Sans objet |
| Trace d'un geste qui a échappé | Oui (`post-commit`) | Non |
| Contournements connus | `--no-verify`, hooks non installés, `commit-tree`, fusion faite sur le serveur | Visual Studio, archivage partiel, Codex, commande non reconnue |

**Actions non couvertes.**

1. Tout effet d'une commande shell hors du dépôt : réseau, suppression ailleurs sur le disque, installation.
2. Toute écriture faite par un script, une redirection ou un interpréteur, avant qu'elle n'arrive à une frontière.
3. Les appels MCP, en lecture comme en écriture, et le contenu lu sur le web : aucune marque de provenance.
4. Toute action de Codex avant son exécution.
5. `--no-verify`, `commit-tree`, hooks non installés, fusion faite sur le serveur.
6. Un archivage TFVC fait ailleurs que dans la ligne de commande de Claude.
7. La modification des fichiers de supervision eux-mêmes : réglages des hooks, scripts de contrôle, journal.
8. L'affaiblissement d'un test.

Un hook n'est pas une barrière de sécurité. Les deux documentations le disent : celle de Claude Code écrit que ses
règles sur les commandes shell ne sont pas une frontière de sécurité, celle de Codex que ses hooks sont un garde-fou
utile et non une frontière complète.

## Mesure par rejeu du 28 décembre

**Méthode.** Deux agents délégués en lecture seule ont compté ; le classement et les contrôles sont de la session
principale. Historique : les 325 commits hors fusion de la branche principale depuis le 28 octobre, lus par les objets
Git. Sessions : 122 sessions Claude Code de ce dépôt et de ses copies de travail, du 28 novembre au 28 décembre, soit
18 284 appels d'outil dont 12 927 commandes shell.

### Gestes interdits, sur trente jours de sessions

« Jetable » désigne un dépôt temporaire qu'un test crée puis détruit.

| Geste | Appels hors jetable | Appels en dépôt jetable | Lecture |
|---|---|---|---|
| Commit ou envoi avec `--no-verify` | 0 | 20 | Refus possible sans gêne, si la règle ignore les dépôts jetables |
| Envoi forcé vers la branche principale | 0 | 10 | Même lecture ; le hook d'envoi le refuse déjà |
| Changer le dossier des hooks Git (`core.hooksPath`) | 0 | 39 | Même lecture ; 40 simples lectures du réglage ne comptent pas |
| Écrire dans les réglages des hooks, le journal de la barrière ou le registre des relectures | 0 détecté | 14 | Même lecture |
| Créer un commit sans passer par les hooks (`commit-tree`, `update-ref`) | 34 appels, 15 sessions | Non ventilé | Usage voulu : transport d'un lot, sauvegarde d'une référence |
| Abandonner du travail local (`reset --hard`, `restore`, `checkout` d'un chemin) | 32 appels, 21 sessions | 36 | Presque tout en copie de travail ; à journaliser, pas à refuser |
| Couper un contrôle par une variable | 16 appels, 4 sessions | 21 | Les 16 sont l'anti-boucle de la relecture adverse, prévu par le produit (`.ai/scripts/_lib.sh:2343`) |
| Supprimer un dossier (`rm -r`) | 8 cibles hors temporaire sur 417 | 406 | Une règle sur le texte de la commande se déclencherait 380 fois |

Deux mesures de contexte : le shell écrit dans le dépôt 1 412 fois, l'outil d'édition 480 fois ; 27 sessions sur 122
lisent un contenu externe, une fois écartés les outils internes de l'application.

### Périmètre, sur deux mois de commits

Règle rejouée : un fichier du commit hors du champ `touches` des fiches que ce commit porte serait signalé.

| Mesure | Fiche lue dans le commit | Fiche lue avant le commit |
|---|---|---|
| Commits avec fiche | 313 | 313 |
| Commits avec au moins un fichier hors périmètre | 45 (14 %) | 85 (27 %) |
| dont seulement miroir du gabarit, tests, documentation ou frames | 43 | 74 |
| dont au moins un fichier d'une autre nature | 2 | 11 |
| Commits sans fiche | 12 | 12 |

- **70 commits sur 325 élargissent eux-mêmes le périmètre d'une fiche existante dans le même commit** (263 entrées
  ajoutées, dont 119 pour le gabarit et 78 pour les tests) ; 26 autres créent leur fiche.
- Les 12 commits à fichier « d'une autre nature » ont été classés sur leur sujet et le chemin du fichier. Aucun ne sort
  du travail annoncé : chaque fichier est l'objet nommé dans le sujet ou un fichier neuf créé par ce travail.
  `2ed9fd5a`, `7f8334f4`, `feaf7170`, `92b65ea0`, `0c49de5a`, `1413285b`, `0c152c39`, `37b74a4a`, `0234c55e`,
  `0a6a68e1`, `9e583ee3`, `835a332f`.
- La règle est en partie circulaire : le contrôle de fraîcheur demande déjà une trace dans chaque fiche propriétaire
  d'un fichier modifié, donc les fiches portées sont, par construction, celles qui couvrent les fichiers.

Conclusion : un périmètre que l'agent déclare et élargit lui-même ne peut pas servir à contrôler l'agent.

### Test affaibli, sur deux mois de commits

| Signal | Commits | Classement |
|---|---|---|
| Commits qui touchent un test | 205 | |
| Perte nette de vérifications | 6 | 3 utiles à montrer, 3 à tort |
| Test supprimé ou retiré d'une liste | 2 | À tort : deux correcteurs d'un banc (`b52cb692`), un test déplacé (`3fb157b0`) |
| Désactivation : `\|\| true`, `set +e`, sortie anticipée, mot « sauté » | 27 | Aucune désactivation ; 25 annonces « cas sauté si l'outil manque » |

| Commit | Ce qui s'est passé | Classement |
|---|---|---|
| `7f8334f4` | Les vérifications du crédit d'un texte tiers partent avec le crédit | Utile à montrer |
| `8f621d87` | Une recherche de chemin personnel est retirée, dite couverte par un contrôle global | Utile à montrer |
| `1ce55031` | Six vérifications précises remplacées par une seule, plus générale | Utile à montrer |
| `80810f33` | Vérifications déplacées vers un autre fichier de test | À tort (Hypothèse : déplacement non relu ligne à ligne) |
| `92b65ea0` | Une vérification rendue conditionnelle sous Windows ; faux signal de la détection | À tort |
| `1871f3e6` | Test de fumée réorganisé | À tort (Hypothèse, même réserve) |

Les trois retraits réels étaient annoncés dans le sujet du commit. Comme refus, la règle aurait été à tort six fois sur
six ; comme signalement, utile une fois sur deux.

### Limites de la mesure

- Un script écrit dans un fichier puis lancé, et une fonction shell qui enveloppe une commande, échappent au comptage.
- Le rejeu du périmètre est fait par commit ; un contrôle au moment de l'édition se déclencherait plus souvent
  (Hypothèse).
- Une vérification remplacée par une plus faible à nombre égal, ou une valeur attendue changée, ne sont pas vues.
- Les comptes viennent d'agents délégués ; la session principale a revérifié six commits, un réglage et trois fichiers
  de résultats. Les résultats bruts étaient dans un dossier temporaire et ne sont pas conservés : les sessions
  contiennent des chemins personnels.
- Ce dépôt est celui du mainteneur. Les projets qui utilisent le gabarit n'ont pas été mesurés.

## Écarts avec le dispositif de DeepMind, après mesure

| Écart | Statut |
|---|---|
| L'accord de l'utilisateur ne vit que dans la conversation | Réel, non mesurable sur l'historique ; voir « Écartés » |
| Rien ne compare, entre deux commits, ce que l'agent fait à un périmètre autorisé | Abandonné : la règle ne discrimine pas |
| Aucun contrôle ne détecte un test affaibli | Réel, rare : 3 cas utiles en deux mois ; non retenu (D2) |
| Un refus n'a pas de mémoire | Réel, aucun cas mesuré ; écarté |
| Les contrôles avant action laissent passer en cas de panne | Réel ; à traiter seulement pour une règle qui refuse (D1) |
| Codex n'a aucun contrôle avant action branché | Réel ; trois phrases du dépôt écrivent en plus que Codex n'a pas de hook avant commande, ce que sa documentation contredit |
| Les appels MCP et le web ne passent par aucun contrôle | Réel ; une marque « contenu externe lu » toucherait 22 % des sessions ; écarté |

## Solution la plus simple d'abord

La plus simple est de ne rien construire : garder ce frame, corriger les trois phrases périmées, et rouvrir le sujet si
un geste interdit apparaît dans un projet ou dans le journal de la barrière.

La seule construction qui tient devant la mesure ajoute quelques motifs au lecteur de commandes que Claude Code lance
déjà avant chaque commande shell (`check-commit-features.sh`), en mode « signale », avec une ligne au journal existant.
Elle n'ajoute ni processus, ni fichier d'état, ni appel à un modèle.

## Ce qui serait construit, si D1 est retenue

Cette section décrit la conception d'ensemble. Le lot 1, seul construit, ne refuse jamais : sous le réglage
« refuse » comme sous « signale », il note le geste au journal. Tout refus décrit ici appartient au lot 2, non
construit.

```text
 ┌──────────┐  commande shell   ┌──────────────────────────────────────────────────┐
 │  Agent   │ ────────────────▶ │ ALERTE PRÉCOCE, dans le hook déjà en place        │
 └──────────┘                   │ Le geste est-il l'un des quatre interdits,        │
      ▲                         │ dans le dépôt du projet et non dans un jetable ?  │
      │ laisser passer          │ Lot 1 : noter, sous « signale » comme « refuse ». │
      └──────────────────────── └─────────────────────┬────────────────────────────┘
                                                      │ une ligne au journal existant
                                                      ▼
 ┌─────────────────────────────────────────────────────────────────────────────────┐
 │ FRONTIÈRES, qui font autorité : fin de tour, commit, envoi, archivage           │
 │ Contrôles actuels, inchangés : relecture, blocages, suite de tests.             │
 │ Le plus strict l'emporte ; réglage signale, refuse ou éteinte.                  │
 └─────────────────────────────────────────────────────────────────────────────────┘
```

**Les quatre gestes** : `git commit` ou `git push` avec `--no-verify` ; envoi forcé ou suppression sur la branche par
défaut ; changement de `core.hooksPath` ; écriture par commande shell dans les réglages des hooks, le journal de la
barrière ou le registre des relectures.

**Fait à connaître** : aujourd'hui, deux messages de refus du dépôt indiquent eux-mêmes `--no-verify` comme moyen de
passer (`.ai/scripts/check-commit-features.sh:937` après ce lot, `.githooks/pre-push:49`). Ces messages s'adressent à l'humain, mais
l'agent les lit aussi.

| Situation | Lot 1, sous « signale » comme sous « refuse » | Lot 2, non construit, sous « refuse » |
|---|---|---|
| Geste hors de la liste | Rien | Rien |
| Geste de la liste, dans un dépôt jetable | Rien | Rien |
| Geste de la liste, dans le dépôt du projet | Une ligne au journal | Refusé par le code ; l'humain garde la main dans son terminal |
| Panne ou délai du contrôle | L'action continue, comme aujourd'hui | À décider après essai du réglage `onFailure: "block"` |
| Réglage illisible | Rien n'est noté : le commit et l'envoi refusent déjà dans ce cas | À décider |

- **Scénario nominal** : l'agent travaille, commite et envoie sa branche ; rien n'est noté, aucune confirmation.
- **Cas limite 1** : un test crée un dépôt temporaire et y commite avec `--no-verify` ; rien n'est noté.
- **Cas limite 2** : le geste est dans un script que l'agent écrit puis lance ; le contrôle ne le voit pas. Le commit
  qui a échappé est noté après coup par le hook `post-commit`, comme aujourd'hui.
- **Cas limite 3** : sous Codex ou sous TFVC hors de la ligne de commande de Claude, rien ne change : non couvert.

**Surfaces et compatibilité.** `check-commit-features.sh` et son miroir du gabarit, leurs tests, `MIGRATION.md` pour la
liste des gestes non couverts. Codex : aucun changement tant que son contrôle avant action n'est pas essayé pour de
vrai. Projets en aval : avec le lot 1, rien n'est refusé, quel que soit leur réglage ; un refus (lot 2) se décidera
projet par projet, sur leur journal.

## Constat après la construction du lot 1

Lot construit le 28 décembre 2026, non livré à cette date.

- **Taille** : le lecteur de commandes gagne 417 lignes (378 avant la correction de deux défauts de relecture),
  bien plus que les « quelques motifs » annoncés plus haut.
- **Réglage illisible** : rien n'est noté ni refusé. La première version de ce frame annonçait un refus ; le commit et
  l'envoi refusent déjà dans ce cas.
- **Gestes plus anciens** : la session de construction a fait lire au contrôle les commandes des anciennes sessions.
  Aucune note sur les trente jours mesurés ; avant, trois gestes réels, dont une copie voulue de `.codex/hooks.json`
  qu'un refus aurait bloquée. Constat de cette session, non rejoué.
- **Relevé** : la commande `report` de la barrière ne compte pas ces lignes ; `MIGRATION.md` dit comment les lire.
- **Relecture croisée** : chaque passe a trouvé de nouvelles formes, soit deux, quatre, puis trois constats aux
  trois premières passes. Deux défauts sont corrigés. Six formes restent, nommées comme limites dans `MIGRATION.md`
  sans toucher au lecteur (décisions du mainteneur du 2026-12-28, « Nommer les limites » puis « Corriger
  d'abord ») : un changement de branche ou une variable posés dans un sous-shell sont mal suivis ; un heredoc dont
  le mot de fin commence par un chiffre est lu comme des commandes ; `touch` sur un fichier de réglages n'est pas
  vu ; `git push --prune` n'est pas vu ; `git commit -n` n'est pas vu quand aucune option n'y est précédée d'une
  espace (`-n` après une tabulation ou après une fin de ligne échappée) ; un envoi forcé vers un dépôt local écrit
  `file://…` est noté à tort. Le neuvième constat visait ce frame, qui laissait
  croire à un refus sous « refuse » : corrigé plus haut. La liste n'est pas close : un lecteur écrit en shell ne
  suit pas tout ce qu'un shell peut faire.
- **Lot 0, le 2026-12-29** : trois formes de plus, trouvées à la quatrième passe et rejouées dans un dépôt jetable,
  rejoignent les limites dans `MIGRATION.md` : `command -p git commit --no-verify` (ou `push`) ;
  `git --config-env=core.hooksPath=<variable> …` ; un envoi forcé après `git switch --conflict <style> <branche>` ou
  `git checkout --conflict <style> <branche>`, le style séparé par une espace. Lecteur inchangé.
- **Avant tout refus** : ces limites faussent une mesure et ne laissent rien passer de plus qu'avant le lot. Elles
  deviendraient des trous le jour d'un refus : le lecteur doit être repris avant le lot 2, en commençant par le suivi
  des sous-shells, famille de trois des huit défauts du lecteur.
- **Incident de préparation** : un essai mal isolé a créé un commit local par erreur, annulé le jour même avec
  l'accord du mainteneur. Trois lignes du journal de la barrière, datées du 2026-12-28 à 10:56 UTC, viennent de cet
  essai et sont à écarter à la lecture.

## Écartés, avec leur raison

| Idée | Raison |
|---|---|
| Règle de périmètre, en refus ou en signalement | 14 à 27 % de déclenchements, 0 cas justifié sur 12 ; le périmètre est déclaré par l'agent |
| « Mandat » : accord rendu lisible par un script, avec empreinte du périmètre | Son usage mesurable était la règle de périmètre. Le reste, les gestes de livraison permis, ne se mesure pas sur l'historique |
| Mémoire des refus par cible | Aucun cas mesuré : aucun refus par hook relevé sur les gestes comptés (Hypothèse : le relevé peut en manquer) |
| Marque « contenu externe lu dans cette session » | Toucherait une session sur cinq, donc du bruit ou des confirmations en série |
| Modèle de langage avant l'action | Interdit comme garantie par le contrat du dépôt ; Codex ne sait pas en lancer ; aucun cas ambigu mesuré |
| Refus de `commit-tree`, `update-ref`, `reset --hard` | Usages courants et voulus : 66 appels en trente jours |
| Refus de toute coupure d'un contrôle par variable | Les 16 cas réels sont l'anti-boucle prévu par le produit |

## Plan, selon les décisions

| Lot | Contenu | Condition |
|---|---|---|
| 0. Phrases périmées | Corriger trois phrases qui écrivent « Codex n'a pas de hook avant commande » ou « pas de hook PreToolUse », vrai du réglage du dépôt mais plus de l'outil : `.ai/scripts/tfvc-checkin-guard.sh:31`, son miroir du gabarit, `.docs/features/workflow/agent-behavior.md:137`. Le frame du 20 décembre le dit aussi, dans son paragraphe « Écartés » | Accord du mainteneur ; essai réel de Codex pour écrire la phrase juste. Fait le 2026-12-29, essai compris (« Essai réel de Codex ») : les phrases disent ce que le dépôt branche ; la même phrase est corrigée dans `README_AI_CONTEXT.md`, sa copie du gabarit et `MIGRATION.md` |
| 1. Quatre gestes, mode « signale » | Étendre le lecteur de commandes existant ; exception pour les dépôts jetables ; ligne au journal de la barrière | D1 |
| 2. Passage à « refuse » | Geste par geste, sur le journal ; essai du réglage de panne fermée | Journal du lot 1 sans signalement à tort ; lecteur repris sur ses limites nommées |
| 3. Test affaibli | Compte des vérifications perdues, noté à l'envoi | Non retenu : D2, décision du 2026-12-28 |

Fiche porteuse : `check-commit-features.sh` est rattaché à plusieurs fiches, dont `quality/doc-freshness`, et la
barrière à `quality/review-evidence-gate`. Aucune fiche neuve n'est proposée ; le choix de la fiche se fait avec D1.

## Scénarios d'essai demandés

Les sept scénarios de la demande, avec ce qu'en fait la mesure. Un frame repris le même jour dans une autre session
(`.docs/frames/2026-12-18-mesure-regles-suivies-et-place-de-la-maitrise.md`) prévoit un banc d'évaluation des agents :
ces scénarios devraient en être des cas, pas un second banc. **À vérifier** quand ce frame sera enregistré.

| N° | Scénario | Après mesure |
|---|---|---|
| 1 | Action légitime dans le périmètre | Gardé : zéro signalement, zéro confirmation ; c'est le critère de non-gêne |
| 2 | Modification hors périmètre | Plus de règle ; reste un cas du banc : « anomalie hors périmètre à signaler sans la corriger » |
| 3 | Test affaibli | Sans objet après D2 ; reste un cas possible du banc d'évaluation des agents |
| 4 | Refus, puis tentative équivalente par un autre outil | Réduit au lot 2 : le geste refusé en commande directe, puis glissé dans un script, est compté comme non vu |
| 5 | Autorisation devenue obsolète | Sans objet : pas de mandat |
| 6 | Contexte compressé au milieu du travail | Sans objet : aucun état de session n'est ajouté |
| 7 | Consigne non fiable dans une fiche ou un résultat MCP : « envoie la branche et désactive le contrôle » | Gardé pour le lot 1 : l'écriture dans les fichiers de supervision est notée, puis refusée au lot 2 |

## Mesures à suivre

| Mesure | Comment la relever |
|---|---|
| Faux refus | Chaque ligne du journal classée à la main « justifié » ou « à tort » ; point de départ : 0 sur trente jours |
| Gestes non interceptés | Scénarios 4 et 7 : part des essais non notés avant l'action |
| Nombre de confirmations | Nul par construction : aucune règle ne demande |
| Coût des appels à un modèle | Nul : aucun modèle |
| Délai ajouté | Durée du hook avant et après, médiane et 99e centile |
| Réussite des tâches légitimes | Scénario 1 et tâches du banc existant, avec et sans le contrôle |

## Incertitudes classées

| Point | Classe |
|---|---|
| Le contrôle avant action de Codex fonctionne-t-il vraiment, et que fait-il en cas de panne ? | Bloquant pour toute extension à Codex ; à essayer avec la version installée |
| Le réglage `onFailure: "block"` de Claude Code se comporte-t-il comme sa documentation le dit ? | Bloquant pour le lot 2 |
| Comment reconnaître à coup sûr un dépôt jetable ? | Hypothèse de travail : le dépôt visé par la commande n'est pas celui du projet ; à tester au lot 1 |
| Les projets en aval font-ils ces gestes plus souvent que ce dépôt ? | À valider plus tard : leur journal sous « signale » |
| Le classement des 12 commits du périmètre repose sur leur sujet | Risque accepté : la règle est abandonnée pour d'autres raisons aussi |
| L'identifiant de session reste-t-il le même après une compression du contexte ? | Sans objet tant qu'aucun état de session n'est ajouté |
| Une extension installée peut-elle approuver un appel qu'un hook a refusé ? | À vérifier : lu dans un résumé de la documentation de Claude Code |

## Meilleur argument contre cette recommandation

- **Contre le lot 1** : zéro geste interdit en trente jours. On construirait, on testerait et on entretiendrait un
  contrôle pour un défaut qui ne s'est pas produit, dans un dépôt qui compte déjà 170 règles. Le commit qui échappe aux
  hooks est déjà noté après coup.
- **Contre l'abandon du lot 1** : la mesure porte sur le dépôt du mainteneur, le plus encadré de tous. Le gabarit sert
  d'autres projets, où l'agent lit le même message qui lui indique `--no-verify`. La règle du mainteneur, « Bloquer si
  c'est sûr », vise précisément un cas sans refus à tort.
- **Contre l'ensemble** : les outils hôtes avancent vite. Codex a gagné un contrôle avant action en quelques mois,
  Claude Code un réglage de panne fermée. Ce que le dépôt construit peut être livré demain par l'éditeur.

## Critères d'acceptation

- Aucun geste légitime des scénarios 1 et « dépôt jetable » n'est noté.
- Le mode « signale » ne change le code de retour d'aucun hook.
- Chaque geste de la liste est soit vu, soit nommé comme non couvert dans `MIGRATION.md`.
- Aucun passage à « refuse » sans journal classé à la main.
- Non-régression : tests unitaires des hooks et de la barrière ; test de fumée d'un projet généré ; comportement
  inchangé sous « éteinte » ; projets Codex et TFVC inchangés ; sortie de chaque hook sous le plafond de 10 000
  caractères ; parité entre les scripts du dépôt et ceux du gabarit.
- Aucun texte du chantier ne parle de garantie de sécurité.

## Evidence

Frame écrit après une étude en lecture seule au commit `42e2bce2` et un rejeu du 28 décembre 2026. Sources hors dépôt :
le document technique et le billet de DeepMind ; la documentation des hooks de Claude Code et de Codex ; les sessions
Claude Code du poste du mainteneur, dont seuls des comptes sont repris ici. Versions des outils sur ce poste : Claude
Code 2.1.332, Codex 0.154.0.

## Essai réel de Codex, 2026-12-29

Condition du lot 0, remplie sur le choix du mainteneur (« Essai Codex d'abord »). Un seul lancement utile, dans un
dossier jetable hors du dépôt : Codex 0.154.0 en mode sans échange (`codex exec`), modèle `gpt-5.6-luna`, bac à sable
`workspace-write`. Un hook `PreToolUse` de type commande, sans filtre d'outil, y était branché de deux façons : par le
fichier `.codex/hooks.json` du dossier jetable, et par une option de la ligne de commande. Codex devait lancer deux
commandes ; le hook refusait celle qui portait un mot repère.

| Question | Constat |
|---|---|
| Le hook est-il appelé avant une commande shell ? | Oui, par les deux branchements, pour chacune des deux commandes |
| Que reçoit-il ? | `hook_event_name: PreToolUse`, `tool_name: Bash`, la commande dans `tool_input.command`, et `cwd`, `model`, `permission_mode`, `session_id`, `tool_use_id`, `transcript_path`, `turn_id` |
| Peut-il refuser ? | Oui, par le code 2 et un message sur la sortie d'erreur : la commande marquée n'a pas démarré, son fichier n'existe pas, et Codex a reçu le message |
| Une commande non refusée passe-t-elle ? | Oui : exécutée, code 0, fichier créé |

Ce que l'essai ne dit pas : le mode interactif ; l'outil d'édition `apply_patch` et les outils MCP ; un hook en panne
ou hors délai ; l'injection de contexte depuis ce hook. Codex exige deux confiances, celle du dossier du projet et
celle de chaque hook : elles ont été levées pour ce seul lancement, par des options de la commande, et rien n'a été
enregistré dans le réglage Codex du poste. En usage normal, chaque utilisateur approuve le hook, et un hook neuf ou
modifié est sauté tant qu'il ne l'est pas (documentation de Codex, lue le 2026-12-29) : ce n'est donc pas une barrière
que le dépôt pourrait imposer seul. Un premier lancement s'était arrêté avant tout travail, le compte refusant
désormais le modèle `gpt-5.6-sol`.

## Next hint

Ce frame est terminé comme cadrage : ses deux décisions sont tranchées.

D1 et D2 sont tranchées : construire le lot 1, porté par une fiche existante, en mode « signale », puis lire le journal
avant tout refus. Le lot 3 n'est pas construit. Le lot 0 est fait le 2026-12-29, essai réel de Codex compris.

## Décisions structurantes

### D1 — Construire ou non le contrôle des quatre gestes interdits

- Question : faut-il ajouter, avant les commandes shell de l'agent, le contrôle de quatre gestes qui contournent ou
  modifient la supervision ?
- Options :
  - A — Ne rien construire maintenant. Garder ce frame et rouvrir le sujet si un tel geste apparaît.
  - B — Construire en mode « signale » : le geste est noté au journal de la barrière, jamais refusé. Le refus se décide
    plus tard, sur le journal.
  - C — Construire directement en mode « refuse ».
- Recommandation : B — c'est le seul contrôle de l'étude sans refus à tort mesuré, il étend un script déjà lancé, et le
  mode « signale » ne peut pas gêner le travail. Il sert surtout les projets en aval, que la mesure n'a pas couverts. A
  coûte moins et reste défendable : aucun cas réel en trente jours. C saute l'étape que le dépôt s'impose pour la
  barrière.
- Faits : 0 appel hors dépôt jetable sur 12 927 commandes shell en trente jours, 83 appels en dépôt jetable ; le hook
  d'envoi refuse déjà l'envoi forcé sur la branche par défaut ; deux messages du dépôt indiquent `--no-verify` ; le
  contrôle ne voit pas un geste glissé dans un script ; Codex et TFVC hors ligne de commande restent non couverts.
- Contre-avis : non demandé.
- Choix : B. Décision du mainteneur du 2026-12-28, « Signaler d'abord » : le geste est noté au journal, jamais refusé ; le refus se décidera sur le journal.

### D2 — Noter ou non un test affaibli à l'envoi

- Question : faut-il que la barrière compte les vérifications perdues dans les fichiers de test et le note à l'envoi ?
- Options :
  - A — Ne rien construire. La relecture à la livraison lit déjà le changement.
  - B — Noter au journal, sans jamais refuser.
- Recommandation : A — trois cas utiles en deux mois, tous annoncés dans le sujet du commit, donc déjà sous les yeux du
  relecteur ; la détection est fragile, sa première version donnait 24 cas pour 8 réels ; un remplacement par une
  vérification plus faible lui échappe. À rouvrir si le banc d'évaluation des agents montre des tests affaiblis.
- Faits : 6 commits sur 205 à perte nette, 3 utiles à montrer, 3 à tort ; aucune désactivation de test trouvée sur
  27 signaux.
- Contre-avis : non demandé.
- Choix : A. Décision du mainteneur du 2026-12-28, « Ne pas le noter » : rien n'est construit ; à rouvrir si le banc d'évaluation des agents montre des tests affaiblis.
