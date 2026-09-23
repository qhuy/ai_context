# Procédure interne — project-guardrails

**Goal** : produire / mettre à jour `.ai/guardrails.md` avec les **non-goals** et le **glossaire métier** du projet — pour orienter l'agent et éviter qu'il dérive vers des features non souhaitées ou utilise un vocabulaire imprécis.

**Role** : Scribe + design partner. Pas de code applicatif dans cette procédure — uniquement documentation d'orientation agent.

**Quand l'invoquer** : 1-2 fois dans la vie d'un projet. Bootstrap après `copier copy`, puis révisions ponctuelles quand les non-goals évoluent (pivot produit, nouveau scope explicitement abandonné).

**Pourquoi pas Vision/Users ici** : ces sections sont déjà dans le README et la `project_description` (copier). Dupliquer = désynchronisation garantie. Cette procédure se concentre sur ce qui n'est *jamais* écrit ailleurs.

## PRECONDITION

- Le projet a été scaffoldé par `copier copy` (présence de `.ai/index.md` et `.copier-answers.yml` recommandée mais non obligatoire).
- L'utilisateur a une idée claire d'au moins 1 non-goal. Sinon, poser une seule
  question de cadrage, attendre, puis traiter la suivante si nécessaire.

## MANDATORY READS

- `.ai/index.md` (séquence canonique — pour vérifier que `guardrails.md` reste on-demand)
- `.ai/guardrails.md` si présent (mode update)
- `.copier-answers.yml` si présent (récupérer `project_name` et `project_description` comme contexte de cadrage)
- `README.md` du projet (rapide scan — pour ne PAS dupliquer ce qui s'y trouve déjà)

## PHASES

### Phase 1 — Cadrage

1. **Détection** : `.ai/guardrails.md` existe-t-il ?
   - **Présent** → le lire, résumer ce qui change, recommander `update` (préserve le contenu) ou `replace` (le remplace), puis poser une seule question et attendre. `cancel` reste possible sans être présenté comme un choix équivalent.
   - **Absent** → mode bootstrap, aller en Phase 2.

2. **Pré-remplissage** : si `.copier-answers.yml` présent, lire `project_name` et `project_description` pour cadrer les questions à venir (« Le projet est *<description>*. Qu'est-ce qui est *explicitement* hors-scope ? »).

### Phase 2 — Non-goals (obligatoire, ≥1 item)

Dialogue ciblé. Chercher d'abord ce que le dépôt permet d'établir, puis poser
une seule question à la fois. Exemples à utiliser séparément :
- « Quelles fonctionnalités, types d'utilisateurs ou cas d'usage sont *explicitement* abandonnés ? »
- « Y a-t-il des architectures / technologies / patterns qu'on a *décidé* de ne pas adopter (avec raison documentée) ? »
- « Des sujets que tu as déjà refusés à plusieurs reprises ? »

Pour chaque non-goal recueilli :
- Formuler en 1-ligne actionnable (« pas de SSO entreprise », pas « pas de complexité »).
- Demander une raison courte si non-évidente (« pour éviter que l'agent ne propose `Auth0`/`Okta` à chaque scaffold auth »).

**Refus** : si 0 item après 2 relances, abort avec message :
```
project-guardrails — abort
Aucun non-goal défini. Sans non-goals explicites, cette procédure n'apporte pas de valeur (le glossaire seul peut vivre dans le README).
Reviens quand tu as identifié au moins 1 hors-scope clair, ou édite directement le README pour le glossaire.
```

### Phase 3 — Glossaire métier (optionnel)

Une fois les non-goals obtenus, demander si du vocabulaire métier doit être
conservé tel quel. Expliquer l'enjeu, poser cette seule question selon
`.ai/agent/response-style.md`, puis attendre.

- Si **non** ou liste vide → section omise.
- Si **oui** → recueillir entrées au format `Terme → définition` (1-ligne), puis, pour chaque terme, les synonymes à proscrire (« Éviter : … ») — ligne obligatoire dès qu'un synonyme trompeur existe, omise sinon. C'est la ligne « Éviter » qui empêche l'agent de dériver vers `client` ou `compte` quand le projet dit `Customer` : sans elle, le glossaire ne fait que décrire.

### Phase 4 — Proposition + confirmation

Afficher un récap structuré :
```
À écrire dans .ai/guardrails.md :

Non-goals (N items) :
  - …
  - …

Glossaire (M entrées) :
  - … : … — Éviter : …
  - …

Recommandation : <écrire | ajuster, avec raison>
Question unique : <validation>
```

Expliquer la conséquence d'écrire ou d'ajuster, recommander une option, poser
une seule question avec la ligne de modèle prévue par
`.ai/agent/response-style.md`, puis attendre. Si `ajuster`, revenir au point
concerné. Si refus, annuler sans écriture.

### Phase 5 — Écriture

Écrire `.ai/guardrails.md` selon le template suivant (omettre la section Glossaire si vide) :

```markdown
# {{ project_name }} — Guardrails agent

> Ce que l'agent doit savoir pour rester dans les rails.
> Pour la vision/utilisateurs/architecture : voir le README du projet.
> Réviser via `/aic-frame` pour réviser.

## Non-goals (explicitement hors-scope)

L'agent ne doit *pas* proposer ou implémenter :
- <item 1> *(raison si non-évidente)*
- <item 2>

## Glossaire métier

Vocabulaire à utiliser tel quel :
- **<terme>** : <définition>
  _Éviter_ : <synonymes proscrits, séparés par des virgules>
- **<acronyme>** : <développé> — <définition>
  _Éviter_ : <formes à ne pas employer>

---
*Généré/mis à jour via `/aic-frame` le YYYY-MM-DD.*
```

> Note : utiliser le `project_name` réel du projet courant, pas `{{ project_name }}` littéral. Si non récupérable depuis `.copier-answers.yml`, demander à l'utilisateur.

### Phase 6 — Référence on-demand

Vérifier que `.ai/index.md` ne force pas `guardrails.md` dans Pack A.
- **Mention dans Pack A** → proposer de la retirer et de garder `guardrails.md` on-demand.
- **Aucune mention** → rien à faire.
- **Besoin d'un pointeur** → proposer une ligne hors Pack A, section On Demand :
  ```
  - `.ai/guardrails.md` : charger seulement pour cadrage produit, non-goals ou glossaire métier.
  ```

### Phase 7 — Restitution

Commencer par le résultat : fichier créé ou mis à jour, nombre de non-goals et,
s'il existe, nombre d'entrées du glossaire. Confirmer que le fichier reste hors
Pack A. Citer le fichier au lieu d'en recopier le contenu. Suggérer un commit
seulement si l'utilisateur prépare une livraison ; ne pas forcer une prochaine
étape.

## NON-NEGOTIABLE RULES

- **Proposition obligatoire avant écriture** : pas de `Write` silencieux.
- **Non-goals : ≥1 item** sinon abort (cf. Phase 2).
- **Glossaire : optionnel** — section omise si vide, pas écrite vide.
- **Pas de section Vision / Users / Roadmap** dans le fichier généré (intentionnel — éviter doublon avec README).
- **Pas de `feat:` commit** déclenché par cette procédure : c'est de la doc d'orientation, pas une feature applicative. Suggérer `chore(workflow):` ou `docs(workflow):`.
- **Idempotent** : ré-invocation = mode update sans perte de contenu sauf confirmation explicite (`replace`).
- **Pas d'injection runtime** : ne pas modifier `.ai/scripts/pre-turn-reminder.sh` ni `.ai/reminder.md`. `guardrails.md` est on-demand, pas Pack A.
