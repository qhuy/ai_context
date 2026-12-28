# Worklog — workflow/agent-model-guard

## 2026-10-28 — création et livraison (v1.16.0)

- Contexte : mesure du 2026-10-27 sur un projet consommateur, quatre délégations d'implémentation lancées sans `model` (environ 30 % de la consommation de la journée). La règle de choix du modèle existait (`.ai/agent/response-style.md`), rien ne la faisait respecter.
- Recherche préalable de fiche existante : `features-search` sur délégation / modèle / sous-agent ne remonte que `workflow/agent-behavior` (la règle en texte) et `workflow/ecosystem-usage-watch` ; aucune ne porte un contrôle déterministe sur l'outil `Agent`. Nouvelle fiche justifiée.
- Livré :
  - `template/.ai/scripts/agent-model-guard.sh.jinja` et son miroir `.ai/scripts/agent-model-guard.sh` (identiques, comme les autres hooks) ;
  - entrée `PreToolUse` à matcher `Agent` dans `template/.claude/settings.json.jinja` et `.claude/settings.json` ;
  - `tests/unit/test-agent-model-guard.sh` ;
  - README (variable `AIC_AGENT_MODEL_GUARD`, ligne Honnêteté runtime), CHANGELOG v1.16.0, PROJECT_STATE, MIGRATION.
- Implémentation de référence : hook local personnel de Huy (`~/.claude/hooks/agent-model-guard.sh`), lu sans modification. Adaptations : en-tête et convention des autres hooks, `_lib.sh`, échappatoire `AIC_AGENT_MODEL_GUARD`, fail-open explicite sans `jq`, valeur blanche traitée comme vide, motif construit par `jq --arg`.
- Hors périmètre acté : aucun équivalent Codex ; pas de répercussion vers les projets consommateurs (autre étape).

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- test adapté à Git Bash, mêmes vérifications ailleurs : `test-agent-model-guard.sh`.
