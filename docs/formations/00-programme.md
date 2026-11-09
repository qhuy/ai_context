# Formation — Travailler avec l'IA selon ai_context

> Programme consolidé le 26 octobre 2026, aligné sur ai_context v1.15.0. Une journée, quatre supports de projection et un kit de démonstration. Public : développeurs, tech leads et product owners de l'équipe. Outil de référence pour le code : Claude Code.

## Supports

| Fichier | Rôle |
|---|---|
| `01-vocabulaire-et-techniques.md` | Sept sections : les mots, les techniques et pourquoi chacune existe (sections 1 à 5), ce qu'on n'utilise pas (6), ce qui ne marche pas assez (7), puis le résumé et le mémo. |
| `02-cycle-de-vie-du-contexte.md` | Le graphe de ce qui entre dans le contexte de l'agent, quand, par quel hook, ce qui bloque, ce que le graphe ne montre pas, et un exercice avec le kit. |
| `04-comment-marchent-les-scripts.md` | Un script de vérification expliqué à fond, celui qui refuse un commit, avec sa version en vingt lignes. |
| `05-risques-et-bons-reflexes.md` | Six risques de l'IA en général, chacun avec un cas, ce qu'ai_context fait ou non, et une règle d'équipe ; puis les cinq réflexes. |
| `demo-kit/` | Mini-projet autonome avec une couche ai_context simplifiée, sans le code source réel. |
| `formateur/` | Pour le formateur seulement : l'audit des techniques de vérification, et six réponses d'agent avec corrigés pour un atelier de revue (reporté en session 2, faute de temps sur la journée). Ne pas distribuer. |

## Déroulé

| Heure | Séquence | Support | Format |
|---|---|---|---|
| 9h00 – 9h15 | Accueil, attentes | | Plénière |
| 9h15 – 10h15 | **Vocabulaire et techniques** : sections 1 à 4 (l'agent, le contexte, les hooks, la mémoire du projet) | 01 | Questions au groupe, une notion à la fois |
| 10h15 – 10h30 | Pause | | |
| 10h30 – 11h00 | **Le cycle de vie du contexte** : le graphe commenté, puis ce qu'il ne montre pas | 02 | Projection, questions |
| 11h00 – 11h30 | **Comment marche un script de vérification** : le script qui refuse un commit, lu ligne à ligne, démonstration | 04 | Projection, démo en direct |
| 11h30 – 12h30 | **Atelier 1** : installer le kit, lire les trois fichiers d'entrée, lancer les trois commandes, dérouler l'exercice du support 02, corriger le bug des remises avec l'agent en suivant la fiche | kit, 02 § Exercice | Individuel, guidé |
| 12h30 – 13h30 | Déjeuner | | |
| 13h30 – 15h00 | **Atelier 2, fil rouge** : limite journalière de dépense. Cadrer, créer la fiche, implémenter, provoquer le refus de commit, relire, livrer | kit, `prompts-demo.md` | Binômes |
| 15h00 – 15h15 | Pause | | |
| 15h15 – 15h45 | **Déclarer terminé** : section 5 (preuve, preuve de revue, non-régression, développement autonome) | 01 | Questions au groupe |
| 15h45 – 16h30 | **Les risques de l'IA et les cinq réflexes** : six cas, une règle d'équipe par risque, puis les cinq réflexes | 05 | Cas commentés, discussion |
| 16h30 – 17h00 | **Ce qui ne marche pas assez** : section 7 du support 01, croisée avec les risques ; le formateur s'appuie sur l'audit du dossier `formateur/` | 01 § 7 | Discussion |
| 17h00 – 17h30 | Résumé de la session (support 01), engagements individuels, retours | 01 | Plénière |

## Ce que les participants doivent savoir faire à la fin

1. Nommer les techniques d'ai_context et dire quel défaut de l'agent chacune compense.
2. Dire ce qui entre dans le contexte de l'agent, à quel moment, et par quel mécanisme.
3. Ouvrir un script de vérification, dire ce qu'il lit, ce qu'il décide, ce qu'il renvoie, et le lancer à la main.
4. Exiger une étiquette sur toute affirmation (prouvé, hypothèse, à vérifier) et lire la ligne « Sources » d'une réponse.
5. Nommer les six risques de l'IA en général, la règle d'équipe qui répond à chacun, et les cinq réflexes.
6. Dérouler le flux complet sur une fiche : cadrer, documenter, implémenter, relire, livrer, sans contourner une gate.

## Préparation du formateur

- Copier le `demo-kit/` hors du dépôt source pour chaque participant, selon son README. Le dépôt source lui-même n'est pas montré.
- Avoir un projet réel équipé sous la main pour montrer en direct les hooks d'agent (le kit ne contient que le hook git).
- Relire l'audit du dossier `formateur/` et la section 7 du support 01 : ils se recoupent, et ce seront les premières questions des participants.
- Faire valider les règles d'équipe du support 05 marquées « à valider » par les responsables sécurité, données et juridique. Sans validation, les présenter comme propositions.
- Les deux hypothèses non confirmées des supports (absence de recherche vectorielle, effet de la compaction) sont marquées comme telles. Les confirmer ou les corriger avant la séance.

## Reporté à une session 2

Atelier de revue de réponses d'agent avec la grille (dossier `formateur/reponses-agent/`), sous-agents et délégation, choix du modèle et du coût, différences détaillées entre Claude Code, Codex, Cursor et Copilot, installation sur un projet existant et capture du savoir tribal avec `/aic-onboard`, mise à jour depuis le template.
