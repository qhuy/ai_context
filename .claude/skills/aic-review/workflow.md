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
8. Calculer le niveau de revue exigé. `risky` préfère un débat à deux ; si un seul fournisseur répond, une passe adverse du même agent dans un contexte neuf vaut preuve avec `review_note: revue non croisée`. `standard|trivial` utilisent la même passe, croisée si possible. Le modèle et le niveau de réflexion de chaque fournisseur suivent ce niveau : le script prend le premier candidat de l'agent dans `debate.review_<niveau>` (modèle léger pour une revue mineure, intermédiaire pour une revue standard) ; ne passer `--model` que sur une raison nommée.
9. Demander la revue à l'autre fournisseur, avec repli automatique sur l'auteur.
   - Auteur Claude : `bash .ai/scripts/adverse-review.sh --author=claude --adverse=codex`
   - Auteur Codex : `bash .ai/scripts/adverse-review.sh --author=codex --adverse=claude`
   Ajouter `--staged` ou `--base=<ref> --head=<ref>` selon le périmètre relu.
   `--adverse=self --author=<agent>` force un nouvel appel du même fournisseur,
   sans historique ; il est marqué « revue non croisée ».
   Revue de vérification : après une correction, ajouter
   `--previous=<preuve précédente>`. Le relecteur vérifie chaque constat précédent,
   classe tout nouveau bloquant (introduit par la correction, révélé par elle,
   manqué au premier passage) et rattache chaque constat à une famille ; le delta
   complet est relu et le niveau exigé ne baisse jamais. Boucle bornée : une
   revue, au plus une ronde de correction, puis arrêt humain (second `blocked`).
   - `ADVERSE_REVIEW: ok` : lire la revue dans le fichier `out`, puis vérifier
     chaque constat contre le code avant de l'endosser. Le verdict reste celui
     de cette session.
     Avant de corriger un constat endossé, appliquer « Corriger un défaut » de
     `.ai/agent/posture.md` : la « correction attendue » du relecteur est une
     piste, et une « famille récurrente » déclenche le seuil de recul.
   - `ADVERSE_REVIEW: fallback` : aucune revue exploitable ; ne jamais rendre
     `go` depuis une sortie vide, tronquée ou en erreur.
   Sur toute ligne `ok` ou `fallback`, si `integrite=modifiee` ou
   `integrite=inconnue`, prévenir l’utilisateur du changement observé ou du
   relevé incomplet, puis vérifier l’état du dépôt avant d’agir. Un relevé
   inconnu ne vaut jamais une intégrité intacte.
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
