---
id: doc-freshness
scope: quality
title: Fraicheur documentaire des features
status: active
depends_on: []
touches:
  - .ai/scripts/check-feature-freshness.sh
  - .ai/scripts/check-commit-features.sh
  - tests/unit/test-check-feature-freshness.sh
  - tests/unit/test-freshness-primary-coverer.sh
  - tests/unit/test-freshness-shared-policy.sh
  - tests/unit/test-freshness-unsupported-pattern-warning.sh
  - tests/unit/test-freshness-large-staged-list.sh
  - tests/unit/test-review-delta-shared.sh
  - .ai/quality/QUALITY_GATE.md
  - .github/workflows/ai-context-check.yml
  - template/.ai/scripts/check-feature-freshness.sh.jinja
  - template/.ai/scripts/check-commit-features.sh.jinja
  - template/.ai/quality/QUALITY_GATE.md.jinja
  - template/.github/workflows/ai-context-check.yml.jinja
progress:
  phase: review
  step: "complément A1 : avertissements par co-propriétaire, politique primary/all et reprise en livraison ; validation et limite d'écriture de la copie Codex consignées au worklog"
  blockers: []
  resume_hint: "relire le complément A1 (rapport a1-complement-validation.md), puis décider de la clôture de la fiche"
  updated: 2026-12-26
type: feature
keywords:
  - coverer primaire par spécificité de touches
  - égalité de rang entre plusieurs ex-aequo
  - touches_shared jamais bloquant au commit
  - hook commit-msg après Conventional Commits
  - crash silencieux sur un gros commit dogfood
  - bash 3.2 macOS Abort trap Bus error gros commit descripteurs de fichiers
  - substitution de processus dans une boucle par fichier
  - pattern glob non supporté visible sur stderr
  - mode worktree sans écrire l'index
  - sévérité graduée warn puis strict
---

# Fraicheur documentaire des features

## Résumé

Filet de sécurité qui empêche de committer une évolution de comportement couverte par une feature sans toucher sa fiche ou son worklog. Bloque en local au commit et signale en CI les fiches plus anciennes que le code qu'elles couvrent.

## Objectif

Garantir qu'une evolution de comportement couverte par une feature ne puisse pas etre committee sans trace documentaire explicite.

## Périmètre

### Inclus

- Le contrôle staged au commit local (`check-feature-freshness.sh --staged --strict`) appelé par le hook `commit-msg`.
- Le rapport de fraîcheur en CI / quality gate (modes `--warn` et `--strict` sur l'historique Git).
- La résolution des features candidates via `touches:` (bloquant) et `touches_shared:` (reporting/review seulement).
- Le filet sémantique côté fiche via `check-feature-docs.sh` : sections noyau, modules conditionnels `doc.requires.*`, warnings par défaut et strict avant DONE.

### Hors périmètre

- La validation structurelle du mesh (portée par `check-features.sh`) : ici on couvre la maintenance sémantique, pas la cohérence des liens.
- Le contenu rédactionnel des fiches : le check vérifie la présence/fraîcheur, pas la justesse du texte.
- L'enforcement réseau : le contrôle bloquant local repose sur les git hooks (contournables via `--no-verify`), rattrapé par la CI.

## Invariants

- Le contrôle bloquant reste fondé sur `touches:` uniquement ; `touches_shared:` ne déclenche jamais l'obligation de fiche/worklog staged.
- Un fichier couvert par une fiche unique exige sa fiche/worklog, même avec un glob. Sans trace de cette fiche, les modes staged, worktree et diff bloquent.
- Seul le rang direct le plus précis compte. En cas d’égalité exacte ou dossier, une fiche/worklog de ce rang suffit par fichier ; une fiche moins précise ou liée par `touches_shared` ne suffit pas. Sans document primaire, toutes les candidates du rang apparaissent dans le refus.
- Cette règle est le défaut `freshness.shared_exact_policy: primary`. Chaque
  autre fiche du rang non tracée est signalée par fichier, sans bloquer même en
  `--strict`, avec une consigne humaine et la ligne stderr stable
  `CO-OWNER-UNTRACED: <fichier> <scope/id>`. Si toutes sont tracées, aucun
  avertissement n'est émis. `all` exige toutes les fiches ex æquo exactes ou
  dossiers. Une clé déclarée mais illisible est une erreur, même sans delta.
- Plusieurs globs strictement ex æquo sans propriétaire plus précis restent non bloquants, comme avant ce lot.
- Le hook `commit-msg` appelle le mode staged strict **après** la validation Conventional Commits, jamais avant.
- La quality gate `QUALITY_GATE.md` reste bloquante avant DONE sans imposer son chargement initial (cohérence Pack A lean).

## Comportement attendu

- En commit local, les changements stages sur des fichiers couverts par `touches:` doivent etre accompagnes d'une modification de la fiche feature ou de son worklog.
- En CI / quality gate, un rapport signale les features dont le code couvert est plus recent que la fiche ou le worklog.
- Le controle bloquant reste base sur `touches:`. `touches_shared:` sert au reporting/review et ne déclenche pas l'obligation de fiche/worklog staged.

## Contrats

- Script expose : `.ai/scripts/check-feature-freshness.sh`.
- Codes de retour : 0 conforme ; 1 fiche incomplète, réglage invalide ou dépendance absente ; 2 mauvais usage ; 3 panne
  en cours de contrôle, sans verdict. Un appelant qui bloque sur tout code non nul n'a rien à changer.
- Modes :
  - `--staged --strict` bloque si un fichier stage matche une feature sans doc/worklog stage.
  - `--warn` rapporte les features potentiellement stale sans bloquer.
  - `--strict` bloque sur les features stale detectees dans l'historique Git.
- Le hook `commit-msg` appelle le mode staged strict apres validation Conventional Commits.
- `freshness_shared_exact_policy [racine]` dans `_lib.sh` réutilise
  `project_config_has` et `project_config_scalar` : configuration projet avant
  configuration de base, défaut `primary` seulement si la clé est absente.
- Lecture du réglage en échec : si la lecture de `freshness.shared_exact_policy`
  échoue (fichier de configuration présent mais illisible), une erreur nomme le
  réglage et le contrôle de fraîcheur s'arrête en code 1, dans tous ses modes ;
  jamais de repli sur `primary`.
- Les avertissements de co-propriété sont identiques dans les contrôles staged,
  worktree, base/head et fiches hors VCS. Le rapport historique par dates reste
  indépendant de cette politique. Les consommateurs capturent stdout et stderr
  sans perdre le code de retour du contrôle.
- La restitution d'`aic-ship` et la PR d'`aic-dev` copient les lignes du dernier
  delta contrôlé sous « Fiches co-propriétaires non tracées, à confirmer ».
  Sans ligne, aucune rubrique ni mention vide. Le signal n'impose pas de refus
  de livraison. Limite d'installation de ce lot : copie `.agents` en lecture
  seule dans l'environnement d'exécution, patch livré avec le rapport.

## Décisions

- **Complément A1, 2026-10-05** : conserver le déblocage avec `primary` tout en
  rendant visibles les autres comportements propriétaires ; `all` restitue
  l'ancienne obligation sur tous les ex æquo exacts ou dossiers. Propriétaire
  unique et globs multiples inchangés. La migration explique le choix client.
- Réutilisation : recherche `features-search.sh 'doc freshness'`, propriétaires
  de `_lib.sh`, lecture de `project_config_has`, `project_config_scalar`,
  `debate_max_iterations`, `blocking_coverers` et `staged_has_doc_for_feature`.
  **Étendre** le helper de fraîcheur et **réutiliser** les primitives de
  configuration sous `.ai/scripts` ; distribuer leurs miroirs, sans registre
  supplémentaire. Le script d'export ne construit pas la description de PR.
- **HANDOFF autorisé par la demande** : scope primaire `quality/doc-freshness` ;
  traversée `core` limitée au lecteur de politique dans `_lib.sh` et son miroir,
  traversée `workflow` limitée aux copies d'`aic-ship`, à l'étape 7 d'`aic-dev`,
  à leur test de contrat et à leurs fiches/worklogs. Aucun commit ni push.

- Contrôle bloquant restreint à `touches:` ; `touches_shared:` n'alimente que reporting/review pour réduire le bruit sur les fichiers transverses (`tests/smoke-test.sh`, CHANGELOG, états projet).
- Pré-calcul des fiches/worklogs stages au lieu de rescanner tous les fichiers stages par feature candidate : évite un crash local silencieux sur les gros commits dogfood.
- `check-feature-docs.sh` complète `check-feature-freshness.sh` : la fraîcheur garantit qu'on touche la doc, le docs check garantit que la fiche reste structurée.
- Sévérité graduée : `--warn` par défaut (ne casse pas le legacy), `--strict` avant DONE et en CI bloquante.
- **Trace par fichier partagé, au rang primaire** : la recherche de précision reste inchangée ; `blocking_coverers` reçoit les documents du delta et cesse de réclamer les autres ex æquo dès qu’un primaire est documenté. Le propriétaire unique reste obligatoire. Les modes staged, worktree, diff et les fiches hors VCS appliquent le même helper.
- Recherche de réutilisation : `features-search.sh freshness`, `features-for-path.sh .ai/scripts/check-feature-freshness.sh`, lecture de `_score_touch_pattern`, `features_matching_path_ranked`, `staged_has_doc_for_feature` et du contrat des capacités. **Étendre** `blocking_coverers` sous la racine canonique `.ai/scripts` ; aucune nouvelle capacité ni nouveau registre. Le miroir distribue la même implémentation.
- Les données seules sont insuffisantes : les capacités `aic-shell/feature-frontmatter-scalar` et `aic-shell/repo-code-presence` sont des propriétaires légitimes de portions de `_lib.sh` ; `check-utility-capabilities.sh` exige leur fichier d’implémentation en `touches`. Les métadonnées ne désignent pas de fonction ou de portion du fichier. Reclasser l’une comme simple consommatrice serait inexact ; extraire les implémentations élargirait le lot. Le diagnostic avant toute édition et le rejeu sont conservés dans [le rapport du lot](doc-freshness/aic-dev-allege-diagnostic.md).

## Validation

- `tests/unit/test-freshness-shared-policy.sh` vérifie le signal par fichier et
  par fiche (plusieurs propriétaires, chemin avec espace), les quatre modes,
  les dossiers, l'absence de signal quand tous sont tracés, `all`, la priorité
  de configuration, les erreurs et le propriétaire unique exact ou glob.
- `tests/unit/test-freshness-primary-coverer.sh` rétablit l'assertion « une sur
  deux bloque » sous `all`. `test-aic-dev-workflow-contract.sh` contrôle la
  reprise littérale du signal et l'absence de rubrique vide dans les livrables.
- Lecture du réglage en échec : `tests/unit/test-freshness-shared-policy.sh`
  rend illisible chacun des deux fichiers de configuration et exige, dans les
  modes staged, worktree et base, le code 1 et l'erreur qui nomme le réglage.

- `tests/unit/test-check-feature-freshness.sh` couvre le staged strict, le multi-feature et la non-régression du crash gros commit.
- `tests/unit/test-review-delta-shared.sh` vérifie que `touches_shared:` reste non bloquant pour la fraîcheur staged.
- `tests/unit/test-freshness-primary-coverer.sh` verrouille le contrat (a') : exact-primaire documenté passe, 0 doc bloque, tie exact/dossier 1/N passe, tie 0/N bloque, doc secondaire seule bloque, dispatcher reclassé → owner seul, `--worktree` idem `--staged` sans écrire l'index.
- `tests/unit/test-freshness-unsupported-pattern-warning.sh` verrouille que `blocking_coverers()` ne strippe plus le warning matcher (`2>/dev/null`) : un `touches:` avec pattern non supporté (ex. classe glob contenant `/`) reste visible sur stderr au lieu d'être avalé silencieusement.
- Au commit local : `check-feature-freshness.sh --staged --strict` via le hook `commit-msg` (un fichier couvert sans doc/worklog stage bloque).
- En CI : `check-feature-freshness.sh --warn` puis `--strict` selon le contexte ; `check-feature-docs.sh` en warning sur les projets legacy.
- Clôture 2026-07-03 : `test-check-feature-freshness`, `test-freshness-primary-coverer`, `test-review-delta-shared`, `test-stop-turn-doc-gate` et `test-check-commit-features-relevance` PASS ; `check-feature-freshness.sh --warn` OK avec un warning historique non bloquant sur `workflow/claude-skills`.

## Cross-refs

Aucune dependance de feature declaree.

## Historique / décisions

- 2026-12-21 (le lot de la règle de fraîcheur, porté par quality) : une configuration illisible ne fait plus retomber `freshness_shared_exact_policy` sur `primary` ; règle dans Contrats et Validation. Passage de relais confirmé par l'utilisateur :

  ```
  HANDOFF
    from_scope: quality
    to_scope: core, workflow
    status: prêt
    files_touched: [.ai/scripts/_lib.sh, template/.ai/scripts/_lib.sh.jinja]
    pending: []
    risks: [accord limité au lot de la règle de fraîcheur : la fonction freshness_shared_exact_policy, son miroir et les traces que la fraîcheur stricte exige chez core et workflow]
  ```

  Échange cité, abrégé par le pilote (les « […] » sont ses coupes). Message du pilote, 2026-12-21, 13 h 28 :

  > **Enjeu.** Le contrôle de fraîcheur des fiches a un réglage : un projet peut exiger une trace chez tous les propriétaires d'un fichier, au lieu du seul propriétaire principal. J'ai mesuré ce qui se passe quand le fichier de configuration est présent mais illisible : […] Un projet qui a choisi la règle stricte retombe donc sur la règle souple. Une ligne d'erreur s'affiche, mais le contrôle continue et passe.
  >
  > **Pourquoi je te le demande.** La correction tient en quelques lignes dans la bibliothèque commune, que des fiches des périmètres core, quality et workflow déclarent. Le contrat et les tests sont dans le périmètre quality. Le lot serait porté par quality, avec des traces dans core et workflow.
  >
  > Option « Confirmer le passage de relais » : « Je lance ce lot après la livraison de celui des mentions, pas avant ». Option « Laisser au suivi » : « Le défaut reste inscrit au registre, avec ma mesure. Rien ne se lance. »
  >
  > Sources : mesure faite par moi dans un dossier d'essai jetable, sur la fonction `freshness_shared_exact_policy` (`.ai/scripts/_lib.sh:2279-2292`) ; […] `.ai/scripts/check-feature-freshness.sh:70` (seul appelant, s'arrête sur un échec) ; `features-for-path.sh` sur les deux tests de cette règle (fiche `quality/doc-freshness`).

  Question du pilote, répétée à 13 h 39 : « confirmes-tu le passage de relais du périmètre quality vers core et workflow pour le lot de la règle de fraîcheur, ou préfères-tu le laisser au suivi ? » Réponse de l'utilisateur, 13 h 59 : « Oui, je confirme ».

  Décision du pilote, hors de cet échange, dans le périmètre porteur (quality) : `tests/unit/test-check-delivery-barrier.sh` est adapté, car au commit la fraîcheur refuse maintenant avant la barrière quand le fichier du projet est illisible ; aucune assertion ne disparaît sans remplaçante.

- 2026-11-02 : correction du plantage du bash 3.2 de macOS sur un gros commit (constat : ~819 fichiers indexés, hook `commit-msg`, « Abort trap: 6 »). Cause : dans une fonction, `done < <(cmd)` garde son tube ouvert jusqu'au retour de la fonction ; `run_staged_check` en ouvrait un par fichier. Les boucles par fichier capturent maintenant la sortie puis la lisent par here-string. Sous la limite macOS par défaut (256 descripteurs), l'ancien code affichait « cannot duplicate fd » puis un faux « ✅ OK » sans contrôler la fin de liste. Test : `tests/unit/test-freshness-large-staged-list.sh`. Détail au worklog.
- 2026-10-05 : lot A1 de la mission aic-dev. Tests rouges avant le changement, puis verts ; une trace parmi les ex æquo exacts ou dossiers suffit par fichier. Propriétaire unique, glob unique, rang secondaire et warnings du matcher inchangés. Rejeu historique : minimum de worklogs exigés 8 → 5 (PR 10), 12 → 7 (PR 11), 8 → 5 (PR 12), sans changer les métadonnées des fiches.

- 2026-09-11 (Réouverture, constat remonté par un mainteneur consommateur `fxp.accesscontrol`, overlay v1.3.3) : un commit `feat:` touchant deux agrégats partagés (`TicketsServiceCollectionExtensions.cs`, `AdminPlatformEndpointExtensions.cs`) a été refusé avec dix-sept fiches sans rapport listées comme non documentées, du seul fait que ces fichiers n'avaient **aucun** coverer exact — le rang de spécificité maximal devenait alors celui des globs larges, rendant tous les globs ex-aequo et bloquants d'un coup. Le commentaire de `blocking_coverers` annonçait ces globs « advisory, NON bloquants » sans cette réserve : corrigé, avec renvoi vers le contournement (revendiquer le fichier en `touches:` exact). Le message d'erreur `--strict` (`run_staged_check`) ne nommait aucun remède : il liste désormais les deux options (documenter une des fiches candidates, ou revendiquer le fichier en `touches:` exact si aucune ne couvre). Constat vérifié : `touches_shared` exempte la fiche qui le déclare mais ne dégrade pas le rang des autres coverers, donc il n'aide pas ce cas. `tests/unit/test-freshness-primary-coverer.sh` et `test-check-feature-freshness.sh` PASS (changement additif, aucune assertion de comportement modifiée). Le comportement en cascade lui-même (faut-il exclure les globs larges seuls du rang bloquant, ou introduire un agrégat partagé projet) reste un arbitrage ouvert, non tranché dans ce lot ; de même pour la portée du `check-feature-freshness.sh --staged --strict` final de `check-commit-features.sh`, inconditionnel pour tous les types de commit alors que le hook pre-commit lui-même est non bloquant.
- 2026-09-11 (arbitrage tranché) : piste A retenue — un glob (tier 1) reste advisory même seul, si aucun coverer tier ≥2 (exact ou dossier) n'existe pour le fichier ; `blocking_coverers` n'émet plus rien quand le rang max atteint est tier 1. Compromis assumé : un fichier significatif couvert seulement par un glob large ne bloque plus jamais rien tant qu'aucune fiche ne le revendique plus précisément — accepté comme prolongement du `--warn` déjà en vigueur pour ces cas. Nouveau scénario de régression dans `test-freshness-primary-coverer.sh` (deux globs sans coverer exact, 0 doc → PASS), vérifié discriminant contre l'ancien comportement (`git show 600a419:...` bloque, le nouveau passe). Piste B (agrégat partagé projet) et C (statu quo) écartées ; `resume_hint` documente le signal de réouverture si A s'avère trop permissif en usage réel.
- 2026-09-11 (correction post-implémentation, même jour) : **la piste A ci-dessus était trop large.** `tests/unit/test-stop-turn-doc-gate.sh` (cas `core/sample`, une seule fiche, `touches: [src/**]`, 0 doc) a viré rouge au smoke test complet — un fichier couvert par UNE SEULE fiche via glob doit bloquer (moat), ce que « rang max = tier 1 → rien ne bloque » désarmait pour tout owner glob unique, pas seulement pour le vrai cas de cascade (plusieurs fiches ex-aequo). Règle corrigée dans `blocking_coverers` : le rang max tier 1 n'est exempté que s'il y a **au moins 2 coverers ex-aequo à ce rang** (même tier, même prefix_len, même wildcards — ex. deux fiches déclarant littéralement le même glob d'infra partagée) ; un glob seul, sans concurrent, reste bloquant comme avant. Le scénario de régression précédent (`broad-a '[src/**]'` / `broad-b '[src/sub/**]'`, préfixes différents) ne testait en réalité PAS un tie — corrigé en deux scénarios distincts : glob seul → BLOCK (nouveau, garde la régression `core/sample`), globs strictement identiques ex-aequo → PASS. Les deux vérifiés discriminants contre l'ancien script. `test-stop-turn-doc-gate.sh` et toute la suite `check-feature-freshness`/`check-commit-features` re-passées PASS.
- 2026-09-11 (arbitrage clos) : option **A retenue — statu quo.** Le `check-feature-freshness.sh --staged --strict` final de `check-commit-features.sh` reste inconditionnel pour tous les types de commit (`feat:`, `fix:`, `chore:`, `docs:`...), pas seulement `feat:`. Décision du mainteneur, sans restriction par type de commit ni passage en `--warn` pour `chore:`/`docs:` (options B et C écartées). Aucun changement de code : `check-commit-features.sh` (+ miroir) inchangés. Ce point clôt les quatre pistes ouvertes par le retour consommateur `fxp.accesscontrol` du 2026-09-10.
- 2026-09-08 : en appel depuis Stop, la fraîcheur réutilise l'index et le plan
  de matchers fournis au lieu de les reconstruire. Le mode standalone conserve
  sa construction temporaire read-only. Le cleanup retourne toujours 0 et les
  sorties/codes `--staged`, `--worktree` et `--strict` restent inchangés.
- 2026-05-03 : correction d'une regression multi-feature : un fichier couvert par plusieurs fiches exige alors une fiche/worklog stage pour chaque feature candidate (règle remplacée le 2026-10-05 par une trace primaire par fichier). Ajout d'un test unitaire dédié.
- 2026-05-03 : introduction de `touches_shared` comme surface non bloquante pour la fraîcheur staged. Objectif : réduire le bruit sur les fichiers transverses (`tests/smoke-test.sh`, CHANGELOG, états projet) sans perdre la visibilité dans les rapports.
- 2026-05-03 : simplification du controle staged. Le script pre-calcule les fiches/worklogs stages au lieu de rescanner tous les fichiers stages pour chaque feature candidate, ce qui evite un crash local silencieux sur gros commits dogfood.
- 2026-04-29 : creation du filet de securite doc/code freshness pour completer `check-features.sh`, qui valide la structure mais pas la maintenance semantique.
- 2026-05-04 : quality gate reformulée pour ne plus impliquer le chargement initial de `QUALITY_GATE.md`; elle reste bloquante avant DONE, en cohérence avec Pack A lean.
- 2026-05-04 : ajout de `check-feature-docs.sh` pour compléter le filet sémantique côté fiche : sections noyau, modules conditionnels via `doc.requires.*`, warnings par défaut et strict avant DONE.
- 2026-07-03 : DONE documentaire. Les contrats staged/worktree/read-only/provider VCS sont livrés ; les warnings historiques restent volontairement en `--warn` et ne bloquent pas la clôture.
- 2026-08-07 : correction documentaire de `QUALITY_GATE.md` (+ miroir) après la bascule des hooks Codex : le gate Stop est désormais décrit comme généré par défaut quand `codex` est sélectionné, avec opt-out `enable_codex_hooks=false`. Le moteur de fraîcheur et la garantie git/CI ne changent pas.
- 2026-10-04 (traversée par `quality/review-evidence-gate`) : `QUALITY_GATE.md` (+ miroir) ajoute deux lignes à la frontière auto/humain (revue du delta exact, non-régression hors cadrage) et deux items d'evidence ; les contrats de fraîcheur du fichier sont inchangés. Ligne dans la fiche, worklog scellé.
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `.ai/quality/QUALITY_GATE.md` (et miroirs du modèle) reformulés — la consigne ambiguë « Avant DONE » devient trois états de fin de tâche (Lecture terminée, Modification vérifiée, Prêt à livrer) ; contrat propre à cette fiche inchangé.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, correctif des hooks qui dépassent leur délai) : `check-commit-features.sh` et `check-feature-freshness.sh` (+ jinja) réutilisent l'index en cache s'il est frais (le contrôle de commit tenait 6,8 s pour un délai de 5 s) ; règles de fraîcheur inchangées. Contrôles : `test-hook-index-bounded-refresh.sh`, mesure avant/après sur copie de bob-cadrage.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`) : la ligne « Liens vers les règles métier » de `QUALITY_GATE.md` (et miroir) précise qu'avec des dépôts voisins déclarés, un dépôt illisible ou hors liste bloque aussi en mode strict. Aucun contrôle de fraîcheur modifié.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`) : la même ligne de `QUALITY_GATE.md` (et miroir) dit que les chemins des dépôts voisins sont propres au poste (`.ai/neighbors.local`). Aucun contrôle de fraîcheur modifié.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : `check-commit-features.sh` lance, avant le contrôle `feat:`, `knowledge check-links --declaration --staged --created --changed` quand une fiche figure dans le lot (hook Git seulement, jamais pendant une fusion, un cherry-pick, un revert ou un rebase). La fraîcheur n'est pas touchée.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, revue du lot) : le contrôle de déclaration lit la version de travail : une fiche indexée dont la version de travail diffère est refusée ; une erreur du contrôle arrête le commit au lieu de l'autoriser en silence.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : le contrôle de déclaration décide sur le code de retour de `knowledge.sh` (0, 10, 11), jamais sur un texte ; au commit il juge l'index git (fiches du lot et références locales) ; une lecture de l'index qui échoue arrête le commit.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, cinquième passe) : `.ai/scripts/check-commit-features.sh` touché pour le contrôle de déclaration des règles métier (au commit, configuration, fiches et hub du dépôt courant lus dans l'index) ; sans changement du comportement de cette fiche.
- 2026-12-28 (traversée par `quality/review-evidence-gate`) : `check-commit-features.sh`, en hook Claude, note quatre gestes qui contournent la supervision au journal de la barrière ; la fraîcheur et les codes de retour ne changent pas.
