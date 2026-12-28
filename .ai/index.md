# Règles du projet — ai_context

> Template copier pour industrialiser le contexte des agents IA

Cette page suffit pour commencer. Un fichier `.ai/` cité ailleurs mais absent appartient à un module non installé :
ne le cherche pas.

## Avant de modifier

- Lire `.ai/project/index.md` s'il existe : les règles propres à ce projet. Il dit seul quoi charger d'autre sous
  `.ai/project/`.
- Chercher ce qui est déjà décidé : `bash .ai/scripts/features-search.sh -- <mots>`, ou pour un fichier
  `bash .ai/scripts/features-for-path.sh <chemin> --with-docs`. Les fiches `.docs/features/<domaine>/<sujet>.md`
  portent les décisions, les essais écartés et le point de reprise.
- Si la demande contredit une décision écrite, le dire avec sa raison et demander confirmation avant de modifier.
- Réutiliser ce qui existe avant de créer une fonction ou un script : `.ai/rules/utility-reuse.md`.

## En modifiant

- Pour un défaut : trouver la cause, puis corriger aussi les autres endroits qui ont le même défaut.
- Rester dans la demande.

## Avant de finir

- Ajouter ou adapter un test, puis lancer les tests de ce qui a changé.
- Changement de comportement : l'essayer pour de vrai avant de le dire terminé, par la commande que l'utilisateur lancera.
- Mettre à jour la fiche concernée ou son journal `<sujet>.worklog.md` ; fiche neuve : partir de `.docs/FEATURE_TEMPLATE.md`.
- Lancer `bash .ai/scripts/check-feature-freshness.sh --worktree --strict` : il nomme les autres fiches à compléter.
  Avant un commit, le relancer avec `--staged` après `git add` : il regarde alors aussi les tests et le `CHANGELOG.md`.
- Commit seulement si la demande le dit, message en français : `feat:`, `fix:`, `docs:`… Un `feat:` contient sa fiche.
- Dire ce qui n'a pas été vérifié.

## Travail important

Réécrire ou retirer un ensemble de règles ou de fonctions, migrer, toucher aux données, à la sécurité ou à un contrat public.
Jamais pour une correction ou un ajout isolé.

1. Lister les besoins avant la solution (demande, fiches, retours passés, usages) ; écrire dans la fiche ce que devient chacun.
2. Fixer d'avance des essais joués avant et après ; ce qui baisse est remis.
3. Faire chercher les oublis par un agent qui n'a pas écrit le plan, à défaut une session neuve, et le dire.
4. Rendre un seul plan court et une seule décision ; un oubli découvert ramène au point 1. Aucun arrêt de plus en chantier autonome.

## À lire seulement si la tâche le demande

- Rien trouvé par les fiches : `bash .ai/scripts/docs-search.sh --json --stage features --term <terme>`, puis `--stage other-docs`.
- Mots du framework : `GLOSSARY.md`. Cadre produit, non-objectifs : `.ai/guardrails.md`. Fichiers à ne pas lire d'office : `.ai/context-ignore.md`.
- Règles d'un domaine : un seul fichier, `.ai/rules/<domaine>.md`, parmi `core`, `quality`, `workflow`, `product`.
- Question, décision, défaut à corriger, sous-agent à lancer : `.ai/agent/*.md`, `.ai/workflows/subagent-contract.md`.
- Cadrer, documenter, reprendre : skills `aic-*`, procédures `.ai/workflows/`. Recherche approfondie, types de commit, choix du domaine : `.ai/workflows/recherche-documentaire.md`.
- Livrer (commit, PR, fiche close) : skill `aic-ship`, `.ai/workflows/quality-gate.md`.
- Relire un changement : skill `aic-review`, contrat `.ai/review/application-review.md`.
- Règle métier écrite, appliquée ou partagée entre dépôts : `.ai/workflows/business-knowledge.md`.
- Mener une fiche cadrée jusqu'à la PR : skill `aic-dev`, `.ai/workflows/dev.md`.
- Modules installés, et comment en ajouter ou en retirer : `bash .ai/scripts/aic.sh modules`.
