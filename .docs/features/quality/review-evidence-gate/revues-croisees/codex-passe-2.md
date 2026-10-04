# Revue croisée Codex — passe 2 — 2026-10-04 (gpt-6-astra, lecture seule)

VERDICT: blocked

Risque principal : le contrôle peut encore rendre `ok` pour une revue contradictoire ou pour un périmètre qui ne contient pas la fiche venant d’être clôturée.

| Point | État | Preuve |
|---|---|---|
| 1. Erreur Git confondue avec un delta vide | **FERMÉ** | Les échecs sont propagés : `.ai/scripts/delta-fingerprint.sh:130`, puis `.ai/scripts/check-review-evidence.sh:120`. |
| 2. Exclusions trop larges | **FERMÉ** | La profondeur des preuves est exacte ; les worklogs sont exclus séparément : `.ai/scripts/delta-fingerprint.sh:75` et `:88`. |
| 3. `#` entre guillemets | **FERMÉ** | Lecture jusqu’au guillemet fermant : `.ai/scripts/_lib.sh:1270`. Aucune divergence sur les 17 valeurs de compatibilité rejouées en mémoire ni sur les configurations existantes. |
| 4. Faux `preexisting` | **FERMÉ** | Codes 126/127 et signaux bloqués, création de la base contrôlée : `.ai/scripts/check-baseline-regression.sh:130`, `:144`, `:153`, `:167`. |
| 5. Preuve incomplète ou contradictoire | **OUVERT** | Les six champs sont exigés, mais certaines contradictions restent acceptées : `.ai/scripts/check-review-evidence.sh:106` et `:182`. |
| 6. Clôture et fraîcheur de la preuve | **OUVERT** | L’ordre est corrigé, mais le contrôle vise obligatoirement l’index sans y inclure explicitement la fiche modifiée : `.ai/workflows/feature-done.md:32` et `:46`. |
| 7. Hooks de l’index temporaire | **FERMÉ** | Neutralisation explicite : `.ai/scripts/delta-fingerprint.sh:115` et `.ai/scripts/check-baseline-regression.sh:153`. |
| 8. Worktree orphelin sur SIGTERM | **FERMÉ** | Pièges de signaux, nettoyage et suite sous `wait` présents : `.ai/scripts/check-baseline-regression.sh:107`, `:114`, `:120`. |

Deux défauts résiduels sont démontrés dans les corrections :

**1. Sévérité : blocker — une contradiction peut produire `ok`.**  
**Preuve :** [check-review-evidence.sh:106](/Users/huy/Documents/Perso/ai_context.worktrees/review-evidence-gate/.ai/scripts/check-review-evidence.sh:106) ignore un verdict suivi d’une explication et ne conserve que le dernier verdict reconnu. Avec un en-tête `verdict: go`, les corps `VERDICT: blocked — Risque principal : régression.` et `VERDICT: blocked` suivi de `VERDICT: go` donnent tous deux `REVIEW_EVIDENCE: ok`, code 0, lors du rejeu en mémoire.  
**Impact :** une preuve contradictoire franchit le contrôle.  
**Correction attendue :** détecter chaque déclaration de verdict et refuser toute contradiction ou forme ambiguë.  
**Validation :** ajouter ces deux cas ; attendre `invalid`, code 1.

**2. Sévérité : blocker — la clôture peut vérifier un index vide ou ancien.**  
**Preuve :** [feature-done.md:46](/Users/huy/Documents/Perso/ai_context.worktrees/review-evidence-gate/.ai/workflows/feature-done.md:46) impose `--staged` après modification du frontmatter, sans étape d’indexation. Un delta indexé vide donne directement `ok` ([check-review-evidence.sh:123](/Users/huy/Documents/Perso/ai_context.worktrees/review-evidence-gate/.ai/scripts/check-review-evidence.sh:123)).  
**Impact :** la clôture peut continuer sans revue de la fiche finale ; son indexation ultérieure périme alors la preuve précédente.  
**Correction attendue :** contrôler le delta complet après modification, ou exiger explicitement un index contenant tout le delta final.  
**Validation :** couvrir une clôture sans fichier indexé et une fiche modifiée après indexation ; aucune ne doit passer avec une preuve absente ou ancienne.

Les deux défauts existent aussi dans les miroirs Copier. Vérification sans modification : syntaxe Bash contrôlée et cas ciblés rejoués en mémoire ; suites complètes non exécutées. Aucun autre défaut nouveau démontré.