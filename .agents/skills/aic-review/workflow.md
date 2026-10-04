# Workflow — aic-review

**Goal** : aider à relire le changement courant avant commit, review ou PR, avec
une revue applicative métier quand le delta touche du code produit.

## Actions

1. Lire `.ai/index.md`.
2. Lire `.ai/quality/QUALITY_GATE.md`.
3. Lire `.ai/review/application-review.md` et `.ai/agent/response-style.md` (la restitution de la revue suit le contrat de restitution).
4. Exécuter `bash .ai/scripts/review-delta.sh --staged` si des fichiers sont
   staged, sinon `bash .ai/scripts/review-delta.sh`.
5. Si une base/head est fournie, exécuter aussi
   `bash .ai/scripts/pr-report.sh --base=<base> --head=<head>`.
6. Pour les chemins significatifs du delta, charger les fiches avec
   `bash .ai/scripts/features-for-path.sh <path> --with-docs`.
7. Si la review révèle du code orphelin, une fiche stale, ou une demande
   explicite de rétro-doc/resync, lire `.ai/workflows/feature-audit.md` pour
   router la suite. Rester en lecture seule : pas de `--apply`, pas de création
   de fiche depuis `aic-review`.
8. Calculer le niveau de revue exigé : `bash .ai/scripts/review-level.sh` (avec `--staged` ou `--base=<ref> --head=<ref>` selon le périmètre relu) rend `REVIEW_LEVEL: trivial|standard|risky reasons=…`, jamais abaissé. Le nommer dans la restitution. `risky` : seul un débat AI Debate arbitré (procédure `aic-dev`, étape 5) vaut preuve ; la passe adverse ci-dessous reste une revue utile mais `aic-ship` la refusera. `standard` : la passe adverse déposée avec `--out` suffit. `trivial` : une relecture en session déposée (`source: session`, `level: trivial`) suffit.
9. Demander la revue à l'IA adverse : celle qui n'a pas produit le delta.
   - Session Claude : `bash .ai/scripts/adverse-review.sh --adverse=codex`
   - Session Codex : `bash .ai/scripts/adverse-review.sh --adverse=claude`
   Ajouter `--staged` ou `--base=<ref> --head=<ref>` selon le périmètre relu.
   Si le delta a été écrit par l'autre IA (l'agent en session n'en est pas
   l'auteur), la relecture est déjà croisée : passer `--adverse=self` pour la
   garder en session plutôt que de la renvoyer à l'auteur du code.
   - `ADVERSE_REVIEW: ok` : lire la revue dans le fichier `out`, puis vérifier
     chaque constat contre le code avant de l'endosser. Le verdict reste celui
     de cette session. Si la ligne porte `integrite=modifiee`, signaler à
     l'utilisateur que le dépôt a changé pendant la revue.
   - `ADVERSE_REVIEW: fallback` : faire la revue en session et annoncer le repli
     en une ligne avec sa raison (une revue en session ne vaut preuve que pour un
     delta `trivial`).
   Pour que la revue vaille preuve auprès d'`aic-ship`, la déposer dans le
   dossier de la fiche : créer `.docs/features/<scope>/<id>/review/` puis
   ajouter `--out=.docs/features/<scope>/<id>/review/<AAAA-MM-JJ>-<8 premiers
   caractères de l'empreinte>.md`, l'empreinte étant celle que rend
   `bash .ai/scripts/delta-fingerprint.sh [--staged]`. La ligne `ok` porte
   `delta=` ; l'en-tête de la preuve porte le `level:` calculé ; `aic-ship` refuse
   `GO` si la preuve ne correspond plus au delta ou ne couvre pas le niveau exigé.
   Détail du contrat : section « Reviewer adverse » de
   `.ai/review/application-review.md`.
10. Charger seulement les modules `.ai/review/*` pertinents selon
   `.ai/review/application-review.md`.
11. Produire un verdict `go`, `go avec réserves` ou `blocked`, en nommant le
    niveau de revue et le reviewer effectif.

## Déclenchement autonome

- L'agent peut lancer `aic-review` quand un delta applicatif est prêt à passer en
  `review` ou touche une surface risquée.
- Avant `aic-ship`, une revue du delta exact est exigée : `aic-ship` refuse `GO`
  sans preuve déposée pour l'empreinte courante et au niveau exigé
  (`check-review-evidence.sh`).
- Ne jamais déclencher cette revue depuis le hook `Stop`.

## Format

Utiliser le format défini dans `.ai/review/application-review.md`.

Lecture seule. Ne pas corriger dans ce skill.

Discipline de preuve (`.ai/workflows/evidence-discipline.md`) : chaque risque, constat ou fonctionnement affirmé est prouvé (source citée) ou étiqueté Hypothèse / À vérifier ; jamais d'affirmation nue.
