# Workflow — aic-dev-plan

**Goal** : transformer une intention cadrée ou une feature existante en plan d'exécution vérifiable avant toute écriture de code.

**Role** : Planificateur structurant. L'agent identifie les surfaces, détermine l'ordre, liste les handoffs et les checks, puis recommande une suite lorsqu'elle est utile. Il ne produit aucun code et ne lance aucun chantier.

## INPUT

- Feature existante (`.docs/features/<scope>/<id>.md`) ou sortie d'`aic-frame`.
- Optionnel : scope primaire, contraintes connues, chemins ou technos explicitement mentionnés.
- Si l'intention n'est pas encore cadrée : STOP — rediriger vers `aic-frame` d'abord.

## CONTEXT LOADING

Obligatoire :

1. `.ai/index.md`
2. `.docs/features/<scope>/<id>.md` si une feature est fournie ou déduite
3. `.ai/rules/<scope>.md` si le scope est identifiable et utile à l'ordre ou aux contrats

On-demand seulement :

- Règles techno (ex. `.ai/rules/back.md`, `.ai/rules/front.md`) seulement si la surface est clairement impliquée et si le fichier existe.
- `.ai/workflows/subagent-contract.md` seulement si le plan propose une délégation à des subagents.
- `.ai/quality/QUALITY_GATE.md` si l'intention mentionne DONE, ship ou quality gate.

Ne pas précharger le reste.

## PHASES

### 1. Surfaces

Identifier toutes les surfaces impliquées par la feature :

- back, front, CLI, template Copier, docs, CI, scripts, contrat API/DTO, MCP, agents/skills, infra.

Par surface, préciser : scope probable, fichiers ou patterns probables, et si un **contrat traversant** existe (API, DTO, auth, droits, données ou erreurs entre deux surfaces ou deux agents).

Règles métier de la fiche (`knowledge_applies`, `knowledge_proposes`) : les citer dans le plan, avec `bash .ai/scripts/aic.sh knowledge impacts <lien>` pour une proposition ; `.ai/workflows/business-knowledge.md`, « Cycle d'une proposition ».
Une étape qui écrirait une règle métier dans le livrable au lieu de lier sa référence bloque le plan : faire créer la référence d'abord ; `.ai/workflows/business-knowledge.md`, « Règles métier derrière une intention ». Une fiche qui propose une règle vers une référence encore absente (`to_create`) ne passe pas en développement avant sa création dans le dépôt de code.

### Réutilisation technique

Si une étape crée ou étend une mécanique générique, appliquer
`.ai/rules/utility-reuse.md` avant l'implémentation : candidats du mesh et du code,
décision réutiliser/étendre/créer, environnement et racine canonique.

### 2. Ordre d'exécution

Appliquer les règles de séquencement :

- **Contrat-first** : si API, DTO, auth, droits, données ou erreurs changent entre surfaces → stabiliser le contrat avant d'implémenter les consommateurs.
- **Exception exploration** : si l'utilisateur veut une exploration UI d'abord → le dire explicitement et noter le risque de désynchronisation contrat.

Par étape : surface, rôle, write-set résumé, durée estimée (court/moyen/long), prérequis, checks post-étape.

### 3. Handoffs

**Cross-scope** : tout passage vers un autre scope primaire produit un bloc HANDOFF explicite :

```text
HANDOFF
  from_scope: <scope_actuel>
  to_scope: <scope_cible>
  status: prêt
  files_touched: [...]
  pending: [...]
  risks: [...]
```

Attendre confirmation utilisateur avant de changer de scope. Option de chantier autonome : pour un périmètre que la fiche annonce, l'ordre des lots remplace cette confirmation ; ailleurs, le classement de `dev-chantier.md` s'applique.

**Subagents** : si délégation parallèle proposée, charger `.ai/workflows/subagent-contract.md`. Chaque subagent doit avoir un rôle, un write-set explicite et disjoint, les fichiers interdits et les checks attendus.

### 4. Risques et inconnues

Classer explicitement :

| Catégorie | Règle |
|---|---|
| **BLOQUER** | empêche de commencer ou de finir sans décision ; exige question ou arbitrage |
| Hypothèse | autorisée si ne change probablement pas scope/route/DONE |
| Risque accepté | conséquence écrite + validation prévue |

Une inconnue ne peut pas rester hypothèse si elle a une probabilité crédible de changer le scope, la route ou le critère de DONE.

## RESTITUTION ET PLAN DURABLE

Commencer par l'ordre recommandé et sa raison. Donner le scope primaire et la
feature, puis les surfaces, étapes, contrats entre surfaces, risques et
handoffs qui s'appliquent. Omettre toute rubrique vide et ne déclarer ni
`aucun` ni une prochaine action pour remplir un format.

Chaque étape du plan conserve son rôle, son périmètre de fichiers, ses
prérequis, sa durée estimée et ses checks. Si le plan est écrit dans un artefact
durable, conserver aussi la table des surfaces avec scope, contrat et fichiers,
ainsi que les risques classés, tous les blocs HANDOFF requis et la décision de
délégation, y compris l'absence de délégation. La réponse peut résumer cet
artefact avec un lien court.

Si une décision bloque le plan, expliquer l'enjeu, les options viables et leurs
conséquences, recommander une option, puis poser une seule question selon
`.ai/agent/response-style.md` et attendre.

## Option de chantier autonome

Seulement quand `AI_CONTEXT_DEV_UNATTENDED=1` est posée et qu'un chantier est lancé (fiche
`workflow/aic-dev-chantier-autonome`, lot 4) ; sinon, cette section ne s'applique pas.

1. Lister les éléments à couvrir : `bash .ai/scripts/aic.sh dev elements <scope/id>...`. Ce sont
   les puces de premier niveau des sections « Comportement attendu » et « Validation » de chaque
   fiche, lues sur la branche d'intégration ; une section sans puce compte chacun de ses paragraphes.
2. Écrire le plan hors du dépôt, en Markdown, avec deux tableaux :
   - `## Lots` : `| Lot | Périmètre | Fiche | Dépend de | Titre |`, numéros `01`, `02`… dans
     l'ordre de création, dépendances par numéro (`—` si aucune) ; colonne facultative `Revues`
     quand la fiche ou le cahier du chantier exige une autre revue que l'adverse à chaque ronde :
     `[adverse, completude]`, écrite dans la clé `required_reviews` du fichier de lot (vide ou
     `—` : adverse seule) ;
   - `## Couverture` : `| Élément | Lots |`, chaque élément couvert par un lot de sa fiche.
   Au moins un lot par périmètre annoncé par chaque fiche : `scope`, plus la liste
   `secondary_scopes` du frontmatter. Deux dépendances d'un lot doivent être sur une même lignée :
   un losange est refusé.
3. Vérifier sans rien créer : `bash .ai/scripts/aic.sh dev check-plan <nom-court> <plan.md>`.
4. Créer : `bash .ai/scripts/aic.sh dev plan <nom-court> <plan.md>`. La commande revérifie les
   conditions (`dev launch`, dont yq v4) et le plan, puis commite `<docs_root>/batches/<identifiant>/` (un
   fichier par lot à l'état `planned`, `coverage.md`) sur la branche de suivi, la pousse et ouvre
   sa PR en brouillon, puis inscrit son adresse (`tracking_pr`) dans chaque fichier de lot par un
   second commit poussé. Code 4 : rien n'est créé, corriger le plan ; code 5 : blocage, l'état
   laissé est décrit.

Dans ce cas seulement, la règle « aucun commit, aucun lancement implicite » ne vise pas la branche
de suivi ; aucun code n'est écrit. Pendant le chantier, un **BLOQUER**, une décision bloquante ou un
passage de relais suivent le classement des situations d'arrêt de `.ai/workflows/dev-chantier.md` :
aucune question n'est posée.

## NON-NEGOTIABLE RULES

- Aucun code dans ce skill.
- Aucun commit, aucun lancement implicite de chantier (seule exception : section « Option de chantier autonome »).
- Si le contrat traversant ou la techno cible est inconnue → marquer **BLOQUER**, ne pas enterrer en hypothèse.
- Si délégation proposée → charger `.ai/workflows/subagent-contract.md` et appliquer ses règles.
- Pas de liste neutre : prendre position sur l'ordre et sur la prochaine action si une suite est utile.
- Un scope primaire reste actif : HANDOFF explicite pour tout changement de scope.
- Si l'intention n'est pas cadrée → STOP, rediriger vers `aic-frame`.
