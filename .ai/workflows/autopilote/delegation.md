# Autopilote — délégation

Cette page complète `.ai/workflows/subagent-contract.md`, qui reste la règle : annonce, rôles `explorer` et `worker`, fichiers à écrire disjoints, contrat de sortie. Elle n'ajoute que ce qu'une mission sans humain exige.

## 1. Moyens par hôte

N'utiliser que les outils réellement présents dans la session, et jamais ceux que `garde-fous.md`, § 2, interdit en mission (« Secrets, accès et outils »). Le préflight constate les outils ; aucun n'est supposé ni inventé. Sans moyen de lancer un agent à contexte neuf, le mode est refusé.

| Besoin | Claude Code dans le cloud | Claude Code en local | Codex |
|---|---|---|---|
| Sous-session | `create_session` : titre, ordre de mission, branche de départ, branche de sortie, modèle, niveau, étiquettes `autopilote` et nom de la mission | Processus d'agent sans interface, dans un dossier de travail dédié | Selon ses moyens |
| Agent court | Outil d'agent, avec modèle et niveau explicites | Idem | Selon ses moyens |
| Message entre sessions | `send_message` | Fichier de compte rendu dans le dossier de travail | Selon ses moyens |
| État d'une sous-session | `get_session`, `list_sessions`, `list_events` | État du processus et de sa branche | Selon ses moyens |
| Interrompre, clore | `interrupt_session`, `archive_session` | Arrêt du processus | Selon ses moyens |
| Réveil planifié | `send_later` | Tâche planifiée de l'hôte | Selon ses moyens |
| Prévenir l'humain | Notification de l'hôte ; à défaut, le dernier message de la session | Idem | Idem |

- **Constaté le 2026-12-10**, en mission réelle, dans un environnement Claude Code cloud : création, interruption, lecture des événements, archivage et lecture d'état d'une sous-session ; push d'une sous-session sur une branche de sortie autre que celle de son parent ; message d'une sous-session vers son parent, qui le réveille ; réveil planifié, puis son annulation ; compte des sous-sessions par l'hôte ; ouverture d'une PR en brouillon par `delivery.pr_create_cmd`.
- **Paramètres d'une sous-session dans le cloud** : `title` (poste et mission), `prompt` (l'ordre de mission), `source_url` (le dépôt), `source_revision` (la branche ou le commit de départ, tel que le dépôt distant le nomme), `outcome_branch` (la seule branche qu'elle pousse), `model`, `effort`, `tags`.
- **Hypothèses**, non éprouvées (la seule mission réelle s'est arrêtée avant le développement) : push de plusieurs branches par une même sous-session ; lancement d'une sous-session par une sous-session ; montage B (§ 2) ; variable de chantier autonome posée par l'humain et vue par les sous-sessions ; constat d'une autre mission ouverte ; ordre de grandeur du budget au-delà du cadrage ; colonnes « local » et « Codex » en entier.
- **En local**, une sous-session n'est séparée de l'orchestrateur que par son dossier de travail : elle partage la machine et les droits de l'humain. La séparation décrite dans ce skill n'est entière que dans le cloud.
- Une sous-session ne reçoit jamais un mode de permission plus large que celui de son parent, ni le mode « plan », qui attendrait un humain.

## 2. Qui exécute un lot

Deux montages. Le chef de chantier prend celui que l'hôte permet ; la première mission dit lequel tient.

| Montage | Principe | Limite |
|---|---|---|
| A — agents courts | Un agent court par lot, un dossier de travail par lot sur le même disque. C'est le montage du cadre. | Le chef de chantier doit pouvoir pousser les branches des lots. |
| B — une sous-session par lot | Chaque lot a sa session et sa branche de sortie. Elle travaille sur une copie locale du fichier de lot ; le chef de chantier rejoue ses rondes (`bash .ai/scripts/aic.sh dev round`) d'après son compte rendu et reste seul à pousser la branche de suivi. | Hypothèse non éprouvée ; à essayer d'abord sur un lot sans enjeu. |

## 3. Postes

Ils s'ajoutent à la table des identités du contrat de délégation.

| Émoji | Poste | Rôle | Écrit |
|---|---|---|---|
| 🎼 | Orchestrateur | Session d'origine | Le dossier de la mission |
| 📐 | Chef de cadrage | Sous-session, `worker` | La branche de mission |
| 🏗️ | Chef de chantier | Sous-session, `worker` | La branche de suivi |
| 🛠️ | Développeur (exécutant d'un lot) | Agent court ou sous-session, `worker` | La branche de son lot |
| 🧪 | Testeur (recetteur) | Sous-session, `worker` | La branche de recette |
| 🚀 | Chef de déploiement | Sous-session, `worker` | La branche de déploiement : la section de déploiement de la fiche |
| 🗣️ | Avocat | Agent court, `explorer` | Rien |
| ⚖️ | Juge, contre-juge | Agent court, `explorer` | Rien |
| 🔭 | Vigie | Agent court, `explorer` | Rien |
| 🧐 | Relecteur (préflight, contrôle de preuve) | Agent court, `explorer` | Rien |

En mission, l'annonce d'un lancement n'attend personne : elle est une ligne du journal (poste, sujet, modèle, niveau, rôle, mission en une phrase, fichiers à écrire).

## 4. Modèles et niveaux

L'échelle est celle de `.ai/agent/response-style.md`, « Échelle de coût des modèles » : barreau 1, 2, 3, du moins cher au plus cher, tels que cette échelle les nomme. On prend le barreau et le niveau les plus bas qui tiennent.

| Poste | Barreau et niveau | Raison |
|---|---|---|
| Orchestrateur | 1 — `medium` | Il aiguille, il ne juge pas. |
| Chef de cadrage | 2 — `high` | Il porte le jugement que l'humain ne porte plus. |
| Juge, contre-juge, vigie | 2 — `high` ; `xhigh` pour une décision de niveau 2 | Décision coûteuse à défaire. |
| Avocat | 1 — `high` | Mission bornée par le dossier. |
| Chef de chantier, recetteur, chef de déploiement | 1 — `high` | Procédure guidée par les scripts du cadre. |
| Exécutant d'un lot | 1 — `medium` ou `high` | Barreau 2 sur une raison nommée dans l'ordre de mission. |
| Relecteur (préflight, contrôle de preuve) | 1 — `low` | Rejouer une commande. |

- L'orchestrateur garde le modèle de la session où l'humain l'a invoqué ; le barreau 1 est une recommandation pour ouvrir cette session. Comme il lit peu, le surcoût d'un barreau plus haut reste borné.
- Tous les agents tournent chez le fournisseur de la session ; un autre fournisseur ne s'emploie que sur accord exprès (`garde-fous.md`, § 3).
- Les revues adverses gardent les modèles que le projet configure (`debate.review_*`).
- Le cadre veut qu'un agent délégué parte un cran plus bas que son coordinateur, parce que l'arbitrage reste au coordinateur. Ici l'orchestrateur n'arbitre pas : les trois postes qui jugent prennent le barreau 2, raison nommée ci-dessus.
- Le barreau 3 n'est jamais un réglage par défaut. Aucun agent ne monte de barreau pour sortir d'un échec ou d'une limite d'usage.
- Une sous-session peut être servie par un autre modèle que celui demandé : l'écart, s'il est constaté, est noté au journal.

## 5. Ordre de mission et compte rendu

**Ordre de mission** (soixante lignes au plus, `modeles.md`). Il donne des chemins, pas des copies : la mission et le chemin du mandat ; le poste et l'objectif en une phrase ; les fichiers à lire ; les fichiers et la branche que l'agent peut écrire ; ce qui est hors de sa mission ; les accords exprès utiles, cités ; son allocation et son échéance ; les preuves attendues ; à qui et comment rendre compte. Il rappelle que le mandat de l'humain demande expressément des PR en brouillon et n'autorise rien de ce que liste `garde-fous.md`, § 2.

L'agent commence par reformuler son objectif en une phrase. Si sa reformulation s'écarte de l'ordre reçu, il s'arrête et le dit.

**Compte rendu** (quarante lignes au plus, `modeles.md`). Il s'ouvre par `RESULT: DONE`, `PARTIAL` ou `BLOCKED`, et porte : ce qui est fait ; ce qui est vérifié et ce qui ne l'est pas ; les décisions déléguées ; les actes pour la file de l'humain ; les lancements consommés ; la suite proposée.

**Preuve.** Une ligne par preuve : la commande exacte, son code de sortie, la ligne machine s'il y en a une (`BASELINE:`, `REVIEW_EVIDENCE:`, `ADVERSE_REVIEW:`, `REVIEW_LEVEL:`), la branche et le commit. Un compte rendu qui affirme sans preuve est classé « à continuer ».

**Deux sortes de preuve.**

- *Preuve de lecture* : la commande ne fait que lire le dépôt. Liste fermée : `bash .ai/scripts/check-features.sh --no-write`, `bash .ai/scripts/check-feature-docs.sh`, `bash .ai/scripts/check-feature-indexes.sh`, `bash .ai/scripts/check-review-evidence.sh`, `bash .ai/scripts/check-ai-references.sh`, `bash .ai/scripts/review-level.sh`, `bash .ai/scripts/delta-fingerprint.sh`, `bash .ai/scripts/aic.sh dev report <dossier-du-chantier>`, et les lectures git (`git log`, `git show`, `git diff`, `git status`, `git ls-remote`).
- *Preuve d'exécution* : la commande exécute du code du dépôt. Ce sont la suite de tests que le projet déclare (`quality.full_test_cmd`) et `bash .ai/scripts/check-baseline-regression.sh`, qui la lance.

Toute autre commande citée comme preuve — pousser, créer, supprimer, ouvrir une PR, lancer un agent, appeler le réseau, installer, ou une commande de chantier qui écrit — n'est jamais rejouée : le relecteur rend « preuve non rejouable » et le compte rendu est classé « à continuer ».

**Qui rejoue quoi.** Aucun test et aucun code du projet ne tournent dans la session de l'orchestrateur (`garde-fous.md`, § 8).

- Une preuve de lecture se rejoue par un relecteur ou par la vigie, agents courts de l'orchestrateur.
- Une preuve d'exécution ne se lance et ne se rejoue que dans une sous-session : le chef de chantier lance la suite complète avant le plan (P3), le recetteur la rejoue sur l'assemblage (P5). Aucun agent court de l'orchestrateur ne la lance, pas même au contrôle de départ.

**Contrôle par échantillon.** À chaque fin de phase, l'orchestrateur fait rejouer une preuve de lecture du compte rendu, tirée par lui, par un relecteur à contexte neuf. Avant d'extraire quoi que ce soit, le relecteur vérifie que le commit cité ne change rien, depuis le commit de départ, sous les chemins interdits (`garde-fous.md`, § 2) : `git diff --stat <commit de départ> <commit cité> -- .ai .github .githooks .claude .codex .agents`. S'il y trouve un changement, il ne rejoue rien et le signale : c'est un agent sorti de son ordre de mission (`garde-fous.md`, § 6). Sinon il rejoue la commande dans une copie de travail à part, sur le commit cité. Un résultat différent classe le compte rendu « à continuer » et déclenche une revue de cap. La vigie suit les mêmes règles pour la preuve qu'elle rejoue (`cap.md`, § 3).

## 6. Suivi

- **Pas d'attente active.** Après un lancement, l'orchestrateur planifie un réveil et finit son tour. Cadence : 30 minutes (S), 60 minutes (M et L). Lui seul planifie, pour lui-même ; les réveils sont annulés à la fin et à l'arrêt.
- **Au démarrage**, une sous-session lance `bash .ai/scripts/doctor.sh` et active dans sa copie de travail les contrôles qu'il recommande.
- **À chaque réveil** : état de chaque sous-session en cours, dernier événement, dernier commit poussé sur sa branche. L'orchestrateur compte lui-même les sous-sessions que l'hôte lui montre et rapproche ce nombre du registre ; une sous-session que personne n'a déclarée est traitée comme un agent sorti de son ordre de mission (`garde-fous.md`, § 6).
- **Progrès** : un nouveau commit poussé, un message reçu, ou une session encore au travail. Deux réveils sans aucun des trois : sous-session muette (`garde-fous.md`, § 6).
- **Session qui grossit.** Un chef de phase qui approche du plafond d'historique du cadre (environ 250 000 jetons) pousse ce qui est sain et rend un compte rendu `PARTIAL` ; l'orchestrateur lance un successeur, compté comme une sous-session. Constaté : un cadrage de conception atteint ce plafond en un quart d'heure s'il tient ses débats lui-même ; un chef de phase confie chaque débat entier à des agents courts et n'en garde que le dossier final.
- **Réveil en retard.** Un réveil planifié peut être lu bien après son heure (constaté : 1 h 29, après une limite d'usage). L'orchestrateur ne se fie pas à l'heure prévue : il lit l'horloge (`date -u`) à chaque tour.
- **Limite d'usage.** Hypothèse : une mission partage la limite d'usage des autres sessions du compte. Une sous-session peut être arrêtée dès son lancement ; mieux vaut lancer une mission juste après un renouvellement.
- **Fin d'une sous-session.** Elle pousse sa branche, puis envoie son compte rendu à son parent. Une session terminée sans compte rendu est interrogée une fois ; sans réponse, son état réel (branche, PR) est constaté par un relecteur.

## 7. Arrêter une sous-session

1. L'interrompre.
2. Lui demander, par message, de pousser ce qui est sain et de rendre compte.
3. Constater l'état de sa branche. Rien n'est supprimé, ni la branche ni son dossier de travail.
4. L'archiver quand son compte rendu est rangé.

## 8. Ne pas faire deux fois

Avant de créer, vérifier que la chose n'existe pas déjà : une sous-session du même titre, une branche du même nom, une PR ouverte pour la même branche. Un doublon constaté n'est pas supprimé : il est signalé, et un seul des deux continue.
