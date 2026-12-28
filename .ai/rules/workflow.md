# Rules — workflow

À charger seulement si le routage ou le cycle de livraison est ambigu.

## Cross-Scope Handoff

```
HANDOFF
  from_scope: <scope_actuel>
  to_scope: <scope_cible>
  status: <en cours / bloqué / prêt>
  files_touched: [...]
  pending: [...]
  risks: [...]
```

Attendre confirmation utilisateur avant de changer de scope primaire.

## Subagents

- Agent principal responsable : garde le scope primaire, intègre les retours, ferme les agents inutiles.
- `explorer` : lecture seule, question ciblée, aucune modification.
- `worker` : write-set explicite et disjoint ; ne touche pas les fichiers hors assignation.
- Fanout : déléguer seulement si le travail parallèle réduit le risque ou le temps sans bloquer la décision suivante.
- Sortie obligatoire : résumé, fichiers lus/modifiés, risques, checks lancés ou non lancés.
- Reprise : un agent n'est continué que juste après son retour, pour compléter sa propre mission sur des fichiers déjà lus, et au plus deux fois ; une autre étape (correction de revue) ou une longue attente part dans un agent neuf avec un brief court.
- Chantier en plusieurs lots : chaque lot porte sa boucle et rend un retour court, le coordinateur arbitre et confie le travail mécanique.
- Détail : `.ai/workflows/subagent-contract.md` ; plusieurs lots : `.ai/workflows/subagent-lots.md`.

## Isolation des tâches concurrentes (worktree)

- Une tâche lancée en parallèle d'une autre session d'agent = un `git worktree` dédié, jamais le checkout principal partagé : `git fetch origin && git worktree add -b <tache> ../<repo>.worktrees/<tache> origin/<base>` (`-b` ⇒ vraie branche, pas une HEAD détachée).
- Pourquoi : checkout partagé + hook `Stop` `auto-worklog-flush.sh` ⇒ churn worklog, WIP mélangé, risque de travail en double.
- Avant d'écrire dans le checkout principal, vérifier les sessions actives : `ps aux | grep 'claude --output-format'` (ou l'équivalent Codex).
- Le checkout principal reste sur la branche d'intégration, propre, pour lecture et opérations git ; le garder à jour : `git fetch && git merge --ff-only origin/<base>`.
- Fin de tâche : `git worktree remove <path>` puis supprimer la branche mergée (sinon worktrees orphelins et bases périmées).

## Hooks Codex

- Générés par défaut quand `codex` est sélectionné (opt-out `enable_codex_hooks=false`) ; les hooks Git et checks `.ai/scripts/*` restent la garantie stable.
- Autorisé : commande déterministe, versionnée, timeout explicite, non interactive.
- Interdit comme garantie : Auto-review, hook LLM, injection de contexte non bornée ou non testée.
- Détail : `.ai/workflows/codex-hooks-parity.md`.

## MCP

- Aucun serveur MCP par défaut.
- Utiliser MCP seulement avec allowlist explicite, besoin clair, provenance des données et fallback sans MCP.
- Ne jamais stocker de secrets dans `.ai/`, `template/` ou les shims.
- Détail : `.ai/workflows/mcp-policy.md`.

## Sortie

Près de la fin d'une modification ou d'une livraison, charger
`.ai/quality/QUALITY_GATE.md`.

> Ajouter ici uniquement les routes, conventions de branches ou règles PR propres à ai_context.
