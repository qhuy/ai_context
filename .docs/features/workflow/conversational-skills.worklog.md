# Worklog — workflow/conversational-skills

## 2026-04-24 — création

- Feature créée par /aic-feature-new
- Scope : workflow
- Intent initial : skill ombrelle `/aic` qui accepte une phrase libre et infère intent + cible + champs avant d'invoquer le bon skill `/aic-*` sous le capot
- Déclencheur : friction UX rencontrée par le créateur lui-même pendant le dog-fooding (cf commit c4d504e + discussion qui a suivi)
- Décision : approche A (sucre syntaxique additif), pas de hook auto, pas de TUI
- Prochaine étape : valider la liste exhaustive des intents détectables + écrire SKILL.md + workflow.md sous `template/.claude/skills/aic/`

## 2026-04-24 — re-spec v3 (auto-progression invisible)

- Bascule de design dans la même séance dog-fooding, déclenchée par 2 questions du créateur :
  1. *« quel skill utiliser pour la suite ? »* → révèle que les 5 skills /aic-* (hors resume) sont juste de la **comptabilité d'état** déclenchée à la main
  2. *« je dois pas dire 'c'est livré', tu lances les tests, tu sais ! »* → confirme que ces transitions doivent être **inférées par l'agent**, pas demandées à l'humain
- Itérations explorées :
  - v1 : wrapper additif `/aic` au-dessus des 6 skills (commit 18f4c91) — *trop dense*
  - v2 : remplacement des 6 skills par 1 conversationnel `/aic` — *toujours manuel*
  - v3 : **auto-progression invisible par hook `Stop` ; `/aic` rétrogradé en override** ✅
- Préfixe forcé `/aic` sur tous les prompts envisagé puis rejeté (friction sans gain).
- Renommage de l'`id` rejeté pour stabilité (extension du périmètre, pas changement de fond).
- Garde-fous : règle asymétrique invisible / rapporté / demande explicite selon réversibilité de l'action.
- Snapshot d'état stocké en `.ai/.progress-history.jsonl` pour permettre `/aic undo`.
- next : implémenter le hook Stop d'auto-progression + SKILL.md /aic + assertion smoke-test ; rouvrir workflow/claude-skills pour acter la réduction de périmètre.

## 2026-04-24 12:23 — auto
- Fichiers modifiés :
  - copier.yml
  - template/AGENTS.md.jinja

## 2026-04-24 14:10 — auto
- Fichiers modifiés :
  - tests/smoke-test.sh

## 2026-04-24 18:27 — auto
- Fichiers modifiés :
  - copier.yml
  - tests/smoke-test.sh

## 2026-04-28 11:23 — auto
- Fichiers modifiés :
  - copier.yml
  - tests/smoke-test.sh

## 2026-04-28 12:04 — auto
- Fichiers modifiés :
  - copier.yml
  - tests/smoke-test.sh

## 2026-05-04 — freshness
- Impact indirect : le wrapper Codex `aic` reprend la sémantique conversationnelle de l'override `/aic`.
- Validation associée : smoke-test complet PASS.
## 2026-05-05 — freshness
- Impact transversal : le message post-copy guide les règles locales vers `.ai/project/index.md` sans ajouter de skill obligatoire.
- Validation associée : smoke-test PASS.

## 2026-05-06 — freshness
- Impact indirect : `copier.yml` expose `/aic-document-feature` comme commande intentionnelle optionnelle.
- Le langage naturel reste le chemin par défaut ; le skill sert aux cas où la documentation feature doit être cadrée explicitement.
- Validation associée : smoke-test PASS.
## 2026-05-06 — freshness
- Intent : tracer l'impact Copier indirect sur la surface conversationnelle `aic` et l'absence d'alias legacy.
- Validation : couvert par `check-features` et `tests/smoke-test.sh`.

## 2026-05-06 21:57 — update
- Intent : sécuriser l'override `/aic done`.
- Décision : `done` ne patch plus directement `status: done`; l'override délègue à `.ai/workflows/feature-done.md`.
- Validation : incluse dans la passe `workflow/intentional-skills`.

## 2026-06-01 12:33 — auto
- Fichiers modifiés :
  - copier.yml

## 2026-06-02 — update
- Intent : rendre `/aic` non-auto-invocable (doctrine commands-vs-skills de `mattpocock/skills` ; gain additif retenu après analyse comparée).
- Mécanisme par harness — Claude : `disable-model-invocation: true` ; agents non-Claude : garde prose dans la description.
- Surfaces : `.claude/skills/aic/`, `template/.claude/skills/aic/`, `.agents/skills/aic/`, `template/.agents/skills/aic/`.
- `touches` de la fiche étendu aux 4 surfaces `/aic`.
- Validation : check-shims + check-dogfood-drift + tests/smoke-test (lancés avant commit).

## 2026-06-02 00:27 — auto
- Fichiers modifiés :
  - template/.claude/skills/aic/SKILL.md.jinja

## 2026-06-29 — couverture incidente (C1 : shims derives d AGENTS.md)
- Surface partagee touchee (shims AGENTS.md/CLAUDE.md ou gabarits). Aucun changement de comportement propre a cette feature.

## 2026-06-29 11:39 — auto
- Fichiers modifiés :
  - template/AGENTS.md.jinja

## 2026-07-03 — done
- Intent : clôturer l'UX zéro skill et l'override `/aic` après validation des hooks, du smoke et des surfaces non-auto-invocables.
- Fichiers/surfaces : `.docs/features/workflow/conversational-skills.md`, `.docs/features/workflow/conversational-skills.worklog.md`.
- Décision : statut `done`; l'override `/aic` reste explicite, l'auto-progression normale reste invisible puis rapportée.
- Validation : relecture des 4 surfaces `/aic`; `bash .ai/scripts/check-feature-docs.sh --strict workflow/conversational-skills`; `bash .ai/scripts/check-shims.sh`; `bash .ai/scripts/check-dogfood-drift.sh`; `bash .ai/scripts/check-features.sh --no-write`; `bash tests/smoke-test.sh`.
- Next : aucune action immédiate.

## 2026-07-06 — couverture incidente (workflow/evidence-discipline)
- `template/AGENTS.md.jinja` : hard rule anti-supposition + condensation « Shim lean » (15 lignes préservées). Aucun changement des skills conversationnels. Validation portée par `workflow/evidence-discipline`.

## 2026-08-07 14:27 — auto
- Fichiers modifiés :
  - template/AGENTS.md.jinja

## 2026-09-07 — couverture incidente (workflow/agent-behavior)

- Le condensé de `AGENTS.md` et de son template impose la restitution adaptée et la question unique avec modèle conseillé.
- Aucun hook, déclenchement conversationnel, override `/aic` ou mécanisme d'auto-progression ne change. Validation du lot suivie dans `workflow/agent-behavior`.

## 2026-09-12 — couverture incidente (workflow/agent-behavior)

- Propagation mécanique du condensé après refonte de la frontière de délégation sur trois grandeurs mesurées : une ligne remplacée, 12 lignes inchangées. Aucun contrat de shim, mécanisme dogfood ou déclenchement conversationnel modifié ; validation suivie dans `workflow/agent-behavior`.

## 2026-09-12 — couverture incidente (workflow/agent-behavior, C2)

- Propagation mécanique du condensé après ajout de l'échelle des niveaux de réflexion : la ligne de délégation porte le niveau à côté du barreau, 12 lignes inchangées. Aucun contrat, mécanisme dogfood, déclenchement conversationnel ou template de registre modifié ; validation suivie dans `workflow/agent-behavior`.

## 2026-11-23 — gate proportionnée (`quality/allegement-regles-fin-de-tache`, lot 4, surface traversée)

- `template/AGENTS.md.jinja` : ligne « Fin de tâche » reformulée (voir `core/agents-md-shim-canonical`) ; condensé de restitution inchangé. Expérience accordée par Huy le 2026-11-23 (« lance le lot 4 après la fusion ») : « Modification vérifiée » ne lance plus la suite complète, « Prêt à livrer » la garde. Détail, retour en arrière et protocole de mesure dans la fiche porteuse.

## 2026-11-24 — liste de la gate proportionnée réduite (`quality/allegement-regles-fin-de-tache`, lot 4b, surface traversée)

Décision de Huy du 2026-11-24 après la mesure du lot 4 (« go, on garde et on réduit la liste ») : en « Modification vérifiée », la gate ne demande plus à l'agent que les tests du périmètre touché et la décision d'impact doc ; les autres protections sont nommées avec ce qui les garantit, et `aic-ship` lance désormais `check-dogfood-drift.sh` et `check-text-hygiene.sh` dans le dépôt source. Gate et `QUALITY_GATE.md` modifiés ; aucune procédure de skill modifiée. Détail : fiche porteuse, section Lot 4b.
