---
id: aic-release
scope: workflow
title: Automatisation de la checklist RELEASE.md + migration native v0.14.0
status: done
depends_on:
  - core/migration-orchestrator
  - core/template-engine
  - core/aic-surface-canonical
touches:
  - .ai/scripts/aic-release.sh
  - .ai/scripts/aic-fleet-status.sh
  - tests/unit/test-aic-fleet-status.sh
  - tests/unit/test-aic-release-fleet-cmd.sh
  - tests/unit/test-aic-release-tmp.sh
  - copier.yml
  - .ai/scripts/check-release-coherence.sh
touches_shared:
  - .ai/scripts/dogfood-runtime-lib.sh
  - RELEASE.md
  - tests/smoke-test.sh
  - .docs/pilots/2026-07-23-analyse-fonctionnelle-generale.md
product: {}
keywords:
  - état du parc
  - version installée dans chaque projet
  - retard de version
  - aic-fleet-status
  - aic-release.sh source-only
  - bug agents=codex rejeté
  - checklist en sept étapes manuelles
  - plan de migration en lecture seule
  - jamais de tag ni de push
  - faux positional copier update
  - script jamais rendu dans le template
  - temporaire mktemp File exists macOS
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: true
    observability: false
progress:
  phase: done
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-10-18"
  updated: 2026-10-18
type: feature
---

# Automatisation de la checklist RELEASE.md + migration native v0.14.0

## Résumé

Trois livrables couplés : les deux premiers issus du même item de pilotage (P12 → P9b), le troisième ajouté le 2026-10-18 :
1. `.ai/scripts/aic-release.sh` — script source-only qui exécute les étapes
   mécaniques de `RELEASE.md` (tests, rendus Copier critiques, cohérence doc) en
   une commande, et rappelle explicitement les étapes qui restent humaines.
2. Une entrée `_migrations` native dans `copier.yml`, câblée sur le tag `v0.14.0`,
   qui surface automatiquement `aic migrate plan` (lecture seule) chez tout
   consommateur qui traverse cette borne de version via `copier update`.
3. `.ai/scripts/aic-fleet-status.sh` — état du parc, source-only et en lecture
   seule : version d'AI Context installée dans chaque projet du mainteneur, écart
   avec la version visée et commande de mise à jour quand elle est sûre ;
   lancé après la publication, `aic-release.sh` n'affichant que la commande à exécuter.

## Objectif

`RELEASE.md` documentait une checklist en 7 étapes, entièrement manuelle. Deux
bugs latents y dormaient (§2 `--data agents=codex` rejeté par Copier 9.14.3 —
`ValueError: Not a YAML list` — et §3 documentant un faux positional
`copier update <chemin>` qui n'existe pas). Par ailleurs, les migrations project-owned
(`aic migrate plan/all`) livrées par `core/migration-orchestrator` restaient une
démarche que le consommateur devait se rappeler de lancer lui-même après
`copier update` — rien ne le lui rappelait au moment précis où ça devient
pertinent. Enfin (2026-10-18), le mainteneur, seul à mettre à jour AI Context
dans ses projets, ne voyait pas quels projets restaient en retard après une
publication (branches principales en v1.13.0, v1.11.0 et v1.7.0 pour v1.14.0).

## Périmètre

### Inclus

- `aic-release.sh` : Pré-requis (branche + propreté working tree, informatif),
  §1 tests (smoke-test complet), §2 rendus des 8 profils Copier critiques
  (miroir exact de `RELEASE.md` §2, avec le bug `agents=codex` corrigé en
  `agents=[codex]`), §4 `check-release-coherence.sh`. §3/§5/§6/§7 restent
  imprimés comme rappels, jamais exécutés (voir Invariants).
- Correction du bug `--data agents=codex` dans `RELEASE.md` §2 lui-même.
- Une entrée `_migrations` dans `copier.yml`, `version: v0.14.0`, stage `after`
  (défaut), commande `bash .ai/scripts/aic.sh migrate plan || true`.
- `aic-fleet-status.sh` (état du parc) et la commande post-publication affichée en
  section 8 d'`aic-release.sh`, sans exécution avant le tag ; test `tests/unit/test-aic-fleet-status.sh`.

### Hors périmètre

- Automatiser §3 (`copier update` sur un consommateur réel) : nécessite un repo
  externe, reste une action manuelle documentée.
- Automatiser §5 (choix SemVer) : décision humaine, non automatisable par nature.
- Automatiser §6 (commit + tag + push) : irréversible, jamais scripté — cf.
  Invariants.
- Exposer `aic release` dans la surface publique `aic.sh` (Claude/Codex/consommateurs) :
  `RELEASE.md` lui-même n'est pas templaté (c'est la checklist de release DU
  template, pas un outil consommateur) ; `aic-release.sh` suit la même règle que
  `check-release-coherence.sh` et `check-dogfood-drift.sh`.
- Faire échouer `copier update` sur un blocage de migration détecté (`.rej`
  préexistants) : la commande native reste non bloquante (`|| true`), cf.
  Invariants et Risques.

### Granularité / nommage

Cette fiche couvre l'automatisation de la checklist de release et le câblage
natif Copier. La logique des migrateurs eux-mêmes (`okf-type`, `okf-indexes`,
l'orchestrateur `migrate plan/all`) reste portée par `core/migration-orchestrator`
et les fiches d'origine de chaque migrateur.

## Invariants

- `aic-release.sh` ne remplace jamais le jugement humain sur §5/§6 : il n'exécute
  jamais `git tag`/`git push`, quels que soient ses arguments.
- `aic-release.sh` est source-only : jamais rendu dans `template/`, jamais câblé
  dans `aic.sh` (source ou template) — cohérent avec le fait que `RELEASE.md` et
  `check-release-coherence.sh` sont eux-mêmes source-only. Un consommateur n'a
  aucune raison de voir cette commande : il ne release pas le template `ai_context`.
- La migration native `_migrations` reste strictement en lecture seule
  (`migrate plan`, jamais `--apply`) : Copier n'a jamais le droit d'écrire
  silencieusement dans le mesh/l'overlay d'un consommateur — invariant hérité
  directement de `core/migration-orchestrator`.
- La migration native reste non bloquante (`|| true`) : un `.rej` préexistant ou
  un blocage détecté par `migrate plan` ne doit jamais faire échouer `copier
  update` lui-même — vérifié empiriquement (voir Validation).
- Le stage de la migration native reste `after` (défaut) : en `before`, le script
  `aic.sh` de la version d'origine n'a pas encore la commande `migrate`.

## Décisions

- Un seul script `aic-release.sh` plutôt qu'une extension de `aic.sh` : suit le
  précédent déjà acté pour `migrate-all.sh` (« script séparé plutôt que d'ajouter
  la logique dans le dispatcher déjà volumineux »), et est de toute façon requis
  puisque le script est source-only (voir ci-dessous).
- Découverte tardive mais décisive : `aic-release.sh` avait été initialement
  câblé dans `aic.sh` + templaté par erreur. Corrigé après avoir vérifié que
  `RELEASE.md` et `check-release-coherence.sh` ne le sont pas non plus — un
  consommateur n'a pas de `RELEASE.md` à checklister. Le script reste dans
  `.ai/scripts/` (dogfoodé) mais est ajouté à l'ignore-list source-only de
  `dogfood-runtime-lib.sh`, exactement comme `check-release-coherence.sh`.
- La migration native appelle `aic migrate plan` (le cockpit), pas les scripts
  individuels `migrate-okf-type.sh`/`migrate-okf-indexes.sh` : signal strictement
  supérieur (couvre aussi `.rej`, `.copier-answers.yml`, overlay) pour le même
  coût, et c'est l'entrée recommandée par `core/migration-orchestrator` lui-même.
- Pas de mode `--apply` sur la migration native, même optionnel : re-donnerait à
  Copier, via une porte dérobée, le droit d'écriture silencieuse que
  `migration-orchestrator` interdit explicitement dans son Objectif.
- **État du parc — réutiliser, étendre ou créer** (2026-10-18, `.ai/rules/utility-reuse.md`). Capacités : lire une clé de premier niveau de `.copier-answers.yml` depuis un **contenu** obtenu par `git show` (jamais depuis le disque, pour rester sans écriture) ; choisir la branche principale distante d'un dépôt tiers. Recherches : `features-search.sh` (« version installée », « copier update », « mise à jour », « version copier réponses ») ; recherche ciblée dans la racine `aic-shell` (`.ai/project/utility-roots.json` : `.ai/scripts`) sur `_commit`, `copier-answers`, `yaml`, `origin/HEAD`, `symbolic-ref`. Candidats examinés : `_read_yaml_scalar` (`.ai/scripts/_lib.sh:1432`, clé sous une section, entrée fichier), `feature_frontmatter_scalar` (`_lib.sh:741`, entête `---` de fiche), `project_config_scalar` (`_lib.sh:1505`, `config.yml`), `yaml_scalar` (`.ai/scripts/aic.sh:145`, privé à `aic.sh`, entrée fichier : l'utiliser imposerait un fichier temporaire, contraire au contrat), détection de branche de `check-baseline-regression.sh:94` (boucle en ligne pour le dépôt courant, qui accepte aussi les branches locales : autre besoin). Choix : **créer** deux fonctions locales au script (`yaml_field`, `read_branch`), sans fiche de capacité, car l'outil est source-only et aucun candidat n'accepte un contenu ni ne vise un dépôt tiers ; extraction vers `_vcs.sh` à envisager au troisième usage de la détection de branche. **Écart arbitré** (revue Codex 4) : `.ai/rules/utility-reuse.md` demande une fiche de capacité `type: contract` même pour une fonction privée ; non créée ici, car l'outil est source-only, non distribué, et les deux fonctions font quelques lignes : une fiche de contrat de plus alourdirait le Feature Mesh sans protéger quoi que ce soit. Écart annoncé au mainteneur le 2026-10-18 ; à reprendre si une de ces fonctions sert ailleurs.
- **Temporaires d'`aic-release.sh` — réutiliser, étendre ou créer** (2026-11-27, `.ai/rules/utility-reuse.md`). Capacité : créer un temporaire au nom portable, l'inscrire au nettoyage de sortie et en soustraire un journal d'échec à garder. Recherches : `features-search.sh` (« temporaire mktemp nettoyage trap », « interruption signal processus enfant ») : seule cette fiche ressort ; recherche ciblée dans la racine `aic-shell` (`.ai/project/utility-roots.json` : `.ai/scripts`) sur les pièges de nettoyage et les fonctions `*tmp*`/`*cleanup*` de `_lib.sh` et `_vcs.sh` : aucune fonction partagée. Candidats examinés : `_aic_mktemp_file` (`.ai/scripts/aic.sh:34`), privée à `aic.sh`, limitée aux fichiers et appelée dans `$(…)`, ce qui perd son inscription au tableau de nettoyage (le sous-shell ne modifie pas le parent) ; nettoyage avec suite en arrière-plan et arrêt de l'arborescence de processus (`.ai/scripts/check-baseline-regression.sh:180-219`), local à ce script. Choix : **créer** `new_tmp` et `keep_tmp` locales à `aic-release.sh` (racine `.ai/scripts`), sans fiche de capacité : l'outil est source-only, non distribué et non appelé ailleurs (exception de la règle). Une extraction dans `_lib.sh` toucherait le runtime distribué (scope `core`) pour un seul usage. **Interruption** : les commandes restent au premier plan, comme avant ; un Ctrl-C au terminal atteint tout le groupe de processus et arrête aussi la commande en cours, alors qu'un `TERM` envoyé au seul script n'est traité qu'à la fin de cette commande (limite de bash, documentée dans `check-baseline-regression.sh`). Le modèle « arrière-plan + arrêt de l'arborescence » n'est pas recopié : il changerait l'exécution de la suite pour un outil manuel, et une troisième copie appellerait plutôt une extraction commune.
- **Branche et version visées — réutiliser, étendre ou créer** (2026-10-18). Capacités : découper une variable en liste sans expansion des motifs ; rendre une valeur collable dans un shell. Recherches dans `.ai/scripts` (fonctions dont le nom évoque liste, découpage, échappement ; usages de `printf '%q'`). Candidats examinés : `_read_yaml_list`, `_read_coverage_list`, `project_config_list` (`_lib.sh`), `extract_list_awk` (`build-feature-index.sh`), `knowledge_fm_list` (`_knowledge.sh`) : tous lisent une liste YAML dans un fichier, aucun ne découpe une variable. Choix : **créer** `split_list`, locale à `aic-fleet-status.sh` (source-only) ; pour l'échappement, **aucune fonction** : `printf '%q'` direct, qui laisse inchangée une valeur simple.

## Comportement attendu

Un mainteneur du repo `ai_context` lance, avant de préparer un tag :
```bash
bash .ai/scripts/aic-release.sh
```
Il obtient un rapport section par section (§1 à §8), avec PASS/FAIL explicite sur
les étapes automatisables, un rappel imprimé pour les étapes humaines et, en §8,
la commande d'état du parc à lancer après avoir poussé le tag (rien n'est exécuté
avant le tag, sans effet sur le code retour). Un
consommateur qui traverse la borne v0.14.0 via `copier update` voit, dans la
sortie de la commande elle-même, le plan `aic migrate plan` s'afficher
automatiquement — sans qu'aucun fichier ne soit modifié par cet affichage.
- **État du parc** (2026-10-18) : `aic-fleet-status.sh --root <dossier>` (ou `AIC_FLEET_ROOT`, plusieurs dossiers séparés par `:`) liste, pour chaque sous-dossier direct dont `.copier-answers.yml` pointe vers AI Context (`_src_path` contenant `ai_context`, modifiable par `--match`), la version installée lue sur la branche principale distante (`origin/HEAD`, puis `origin/main`, `origin/master`, `origin/develop`, sinon branche locale), l'écart avec le dernier tag `v*` du modèle, l'état de la copie de travail et la date du dernier `fetch`, puis la commande `copier update` à lancer. Un dossier non Git qui pointe vers AI Context est signalé « non lisible ». `aic-release.sh` ne l'exécute pas : depuis le 2026-10-18, sa section 8 affiche la commande à lancer après le tag (voir ci-dessous).
- **État du parc, branche et version visées** (2026-10-18) : `--branch <projet>=<branche>` (répétable) ou `AIC_FLEET_BRANCHES=projet=branche,…` impose la branche d'intégration d'un projet (ex. `ticketing.apps=source`), l'option l'emportant sur la variable ; une branche imposée introuvable est signalée, sans repli silencieux ni commande. `--target <tag>` vise une version précise (tag `v*` existant). `aic-release.sh` n'exécute plus l'état du parc avant le tag : sa section 8 (et le rappel de la section 7) affiche la commande à lancer après avoir poussé le tag, avec `--target` et les variables définies ; la version visée vient de la première section numérotée de `CHANGELOG.md` seulement si son tag n'existe pas encore, sinon le marqueur `vX.Y.Z` est affiché (mot simple : collé tel quel, ce n'est plus une redirection du shell ; l'état du parc refuse lui-même avec le code 2, « tag introuvable » si un dossier de projets est connu, sinon « Aucun dossier de projets ») (`--print-fleet-cmd` affiche seulement cette commande). Les noms de branche passent par `git check-ref-format --branch` ; `origin/…`, `@{` ou un tiret initial sont refusés (code 2). La détection du dépôt Git du script utilise `git rev-parse --is-inside-work-tree` (fonctionne dans un worktree).

## Contrats

- `aic-release.sh [--skip-smoke] [--skip-renders] [--print-fleet-cmd]` : exit 0 si toutes les étapes
  automatisables passent (ou sont explicitement skippées), exit 1 sinon.
- `aic-release.sh` n'exécute jamais `git commit`/`git tag`/`git push`.
- `aic-release.sh` : ses temporaires (`aic-release-<nom>.XXXXXX` sous `TMPDIR`, X en fin de nom pour mktemp BSD) sont supprimés en sortie, y compris sur interruption (`INT`, `TERM`), une fois la commande en cours terminée ; seul un journal d'échec des tests unitaires ou du smoke reste, à un nom distinct par passage, pour que le chemin affiché soit lisible.
- La migration native `_migrations` de `copier.yml` : `version: v0.14.0`, se
  déclenche une seule fois par consommateur (franchissement `from < 0.14.0 <=
  to`), commande toujours terminée par `|| true` (exit 0 quel que soit le
  verdict du plan).
- `aic-fleet-status.sh` : lecture seule stricte (jamais de `fetch`, `pull`, `checkout`, `copier` ni écriture ; `git status --no-optional-locks` pour ne pas réécrire l'index ; aucun document temporaire shell, `<<` interdit et vérifié par le test) ; un sous-dossier n'est un projet que s'il est la racine de son propre dépôt (`rev-parse --show-toplevel` égal au dossier en forme physique), pas un dossier d'un dépôt parent ; les commandes d'aide échappent chemin et version avec `printf '%q'` et restent collables telles quelles ; une commande `copier update` n'est proposée que si la branche courante suit la branche distante lue et pointe sur le même commit qu'elle (en avance, en retard ou divergente : ligne d'information demandant de synchroniser) (sinon une ligne d'information dit sur quelle branche se placer, HEAD détaché compris) et si l'état de la copie de travail a pu être lu (« état inconnu » sinon) ; le format `tsv` porte huit colonnes, la dernière étant la branche courante ; exit 0 dans tous les cas utiles, 2 pour un usage invalide (aucun dossier, argument ou format inconnu) ; format `tsv` stable pour les tests. Outillage source-only : exclu du runtime distribué (`dogfood-runtime-lib.sh`). La section 8 d'`aic-release.sh` ne modifie jamais son code retour.
- `aic-fleet-status.sh` : `--branch` ou `AIC_FLEET_BRANCHES` mal formé et `--target` inexistant donnent le code 2 ; découpage de `AIC_FLEET_ROOT` et `AIC_FLEET_BRANCHES` sans expansion des motifs (`set -f`, état restauré).

## Validation

- `bash .ai/scripts/aic-release.sh` (run complet) : §1 et §2 PASS sur le repo
  sain ; a détecté une vraie régression (`test-dogfood-drift-extra.sh`, causée
  par l'oubli initial du miroir template — corrigé, voir Décisions).
- Bug `--data agents=codex` reproduit puis corrigé (`agents=[codex]`), vérifié
  par rendu réel avant et après.
- Migration native : reproduit manuellement le scénario `v0.11.0 → HEAD` (celui
  du smoke `[28c/28]`) — confirme que ce scénario produit de vrais fichiers
  `.rej` (7 fichiers) et que `aic migrate plan` sans `|| true` sortirait en
  erreur (exit 1), ce qui aurait fait échouer `copier update` lui-même. Le
  garde-fou `|| true` est donc requis, pas seulement prudent.
- `tests/smoke-test.sh` `[28c/28]` étendu : capture la sortie de `copier update`
  avant sa suppression et vérifie la présence de « migrations post-Copier »
  (preuve d'invocation, indépendante du verdict bloqué/débloqué).
- `bash .ai/scripts/check-dogfood-drift.sh`, `check-runtime-template-mirror.sh`,
  smoke-test complet : PASS après correction du faux pas template.
- État du parc (2026-10-18) : `bash tests/unit/test-aic-fleet-status.sh` PASS (dépôts factices : retard, à jour avec copie non propre, branche `master`, branche locale sans remote, dossier non Git, projets ignorés ; codes de sortie ; lecture seule par empreinte ; racine de parc elle-même dans un dépôt Git ; chemin avec espace, apostrophe, point-virgule et `$(…)` réévalué sans exécution ; exécution avec `TMPDIR` inexistant ; branche de travail, HEAD détaché, branche sans amont, `git status` en échec). Exécution réelle sur `~/Documents/dev` : sept projets lus, aucun modifié (commit, état et date de l'index identiques avant et après) ; `mcp` en v1.7.0, `ticketing.apps` en v1.11.0, les autres en v1.13.0, pour v1.14.0 publiée. `check-dogfood-drift.sh` vert ; `shellcheck` sans avertissement sur les nouveaux fichiers.
- Branche et version visées (2026-10-18) : `tests/unit/test-aic-fleet-status.sh` PASS (projet lu sur master sans option et sur `origin/source` avec `--branch` ou la variable, priorité de l'option, branche imposée introuvable sans commande, formats invalides, dossier racine contenant `*` pris littéralement, `--target` visé et inexistant). Exécution réelle avec `--branch ticketing.apps=source` : sept projets à jour en v1.15.0, `ticketing.apps` lu sur `origin/source`.
- Temporaires (2026-11-26) : `bash tests/unit/test-aic-release-tmp.sh` PASS sous `/bin/bash` 3.2 (dépôt factice, suite et cohérence remplacées par des bouchons : deux passages réussis sans temporaire restant ; deux échecs de suite avec deux journaux distincts gardés et rien d'autre ; `TERM` envoyé au seul script pendant une commande qui continue : code 143 et aucun reste) ; il échoue sur la version précédente du script (nom de journal `aic-release-unit.XXXXXX.log` littéral). `shellcheck -S error` (commande de la CI) sans erreur. Deux exécutions réelles successives de `bash .ai/scripts/aic-release.sh --skip-smoke --skip-renders` le 2026-11-26 sur macOS : code 0 les deux fois, 112 tests unitaires réussis sur 112, cohérence OK, aucun temporaire `aic-release-*` laissé par ces passages sous `TMPDIR` (un fichier au nom littéral apparu pendant le second venait d'un lancement simultané de l'ancien script depuis un autre checkout).

## Droits / accès

Non requis : outillage local, exécuté avec les droits du mainteneur.

## Données

Non requis : `aic-release.sh` ne modifie aucune donnée ; la migration native ne
fait qu'afficher un plan en lecture seule.

## UX

Non requis au sens interface graphique. La sortie doit distinguer clairement les
étapes automatisées (PASS/FAIL) des étapes qui restent des rappels humains.

## Observabilité

Non requise : sortie déterministe stdout/stderr, code de retour, logs temporaires
nommés explicitement en cas d'échec (`aic-release-smoke.XXXXXX.log`, etc.).

## Déploiement / rollback

- `aic-release.sh` et l'entrée `_migrations` sont additifs, non bloquants pour
  l'existant.
- Rollback `aic-release.sh` : suppression du fichier, aucun consommateur affecté
  (jamais rendu).
- Rollback migration native : retirer l'entrée de `copier.yml` ; les
  consommateurs déjà passés par v0.14.0 ne sont de toute façon plus concernés
  (la borne ne se rejoue pas).

## Risques

- Un `.rej` préexistant sans rapport avec cette release ferait quand même
  s'afficher un plan « bloqué » lors du passage de la borne v0.14.0 — mitigé par
  le `|| true` (n'affecte que l'affichage, jamais l'issue de `copier update`).
- Si `core/migration-orchestrator` ajoute un jour un troisième migrateur, la
  migration native n'a rien à changer (elle délègue à `migrate plan`, pas aux
  scripts individuels) — mais un futur breaking (v0.15+, v1.0) nécessitera sa
  propre entrée `_migrations` versionnée séparément.

## Cross-refs

- `core/migration-orchestrator` : porte l'invariant « Copier n'écrit jamais
  silencieusement » que cette fiche respecte strictement côté câblage natif.
- `core/template-engine` : propriétaire général de `copier.yml` et du cycle
  `copier update`.
- `core/aic-surface-canonical` : justifie pourquoi `release` reste hors de la
  surface publique `aic`.
- `workflow/aic-pilot` : pilotage P9b de l'audit fonctionnel général du
  2026-07-23.

## Historique / décisions

- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC) : `copier.yml` : exclusion et message TFVC ; publication inchangée.
- 2026-08-21 : couverture incidente de l'aide `enable_copilot_shim` dans `copier.yml`. La migration native, la cohérence de release et les commandes de publication restent inchangées ; manifeste de surface et smoke complet PASS. Aucun tag ni push dans ce lot.

- 2026-07-24 : création + implémentation. Faux pas initial détecté et corrigé en
  cours de route : `aic-release.sh` avait été câblé dans `aic.sh` et templaté
  avant de réaliser que `RELEASE.md`/`check-release-coherence.sh` (dont il
  dépend) sont eux-mêmes source-only — un consommateur ne peut pas exécuter une
  checklist de release du template qu'il ne possède pas. Corrigé : script
  source-only, non câblé dans `aic.sh`, ajouté à l'ignore-list dogfood.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `copier.yml` : exclusion du workflow d'avertissement `review-evidence.yml` hors git, à annoncer au CHANGELOG de la prochaine version ; procédure de release inchangée.
- 2026-10-18 : **état du parc** (proposition 2 de l'essai 1 du moteur auto-évolutif, acceptée par le mainteneur) : `aic-fleet-status.sh`, source-only, appelé en fin d'`aic-release.sh`. Générique (dossier en paramètre), non distribué dans un premier temps : seul le mainteneur met à jour ses projets (toutes les mises à jour de `.copier-answers.yml` des quatre projets sont de lui), et les sources `_src_path` (copie locale, dépôt privé) seraient injoignables chez les développeurs. Écriture déléguée à Sonnet, vérifications refaites en session.
- 2026-10-18 (HANDOFF depuis `core/aic-surface-canonical`, release v1.15.0) : le périmètre annonce désormais 8 profils Copier rendus en §2 (le profil `fullstack` / `fullstack-dotnet-react` était exécuté par `aic-release.sh:134` sans être compté) ; aucun changement de code.
- 2026-10-18 (après la publication v1.15.0) : branche d'intégration par projet (`--branch`, `AIC_FLEET_BRANCHES`), version visée (`--target`), état du parc déplacé après le tag dans `aic-release.sh`, détection Git compatible worktree, découpage des listes sans expansion des motifs. Résorbe les réserves « glob dans `AIC_FLEET_ROOT` » et « état du parc avant le tag ». Écriture déléguée à Sonnet, vérifications refaites en session.
- 2026-10-18 (revue des développements du 15 au 18 octobre) : le marqueur de version de la commande d'état du parc passe de `<vX.Y.Z>` à `vX.Y.Z`. Collé tel quel, `<vX.Y.Z>` était lu comme une redirection par le shell (erreur « fichier introuvable » peu claire) ; avec `vX.Y.Z`, c'est `aic-fleet-status.sh` qui refuse (code 2) : « tag introuvable » si un dossier de projets est connu, sinon « Aucun dossier de projets ». `test-aic-release-fleet-cmd.sh` vérifie le marqueur, l'absence de caractère interprété par le shell et exécute la commande affichée dans les deux cas ; il échoue sans le correctif. Revue croisée Codex (gpt-5.6-sol) : une réserve (promesse « tag introuvable » fausse sans dossier de projets), corrigée.
- 2026-11-26 (préparation v1.21.0) : **gabarit temporaire portable**. Le journal des tests unitaires était créé avec `mktemp …/aic-release-unit.XXXXXX.log` ; mktemp BSD (macOS) ne remplace que les X finaux, donc un fichier au nom littéral restait après un échec et le passage suivant échouait sur « File exists » (code 1, suite non lancée). Les quatre temporaires (journaux unitaire, smoke et cohérence, dossier des rendus) passent par `new_tmp` (X en fin de nom, erreur explicite si mktemp échoue) et un nettoyage en sortie (`trap` EXIT, INT et TERM) ; un journal d'échec unitaire ou smoke reste gardé exprès (`keep_tmp`). Comportement du rapport et codes retour inchangés. Test ajouté : `tests/unit/test-aic-release-tmp.sh`. Revue adverse Codex (gpt-5.6-sol) : trois constats corrigés le 2026-11-27 (directive ShellCheck mal placée, décision de réutilisation absente, preuve d'exécution non consignée) ; le constat « `TERM` différé » est arbitré en Décisions (limite documentée, pas de recopie du modèle en arrière-plan).
- 2026-12-15 (HANDOFF depuis `quality/gate-rapide`, lot 2 du cadrage `2026-12-10-allegement-suite-complete`) : quand la suite unitaire est verte, `aic-release.sh` recopie sous son verdict PASS les lignes de signal `SLOW` et `DOCKER_LEFTOVERS:` du journal avant de le supprimer. Verdict, code de retour et journal gardé en cas d'échec inchangés ; test `tests/unit/test-aic-release-tmp.sh` (cas 1 bis).
- 2026-12-19 (règles contradictoires, sujet 3, `docs/audit/2026-12-19-inventaire-regles.md`) : le rappel final de `.ai/scripts/aic-release.sh` demande un journal à jour (Historique pour une fiche close) au lieu de la seule section Historique. Contrôles de version inchangés.
- 2026-12-22 — surface traversée : préparation de la version 2.0.0 (RELEASE.md §5 et le rappel de `aic-release.sh` renvoient à la règle de `CONTRIBUTING.md` ; message de fin de `copier update` : avertissement et renvoi vers MIGRATION.md).
- 2026-12-25 — surface traversée : préparation de la version 2.1.0 (CHANGELOG, MIGRATION, PROJECT_STATE) ; aucun changement de comportement de cette fiche.
- 2026-12-25 — surface traversée : préparation de la version 2.1.1 (CHANGELOG, PROJECT_STATE) ; aucun changement de comportement de cette fiche.
- 2026-12-26 — surface traversée : préparation de la version 3.0.0 (CHANGELOG, MIGRATION, PROJECT_STATE) ; aucun changement de comportement de cette fiche.
- 2026-12-26 — surface traversée : préparation de la version 3.0.1 (CHANGELOG, PROJECT_STATE) ; aucun changement de comportement de cette fiche.
- 2026-12-26 — surface traversée : préparation de la version 3.0.2 (CHANGELOG, PROJECT_STATE) ; aucun changement de comportement de cette fiche.
- 2026-12-27 — surface traversée : préparation de la version 3.0.3 (CHANGELOG, PROJECT_STATE) ; aucun changement de comportement de cette fiche.
- 2026-12-28 — surface traversée : préparation de la version 3.1.0 (CHANGELOG, PROJECT_STATE, MIGRATION) ; aucun changement de comportement de cette fiche.
- 2026-12-29 — surface traversée : préparation de la version 3.2.0 (CHANGELOG, PROJECT_STATE, MIGRATION, README) ; aucun changement de comportement de cette fiche.
- 2026-12-29 — surface traversée : préparation de la version 3.2.1 (CHANGELOG, PROJECT_STATE) ; aucun changement de comportement de cette fiche.
