---
id: aic-shell-detached-index-refresh
scope: core
title: Reconstruire l'index des fiches hors d'un hook à délai court (capacité aic-shell)
status: done
type: contract
capabilities:
  - aic-shell/detached-background-refresh
description: "Capacité shell canonique pour lancer une tâche détachée de la session d'un hook (survit à son arrêt) et pour rafraîchir l'index des fiches sans jamais dépasser le délai du hook : reconstruction détachée, marqueur par dépôt, attente bornée."
depends_on: []
touches:
  - .ai/scripts/_lib.sh
touches_shared:
  - template/.ai/scripts/_lib.sh.jinja
  - tests/unit/test-hook-index-bounded-refresh.sh
product: {}
keywords:
  - hook qui dépasse son délai
  - reconstruction de l'index en arrière-plan
  - lancer un processus détaché d'un hook
  - plusieurs sessions parallèles reconstruisent l'index
  - index absent premier lancement hook
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
progress:
  phase: done
  step: "capacité déclarée (_detach_background, feature_index_refresh_bounded), consommée par features-for-path.sh et pre-turn-reminder.sh ; test dédié"
  blockers: []
  resume_hint: "aucune action immédiate ; mesurer chez les consommateurs le nombre de délais dépassés après mise à jour du modèle"
  updated: 2026-11-01
---

# Reconstruire l'index des fiches hors d'un hook à délai court (capacité aic-shell)

## Résumé

`_detach_background <commande…>` lance une commande dans sa propre session (elle survit à l'arrêt du groupe de processus du hook) et `feature_index_refresh_bounded` rafraîchit l'index des fiches sans jamais attendre au-delà d'environ une seconde. Les deux vivent dans `.ai/scripts/_lib.sh`.

## Objectif

Un hook court (3 à 5 s) ne doit jamais reconstruire l'index en synchrone : sur un mesh de plusieurs centaines de fiches la reconstruction dure plus que le délai, le hook est tué avant publication, et le suivant recommence.

## Périmètre

### Inclus

- `_detach_background` (repli `setsid`, puis `perl`, sinon retour 1 sans rien lancer).
- `feature_index_refresh_bounded` : reconstruction détachée, marqueur `mkdir` par dépôt, attente bornée par `AI_CONTEXT_INDEX_WAIT_DS`.
- Consommateurs : `features-for-path.sh` (mode hook), `pre-turn-reminder.sh`.

### Hors périmètre

- Les contrôles (`check-feature-freshness.sh`, `stop-doc-gate.sh`, `check-commit-features.sh`) : ils réutilisent un cache frais sans rien écrire, sinon en reconstruisent un temporaire en synchrone, sans passer par cette capacité. Si cette reconstruction échoue, ils ne sont pas tous exacts :
  - `check-commit-features.sh` refuse un commit `feat:` ; pour les autres types, il délègue au contrôle de fraîcheur ci-dessous ;
  - `check-feature-freshness.sh` relit l'index existant, même périmé, avec un avertissement (sans index du tout : rien à vérifier, succès) ;
  - `stop-doc-gate.sh` relit l'index existant, même périmé, sans avertissement.
  Ce repli date d'avant cette capacité ; le rendre strict relève de `quality/doc-freshness`.

## Invariants

- Aucune reconstruction synchrone dans un hook court. Index périmé : ancien index servi ; index absent : état explicite « en cours de construction ».
- Un seul constructeur par dépôt à la fois (marqueur `mkdir`). Le constructeur détaché y note son pid : marqueur repris si ce processus est mort ou au-delà d'une heure ; sans pid (lancement en cours, ancien format), repris après 2 minutes.
- `AI_CONTEXT_INDEX_WAIT_DS` : entier positif, défaut 10, plafond 10 (1 s) ; toute autre valeur revient au défaut.
- Sans `setsid` ni `perl`, rien n'est lancé (`nohup` n'isole pas du groupe de processus) et l'ancien index reste en service.

## Comportement attendu

Voir `core/feature-index-cache` (§ Contrats) pour le contrat d'index ; ici : le hook rend la main en moins de 3 s même quand la reconstruction en prend 6, et la reconstruction détachée publie seule.

## Contrats

- Fournisseur unique de la capacité `aic-shell/detached-background-refresh` ; racine `aic-shell` = `.ai/scripts`.
- Consommateurs reliés par `depends_on` : `workflow/pre-turn-reminder`, `core/session-injection-dedup` (`features-for-path.sh`).

## Décisions

- 2026-11-01 — **créer** (trace `.ai/rules/utility-reuse.md`) : voir `core/feature-index-cache` § Décisions pour les requêtes et candidats (`with_index_lock` ne détache rien ni ne borne l'attente).

## Validation

- `tests/unit/test-hook-index-bounded-refresh.sh` : index frais, périmé (build lent), absent, valeurs invalides de `AI_CONTEXT_INDEX_WAIT_DS`, groupe du hook tué, contrôles lecture seule.
- `bash .ai/scripts/check-features.sh --no-write` (inclut `check-utility-capabilities.sh`).

## Risques

- Environnement sans `setsid` ni `perl` : pas de reconstruction automatique depuis les hooks, qui servent l'ancien index ; la reconstruire à la main avec `bash .ai/scripts/build-feature-index.sh --write`.

## Cross-refs

`core/feature-index-cache`, `workflow/pre-turn-reminder`, `.ai/rules/utility-reuse.md`.

## Historique / décisions

- 2026-12-16 (traversée par `core/hooks-sans-sous-processus`) : le marqueur de reconstruction porte le pid du constructeur détaché, écrit par lui seul ; un marqueur vivant n'est plus repris à 2 minutes, ce qui lançait une seconde reconstruction quand la première durait plus (mesuré à plus de deux minutes sous Git Bash). Miroir jinja aligné. Test : `test-hooks-sans-sous-processus.sh`.
- 2026-11-30 : changement collatéral dans `_lib.sh` (`workflow/aic-dev-skill`) : le candidat par défaut `debate.review_trivial` de `debate_review_candidates` passe de `claude|haiku|low` à `claude|sonnet|low` (plancher Claude Sonnet 5). Aucune fonction de cette fiche n'est modifiée.
- 2026-11-30 : changement collatéral dans `_lib.sh` (HANDOFF depuis `quality/review-depth-by-risk`) : ajout du helper `feature_doc_level` (lecture de `doc.level`), extrait de `check-feature-docs.sh` et réutilisé par `review-level.sh`. Aucune fonction de cette fiche n'est modifiée.
- 2026-11-17 : `_lib.sh` gagne `sanitize_state_token` (déplacée depuis `features-for-path.sh`), `session_state_dir` et `session_context_tokens` (état de session du hook de rappel) et un jeu d'options plus strict pour le reviewer `claude -p` ; aucun changement de comportement de cette fiche.
- 2026-11-01 : création comme fiche `type: contract` à la demande de la revue adverse Codex (capacité technique distribuée sans fournisseur déclaré).
- 2026-11-01 : `feature_index_is_usable` ajouté (index JSON valide mais hors schéma jamais servi ni jugé frais), suite à la relecture ciblée.
- 2026-11-07 : périmètre corrigé après revue Codex de la livraison — les contrôles ne sont pas tous exacts quand leur reconstruction temporaire échoue (refus des commits `feat:`, repli sur l'index existant pour la fraîcheur et la fin de tour) ; reconstruction manuelle documentée dans les risques.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, correction après relecture Codex de la pile v1.21) : `_read_yaml_map` lit aussi une table YAML en style flux, sur une ou plusieurs lignes (`clé: {a: b}`), via une fonction `entry` commune au style bloc ; un commentaire en fin de ligne y est retiré ; une table en flux jamais fermée rend le code 3 avec un message, et `project_config_map` propage ce code (`knowledge.sh` échoue au lieu de lire une table vide). Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec l'ancien lecteur).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, quatrième ronde ciblée après la relecture Codex de la pile v1.21) : `_read_yaml_map` lit le style flux strictement, guillemets compris (virgule, deux-points et accolade entre guillemets restent dans la valeur ; un guillemet n'ouvre une chaîne qu'en début de nom ou de valeur) et refuse avec le code 3, sans écrire de paire, toute forme non comprise : accolade ou crochet imbriqués, texte après l'accolade fermante ou après une chaîne citée, entrée vide, sans nom, sans « : » ou sans valeur. Style bloc inchangé. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec le lecteur de la troisième ronde).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, cinquième ronde ciblée après la relecture Codex de la pile v1.21) : `_read_yaml_map` décode les chaînes citées des deux styles comme YAML (`\"` et `\\` entre guillemets doubles, guillemet simple doublé entre guillemets simples) et refuse aussi en style bloc, avec le code 3 et sans écrire de paire, toute forme non comprise (échappement inconnu, texte après une chaîne citée, entrée sans « : » ou sans valeur, valeur imbriquée ou commençant par un indicateur YAML, entrée plus indentée que la première, clé qui n'est ni une table en bloc ni une table en flux) ; les paires ne sont écrites qu'en fin de lecture. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec le lecteur de la quatrième ronde).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, sixième ronde, grammaire étroite validée par l'utilisateur) : `_read_yaml_map` ne lit plus que le style bloc, une entrée par ligne, par liste blanche (nom simple éventuellement cité ; chemin non cité commençant par une lettre, un chiffre, `.`, `/`, `~` ou `_`, sans guillemet ni barre oblique inverse ; ou chemin cité sans le même guillemet ni barre oblique inverse) ; seule autre forme admise : `{}`. Style en flux et décodage des échappements retirés ; toute autre ligne, nom en double, indentation incohérente ou tabulation rend le code 3 avec la consigne d'écrire une entrée par ligne, sans écrire de paire. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec le lecteur de la cinquième ronde).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, septième ronde) : `_read_yaml_map` refuse avec le code 3 une clé répétée et une clé en bloc sans entrée (seul `{}` vaut table vide) ; `project_config_map` refuse de même un fichier qui mentionne la clé sous une forme non reconnue, au lieu de la croire absente. Miroir jinja aligné. Test : `test-knowledge-neighbor-repos.sh` (échoue avec le lecteur de la sixième ronde).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`) : `_read_yaml_map` et `project_config_map`, ajoutés par ce chantier et jamais publiés, sont supprimés : les chemins des dépôts voisins se lisent désormais dans un fichier local, hors YAML. Les entrées précédentes sur ce lecteur sont de l'historique ; `_lib.sh` et son miroir retrouvent leur contenu d'avant le chantier.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : `_lib.sh` gagne `docs_added_since_baseline` (docs absentes de la baseline) ; sans lien avec l'actualisation détachée de l'index.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, quatrième passe) : `.ai/scripts/_lib.sh` touché pour le contrôle de déclaration des règles métier (lectures isolées, commit jugé sur l'index ou sur la baseline) ; sans changement du comportement de cette fiche.
- 2026-12-20 (traversée par `core/aic-review-adverse-ai`, mode contre-avis) : `_lib.sh` gagne `decision_proposal`, `decision_fingerprint` et `decision_review_complete`. Comportement de cette fiche inchangé.
