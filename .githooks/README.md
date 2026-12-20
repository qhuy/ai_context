# Git hooks — ai_context

Hooks locaux versionnés. À activer **une fois** par clone :

```bash
git config core.hooksPath .githooks
chmod +x .githooks/*
```

## Hooks inclus

- `commit-msg` → contrôles historiques via `.ai/scripts/check-commit-features.sh`, puis avertissement de revue :
  - Valide Conventional Commits (feat/fix/refactor/chore/test/docs/style/perf/ci/build/revert)
  - Bloque `feat:` si aucun fichier `.docs/features/**/*.md` n'est touché
  - Refuse une ligne ajoutée qui contient une clé secrète de forme connue (AWS, GitHub, GitLab, Anthropic, OpenAI,
    Stripe, Slack). Une valeur d'exemple porte `EXAMPLE`, `FAKE` ou `xxxx`. Un en-tête de clé privée est signalé.
  - Termine par la barrière de livraison, `.ai/scripts/check-delivery-barrier.sh` : elle affiche `BARRIERE: signale` quand une
    relecture manque pour ce contenu ou qu'une fiche liée a un blocage ouvert, et note chaque commit dans un journal
    commun aux copies de travail. Elle ne refuse rien, sauf si le projet pose `delivery.barrier: refuse` ; `eteinte` la coupe.
    Relevé : `bash .ai/scripts/check-delivery-barrier.sh report`.
  - Après succès des contrôles, appelle `.ai/scripts/check-review-evidence.sh --staged --warn`.
  - Si la preuve du changement indexé n’est pas validée, émet `AIC_REVIEW_WARNING:` sur stderr sans refuser le commit, même si le vérificateur manque ou échoue.
  - Une preuve de commit ne couvre pas en général le diff complet d’une PR ; voir le guide de migration pour la revue en mode intervalle.
- `pre-push` → refuse un envoi forcé qui réécrit, ou une suppression, sur la branche par défaut du dépôt distant.
  Cette branche est demandée au dépôt distant, jamais écrite en dur ; si elle reste inconnue, l'envoi est signalé.
  - Appelle ensuite la barrière de livraison, `.ai/scripts/check-delivery-barrier.sh pre-push` : pour les seuls commits que
    l'envoi ajoute au serveur, elle affiche `BARRIERE: signale` si une relecture manque, si une fiche liée est bloquée ou si
    aucun verdict vert de la suite de tests n'est mémorisé pour ce contenu, et note l'envoi au journal. Elle ne lance pas
    la suite et ne refuse rien, sauf sous `delivery.barrier: refuse`. Voir d'avance : `check --envoi`.
  - Barrière en panne : l'envoi passe sous `signale`, est refusé sous `refuse`, et refusé aussi quand le réglage ne se lit
    pas, y compris quand `.ai/scripts/_lib.sh` ne se charge pas. Le message dit quoi réparer ; `git push --no-verify`
    passe quand même, sans aucun contrôle de ce hook. Même règle au commit.
  - Le refus est écrit dans le hook : il tient même si la barrière manque. Une copie de travail dont `core.hooksPath`
    désigne un dossier sans ce `pre-push`, ou avec une version plus ancienne, n'a pas la barrière à l'envoi ;
    `aic.sh ship` l'affiche dans tous les cas.
- `post-checkout` → rebuild `.ai/.feature-index.json` après un switch de branche.
- `post-commit` → affiche et note au même journal un commit qui n'a pas passé la barrière (`--no-verify`, cherry-pick,
  revert, rebase) ; puis resynchronise `.ai/.docs-baseline.json` quand le mode « fiches hors VCS » est actif
  (`features.vcs_tracked: false`).
- `pre-commit` → auto-progression universelle (agent-agnostic) :
  - Dérive les features touchées depuis les fichiers stagés.
  - Invoque `.ai/scripts/auto-progress.sh` (même logique que le hook Claude `Stop`).
  - Re-stage les fiches modifiées ; un worklog n'est re-stagé que si sa feature
    est couverte par un fichier stagé dans ce commit.
  - Non bloquant (best-effort : toute erreur → exit 0).
  - Garantit que codex ou un humain en CLI bénéficient
    du même automatisme que Claude Code.
