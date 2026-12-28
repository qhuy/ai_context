# Procédure interne — document-feature

**But** : créer, mettre à jour, auditer ou préparer la clôture d'une fiche feature de `.docs/features/**`. Elle documente le comportement et l'état du travail ; aucun code applicatif.

Les règles propres à un projet vivent dans `.ai/project/**` et se chargent par `.ai/project/index.md`, seulement s'il existe.

## Mode et entrées

| Mode | Usage | Procédure à suivre |
|---|---|---|
| `init` | créer une fiche et son journal | `.ai/workflows/feature-new.md` |
| `update` | aligner la fiche et le journal avec l'intention ou les fichiers touchés | « Mise à jour » ci-dessous |
| `audit` | comparer fiche, journal, `touches` et delta sans éditer, sauf demande explicite | « Audit » ci-dessous |
| `handoff` | passer le travail qui quitte le scope primaire | `.ai/workflows/feature-handoff.md` |
| `done-check` | vérifier qu'une fiche est prête pour `feature-done` | « Vérification avant clôture » ci-dessous |

Inférer depuis la demande et le dépôt le mode, le `scope`, l'`id` (il nomme le périmètre engagé), le `title`, l'intention et les chemins. Demander seulement ce qui ne peut pas être inféré.

## Scope

Un seul scope primaire : `core` (runtime, template, scripts, schéma, Copier), `workflow` (procédures agent, skills, cycle de vie, handoff), `quality` (contrôles, gates, CI, freshness, coverage), `product` (initiative, roadmap, décision, traceability). Les scopes d'un projet viennent de `.ai/project/index.md`.

Travail sur un deuxième scope : documenter le primaire, puis produire un `HANDOFF` ; ne pas continuer en silence dans l'autre.

`legacy` est un scope custom, jamais créé par défaut. L'utiliser seulement s'il est activé, pour un livrable borné : ancien comportement ou source historique, comportement cible, contrat de compatibilité, frontière de migration, gaps connus, note de dépréciation ou de rollback, source d'evidence, et handoff si l'implémentation relève d'un autre scope.

## Trouver la fiche

Démarrer avec la demande, `.ai/index.md`, `git status --short` et une recherche ciblée (`rg`) ; charger le reste au besoin, la gate seulement en fin de modification ou pour une doc risquée. Ne pas lister toutes les features.

1. `scope/id` fourni → vérifier `.docs/features/<scope>/<id>.md`.
2. Chemin connu → `bash .ai/scripts/features-for-path.sh <path> --with-docs`.
3. Intention seule → `features-search.sh`, puis `docs-search.sh --stage features` si les candidats sont absents ou insuffisants, puis `--stage other-docs`. Lire les extraits avant les documents complets.
4. Dire si la documentation est suffisante, partielle ou absente du périmètre recherché ; une erreur ou une troncature est une recherche incomplète.
5. Une fiche existante couvre l'intention → la compléter ; plusieurs → prendre la plus cohérente ou demander. Proposer une nouvelle fiche seulement après cette vérification.

## Mise à jour

1. Lire la fiche, la dernière entrée du journal et les seuls fichiers utiles.
2. Corriger les sections devenues fausses ou incomplètes ; garder les décisions historiques valides. Règle métier écrite ou changée, même si une consigne locale demande de la résumer : `.ai/workflows/business-knowledge.md`, « Agents et routines automatiques ».
3. Ajouter au bas du journal, sans toucher aux entrées passées :

```md
## <YYYY-MM-DD> — update
- Intent : <changement documenté>
- Fichiers/surfaces : <paths>
- Décision : <ce qui est décidé> — <raison> — <coût si elle est fausse>
- Validation : <commandes lancées ou prévues>
- Next : <resume_hint si utile>
```

La ligne « Décision : » suit `.ai/workflows/feature-update.md` (Phase 3) ;
sans décision, elle est omise.

4. L'orientation change → mettre à jour `progress.*` et `progress.updated`.

## Audit

Lecture seule par défaut. Vérifier :

- `touches` couvre les fichiers réellement concernés ; `depends_on` est complet et minimal ;
- le journal existe et est récent ; `progress.phase` et `status` disent l'état réel ;
- les validations attendues et les docs impactées sont écrites ;
- aucun travail d'un autre scope n'est caché dans la fiche ;
- règles métier recopiées et liens douteux (`bash .ai/scripts/aic.sh knowledge check-links`) : `.ai/workflows/business-knowledge.md`, « Reprise des fiches existantes ».

```bash
bash .ai/scripts/build-feature-index.sh --write
bash .ai/scripts/check-features.sh
bash .ai/scripts/check-feature-freshness.sh --warn
bash .ai/scripts/check-feature-coverage.sh
bash .ai/scripts/check-ai-references.sh
```

Rendre `RESULT: OK | STALE | BLOCKED`, la fiche, les constats, les docs à mettre à jour et les commandes conseillées.

## Vérification avant clôture

```bash
bash .ai/scripts/check-features.sh
bash .ai/scripts/check-feature-docs.sh --strict <scope/id>
bash .ai/scripts/aic.sh knowledge check-links --declaration <scope/id>
bash .ai/scripts/check-feature-freshness.sh --warn
bash .ai/scripts/check-ai-references.sh
```

La fiche peut passer à `.ai/workflows/feature-done.md` si elle est complète, avec un journal à jour, des preuves de validation, les docs impactées mises à jour, aucun blocage et une décision d'impact documentaire explicite. Pas de DONE sans evidence.

## Restitution

Commencer par un résultat compréhensible : fiche créée ou mise à jour, audit
terminé, travail bloqué ou handoff requis. Garder les codes `DONE`, `UPDATED`,
`INIT_CREATED`, `AUDIT_ONLY`, `BLOCKED` et `HANDOFF_REQUIRED` dans l'artefact.
Les références de la fiche et du journal, le mode, les fichiers modifiés, la
validation et la décision d'impact documentaire restent obligatoires dans la
fiche ou le journal ; le message les résume avec des liens courts. Une
suggestion de commit, si elle est utile, s'écrit en français :
`docs(<scope>): met à jour <feature>`.
