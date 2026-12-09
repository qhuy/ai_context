---
id: aic-review-application-skill
scope: core
title: Revue applicative métier modulaire
status: done
depends_on:
  - core/aic-surface-canonical
  - workflow/intentional-skills
touches:
  - .ai/review/**
  - template/.ai/review/**
  - .agents/skills/aic-review/**
  - .claude/skills/aic-review/**
  - template/.agents/skills/aic-review/**
  - template/.claude/skills/aic-review/**
touches_shared:
  - README_AI_CONTEXT.md
  - tests/smoke-test.sh
product: {}
keywords:
  - verdict go avec réserves ou blocked
  - remarque sans preuve exploitable rejetée
  - non vérifiable depuis la doc feature
  - route vers feature-audit.md
  - jamais déclenché par le hook Stop
  - modules technologiques C# React Python
  - sévérité blocker major minor note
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
  phase: done
  step: "contrat review applicative, modules, wrappers, routage feature-audit et module smells agnostique avec restitution par axes alignés ; réouverture puis re-clôture du 2026-09-22 documentées dans le worklog"
  blockers: []
  resume_hint: "aucune action core immédiate ; l'intégration stricte dans aic-ship/feature-done reste portée par le HANDOFF workflow/intentional-skills"
  updated: 2026-09-22
type: feature
---

# Revue applicative métier modulaire

## Résumé

Enrichir `aic-review` pour produire une revue applicative claire, priorisée et
vérifiable sur des applications métier. La revue doit s'appuyer sur les fiches
feature associées au développement et charger uniquement les exigences utiles :
socle commun, métier/fonctionnel, documentation et modules technologiques.

## Objectif

Éviter les revues génériques qui empilent des "best practices" non vérifiables.
Chaque finding doit être prouvé et relié à un impact métier, fonctionnel ou
technique concret. Le skill doit aider à décider si un delta est acceptable
avant commit, review ou PR, sans devenir un audit applicatif universel.

## Périmètre

### Inclus

- Garder `aic-review` comme entrée publique canonique.
- Ajouter un mode de revue applicative modulaire derrière `aic-review`.
- Créer les modules de revue nécessaires sous une surface dédiée pendant
  l'implémentation, par exemple `.ai/review/**` et son équivalent template.
- Synchroniser les wrappers Claude et Codex pour qu'ils délèguent au même
  contrat `.ai/review/application-review.md`.
- Définir un contrat strict de finding : sévérité, preuve, impact, correction
  attendue et validation.
- Charger les exigences depuis des modules courts et ciblés.
- Relier la revue fonctionnelle aux fiches `.docs/features/**` associées au
  delta.
- Couvrir les axes métier, fonctionnel, technique, sécurité, performance,
  tests et documentation.
- Fournir les modules technologiques v1 : C#, React et Python.

### Hors périmètre

- Créer une nouvelle commande publique concurrente à `aic-review`.
- Remplacer la quality gate ou les scripts de vérification existants.
- Faire un audit sécurité complet ou un benchmark de performance exhaustif.
- Couvrir toutes les technologies dès la première version.
- Déduire des règles métier absentes de la documentation feature.

### Granularité / nommage

Cette fiche couvre l'évolution du comportement de revue applicative de
`aic-review`. Les modules technologiques futurs peuvent être ajoutés sous le
même contrat tant qu'ils ne changent pas l'objectif, le DONE ou la validation.

## Invariants

- `.ai/` reste la source unique du contexte agentique.
- `aic-review` reste l'entrée utilisateur publique pour la revue.
- Les wrappers Claude et Codex doivent rester minces et alignés.
- La revue doit charger le moins de contexte possible.
- Une remarque de review sans preuve exploitable n'est pas un finding.
- La revue fonctionnelle s'appuie sur les fiches feature disponibles ; si la
  documentation ne permet pas de vérifier un comportement, le skill doit le
  signaler explicitement comme non vérifiable.
- Les exigences technologiques restent dans des fichiers dédiés pour éviter un
  workflow monolithique.

## Décisions

- Préférer une capacité modulaire branchée sur `aic-review` plutôt qu'un nouveau
  skill public.
- Structurer les règles en modules :
  - socle commun ;
  - métier/fonctionnel ;
  - documentation ;
  - technologies.
- Limiter les modules technologiques initiaux à C#, React et Python.
- Ne produire que des findings priorisés ; les conseils secondaires doivent
  rester courts et clairement séparés.
- Ne pas déclencher cette revue depuis le hook `Stop`, car elle est qualitative
  et peut produire des arbitrages.

## Comportement attendu

Quand un utilisateur demande une revue applicative, `aic-review` inspecte le
delta ciblé, identifie les fiches feature concernées, détecte les technologies
touchées et charge seulement les modules nécessaires. La sortie doit permettre
de comprendre rapidement le risque principal, les corrections requises et les
checks à lancer.

Si une fiche feature est absente, obsolète ou insuffisante pour vérifier le
fonctionnel, la revue doit le dire au lieu d'inventer une règle métier.

Déclenchement recommandé :

- manuel quand l'utilisateur demande une review ;
- autonome quand un delta applicatif passe vers `review` ou touche une surface
  risquée ;
- attendu par `aic-ship` avant un verdict `GO` sur un changement applicatif non
  trivial ;
- vérifié comme evidence à la clôture de feature, sans refaire une revue
  complète dans `feature-done`.

## Contrats

- Contrat de finding :
  - sévérité : `blocker`, `major`, `minor` ou `note` ;
  - preuve : fichier et ligne quand disponible ;
  - impact : conséquence métier, fonctionnelle, technique, sécurité,
    performance ou maintenance ;
  - correction attendue : changement concret attendu ;
  - validation : test, check, doc ou inspection nécessaire ;
  - un constat issu du module smells (`.ai/review/smells.md`) est plafonné
    `minor`/`note` ; si un standard documenté du projet est violé, le constat
    quitte le module smells et redevient un constat de standard à sévérité
    libre.
- Contrat de synthèse :
  - risque principal ;
  - findings bloquants ;
  - findings importants ;
  - incertitudes fonctionnelles ;
  - dette ou remarques secondaires ;
  - checks recommandés ;
  - décision `go`, `go avec réserves` ou `blocked` ;
  - restitution en deux axes non reclassables : `Métier` (constats issus de
    `business.md`) et `Standards` (constats issus de `common.md`,
    `documentation.md`, `tech/*` et `smells.md`) ; l'axe est celui du module
    qui a produit le constat et chaque constat n'a qu'un seul module d'origine
    (conformité à la fiche → `Métier`, risque technique transversal →
    `Standards`, sans doublon) ; un axe sans constat est omis ; **une seule**
    décision globale, calculée sur l'union des deux axes.
- Contrat fonctionnel :
  - comparer le delta avec `Objectif`, `Périmètre`, `Invariants`,
    `Comportement attendu`, `Contrats` et `Validation` des fiches feature ;
  - signaler explicitement `non vérifiable depuis la doc feature` quand la
    preuve manque ;
  - ne pas transformer une hypothèse métier en finding certain.
- Contrat de chargement :
  - charger le socle commun pour toute revue applicative ;
  - charger le module smells (`.ai/review/smells.md`), agnostique au langage,
    systématiquement, comme le socle commun ;
  - charger métier/fonctionnel seulement si une feature ou un comportement
    utilisateur est touché ;
  - charger documentation seulement si contrat, règle métier, migration,
    configuration, API ou exploitation changent ;
  - charger uniquement les modules techno correspondant aux fichiers modifiés.
- Contrat de compatibilité agent :
  - `.agents/skills/aic-review/**` et `.claude/skills/aic-review/**` délèguent
    au même contrat `.ai/review/application-review.md` ;
  - si la review révèle rétro-doc, code orphelin ou resync de fiche, les
    wrappers lisent `.ai/workflows/feature-audit.md` pour router la suite sans
    écrire depuis `aic-review` ;
  - les templates rendent les mêmes fichiers sous `template/.ai/review/**`,
    `template/.agents/**` et `template/.claude/**`.

## Validation

- Revue sur un delta sans fiche feature : la sortie marque les éléments
  fonctionnels non vérifiables.
- Revue sur un delta avec fiche feature : les findings fonctionnels citent les
  sections pertinentes de la fiche.
- Revue multi-techno : seuls les modules des technologies touchées sont pris en
  compte.
- Les findings respectent le contrat sévérité, preuve, impact, correction et
  validation.
- Les recommandations "best practices" génériques sans preuve sont absentes de
  la section findings.
- Le module `.ai/review/smells.md` est chargé systématiquement (≤ 30 lignes) ;
  ses constats restent plafonnés `minor`/`note` sauf standard documenté violé.
- La restitution sépare les axes `Métier` et `Standards` sans jamais reclasser
  un constat d'un axe vers l'autre, omet tout axe vide et ne produit qu'une
  seule décision globale.
- Checks attendus :
  - `bash .ai/scripts/check-features.sh`
  - `bash .ai/scripts/check-feature-docs.sh core/aic-review-application-skill`
  - `bash .ai/scripts/check-feature-coverage.sh`
  - `bash .ai/scripts/measure-context-size.sh`
  - smoke test si la surface template est modifiée.
  - `bash .ai/scripts/check-dogfood-drift.sh` pour les miroirs
    `template/.ai/review/**` (`smells.md`, `application-review.md`) ;
    `check-runtime-template-mirror.sh` ne couvre que `.ai/scripts` et
    `.ai/workflows`, donc seulement la paire `adverse-review.sh`.

## Risques

- Trop de règles peuvent rendre la sortie verbeuse et peu actionnable.
- Une détection technologique trop large peut charger trop de contexte.
- La revue fonctionnelle peut sur-interpréter une fiche feature incomplète.
- Les modules C#, React et Python peuvent eux-mêmes grossir s'ils ne restent pas
  centrés sur les risques observables dans un delta.
- L'intégration stricte dans `aic-ship` et `feature-done` touche le scope
  `workflow`; elle doit être traitée par HANDOFF ou chantier dédié pour éviter
  une feature cross-scope implicite.

## Cross-refs

- `core/aic-surface-canonical` : conserve `aic-review` dans la surface publique
  canonique et évite d'ajouter une commande concurrente.
- `workflow/intentional-skills` : porte la surface intentionnelle Claude/Codex
  existante que les wrappers `aic-review` doivent préserver.
- HANDOFF vers `workflow/intentional-skills` : intégrer formellement l'evidence
  de revue applicative dans `aic-ship` et `feature-done` si le déclenchement doit
  devenir bloquant.

## Historique / décisions

- 2026-12-09 (traversée par `workflow/agent-behavior`, retour de Huy sur les corrections empilées) : l'étape 9 du skill `aic-review` (quatre copies) renvoie l'auteur à « Corriger un défaut » de `.ai/agent/posture.md` avant de corriger un constat endossé — la « correction attendue » du relecteur est une piste, et une « famille récurrente » déclenche le seuil de recul. Les consignes du relecteur, le verdict et la preuve de revue ne changent pas.
- 2026-09-22 (frame `2026-09-22-revue-smells-axes`) : ajout du module
  agnostique `.ai/review/smells.md` (12 smells de Fowler, sévérité plafonnée
  `minor`/`note`, standard documenté prioritaire), chargé systématiquement
  comme `common.md`. La restitution sépare désormais les constats en deux axes
  non reclassables, `Métier` (`business.md`) et `Standards` (`common.md`,
  `documentation.md`, `tech/*`, `smells.md`), un axe vide étant omis et une
  seule décision globale restant produite. Contrat de chargement et contrat de
  synthèse mis à jour en conséquence ; aucun wrapper `aic-review` modifié.
  Fiche rouverte puis re-clôturée dans le même lot (`feature-done.md`
  § NON-NEGOTIABLE : worklog scellé ⇒ réouverture documentée), evidence des
  gates et de la revue adverse Codex consignée dans le worklog ; un constat n'a
  qu'un seul module d'origine (conformité à la fiche → `Métier`).
- 2026-09-07 — HANDOFF depuis `workflow/agent-behavior` : la restitution de revue devient adaptative, sans rubriques vides ni récap répété. Le contrat de chaque constat (preuve, impact, correction, validation) et les critères de verdict restent inchangés.
- 2026-06-10 : décision de cadrer une revue applicative métier modulaire plutôt
  qu'un skill de code review fourre-tout.
- 2026-06-10 : ajout du contrat `.ai/review/application-review.md`, des modules
  commun/métier/documentation/C#/React/Python et des wrappers `aic-review`
  Claude/Codex alignés.
- 2026-07-03 : clôture DONE du livrable core après validation de la route
  `aic.sh review`, de la parité runtime/template, du dogfood drift et des tests
  `review-delta` ciblés. L'intégration bloquante dans `aic-ship` /
  `feature-done` reste un HANDOFF workflow séparé.
- 2026-07-03 : reprise du HANDOFF `workflow/feature-audit`. Les wrappers
  `aic-review` chargent désormais `.ai/workflows/feature-audit.md` en lecture
  seule quand la review détecte rétro-doc, code orphelin ou resync de fiche.
- 2026-09-15 : `core/aic-review-adverse-ai` ajoute une section « Reviewer
  adverse » au contrat `.ai/review/application-review.md` et une étape aux
  quatre wrappers : la revue est demandée à l'IA opposée, avec repli annoncé.
  Le contrat de constat, les critères de verdict, le déclenchement et la
  lecture seule sont inchangés — seul le porteur de la revue change.
- 2026-08-07 (chantier restitution, pilot `2026-08-07-retour-ux-restitution`,
  lot 1) : `aic-review` charge `.ai/agent/response-style.md` à l'étape 3 — la
  restitution de la revue suit le contrat de restitution (synthèse d'abord,
  constats sourcés, clôture nette). Appliqué aux 4 surfaces review ; le contrat
  est porté par `workflow/agent-behavior`.
- 2026-10-04 (traversée par `quality/review-evidence-gate`) : l'étape « reviewer adverse » du workflow `aic-review` (4 surfaces) indique où déposer la revue (`--out=<docs_root>/features/<scope>/<id>/review/…`) et la section « Déclenchement autonome » dit que `aic-ship` refuse `GO` sans preuve pour l'empreinte courante. Solde le HANDOFF « intégrer l'evidence de revue dans `aic-ship` et `feature-done` ». Ligne dans la fiche, worklog scellé.
- 2026-10-17 (lot C0, reprise par Claude du travail Codex) : revue applicative et compétence `aic-review` : sur toute ligne `ok` ou `fallback`, signaler `integrite=modifiee` ou `inconnue` et vérifier le dépôt avant d'agir ; un repli ne vaut pas revue.
- 2026-11-07 (traversée par `core/aic-review-adverse-ai`, fusion de la revue de vérification) : la section « Reviewer adverse » de la revue applicative et l'étape 9 du workflow `aic-review` (4 surfaces) documentent `--previous=<preuve>` et rappellent la boucle bornée (une revue, une ronde, arrêt humain au second `blocked`) ; contrat de cette fiche inchangé.
- 2026-11-24 (traversée par `workflow/aic-dev-chantier-autonome`, lot 5) : la « Boucle bornée » de la revue applicative (et son gabarit) gagne une exception, option de chantier autonome active seulement (`AI_CONTEXT_DEV_UNATTENDED=1`) : boucle sans plafond et sortie « non abouti », décrites dans `dev-annexe.md`. Option éteinte, la règle « une revue, au plus une ronde » est inchangée.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 1) : modules `review/business.md` et `review/documentation.md` (et miroirs) : une règle métier recopiée alors qu'une référence existe, ou modifiée sans `knowledge_proposes`, est un constat ; renvoi vers `.ai/workflows/business-knowledge.md`.
