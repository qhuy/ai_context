---
id: agent-config-validation
scope: quality
title: Validation non destructive des configs agents
status: done
depends_on:
  - workflow/codex-hooks-parity
touches:
  - .ai/scripts/check-agent-config.sh
  - template/.ai/scripts/check-agent-config.sh.jinja
  - tests/unit/test-check-agent-config.sh
  - .ai/workflows/quality-gate.md
  - template/.ai/workflows/quality-gate.md.jinja
  - .github/workflows/ai-context-check.yml
  - template/.github/workflows/ai-context-check.yml.jinja
touches_shared:
  - README_AI_CONTEXT.md
  - template/README_AI_CONTEXT.md.jinja
  - tests/smoke-test.sh
  - .ai/scripts/doctor.sh
  - template/.ai/scripts/doctor.sh.jinja
product: {}
keywords:
  - absence de config tolérée sans bloquer
  - script référencé absent du dépôt
  - timeout entier positif obligatoire
  - défaut Codex 600 secondes jugé trop laxiste
  - objet hooks vide ou command vide
  - scénario config morte égale PASS
  - entrée sans type command échoue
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
  step: "hooks.json Codex validé strictement : timeout obligatoire, refs scripts, parité avec le bloc Claude"
  blockers: []
  resume_hint: "aucune action immédiate ; rouvrir seulement si une nouvelle config agent devient supportée"
  updated: 2026-07-06
type: feature
---

# Validation non destructive des configs agents

## Résumé

Ajouter un check déterministe qui valide les configurations agent connues, notamment `.claude/settings.json` et les futures configs Codex, sans modifier le dépôt.

## Objectif

Les hooks et configs agents sont une surface critique du workflow. Un script manquant, un timeout absent ou une config invalide peut désactiver silencieusement les garde-fous. Cette feature rend ces erreurs visibles dans la quality gate.

## Périmètre

### Inclus

- Valider la syntaxe et les commandes de `.claude/settings.json`.
- Valider les références de scripts dans une future configuration `.codex/` si elle existe.
- Brancher le check dans la quality gate, doctor et CI.
- Ajouter un test unitaire ciblé.

### Hors périmètre

- Installer ou activer des hooks Codex par défaut.
- Parser tous les formats TOML possibles avec une dépendance nouvelle.
- Remplacer les hooks Git ou les checks existants.
- Bloquer un projet qui n'utilise ni Claude ni Codex.

### Granularité / nommage

Cette fiche couvre uniquement la validation des configs agent. Les règles de fond des hooks Codex vivent dans `workflow/codex-hooks-parity`.

## Invariants

- Le check est lecture seule.
- L'absence de config agent est acceptée.
- Une config présente doit référencer des scripts versionnés existants.
- Les timeouts des hooks commandés doivent être explicites quand le format les expose.

## Décisions

- `jq` est requis pour valider JSON Claude, comme les autres scripts du mesh.
- Les configs Codex futures sont validées de façon prudente : scripts référencés, signaux de risque, absence de mutation.
- Les warnings ne remplacent pas les fails structuraux.
- Un fichier `.codex/*.json` portant un objet `hooks` (config hooks Codex native, contrat `workflow/codex-hooks-parity`) est validé avec la même rigueur que le bloc Claude : command non vide, timeout entier positif obligatoire (le défaut Codex de 600 s est jugé trop laxiste), scripts référencés existants, objet hooks non vide. Les autres fichiers `.codex/*` gardent la validation prudente historique.
- Boucles nourries par `< <(commande)` (2026-12-21) : chaque boucle range toute son entrée dans un tableau, puis
  parcourt ce tableau, pour ne jamais écrire pendant que la commande tourne (Bash 3.2). Recherche faite avant de
  choisir : `rg -n 'mapfile|readarray|read_all|read_lines|lines_to_array|slurp' .ai/scripts` ne trouve aucune
  fonction partagée de ce genre (seulement l'option `--slurpfile` de jq) ; `mapfile` n'existe pas en Bash 3.2.
  Candidat : le remède écrit en ligne par les lots livrés `3b153383` (core) et `ceb374b0` (workflow). Décision :
  réutiliser cette tournure en ligne ; aucune fonction créée. Une fonction partagée relèverait de la racine du
  périmètre core : question laissée ouverte au suivi du pilote.

## Comportement attendu

`bash .ai/scripts/check-agent-config.sh` passe si aucune config agent n'existe, ou si les configs présentes sont lisibles et référencent des scripts existants. Il échoue sur JSON Claude invalide, hook Claude manquant, timeout invalide ou script référencé absent. Pour un `.codex/*.json` avec objet `hooks`, il échoue aussi sur hook sans timeout positif, command vide ou objet hooks vide.

## Contrats

- Entrée : fichiers `.claude/settings.json` et `.codex/*` si présents.
- Sortie : rapport PASS/FAIL avec chemins précis.
- Code retour : `0` si aucun fail, `1` si au moins une erreur bloquante.
- Effet de bord : aucun fichier modifié.

## Validation

- `bash tests/unit/test-check-agent-config.sh`
- `bash .ai/scripts/check-agent-config.sh`
- `bash .ai/scripts/check-feature-docs.sh --strict quality/agent-config-validation`
- `bash .ai/scripts/check-features.sh`
- Clôture 2026-07-03 : `bash .ai/scripts/check-agent-config.sh`, `bash tests/unit/test-check-agent-config.sh`, `bash .ai/scripts/doctor.sh` et `shellcheck -S error .ai/scripts/check-agent-config.sh tests/unit/test-check-agent-config.sh` PASS.

## Risques

- Sur-valider un format Codex encore mouvant.
- Oublier le miroir template et créer un drift dogfood.
- Confondre warning de prudence et garantie de non-régression.

## Cross-refs

`workflow/codex-hooks-parity` définit ce que les hooks Codex peuvent faire. Cette feature vérifie seulement que les configs présentes ne sont pas cassées.

## Historique / décisions

- 2026-05-12 : création après HANDOFF `workflow -> quality` inclus dans le plan validé.
- 2026-07-03 : DONE documentaire. Le check non destructif est livré, branché dans doctor/smoke/CI, et le gap local shellcheck est résolu avec ShellCheck 0.11.0.
- 2026-07-06 : durcissement du bloc `.codex` (chantier P1 hooks Codex natifs). Les `.codex/*.json` à objet `hooks` sont désormais validés en parité avec le bloc Claude (timeout obligatoire, refs scripts, hooks non vide) — préalable à la génération opt-in de `.codex/hooks.json` par le template (`workflow/codex-hooks-parity`). API hooks Codex vérifiée le 2026-07-06 sur la doc officielle : format hooks.json/config.toml repo-level `<repo>/.codex/`, timeout par hook en secondes (défaut 600 s si omis).
- 2026-07-06 (bis) : post-review — ko sur événement vide, groupe sans entrée exécutable ou entrée sans `type:"command"` ; warn sur événement hors surface documentée. Ferme le scénario « config morte = PASS ».
- 2026-10-04 (traversée par `quality/review-evidence-gate`) : `quality-gate.md` (+ miroir) gagne une Phase 3 bis (`check-review-evidence.sh`, `check-baseline-regression.sh`) ; les checks de configuration d'agents de la Phase 1 sont inchangés. Ligne dans la fiche, worklog scellé.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.ai/workflows/quality-gate.md` (et miroirs du modèle) reformulés — la consigne ambiguë « Avant DONE » devient trois états de fin de tâche (Lecture terminée, Modification vérifiée, Prêt à livrer) ; contrat propre à cette fiche inchangé.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `.ai/workflows/quality-gate.md`. Comportement propre à cette fiche inchangé.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, revue du lot) : la gate n'exige la déclaration que pour une fiche close ou qu'on clôt ; une simple retouche n'y contrôle que les liens du changement.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : la gate ne porte plus l'exigence de déclaration (elle ne distingue pas clôture et retouche) ; `feature-done` seul la porte.
- 2026-12-20 (HANDOFF core → quality, porteur `core/aic-surface-canonical`) : la Phase 1 de `quality-gate.md` (et son miroir) lance `bash .ai/scripts/aic.sh ship` au lieu d'une liste de douze commandes ; `check-agent-config.sh` y reste bloquant, à la même place.
- 2026-12-20 (HANDOFF core → quality, porteur `core/aic-surface-canonical`, code de retour) : `aic.sh ship` rend 1 quand un contrôle bloquant échoue, et la Phase 1 de `quality-gate.md` (et son miroir) décide sur ce code ; un échec de `check-agent-config.sh` bloque donc par ce code.
- 2026-12-20 (traversée par `core/aic-surface-canonical`, contrôles des règles) : `check-agent-config.sh` (et miroir) refuse un hook `Stop` de `.claude/settings.json` ou d'un JSON de `.codex/` qui cite `check-feature-freshness.sh`, même dans une commande composée (son code retour est ignoré sur `Stop`) ; seuls `stop-doc-gate.sh` et `stop-sequence.sh` portent ce contrôle. Tests rouge et verts dans `test-check-agent-config.sh`. `quality-gate.md` (et miroir) : la Phase 3 ne liste plus phase, blocages et journal, désormais lus par `aic.sh ship <scope/id>`.
- 2026-12-21 : réouverture courte. Sous le Bash 3.2 de macOS, sept boucles de `check-agent-config.sh` nourries par
  `< <(commande)` écrivaient (`ok`, `ko`, ou les deux par `check_command_refs`) pendant que la commande tournait
  encore : l'écriture pouvait être interrompue (« Interrupted system call ») et le script s'arrêtait en code 1 en
  perdant des lignes, même sur une configuration valide. Les sept lisent désormais toute leur entrée dans un tableau
  avant d'écrire, remède écrit en ligne dans chaque boucle (aucune fonction créée) ; la boucle qui range la liste des fichiers `.codex` n'écrit rien et reste telle
  quelle. Sorties et codes de retour inchangés. Scénario sous `/bin/bash` 3.2 dans `test-check-agent-config.sh`.
  Détail et preuves : worklog, entrées du 2026-12-21.
- 2026-12-22 (traversée par `quality/doctor`, contrôle des hooks Git) : `doctor.sh` contrôle chaque hook livré dans le dossier que Git utilise ; aucun changement de comportement de cette fiche.
