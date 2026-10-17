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
  - Après succès des contrôles, appelle `.ai/scripts/check-review-evidence.sh --staged --warn`.
  - Si la preuve du changement indexé n’est pas validée, émet `AIC_REVIEW_WARNING:` sur stderr sans refuser le commit, même si le vérificateur manque ou échoue.
  - Une preuve de commit ne couvre pas en général le diff complet d’une PR ; voir le guide de migration pour la revue en mode intervalle.
- `post-checkout` → rebuild `.ai/.feature-index.json` après un switch de branche.
- `post-commit` → resynchronise `.ai/.docs-baseline.json` quand le mode « fiches
  hors VCS » est actif (`features.vcs_tracked: false`). No-op sinon.
- `pre-commit` → auto-progression universelle (agent-agnostic) :
  - Dérive les features touchées depuis les fichiers stagés.
  - Invoque `.ai/scripts/auto-progress.sh` (même logique que le hook Claude `Stop`).
  - Re-stage les fiches modifiées ; un worklog n'est re-stagé que si sa feature
    est couverte par un fichier stagé dans ce commit.
  - Non bloquant (best-effort : toute erreur → exit 0).
  - Garantit que codex ou un humain en CLI bénéficient
    du même automatisme que Claude Code.
