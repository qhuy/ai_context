---
id: vcs-provider-abstraction
scope: core
title: Abstraction VCS Git / TFVC
status: done
type: feature
description: "Decoupler le runtime ai_context de Git pour supporter les projets TFVC/TFS."
depends_on: []
touches:
  - .ai/config.yml
  - .ai/scripts/_vcs.sh
  - .ai/scripts/stop-doc-gate.sh
  - copier.yml
  - template/.ai/config.yml.jinja
  - template/.ai/scripts/_vcs.sh.jinja
  - template/.ai/scripts/stop-doc-gate.sh.jinja
  - template/README_AI_CONTEXT.md.jinja
  - README_AI_CONTEXT.md
  - tests/unit/test-vcs-provider.sh
  - tests/unit/test-build-feature-index-robust.sh
  - tests/unit/test-build-feature-index-fallback-frontmatter.sh
  - tests/unit/test-build-feature-index-contract.sh
  - tests/unit/test-build-feature-index-fallback.sh
  - tests/unit/test-check-commit-features-relevance.sh
  - tests/unit/test-features-for-path-relevance-ranking.sh
  - tests/unit/test-stop-hook-idempotence.sh
  - tests/unit/test-auto-progress-filter.sh
  - tests/unit/test-tfvc-e2e.sh
  - .docs/features/core/vcs-provider-abstraction.md
  - .docs/features/core/vcs-provider-abstraction.worklog.md
touches_shared:
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - .ai/scripts/aic.sh
  - template/.ai/scripts/aic.sh.jinja
  - .ai/scripts/check-commit-features.sh
  - template/.ai/scripts/check-commit-features.sh.jinja
  - tests/**
  - README.md
  - CHANGELOG.md
  - .ai/scripts/check-feature-freshness.sh
  - template/.ai/scripts/check-feature-freshness.sh.jinja
  - .ai/scripts/doctor.sh
  - template/.ai/scripts/doctor.sh.jinja
  - .ai/scripts/pr-report.sh
  - template/.ai/scripts/pr-report.sh.jinja
  - .ai/scripts/review-delta.sh
  - template/.ai/scripts/review-delta.sh.jinja
product: {}
keywords:
  - workspace TFS sans dépôt miroir
  - copier update impossible sans sous-projet git-tracké
  - tf status varie selon la langue
  - pending changes remplacent l'index staged
  - jamais git init dans le workspace
  - AI_CONTEXT_VCS_PROVIDER force le choix
  - overlay coverage ne masque pas vcs.provider global
  - préfixe machine Team Explorer Everywhere
  - tf status fail-closed
  - wrapper tf absent du PATH des hooks
  - credentials interactifs bloquent le test réel
  - détection structurelle du chemin relativisé
external_refs: {}
doc:
  level: full
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: true
    observability: false
progress:
  phase: done
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-08-25 ; rouvrir seulement si un nouveau format TFVC ou provider est demandé."
  updated: "2026-08-25"
---

# Abstraction VCS Git / TFVC

## Résumé

`ai_context` doit rester pleinement compatible Git tout en pouvant fonctionner dans un workspace TFVC/TFS. Le runtime introduit une couche VCS interne pour remplacer les appels Git directs dans les checks quotidiens par des primitives stables.

## Objectif

Permettre a un projet sous TFVC d'utiliser les fiches feature, la freshness documentaire, la review de delta et le doctor sans installer un depot Git miroir uniquement pour satisfaire `ai_context`.

## Périmètre

### Inclus

- Provider `git` par defaut, sans regression du comportement actuel.
- Provider `tfvc` base sur `tf.exe` / `tf`, avec échec explicite si le client ou
  `tf status` est indisponible.
- Detection explicite via configuration ou auto-detection locale.
- Remplacement progressif des appels Git directs dans les scripts runtime qui lisent le delta courant.
- Documentation des limites TFVC, notamment l'absence d'index Git.

### Hors périmètre

- Integration native Azure DevOps Server ou API REST.
- Creation automatique de shelvesets, branches TFS ou workspaces.
- Remplacement complet des hooks Git par des hooks TFS serveur.
- Migration des historiques Git existants.

## Invariants

- Le provider `git` reste le comportement par defaut.
- Les projets existants sans configuration VCS continuent a passer les checks.
- La résolution suit `AI_CONTEXT_VCS_PROVIDER`, puis l'overlay projet seulement
  s'il définit réellement un provider, puis `.ai/config.yml`, puis l'auto-détection.
- En TFVC, `--staged` est traite comme un alias de compatibilite pour les pending changes.
- Un provider TFVC résolu ne transforme jamais une indisponibilité du client ou
  de `tf status` en liste vide : l'appel retourne une erreur diagnostiquée.
- Les scripts doivent rester executables sans dependance lourde additionnelle.

## Décisions

- Introduire `.ai/scripts/_vcs.sh` comme contrat runtime partage.
- Utiliser `AI_CONTEXT_VCS_PROVIDER`, puis `vcs.provider` réellement défini dans
  `.ai/project/config.yml`, puis `.ai/config.yml` avant l'auto-détection.
- Conserver les `.githooks` pour Git et exposer les memes checks en commandes manuelles/CI pour TFVC.
- Accepter le préfixe machine optionnel émis par Team Explorer Everywhere avant
  un chemin local absolu, sans relâcher les rejets serveur/hors workspace.
- Garder `tf` résolu par le `PATH` standard ; documenter l'ajout de
  `~/.local/bin` dans l'environnement des hooks/CI et diagnostiquer son absence.

- 2026-10-17 — insensibilité à la casse des chemins Windows, recherche de réutilisation (`.ai/rules/utility-reuse.md`). Requêtes : `features-search.sh` « chemin Windows casse », « relativiser chemin TFVC » ; code : `rg -n 'nocasematch|_vcs_relativize_path|_vcs_normalize_path' .ai/scripts`. Candidats : `_vcs_normalize_path` et `_vcs_relativize_path` (`.ai/scripts/_vcs.sh`), seuls points de relativisation du fournisseur VCS. Recherche documentaire : `docs-search.sh --json --stage features --term nocasematch` sans résultat utile. Choix : **étendre** `_vcs_relativize_path` lui-même, sans nouvel utilitaire : la comparaison est faite en ligne dans un sous-shell qui borne `nocasematch` ; aucune capacité commune ne compare des chemins sans tenir compte de la casse, et un seul appelant en a besoin.

## Comportement attendu

Un utilisateur Git ne voit pas de changement de commande. Un utilisateur TFVC peut lancer les checks `aic`, freshness et review depuis la racine du workspace ; les fichiers pending changes remplacent le staged index Git. Les sorties TEE `[machine] /chemin` et `[machine] C:\chemin` sont relativisées sous la racine, tandis qu'un échec du client bloque la freshness, `review-delta` et `pr-report` au lieu d'annoncer zéro pending change.

- Relativisation des chemins (`_vcs_relativize_path`, depuis le 2026-10-17) : les séparateurs `\` deviennent `/` et les séparateurs répétés sont réduits, sauf le double séparateur initial d'un chemin réseau UNC (`//serveur/partage/…`). La racine sert de préfixe terminé par un seul séparateur, qu'elle soit saisie avec ou sans séparateur final, réduite à un lecteur (`C:/`) ou à `/`. Lecteurs Windows et chemins UNC : comparaison insensible à la casse ; chemins POSIX : sensible à la casse. Le préfixe se termine par un séparateur, donc `Repo` ne couvre pas `Repo2`. Le suffixe rendu conserve sa casse d'origine ; un chemin hors racine est rendu tel quel (normalisé).

## Contrats

- `vcs_provider` retourne `git`, `tfvc` ou `none`.
- `vcs_root` retourne la racine logique du workspace courant.
- `vcs_pending_paths` liste les fichiers modifies localement, ajoutes, supprimes ou renommes.
- `vcs_pending_paths` retourne un statut non nul et un diagnostic sur stderr si
  le provider TFVC ne peut pas exécuter une variante supportée de `tf status`.
- `vcs_staged_paths` retourne l'index Git pour `git`, et les pending changes pour `tfvc`.
- `vcs_diff_paths BASE HEAD` retourne les chemins changes entre deux refs quand le provider le supporte.
- `vcs_has_staging_area` vaut vrai uniquement pour les providers avec index distinct.

- `_vcs_relativize_path <racine> <chemin>` : chemin relatif à la racine si le chemin est dessous (règles ci-dessus), sinon le chemin normalisé inchangé ; jamais un chemin absolu pour un fichier situé sous la racine.

## Validation

- Tests unitaires du provider Git existant.
- Tests unitaires TFVC via faux binaire `tf` pour parser les pending changes.
- E2E TFVC avec overlay projet sans `vcs`, préfixes machine Unix/Windows,
  plusieurs chemins relatifs exacts et erreurs client/status fail-closed.
- Régression E2E prouvant que freshness, `review-delta` et `pr-report` propagent
  l'échec de `tf status` au lieu de publier un delta vide.
- `check-feature-freshness --staged --strict` continue a passer en Git.
- `check-feature-freshness --worktree --strict` fonctionne via le provider commun.
- `doctor` signale correctement Git, TFVC ou absence de VCS.
- Smoke test complet sans regression.

- `tests/unit/test-vcs-provider.sh` : casse différente sur lecteur Windows, Unicode, `Repo`/`Repo2`, racine terminée par un séparateur, racine de lecteur, chemins UNC (dessous et voisin), chemin POSIX de casse différente laissé absolu ; `test-tfvc-e2e.sh`.

## Droits / accès

Non requis (`doc.requires.auth: false`). Le provider TFVC lit uniquement les metadonnees du workspace local.

## Données

Non requis (`doc.requires.data: false`). Donnees concernees : chemins de fichiers repo-local/workspace-local et configuration `.ai`.

## UX

Non requis (`doc.requires.ux: false`).

## Observabilité

Non requis (`doc.requires.observability: false`). Les indisponibilités TFVC sont
exposées explicitement sur stderr avec une remédiation `PATH`/workspace/auth.

## Déploiement / rollback

- Rollout additif : Git reste le defaut.
- Forcer `AI_CONTEXT_VCS_PROVIDER=git` permet de revenir au comportement Git.
- Si `tf` est installé comme wrapper utilisateur, exposer son répertoire aux
  hooks/CI, par exemple `export PATH="$HOME/.local/bin:$PATH"`.
- Les projets TFVC peuvent commencer par utiliser uniquement `--worktree` / `aic review`.
- Rollback : supprimer le branchement `_vcs.sh` et revenir aux commandes Git directes.

## Risques

- Le format de sortie de `tf status` varie selon versions et langues.
- TFVC ne possede pas d'equivalent exact de l'index Git ; les checks `--staged` doivent documenter cette approximation.
- **`copier update` est impossible dans un workspace TFVC** (Copier exige un sous-projet git-tracké — vérifié : « Updating is only supported in git-tracked subprojects. »). Chemin supporté et testé end-to-end : copie Git jetable **hors** du workspace, update dans la copie, puis `tf checkout` des fichiers du delta et application. Documenté dans `docs/upgrading.md` § « Mettre à jour un workspace TFVC ». Ne jamais `git init` dans le workspace TFVC (risque de check-in accidentel, interférence avec `tf`).
- Les hooks pre-checkin TFS ne sont pas normalises comme les hooks Git locaux.
- **Limite requalifiée (v1.0, 2026-07-24)** : l'ancienne limite « jamais exercé de bout en bout » est **levée pour la partie automatisable**. `tests/unit/test-tfvc-e2e.sh` exerce désormais scaffold Copier réel + faux `tf` sur PATH + `doctor` + `review` + `check-feature-freshness --staged --strict` bloquant ET passant. Ce qui reste hors automatisation : la validation contre le `tf` **réel** de l'organisation — vérifié le 2026-07-24 que le binaire (Team Explorer Everywhere 14.135, locale FR) et un workspace mappé existent sur la machine mainteneur, mais que la collection exige des **credentials interactifs** (« Authentication credentials were not explicitly provided »). Cette étape est donc structurellement une action mainteneur, pas un test CI : ni la CI ni un agent ne peuvent s'authentifier.
- **Risque de locale NEUTRALISÉ (v1.0)** : le format de `tf status` varie selon version et langue, et le client mainteneur est en français. Plutôt que d'énumérer les locales, la détection est devenue **structurelle** : une ligne compte si la valeur après le premier `:` est un chemin absolu qui **se relativise sous la racine du workspace**. Les libellés (`Local item:`, `Élément local :`, …) ne sont plus lus. Cela exclut mécaniquement les chemins serveur (`$/Projet/...`), les valeurs non-chemin (`Change: edit`, `Verrou : aucun`) et tout chemin hors workspace. Vérifié par fixtures EN, FR et faux-positifs, avec confirmation que la version EN-only échouait bien sur le cas FR.
- **Fail-open TEE/macOS NEUTRALISÉ (v1.1.2)** : l'overlay projet n'est
  prioritaire que s'il porte une valeur VCS, le préfixe machine optionnel est
  retiré avant la validation absolue/workspace, et l'échec du client/status se
  propage sans dépendre de `pipefail`. Les chemins serveur, non-chemin et hors
  workspace restent exclus par égalité exacte des fixtures Unix/Windows.

## Cross-refs

Aucune dependance feature declaree.

## Historique / décisions

- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière avant un archivage TFVC) : `_vcs.sh` (et miroir) : un seul `tf status` partagé par les contrôles de la barrière (`AI_CONTEXT_TFVC_STATUS_FILE`) ; `.ai/.barriere.journal` retiré des changements en attente ; correction : sous Git Bash et Cygwin, la racine `/c/…` ou `/cygdrive/c/…` relativise enfin les chemins `C:\…` de `tf status` (auparavant aucun changement vu, fraîcheur ouverte sous Windows), cas ajoutés à `tests/unit/test-vcs-provider.sh`, rouges avant ; `copier.yml` rend le hook et `.ai/.tfignore` pour `tfvc` et `auto` ; README : limites de la barrière sous TFVC.
- 2026-11-17 : `.ai/config.yml` gagne trois clés `context.*` (taille de session, dédup du rappel) ; aucun effet sur l'abstraction du fournisseur VCS.
- 2026-09-22 (HANDOFF core → workflow au strict nécessaire documentaire, lot workflow/auto-worklog « garde scellement », complément post-revue adverse D-H2) : `tests/unit/test-auto-progress-filter.sh` (cas E2E F ajouté : status archived + phase spec → fiche byte-identique, aucun worklog) ; suite verte. Ligne dans la fiche, worklog scellé.
- 2026-08-25 (correctif proposé v1.1.2) : **provider TFVC rendu fail-closed sur
  la sortie TEE réelle.** Un `.ai/project/config.yml` limité à `coverage:`
  masquait jusque-là `vcs.provider: tfvc` dans `.ai/config.yml`; le provider
  retombait en auto-détection puis `none` si le `tf` utilisateur était absent du
  `PATH` des hooks. En parallèle, `[MacBook-Pro-de-Huy] /chemin` n'était pas
  reconnu comme absolu. La précédence est désormais valeur-aware, le préfixe
  machine Unix/Windows est accepté avant les filtres existants, et les erreurs
  client/`tf status` retournent un statut non nul avec diagnostic jusque dans la
  freshness, `review-delta` et `pr-report`. L'E2E compare plusieurs chemins
  relatifs exacts, vérifie les exclusions et interdit le faux message « aucun
  fichier pending » de la freshness stricte.
- 2026-07-24 (v1.0) : **parseur `tf status` rendu locale-agnostique.** Le risque « format variable selon la langue » consigné le matin même n'était pas théorique : le client mainteneur est un TEE 14.135 en **français**, et le parseur ne matchait que des libellés anglais — sur un vrai workspace FR il aurait renvoyé zéro pending change, donc un gate de fraîcheur qui ne bloque jamais (même classe de fail-open que le bug de normalisation corrigé plus tôt, mais déclenché par la locale). Le libellé n'étant pas un contrat fiable, la décision passe au **structurel** : est retenu tout chemin absolu qui se relativise sous la racine du workspace. Bénéfice collatéral : couvre toutes les locales sans les énumérer, et écarte explicitement chemins serveur, valeurs non-chemin et chemins hors workspace. Fixtures EN + FR + faux-positifs dans `test-vcs-provider.sh`, avec vérification que l'implémentation EN-only échoue bien sur le cas FR (sinon le test ne discriminerait rien). Impossible d'observer la sortie FR réelle : la collection exige des credentials interactifs.
- 2026-07-24 (v1.0, chantiers B4+B6 du gel P16) : **E2E TFVC livré et chemin d'upgrade résolu.** TFVC étant le provider principal de l'organisation utilisatrice (arbitrage P6), l'aveu « best-effort, non testé e2e » de `copier.yml` devenait le point faible du gel. B4 : `tests/unit/test-tfvc-e2e.sh` exerce scaffold réel + faux `tf` + la chaîne d'enforcement complète (absence de `.githooks`, `doctor`, `review`, freshness strict bloquant PUIS passant) — pas seulement le parsing. **Ce test a trouvé un vrai fail-open** : `_vcs_normalize_path` collapsait les slashes répétés via une substitution bash qui insérait un backslash littéral (`/a/b//c` → `/a/b\\/c`), donc la relativisation échouait, `vcs_pending_paths` renvoyait un chemin absolu, aucun `touches:` ne matchait, et le gate de fraîcheur **passait au lieu de bloquer**. Corrigé (collapse par `sed`), régression verrouillée dans `test-vcs-provider.sh` avec vérification que le test échoue bien sur le code buggé — au passage un second bug a été corrigé dans le test lui-même (boucle alimentée par un pipe → sous-shell → compteur d'échecs perdu, le test affichait FAIL et sortait 0). B6 : `copier update` refuse un workspace non-git (vérifié) ; le chemin « copie Git jetable hors workspace + `tf checkout` + application » est prouvé end-to-end (`_commit` avancé, code métier préservé, zéro `.rej`, aucun `.git` dans le workspace, checks verts) et documenté dans `docs/upgrading.md`. Profil `tfvc` ajouté à la matrice RELEASE.md §2.
- 2026-07-03 : cadrage valide pour supporter TFVC/TFS via abstraction VCS sans casser Git.
- 2026-07-03 : `_vcs.sh` ajouté et branché sur les scripts de delta/freshness/review/report/doctor/aic/stop-doc-gate ; `copier.yml`, `.ai/config.yml`, README et miroirs template exposent `vcs.provider`. `_lib.sh` garde un fallback Git pour les fixtures historiques qui le copient seul.
- 2026-07-03 : feature clôturée en `done` après tests unitaires provider/build-index/freshness/review/commit guard, `check-dogfood-drift`, `check-features --no-write`, `check-shims` et `tests/smoke-test.sh` complets. Résiduel accepté : parsing TFVC best-effort dépendant de la sortie `tf status`.
- 2026-07-03 : provider `_vcs.sh` ajoute `git`, `tfvc` et `none`; le provider TFVC expose les pending changes comme alias du mode `--staged`.
- 2026-07-07 (P5, assainissement matrice) : requalification honnête plutôt que suppression — `tfvc` reste une option de premier niveau (contrainte non-négociable : ne pas retirer), mais `copier.yml` et `README_AI_CONTEXT.md` (+ miroir) disent désormais explicitement « best-effort, non testé end-to-end » au lieu de laisser croire à une parité de test avec `git`. Aucun changement de comportement runtime.
- 2026-07-24 (release v0.14.0) : `README_AI_CONTEXT.md` (+ miroir template) bascule la reco `copier update` de `--vcs-ref=HEAD` par défaut vers le comportement par défaut de Copier (dernier tag). Édition documentaire seule ; aucun changement du provider VCS.
- 2026-08-07 (remédiation quality gate) : `tests/unit/test-tfvc-e2e.sh`, preuve end-to-end déjà décrite dans cette fiche, est ajouté à `touches:` ; aucun changement du test ni du provider.
- 2026-09-11 (HANDOFF quality → core, fix `quality/doc-freshness` — cascade sans coverer exact) : `check-feature-freshness.sh` (+ miroir) touché uniquement par un commentaire corrigé sur `blocking_coverers` et un message d'erreur `--strict` rendu prescriptif. Aucun changement à l'abstraction VCS ni au provider TFVC/Git ; entrée de fraîcheur au strict nécessaire (tie exact de rang avec `quality/doc-freshness` et `quality/read-only-checks-contract` sur ce fichier).
- 2026-10-17 (phase A, porteur `quality/review-evidence-gate`) : `copier.yml` : le workflow d'avertissement `review-evidence.yml` n'est généré que pour git, le mode intervalle de la preuve de revue n'existant pas en TFVC ; abstraction VCS inchangée.
- 2026-10-17 (lot Q0, porteur `quality/review-evidence-gate`) : tests de cette fiche rendus sûrs — arrêt immédiat si le dossier temporaire ne peut pas être créé, aucune écriture dans le dossier courant ; comportement testé inchangé.
- 2026-10-17 (lot C0, reprise par Claude du travail Codex) : `_vcs.sh` compare les chemins Windows sans tenir compte de la casse (racine `C:\Work\Repo`, chemin `c:\work\repo\…`), y compris en Unicode ; avant, un chemin TFVC de casse différente restait absolu et aucun `touches:` ne le reconnaissait (contrôle de fraîcheur contourné sans bruit). Le slash ajouté protège `Repo` de `Repo2`. Cas couverts par `test-vcs-provider.sh`.
- 2026-10-17 (lot C0, deuxième revue) : une racine terminée par un séparateur (`C:\\Work\\Repo\\`, `/a/b/`) ou une racine de lecteur (`C:\\`) empêchait la relativisation (défaut antérieur au lot) ; comparaison désormais faite sur un préfixe terminé par un seul séparateur, trois cas ajoutés au test.
- 2026-10-17 (lot C0, quatrième revue) : chemins réseau Windows (UNC, `\\Serveur\Partage\…`) conservés lors de la normalisation et comparés sans tenir compte de la casse, avec la même frontière de dossier ; deux cas ajoutés au test.
- 2026-10-17 (lot W0, porteur `workflow/knowledge-publish-search-link`) : `README.md` / `README_AI_CONTEXT.md` (et miroir) — paragraphe sur les commandes de connaissances (publication confinée, connaissances retirées refusées) ; contrat de cette fiche inchangé.
- 2026-10-17 (lot documentation, porteur `quality/review-evidence-gate`) : `README_AI_CONTEXT.md` (et miroir) — l'appel strict de `check-feature-docs.sh` est rattaché à « Modification vérifiée » ou « Prêt à livrer » au lieu de « DONE » ; contrat de cette fiche inchangé.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, correctif des hooks qui dépassent leur délai) : `check-feature-freshness.sh` et `stop-doc-gate.sh` (+ jinja) réutilisent l'index en cache s'il est frais ; abstraction VCS inchangée. Contrôles : `test-hook-index-bounded-refresh.sh`, mesure avant/après sur copie de bob-cadrage.
- 2026-11-26 (HANDOFF workflow → core, porteur `core/feature-index-cache`) : `tests/unit/test-build-feature-index-fallback-frontmatter.sh` gagne la fiche piège `extrefs` (listes sous `external_refs` sans yq) ; aucun changement du fournisseur VCS.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 2) : `.ai/config.yml` (et miroir) gagne une section `knowledge:` commentée et facultative (`neighbor_repos`, `links_strict`) ; aucune clé VCS modifiée.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, sixième ronde) : `.ai/config.yml` (et miroir) — le commentaire de `knowledge.neighbor_repos` précise « une entrée par ligne (seule forme lue ; `{}` pour une table vide) » ; configuration VCS inchangée.
- 2026-11-27 (HANDOFF workflow → core, accord utilisateur, traversée par `workflow/knowledge-rule-copy-campaign`, lot 3) : `.ai/config.yml` (et miroir) documente la clé facultative `knowledge.copies_strict` en commentaire ; aucun effet sur le fournisseur VCS.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : `stop-doc-gate.sh` lit les fichiers ajoutés (états `A` et non suivi) de git pour reconnaître une fiche nouvelle ; aucune fonction n'est ajoutée à `_vcs.sh`, TFVC n'est pas distingué (marqueur du gabarit, comme la règle de conception l'impose).
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, revue du lot) : une erreur du contrôle de déclaration bloque la fin de tour au lieu de l'autoriser en silence (même échappatoire `AIC_DOC_GATE=off`).
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : la fin de tour décide sur le code de retour du contrôle de déclaration (0, 10, 11) ; une lecture de git qui échoue compte comme « une fiche peut figurer » et mène à un contrôle impossible, bloquant.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, quatrième passe) : `.ai/scripts/stop-doc-gate.sh` touché pour le contrôle de déclaration des règles métier (lectures isolées, commit jugé sur l'index ou sur la baseline) ; sans changement du comportement de cette fiche.
- 2026-12-20 (traversée par le lot « tests intermittents ») : `test-build-feature-index-robust.sh` gagne un cas de liste longue avec tri retardé (écriture refusée sous Bash 3.2) ; aucun changement des fournisseurs de VCS.
- 2026-12-20 — surface traversée par le lot « boucles qui écrivent » (porteuse : `core/feature-index-cache`) : `_vcs_git_status_paths` (`_vcs.sh` et miroir) et la copie de secours de `vcs_pending_paths` dans `_lib.sh`. Chaque boucle concernée lit désormais toute son entrée avant d'écrire : avec Bash 3.2, une boucle nourrie par `< <(…)` qui écrit dans un tube pendant que son processus enfant se termine perdait la ligne (« Interrupted system call »). Sortie, ordre et code de retour inchangés (comparés avant et après), autant de processus qu'avant ; cette fiche n'évolue pas. Détail et preuves : historique de `core/feature-index-cache`.
- 2026-12-22 (traversée par `quality/doctor`, contrôle des hooks Git) : `doctor.sh` contrôle chaque hook livré dans le dossier que Git utilise ; aucun changement de comportement de cette fiche.
- 2026-12-25 (demande de Huy, « réparer les vérifications », porté par `workflow/stop-turn-doc-gate`) : les tests rapides de fin de tour ne tournent que sous Git ; sous TFVC, `stop-doc-gate.sh` garde son comportement.
- 2026-12-25 (traversée par `core/feature-intent-retrieval`, fiches proches) : clé `context.prompt_candidates` ajoutée à `.ai/config.yml` et à son gabarit ; aucun changement des fournisseurs de VCS.
- 2026-12-27 (avec `core/hooks-sans-sous-processus`) : `_vcs_tf_status_output` n'essaie plus que le format détaillé. Le format bref ne donne aucun chemin que la boucle sache lire : y retomber changeait un échec de `tf` en liste vide, donc en contrôles acceptés à tort. Les fonctions de chemin ne lancent plus de programme : 788 changements lus en 1 s au lieu de 26 s, liste identique.
- 2026-12-29 (traversée par `core/hooks-sans-sous-processus`, réponse avant le journal) : `test-features-for-path-relevance-ranking.sh` attend la fin du journal de pertinence ; aucun changement des fournisseurs de VCS.
