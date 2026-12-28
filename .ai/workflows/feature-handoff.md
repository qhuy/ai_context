# Procédure interne — feature-handoff

**But** : passer le travail d'une feature à un autre scope (obligatoire en cross-scope, `.ai/index.md`), une autre session ou un autre humain. Aucun code.

**Suite** : `.ai/workflows/feature-update.md` → **`feature-handoff`** → STOP et confirmation de l'utilisateur → reprise par `.ai/workflows/feature-resume.md`.

## Phase 1 — Vérifier

1. Lire la fiche et la dernière entrée de son journal. `progress.phase` à `done` → suivre `feature-done`, pas cette procédure.
2. Build ou tests sans preuve côté source → le signaler, continuer seulement sur confirmation de l'utilisateur.
3. Rien à faire côté cible → ce n'est pas une passation, seulement une mise à jour.

## Phase 2 — Bloc HANDOFF

Ajouter au bas du journal, sans remplacer un HANDOFF antérieur (plusieurs peuvent coexister) :

```
## <YYYY-MM-DD HH:MM> — HANDOFF → <target_scope>

### What delivered
- <puces>

### What next needs
- <puces : travail restant, fichiers, contrats à respecter, risques, validation attendue>

### Blockers
- <puces ou "aucun">

### Status
PENDING  <!-- PENDING | IN PROGRESS | DONE, mis à jour par la session cible -->
Source session : <id de session courante si dispo>
```

## Phase 3 — Frontmatter

- `progress.phase` : `spec` si la cible reprend le cadrage, sinon `implement` (demander)
- `progress.step` : `"handoff pending → <target_scope>"`
- `progress.resume_hint` : `"voir HANDOFF du <date> dans worklog"`
- `progress.updated` : date du jour

```bash
bash .ai/scripts/build-feature-index.sh --write
```

## Phase 4 — STOP

Résumer la passation en une ou deux phrases et demander explicitement la confirmation avant de changer de scope ou de session. **Ne pas écrire** de code côté cible dans le même tour. Un HANDOFF `PENDING` immobile plus de 7 jours est signalé STALE par `.ai/workflows/feature-resume.md`.

## Relais de session longue

Une session dont le contexte grossit relit tout son historique à chaque requête : au-delà d'environ 250 000 jetons, chaque tour coûte plusieurs fois celui d'une session neuve.

- Le hook de rappel ajoute une ligne d'alerte quand le contexte franchit `context.session_warn_tokens` (250 000 par défaut, 0 = désactivé), puis à chaque palier de 50 000. Il ne bloque rien.
- À l'alerte, finir l'étape en cours si elle tient dans la même réponse, puis terminer cette réponse par un **prompt de reprise complet dans un bloc à copier**. Pas de report à un point d'arrêt ultérieur, sauf dans le cas suivant.
- Exception : tant qu'une commande de fond, un agent délégué, une session lancée ou une relecture tourne, ne pas proposer de relais. Dire en une ligne que le relais viendra après son résultat, attendre sa fin, rendre le verdict, puis seulement terminer la réponse par le prompt de reprise, à jour de ce résultat. Un relais pendant qu'un processus tourne laisse un résultat en suspens entre deux sessions.
- Le prompt est autonome, lisible par une session qui ne sait rien : objectif ; décisions déjà prises avec leur preuve ; branche et fichiers modifiés (`git status --short`) ; fichiers à lire en premier ; prochaine action concrète ; ce qu'il ne faut pas refaire ; point ouvert. Pas de copie de sortie de commande ni de diff.
- Quand l'outil le permet (application de bureau), proposer en plus d'ouvrir soi-même la nouvelle session avec ce prompt, et ne le faire qu'avec l'accord de l'utilisateur. Ne jamais changer de session sans son accord.
- Aux paliers suivants (tous les 50 000), mettre le prompt à jour avec ce qui a changé depuis, au lieu de le répéter à l'identique.
- La compaction automatique reste un réglage personnel de l'outil (modèle, taille de fenêtre) : cette règle ne le remplace pas.
