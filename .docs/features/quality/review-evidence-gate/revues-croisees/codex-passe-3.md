# Revue croisée Codex — passe 3 — 2026-10-04 (gpt-6-astra, lecture seule)

VERDICT: blocked — le contrôle de revue peut précéder une modification du contenu indexé, puis laisser produire `GO`.

- **A — FERMÉ.** Chaque déclaration est analysée et comparée à l’en-tête : [check-review-evidence.sh:116](.ai/scripts/check-review-evidence.sh:116) et [ligne 205](.ai/scripts/check-review-evidence.sh:205). Miroir [template:116](template/.ai/scripts/check-review-evidence.sh.jinja:116) identique. Vérification en mémoire : `blocked — raison` suivi de `go` conserve les deux verdicts ; déclaration vide et `go-ish` donnent `?`, ensuite refusé.
- **B — FERMÉ.** Le delta vide obligatoire est refusé avec code 1, vérifié en mémoire : [script:144](.ai/scripts/check-review-evidence.sh:144). La clôture contrôle tout le non-commité : [feature-done:46](.ai/workflows/feature-done.md:46), [miroir:46](template/.ai/workflows/feature-done.md.jinja:46). Le ship utilise `--staged --require-delta` : [workflow:19](.agents/skills/aic-ship/workflow.md:19). Les deux variantes de skills et leurs miroirs concordent.

**Nouveau constat — Sévérité : major.**

**Preuve.** [aic-ship:19](.agents/skills/aic-ship/workflow.md:19) vérifie la revue, puis lance la suite complète et produit `GO` sans nouvelle vérification ([lignes 26–31](.agents/skills/aic-ship/workflow.md:26)). La suite s’exécute dans le dépôt courant ; son code 0 suffit à rendre `BASELINE: ok` ([script:137](.ai/scripts/check-baseline-regression.sh:137)). Même séquence dans le [template:26](template/.agents/skills/aic-ship/workflow.md.jinja:26).

**Impact.** Contre-exemple déduit directement du code : une suite régénère puis indexe un fichier déjà revu et termine avec succès. Le workflow autorise alors `GO` pour ce nouveau contenu sans revue correspondante. Le contrôle ultérieur des seuls noms de fichiers ne détecte pas cette modification ([workflow:33](.agents/skills/aic-ship/workflow.md:33)).

**Correction.** Vérifier à nouveau la preuve après la suite complète et juste avant le commit.

**Validation.** Ajouter une suite témoin qui modifie et indexe un fichier, puis réussit : le ship doit rendre `NO-GO` avec `stale`. Ce scénario avec écritures n’a pas été exécuté pendant cette passe en lecture seule.