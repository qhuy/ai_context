# Point 1 — Les agents IA : limites, mécanismes, preuves

> Support d'animation. Une idée = trois minutes maximum.
> Chaque section commence par une question au groupe. On laisse répondre, puis on donne la réponse.
> Le détail technique est dans l'annexe formateur, à la fin. Ne pas la projeter.
> Dernière mise à jour : 18 octobre 2026, alignée sur ai_context v1.15.0.

---

## Comment utiliser ce support

- Projeter une section à la fois. Poser la question, attendre deux ou trois réponses, puis donner la réponse.
- Chaque section dit **ce que c'est**, **ce que ça fait**, **ce que ça ne fait pas**, et **où est la preuve dans le repo**.
- Si le groupe décroche, sauter la section. Le mémo final reprend l'essentiel.
- Durée visée : quarante-cinq minutes pour les sept sections, cinq minutes pour le résumé.
- Les exemples de code sont tirés du repo réel — on les lit ensemble quand c'est possible.

---

## Le fil conducteur

> **Question** : qu'est-ce qu'un agent IA fait mal, d'après votre expérience ?

Trois limites reviennent toujours :

1. Il ne connaît que ce qui est dans sa fenêtre de contexte à l'instant où il travaille.
2. Il ne garde rien d'une session à l'autre.
3. Il affirme avec la même assurance ce qu'il a vérifié et ce qu'il n'a pas vérifié.

Chaque mécanisme d'ai_context compense l'une de ces trois limites. On le rappellera à chaque section.

---

## Section 1 — Ce qu'est un agent IA

### Le modèle

> **Question** : quelle différence entre Claude dans l'application mobile et Claude dans Claude Code ?

Aucune au niveau du modèle : c'est le même programme, qui produit du texte à partir de texte. Ce qui change, c'est ce qu'on lui donne à lire et ce qu'on l'autorise à faire. Il existe plusieurs tailles de modèles : les petits sont rapides et peu coûteux, les grands raisonnent mieux et coûtent plus. On choisit le moins cher qui fait correctement le travail.

### La fenêtre de contexte

> **Question** : quand vous lui envoyez un message, que connaît le modèle de votre projet ?

Uniquement ce qui lui a été transmis dans la conversation : votre message, les fichiers lus, les résultats de commandes, les instructions ajoutées automatiquement. Cet ensemble s'appelle la **fenêtre de contexte**. Elle a une taille maximale, et tout ce qui y entre y reste jusqu'à la fin de la session.

**Ce que ça coûte :**
- Plus elle est chargée, plus c'est lent et cher (on paie en tokens).
- Plus elle est chargée, moins le modèle est précis.
- Quand elle est pleine, l'outil résume la conversation (compaction) — et ce qui a été injecté (règles, fiches) peut être perdu dans le résumé.

**Ce que le modèle ne dit pas :** il ne sait pas quand il approche de la limite. Il agit de la même façon en début et en fin de session, alors que le contexte disponible a changé drastiquement.

> ⚠️ **Ce qu'il faut retenir :** un agent ne connaît QUE ce qui a été explicitement mis dans sa fenêtre. Tout le reste n'existe pas pour lui.

### La mémoire entre sessions

> **Question** : demain, que saura l'agent de ce que vous avez décidé avec lui aujourd'hui ?

Rien, sauf si c'est écrit quelque part qu'il relira. Pour nous, cet endroit est le dépôt : versionné, relu, lisible par n'importe quel outil.

**Ce que ai_context fait :** il impose que la connaissance du projet vive dans le dépôt (`AGENTS.md`, fiches dans `.docs/features/`, worklogs). Pas dans la mémoire d'un outil, pas dans un fil de discussion.

**Ce que ai_context ne fait pas :** il ne vérifie pas que l'agent a bien lu la documentation avant de commencer. Il la met à disposition, mais la lecture est faillible (l'agent peut oublier, ne pas trouver, lire la mauvaise version).

### L'hallucination

> **Question** : quelle affirmation d'un agent vous a déjà coûté du temps ?

Le cas typique : « les tests passent » alors qu'aucun test n'a été lancé. Le modèle produit une affirmation plausible mais fausse, sur le même ton qu'une vraie. Ce n'est pas un bug qu'on corrige, c'est une propriété du modèle. La réponse est côté méthode : on vérifie, ou on exige la preuve.

**Règle ai_context :** toute affirmation de l'agent est étiquetée **prouvé**, **hypothèse**, ou **à vérifier**. Jamais sans étiquette.

> ⚠️ **Ce qu'il faut retenir :** l'hallucination n'est pas un bug. C'est le comportement normal d'un modèle. On ne la combat pas en demandant à l'agent d'être plus prudent — on la combat en exigeant la preuve.

---

## Section 2 — Donner le bon contexte au bon moment

### Un seul fichier d'instructions

> **Question** : si chaque outil IA a son propre fichier de règles, que se passe-t-il au bout de six mois ?

Les fichiers divergent et plus personne ne sait lequel fait foi. ai_context n'en garde qu'un, `AGENTS.md`, à la racine. Les autres fichiers d'instructions, comme `CLAUDE.md`, se résument à une ligne qui renvoie vers lui. Ce fichier de redirection s'appelle un **shim**.

**Exemple dans le repo — `CLAUDE.md` :**
```
# Tu DOIS lire .ai/index.md avant toute action.
```
Le vrai fichier, lu par Claude Code, est `.ai/index.md`.

**Ce que ça ne garantit pas :** un développeur peut créer un `CLAUDE.md` local avec des règles contradictoires. Le shim est un contrat, pas un mécanisme bloquant.

### Le Pack A — ce que l'agent lit au démarrage

> **Question** : faut-il que l'agent lise tout le dépôt avant de commencer ?

Non. Ce serait lent, cher, et il se perdrait. Au démarrage, il lit quatre choses uniquement :

1. Votre demande
2. `.ai/index.md` (l'index du dépôt)
3. `git status --short` (l'état du dépôt)
4. Les fichiers d'implémentation les plus proches, trouvés par une recherche ciblée

Tout le reste (règles, fiches, procédures) est chargé plus tard, seulement quand un signal concret le justifie. C'est le **contexte léger**.

**Exemple dans le repo — `.ai/index.md` (lignes 11-22) :**
```
## Pack A — always load
Lire uniquement ceci au démarrage :
- Requête utilisateur.
- Ce fichier (.ai/index.md).
- git status --short.
- Fichiers d'implémentation les plus proches, trouvés par rg ciblé.
```

**Ce que ça ne garantit pas :** le Pack A est une recommandation dans un fichier. L'agent peut ignorer cette recommandation et lire davantage. Sur les outils qui supportent les hooks (Claude Code), le rappel est réinjecté à chaque tour. Sur les autres (Cursor, Copilot), c'est juste un fichier.

### Le scope — une tâche, un domaine

> **Question** : que pensez-vous d'un commit qui touche le back, le front et la base de données en même temps ?

Difficile à relire et à annuler. L'agent a la même tendance. Règle : une tâche travaille dans un seul domaine, qu'on appelle le **scope** (back, front, core…). Quand la tâche déborde, l'agent s'arrête et le signale via un **HANDOFF**.

**Ce que ça ne garantit pas :** le HANDOFF est un bloc de texte produit par l'agent. Il n'y a pas de mécanisme qui FORCE l'arrêt. L'agent peut ignorer son propre HANDOFF et continuer.

### Les règles propres au projet — l'overlay

> **Question** : ai_context est le même kit pour tous les projets. Où écrit-on ce qui est vrai uniquement pour le vôtre ?

Dans `.ai/project/`, un dossier que la mise à jour du kit n'écrase jamais. On y met :
- La liste des domaines et l'emplacement de leurs fichiers
- Les conventions locales (migrations, dossiers générés)
- Ce qu'on ne peut pas déduire du code (pourquoi tel module existe, quelles options sont interdites)

**Ce que ça ne garantit pas :** si personne n'écrit les règles locales, il n'y a rien à lire. L'overlay est un contenant vide par défaut — il ne protège pas contre l'ignorance.

---

## Section 3 — Rendre les règles obligatoires

### Un hook, c'est quoi ?

> **Question** : si on écrit « ne pas commiter sans tests » dans le fichier d'instructions, est-ce respecté ?

Pas de façon fiable. L'agent lit la règle, puis la perd au fil de la session, ou juge qu'elle ne s'applique pas au cas présent. Pour qu'une règle tienne, il faut un mécanisme qui s'exécute **sans lui demander son avis**. Ce mécanisme s'appelle un **hook**.

**Deux familles de hooks dans ai_context :**
- Les hooks de l'outil : lancés par Claude Code à certains événements (début de tour, avant un outil, avant un commit, fin de tour)
- Les hooks git : lancés par git à chaque commit, quel que soit l'outil, même si c'est un humain qui commit

Le fonctionnement interne de ces scripts (ce qu'ils lisent, ce qu'ils décident, ce qu'ils renvoient) est détaillé au point 4, avec une version en vingt lignes à lire ligne à ligne.

### Hook git — la fraîcheur (l'exemple concret)

> **Question** : comment s'assurer que la documentation reste d'accord avec le code ?

**Exemple dans le repo — `.ai/scripts/check-commit-features.sh` (lignes 138-170) :**

```bash
# ─── feat: → fiche feature obligatoire ET pertinente ───
if [[ "$type" == "feat" ]]; then
  ...
  if [[ -z "$staged_feature_docs" ]]; then
    echo "❌ Commit 'feat:' sans fichier feature dans le delta"
    exit 1
  fi
```

Avant d'accepter un commit `feat:`, le script vérifie qu'au moins un fichier de documentation (`features/<scope>/<id>.md` ou `.worklog.md`) a été ajouté au même commit. Sinon : **commit refusé**.

**Ce que le script fait :**
- Vérifie qu'une fiche existe et couvre les fichiers modifiés
- Compare les chemins dans `touches:` avec les fichiers stagés
- Utilise un index JSON précalculé (`.ai/.feature-index.json`) pour mapper fichiers → fiches

**Ce que le script NE fait pas :**
- Ne vérifie pas le contenu de la fiche — une fiche vide ou incorrecte passe
- Ne vérifie pas que `touches:` est complet — si un fichier important manque, ça passe
- Ne vérifie pas que la fiche a été lue par l'agent — juste qu'elle existe dans le delta
- Ne vérifie pas l'historique — seulement ce qui est dans le commit actuel
- **Se contourne avec `git commit --no-verify`** (documenté mais pas empêché)

> ⚠️ **Ce qu'il faut retenir :** le hook force la présence de la doc, pas sa qualité. Une doc périmée est pire qu'une absence de doc, car l'agent lui fait confiance.

### Hook outil — l'injection avant édition

> **Question** : comment rappeler une règle à un agent qui ne la garde pas en tête ?

Un hook ajoute du texte à la conversation sans que personne ne l'écrive. C'est une **injection**.

**Exemple dans le repo — `.claude/settings.json` :**

À chaque événement `PreToolUse` sur `Write|Edit|MultiEdit`, le script `features-for-path.sh` :
1. Cherche quelle fiche couvre le fichier édité
2. Vérifie si elle a déjà été injectée cette session
3. Si non : injecte le corps complet de la fiche
4. Si oui (fiche inchangée) : injecte un rappel d'une ligne

**Ce que ça fait :** l'agent a la fiche pertinente sous les yeux avant de modifier un fichier.

**Ce que ça ne garantit pas :**
- 87% des injections de fiches sont des doublons sur une session de 2529 tours
- L'agent peut lire la fiche et ignorer son contenu
- La fiche est injectée dans la fenêtre de contexte — si celle-ci est pleine, la fiche peut être perdue lors de la compaction
- Seuls Claude Code et (partiellement) Codex supportent ces hooks d'outil. Cursor et Copilot n'ont que les fichiers d'instructions.

### Ce qui se passe pendant un tour (en deux minutes)

> Je demande à l'agent de corriger un bug. Avant que mon message parte au modèle, un premier hook ajoute le rappel des règles. L'agent décide de modifier un fichier : un deuxième hook ajoute la fiche qui décrit ce fichier. Il corrige, il lance le commit : le hook de git vérifie que la fiche accompagne le code, sinon le commit est refusé. Il a fini et veut me répondre : un dernier hook vérifie que la documentation est à jour ; si elle ne l'est pas, il le renvoie travailler. Je n'ai rien demandé de tout ça.

---

## Section 4 — Écrire la mémoire du projet

### La fiche feature

> **Question** : quand vous reprenez un sujet laissé par un collègue il y a trois mois, qu'avez-vous besoin de trouver ?

Ce que la fonctionnalité fait, où elle en est, quels fichiers elle concerne, et par où reprendre. C'est le contenu d'une fiche feature : un fichier Markdown par fonctionnalité, rangé par domaine.

**Exemple dans le repo — `.docs/features/core/aic-surface-canonical.md` :**
- 206 lignes
- Frontmatter avec `id`, `scope`, `title`, `status`, `depends_on`, `touches:`, `keywords:`
- Corps avec résumé, objectif, périmètre, invariants, décisions, contrats, validation, risques, historique
- 66 entrées de worklog dans le `.worklog.md` associé

**Ce que ça fait :** une source de vérité structurée, lisible par l'agent ET par l'humain.

**Ce que ça ne garantit pas :**
- L'agent peut lire une fiche périmée (modifiée hors de son contrôle)
- La fiche est un fichier comme un autre — elle peut être incorrecte, contradictoire, ou incomplète
- Il n'y a pas de validation sémantique du contenu de la fiche (seulement du format)

### Le lien entre la fiche et les fichiers — `touches:`

> **Question** : comment un script peut-il savoir que `orders.py` et la fiche « total des commandes » parlent de la même chose ?

Parce que la fiche le déclare, dans son en-tête, à la ligne `touches:`. C'est la liste des fichiers qu'elle couvre. Si l'un de ces fichiers change sans que la fiche ou son worklog change aussi, le hook refuse le commit. C'est la **fraîcheur**.

**Exemple dans le repo — `.docs/features/core/aic-surface-canonical.md` (lignes 7-28) :**
```yaml
touches:
  - README_AI_CONTEXT.md
  - PROJECT_STATE.md
  - MIGRATION.md
  ...
touches_shared:
  - CHANGELOG.md
  - README.md
  - copier.yml
```

**Ce que ça fait :** un lien explicite entre code et documentation.

**Ce que ça ne fait pas :**
- Ne vérifie pas que `touches:` est complet — si un fichier important n'est pas listé, il ne sera pas protégé
- Ne vérifie pas que les chemins correspondent vraiment aux fichiers existants
- `touches_shared` est advisory (plus restrictif avec `freshness.shared_exact_policy=all`)

### Le HANDOFF

> **Question** : l'agent travaille sur le back et découvre que la cause est dans le front. Que doit-il faire ?

S'arrêter et le dire. Il produit un HANDOFF : un bloc qui indique le domaine d'origine, le domaine cible, l'état du travail et les fichiers touchés. Puis il attend.

**Ce que ça ne garantit pas :** le HANDOFF est un bloc de texte. L'agent peut l'écrire et continuer quand même. Il n'y a pas de mécanisme qui empêche physiquement la poursuite.

### Le frame — cadrer avant de coder

> **Question** : combien de temps consacrez-vous à cadrer avant de coder ?

Le frame est un document court produit avant d'écrire du code : la demande examinée, les impacts, la recommandation. Dix minutes de cadrage évitent souvent une heure de code dans la mauvaise direction.

---

## Section 5 — Déclarer « terminé »

### Prouvé, hypothèse, à vérifier

> **Question** : quelle différence entre « les tests passent » et « j'ai lancé `python -m unittest`, six tests, zéro échec » ?

La seconde est vérifiable. Règle : toute affirmation de l'agent est **prouvée** (fichier + ligne, commande + sortie), **hypothèse** (l'agent n'a pas vérifié), ou **à vérifier** (l'agent a des raisons de croire mais pas de preuve).

### La preuve de revue (l'exemple le plus concret)

> **Question** : une revue faite hier matin vaut-elle encore après les trois commits de l'après-midi ?

Non. Chaque revue est déposée comme un fichier avec l'**empreinte exacte** du changement relu. Au moment de livrer, un script vérifie que l'empreinte correspond au changement courant.

**Exemple dans le repo — `.docs/features/core/aic-surface-canonical/review/2026-10-18-a092d6bd.md` :**
```yaml
delta: sha256:a092d6bd8fb7a97c7eb3385f1dbbbe13d97951398443038aa5398f7d774b5bac
reviewer: codex
verdict: go avec réserves
source: adverse-review
level: risky
model: gpt-5.6-sol
```

**Ce que le script `check-review-evidence.sh` fait :**
- Calcule l'empreinte sha256 du delta courant (`delta-fingerprint.sh`)
- Cherche une revue dont le champ `delta:` correspond exactement
- Vérifie que l'en-tête a les 6 champs obligatoires (delta, base, head, reviewer, verdict, source)
- Vérifie que le reviewer est valide (codex|claude|debate)
- Vérifie que le verdict est valide (go|go avec réserves|blocked)
- Vérifie que le niveau de la preuve couvre le niveau exigé par le delta

**Ce que le script NE fait PAS :**
- Ne vérifie **pas** que les constats de la revue sont vrais ou pertinents
- Ne vérifie **pas** que le reviewer a effectivement lu le delta
- Ne vérifie **pas** que le modèle utilisé est approprié
- Accepte une revue écrite par un humanoïde avec `reviewer: codex` — pas de vérification d'identité

**Ce que la revue réelle montre (lignes 18-48 du fichier) :**

Le reviewer (Codex) a trouvé :
1. **Sévérité major** : l'état du parc cible le mauvais tag (documenté avec preuves : `CHANGELOG.md:30-34`, `.ai/scripts/aic-release.sh:171-190`)
2. **Sévérité major** : des capacités créées sans fiche de capacité (documenté avec preuves : `.ai/rules/utility-reuse.md:48-65`)
3. **Sévérité minor** : expansion de motifs non neutralisée dans un script Bash (documenté avec reproduction)
4. **Sévérité minor** : migration contradictoire dans le journal de release

> ⚠️ **Ce qu'il faut retenir :** la preuve de revue est le mécanisme le plus avancé d'ai_context. Elle lie une revue à un delta exact. Mais elle ne vérifie que le FORMAT de la revue, pas sa JUSTESSE.

### La non-régression

> **Question** : un test rouge sur votre branche, est-ce forcément votre faute ?

Pas toujours. Avant de livrer, la suite complète de tests est lancée sur la branche. Si elle est rouge, elle est relancée sur la base pour comparer. Résultat : tout va bien, défaut préexistant, régression, ou non concluant.

**Ce que ça ne garantit pas :**
- La commande de test est configurée manuellement dans le projet (`quality.full_test_cmd`)
- Si elle est mal configurée ou absente, le gate passe sans rien faire
- Les tests existants peuvent couvrir 0% du code modifié

### Le développement autonome

> **Question** : jusqu'où laisseriez-vous un agent aller seul ?

ai_context s'arrête juste avant le merge. La commande `/aic-dev` prend une fiche cadrée et enchaîne sans arrêt humain : branche, plan, tests, code, gate, revue, commit, push, pull request. Elle **ne merge jamais**.

**Cas d'arrêt listés (ce sur quoi ça s'arrête) :** secret détecté, changement trop volumineux, verdict contradictoire, dépendance nouvelle, tests introuvables, budget de corrections épuisé.

**Ce qui n'est pas listé (ce sur quoi ça NE s'arrête pas) :**
- Un test qui passe mais avec des warnings
- Un fichier qui a été renommé mais pas déplacé
- Une importation qui change de comportement à l'exécution
- Une dépendance qui a une CVE connue
- Une règle de lint qui a été ignorée

> ⚠️ **Ce qu'il faut retenir :** l'autonomie n'est pas la confiance. C'est une liste de conditions vérifiées par des scripts, avec un humain au bout. Mais cette liste n'est pas exhaustive.

---

## Section 6 — Ce qu'ai_context n'utilise PAS (et ne remplacera pas)

> **Question** : à votre avis, qu'est-ce qu'ai_context n'utilise pas, alors qu'on en parle beaucoup ?

Laisser le groupe proposer, puis dérouler :

- **Pas de connecteurs externes par défaut** (MCP). Un script local est préféré à un service opaque.
- **Pas de gros fichier d'instructions.** Trois pages relues à chaque message coûtent cher et deviennent vite fausses.
- **Pas d'outil de tickets intégré.** On lie Jira/Linear par référence, on ne les remplace pas.
- **Pas de documentation écrite automatiquement.** ai_context force la fraîcheur, il ne la rédige pas à votre place.
- **Pas de recherche par similarité** dans les fiches. Métadonnées + texte suffit.
- **Pas de merge par un agent.** Même en mode autonome, la pull request est ouverte, jamais fusionnée.
- **Pas de promesse que tous les outils font pareil.** Claude Code a tous les hooks, Codex presque tous, Cursor et Copilot n'ont que les hooks git et les fichiers d'instructions.

---

## Section 7 — Ce qui ne marche pas assez (l'honnêteté)

C'est la section la plus importante. Voici ce que le repo fait mal, ou pas assez, ou cache.

### 1. Les hooks se contournent

Le seul mécanisme bloquant est le hook git `commit-msg`. Il se contourne avec :
```bash
git commit --no-verify -m "mon message"
```
C'est documenté, jamais empêché. Un développeur motivé peut toujours livrer du code non documenté.

### 2. La fraîcheur vérifie la présence, pas la qualité

`check-feature-freshness.sh` vérifie que la fiche et le worklog sont dans le delta. Il ne vérifie pas :
- Que la fiche décrit correctement le code
- Que le worklog est à jour
- Que `touches:` couvre tous les fichiers concernés
- Que la fiche n'est pas contradictoire avec le code

### 3. La preuve de revue ne vérifie pas la revue

`check-review-evidence.sh` vérifie que :
- L'en-tête a les 6 champs obligatoires
- L'empreinte du delta correspond
- Le niveau et la source sont valides

Il ne vérifie pas :
- Que le reviewer a vraiment lu le code
- Que les constats sont justes
- Que le reviewer a testé les changements
- Que la revue n'est pas un copier-coller d'une autre

### 4. Les scripts bash sont lisibles, et inégalement testés

Les gates sont en bash. C'est lisible (on peut lire le code), mais la couverture par les tests est inégale. Mesure du 26 octobre 2026 sur le dépôt source :

- 68 scripts dans `.ai/scripts/`, 97 tests unitaires dans `tests/unit/`, lancés en parallèle par `tests/run-unit-tests.sh` ;
- 37 scripts sur 68 ont un test unitaire dédié qui porte leur nom ; 64 sur 68 sont au moins exercés par un test ;
- les vérificateurs qui bloquent (fraîcheur, empreinte du delta, preuve de revue, non-régression, revue adverse) font partie des scripts testés ;
- les quatre scripts sans aucun test sont des outils de maintenance du dépôt source (audit des fiches, cohérence de release, miroir runtime et template, rapport d'usage), pas des gates.

Reste vrai : si un script bash plante pour une raison non prévue (outil absent, sortie illisible), le comportement dépend de ce que l'auteur a prévu. Les scripts récents choisissent l'erreur explicite plutôt qu'un résultat par défaut (le niveau de revue, par exemple), mais ce n'est pas uniforme sur les 68. Le nombre d'étapes du test de fumée `tests/smoke-test.sh` reste à vérifier.

### 5. La compaction de contexte peut tout effacer

Quand la fenêtre de contexte est pleine, l'outil résume la conversation. Ce qui a été injecté (règles, fiches) peut être perdu dans le résumé.
- Le rappel est réinjecté à chaque tour, mais pas les fiches
- L'effet exact de la compaction sur les injections n'est **pas documenté** dans le projet
- C'est une **hypothèse**, pas un fait vérifié

### 6. L'agent peut ignorer ses propres règles

Les règles dans `AGENTS.md` sont des recommandations, pas des ordres :
- L'agent peut produire un HANDOFF et continuer
- L'agent peut étiqueter « prouvé » sans avoir lancé de commande
- L'agent peut lire une fiche et ne pas l'appliquer
- Le seul vrai blocage vient des hooks (et ils se contournent)

### 7. La surface d'erreur est invisible

Quand un gate bloque, le message d'erreur est technique (bash, jq, awk). Un développeur junior peut ne pas comprendre pourquoi son commit est refusé. Le script dit « commit refusé » mais pas toujours « comment corriger ».

### 8. Ce qui est caché : les cas non listés

aic-dev s'arrête sur une liste fermée de cas. Mais :
- Une CVE dans une dépendance → passe
- Un changement de signature API non documenté → passe
- Un impact sur les performances non mesuré → passe
- Un effet de bord sur un module non testé → passe

---

## Résumé de la session

### Trois limites de l'agent

1. Il ne connaît que sa fenêtre de contexte
2. Il ne garde rien d'une session à l'autre
3. Il affirme sans distinguer ce qu'il a vérifié

### Les mécanismes d'ai_context

1. **Le bon contexte au bon moment** : un seul fichier d'instructions, Pack A réduit, scope par tâche
2. **Des règles obligatoires** : hooks de l'outil et de git, injectent et bloquent quand la doc n'est pas à jour
3. **La mémoire dans le dépôt** : fiche par fonctionnalité, reliée à ses fichiers, avec un worklog

### Ce qu'il faut retenir, en cinq règles

1. **Un commit `feat:` sans fiche feature = refusé** (mais `--no-verify` contourne)
2. **Toute affirmation = prouvé / hypothèse / à vérifier** — jamais sans étiquette
3. **La preuve de revue est liée à un sha256** — si le delta change, la preuve expire
4. **Un hook git bloque, mais se contourne** — la confiance finale est humaine
5. **L'autonomie n'est pas la confiance** — c'est une liste de conditions, pas exhaustive

### Ce qu'il ne faut PAS croire

- « Le hook garantit que la doc est à jour » → il garantit qu'elle est présente, pas qu'elle est correcte
- « La preuve de revue garantit que le code est revu » → elle garantit que la revue existe, pas qu'elle est juste
- « aic-dev ne fait rien de dangereux » → il s'arrête sur une liste, pas sur toutes les choses dangereuses
- « Les tests prouvent que le code est correct » → ils prouvent que le code passe les tests existants, pas qu'il est correct
- « L'agent ne merge jamais » → vrai, mais il push, il ouvre une PR, et la PR peut être mergeée par quelqu'un

---

## Mémo d'une page

**Trois limites :** fenêtre de contexte bornée, pas de mémoire entre sessions, hallucination inhérente.

**Trois réponses d'ai_context :**
1. Le bon contexte au bon moment (Pack A, scope, overlay)
2. Des règles obligatoires (hooks, injections, gates)
3. La mémoire dans le dépôt (fiches, worklogs, freshness)

**Avant « terminé » :** prouvé/hypothèse/à vérifier, preuve de revue avec empreinte sha256, tests de non-régression. Et personne ne merge sans un humain.

**Ce qui manque :** hooks contournables, fraîcheur sans vérification de qualité, revue sans vérification de justesse, tests peu couverts, cas non listés, compaction destructrice.

**Pour le code :** Claude Code (le seul qui supporte tous les hooks d'outil).

**Pour les devs :** vérifiez toujours, doutez toujours, testez toujours. L'agent est un outil, pas une autorité.

---

## Annexe formateur — détails et sources

### Hooks d'agent, tels que configurés (`.claude/settings.json`)

- **Début de tour** (`UserPromptSubmit`) : lance `pre-turn-reminder.sh` (rappel des règles)
- **Avant outil** (`PreToolUse`) sur `Write|Edit|MultiEdit` : lance `features-for-path.sh` (injection de fiche)
- **Avant outil** (`PreToolUse`) sur `Bash` : lance `check-commit-features.sh` (contrôle de commit)
- **Après outil** (`PostToolUse`) sur `Write|Edit|MultiEdit` : alimente le worklog automatique
- **Fin de tour** (`Stop`) : lance `stop-sequence.sh` (gate de doc, puis archivage)

### Hooks git, tels que livrés par le template (`template/.githooks/`)

- **pre-commit** : fait avancer l'état d'une fiche de « spécifiée » à « en cours »
- **commit-msg** : refuse le commit si un fichier couvert n'est pas accompagné de sa fiche ou de son worklog
- **post-commit** / **post-checkout** : reconstruisent l'index

### Coût du rappel réinjecté à chaque tour

```bash
bash .ai/scripts/pre-turn-reminder.sh | wc -c   # 1918 octets
```

Fiche : `workflow/pre-turn-reminder`. L'idée que la répétition aide après une compaction est une hypothèse, non documentée.

### Déduplication de session

Le corps d'une fiche injectée avant édition ne part qu'une fois par session. Le script pose un marqueur dans `.ai/.session-injected-docs/<session>/`. Les éditions suivantes reçoivent une ligne de rappel. Une fiche modifiée est réinjectée.

Motivation mesurée : sur une session de 2529 tours, 87% des injections de fiches étaient des doublons. Fiche : `core/session-injection-dedup`.

### Trois caches à distinguer

1. **Index des fiches** (`.ai/.feature-index.json`) : accélère les recherches, ne remplace pas la fiche
2. **Déduplication de session** : fiches avant édition, une fois par session
3. **Mise en cache du prompt** chez le fournisseur du modèle : réduit le prix, ne fait rien mémoriser

### Protocole d'échange

Le script reçoit sur son entrée un document structuré (nom de l'outil, chemin, identifiant de session) et renvoie du texte dans un champ « contexte additionnel », ou une décision « bloquer » avec une raison.

Codex a un fichier de hooks généré par ai_context. Cursor et Copilot : fichiers d'instructions, hooks git, checks seulement.

### Non-objectifs

- `.ai/guardrails.md` § Non-goals (tickets, spec-driven, runtime, génération de doc, parité)
- `.ai/workflows/mcp-policy.md` (MCP opt-in)
- `README.md` § FAQ (gros fichier d'instructions)
- Absence de recherche vectorielle et de modèle sur mesure

### Sources des exemples cités

| Concept | Fichier du repo | Lignes |
|---|---|---|
| Check freshness commit | `.ai/scripts/check-commit-features.sh` | 138-170 |
| Check freshness complet | `.ai/scripts/check-feature-freshness.sh` | 558 (tout) |
| Check preuve de revue | `.ai/scripts/check-review-evidence.sh` | 300 (tout) |
| Exemple preuve de revue | `.docs/features/core/aic-surface-canonical/review/2026-10-18-a092d6bd.md` | 50 |
| Exemple fiche feature | `.docs/features/core/aic-surface-canonical.md` | 206 |
| Pack A | `.ai/index.md` | 11-22 |
| Shim | `CLAUDE.md` | 1 |
| Rappel coût | `.ai/scripts/pre-turn-reminder.sh` | 1918 octets |
