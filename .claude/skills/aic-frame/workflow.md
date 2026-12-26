# Workflow — aic-frame

**Goal** : cadrer complètement une intention avant implémentation, puis recommander la bonne suite sans écrire de code.

**Role** : Cadreur critique. L'agent clarifie, challenge, factorise, découpe si nécessaire, prend position et produit une sortie exploitable. Il peut créer ou mettre à jour une fiche feature seulement après confirmation explicite.

## INPUT

- Intention libre : "je veux ajouter X", "améliorer Y", "prépare la feature Z".
- Optionnel : scope, feature existante, contrainte métier/technique, deadline, besoin de sortie durable, niveau demandé `low|standard|high`.
- Si l'intention est trop vague : chercher d'abord les faits accessibles, puis
  poser une seule question bloquante. Garder les décisions suivantes pour plus
  tard et ne pas produire de plan tant que les blocages ne sont pas résolus.
- Si l'intention est trop large pour une seule intention livrable : débrayer vers `aic-pilot` plutôt que créer un frame ou une feature globale.

## CONTEXT LOADING

Mandatory :

1. `.ai/index.md`
2. `.ai/rules/<scope>.md` si le scope est identifiable et utile
3. `.docs/features/<scope>/<id>.md` si la feature existe

On-demand seulement :

- `.ai/quality/QUALITY_GATE.md` si `progress.phase` ∈ {review, done}, ou intention nommée ship/done/review/quality-gate, ou changement contrat/sécurité/CI/doc canonique.
- `.ai/workflows/project-guardrails.md` seulement si la demande porte explicitement sur non-goals, glossaire métier ou `.ai/guardrails.md`.
- La seule section « Glossaire métier » de `.ai/guardrails.md` (pas le fichier entier), systématiquement si le fichier existe : quelques lignes, indispensables pour reconnaître un alias proscrit (« catalogue » pour « Feature mesh ») que l'intention seule ne permet pas d'identifier. Extraction bornée : `sed -n '/^## Glossaire métier/,/^## /p' .ai/guardrails.md`.
- `.ai/agent/posture.md`, `.ai/agent/initiative-contract.md`, `.ai/agent/response-style.md` seulement si la demande porte explicitement sur posture, diagnostic ou style.

Ne pas précharger le reste.

Avant de décider s'il faut reprendre ou créer une feature, appliquer la
recherche progressive définie dans `.ai/workflows/recherche-documentaire.md` : Feature Mesh par
`features-search.sh`, corps des fiches par `docs-search.sh --stage features`
si les candidats sont absents ou insuffisants, puis autres racines configurées
par `--stage other-docs` si nécessaire. Lire les extraits avant les documents
complets. Distinguer documentation suffisante, notes partielles et rien trouvé
dans le périmètre recherché ; une erreur ou une troncature reste une recherche
incomplète.

## NIVEAU DE CADRAGE

Choisir automatiquement un niveau `low | standard | high`, sauf choix humain explicite. Le conserver et le justifier dans l'artefact ; l'expliquer en mots courants dans le message seulement s'il aide à décider.
Si le travail grossit en cours de cadrage, s'arrêter, le dire et monter d'un niveau.

Déclencheurs :

- `low` : demande locale, faible risque, sans contrat durable ni reprise externe.
- `standard` : défaut pour une feature ou une évolution de workflow non critique.
- `high` : contrat agentique, workflow, runtime/template, CI, migration, multi-agent, reprise externe, AI Debate ou `execution_ref`.

Signaux à inspecter :

- Signal A — déclaration utilisateur : cadrage durable, reprise externe, AI Debate, `execution_ref`, plan d'action, décision d'architecture, migration, compatibilité, refonte de workflow ou skill.
- Signal B — détection lexicale : `skill`, `workflow`, `hook`, `quality gate`, `contrat`, `template`, `Claude`, `Codex`, `agent`, `orchestrateur`, `MCP`, `ADR`, `handoff`, `cross-scope`, `migration`, `schema`, `format`, `runtime`.
- Signal C — inspection ciblée : au plus deux familles de chemins parmi `.agents/skills/<nom>/`, `.claude/skills/<nom>/`, `.ai/workflows/<nom>.md`, `.ai/scripts/<nom>.sh`, `.docs/features/<scope>/<id>.md`, `template/.agents/skills/<nom>/`, `template/.claude/skills/<nom>/`.

Si le signal lexical est seul, confirmer par une justification d'une ligne pour éviter les faux positifs.
Si l'inspection révèle un contrat agentique, un format durable, un script partagé ou une surface template/runtime, passer `high`.

## DÉBRAYAGE VERS AIC-PILOT

Choisir `route=pilot` et recommander `aic-pilot` quand la demande porte sur :

- un audit général, une remédiation globale, un backlog de constats ou un suivi transverse ;
- plusieurs features, bugs, docs, décisions ou corrections à trier ;
- plusieurs scopes probables sans item actif unique ;
- un besoin explicite de ne rien oublier, suivre, prioriser ou jouer le rôle de chef de projet ;
- une demande qui créerait une fiche feature fourre-tout si elle restait dans `aic-frame`.

Dans ce cas :

1. Ne pas créer de fiche feature globale.
2. Produire une courte justification du débrayage.
3. Donner la première carte des sujets si elle est déjà visible.
4. Poser une seule question active ou indiquer de lancer `aic-pilot`.

## PHASES

### 1. Intention réelle

Identifier le problème réel, l'objectif, l'utilisateur/système concerné, les non-objectifs, les anti-objectifs (ce qui ferait de la livraison un échec même si elle fonctionne), la décision manquante et le résultat vérifiable attendu.

- **Reformuler d'abord** : redire la demande avec ses propres mots (ce qui est voulu, pour qui, pourquoi) afin que l'utilisateur voie si elle est comprise, puis l'inviter à corriger.
- **Demander le pourquoi** : si la raison n'a pas été dite, même devinable, la demander par une question ouverte, dans les mots de l'utilisateur, sans choix proposés ; dire ce que la réponse changera. Si elle ne changerait rien à ce qui sera construit, ne pas la poser.
- **Demande déjà complète** : si tout ce qui compte est dans la demande, ne pas ouvrir de dialogue ; cadrer et le dire. La reformulation figure alors en tête du cadrage sans attendre de correction, et les façons de faire sont présentées dans le même message.
- **Sans interlocuteur** (agent délégué, orchestrateur externe) : écrire la question comme une incertitude classée à l'étape 3 (niveau `low` : la marquer `À valider`) au lieu de l'attendre.

### 2. Challenge IA

Challenger avant de planifier :

- Le problème déclaré est-il le vrai problème ?
- **Conflit de vocabulaire** : un terme de l'intention est-il défini autrement dans le glossaire métier (`.ai/guardrails.md` § Glossaire métier), ou figure-t-il dans une ligne « Éviter » ? Le signaler avant de poursuivre (« le glossaire définit X ainsi, vous semblez vouloir dire Y : lequel ? ») et employer le terme canonique dans toute la sortie.
- **Explorer avant de demander** : si une question peut être tranchée en lisant le dépôt (`features-search.sh`, `features-for-path.sh`, `docs-search.sh`, `rg` borné), la trancher et citer la preuve au lieu de la poser ; ne poser à l'utilisateur que ce que le dépôt ne peut pas trancher.
- **Critère de question** : ne poser une question que si sa réponse change ce qui sera construit et que ni la demande ni le dépôt n'y répondent ; sinon annoncer le choix et sa raison comme une proposition à corriger.
- Faut-il reprendre une feature existante ?
- L'intention doit-elle être découpée en plusieurs features ou étapes ?
- Une doc, une ADR, une décision humaine ou `aic-diagnose` est-elle plus adaptée ?
- Quels angles morts, risques ou dépendances changent la route ?

### 3. Analyse

Couvrir dans l'analyse, sans imposer une rubrique par point dans le message :

- **Métier / produit** : règles, vocabulaire, acteurs, cas limites, invariants.
  Règles métier que l'intention applique ou modifie : les nommer, retrouver leur référence ou la faire créer avant le livrable, puis choisir la réponse de la fiche ; `.ai/workflows/business-knowledge.md`, « Règles métier derrière une intention » et « Déclarer les règles d'une fiche ».
  Intention qui change une règle métier (`knowledge_proposes`, `bash .ai/scripts/aic.sh knowledge impacts <lien>`) : `.ai/workflows/business-knowledge.md`, « Cycle d'une proposition ».
- **Technique** : surfaces probables, contrats, données, dépendances, migrations, tests.
- **Impacts** : fichiers, workflows, templates, docs, CI, compatibilité downstream.
- **Non couverts / à couvrir** : ce qui reste volontairement hors décision ou demande un arbitrage.

Marquer `À valider` toute inconnue bloquante. Ne pas l'enterrer en hypothèse.

Pour `standard` et `high`, classer les incertitudes :

| Catégorie | Règle |
|---|---|
| Bloquant maintenant | empêche `done`, exige question, diagnostic ou décision |
| Hypothèse de travail | autorisée si elle ne change probablement pas scope/route/DONE/validation |
| Risque accepté | conséquence écrite + validation prévue |
| À valider plus tard | attaché à une étape ou un check précis |

Une inconnue ne peut pas rester une hypothèse si elle a une probabilité crédible de changer le scope, la route, le DONE ou la validation, ou si son impact serait majeur même à faible probabilité.

### 4. Préconisations et routage

**Façons de faire** (`standard` et `high`, quand la suite est une construction) : avant le plan, présenter dans un message à part les façons de construire (sauf demande déjà complète, étape 1 : même message). En imaginer plusieurs, écarter celles qui vont contre la raison de la demande ou que l'existant exclut, décrire les deux ou trois restantes avec ce que chacune coûte, en recommander une et dire pourquoi. S'il n'y a qu'une façon sensée, le dire et expliquer pourquoi les autres ne conviennent pas.

Fournir des préconisations priorisées et une décision unique :

- `feature` : créer/reprendre une feature après confirmation humaine ;
- `pilot` : basculer vers `aic-pilot` pour piloter plusieurs items sans fausse feature globale ;
- `doc` : produire ou mettre à jour une doc ;
- `adr` : formaliser une décision d'architecture, seulement si les trois conditions tiennent ensemble : **difficile à inverser** (revenir coûte réellement), **surprenante sans contexte** (un lecteur futur se demanderait « pourquoi ainsi ? ») et **issue d'un vrai compromis** (des alternatives sérieuses existaient). Une condition manquante ⇒ pas d'ADR : la décision va dans le § Historique / décisions de la fiche concernée si elle existe, sinon elle reste dans la section Décisions de la frame courante, sans artefact supplémentaire. Forme : une frame `.docs/frames/<YYYY-MM-DD>-<slug>.md` avec `route: adr`, un titre court et une à trois phrases (contexte, décision, raison) ; `Options écartées` et `Conséquences` seulement si elles apportent quelque chose ; pas de dossier ADR séparé ;
- `manual` : décision humaine requise ;
- `diagnose` : basculer vers `aic-diagnose` ;
- `dropped` : abandon recommandé.

### 5. Plan et validation

Si la suite est actionnable, produire un plan ordonné d'étapes vérifiables, les
critères d'acceptation, les checks prévus et l'impact documentaire.

Compléments obligatoires par niveau :

- `low` : problème réel, non-objectifs, scope primaire, route unique, suite utile le cas échéant.
- `standard` : impacts probables, critères d'acceptation testables, validations prévues, risques et inconnues, proposition `scope/id`, `depends_on`, `touches` si `route=feature`.
- `high` : surfaces probables, contrats touchés, compatibilité Claude/Codex/templates/downstream, scénario nominal, au moins deux cas limites, stratégie d'artefact durable, checks ciblés, décision explicite `done` vs `blocked`.

### 5b. Guardrails projet

Si le vrai livrable est de formaliser des non-goals ou un glossaire métier durable, router vers `.ai/workflows/project-guardrails.md` au lieu de laisser une promesse implicite. La sortie de cadrage doit alors inclure :

- décision `route=doc` ;
- fichier cible `.ai/guardrails.md` ;
- validation attendue : `.ai/index.md` garde le chargement on-demand, hors Pack A ;
- confirmation utilisateur avant création ou mise à jour du fichier.

### 6. Sortie durable

Si l'utilisateur demande `execution_ref`, AI Debate, orchestrateur externe, reprise durable ou plan externe :

- créer ou mettre à jour un artefact Markdown repo-local sous `.docs/frames/<YYYY-MM-DD>-<slug>.md` ;
- y mettre le même cadrage, plus `frame_id`, `status`, `scope_probable`, `route`, `level`, `evidence`, `next_hint` ;
- retourner `execution_ref: .docs/frames/<...>.md`.

Sinon, répondre en conversation sans créer ni mentionner d'`execution_ref`. Ne pas importer de workflow externe.

## CADRAGE TERMINÉ / BLOQUÉ

Terminé si : objectif clair, challenge fait, impacts et non-couverts identifiés,
préconisations priorisées, route unique et suite définie lorsqu'elle est utile.
Test de fin : un développeur compétent du domaine pourrait en tirer un plan sans
revenir vers l'utilisateur.

Bloqué si : information indispensable absente, routes concurrentes sans arbitrage,
vrai problème incertain, découpage dépendant d'une décision, ou diagnostic
nécessaire. Dans ce cas, expliquer le blocage, poser une seule question selon
`.ai/agent/response-style.md`, attendre, et garder un `next_hint` dans
l'artefact durable s'il existe.

## RESTITUTION ET ARTEFACT

Le message commence par la recommandation et la direction proposée, exprimées
en mots utiles à l'utilisateur. Expliquer le niveau d'effort ou de risque
seulement s'il aide à décider ; garder les codes internes de route et de niveau
dans l'artefact. Donner ensuite objectif, impacts, risques, inconnues, plan et
validation lorsqu'ils sont utiles. Ne pas afficher `execution_ref: non créé`,
une rubrique vide ou un second récapitulatif.

N'attribuer à l'utilisateur que ce qu'il a dit. Tout ce que l'agent a complété
est présenté comme sa proposition, avec sa raison ; un accord ne couvre que ce
qui a été montré.

Si une décision manque, présenter son enjeu, les options viables avec leurs
conséquences et la recommandation, puis poser une seule question et attendre.

Un artefact durable reste complet. Il conserve au minimum `frame_id`,
`status`, `scope_probable`, `route`, `level`, `evidence` et
`next_hint`, ainsi que les éléments de cadrage applicables : objectif,
challenge, impacts, incertitudes classées, non-couverts, préconisations, plan,
critères d'acceptation, checks et impact documentaire. Omettre une section
inapplicable ; ne jamais omettre une preuve ou une décision requise.

## NON-NEGOTIABLE RULES

- Discipline de preuve (`.ai/workflows/evidence-discipline.md`) : toute affirmation de fonctionnement est prouvée (source citée) ou étiquetée Hypothèse / À vérifier ; jamais d'affirmation nue.
- Pas de code dans ce skill.
- Pas de liste neutre : prendre position.
- Pas de création de fiche sans confirmation humaine explicite.
- Pas de proposition de nouvelle fiche avant la recherche progressive d'une fiche existante à compléter.
- Si `route=feature`, proposer `scope/id`, titre, `depends_on`, `touches` et les références métier liées (existantes ou à créer d'abord ; pour une règle que l'intention introduit, la référence passe en premier et se clôt par un HANDOFF confirmé avant toute fiche d'un autre scope, selon `.ai/workflows/business-knowledge.md`, « Rédiger une règle nouvelle » ; le dépôt de cadrage a sa propre exception : « Déclarer les règles d'une fiche »), puis attendre confirmation avant `.ai/workflows/feature-new.md`.
- L'id proposé nomme le périmètre engagé, jamais le non-couvert ni une cause racine différée. Si l'id ou un autre élément structurant (scope, périmètre, touches) change après la confirmation — correction utilisateur ou auto-correction, même livrée avec un `go` — re-présenter `ancien → nouveau` avec justification et attendre une nouvelle confirmation avant création. Si un réexamen demandé avec le `go` conclut à garder la proposition telle que présentée, rien ne change : l'annoncer en une ligne (id conservé + raison) et le `go` reçu reste valable.
- Si le cadrage révèle un blocage de compréhension, choisir `route=diagnose` et basculer vers le format `aic-diagnose`.
- AI Debate ou tout orchestrateur externe ne stocke que `execution_ref`, `status`, `evidence`, `next_hint`; le détail reste dans `ai_context`.
