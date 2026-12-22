---
id: knowledge-publish-search-link
scope: workflow
title: Flux knowledge publish/search/link/import
status: done
type: workflow
description: "Commandes workflow pour publier, chercher, lier et importer des connaissances partagees depuis un hub Git/Markdown."
depends_on:
  - core/knowledge-source-contract
  - core/aic-shell-neighbor-repos
touches:
  - .docs/features/workflow/knowledge-publish-search-link.md
  - .docs/features/workflow/knowledge-publish-search-link.worklog.md
  - .ai/scripts/knowledge.sh
  - template/.ai/scripts/knowledge.sh.jinja
  - tests/unit/test-knowledge-workflow.sh
touches_shared:
  - .ai/scripts/aic.sh
  - template/.ai/scripts/aic.sh.jinja
product:
  initiative: product/knowledge-federation
  contribution: "Expose le MVP Git/Markdown au flux utilisateur aic : publish explicite, search, link et import sans backend central."
  evidence: "test-knowledge-workflow PASS, dogfood drift PASS, freshness worktree strict PASS."
keywords:
  - publier une connaissance durable
  - hub Git Markdown
  - snippet à coller
  - importer une synthèse citée
  - droits d'usage restreint
  - vérifier la fraîcheur
  - provenance jamais masquée
  - knowledge.sh en dry-run
external_refs: {}
doc:
  level: full
  requires:
    auth: false
    data: true
    ux: true
    api_contract: true
    rollout: true
    observability: true
progress:
  phase: done
  step: ""
  blockers: []
  resume_hint: "Reprises du 2026-12-21 closes (lecture d'un réglage de la barrière en échec : check-links --gate s'arrête en erreur, jamais « non strict » ; aide et guide disent les trois règles de --gate) ; fiche clôturée le 2026-12-21"
  updated: 2026-12-21
---

# Flux knowledge publish/search/link/import

## Résumé

Cette feature ajoute la surface workflow `aic knowledge` au-dessus du contrat core
`knowledge-source-contract`. Elle permet a un agent ou mainteneur de publier
explicitement une fiche knowledge dans un hub Git/Markdown, de chercher une
connaissance, de produire un lien `external_refs.knowledge` et d'importer une
synthese locale sans masquer la provenance.

## Objectif

Rendre le MVP `product/knowledge-federation` utilisable sans backend central :
un projet source peut proposer une connaissance versionnee, et un projet
consommateur peut la retrouver puis la citer dans son contexte local.

## Périmètre

### Inclus

- Commande `bash .ai/scripts/aic.sh knowledge ...`.
- Sous-commandes `publish`, `search`, `link`, `import`, `freshness`.
- Publication explicite via `publish --apply` uniquement.
- Recherche locale depuis l'index derive ou les frontmatters du hub.
- Sorties texte et JSON pour les usages agentiques.
- Miroir runtime/template et test unitaire cible.

### Hors périmètre

- UI non-tech, portail, API, MCP ou synchronisation distante.
- Edition automatique d'une fiche feature locale par `link`.
- Validation de droits entreprise au-delà des metadonnees `sensitivity` et
  `usable_by`.
- Verification semantique de la fraicheur des connaissances.

### Granularité / nommage

Cette fiche couvre le flux CLI workflow. Le schema et l'index restent dans
`core/knowledge-source-contract`; les controles de fraicheur avances relevent
d'une future feature `quality/knowledge-freshness-checks`.

## Invariants

- Les identifiants de publication respectent le format kebab-case du schéma
  core avant toute construction de chemin ou allocation de candidat.
- Toute destination d’une publication, y compris l’index dérivé, reste dans le
  hub résolu physiquement ; le refus d’un chemin dangereux précède la création
  d’une fiche ou d’un index.
- Une entrée `retracted` n’est pas proposée par `search` et ne peut être liée
  ni importée. `freshness` la conserve pour l’audit. Les autres statuts gardent
  leur comportement existant ; les copies déjà collées ne sont pas effacées.


- Publication humaine explicite : pas de creation de fiche knowledge sans
  `publish --apply`.
- Le hub Git/Markdown reste canonique ; les commandes workflow ne creent pas de
  backend alternatif.
- `link` et `import` ne doivent pas cacher la provenance `knowledge://...`.
- Une connaissance `restricted` reste visible seulement selon les droits du hub ;
  la CLI ne doit pas inventer ou declasser son contenu.
- Le repo local reste livrable si le hub est absent.

## Décisions

### Fiabilisation du 2026-10-17

Recherche de réutilisation : Feature Mesh sur « confinement chemins liens
symboliques publication connaissance » sans candidat, repli documentaire sur
`pwd -P` complet et vide. Lecture ciblée : format déjà défini dans
`_knowledge.sh` et le schéma core ; résolutions physiques déjà employées par
`check-utility-capabilities.sh`. Réutiliser la règle du schéma et les primitives
shell ; la garde est propre aux quatre destinations de publication, aucun
nouvel utilitaire générique ou registre parallèle. Le hub est canonisé ; tous
les liens internes sur ces destinations sont refusés pour une politique simple.


- Ajouter un script dedie `knowledge.sh` plutot que grossir `aic.sh`; `aic.sh`
  route seulement la commande.
- `publish` fonctionne en dry-run par defaut et exige `--apply` pour ecrire.
- `link` produit un snippet `external_refs.knowledge` au lieu de modifier une
  fiche feature automatiquement dans ce MVP.
- `import` produit une synthese Markdown avec provenance, source refs et limites
  d'usage ; il n'ecrit pas dans le repo consommateur.

## Comportement attendu

Les publications successives restent valides : après déplacement d’une nouvelle
fiche validée, l’index est reconstruit avant le contrôle final de cohérence.
Le contrôle préalable du hub reste exécuté avant toute création. Cela évite
que le contrôle final compare les nouvelles fiches avec l’ancien index.


Un mainteneur lance `aic knowledge publish ...` pour previsualiser une fiche.
Avec `--apply`, la fiche est ecrite dans `knowledge/SOURCE_PROJECT/KNOWLEDGE_ID.md`,
le hub est valide par `check-knowledge.sh` et `index.json` est regenere.
Un consommateur lance `search`, puis `link` pour obtenir le snippet a coller dans
une fiche locale, ou `import` pour obtenir une synthese citee.

## Contrats

### Correctifs du 2026-10-17 (non publiés)

En aperçu, le candidat est validé sans écriture du hub ; le contrôle des
destinations mutables concerne `--apply`.

`id` et `source_project` doivent correspondre à
`^[a-z0-9]+(-[a-z0-9]+)*$`, comme le schéma knowledge. Les traversées, slashes,
points et valeurs hors format sont refusés avant la préparation du candidat.
Le hub choisi peut être un lien résolu. Les liens symboliques sur
`knowledge/`, le dossier source, la fiche cible et `index.json` sont refusés,
même s’ils pointent à l’intérieur du hub ; les dossiers ou fichiers ordinaires
restent les destinations admises. La cible déjà présente ou le lien
cassé ne sont pas écrasés. L’index est vérifié avant création de la fiche.

La recherche masque seulement les entrées retirées. `link` et `import`, en
texte comme en JSON, rendent une erreur explicite pour une telle référence.
Pour un retrait avec `--json`, stdout reste vide et stderr contient un objet
avec `error: knowledge_retracted`, `status: retracted` et l’URI. Le code de
sortie est non nul. Le contrôle de fraîcheur conserve ces entrées ; leur
provenance reste dans le hub. Aucun droit d’usage n’est déduit automatiquement de `sensitivity` ou
`usable_by`, et les extraits déjà copiés ne sont pas révoqués à distance.


Commande publique :

```text
bash .ai/scripts/aic.sh knowledge COMMAND [options]
```

Hub par defaut :

- `--hub PATH` si fourni.
- Sinon `AI_CONTEXT_KNOWLEDGE_HUB`.
- Sinon le repo courant.

Reference knowledge acceptee :

- `knowledge://SOURCE_PROJECT/KNOWLEDGE_ID`
- `SOURCE_PROJECT/KNOWLEDGE_ID`
- `KNOWLEDGE_ID` si non ambigu dans le hub.

### Réglages de `check-links --gate` (2026-12-21)

En mode barrière, `check-links` lit trois réglages par le lecteur commun. Pour
chaque réglage, la source est, dans l'ordre : sa variable d'environnement si elle
est définie, même vide (les fichiers ne sont alors pas lus pour ce réglage, même
illisibles) ; sinon `.ai/project/config.yml`, puis `.ai/config.yml`.

| Réglage (variable) | Valeur lue | Clé ou fichier absent |
|---|---|---|
| `knowledge.links_strict` (`AI_CONTEXT_KNOWLEDGE_LINKS_STRICT`) | `true`, `1`, `yes` : liens bloquants ; autre valeur : informatif | informatif |
| `knowledge.copies_strict` (`AI_CONTEXT_KNOWLEDGE_COPIES_STRICT`) | `true`, `1`, `yes` : copies restantes bloquantes ; autre valeur : informatif | informatif |
| `knowledge.reviews_strict` (`AI_CONTEXT_KNOWLEDGE_REVIEWS_STRICT`) | `false`, `0`, `no` : informatif ; autre valeur : bloquant | bloquant |

Si la lecture d'un de ces réglages échoue (fichier de configuration présent mais
illisible, et variable d'environnement du réglage non définie), `--gate` s'arrête
en erreur, code 1 : jamais de valeur par défaut. Le lecteur nomme d'abord le
fichier (« configuration illisible »), puis le message
`knowledge: knowledge.<réglage> non lu (configuration illisible, voir le message ci-dessus) : contrôle des liens arrêté`
nomme le réglage ; avec `--json`, la sortie d'erreur porte aussi
`{"error":"knowledge_setting_unreadable","setting":"knowledge.<réglage>"}`. Les
réglages sont lus dans l'ordre du tableau : le premier dont la lecture échoue est
celui nommé. Mesuré avec un dossier à la place de `.ai/project/config.yml` : les
trois variables définies, la commande ne lit pas le fichier et rend le verdict des
liens (code 0 si aucun réglage n'est strict) ; une seule variable définie, elle
s'arrête sur le premier réglage sans variable.
Seul appelant du mode barrière : `aic.sh ship`, qui compte tout code non nul comme
bloquant.

## Validation

- Slugs traversants et hors format : échec avant toute allocation ou écriture.
- Liens de `knowledge/`, du projet source, de la cible et de `index.json` vers
  l’extérieur : échec sans nouvelle fiche, index modifié ni fichier externe.
- Hub canonisé par lien : comportement documenté et testé ; publication
  ordinaire et aperçu restent valides.
- Statut retiré absent de la recherche ; lien et import refusés, fraîcheur
  toujours visible ; témoins non retirés et références ambiguës préservés.


- `publish` dry-run ne modifie pas le hub.
- `publish --apply` cree une fiche valide et regenere `index.json`.
- `search` retrouve une connaissance par texte.
- `link` produit un snippet `external_refs.knowledge` avec URI canonique.
- `import` conserve titre, summary, provenance, source refs et limites d'usage.
- `freshness` liste les dates de verification.
- `aic.sh knowledge` route vers `knowledge.sh`.
- `check-links --gate` (`test-knowledge-workflow.sh`) : `links_strict` lisible vrai
  bloque un lien cassé, faux reste informatif ; clé absente et fichier absent gardent
  le défaut ; lecture en échec (fichier illisible, variable non définie) : code 1
  exact et message qui nomme le réglage, pour chacun des trois réglages, et erreur
  JSON `knowledge_setting_unreadable` ; trois variables définies et fichier
  illisible : le fichier n'est pas lu, code 0 ; aide de `check-links`.

## Droits / accès

- La CLI ne gere pas l'authentification ; elle lit/ecrit seulement dans le hub
  local accessible au processus.
- Les champs `sensitivity` et `usable_by` sont affiches dans `import` pour que le
  consommateur decide s'il peut reutiliser la connaissance.
- Une publication `restricted` n'est pas bloquee par la CLI si l'humain choisit
  explicitement `--apply`, mais elle reste tracee dans le frontmatter.

## Données

- Entree publish : options CLI transformees en fiche Markdown knowledge.
- Entree search/link/import/freshness : `index.json` derive ou frontmatters si
  l'index n'est pas encore present.
- Sortie publish : fiche Markdown + `index.json` en mode `--apply`.
- Sortie link/import : texte ou JSON, sans mutation du repo consommateur.

## UX

- Les commandes sont decouvrables via `aic.sh --help`.
- Les erreurs nomment le champ manquant, l'option invalide ou la reference
  ambiguë.
- Les commandes lecture privilegient une sortie courte et copiables dans une
  fiche feature.
- Le dry-run de `publish` montre le path et le contenu qui seraient ecrits.

## Observabilité

- `publish --apply` affiche le fichier cree et laisse `check-knowledge.sh` /
  `build-knowledge-index.sh` produire leurs sorties.
- `search` indique quand aucun resultat n'est trouve.
- `freshness` expose `status`, `checked_at`, `owner`, `confidence` et
  `sensitivity`.

## Déploiement / rollback

- Correctif non publié : mettre à jour ensemble script et gabarit. Pas de
  migration de schéma. Les identifiants invalides et destinations détournées
  sont désormais refusés ; réorganiser le hub dans sa racine plutôt que
  contourner ce contrôle. Les statuts restent inchangés dans les fichiers.
- Le refus de réutiliser une connaissance retirée concerne les nouveaux appels,
  sans suppression de données ou de copies chez les consommateurs.


- Deploiement : script runtime + template + routage `aic.sh`.
- Rollback : supprimer la commande workflow ; les fiches knowledge deja ecrites
  restent lisibles par le contrat core.
- Compatibilite : projets sans hub `knowledge/` continuent a fonctionner.

## Risques

- Le contrôle préalable des destinations n’est pas une transaction entre la
  fiche et son index dérivé. Une erreur d’entrée/sortie après création de la
  fiche peut nécessiter de reconstruire l’index ; le Markdown reste canonique.


- La vérification des chemins est une protection contre les destinations
  détournées déjà présentes ; elle ne remplace pas un confinement système
  contre un processus malveillant qui échange les liens en concurrence.
- Retirer une connaissance ne purge pas un contexte ou une mémoire extérieure
  déjà alimentés ; cette opération relève de leur propre système.


- Surpromesse de `link` si l'utilisateur attend une edition automatique ; le MVP
  documente que `link` produit un snippet.
- Publication de contenu sensible si l'humain choisit `--apply` sans relire la
  sensibilite ; le champ est obligatoire et visible.
- Recherche simple par texte non classee ; suffisante pour MVP local.

## Cross-refs

- `core/knowledge-source-contract` fournit schema, validation et index.
- `product/knowledge-federation` porte l'initiative produit.

## Historique / décisions

- 2026-10-17 : publication d’une deuxième fiche réparée : ancien script,
  code 1 avec index désynchronisé après écriture ; nouveau script, code 0 et
  deux entrées. Le contrôle final reste présent, après reconstruction de
  l’index ; tests de publications successives intégrés au scénario normal.


- 2026-10-17 : réouverture autorisée par le mandat autonome et HANDOFF quality
  vers workflow. Traversée de chemin par id/source_project, liens de dossiers
  et lien index.json vers l’extérieur reproduits dans des fixtures isolées.
  Les connaissances retirées doivent rester auditables mais cesser d’être
  proposées, liées ou importées. Pas de nouvelle infrastructure ni ACL fictive.


- 2026-08-21 : correction pré-release Linux — les temporaires de `publish` utilisaient deux `trap RETURN` imbriqués. Sous Bash 5, le trap interne survivait avec une variable locale hors scope et faisait échouer le dry-run (`tmp_hub: unbound variable`). `validate_candidate_file` et `run_publish` sont désormais confinés en sous-shell avec nettoyage `EXIT`, sans changer la CLI ni les fichiers produits.
- 2026-07-03 : creation depuis le HANDOFF `product -> workflow` de
  `product/knowledge-federation`, apres livraison du contrat core.
- 2026-07-03 : livraison — `knowledge.sh`, routage `aic.sh knowledge`, miroir
  template et test unitaire cible. Cross-scope core trace dans les worklogs
  `core/aic-surface-canonical` et `core/vcs-provider-abstraction` pour le routage
  public `aic.sh`.

- 2026-10-17 : correctif local repris et re-clôturé avec suite complète 92/92 et smoke verts ; les métadonnées finales font partie du delta soumis à la revue exacte. Les réserves documentées restent applicables et aucun acte de livraison n’est réalisé.
- 2026-10-17 (lot W0, reprise par Claude du travail Codex) : publication confinée (identifiants kebab-case, liens symboliques refusés pour `knowledge/`, la source, la cible et `index.json`) et connaissances retirées exclues de la recherche, du lien et de l'import, toujours auditables par `freshness`. Repris tel quel depuis la sauvegarde Codex après relecture ; tests `test-knowledge-workflow.sh` et `test-knowledge-source-contract.sh` verts.
- 2026-11-26 : `knowledge.sh` étendu par `workflow/knowledge-business-rule-links` (recherche à termes multiples, autorité des règles, `impacts`, `check-links`, `link --relation`, `publish --evidence`). Contrat historique conservé : recherche par phrase, exclusion des connaissances retirées, forme de `link` sans relation ; `test-knowledge-workflow.sh` vert sans modification.
- 2026-11-26 (HANDOFF workflow → core, porteurs `core/knowledge-source-contract` et `core/feature-index-cache`) : `knowledge.sh` (+ jinja) lit `freshness.evidence` et `canonical_ref` dans l'index du hub et retire sa lecture dédiée sans yq des liens de fiches ; recherche du hub accélérée par la lecture en une passe (94,2 s → 2,4 s sur 1 000 règles) ; sorties inchangées hors `freshness.evidence` ajouté aux entrées.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 2) : `check-links` et `impacts` lisent en lecture seule les dépôts voisins déclarés (`knowledge.neighbor_repos`) pour les liens `feature://<dépôt>/…` ; `check-links --gate` suit `knowledge.links_strict`. Recherche, publication et lien inchangés.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 3) : un même checkout déclaré sous plusieurs noms n'est lu qu'une fois par `check-links` et `impacts` (réserve de la relecture du lot 2).
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, correction après relecture Codex de la pile v1.21) : `impacts` et `check-links` s'arrêtent en erreur quand `knowledge.neighbor_repos` du dépôt courant est illisible (table en flux jamais fermée, nom de dépôt invalide), au lieu de traiter les liens comme externes ; `search`, `publish` et `link` inchangés.
- 2026-11-27 (traversée par `workflow/knowledge-rule-copy-campaign`, lot 1) : nouvelle commande `copies <référence>`, en lecture seule, qui inventorie les fiches portant une signature `copy_terms` d'une référence ; `publish`, `search`, `link`, `impacts`, `check-links`, `import` et `freshness` inchangés (`test-knowledge-workflow.sh`, `test-knowledge-business-links.sh` et `test-knowledge-neighbor-repos.sh` verts sans modification).
- 2026-11-27 (traversée par `workflow/knowledge-rule-copy-campaign`, lot 2) : `copies` gagne l'option `--check <fiche>:<début>-<fin>` (contrôle de fidélité d'une plage, codes 0 fidèle, 2 divergente, 1 erreur) et affiche `l.<début>-<fin>` pour un passage de plusieurs lignes ; les autres commandes sont inchangées.
- 2026-11-27 (traversée par `workflow/knowledge-rule-copy-campaign`, lot 3) : `check-links --copies` ajoute les copies restantes (`unlinked_copy`, `copies_unavailable`) ; sans l'option, sortie et codes inchangés ; `--gate` lit aussi `knowledge.copies_strict`. `copies` exclut les fiches qui déclarent `knowledge_not_copy` (motif `not_copy`).
- 2026-11-28 (traversée par `workflow/knowledge-rule-copy-campaign`, plan de validation) : `knowledge.sh` passe l'index des fiches et la liste des copies à `jq` par un flux (`--slurpfile`, entrée standard) au lieu d'un argument ; `knowledge search` et `knowledge impacts` d'une règle du hub ne s'arrêtent plus en code 126 sur un gros projet. Préfiltre de l'inventaire des copies. Sorties inchangées ; test `test-knowledge-large-index.sh`.
- 2026-11-28 (traversée par `workflow/knowledge-reference-extraction`, lot 3, non commité) : `check-links` signale `stale_divergence` quand une incohérence ouverte d'une référence cite une fiche locale absente ou close (test `test-knowledge-reference-review.sh`).
- 2026-11-30 (traversée par `workflow/knowledge-rule-planned-then-verified`, lot 2) : `check-links --reviews` contrôle le cycle d'une règle prévue (`validation_invalid`, `applies_unverified`) et l'exactitude déclarée (`accuracy_mismatch`) ; option `--changed` ; `impacts` d'une fiche affiche l'exactitude, la phase des livrables et la clôture bloquée. Sans `--reviews`, sortie et codes inchangés (test `test-knowledge-rule-lifecycle.sh`).
- 2026-11-29 (traversée par `workflow/knowledge-rule-copy-campaign`, non commité) : `knowledge copies --check --json` rend aussi le texte exact de la plage (`before`) et la suite (`next`) ; la sortie texte ajoute une ligne « Suite ». Codes inchangés.
- 2026-11-30 (traversée par `workflow/knowledge-rule-copy-campaign`, non commité, revue `2026-11-30-extraction`) : `knowledge copies --check` vérifie la référence contre le code avant toute consigne de remplacement (fiche locale ou voisine : rapport scellé et signé, règles de `check-links --reviews` ; hub : `freshness.status: verified` et `freshness.evidence`) ; nouveau code 3 « référence non vérifiée », `next` `vérifier la référence`, champ JSON `reference_verification` ; codes 0, 2 et 1 inchangés pour une référence vérifiée.
- 2026-12-01 (traversée par `workflow/knowledge-business-rule-links`, revue `2026-12-01-depot-du-code-10`) : dans `knowledge.sh`, `copies --check` refuse toute règle héritée du hub (code 3, motif `hub_rule_to_migrate`) ; recherche et liens du hub inchangés. Revue `2026-12-01-depot-du-code-15` : `knowledge publish` refuse désormais `--type business_rule` (le hub ne reçoit plus de nouvelle règle métier) ; les autres types de connaissance gardent leur publication.
- 2026-12-01 (traversée par `workflow/knowledge-business-rule-links`, réserve de la revue `2026-12-01-depot-du-code-18`) : dans `knowledge copies --check --json`, la suite `next` d'une règle héritée du hub vaut `s'arrêter et demander` au lieu de `migrer la référence`, comme la sortie texte et le guide ; l'aide `knowledge copies --help` dit de même (revue `2026-12-01-finalisation-4`), assertion dans `test-business-knowledge-pointers.sh`. Miroir jinja aligné.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : `knowledge.sh` gagne `check-links --declaration` (et `--created`, `--changed`, `--staged`, `<scope>/<id>`) ; la publication, la recherche et les autres sous-commandes ne changent pas.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, revue du lot) : `check-links --declaration` vérifie aussi l'existence des règles du hub citées par `knowledge://`, signale la fiche indexée dont la version de travail diffère (`partial`) ; verdict `RULE_DECLARATION: ok` exigé par les hooks.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : `check-links --declaration` rend 0, 10 (non conforme) ou 11 (contrôle impossible) et n'imprime plus de marqueur ; lectures git en échec = 11 ; lot indexé lu dans l'index git (`--staged`) ; `partial` supprimé.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, quatrième passe) : `.ai/scripts/knowledge.sh` touché pour le contrôle de déclaration des règles métier (lectures isolées, commit jugé sur l'index ou sur la baseline) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, cinquième passe) : `.ai/scripts/knowledge.sh` touché pour le contrôle de déclaration des règles métier (au commit, configuration, fiches et hub du dépôt courant lus dans l'index) ; sans changement du comportement de cette fiche.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, sixième passe) : `.ai/scripts/knowledge.sh` touché pour le contrôle de déclaration des règles métier (ancien champ knowledge, lecture dans l'index selon la racine de la cible) ; sans changement du comportement de cette fiche.
- 2026-12-19 (règles contradictoires, sujet 5, `docs/audit/2026-12-19-inventaire-regles.md`) : le message de `knowledge check-links` sur une référence à créer dit « acceptée au cadrage, à créer avant le développement » ; codes de retour et blocages inchangés.
- 2026-12-19 (traversée par `core/rule-reference-search`, références des dépôts déclarés) : les fonctions qui lisent les voisins et `knowledge.reference_repos` passent de `knowledge.sh` à `_knowledge.sh`, capacité `core/aic-shell-neighbor-repos` ; commandes, messages et codes de retour inchangés.
- 2026-12-21 : réouverture courte. Le lecteur commun rend le code 2 quand un fichier de configuration présent ne se lit
  pas ; `check-links --gate` lisait `knowledge.links_strict`, `knowledge.copies_strict` et `knowledge.reviews_strict`
  dans un `case` qui ignorait ce code : les deux premiers passaient en silence à « non strict », le troisième restait
  strict sans rien dire. Chaque lecture regarde désormais ce code et arrête le contrôle (code 1, message qui
  nomme le réglage non lu, erreur `knowledge_setting_unreadable` avec `--json`). Clé absente, fichier absent et
  sorties des cas lisibles inchangés. Détail et preuves : worklog, entrées du 2026-12-21.
- 2026-12-21 : seconde réouverture courte (réserve majeure de la revue `2026-12-21-9a50a719`). L'aide générale de
  `knowledge.sh` et l'aide de `check-links` résumaient `--gate` par le seul `knowledge.links_strict`, alors que le code
  bloque aussi selon `copies_strict` et `reviews_strict`. L'aide générale nomme désormais les trois réglages et renvoie à
  `knowledge check-links --help`, dont la ligne `--gate` dit qu'elle parle des liens. Codes inchangés.
