---
id: project-guardrails
scope: workflow
title: Procédure project-guardrails — non-goals + glossaire métier pour orienter l'agent
status: done
depends_on:
  - workflow/claude-skills
  - core/feature-mesh
touches:
  - .ai/workflows/project-guardrails.md
  - template/.ai/workflows/project-guardrails.md.jinja
touches_shared:
  - .ai/index.md
  - template/.ai/index.md.jinja
  - README_AI_CONTEXT.md
  - template/README_AI_CONTEXT.md.jinja
  - copier.yml
  - tests/smoke-test.sh
progress:
  phase: done
  step: "guardrails non-goals/glossaire on-demand livrés ; 2026-09-23 : anti-synonymes (_Éviter_) par terme dans la procédure, le récap, le gabarit et l exemple dogfood"
  blockers: []
  resume_hint: "aucune action immédiate ; rouvrir seulement si guardrails.md entre dans Pack A ou si le contrat non-goals/glossaire change"
  updated: 2026-09-23
type: feature
keywords:
  - interdire une proposition hors-scope
  - vocabulaire métier et acronymes
  - fichier .ai/guardrails.md généré
  - idempotent en ré-exécution
  - mode update sans perte
  - aucun coût au démarrage agent
  - matérialiser via /aic-frame
---

# Procédure project-guardrails

## Résumé

Procédure interne qui matérialise `.ai/guardrails.md` (non-goals + glossaire métier) pour orienter l'agent là où le README ne le fait pas. Comble le trou laissé par une `project_description` mono-ligne et des skills `/aic-*` tous feature-centric, sans dupliquer vision ni utilisateurs.

## Objectif

Combler le trou identifié dans le contexte général projet : la `project_description` (copier) se réduit à 1 ligne en blockquote, et les 8 skills `/aic-*` existants sont 100 % feature-centric. Aucun mécanisme ne capture **les non-goals** (ce que l'agent ne doit *pas* proposer) ni le **glossaire métier** (acronymes, vocabulaire spécifique).

La procédure cible spécifiquement ce qui n'est *pas* déjà dans le README — pour orienter l'agent, pas pour décrire le produit. Vision et utilisateurs cibles restent intentionnellement délégués au README pour éviter la duplication.

## Périmètre

### Inclus

- La procédure interne `.ai/workflows/project-guardrails.md` et son rendu template (`.jinja`).
- La génération de `.ai/guardrails.md` avec deux sections : non-goals (obligatoire, ≥ 1 item) et glossaire métier (optionnel).
- L'entrée utilisateur recommandée `/aic-frame`, qui peut matérialiser les guardrails quand le besoin porte sur les non-goals ou le glossaire.
- La vérification que les guardrails restent référencés on-demand (hors Pack A) dans `.ai/index.md`.

### Hors périmètre

- La vision, les utilisateurs cibles et la roadmap : délégués au README et à `scope: product`, jamais réintroduits dans le fichier généré.
- Le cadrage produit complet (porté par la feature `product`) et le catalogue de skills (`workflow/claude-skills`).
- Toute injection runtime ou ajout au pré-turn reminder : coût tokens nul par défaut.

## Invariants

- `.ai/guardrails.md` vit sous `.ai/` (orientation agent), jamais sous `{{ docs_root }}/` (doc produit).
- Au moins 1 non-goal est requis ; sans lui la procédure perd sa valeur.
- Le fichier n'est jamais chargé dans Pack A : il se consulte uniquement pour cadrage, non-goals ou glossaire.
- Aucune injection dans `pre-turn-reminder.sh` ; pas de surcoût tokens au démarrage agent.
- Idempotent : une ré-exécution passe en mode `update` sans perte de contenu existant.
- Vision / Users / Roadmap restent absents du fichier généré.

## Décisions

- Resserrage assumé aux **non-goals + glossaire** : Vision et Users étaient redondants avec le README et `project_description`, donc retirés.
- Logique déplacée du skill `/aic-project-guardrails` (retiré) vers la procédure `.ai/workflows/`, consommable par Claude et Codex via `/aic-frame`.
- Livrable **doc** : aucune procédure ne déclenche de commit `feat:`.
- Guardrails maintenus **on-demand** (Lean Codex) : la procédure vérifie l'absence dans Pack A au lieu de l'y forcer.
- Séparation nette guardrails projet / décisions de feature : les non-goals/glossaire restent dans `.ai/guardrails.md`, les décisions fonctionnelles dans la fiche concernée.

## Comportement attendu

Si le cadrage manque d'information, poser une seule question expliquée à la fois et attendre la réponse, selon `workflow/agent-behavior`. Les autres questions restent en réserve ; le contrat du fichier produit est inchangé.

### Surface

| Entrée | Statut | Quand l'utiliser |
|---|---|---|
| `/aic-frame` | recommandé | Cadrage complet ; peut matérialiser les guardrails si le besoin concerne les non-goals ou le glossaire |
| `.ai/workflows/project-guardrails.md` | procédure interne | Écriture déterministe de `.ai/guardrails.md` après confirmation |

### Workflow

1. **Cadrage** : détecter `.ai/guardrails.md`. Si présent → proposer `update` / `replace` / `cancel`.
2. **Non-goals** : dialogue. 3-7 items typiques. Pour chacun, raison courte si non-évidente. **Minimum 1 item obligatoire** (sans ça le skill perd sa valeur).
3. **Glossaire** (optionnel) : « Y a-t-il du vocabulaire métier spécifique ? Acronymes ? » — si non, section omise.
4. **Récapitulatif** + confirmation utilisateur.
5. **Écriture** de `.ai/guardrails.md`.
6. **Référence on-demand** : vérifier que `.ai/index.md` ne force pas `guardrails.md` dans Pack A ; proposer seulement un pointeur hors Pack A si utile.

### Livrable utilisateur

`.ai/guardrails.md` (sous `.ai/`, pas `{{ docs_root }}/`, parce que c'est de l'orientation agent et non de la doc produit). Sections :

- **Non-goals (explicitement hors-scope)** — items que l'agent ne doit pas proposer/implémenter.
- **Glossaire métier** (optionnel) — vocabulaire à utiliser tel quel.

## Contrats

- Format du glossaire métier (2026-09-23) : chaque terme porte une ligne `_Éviter_ : <synonymes proscrits>` dès qu'un synonyme trompeur existe (omise sinon) ; la procédure la demande explicitement en Phase 3 et le récap de Phase 4 l'affiche. `.ai/guardrails.md` du dépôt sert d'exemple (six entrées).

- La procédure est conservée sous `.ai/workflows/`. La surface utilisateur recommandée est `/aic-frame`.
- Non référencé dans Pack A. `.ai/guardrails.md` se charge seulement pour cadrage, non-goals ou glossaire métier.
- Pas d'injection runtime dans `pre-turn-reminder.sh` → coût tokens nul par défaut.
- Idempotent : ré-exécution = mode update sans perte de contenu.
- Pas de `feat:` commit déclenché par cette procédure (livrable doc).
- Vision / Users / Roadmap **explicitement absents** du fichier généré (délégué au README).

## Validation

- 2026-09-23 : `.ai/workflows/project-guardrails.md` et son jinja portent la demande d'anti-synonymes (Phase 3), le récap (Phase 4) et le gabarit (`_Éviter_`) ; `check-dogfood-drift.sh` PASS ; les six entrées du glossaire dogfood portent une ligne `_Éviter_`.

- `.ai/index.md` ne référence pas `.ai/guardrails.md` dans Pack A : vérifié par la procédure et par `tests/smoke-test.sh`.
- Le rendu Copier du template (`.jinja`) produit `.ai/workflows/project-guardrails.md` sans erreur Jinja (smoke-test).
- Ré-exécution sur un `.ai/guardrails.md` existant : mode `update` proposé, contenu conservé (idempotence).
- Aucune référence à la procédure dans `pre-turn-reminder.sh` → coût tokens nul vérifiable.

Preuve de clôture 2026-07-03 :

- Relecture `.ai/index.md` : `.ai/guardrails.md` reste on-demand, pas Pack A.
- `bash .ai/scripts/check-shims.sh` PASS.
- `bash .ai/scripts/check-dogfood-drift.sh` PASS.
- `bash .ai/scripts/check-feature-docs.sh --strict workflow/project-guardrails` PASS.
- `bash .ai/scripts/check-features.sh --no-write` PASS.
- `bash tests/smoke-test.sh` PASS.

## Cross-refs

- **`workflow/claude-skills`** : catalogue parent. La procédure n'est plus exposée comme skill Claude.
- **`core/feature-mesh`** : la procédure reste documentée sans ajouter de charge obligatoire au démarrage agent.

## Historique / décisions

- 2026-09-23 : **reprise (réouverture puis re-clôture)** — piste 2 de l'analyse des skills `fxp/sdk` (`domain-modeling` / `CONTEXT-FORMAT.md` de mattpocock : « _Avoid_ » par terme). Le glossaire métier gagne une ligne `_Éviter_` par terme, demandée en Phase 3, affichée en Phase 4, présente dans le gabarit ; exemple dogfood dans `.ai/guardrails.md`. `GLOSSARY.md` (vocabulaire du framework) volontairement non modifié : hors périmètre de cette procédure et sans fiche propriétaire.
- **2026-04-28** — Création. Première itération envisageait un skill 4-sections (Vision + Users + Non-goals + Glossaire) sous le nom `/aic-project-bootstrap`. Audit honnête : Vision et Users sont redondants avec README et `project_description`. Resserrage aux **Non-goals + Glossaire** seuls (la valeur unique non couverte ailleurs), renommage en `/aic-project-guardrails` (intent : orienter l'agent, éviter la dérive — distinct d'un README marketing). Le fichier produit vit sous `.ai/` (orientation agent) et non sous `{{ docs_root }}/` (doc métier).
- **2026-05-03** — Dogfooding appliqué au repo source : le skill rendu `.claude/skills/aic-project-guardrails/*`, la référence Pack A dans `.ai/index.md` et l'étape recommandée dans `README_AI_CONTEXT.md` sont synchronisés.
- **2026-05-03** — `tests/smoke-test.sh` intègre les tests unitaires de régression review. Aucun changement sur le skill guardrails, mais le smoke partagé de cette feature reste aligné.
- **2026-05-03** — `tests/smoke-test.sh` passe en `touches_shared` pour conserver la visibilité review sans faux blocage freshness.
- **2026-05-03** — Étape intermédiaire : `/aic-project-guardrails` était maintenu pour compatibilité, mais le point d'entrée recommandé devenait déjà `/aic-frame`.
- **2026-05-03** — Retrait du skill Claude `/aic-project-guardrails` et déplacement de sa logique dans `.ai/workflows/project-guardrails.md`, consommable par Claude et Codex via `/aic-frame`.
- **2026-05-03** — `README_AI_CONTEXT.md` conserve `/aic-frame` comme cadrage recommandé, mais ajoute une table de workflow quotidien (`status`, `brief`, `review`, `doctor/check`) pour clarifier l'usage après bootstrap.
- **2026-05-03** — La table quotidienne s'étend à `mission`, `document-delta`, `repair` et `ship-report` : le cadrage projet reste `/aic-frame`, tandis que la CLI couvre les gestes Codex/agents non-hookés.
- **2026-05-03** — Le cadrage produit est désormais porté par `scope: product` dans le feature mesh ; les guardrails restent limités aux non-goals/glossaire et ne deviennent pas une roadmap parallèle.
- **2026-05-04** — `first-run` mentionne `/aic-frame` et `.ai/guardrails.md` comme étape possible, sans réintroduire `/aic-project-guardrails` dans l'UX publique.
- **2026-05-04** — La doc d'update ajoute `repair-copier-metadata` et `template-diff`; le cadrage projet reste séparé des métadonnées Copier, mais README_AI_CONTEXT est synchronisé sur la nouvelle surface CLI.
- **2026-05-04** — Lean Codex : la procédure ne demande plus d'ajouter `.ai/guardrails.md` dans Pack A. Elle vérifie au contraire que les guardrails restent on-demand.
- **2026-05-04** — Le template feature renforcé sépare les guardrails projet des décisions de feature : les non-goals/glossaire restent dans `.ai/guardrails.md`, tandis que les décisions fonctionnelles et techniques vivent dans la fiche feature concernée.
- **2026-07-03** — DONE. Guardrails maintenus on-demand ; aucune injection Pack A ni pre-turn.
