# Procédure interne — feature-audit

**But** : trouver les écarts entre le code et les fiches, proposer des corrections, ne jamais écrire sans confirmation. Toute écriture est déléguée à `.ai/workflows/feature-new.md` ou `.ai/workflows/feature-update.md`, jamais faite directement dans `.docs/features/`.

**Mode explicite obligatoire** : `discover <scope>` (dossier `.docs/features/<scope>/` existant) ou `refresh <scope>/<id>` (fiche existante). Absent → le demander, ne rien inférer.

**Essai à blanc par défaut.** `--apply` est une demande de l'utilisateur à cette procédure, jamais une option du script ; sans elle, aucune écriture.

À lire : `.ai/index.md`, la liste de `.docs/features/<scope>/`, `.ai/.feature-index.json` (absent → `build-feature-index.sh`) ; en `refresh`, la fiche et son journal.

## Mode `discover <scope>`

1. **Collecter.** Lister les `touches:` des fiches ouvertes du scope (`draft`, `planned`, `active`), puis les fichiers modifiés récemment : `git log --name-only --since="90 days ago" -- <scope-relevant-paths>` (90 jours par défaut). Orphelins = fichiers modifiés qu'aucun `touches:` ne couvre, globs compris.
2. **Proposer.** Grouper les orphelins proches (même dossier, commits liés) et afficher :

```
| Fichiers orphelins | id proposé | title inféré |
|---|---|---|
| src/foo/*.ts | foo-handler | Foo handler |
```

3. **Appliquer**, seulement avec `--apply` : demander une confirmation **par ligne** (`y/n/skip/edit`), jamais en lot silencieux. Sur `y` ou `edit`, suivre `.ai/workflows/feature-new.md` avec les valeurs validées.

## Mode `refresh <scope>/<id>`

1. **Comparer** la fiche et son journal avec `git log --name-only` :
   - `touches:` déclarés et fichiers réellement modifiés ;
   - `depends_on:` et identifiants cités dans le journal ;
   - `progress.updated` et date du dernier commit touchant la fiche ;
   - `status` et signaux (journal récent, phase `done` cohérente) ;
   - règles métier recopiées et liens douteux (`bash .ai/scripts/aic.sh knowledge check-links`) : `.ai/workflows/business-knowledge.md`, « Reprise des fiches existantes ».
2. **Proposer** le frontmatter avant et après, avec les motifs (ex : « touches: ajoute `src/bar.ts` — modifié 12 fois sur 90j sans entrée dans touches »).
3. **Appliquer**, seulement avec `--apply` : demander une confirmation globale (`y/n`), puis suivre `.ai/workflows/feature-update.md`, qui tient la date et le journal.

## Validation après écriture

```bash
bash .ai/scripts/build-feature-index.sh --write
bash .ai/scripts/check-features.sh
```

Rouge → le signaler à l'utilisateur, sans corriger en silence ni masquer. Jamais de `grep -r` : `git log --name-only` et l'index suffisent.
