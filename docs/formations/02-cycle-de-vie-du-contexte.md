# Point 2 — Cycle de vie du contexte pendant une session

> Support de projection. Le graphe montre ce qui entre dans la fenêtre de contexte de l'agent, à quel moment, par quel mécanisme, et ce qui bloque.
> Le graphe est écrit en Mermaid dans ce fichier ; il se rend sur GitHub et dans la plupart des éditeurs.
> Vérifié sur ai_context v1.15.0, configuration `.claude/settings.json` et scripts `.ai/scripts/` du 18 octobre 2026.

---

## Lecture du graphe

Quatre couleurs :

- **bleu** : du texte qui entre dans la fenêtre de contexte ;
- **rouge** : un hook, c'est-à-dire un script lancé automatiquement, qui injecte ou bloque ;
- **vert** : une écriture dans le dépôt (worklog, progression, index) ;
- **jaune** : une remarque à dire oralement.

Trois moments à distinguer :

1. **Le démarrage**, une seule fois : le Pack A. Instructions racine, index, état git, fichiers proches. Rien d'autre.
2. **Chaque tour**, à chaque message : le rappel des règles et l'inventaire des features actives sont réinjectés (texte court, partie dynamique recalculée). Pendant le tour, chaque édition de fichier passe par le hook avant outil, qui injecte la fiche couvrante une seule fois par session, puis un rappel d'une ligne. Chaque édition est notée par le hook après outil. À la fin du tour, la gate de documentation décide : doc fraîche, on archive ; doc périmée, l'agent est renvoyé travailler avec la raison.
3. **Le commit**, quel que soit l'outil : les hooks git refusent un commit dont un fichier couvert n'est pas accompagné de sa fiche ou de son worklog.

---

## Le graphe

```mermaid
flowchart TD
    classDef ctx fill:#e8f1fb,stroke:#3b6ea5,color:#0b2545
    classDef gate fill:#fdecec,stroke:#b23a3a,color:#4a0f0f
    classDef git fill:#eef7e9,stroke:#4f8a3c,color:#15330d
    classDef note fill:#fff8e1,stroke:#b8860b,color:#4a3800

    S([Ouverture de la session<br/>fenêtre de contexte vide]) --> A

    subgraph P["Pack A — lu une seule fois, au démarrage"]
        A["Instructions racine<br/>AGENTS.md via le shim CLAUDE.md"]:::ctx --> B[".ai/index.md<br/>table d'orientation"]:::ctx
        B --> C["git status<br/>+ fichiers proches de la tâche"]:::ctx
    end

    C --> T

    subgraph TOUR["Un tour = un message de l'utilisateur"]
        T["Message de l'utilisateur"] --> H1
        H1["Hook début de tour<br/>pre-turn-reminder.sh"]:::gate --> I1["Injecté à chaque tour :<br/>rappel des règles (texte fixe, moins de 2 ko)<br/>+ inventaire des features actives"]:::ctx
        I1 --> M{{"Le modèle réfléchit<br/>et choisit une action"}}

        M -->|"lecture ciblée"| OD["Chargé à la demande :<br/>règle de scope, workflow,<br/>quality gate près de DONE,<br/>fiche trouvée par features-search"]:::ctx
        OD --> M

        M -->|"éditer un fichier"| H2["Hook avant outil<br/>features-for-path.sh"]:::gate
        H2 --> D{"Fiche couvrante<br/>déjà injectée<br/>dans cette session ?"}
        D -->|"non"| I2["Corps complet de la fiche<br/>+ dépendances<br/>marqueur posé"]:::ctx
        D -->|"oui, fiche inchangée"| I3["Rappel d'une ligne"]:::ctx
        D -->|"oui, fiche modifiée"| I2
        I2 --> E["Édition du fichier"]
        I3 --> E
        E --> H3["Hook après outil<br/>auto-worklog-log.sh<br/>note le changement"]:::gate
        H3 --> M

        M -->|"git commit"| H4["Hook avant outil<br/>check-commit-features.sh"]:::gate
        H4 --> G1

        M -->|"réponse finie"| H5["Hook fin de tour<br/>stop-sequence.sh"]:::gate
        H5 --> Q{"Doc fraîche pour<br/>les fichiers modifiés ?"}
        Q -->|"non : bloqué, raison transmise"| M
        Q -->|"oui"| W["Worklog archivé<br/>progression mise à jour"]:::git
    end

    subgraph G["Hooks git — pour tous les outils et les humains"]
        G1["pre-commit<br/>avance spec → implement<br/>vide les worklogs en attente"]:::git --> G2{"commit-msg<br/>fiche ou worklog présent<br/>pour chaque fichier couvert ?<br/>lignes contractuelles ?"}:::gate
        G2 -->|"non"| R([Commit refusé])
        G2 -->|"oui"| G3["post-commit<br/>référence doc mise à jour"]:::git
    end

    W --> T2["Message suivant"] --> H1

    N1["La fenêtre ne se vide jamais pendant la session :<br/>tout ce qui est injecté ou lu y reste.<br/>Quand elle est pleine, l'outil résume (compaction)<br/>et seul le Pack A est relu tel quel."]:::note
    N2["Hors session : la mémoire du projet vit dans<br/>.docs/features (fiches + worklogs),<br/>relue au prochain démarrage par les hooks."]:::note
```

---

## Ce que le graphe ne montre pas (et c'est le plus important)

### 1. Les chargements à la demande sont faillibles

Le graphe montre une seule boîte « Chargé à la demande ». En pratique, l'agent décide lui-même de lire une règle de scope, un workflow ou la quality gate quand l'index le lui indique. Ce n'est **pas un hook** : c'est une lecture choisie, donc faillible.

- L'agent peut oublier de charger la fiche couvrante
- L'agent peut charger la mauvaise fiche (id similaire, scope mal nommé)
- L'agent peut charger une fiche périmée (modifiée après le dernier commit)
- Rien ne force la lecture — c'est une recommandation dans `.ai/index.md`

**Preuve dans le repo :** `.ai/index.md` (lignes 66-72) utilise le mot « seulement si », « quand », « dès qu'un fichier est identifié ». Ce sont des conseils, pas des ordres.

### 2. La compaction peut effacer tout le contexte injecté

Le graphe montre la compaction dans une note jaune. Ce n'est pas un détail : c'est le point de rupture.

Quand la fenêtre de contexte est pleine :
1. L'outil résume la conversation
2. Ce qui a été injecté (règles, fiches) **peut être perdu** dans le résumé
3. Le rappel est réinjecté au tour suivant (c'est la seule protection)
4. Les fiches doivent être rechargées à la demande (coûte en tokens, risque d'erreur)

**Ce que le repo dit :** « L'effet exact de la compaction sur les injections n'est pas documenté dans le projet : hypothèse à vérifier. »
→ **Ce n'est pas documenté. On ne sait pas ce qui survit et ce qui disparaît.**

### 3. La gate de fin de tour est aveugle

Le graphe montre `stop-sequence.sh` comme une gate à la fin du tour. Voici ce qu'il fait et ne fait pas :

**Ce qu'il fait :**
- Vérifie que la documentation est fraîche pour les fichiers modifiés
- Flush du worklog et de la progression
- Écrit un journal de pertinence

**Ce qu'il ne fait pas :**
- Ne vérifie pas les tests (c'est à l'agent de les lancer, pas au hook)
- Ne vérifie pas la preuve de revue (c'est `aic-ship` qui le fait)
- Ne vérifie pas la non-régression (idem, `aic-ship`)
- Ne vérifie pas le niveau de revue (idem)
- Ne vérifie pas que l'agent a bien étiqueté ses affirmations

**Preuve :** `check-review-evidence.sh`, `check-baseline-regression.sh`, `review-level.sh` sont tous appelés par `aic-ship`, pas par `stop-sequence.sh`. La gate de fin de tour ne contrôle qu'une chose : la fraîcheur.

### 4. Le hook git ne voit que le delta, pas l'historique

Le graphe montre le hook `commit-msg` comme un filtre binaire : doc présente ou non.

**Ce qu'il ne voit pas :**
- Les fichiers supprimés (un `touches:` qui pointe vers un fichier inexistant passe)
- Les fichiers renommés (le nouveau nom n'est pas dans `touches:`)
- Les imports qui ont été déplacés vers un autre fichier
- Les fichiers partagés qui ont changé sans être couverts par la bonne fiche

**Preuve dans le repo :** `check-feature-freshness.sh` (lignes 335-337) utilise `path_in_coverage_scope` pour filtrer les chemins « substantiels ». Les fichiers de config, les `.env`, les fichiers de tests isolés ne déclenchent pas le contrôle.

### 5. Codex, Cursor et Copilot ont des capacités réduites

Le graphe montre le cycle pour Claude Code (l'outil le plus équipé). Voici la réalité par outil :

| Fonctionnalité | Claude Code | Codex | Cursor / Copilot |
|---|---|---|---|
| Pack A | Oui (fichiers d'instructions) | Oui (fichiers d'instructions) | Oui (fichiers d'instructions) |
| Rappel à chaque tour | ✅ hook `UserPromptSubmit` | ✅ fichier de hooks généré | ❌ non |
| Injection fiche avant édition | ✅ hook `PreToolUse` | ❌ non | ❌ non |
| Worklog automatique | ✅ hook `PostToolUse` | ❌ non | ❌ non |
| Gate de fin de tour | ✅ hook `Stop` | ✅ fichier de hooks | ❌ non |
| Hooks git | ✅ `commit-msg` | ✅ `commit-msg` | ✅ `commit-msg` |
| Controle commit | ✅ hook `PreToolUse` Bash | ✅ fichier de hooks | ❌ non |

**Ce que ça signifie :** les protections sont différentes selon l'outil. Si votre équipe utilise Cursor ou Copilot, la majorité des mécanismes d'ai_context sont inopérants — seule la doc dans le dépôt et les hooks git restent actifs.

---

## Ce que le graphe cache (les vrais points de rupture)

### Le point de rupture n°1 : la fenêtre de contexte pleine

Quand la fenêtre est pleine, tout change :
- Ce qui a été injecté est perdu dans le résumé
- L'agent doit recharger la documentation à la demande
- Chaque relecture coûte en tokens
- L'agent peut ne pas relire la bonne fiche

**Ce qu'il faut faire :** si une session dépasse ~100 tours, arrêter et recommencer. Pas de mécanisme automatique pour ça dans ai_context.

### Le point de rupture n°2 : le commit `--no-verify`

Le seul mécanisme bloquant est le hook git. Il se contourne avec :
```bash
git commit --no-verify -m "mon message"
```
C'est documenté, jamais empêché. Un développeur motivé peut toujours livrer du code non documenté.

**Ce qu'il faut faire :** code review humain obligatoire avant merge. Le hook ne remplace pas la revue.

### Le point de rupture n°3 : l'agent qui invente sa fiche

Rien n'empêche l'agent de créer une fiche feature incorrecte :
- `touches:` qui ne couvre pas les fichiers modifiés
- Description qui ne correspond pas au code
- Worklog vide ou faux

`check-feature-freshness.sh` ne vérifie que la **présence**, pas le **contenu**.

**Ce qu'il faut faire :** lire la fiche avant de merger. Le script ne le fait pas.

### Le point de rupture n°4 : la preuve de revue trompeuse

Un développeur peut :
- Écrire `reviewer: codex` dans une preuve de revue qu'il a rédigée lui-même
- Copier-coller une ancienne preuve avec un nouveau delta (le sha256 ne matchera pas, mais le contenu trompeur sera lu par un humain)
- Mettre `verdict: go` sur un delta non relu

`check-review-evidence.sh` ne vérifie que le **format**, pas la **vérité**.

**Ce qu'il faut faire :** lire la revue avant de l'accepter. Le script ne le fait pas.

---

## Exercice pratique avec le kit de démo

### Atelier 2 — Voir le hook en action

1. Copier le kit, lancer `git init`, un commit initial, puis `bash install.sh`
2. Vérifier le hook : `ls -l .git/hooks/commit-msg` doit montrer un fichier exécutable
3. Modifier `app/payments.py` à la main
4. Faire `git add app/payments.py`, puis `git commit -m "feat: limite journalière"`
5. **Le hook refuse** — le commit est bloqué car aucune fiche ne couvre le fichier
6. Ajouter une entrée datée au worklog `payments-daily-limit.worklog.md`
7. Refaire `git add` + `git commit` : **le commit passe**

### Ce que l'exercice montre

- Le hook bloque ce qui est concret : du code modifié sans documentation
- Le hook ne bloque pas ce qui est abstrait : une fiche inexacte mais présente
- Le hook se contourne avec `--no-verify` (essayez-le après l'étape 5)

---

## Sources

- `.claude/settings.json` : événements `UserPromptSubmit` (rappel), `PreToolUse` sur `Write|Edit|MultiEdit` (fiche couvrante, nudge de consolidation) et sur `Bash` (contrôle de commit), `PostToolUse` sur `Write|Edit|MultiEdit` (journal automatique), `Stop` (séquence de fin)
- `.ai/scripts/stop-sequence.sh` : ordre gate de doc d'abord, puis flush du worklog, progression, journal de pertinence
- `.ai/scripts/features-for-path.sh` § Dédup d'injection par session : marqueur par fiche et date de modification sous `.ai/.session-injected-docs/<session>/`
- `template/.githooks/` : `pre-commit`, `commit-msg`, `post-commit`, `post-checkout`
- `.ai/index.md` : la page lue au démarrage, puis sa section « À lire seulement si la tâche le demande »
- `README.md` § Honnêteté runtime pour Codex, Cursor et Copilot
- `check-feature-freshness.sh` : 558 lignes, modes `--staged`, `--worktree`, `--base`/`--head`, `--strict`/`--warn`
- `check-review-evidence.sh` : 300 lignes, vérifie format et empreinte, pas justesse
- `check-commit-features.sh` : 221 lignes, vérifie présence de fiche, pas contenu
