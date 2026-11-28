---
delta: sha256:50410492fd24e0e0023aee1e957fb593bf648b0ddd9a45e69c07383560374450
base:
head:
reviewer: codex
verdict: go
source: adverse-review
level: risky
mode: staged
crossed: yes
model: gpt-5.6-sol
effort: high
previous_delta: sha256:91a713fd1fa2f2736dcc8a2a1d7b7f487afc54bee6cbbe29af8a911e9ab8684d
---
**Go.** Les sept constats antérieurs sont levés. La relecture complète ne révèle aucun nouveau constat prouvé, bloquant ou non.

## Vérification des constats précédents

- **P1 — levé, major.** Preuve : l’appel d’ouverture de PR fournit les cinq variables et le titre préfixé dans `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:52`. Impact neutralisé : le scénario est reproductible. Validation : le résultat consigné vérifie chaque variable. **famille récurrente : les scénarios d’ouverture de PR doivent décrire toutes leurs entrées.**

- **P2 — levé, major.** Preuve : les empreintes des projets réels, les copies jetables et la vérification finale sont explicites dans `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:33-51`. Impact neutralisé : les projets réels restent en lecture seule. Validation : comparaison des empreintes avant et après. **famille récurrente : la frontière de lecture seule doit être explicite et vérifiable.**

- **P3 — levé, major.** Preuve : l’ancien `--open=` est clairement historique aux lignes 389-392 et explicitement refusé aux lignes 554 et 774 de `.docs/features/workflow/aic-dev-chantier-autonome.md`. Impact neutralisé : aucune procédure contradictoire ne reste normative. Validation : lecture croisée des trois passages. **famille récurrente : la fiche canonique ne doit pas conserver de procédure contradictoire.**

- **P4 — levé, major.** Preuve : V5 fixe les seuils de 5 et 30 secondes ainsi que le traitement d’un dépassement dans `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:59`. Impact neutralisé : le vert dépend d’un critère mesurable. Validation : les mesures consignées sont comparées aux seuils. **famille récurrente : un niveau ne peut être déclaré vert sans critère objectif.**

- **P5 — levé, minor.** Preuve : les champs `base:` et `head:` ne portent plus d’espace final dans `.docs/features/workflow/knowledge-rule-copy-campaign/review/2026-11-28-plans-validation.md:3-4` et `plans-validation-passage-2.md:3-4`. Validation : `git diff --cached --check` est vert. **famille récurrente : les preuves de revue doivent passer le contrôle de formatage.**

- **P6 — levé, major, ancien N1.** Preuve : V7b cible maintenant la fiche, impose `--staged --require-delta`, vérifie le nom de la preuve et couvre l’index vide ainsi que la preuve étrangère dans `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:51`. Impact neutralisé : aucun faux vert sur un delta vide ou une preuve étrangère. Validation : les trois contre-épreuves sont consignées sur cette ligne. **famille récurrente : les scénarios de validation doivent décrire toutes les préconditions et options empêchant un faux vert.**

- **P7 — levé, major, ancien N2.** Preuve : le plan copie `.copier-answers.yml`, crée un commit propre, exige un `copier update` réussi et recrée `.ai/neighbors.local` vers la copie voisine dans `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:39-48`. Impact neutralisé : la copie jetable est exécutable sans toucher aux projets réels. Validation : état Git propre, code nul et empreintes finales identiques. **famille récurrente : les scénarios de validation doivent décrire toutes les préconditions et options empêchant un faux vert.**

## Relecture du delta entier

Le passage des gros objets JSON par fichiers et entrée standard couvre `search`, `impacts` et `check-links --copies` dans `.ai/scripts/knowledge.sh:605-610`, `:749-750`, `:784-786` et `:864-866`. Le préfiltre conserve la lecture fine existante et traite explicitement les erreurs de lecture dans `.ai/scripts/knowledge.sh:1609-1626`. Le test dépasse les deux volumes recherchés et couvre les termes coupés et la casse dans `tests/unit/test-knowledge-large-index.sh:62-86`.

Reviewer effectif : Codex, reviewer délégué, sans délégation. Niveau attendu : `risky`, car le script couvert par la fiche modifie un contrat déclaré à `.docs/features/workflow/knowledge-rule-copy-campaign.md:27-29` et `:44-50`. Le calcul automatique a échoué faute de fichiers temporaires. Les tests dynamiques n’ont pas été relancés dans ce bac à sable. `bash -n`, `shellcheck -S error`, le contrôle du miroir et `git diff --cached --check` sont verts.

État : **Lecture terminée**.

Sources : fiches `workflow/knowledge-rule-copy-campaign`, `workflow/knowledge-business-rule-links`, `workflow/aic-dev-chantier-autonome` et `core/knowledge-source-contract` ; contrats de revue `application-review.md`, `common.md`, `smells.md`, `business.md`, `documentation.md` ; code et tests staged ; commandes ciblées de différence, vérifications statiques, état Git et tentatives de `review-delta.sh` et `review-level.sh`.

VERDICT: go