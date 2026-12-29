---
id: aic-surface-canonical
scope: core
title: Surface utilisateur canonique aic
status: active
depends_on: []
touches:
  - README_AI_CONTEXT.md
  - PROJECT_STATE.md
  - MIGRATION.md
  - CONTRIBUTING.md
  - docs/archive/AUDIT_2026-05-06.md
  - template/README_AI_CONTEXT.md.jinja
  - template/.ai/scripts/aic.sh.jinja
  - .ai/scripts/aic.sh
  - .ai/scripts/product-status.sh
  - .ai/scripts/product-portfolio.sh
  - template/.ai/scripts/product-status.sh.jinja
  - template/.ai/scripts/product-portfolio.sh.jinja
  - template/.claude/skills/aic-*/**
  - template/.agents/skills/aic-*/**
  - tests/unit/test-surface-manifest.sh
  - tests/unit/test-aic-tmp.sh
  - tests/unit/test-ship-structural-checks.sh
touches_shared:
  - CHANGELOG.md
  - docs/upgrading.md
  - docs/getting-started.md
  - README.md
  - copier.yml
  - tests/smoke-test.sh
product: {}
keywords:
  - renommage sans alias legacy conservé
  - route reminder classée interne
  - frame-bootstrap et frame-context dépréciées
  - manifeste test-surface-manifest.sh verrouille la dérive
  - classification en quatre niveaux
  - sortie texte non gelée contrairement au nom
  - table SemVer par niveau de route
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
progress:
  phase: review
  step: "aic.sh ship lit la fiche nommée, refuse un blocage ouvert et montre les écarts des liens produit"
  blockers: []
  resume_hint: "fusionner la demande de fusion du chantier, puis refermer la fiche ; intégration continue non exécutée, preuve locale seulement"
  updated: 2026-12-20
type: feature
---

# Surface utilisateur canonique aic

## Résumé

Cette feature unifie la surface publique autour de `aic` et des skills `aic-*`.
Les anciens verbes publics exposes via `ai-context` ne doivent plus apparaitre
comme interface utilisateur recommandee.

## Objectif

Reduire l'ambiguite entre Claude, Codex et les agents non-hookes. Un utilisateur
doit voir une seule taxonomie : `aic`, `aic-onboard`, `aic-frame`, `aic-status`,
`aic-diagnose`, `aic-document-feature`, `aic-review`, `aic-ship`.

## Périmètre

### Inclus

- Supprimer la presentation publique des anciens verbes `ai-context` quand ils
  doublonnent la surface `aic`.
- Aligner README, etat projet, changelog, migration, messages Copier et aide
  runtime/template.
- Ajouter une verification smoke qui detecte la reintroduction d'anciens noms
  publics.
- Garder les scripts internes uniquement comme implementation, pas comme UX
  utilisateur.

### Hors périmètre

- Refonte BOS-like de `aic-frame`.
- Ajout du champ `verification:` au frontmatter feature.
- MCP local, plugin Claude Code, site docs ou benchmark public.

### Granularité / nommage

Cette fiche couvre la migration de surface utilisateur, pas tous les chantiers
P0/P1 de la roadmap.

## Invariants

- `.ai/` reste la source unique.
- Le langage utilisateur canonique est `aic`, pas `ai-context`.
- Aucun alias legacy public ne doit etre conserve pour les anciens verbes.
- Les commits restent en francais.

## Décisions

- Migration breaking propre : suppression nette des anciens noms publics au lieu
  d'aliases de compatibilite.
- `aic-document-feature` fait partie du noyau officiel.
- Le wrapper runtime/template est renomme de `ai-context.sh` vers `aic.sh`.
  Aucun alias legacy n'est rendu dans le scaffold.
- Les anciens noms ne sont conserves que comme references historiques ou table de
  migration explicite, pas comme surface active.
- La route stable `aic.sh dev` oriente selon les préconditions générales du dépôt. Elle affiche la santé du cockpit, mais réserve le refus d'un contrat, d'une grille ou d'un plafond invalides au chemin de débat `risky` réellement choisi ; les parcours standard et adverse restent proposables.
- **Temporaires d'`aic.sh` — réutiliser, étendre ou créer** (2026-11-27, `.ai/rules/utility-reuse.md`). Capacité : créer un fichier temporaire au nom portable et l'inscrire au nettoyage de sortie. Recherches : `features-search.sh` (« temporaire mktemp nettoyage trap ») ne renvoie que `workflow/aic-release` ; `docs-search.sh --stage features --term _aic_mktemp_file` (état `partial`, une seule occurrence, dans cette même fiche) ; recherche ciblée dans la racine `aic-shell` (`.ai/scripts`) sur les fonctions `*tmp*`/`*cleanup*` : seulement des nettoyages propres à chaque script (`pr-report.sh:82`, `review-delta.sh:64`, `check-feature-freshness.sh:46`…), aucune fonction partagée dans `_lib.sh` ou `_vcs.sh`. Candidats examinés : `new_tmp` (`aic-release.sh`, outil source-only, non distribué), le nettoyage en arrière-plan de `check-baseline-regression.sh:180-219`. Choix : **étendre** la fonction existante `_aic_mktemp_file`, privée à `aic.sh`, au lieu d'en créer une : elle range désormais le chemin dans une variable du shell principal (`printf -v`) au lieu de l'écrire sur la sortie, et construit elle-même le gabarit `ai-context-<nom>.XXXXXX`. Pas de fiche de capacité : c'est un utilitaire historique privé, documenté ici comme **dette** au sens de la règle (deux implémentations privées voisines, `_aic_mktemp_file` et `new_tmp` ; une extraction commune dans `_lib.sh`, distribuée, serait un chantier `core` dédié avec sa fiche de capacité). Pas de piège `INT`/`TERM` ajouté : bash 3.2 joue déjà le piège `EXIT` sur `TERM` et `HUP` (vérifié le 2026-11-27). Le piège `EXIT` local de `run_dev_launch` (`trap 'rm -rf "$base_tree"' EXIT`) reste inchangé : la fonction s'exécute dans son propre sous-shell, il ne remplace donc pas le nettoyage du script principal.
- **Contrôles de livraison en une commande — étendre** (2026-12-20, `.ai/rules/utility-reuse.md`, besoin C50 de `docs/audit/2026-12-19-inventaire-regles.md`). Capacité : lancer les contrôles structurels de la Phase 1 de la validation de livraison et imprimer leur tableau. Recherches : `features-search.sh` (« lancer contrôles livraison tableau résultats », aucun candidat ; « checks quality gate rapport ship », candidats `workflow/intentional-skills` et `quality/gate-strict-perimeter`), puis recherche de `check-skills-parity.sh` dans `.ai/scripts`, les workflows GitHub et les tests. Candidats examinés : `run_ship` (`.ai/scripts/aic.sh`, déjà cinq contrôles, jamais cité par la procédure), `doctor.sh` (diagnostic du poste, sans les contrôles de livraison), `ai-context-check.yml` (une étape par contrôle, options strictes propres à l'intégration continue). Choix : **étendre** `ship` : pas de nouvelle route publique, pas d'option, pas de nouveau script. La liste (`structural_checks`) et son lanceur restent privés à `aic.sh`.
- **`aic.sh ship` bloque par son code de retour** (2026-12-20, décision du mainteneur « Bloquer si c'est sûr » : un contrôle bloque dès qu'un test prouve qu'il ne refuse pas à tort, sinon il signale). Bloquant par défaut, sans option : une option à penser à passer redeviendrait une règle écrite. Dépendances au code 0 recensées : procédure `quality-gate.md`, `tests/smoke-test.sh` (gabarit sain, donc 0), deux tests unitaires, fiche `quality/review-evidence-gate` ; aucun hook, aucun skill, aucune intégration continue. Les états de la preuve de revue et de la non-régression ne bloquent pas ici : une preuve absente est normale avant la revue (`.ai/workflows/dev.md`), et la Phase 3 bis les refuse déjà.

## Comportement attendu

Un utilisateur qui lit le README, le message post-copy ou l'aide runtime voit la
surface `aic` comme entree principale. Les commandes historiques de cadrage,
brief, document-delta et ship-report ne sont plus presentees comme chemins
utilisateur.

## Contrats

- **Classification en 4 niveaux (contrat v1.0)**, matérialisée dans `aic.sh --help` :
  - `stable` (11 routes) : `init`, `onboard`, `frame`, `pilot`, `dev-plan`, `dev`, `status`, `diagnose`, `document-feature`, `review`, `ship` — retrait/renommage = MAJOR ;
  - `stable-maintenance` (20 routes) : `doctor`, `migrate`, `repair`, `repair-copier-metadata`, `template-diff`, `resume`, `audit`, `check`, `check-docs`, `coverage`, `shims`, `index`, `pr-report`, `measure`, `product-status`, `product-portfolio`, `product-review`, `modules`, `essai`, `knowledge` — publiques et documentées (`_message_after_update` pour `migrate`, RELEASE.md §7 pour `doctor`, README_AI_CONTEXT pour `repair-copier-metadata`/`template-diff`) : nom, rôle et code de retour gelés, la forme exacte de la sortie texte ne l'est pas ;
  - `deprecated` (2 routes) : `frame-bootstrap`, `frame-context` (alias historiques de `frame`) — fonctionnent, retrait possible dans une version majeure ultérieure ;
  - `interne` (1 route) : `reminder` — plomberie hooks, non contractuelle, peut changer en MINOR.
- Surface publique canonique (11 intentions) :
  - `aic`
  - `aic-onboard`
  - `aic-frame`
  - `aic-pilot`
  - `aic-dev-plan`
  - `aic-dev`
  - `aic-status`
  - `aic-diagnose`
  - `aic-document-feature`
  - `aic-review`
  - `aic-ship`
- Route CLI `aic.sh <verbe>` = nom du skill sans le prefixe `aic-`, pour toute
  intention scriptable. Pour les intentions purement conversationnelles
  (`pilot`, `dev-plan`, `onboard`), la route existe mais pointe vers un message
  d'orientation vers le skill, jamais vers une logique dupliquee. `dev` est une
  route d'orientation en lecture seule (préconditions et configuration du cockpit
  AI Debate lues, rien n'est lancé, code 0) ; le run part du skill `aic-dev`.
- Les workflows internes `.ai/workflows/*` restent la source procedurale
  partagee.
- `aic.sh ship` lance les contrôles de `structural_checks`, seule liste du dépôt,
  dans l'ordre et sans s'arrêter au premier échec, puis imprime leur tableau
  (contrôle, nature, état, détail) et un extrait borné des sorties ❌ et ⚠️.
  Un contrôle « bloquant » en échec donne ❌ ; un contrôle « informatif » ou
  « indicatif » ne donne jamais ❌. La nature suit `adoption_mode` dans le miroir
  (`strict` : complétude et couverture en `--strict`). Les deux outils propres au
  dépôt source n'apparaissent que si leur script existe. Code de retour : 1 dès
  qu'un contrôle bloquant échoue, après le rapport complet ; 0 quand seuls des
  avertissements restent. Les lignes « Autres contrôles » et « Preuves » donnent un
  état et ne changent pas ce code.

## Validation

- `bash .ai/scripts/check-shims.sh`
- `bash .ai/scripts/check-features.sh`
- `bash .ai/scripts/check-feature-docs.sh core/aic-surface-canonical`
- `bash tests/smoke-test.sh`
- `bash tests/unit/test-debate-config.sh` (cockpit absent, incompatible, grille absente et plafond illisible sans blocage de l'orientation)
- `bash tests/unit/test-ship-structural-checks.sh` (liste, options et natures figées dans `aic.sh` et son miroir ; procédure sans copie de la liste ; ordre, absence d'arrêt, états, outillage source omis ; code 1 pour chaque contrôle bloquant seul en échec, code 0 sur avertissement ou panne d'un contrôle informatif ; constats réels reconnus malgré un code 0)
- `bash tests/unit/test-aic-tmp.sh` (temporaires d'`aic.sh` : aucun gabarit mktemp avec suffixe après les X ; deux passages de `repair-copier-metadata`, `status` et `template-diff` avec un Copier bouchon sans reste `ai-context-*` hors des rendus gardés exprès ; un reste au nom littéral d'un ancien passage ne bloque plus ; une sortie en erreur est nettoyée)
- `bash .ai/scripts/check-ai-references.sh`
- `bash .ai/scripts/check-feature-coverage.sh`
- `bash .ai/scripts/measure-context-size.sh`
- Assertion smoke : les anciens noms publics ne reapparaissent pas dans les
  surfaces utilisateur.

## Risques

- Des references historiques peuvent rester dans `CHANGELOG.md` par nature.
  Elles doivent rester cantonnees a l'historique, pas a la documentation active.
- Supprimer des commandes runtime existantes peut casser des utilisateurs
  downstream ; la migration doit etre documentee dans `MIGRATION.md`.

## Cross-refs

Aucune dependance frontmatter.

## Historique / décisions

- 2026-11-27 (`fix:`, temporaires d'`aic.sh`) : même défaut que celui corrigé dans `aic-release.sh`. Trois gabarits (`ai-context-copier-answers.XXXXXX.yml`, `ai-context-template-data.XXXXXX.yml`, `ai-context-template-copy.XXXXXX.log`) avaient un suffixe après leurs X : mktemp BSD crée alors un fichier au nom littéral, et un reste de ce fichier faisait échouer le passage suivant sur « File exists » (code 1, après une seconde erreur sur un chemin vide). Par ailleurs, `_aic_mktemp_file` était appelée dans `$(…)` : son inscription au tableau de nettoyage se faisait dans un sous-shell, et le piège de sortie trouvait un tableau vide. Reproduit avant correction : sortie fermée, le fichier restait ; reste littéral présent, `repair-copier-metadata` échouait. Correction : `_aic_mktemp_file <variable> <nom>` et `build_feature_index_tmp <variable>` rangent le chemin dans une variable du shell principal ; les gabarits finissent par leurs X. Les routes, options, sorties et codes retour sont inchangés. Miroir `template/.ai/scripts/aic.sh.jinja` identique. Test ajouté : `tests/unit/test-aic-tmp.sh`, qui échoue sur l'ancienne version. **Réserve** : livré (5132e673, fusion 2c62854d) sans revue adverse, avec l'accord du mainteneur ; la faire si le comportement des temporaires d'`aic.sh` est retouché.

- 2026-11-17 : manifeste de surface (`tests/unit/test-surface-manifest.sh`) : trois clés `context.*` ajoutées (`session_warn_tokens`, `reminder_session_dedup`, `reminder_full_every`) ; ajout compatible, bump MINOR à trancher à la livraison.
- 2026-10-15 (release v1.14.0) : section MIGRATION `v1.13.0 → v1.14.0` (documentation seule sans transition, aucune action requise) ; PROJECT_STATE passe à v1.14.0. Surface publique : une clé de configuration lue en plus, `progress.auto_transitions.docs_count_as_edit` (additif, MINOR).
- 2026-10-15 (collatéral, `workflow/auto-progress-file-filter`) : `tests/unit/test-surface-manifest.sh` liste la nouvelle clé lue `progress.auto_transitions.docs_count_as_edit`. Aucune route `aic` ni signature CLI modifiée.
- 2026-10-06 (HANDOFF depuis `workflow/aic-dev-skill`, go utilisateur) : la route `aic.sh dev` garde le cockpit comme diagnostic et ne bloque plus l'orientation sur son contrat, sa grille ou son plafond. Ces contrôles sont différés au débat `risky` effectivement choisi. Aucun nom, niveau ni code de retour de route ne change.
- 2026-08-21 : couverture incidente de `MIGRATION.md` pour corriger la description du support `AGENTS.md` par Copilot Code Review. Aucune route `aic`, signature CLI ou règle de surface n'est modifiée ; manifeste de surface et smoke complet PASS.

- 2026-07-24 (v1.0, chantiers C12+C13 du gel P16) : **manifeste de surface livré et gaté en CI.** `tests/unit/test-surface-manifest.sh` snapshote les 8 éléments du contrat public (routes par niveau, questions Copier avec `multiselect`/`when`/validateurs/choix, cycle d'update `_skip_if_exists`/`_migrations`/`_answers_file`, requis + 11 enums + 5 patterns du schéma, enveloppe et clés TYPÉES de l'index avec vérification qu'aucune clé n'est émise à `null`, clés `config.yml` réellement lues extraites du code, modèle de shims dont les agents dépréciés, prédicats de la matrice de capacités). Parsing par `yq`/`jq` uniquement, dans `tests/` — aucune logique ajoutée au moteur bash, donc hors moratoire. Deux invariants forts encodés au-delà du snapshot : aucune migration native ne contient `--apply` (Copier ne doit jamais écrire dans le mesh) et aucune route du dispatch n'est absente de l'aide. **Vérifié discriminant sur 4 dérives réelles** : ajout d'une valeur de choix, migration native passée en écriture, retrait d'un champ requis du schéma, renommage d'une route stable — chacune fait échouer le manifeste. Câblé dans la CI (`ai-context-check.yml`) et le smoke (`[0q4/28]`). C13 : section CONTRIBUTING « Moratoire de surface (v1.0+) » — contrairement au moratoire bash, celui-ci EST gaté automatiquement (les surfaces sont énumérables) ; table SemVer explicite, et le piège de la valeur de choix Copier documenté (retirer une valeur réinitialise la réponse entière — d'où le niveau `deprecated`).
- 2026-07-24 (v1.0, pilotage P16 Bloc A) : **classification de la surface CLI en 4 niveaux** validée par l'utilisateur et matérialisée dans `aic.sh --help` (+ miroir template). Motif : la review Codex #4 a montré que « 10 intentions » ne décrivait pas le contrat CLI réel — l'aide exposait 13 entrées sous « Commandes utilisateur » (dont `init`, livré le même jour mais absent du contrat proposé, et `knowledge` alors que P1 venait de l'acter en `cut`), et rangeait `migrate`/`doctor`/`repair-copier-metadata`/`template-diff` en « maintenance » non contractuelle alors qu'elles sont données au consommateur par `_message_after_update`, RELEASE.md §7 et README_AI_CONTEXT. D'où le niveau intermédiaire `stable-maintenance`. Vérifié par script que les 31 routes du dispatch sont toutes listées et classées, sans route orpheline ni entrée d'aide sans route. Assertion smoke réécrite : elle exige les 4 en-têtes de niveau et vérifie le classement de deux routes témoins (`init` en stable, `knowledge` en deprecated) au lieu de l'ancien en-tête « Commandes utilisateur : ».
- 2026-05-06 : decision de faire une migration breaking sans alias legacy, avec
  un commit dedie au sous-chantier.
- 2026-06-19 : ajout de `aic-onboard` a la taxonomie canonique (init/sync/migrate
  de l'overlay projet). Voir `workflow/project-overlay-onboarding`.
- 2026-07-03 : fiche clôturée en `done`. La surface publique canonique reste `aic`/`aic-*`, `aic-pilot` et `aic-onboard` sont intégrés, et les adaptations VCS n'ont pas changé l'UX commande. Doc Impact Decision : C — fiche feature et worklog mis à jour.
- 2026-07-07 (P6, hygiène repo) : `AUDIT.md` et `AUDIT_2026-05-06.md` déplacés vers `docs/archive/` (0 et 1 référence mesh respectivement, vérifié par `rg` avant déplacement). `PROJECT_STATE.md` lie désormais vers `docs/archive/`. Les 60 fiches `status: done` restent en place : `build-feature-index.sh` scanne `-mindepth 2 -maxdepth 2` sous `.docs/features/` (non récursif) — les archiver casserait silencieusement `depends_on`/`touches` sans bénéfice fonctionnel (déjà masquées du reminder par défaut). Décision confirmée avec l'utilisateur plutôt que suivie à la lettre depuis ANALYSE.md.
- 2026-07-24 (release v0.14.0) : `README_AI_CONTEXT.md` (+ miroir `template/README_AI_CONTEXT.md.jinja`) et `PROJECT_STATE.md` bascule la reco `copier update` de `--vcs-ref=HEAD` par défaut vers le comportement par défaut de Copier (dernier tag), suite à la reprise d'une cadence de tags (voir `RELEASE.md`). `--vcs-ref=HEAD` reste documenté comme option avancée. Aucun changement de la surface `aic` elle-même.
- 2026-07-24 (pilotage P15, additive-only) : écart trouvé et corrigé — `aic-onboard` et `aic-dev-plan` faisaient déjà partie de la taxonomie canonique (skills existants, mentionnés dans l'Objectif depuis 2026-06-19) mais n'avaient **aucune route `aic.sh`** correspondante. Ajout de `onboard` et `dev-plan` au dispatch (message d'orientation vers le skill, même style que `pilot`, aucune logique dupliquée). Contrat § mis à jour : 10/10 intentions listées explicitement, plus la règle de dérivation `aic.sh <verbe>` = nom du skill sans le préfixe `aic-`. Tout renommage des routes existantes (`frame-bootstrap`/`frame-context` → retrait, `plan` vs `dev-plan`) reste hors périmètre et reporté au chantier v1.0 (`P16`) : additive-only, zéro breaking avant cette version.
- 2026-08-07 (chantier restitution, gouvernance de surface) : le manifeste (`test-surface-manifest.sh`, dimension « défauts booléens ») est mis à jour en décision consciente — `codex_hooks=true` (flip du défaut `enable_codex_hooks`, décision et motif portés par `workflow/codex-hooks-parity`). Classement : **MINOR** (ajout rétro-compatible à défaut sûr : opt-out conservé, projets existants intacts, trust prompt Codex comme consentement). Verdict consigné dans l'en-tête `[Unreleased]` du CHANGELOG.
- 2026-09-11 (release v1.4.0) : `PROJECT_STATE.md` bascule le pointeur « Dernière version publiée » et le titre de section « État actuel » vers v1.4.0 (lot `workflow/agent-behavior` : frontière de délégation, échelle de coût des modèles, annonces de transparence ; voir `CHANGELOG.md`). Aucun changement de la surface `aic` elle-même.
- 2026-09-12 (release v1.5.0) : `PROJECT_STATE.md` bascule le pointeur « Dernière version publiée » et le titre de section « État actuel » vers v1.5.0 (échelle des niveaux, bornage des sorties, registre de reprise et nature de la preuve, outillage de mesure du coût `usage-claude`/`usage-codex`, pre-commit borné et `check-commit-perimeter.sh` ; voir `CHANGELOG.md`). Surface `aic` : ajout additif déjà consigné le 2026-09-12 (C6), aucun autre changement.
- 2026-10-04 (traversée par `quality/review-evidence-gate`) : `aic.sh ship [<scope/id>]` affiche deux lignes d'état (« revue du delta » via `check-review-evidence.sh --warn`, « non-régression » via `check-baseline-regression.sh --plan`) et rend toujours 0 ; aucune nouvelle commande ni option du contrat public. Ligne dans la fiche, worklog scellé.
- 2026-10-04 (traversée par `workflow/aic-dev-skill`, additive-only, MINOR) : 11e intention `aic-dev` (skill miroir Claude/Codex, procédure `.ai/workflows/dev.md`) et route `aic.sh dev` classée `stable` (11 routes). `dev` affiche les préconditions du run autonome et la configuration lue (cockpit AI Debate, version de contrat si joignable, arguments d'agent, commande de PR), rend 0 et ne lance rien ; le manifeste `test-surface-manifest.sh` et la liste des skills du smoke sont mis à jour. Comptes « 10 » portés à 11 dans la documentation active (GLOSSARY, getting-started, upgrading, WATCH_PROMPT, README, README_AI_CONTEXT, `copier.yml`).
- 2026-10-04 (release v1.8.0) : section MIGRATION `v1.7 → v1.8` ajoutée (aucune migration de données ; `aic-ship` exige une preuve de revue, clés optionnelles `quality.full_test_cmd`, `debate.*`, `delivery.pr_create_cmd`) ; PROJECT_STATE : v1.8.0, surface stable à 11 intentions.
- 2026-10-04 (release v1.9.0) : section MIGRATION `v1.8 → v1.9` ajoutée (preuves sans `level:` = trivial ; `source: session` réservée au trivial ; `doc.requires` en ligne illisible) ; PROJECT_STATE à v1.9.0.
- 2026-10-04 (release v1.9.1) : section MIGRATION `v1.9 → v1.9.1` ajoutée (aucune migration ; `docs_root` non canonique et ignoré reste en erreur explicite).
- 2026-10-05 (release v1.10.0) : section MIGRATION `v1.9.1 → v1.10.0` ajoutée (aucune migration de données ; clé `debate.max_iterations`, grille v3 par défaut, `quality.full_test_cmd` absent fait proposer la session d'aic-dev).
- 2026-10-05 (release v1.11.0) : section MIGRATION `v1.10.0 → v1.11.0` ajoutée (aucune migration de données ; clé `freshness.shared_exact_policy`, `primary` par défaut, `all` pour l'ancienne garantie ; clé optionnelle `delivery.required_commit_trailers`) ; PROJECT_STATE passe à v1.11.0. Surface publique inchangée : les trois scripts `aic-dev-*.sh` sont appelés par le workflow, pas exposés par `aic.sh`.
- 2026-10-06 (release v1.12.0) : section MIGRATION `v1.11.0 → v1.12.0` (aic-dev à un agent ; clés optionnelles `debate.review_trivial|standard|risky` ; `--degraded-review=allow` retiré) ; PROJECT_STATE passe à v1.12.0. Surface publique inchangée.
- 2026-10-06 (release v1.12.1) : section MIGRATION `v1.12.0 → v1.12.1` (cockpit AI Debate optionnel à tous les niveaux) ; PROJECT_STATE passe à v1.12.1. Surface publique inchangée.
- 2026-10-09 (release v1.13.0) : section MIGRATION `v1.12.1 → v1.13.0` (anciennes clés de débat refusées par aic-dev, action requise ; preuves adverses avec `model:` et `effort:`) ; PROJECT_STATE passe à v1.13.0. Surface publique inchangée.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `tests/unit/test-surface-manifest.sh` — 30 règles `_exclude` et prédicat du nouveau workflow `review-evidence.yml` (git seulement) ; ajout compatible, bump MINOR à la prochaine publication, aucune release dans ce lot.
- 2026-10-17 (lot W0, porteur `workflow/knowledge-publish-search-link`) : `README.md` / `README_AI_CONTEXT.md` (et miroir) — paragraphe sur les commandes de connaissances (publication confinée, connaissances retirées refusées) ; contrat de cette fiche inchangé.
- 2026-10-17 (lot documentation, porteur `quality/review-evidence-gate`) : `README_AI_CONTEXT.md` (et miroir) — l'appel strict de `check-feature-docs.sh` est rattaché à « Modification vérifiée » ou « Prêt à livrer » au lieu de « DONE » ; contrat de cette fiche inchangé.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 3) : skills `aic-status`, `aic-pilot`, `aic-dev`, `aic-onboard` (4 copies chacun) gagnent un renvoi d'une ligne vers `.ai/workflows/business-knowledge.md` ; `GLOSSARY.md` (et miroir) gagne « Règle métier, référence, applique, propose » ; aucun nouveau skill.
- 2026-11-27 (traversée par `workflow/knowledge-rule-copy-campaign`, v1.22 lot 1) : manifeste de surface (`tests/unit/test-surface-manifest.sh`) : nombre de motifs du schéma des fiches gelé à 8 au lieu de 6, pour les listes de signatures `copy_terms` et `copy_values` ; ajout compatible, bump MINOR (v1.22).
- 2026-11-27 (traversée par `workflow/knowledge-rule-copy-campaign`, v1.22 lot 2) : manifeste de surface : nombre de sites d'enum du schéma des fiches gelé à 12 au lieu de 11, pour la condition qui réserve les signatures de copie aux fiches `reference` et `contract` ; ajout compatible, bump MINOR (v1.22).
- 2026-11-27 (HANDOFF workflow → core, traversée par `workflow/knowledge-rule-copy-campaign`, lot 3) : aide de `aic.sh` (et miroir) : la ligne `knowledge` liste toutes ses sous-commandes, `copies` et `check-links` comprises ; aucune route ajoutée ni retirée. Pointeur de `.ai/index.md` et de `README_AI_CONTEXT.md` (et miroirs) vers `knowledge copies` et `check-links --copies`.
- 2026-12-01 (traversée par `core/feature-index-cache`, finalisation v1.27.0) : manifeste de surface, dimension 5 : l'enveloppe de l'index gagne `mesh_digest`. Ajout rétro-compatible : snapshot mis à jour, version MINOR, `schema_version` inchangé.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : le lot ajoute la déclaration des règles métier d'une fiche de fonction (`knowledge_applies`, `knowledge_proposes` ou `knowledge_none`, contrôle `knowledge check-links --declaration`) ; fichiers de cette fiche touchés : `MIGRATION.md`. Comportement propre à cette fiche inchangé.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : la section du lot décrit le verdict par code de retour (0, 10, 11) et la clôture par l'appel explicite de `feature-done`.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, quatrième passe) : `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (lectures isolées, commit jugé sur l'index ou sur la baseline) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, cinquième passe) : `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (au commit, configuration, fiches et hub du dépôt courant lus dans l'index) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, sixième passe) : `MIGRATION.md` touché pour le contrôle de déclaration des règles métier (ancien champ knowledge, lecture dans l'index selon la racine de la cible) ; sans changement du comportement de cette fiche.
- 2026-12-21 (traversée par `workflow/aic-dev-chantier-autonome`, lot « tests instables, premier pas : le refus de lancement dit sa cause ») : `.ai/scripts/aic.sh` et son miroir touchés dans la seule copie de la branche d'intégration de `dev launch`, dont le refus est complété (contrat porté par `workflow/aic-dev-chantier-autonome`, « Conditions d'activation ») ; sans autre changement du comportement de cette fiche.
- 2026-12-25 (traversée par `core/feature-intent-retrieval`, fiches proches) : `context.prompt_candidates` ajoutée au manifeste de surface (ajout compatible, version mineure).
- 2026-12-28 (traversée par `quality/review-evidence-gate`, gestes de contournement notés) : `MIGRATION.md` gagne une entrée « quatre gestes notés » ; aucun changement de comportement de cette fiche.
- 2026-12-29 (traversée par `quality/review-evidence-gate`, lot 0 du cadrage « supervision des actions ») : `MIGRATION.md` nomme trois formes de plus que le contrôle des gestes ne voit pas et écrit, pour Codex, « ai_context ne branche aucun hook avant la commande » ; dans `README_AI_CONTEXT.md` et sa copie du gabarit, « Codex, Visual Studio et un terminal n'ont aucun hook » devient « ai_context ne branche aucun hook avant la commande » ; aucun changement de comportement de cette fiche.
