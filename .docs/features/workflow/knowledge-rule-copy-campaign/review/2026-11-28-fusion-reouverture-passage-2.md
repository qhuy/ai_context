---
delta: sha256:2a277aeca40d7a715ffbff0da96fd12c16054157b30850c4b1f73a9db716b035
base:
head:
reviewer: codex
verdict: go
source: adverse-review
level: trivial
mode: staged
crossed: yes
model: gpt-5.6-sol
effort: high
previous_delta: sha256:97b4d23e2e7e57483b41a5cb6a40352886ea521ee453093d4e915d3f0ae158b8
---
**Go.** Les huit constats de la revue précédente sont levés. La relecture du delta staged entier ne révèle aucun nouveau constat, bloquant ou non.

## Vérification des constats précédents

### P1 — levé

- **Sévérité :** major.
- **Preuve :** le scénario d’ouverture de la demande de fusion fournit les cinq variables requises et impose le préfixe du titre dans `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:52`.
- **Impact :** le risque d’un scénario incomplet ne subsiste plus.
- **Correction attendue :** aucune correction supplémentaire.
- **Validation :** inspection des entrées et du résultat consigné dans le scénario V7c.
- **famille récurrente : les scénarios d’ouverture de PR doivent décrire toutes leurs entrées.**

### P2 — levé

- **Sévérité :** major.
- **Preuve :** les empreintes initiales, les copies jetables et le contrôle final sont décrits dans `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:38-52`.
- **Impact :** les projets réels restent protégés contre une écriture pendant la validation.
- **Correction attendue :** aucune correction supplémentaire.
- **Validation :** inspection complète de la préparation et de la vérification finale.
- **famille récurrente : la frontière de lecture seule doit être explicite et vérifiable.**

### P3 — levé

- **Sévérité :** major.
- **Preuve :** l’ancien paramètre `--open=` est présenté comme historique dans `.docs/features/workflow/aic-dev-chantier-autonome.md:389-392`, puis explicitement refusé aux lignes 554 et 774.
- **Impact :** la fiche ne propose plus cette syntaxe comme procédure courante.
- **Correction attendue :** aucune correction supplémentaire.
- **Validation :** comparaison du passage historique avec les deux contrats de refus actuels.
- **famille récurrente : la fiche canonique ne doit pas conserver de procédure contradictoire.**

### P4 — levé

- **Sévérité :** major.
- **Preuve :** le scénario V5 fixe les plafonds à cinq et trente secondes et interdit un statut vert au-delà dans `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:60`.
- **Impact :** une performance excessive ne peut plus être déclarée acceptable sans décision explicite.
- **Correction attendue :** aucune correction supplémentaire.
- **Validation :** inspection des seuils, de la règle d’échec et du résultat consigné.
- **famille récurrente : un niveau ne peut être déclaré vert sans critère objectif.**

### P5 — levé

- **Sévérité :** minor.
- **Preuve :** les champs `base:` et `head:` sont exempts d’espace final dans `.docs/features/workflow/knowledge-rule-copy-campaign/review/2026-11-28-plans-validation.md:3-4` et `.docs/features/workflow/knowledge-rule-copy-campaign/review/2026-11-28-plans-validation-passage-2.md:3-4`.
- **Impact :** les preuves ne présentent plus le défaut de formatage signalé.
- **Correction attendue :** aucune correction supplémentaire.
- **Validation :** `git diff --cached --check` réussit sans sortie.
- **famille récurrente : les preuves de revue doivent passer le contrôle de formatage.**

### P6 — levé

- **Sévérité :** major.
- **Preuve :** V7b impose la fiche ciblée, `--staged --require-delta` et les contre-épreuves sur un index vide ou une preuve étrangère dans `.docs/features/workflow/aic-dev-chantier-autonome/plan-de-validation.md:51`.
- **Impact :** les faux verts décrits par le constat ne subsistent plus.
- **Correction attendue :** aucune correction supplémentaire.
- **Validation :** inspection des préconditions, contre-épreuves et résultats attendus.
- **famille récurrente : les scénarios de validation doivent décrire toutes les préconditions et options empêchant un faux vert.**

### P7 — levé

- **Sévérité :** major.
- **Preuve :** la procédure copie `.copier-answers.yml`, crée un commit propre, exige la réussite de `copier update` et dirige le voisinage vers la copie dans `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:40-49`.
- **Impact :** le scénario ne dépend plus d’un environnement incomplet ou des dépôts réels.
- **Correction attendue :** aucune correction supplémentaire.
- **Validation :** inspection des quatre préconditions dans l’ordre d’exécution.
- **famille récurrente : les scénarios de validation doivent décrire toutes les préconditions et options empêchant un faux vert.**

### P8, ancien N1 — levé

- **Sévérité :** major.
- **Preuve :** le test ciblé figure désormais dans la commande automatisée et dans son tableau dans `.docs/features/workflow/knowledge-rule-copy-campaign/plan-de-validation.md:18` et `:27`. Il figure aussi dans la validation canonique à `.docs/features/workflow/knowledge-rule-copy-campaign.md:228`. Le worklog consigne la correction à `.docs/features/workflow/knowledge-rule-copy-campaign.worklog.md:286`.
- **Impact :** le niveau automatisé ne peut plus être déclaré vert en omettant le test qui couvre les gros index, les grosses sorties et le préfiltre.
- **Correction attendue :** aucune correction supplémentaire.
- **Validation :** les trois emplacements demandés sont présents dans le contenu staged. `bash -n tests/unit/test-knowledge-large-index.sh tests/run-unit-tests.sh` réussit. La commande dynamique n’a pas été rejouée, car elle crée des dossiers temporaires interdits par ce bac à sable en lecture seule.
- **famille récurrente : les scénarios de validation doivent décrire toutes les préconditions et contre-preuves empêchant un faux vert.**

## Delta courant

Aucun nouveau `blocker` n’est prouvé ; aucune classification « introduit », « révélé » ou « manqué au premier passage » ne s’applique. Aucun comportement central n’est non vérifiable depuis la documentation de la feature.

Le niveau retenu reste `risky`, sans baisse par rapport à la revue précédente. Le calculateur automatique n’a pas pu fonctionner faute de dossier temporaire accessible. Reviewer effectif : Codex, reviewer délégué, sans délégation.

État : **Lecture terminée**. L’état staged est resté limité aux trois documents annoncés.

Sources : fiche `workflow/knowledge-rule-copy-campaign`, son worklog et son plan de validation ; fiche et plan `workflow/aic-dev-chantier-autonome` ; `tests/unit/test-knowledge-large-index.sh` ; contrats `.ai/review/application-review.md`, `common.md`, `smells.md`, `business.md` et `documentation.md` ; différences staged ciblées, `git status --short`, `git diff --cached --check` et `bash -n`.

VERDICT: go