# Quality Gate — ai_context

Cette validation est **BLOQUANTE** après toute modification. « Modification
vérifiée », y compris sans commit, en exige la gate proportionnée,
sans suite complète : Evidence points 1 à 4 et décision d'impact doc ; le reste
est réservé à « Prêt à livrer ».
« Prêt à livrer » exige la validation complète, suite complète comprise.
« Lecture terminée » (aucune modification durable du dépôt) ne l'exige pas.
Définition des trois états et de la gate proportionnée :
`.ai/workflows/quality-gate.md`. À lire avec `.ai/index.md`.

## Ce que les scripts ne décident pas

`aic.sh ship` lance les contrôles et imprime leur tableau. Reste à l'agent et à l'utilisateur :

- le domaine et la fiche choisis sont les bons, et la fiche raconte le vrai contrat ;
- un fichier signalé orphelin mérite une fiche, ou pas ;
- les tests lancés couvrent le changement ;
- chaque constat d'une relecture est vérifié avant d'être endossé. Relever le niveau si le risque le justifie ; une sortie vide, tronquée ou en erreur ne vaut jamais `go` ;
- un rouge déjà présent sur la base est nommé dans la PR, et la suite d'un `skipped` est décidée ;
- une copie qui diverge de sa règle métier de référence : `.ai/workflows/business-knowledge.md`, « Reprise des fiches existantes ». Règles publiées sans relecture valide **bloquantes par défaut**, sauf `knowledge.reviews_strict: false`.

## Utilitaires et capacités techniques

- Appliquer `.ai/rules/utility-reuse.md` : preuve de recherche, décision justifiée,
  emplacement canonique et fiche de capacité ; vérifier aussi les helpers locaux.
- `check-features.sh --no-write` inclut le contrôle structurel des capacités.
- NO-GO de revue si une nouvelle mécanique générique contourne la racine commune
  ou si sa création ne porte aucune recherche documentée. Les doublons de sens
  non déclarés restent à détecter en revue, pas par le seul contrôle du mesh.

## Evidence (obligatoire)

Avant d'annoncer « Prêt à livrer », fournir les six points ; avant « Modification vérifiée », les points 1 à 4 (gate proportionnée) :

1. **Diff ciblé** des fichiers touchés (pas de `git diff` complet).
2. **Build** vert (commande locale + nom).
3. **Tests** passés sur le périmètre touché (commande + résultat).
4. **Lint / format** OK si le projet en a.
5. **Preuve de revue** (« Prêt à livrer » seulement) : une revue déposée dans `.docs/features/<scope>/<id>/review/` avec l'empreinte du delta courant et d'un niveau qui couvre le risque du delta (`review-level.sh` : débat pour `risky` avec cockpit et deux fournisseurs ; sinon passe adverse croisée avec `crossed: yes`, ou même fournisseur en contexte neuf avec `review_note: revue non croisée` ; passe adverse pour `standard`, relecture en session pour `trivial`) ; `check-review-evidence.sh` rend `ok`. Un `missing`, `stale`, `blocked`, `insufficient`, `invalid` ou `error` est un NO-GO.
6. **Non-régression** (« Prêt à livrer » seulement ; pas exigée pour « Modification vérifiée ») : `check-baseline-regression.sh --reuse` rend `ok`, `preexisting` ou `skipped` ; `regression` et `inconclusive` sont des NO-GO. `inconclusive reason=base-non-creee` (copie de la base impossible à créer) reste NO-GO : le dire une fois et ne pas relancer tant que ni le delta ni l'environnement n'ont changé. La commande de suite complète est project-owned (`quality.full_test_cmd` dans `.ai/project/config.yml`).

### Essai réel

Pour tout changement de comportement, dès « Modification vérifiée ». Des tests verts ne prouvent pas que la vraie commande marche.

1. Lancer le produit comme l'utilisateur le fera : `bash .ai/scripts/aic.sh essai <arguments>` si `quality.try_cmd` est déclaré, sinon la commande du projet.
2. Utiliser le changement, puis essayer de le casser : entrée vide, étrange ou énorme, interruption, deux fois la même action, option désactivée. Jamais sur de vraies données ni par une action définitive.
3. Dire ce qui a été lancé et ce que cela a montré. Si rien ne démarre, donner l'erreur et écrire « non essayé » (`aic.sh essai --non "<raison>"`).

## Risk Ledger (par tâche non triviale)

Lister explicitement :

- Changements breaking ?
- Migrations de données / schéma ?
- Impact sur la sécurité / auth / tenancy ?
- Compatibilité arrière cassée ?

Si une case est cochée → confirmation utilisateur avant merge.

## Doc Impact Decision (obligatoire)

Avant d'annoncer « Modification vérifiée » ou « Prêt à livrer », déclarer l'une des décisions suivantes :

- **A — Aucun impact doc** : changement interne sans effet comportemental, justifié en une ligne.
- **B — Worklog seulement** : avancement, fix mineur ou décision locale sans changement de contrat.
- **C — Fiche feature mise à jour** : comportement, contrat, dépendance, scope, permission, API, UX ou règle métier modifiée.

Si la décision est **C**, la fiche feature concernée doit être modifiée dans le même changement. Si un fichier couvert par `touches:` est modifié, le hook `commit-msg` bloque le commit tant que la fiche feature ou son worklog associé n'est pas staged.

## Fiches (obligatoire)

**Toute** tâche qui ajoute ou modifie du comportement, même petite, **DOIT** créer ou mettre à jour une fiche `.docs/features/<scope>/<id>.md`, dans le dossier du domaine qui la réalise. En-tête : `.docs/FEATURE_TEMPLATE.md` ; `depends_on` cite les fiches dont elle dépend.

- **Au commit, bloquant** : un fichier couvert par `touches:` part avec sa fiche ou son journal (`check-feature-freshness.sh --staged --strict`). Sur une PR : `--base=<base> --head=<head> --strict`. L'historique plus ancien reste un avertissement (`--warn`).
- **Avant de clore** : la fiche fermée est complète (`check-feature-docs.sh --strict <scope/id>`). Sur tout le dépôt, seules les fiches `status: done` bloquent ; les autres ne font qu'avertir, sauf dans la CI source et en `adoption_mode=strict`.

## En fin de tour (hook, Claude et Codex)

Le hook relit le travail non commité, que le contrôle au commit ne voit pas. Il lit sans rien écrire.

- **Fiche oubliée** : **bloque** si un fichier couvert par une fiche a changé sans elle ni son journal. Un fichier couvert par aucune fiche est seulement signalé. Travail sur plusieurs tours ou refactor pur : `AIC_DOC_GATE=off`.
- **Tests rapides** (facultatif, `quality.fast_test_cmd`) : lancés quand le contenu hors documentation a changé. Un rouge bloque une fois par contenu ; un vert est réutilisé. `AIC_TEST_GATE=off` les coupe. Ils ne remplacent pas la suite complète de « Prêt à livrer ».
- **Essai réel** (facultatif, `quality.try_cmd`) : un changement que personne n'a essayé est signalé une fois par contenu, sans bloquer. Le contrôle prouve qu'un essai a tourné sur ce code, pas qu'il était bon. `AIC_TRY_GATE=off` le coupe. Git seulement.
- La garantie stable reste le contrôle au commit et la CI ; un agent sans hook n'a que ceux-là.

## Commits — Conventional Commits (BLOQUANT)

`<type>[(scope)][!]: <description>`, avec un type parmi `feat`, `fix`, `refactor`, `chore`, `test`, `docs`, `style`, `perf`, `ci`, `build`, `revert`.

- **`feat:`** porte sa fiche `.docs/features/<scope>/*.md` dans le même commit (bloqué par `.githooks/commit-msg`). Entre `feat` et `refactor`, c'est probablement `feat`.
- **`fix:` / `refactor:`** sur du code couvert : une entrée au journal (fiche `done` : une ligne d'Historique).

## Scope checklist (par scope)

| Scope | Items bloquants |
|---|---|
| core | Pack A lean lu, HANDOFF clair si cross-scope |
| quality | Evidence + feature mesh + Conventional Commits |
| workflow | Commits fr, pas de full diff |
