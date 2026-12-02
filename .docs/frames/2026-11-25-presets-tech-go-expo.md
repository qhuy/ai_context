---
frame_id: "2026-11-25-presets-tech-go-expo"
status: "done"
scope_probable: "core"
route: "feature"
level: "high"
evidence: "copier.yml:41-46 (_exclude tech) ; copier.yml:200-209 (tech_profile choix unique) ; copier.yml:221-240 (agents multiselect et perte silencieuse d'une réponse hors choices, vérifiée empiriquement) ; copier.yml:155-157 (_migrations) ; template/.ai/index.md.jinja:69-81 ; template/README_AI_CONTEXT.md.jinja:41-48 ; tests/smoke-test.sh:1744-1945 ; examples/*.yml ; aic-dev-probe.sh --level=risky → ok claude:opus:high, codex absent."
next_hint: "Fiche core/tech-stack-presets créée ; exécution via aic-dev."
created_at: "2026-11-25"
updated_at: "2026-11-25"
---

# Frame 2026-11-25 — Presets techniques Go et Expo, choix multiple des stacks

## Intention

Ajouter à `ai_context` deux presets techniques — Go pour un back performant et peu cher à héberger, Expo pour une application iOS, iPadOS, Android et web publiable sur les stores — avec une règle explicite : **une seule techno par scope** (une pour `back`, une pour `front`), sans écrire une combinaison par paire.

Résultat vérifiable : `copier copy --data back_tech=go --data front_tech=expo` rend `.ai/rules/tech-go.md` et `.ai/rules/tech-expo.md`, `.ai/index.md` les référence, et un projet existant en `tech_profile: fullstack-dotnet-react` garde ses règles .NET, React et contrat fullstack après `copier update`.

Non-objectifs : preset Python ; fichier de contrat Go↔Expo ; skills ou hooks spécifiques par stack ; règles Cursor `.mdc` par stack ; plugin Claude Code.

## Niveau de cadrage

Niveau : `high` — question Copier publique, migration des projets existants, rendu conditionnel du template, smoke-test.

## Challenge

- **Transformer `tech_profile` en liste est dangereux.** Copier jette une réponse stockée hors `choices` et applique le défaut (`copier.yml:229-236`, constaté pour `agents`). Une valeur `fullstack-dotnet-react` (chaîne) confrontée à une question multiselect risque d'être rejetée → retour silencieux à `generic`, perte des règles .NET/React. Hypothèse forte, à vérifier par test.
- **Décision humaine (2026-11-25) : une techno par scope.** Deux questions à choix unique : `back_tech` (`none`, `dotnet`, `go`) et `front_tech` (`none`, `react`, `expo`). Le choix unique évite le risque multiselect. Leur défaut est calculé depuis `tech_profile` (ex. `fullstack-dotnet-react` → `dotnet` + `react`).
- **Constat sur l'existant :** `tech_profile` est déjà l'aplatissement de ce modèle (`dotnet` = back, `react` = front, `fullstack-dotnet-react` = les deux), mais il n'est pas couplé aux scopes : le smoke teste `minimal × react-next` (`tests/smoke-test.sh` étape 28b), et `back.md`/`front.md` ne citent aucune techno. Les nouvelles questions ne sont posées que si le scope correspondant existe ; sinon elles gardent leur défaut dérivé, ce qui préserve les combinaisons existantes. `tech_profile` reste valide et déprécié, comme `gemini` dans `agents`, retrait prévu en v2. Aucune réponse existante n'est perdue.
- Le contrat `stack-fullstack-dotnet-react.md` est rendu quand `back_tech=dotnet` et `front_tech=react`.
- Conséquence assumée : `react` et `expo` ne peuvent pas coexister dans un même dépôt (un seul front).
- Pas de fiche existante à reprendre : `features-search.sh -- tech_profile preset stack` ne remonte que `core/preset-ds-skeletons` (squelettes DS React, `done`), qui devient dépendance car ses exclusions DS doivent suivre `front_tech=react`.

## Impacts

| Surface | Changement |
|---|---|
| `copier.yml` | questions `back_tech` et `front_tech` (`when` selon `scopes`) ; `tech_profile` déprécié ; `_exclude` des règles tech et squelettes DS réécrits sur ces deux questions ; retrait de l'exclusion temporaire Go/Expo |
| `template/.ai/rules/tech-go.md.jinja`, `tech-expo.md.jinja` | déjà rédigés ; en-tête à adapter (`back_tech` / `front_tech`) |
| `template/.ai/rules/tech-dotnet.md.jinja`, `tech-react.md.jinja`, `stack-fullstack-dotnet-react.md.jinja` | en-têtes `tech_profile=` → `back_tech` / `front_tech` |
| `template/.ai/index.md.jinja`, `template/README_AI_CONTEXT.md.jinja` | listes conditionnelles sur `back_tech` / `front_tech` |
| `docs/variables.md`, `README.md` (profils), `MIGRATION.md`, `CHANGELOG.md` | documentation de la question, de la dépréciation et des deux presets |
| `examples/*.yml` | au moins un exemple `back_tech: go` + `front_tech: expo` |
| `tests/smoke-test.sh` étapes 28/28b | matrice réécrite sur `back_tech` × `front_tech` + cas Go/Expo + cas de compatibilité `tech_profile` seul |
| `tests/unit/test-surface-manifest.sh:97` | liste des questions |

## Incertitudes

| Catégorie | Point | Traitement |
|---|---|---|
| Bloquant maintenant | Validation humaine de l'id et du design de migration | question ci-dessous |
| Hypothèse de travail | Copier évalue un `default` Jinja dérivé de `tech_profile`, y compris pour une question non posée (`when` faux) et lors de `copier update` pour une question nouvelle | test smoke dédié ; si faux → cas D |
| À valider plus tard | Comportement de `copier update` non interactif (`--defaults`) depuis v1.20.0 avec `tech_profile: fullstack-dotnet-react` | étape smoke de mise à jour |
| Risque accepté | Revue adverse non croisée : seul Claude disponible (codex absent du PATH) | noté dans la PR |

## Plan

1. Créer la fiche `core/tech-stack-presets` (phase `spec`), la commiter sur la branche de base.
2. Ajouter `back_tech` et `front_tech` et déprécier `tech_profile` dans `copier.yml` ; réécrire les `_exclude`.
3. Adapter les en-têtes des cinq fichiers de règles tech, `index.md.jinja`, `README_AI_CONTEXT.md.jinja`.
4. Mettre à jour smoke-test, test de manifeste, exemples.
5. Documenter : `docs/variables.md`, README, `MIGRATION.md`, `CHANGELOG.md`.
6. Gate complète, revue adverse, commit `feat:`, push, PR (via `aic-dev`).

## Critères d'acceptation

- `back_tech=go`, `front_tech=expo` → `tech-go.md` et `tech-expo.md` rendus, aucun fichier .NET/React ; `index.md` liste les deux.
- `back_tech=dotnet`, `front_tech=react` → rendu identique à l'actuel `fullstack-dotnet-react` (y compris contrat fullstack et squelettes DS).
- Réponse ancienne `tech_profile=react-next` sans les nouvelles questions → règles React et squelettes DS rendus.
- `back_tech=none`, `front_tech=none` → rendu identique à `generic`.
- Suite complète (`tests/run-unit-tests.sh`, `tests/smoke-test.sh`) verte.

## Cas limites

- `tech_profile` ancien + `back_tech`/`front_tech` explicites contradictoires : les nouvelles questions gagnent.
- `scope_profile=minimal` avec ancien `tech_profile=react-next` : `front_tech` non posée mais dérivée à `react`, règles rendues comme aujourd'hui.
- Projet mobile seul (Expo sans back) : `scope_profile=fullstack` avec `back_tech=none` ; aucun profil « front seul » n'existe (hors périmètre).

## Exécution

Exécution : en session (raison : fiche absente de `origin/main`). Périmètre étendu en cours de route — socle commun des presets et protocole d'authentification partagé : voir la fiche `core/tech-stack-presets`, qui fait foi.
