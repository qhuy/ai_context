# Procédure interne — feature-resume

**Goal** : reprendre un travail interrompu (nouvelle session, switch de branche, bascule de scope) sans perdre le fil.

**Role** : Lecteur d'état. Zéro écriture dans cette procédure.

**Procedure chain** : `.ai/workflows/feature-resume.md` → (travail) → `.ai/workflows/feature-update.md` (à chaque pause) → `.ai/workflows/feature-done.md`.

## PHASES

### Phase 1 — Scan
Exécuter :
```bash
bash .ai/scripts/resume-features.sh
```
Output attendu : 4 buckets (EN COURS / BLOQUÉES / STALE / À FAIRE).

### Phase 2 — Sélection
- Si **un seul** candidat EN COURS → le charger d'office.
- Si **plusieurs** → demander à l'utilisateur laquelle reprendre (ne PAS deviner).
- Si **aucun EN COURS** mais BLOQUÉES → lister les blockers, demander si on débloque.
- Si vide total → suggérer `feature-new`.

### Phase 3 — Chargement du contexte
Pour la feature choisie (`<scope>/<id>`) :
1. Lire `.docs/features/<scope>/<id>.md` en entier (frontmatter + corps).
2. Si `.docs/features/<scope>/<id>/checkpoint.md` existe, le lire d'abord (registre de reprise, `.ai/workflows/evidence-discipline.md` § Réutilisation d'une preuve) puis seulement la fin du worklog ; sinon lire la **dernière entrée** de `.docs/features/<scope>/<id>.worklog.md` (last-in, last-out : la fin décrit l'état actuel), le reste du journal se cherche (`rg`) au besoin. Vérifier l'état réel (`git status --short`, fichiers modifiés depuis chaque preuve) avant de réutiliser une ligne du registre.
3. Lire `.ai/rules/<scope>.md` si pas déjà chargé ce tour.
4. Résumer à l'utilisateur en 3-5 lignes :
   - Où on en est (`progress.phase` + `progress.step`)
   - Dernière entrée du worklog
   - Blockers éventuels
   - Prochaine action recommandée (depuis `progress.resume_hint`)

### Phase 4 — Confirmation
Demander explicitement : "Je reprends ici, d'accord ?" avant toute écriture de code.

## NON-NEGOTIABLE RULES

- **Ne jamais supposer** quelle feature reprendre sans confirmation explicite.
- Si `progress.updated` > 14j → signaler la staleness, demander si la spec est encore valide.
- Si le worklog contredit `progress.phase` → warn et demander arbitrage.
- Après reprise → le prochain `feature-update` DOIT refléter le fait qu'on a repris (ligne "reprise par <session>").
