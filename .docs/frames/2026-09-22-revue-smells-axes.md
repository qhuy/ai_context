---
frame_id: "2026-09-22-revue-smells-axes"
status: "done"
scope_probable: "core"
route: "feature"
level: "high"
evidence: "Cadrage tracé ici ; reprise de la fiche done core/aic-review-application-skill (touches .ai/review/**, template/.ai/review/**). Preuves : .ai/review/application-review.md:36-46 (sélection des modules), :47-60 (contrat de constat), :61-69 (décision), :70-86 (restitution), :151-157 (wrappers minces) ; .ai/scripts/adverse-review.sh:232 (prompt adverse) et :375-377 (dernière ligne = VERDICT unique) ; .ai/scripts/check-feature-docs.sh:204,243 (fiche done = bloquante mais modifiable) ; .ai/workflows/quality-gate.md:25 ; .ai/workflows/feature-done.md § NON-NEGOTIABLE (worklog scellé ⇒ réouverture documentée, correction post-revue adverse)."
next_hint: "Lot implémenté, gates vertes, revue adverse Codex passée (blocked → cinq constats traités). Suivi : observer les premières revues réelles pour le bruit des smells et la lisibilité des deux axes ; ré-évaluer le plafond de sévérité si besoin."
created_at: "2026-09-22"
updated_at: "2026-09-22"
---

# Frame 2026-09-22 — Revue applicative : module smells agnostique et restitution par axes

## Intention

Enrichir `aic-review` en s'inspirant du skill `code-review` de mattpocock
(`/Users/huy/Documents/dev/fxp/sdk/.agents/skills/code-review/SKILL.md:38-56` pour
la ligne de base des smells, `:78-89` pour la séparation en deux axes) :

- (a) un module de revue **agnostique au langage** portant les 12 code smells de
  Fowler (_Refactoring_, ch.3), chargé à chaque revue ;
- (b) une restitution **par axe** — « Métier » et « Standards » — sans reclasser
  les constats d'un axe contre l'autre, et avec **un seul** verdict global.

Problème réel : aujourd'hui la revue n'a aucune grille de conception hors
technologie (`.ai/review/` ne contient que `common`, `business`,
`documentation`, `tech/{csharp,python,react}` ; aucune occurrence de « smell »),
et la restitution mélange conformité à la fiche feature et respect des règles du
projet dans une seule liste triée par sévérité
(`.ai/review/application-review.md:70-75`) — un axe peut donc en masquer un autre.

## Niveau de cadrage

Niveau : `high`

Justification :

- Signal A : sortie durable demandée (`execution_ref` sous `.docs/frames/`) et
  reprise externe attendue.
- Signal B : `skill`, `contrat`, `template`, `Claude`, `Codex`, `agent`.
- Signal C : inspection de `.ai/review/**`, `.claude/skills/aic-review/`,
  `.ai/scripts/adverse-review.sh`. L'inspection révèle un contrat agentique et
  une surface runtime/template ⇒ `high` imposé par le workflow aic-frame
  (`.claude/skills/aic-frame/workflow.md:58`).

## Objectif

- Toute revue applicative dispose d'une grille de conception agnostique au
  langage, bornée à 12 heuristiques nommées, sans gonfler le contexte au-delà de
  la taille d'un module `tech/*` (29-32 lignes).
- La restitution sépare « Métier » et « Standards », conserve les cinq champs du
  contrat de constat et **une seule** ligne finale `VERDICT:`.
- Le reviewer adverse charge le nouveau module (sinon il le sauterait).

## Non-objectifs

- Créer une nouvelle fiche feature ou un nouveau skill public.
- Modifier les wrappers `aic-review` Claude/Codex (ils délèguent déjà).
- Changer les critères de décision `go` / `go avec réserves` / `blocked`.
- Faire du module une check-list de best practices génériques.
- Ajouter un test automatisé sur le contenu des modules de revue (aucun test
  n'en référence aujourd'hui ; seul `adverse-review.sh` matche).

## Scope et route

Scope primaire probable : `core`

Route : `feature` — reprise de `core/aic-review-application-skill` (`status: done`).

Justification :

- La surface modifiée est déjà dans ses `touches` : `.ai/review/**` et
  `template/.ai/review/**` (fiche l.10-11).
- Le changement fait évoluer deux de ses contrats déclarés (« Contrat de
  chargement », « Contrat de synthèse », fiche l.154-174) : ni une doc, ni une
  ADR, ni un diagnostic.
- Pas de `pilot` : un seul livrable, un seul scope, pas de backlog à trier.

## Challenge IA

- **Le problème déclaré est-il le vrai problème ?** Oui pour (b) : la
  restitution actuelle trie par sévérité uniquement
  (`application-review.md:73-75`), donc trois `minor` de style peuvent enterrer
  une incertitude métier. Pour (a), le manque est réel mais le risque est
  l'inverse : 12 heuristiques génériques entrent en tension frontale avec la
  règle non négociable « Ne pas lister de best practice générique comme
  finding » (`application-review.md:150`). Cette tension doit être levée *dans
  le module*, sinon le contrat se contredit lui-même.
- **Faut-il reprendre une fiche existante ?** Oui. Voir D1.
- **Faut-il découper ?** Non. (a) et (b) partagent le même fichier contrat et le
  même commit ; les livrer séparément imposerait deux passages de gate freshness
  sur les mêmes fiches sans réduire le risque.
- **Une doc / ADR / décision humaine serait-elle plus adaptée ?** Non : le
  livrable est un changement de comportement d'agent, pas une décision
  d'architecture à figer.
- **Angle mort principal** : le reviewer adverse. Son prompt
  (`.ai/scripts/adverse-review.sh:232`) lui dit de charger « les modules
  `.ai/review/*.md` utiles aux technologies réellement touchées » — un module
  agnostique n'est rattaché à aucune technologie, il serait donc sauté par
  l'IA adverse alors que c'est elle qui porte la revue par défaut
  (`application-review.md:89-91`).

## Analyse technique

### Surfaces probables

| Fichier | Nature | Fiches propriétaires (`features-for-path.sh`) |
|---|---|---|
| `.ai/review/smells.md` | création (~30 l.) | `core/aic-review-application-skill` (via `.ai/review/**`), `core/dogfood-runtime-sync` (via `.ai/**`) |
| `template/.ai/review/smells.md.jinja` | création (miroir) | `core/aic-review-application-skill` (via `template/.ai/review/**`) |
| `.ai/review/application-review.md` | édition § Entrées pt.6 + § Restitution | `core/aic-review-application-skill`, `core/dogfood-runtime-sync` ; `core/aic-review-adverse-ai` en `touches_shared` |
| `template/.ai/review/application-review.md.jinja` | édition (miroir) | idem |
| `.ai/scripts/adverse-review.sh` (l.232) | édition d'une phrase | `core/aic-review-adverse-ai` (chemin exact), `core/dogfood-runtime-sync` |
| `template/.ai/scripts/adverse-review.sh.jinja` (l.232) | édition (miroir) | `core/aic-review-adverse-ai` (chemin exact) |
| `.docs/features/core/aic-review-application-skill.md` + `.worklog.md` | édition | elle-même |
| `.docs/features/core/aic-review-adverse-ai.worklog.md` | entrée append-only | elle-même |

Hors périmètre confirmé : les quatre wrappers `aic-review`
(`.claude/`, `.agents/`, + templates). `.claude/skills/aic-review/workflow.md:36-37`
dit déjà « charger seulement les modules `.ai/review/*` pertinents **selon**
`.ai/review/application-review.md` » et `:49-51` « utiliser le format défini
dans `.ai/review/application-review.md` » ; `application-review.md:144` interdit
de dupliquer une règle détaillée dans un wrapper.

`MIGRATION.md:173` et `CHANGELOG.md` citent les modules : historique, pas à
mettre à jour.

### Contrats touchés

- **Contrat de chargement** (`application-review.md:36-46`, fiche l.168-174) :
  une ligne s'ajoute, `smells.md` toujours chargé, comme `common.md`.
- **Contrat de synthèse / restitution** (`:70-86`, fiche l.154-161) : la
  présentation passe à deux axes ; la décision (`:61-69`) est inchangée.
- **Contrat de constat** (`:47-60`) : inchangé — les smells le respectent
  intégralement, avec un plafond de sévérité (D3).
- **Prompt du reviewer adverse** (`adverse-review.sh:232`) : une phrase.

### Compatibilité Claude / Codex / templates / downstream

- Claude et Codex consomment le même fichier `.ai/review/application-review.md`
  (`:151-157`) : un seul point d'édition, aucun risque de divergence.
- `check-dogfood-drift.sh` compare `.ai/**` au rendu Copier minimal ;
  `.ai/review/**` n'est pas dans les exclusions
  (`.ai/scripts/dogfood-runtime-lib.sh:88-89`) ⇒ le miroir
  `template/.ai/review/smells.md.jinja` est **obligatoire et vérifié**.
  À l'inverse `check-runtime-template-mirror.sh:67-74` ne couvre que
  `.ai/scripts/**` et `.ai/workflows/**` : il attrapera le miroir de
  `adverse-review.sh`, pas celui de `smells.md`.
- Downstream (`copier update`) : les consumers reçoivent un module
  supplémentaire toujours chargé. Aucun bump de version requis (pas de package
  versionné dans ce dépôt).

## Scénario nominal

Un delta Python touche une feature. `aic-review` appelle `adverse-review.sh`,
l'adverse charge `application-review.md`, `common.md`, `smells.md`,
`business.md` et `tech/python.md`, rend des constats au contrat habituel, puis
la ligne finale `VERDICT: go avec réserves`. L'agent hôte vérifie chaque constat
contre le code, puis restitue : verdict d'abord, risque principal, puis
`Métier` (constats issus de `business.md`) et `Standards` (constats issus de
`common.md`, `documentation.md`, `tech/python.md`, `smells.md`), chaque axe trié
par sévérité, sans reclassement croisé.

## Cas limites

1. **Aucune feature touchée** : `business.md` n'est pas chargé, l'axe « Métier »
   est vide. Il doit être **omis**, pas affiché vide — `application-review.md:79`
   impose déjà « Omettre toute catégorie vide ». Une rubrique vide violerait
   aussi le contrat de restitution (`.ai/agent/response-style.md`).
2. **Constats uniquement de type smell** : plafonnés `minor`/`note` (D3), donc
   verdict `go` — ni `blocked` (pas de `blocker`, `:62-64`) ni `go avec
   réserves` (pas de `major`, `:65-66`). Comportement voulu : un smell ne bloque
   jamais un delta.
3. **Verdict et axes** : `adverse-review.sh:375-377` ne parse que la **dernière
   ligne non vide** et exige exactement
   `^VERDICT: (go|go avec réserves|blocked)$`. Un verdict par axe en fin de
   sortie produirait `sortie-incomplete` (repli, `:34`). Règle à écrire : les
   sections d'axe ne portent jamais de verdict ; `VERDICT:` apparaît une seule
   fois, en dernière ligne.
4. **Smell contredit par un standard documenté du projet** : le smell est
   supprimé (règle 2 du module). Si au contraire le standard documenté est
   violé, le constat quitte le module smells et redevient un constat de standard
   normal, sourcé par sa doc, sans plafond de sévérité.

## Décisions à trancher

### D1 — Réouverture de `core/aic-review-application-skill`

**Recommandation initiale : option B — rester `status: done`**, et mettre à jour la
fiche (Contrats, Validation, Historique, `progress.step`, `progress.updated`)
dans le même commit `feat(core):`. **Corrigée après revue adverse (Codex,
2026-09-22) : option A, réouverture documentée puis re-clôture dans le même
lot** — voir la preuve corrigée ci-dessous.

Preuves :

- `check-feature-docs.sh:204` : pour une fiche `done`, `blocking=1` — les
  sections requises deviennent bloquantes ; `:243-244` : plus aucun
  `TODO/TBD/placeholder`. Rien n'interdit de modifier une fiche `done` ni
  d'y ajouter un critère DONE : le check porte sur la **complétude**, pas sur
  l'immuabilité. Une fiche `done` enrichie et complète passe.
- `.ai/workflows/quality-gate.md:25` : une fiche `status: done` incomplète reste
  ❌ même en mode par défaut — la seule obligation est de la garder complète.
- `check-feature-freshness.sh` ne lit jamais `status` (aucune occurrence hors
  mots-clés `done` de boucle shell) : la traçabilité est assurée par l'entrée
  worklog, pas par un changement de statut.
- `.ai/workflows/feature-done.md:14` : Phase 1 accepte `progress.phase ∈
  {review, done}`. Une fiche `done` peut donc repasser `feature-done` sans être
  rétrogradée : l'option A n'achète aucune garantie de gate.
- ~~Aucune procédure de réouverture n'existe~~ **Faux, corrigé après revue
  adverse** : `.ai/workflows/feature-done.md` § NON-NEGOTIABLE scelle le worklog
  d'une fiche `done` (« aucune entrée ultérieure ») et impose, pour repartir, le
  passage par `feature-update` en `status: active` + nouvelle phase, documenté
  dans le worklog. Décision finale : réouverture explicite consignée dans le
  worklog, re-clôture dans le même lot avec l'evidence des gates et de la revue
  adverse ; les propriétaires `done` touchés au seul titre documentaire
  (`core/aic-review-adverse-ai`, `core/dogfood-runtime-sync`,
  `workflow/aic-frame-external-reference`) reçoivent une ligne dans leur fiche
  `.md`, jamais dans leur worklog scellé (patron `a9d5b0c`).

Réserve à traiter dans le même commit : la clause « Granularité / nommage » de
la fiche (l.92-94) n'autorise l'ajout de modules que « tant qu'ils ne changent
pas l'objectif, le DONE ou la validation ». Le volet (a) y entre ; le volet (b)
change le Contrat de synthèse ⇒ les sections `Contrats`, `Validation` et
`Historique / décisions` doivent être éditées explicitement, pas seulement
complétées en silence.

Option C écartée (fiche neuve façon `core/aic-review-adverse-ai`) : B0
(`.ai/guardrails.md:39-44`) impose de clôturer une fiche méta pour en créer une,
et le précédent `adverse-ai` introduisait un **acteur** distinct (script,
contrat de repli, tests) ; ici on ajoute un module et une règle de présentation
à un contrat existant.

### D2 — Nom et emplacement du module

**`.ai/review/smells.md`**, à plat, à côté de `common.md` / `business.md` /
`documentation.md`. Pas `tech/common-smells.md`.

Preuves :

- `application-review.md:42-45` : les entrées `tech/*` sont strictement définies
  par extension (`.cs/.cshtml/.razor`, `.tsx/.jsx`, `.py`). Un module agnostique
  rangé là n'aurait aucune condition de sélection et serait sauté par un agent
  appliquant la règle littéralement.
- `adverse-review.sh:232` cite le glob `.ai/review/*.md`, qui ne descend pas
  dans `tech/` : un module sous `tech/` serait invisible de cette phrase.
- Lisibilité Codex : la liste plate lue par l'adverse devient
  `common` + `smells` (toujours), `business` / `documentation` (conditionnels),
  `tech/*` (par extension) — une règle par ligne.

Alternative écartée : fusionner les smells dans `common.md`. `common.md:1-3`
est le socle « exactitude, robustesse, sécurité, perf, tests, réutilisation »,
c'est-à-dire des **risques concrets** ; les smells sont des **jugements**
plafonnés. Les mélanger rendrait le plafond de sévérité (D3) ambigu et
doublerait un fichier déjà toujours chargé. Coût contexte identique (mêmes
lignes, un fichier de plus).

### D3 — Sévérité plafonnée `minor` / `note`

**Confirmé compatible.**

- `application-review.md:51` fixe l'énumération `blocker|major|minor|note` : le
  plafond utilise des valeurs existantes, il n'ajoute rien au contrat.
- `:61-68` : sans `blocker` ni `major`, le verdict est `go`. Donc un delta dont
  les seuls constats sont des smells passe en `go` — cohérent avec « chaque
  smell est un jugement », et avec la règle adverse « une sortie vide ou
  incomplète ne vaut jamais `go` » qui, elle, porte sur la forme de la sortie.
- `:49-56` reste intégralement applicable : un smell sans preuve `fichier:ligne`
  dans le delta, sans impact et sans correction concrète n'est **pas** un
  constat (`:58`). C'est la formulation qui réconcilie le module avec la règle
  non négociable `:150`.
- Échappement du plafond : un standard **documenté** du projet violé n'est plus
  un smell — c'est un constat de standard, sévérité libre.

### D4 — Où inscrire la restitution par axe

**Uniquement dans `.ai/review/application-review.md` § Restitution (l.70-86)**,
plus la ligne de sélection en § Entrées (l.36-46). Aucun wrapper à modifier.

Preuves : `.claude/skills/aic-review/workflow.md:49-51` renvoie déjà au format
du contrat ; `:36-37` renvoie déjà à la sélection des modules ;
`application-review.md:144` interdit de dupliquer une règle détaillée dans un
wrapper. Toucher les quatre wrappers ajouterait `workflow/intentional-skills` et
`core/codex-skills-install` aux fiches propriétaires pour zéro gain.

Règle d'affectation à écrire (déterministe, pas de reclassement) :

- axe **Métier** ← constats produits par `business.md` ;
- axe **Standards** ← constats produits par `common.md`, `documentation.md`,
  `tech/*` et `smells.md` ;
- un constat appartient à l'axe du module qui l'a produit ; on ne rerange jamais
  un constat d'un axe contre l'autre ;
- ordre interne à chaque axe : par sévérité, comme aujourd'hui (`:73-75`) ;
- axe sans constat : omis (`:79`) ;
- **un seul** verdict, calculé sur l'union des deux axes par les règles `:61-69`
  inchangées, en tête de restitution (`:72`) et, pour le reviewer délégué, en
  dernière ligne `VERDICT: …` unique.

### D5 — Prompt adverse

**Modifier la seule phrase `adverse-review.sh:232`**, à l'identique dans
`template/.ai/scripts/adverse-review.sh.jinja:232` (les deux fichiers font 398
lignes et portent la phrase à la même ligne — vérifié par `rg`). Aucune autre
occurrence de `.ai/review` dans le script (seules `:227` `CONTRACT=` et `:232`).

Forme visée : nommer explicitement les modules toujours chargés
(`common.md` **et** `smells.md`) et restreindre le glob « par technologie » à
`.ai/review/tech/*.md`, qui est ce que la phrase voulait déjà dire. Ne pas
toucher au bloc `VERDICT:` du prompt (`:237-239`).

`tests/unit/test-adverse-review.sh` n'assert rien sur le contenu du prompt
(aucun match `review/`, `CONTRACT`, `Charge les modules`) : la modification ne
casse pas ce test.

## Incertitudes

| Catégorie | Point | Décision |
|---|---|---|
| Bloquant maintenant | — | Aucun : D1-D5 sont tranchés sur pièces. |
| Hypothèse de travail | Le coverer bloquant de `.ai/review/smells.md` et de `.ai/review/application-review.md` est `core/aic-review-application-skill` seul (`.ai/review/**` : tier glob, préfixe 11 caractères, plus spécifique que `.ai/**` de `dogfood-runtime-sync`) ; celui de `adverse-review.sh` et de son miroir jinja est `core/aic-review-adverse-ai` seul (chemin exact, tier 3). Déduit de `_score_touch_pattern` (`.ai/scripts/_lib.sh:1001-1021`) et de `blocking_coverers`, cohérent avec l'ordre rendu par `features-for-path.sh`. | Vérifier avant commit avec `check-feature-freshness.sh --staged --strict` ; ajouter une entrée worklog à toute fiche que le gate nommerait en plus. |
| Risque accepté | Un module toujours chargé alourdit chaque revue (l'injection de contexte pesait 46 % du coût des sessions mesuré). | Plafond dur : ≈30 lignes, format « nom — ce que c'est → comment corriger », une ligne par smell. Vérifié par `measure-context-size.sh`. |
| Risque accepté | 12 heuristiques génériques peuvent produire du bruit malgré le plafond de sévérité. | Les trois règles du module (jugement, le standard documenté l'emporte, sauter ce que l'outillage impose) + le contrat de constat `:49-58` sont la contre-mesure ; à réévaluer après quelques revues réelles. |
| Risque accepté | `check-feature-freshness.sh --worktree` est un **faux vert** dans ce dépôt : le mode worktree filtre par `path_in_coverage_scope` (`check-feature-freshness.sh:294`) et `.ai/config.yml:8-12` limite la couverture à `src`/`app`/`lib` avec des extensions de code — aucun chemin de ce dépôt n'y entre. Le mode `--staged` n'applique pas ce filtre (`:222-233`) et bloque sur tout chemin staged ayant un coverer. | Ne juger la fraîcheur qu'avec `--staged --strict`, jamais avec `--worktree`. |
| À valider plus tard | `.docs/frames/2026-09-22-revue-smells-axes.md` est couvert à égalité par `core/dogfood-runtime-sync` et `workflow/aic-frame-external-reference` (tous deux `.docs/frames/**`, tier 1, même préfixe) : `blocking_coverers` sort sans désigner personne en cas d'égalité au tier 1, donc le frame seul n'impose aucune entrée worklog. | Reconfirmer avec `--staged --strict` une fois le frame ajouté à l'index, avant le commit du lot. |

## Critères d'acceptation

1. `.ai/review/smells.md` existe, ≤ 35 lignes, liste les 12 smells de Fowler
   nommés, et porte les trois règles : jugement (« possible Feature Envy »),
   primauté d'un standard documenté du projet, exclusion de ce que l'outillage
   (lint, analyse statique) impose déjà.
2. Le module rappelle explicitement le plafond `minor`/`note` et le renvoi au
   contrat de constat `:47-60` (un smell sans preuve exploitable n'est pas un
   constat).
3. `application-review.md` § Entrées charge `smells.md` toujours, comme
   `common.md` ; § Restitution décrit les deux axes, la règle d'affectation par
   module, l'omission d'un axe vide et l'unicité du verdict.
4. Les miroirs `template/.ai/review/smells.md.jinja` et
   `template/.ai/review/application-review.md.jinja` rendent exactement les
   fichiers runtime (`check-dogfood-drift.sh` vert).
5. `adverse-review.sh:232` et son miroir jinja nomment `smells.md` ; la ligne
   finale `VERDICT:` du prompt est inchangée.
6. Les quatre wrappers `aic-review` sont inchangés.
7. La fiche `core/aic-review-application-skill` reflète le nouveau contrat de
   chargement, la restitution par axes et une entrée `Historique / décisions`
   datée ; `progress.updated` = date du commit.

## Validation prévue

Avant commit, dans cet ordre :

- `bash .ai/scripts/check-dogfood-drift.sh` — miroir `template/` ↔ `.ai/` pour
  `smells.md`, `application-review.md`, `adverse-review.sh`.
- `bash .ai/scripts/check-runtime-template-mirror.sh` — paire
  `adverse-review.sh` ↔ jinja.
- `bash .ai/scripts/check-skills-parity.sh` — confirme que les wrappers
  `.claude` ↔ `.agents` restent alignés (ils ne bougent pas).
- `bash .ai/scripts/check-features.sh --no-write`
- `bash .ai/scripts/check-feature-docs.sh --strict core/aic-review-application-skill`
  — obligatoire : la fiche reste `status: done`, donc bloquante.
- `bash .ai/scripts/check-feature-freshness.sh --staged --strict` — autorité sur
  la liste exacte des worklogs à écrire.
- `bash .ai/scripts/measure-context-size.sh` — vérifier le coût du module
  toujours chargé.
- `bash tests/unit/test-adverse-review.sh` — non-régression du script modifié.
- `bash tests/smoke-test.sh` si la surface template bouge au-delà du rendu
  (attendu : elle bouge, donc à lancer).

Validation documentaire : fiche + worklog de
`core/aic-review-application-skill` ; entrée worklog de
`core/aic-review-adverse-ai` pour la phrase du prompt.

## Préconisations

1. Implémenter le lot en un seul commit `feat(core):` — les deux volets
   partagent le même fichier contrat.
2. Écrire d'abord `template/.ai/review/smells.md.jinja`, puis dériver le runtime
   (sens du dogfood), en échappant tout `${…}` en `{% raw %}` si nécessaire.
3. Garder le module à une ligne par smell ; ne pas recopier les exemples du
   skill source.
4. Ne pas ouvrir les wrappers : toute règle qui y atterrirait est une règle mal
   placée.
5. Message de commit proposé :
   `feat(core): module de smells agnostique et restitution de revue par axes`.

## Evidence

Frame durable : `.docs/frames/2026-09-22-revue-smells-axes.md`. Les décisions
D1-D5 sont sourcées ligne à ligne sur `.ai/review/application-review.md`,
`.ai/scripts/adverse-review.sh`, `.ai/scripts/check-feature-docs.sh`,
`.ai/workflows/quality-gate.md`, `.ai/workflows/feature-done.md` et
`.ai/guardrails.md`.

## Next hint

Reprendre `core/aic-review-application-skill` par réouverture documentée puis re-clôture dans le même lot (correction post-revue adverse).
Créer `template/.ai/review/smells.md.jinja` + `.ai/review/smells.md`, éditer
`application-review.md` (§ Entrées pt.6 et § Restitution) et son miroir, puis la
phrase `adverse-review.sh:232` et son miroir. Mettre à jour la fiche (Contrats,
Validation, Historique, progress) et une entrée worklog par fiche propriétaire
bloquante désignée par `check-feature-freshness.sh --staged --strict`. Ne pas
toucher aux wrappers `aic-review`.
