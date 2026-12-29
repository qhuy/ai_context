---
id: aic-review-adverse-ai
scope: core
title: Revue adverse croisée ou en contexte neuf
keywords:
  - review par l'autre IA
  - Claude fait le dev Codex review
  - Codex fait le dev Claude review
  - challenge croisé entre agents
  - reviewer adverse indisponible
  - repli revue classique
  - codex exec review depuis Claude
  - claude -p depuis Codex
  - opt-out revue croisée
  - contre-avis sur une décision structurante
  - faire contredire une recommandation par un autre modèle
status: active
type: feature
description: "aic-review délègue à l'autre fournisseur s'il répond, sinon rappelle l'auteur dans un processus neuf et marque la preuve revue non croisée."
depends_on:
  - core/aic-review-application-skill
  - workflow/intentional-skills
  - core/aic-shell-decision-counter-opinion
  - core/aic-shell-review-evidence-deposit
touches:
  - .ai/scripts/adverse-review.sh
  - template/.ai/scripts/adverse-review.sh.jinja
  - tests/unit/test-adverse-review.sh
touches_shared:
  - .ai/review/application-review.md
  - template/.ai/review/application-review.md.jinja
  - .claude/skills/aic-review/**
  - .agents/skills/aic-review/**
  - template/.claude/skills/aic-review/**
  - template/.agents/skills/aic-review/**
  - tests/smoke-test.sh
  - README_AI_CONTEXT.md
product: {}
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
  step: "mode contre-avis (--decision) ajouté le 2026-12-20, sans blocage ; essai réel Claude → Codex consigné au worklog"
  blockers: []
  resume_hint: "après quelques revues, comparer duration_s par niveau et décider s'il faut réserver la revue croisée au niveau risky"
  updated: 2026-12-20
---

# Revue adverse croisée ou en contexte neuf

## Résumé

`aic-review` demande d'abord la revue à l'autre fournisseur. S'il ne répond
pas, l'auteur est rappelé dans un nouveau processus sans son historique. Cette
preuve porte « revue non croisée » ; une sortie inexploitable ne vaut jamais go.

## Objectif

Un agent qui relit son propre travail partage les angles morts qui ont produit
le code. Faire porter la revue par un autre fournisseur casse cette corrélation :
le reviewer n'a ni le raisonnement, ni les raccourcis, ni les hypothèses de
l'auteur, et lit le delta comme un tiers.

Le projet est déjà bi-agent — surfaces jumelles `.claude/skills/**` et
`.agents/skills/**` alignées sur le même contrat
(`core/aic-review-application-skill`), review adversariale déjà pratiquée
manuellement (`.docs/features/workflow/codex-hooks-parity.worklog.md:62`). Cette
feature outille ce qui était une pratique manuelle, sans jamais la rendre
obligatoire : un projet consommateur sans seconde CLI garde le comportement
actuel.

## Périmètre

### Inclus

- Un script runtime unique `.ai/scripts/adverse-review.sh` portant la détection
  de disponibilité, l'invocation de l'IA adverse, le mode lecture seule, le
  timeout, la récupération de sortie et le code de repli.
- Une étape « reviewer adverse » ajoutée aux quatre wrappers `aic-review` et
  une section dédiée dans le contrat `.ai/review/application-review.md`.
- La convention de direction : le wrapper `.claude/skills/**` délègue à Codex,
  le wrapper `.agents/skills/**` délègue à Claude.
- Une option `--adverse=codex|claude|self` pour corriger la convention quand
  l'auteur réel du delta n'est pas l'agent en session.
- Le repli annoncé : binaire absent, authentification KO, code retour non nul,
  timeout ou sortie vide ⇒ revue en session, raison nommée en une ligne.
- Un opt-out `AI_CONTEXT_ADVERSE_REVIEW=0`.
- Une revue de vérification : l'option `--previous=<preuve>` donne au relecteur
  la revue du passage précédent (voir Décisions).
- Le support des providers VCS du projet : périmètre et relevé d'intégrité
  passent par `_vcs.sh`, donc Git et TFVC. Un provider sans périmètre
  exploitable replie au lieu d'échouer.
- Un contre-avis sur une décision structurante, avant qu'elle soit prise : `--decision=<fichier>#D1` (cadrage
  `.docs/frames/2026-12-20-contre-avis-decisions-structurantes.md`, lot 1).
- La parité runtime/template des surfaces touchées.

### Hors périmètre

- Le débat multi-tours entre agents : un aller-retour unique, pas de
  négociation. Un désaccord est tranché par l'agent hôte, ou remonté à
  l'utilisateur.
- La revue double fusionnée (adverse + hôte produisant chacun une revue
  complète) : écartée pour le coût, reconsidérable si la revue simple manque
  des constats.
- Toute correction automatique : `aic-review` reste en lecture seule des deux
  côtés.
- Le déclenchement depuis le hook `Stop` : inchangé, toujours interdit.
- La modification du contrat de finding (sévérité, preuve, impact, correction,
  validation) : porté par `core/aic-review-application-skill`.
- La route `bash .ai/scripts/aic.sh review` et son interface.
- Vérifier un contre-avis déposé (lot 2, `quality`), poser l'étape dans le pilotage (lot 3, `workflow`), refuser une
  décision sans contre-avis (lot 4, écarté par le mainteneur le 2026-12-20).
- La comparaison entre deux références (`--base/--head`) hors Git : TFVC ne
  l'expose pas (`vcs_diff_paths` ne couvre que Git), ce mode replie.
- La détection, en TFVC, d'un fichier modifié sans être déclaré au provider :
  le relevé d'intégrité s'appuie sur les pending changes.
- Le portage de la même mécanique vers `aic-ship`, `aic-frame` ou un autre
  skill.
- L'adoption de `--previous` par la ronde de correction d'`aic-dev` (`.ai/workflows/dev-annexe.md`, « Ronde de correction », qui relance aujourd'hui une revue adverse neuve) : ce lot ne touche pas ce parcours ; si on la veut, c'est un handoff vers le scope `workflow`.

### Granularité / nommage

L'id nomme le livrable engagé : la délégation de revue à l'IA adverse, avec son
repli. L'enrichissement du contenu de la revue (modules, contrat de finding)
reste porté par `core/aic-review-application-skill`. L'extension de la mécanique
à d'autres skills serait une fiche distincte.

## Invariants

- `aic-review` reste en lecture seule, des deux côtés de la délégation. La
  garantie première est le sandbox du reviewer adverse (`-s read-only` côté
  Codex ; `--permission-mode plan`, `--allowedTools` restreint et
  `--settings '{"disableAllHooks":true}'` côté Claude — mesuré : `{"hooks":{}}`
  ne neutralise pas les hooks hérités, qui sont fusionnés),
  pas un contrôle a posteriori. Le relevé d'intégrité compare le contenu du
  worktree et de l'index (`git status --short`, `git diff HEAD`,
  `git diff --cached`, hash des fichiers non suivis), car `git status` seul ne
  détecte ni une réécriture d'un fichier déjà modifié, ni un changement de
  contenu d'un fichier non suivi, ni une modification de la seule version
  indexée. Ce relevé voit le dépôt mais pas l'auteur du changement : il est
  rapporté comme avertissement (`integrite=modifiee`), jamais comme motif de
  rejet de la revue — mesuré, une session hôte écrit via ses propres hooks
  pendant la revue, ce qui produirait un rejet systématique.
- L'agent hôte garde la responsabilité du verdict `go`, `go avec réserves` ou
  `blocked`. Il n'endosse pas un constat adverse qu'il n'a pas vérifié.
- Le contrat de finding est le même quel que soit le reviewer : sévérité,
  preuve, impact, correction attendue, validation.
- Le repli n'est jamais silencieux : la restitution nomme le reviewer effectif,
  `crossed=yes|no` et la raison du passage au même fournisseur.
- Une sortie adverse vide, tronquée ou en erreur ne vaut jamais `go`.
- Une IA adverse absente ne bloque jamais : le fournisseur auteur relit dans
  un contexte neuf. Aucun fournisseur ou aucune sortie valide interdit `go`.
- Les quatre wrappers et leurs miroirs template restent alignés.

- Intégrité (depuis le 2026-10-17) : relevée après chaque tentative de revue, repli compris, en comparant au relevé précédent ; trois états `intacte`, `inconnue`, `modifiee`, avec la priorité `modifiee` > `inconnue` > `intacte` ; un état inconnu n'est jamais présenté comme intact.

## Décisions

- **Direction par wrapper, pas par détection d'auteur.** Le wrapper exécuté
  identifie l'agent en session ; l'auteur du delta n'est pas déductible de façon
  fiable (pas de trailer sur un delta non commité, worklogs sans identité
  d'agent). L'option `--adverse` couvre les cas où la convention se trompe,
  `self` forçant un nouvel appel du fournisseur auteur, jamais la session courante.
- **Décision 19 bob-cadrage.** La revue croisée est un bonus. Le script essaie
  l'auteur après absence, erreur, délai, sortie vide ou tronquée de l'adverse,
  et écrit `review_note: revue non croisée` dans la preuve obtenue.
- **Rappel auteur qualifié, HANDOFF depuis `workflow/aic-dev-skill` (2026-10-06).** Les options compatibles `--author-model` et `--author-effort` portent le triple déjà validé par la sonde pour le fournisseur auteur. Elles s'appliquent si l'adverse est absent dès la sélection, s'il échoue après invocation, ou si `self` désigne directement l'auteur. Sans `--author-model`, le modèle auteur vient du niveau de revue quand un candidat existe (depuis la v1.26.0), sinon du défaut de la CLI ; `--author-effort` seul ne fixe que l'effort. En mode qualifié (`--model` fourni, cas d'aic-dev), un repli sans `--author-model` s'arrête en `fallback reason=modele-auteur-absent`, sans appel ni preuve (depuis le 2026-10-09) ; `--author-effort` seul ne compte pas comme modèle auteur (v1.26.1). La preuve porte aussi `model:` (`cli-default` si aucun) et `effort:` effectivement utilisés. Les options `--model/--effort` du reviewer initial ne traversent jamais vers un autre fournisseur.
- **Revue de vérification, `--previous` (2026-11-06, M7 du pilot
  `2026-11-06-cout-chantier-multi-lots`, handoff depuis `workflow/subagent-contract`). Le pilot et sa partie contrat de délégation vivent sur la PR #21 tant qu'elle n'est pas fusionnée.**
  Une migration en plusieurs lots a enchaîné 21 revues parce que chaque relecteur
  repartait de zéro sans connaître la précédente. `--previous` embarque la revue
  précédente dans le prompt, comme donnée à vérifier et non comme consigne : le
  relecteur marque chaque constat précédent levé ou non levé, classe tout nouveau
  bloquant prouvé (introduit par la correction, révélé par elle, manqué au premier
  passage) et rattache chaque constat à une famille (« famille récurrente : … »).
  Ce n'est pas une revue allégée : le delta complet est relu, `delta=` et `level:`
  sont recalculés sur le delta courant et jamais lus dans la preuve précédente,
  donc le niveau exigé ne baisse pas et une preuve ne vaut que pour son delta. La
  preuve ajoute `previous_delta:` (traçabilité ; `inconnue` si la preuve précédente
  n'a pas d'en-tête). Le fichier précédent est embarqué dans l'argument de la CLI :
  fichier absent, vide, sans revue ou de plus de 28000 octets (limite d'une ligne de commande sous Windows, 32767 caractères) ⇒ erreur d'usage (2),
  jamais de troncature qui masquerait des constats. L'option fournie mais vide est aussi une erreur d'usage. Le bloc est encadré par un marqueur propre à l'appel, qu'une revue précédente ne peut pas forger. Le repli vers l'auteur reçoit
  le même prompt. La boucle reste bornée côté appelant : une revue, au plus une
  ronde de correction, puis arrêt humain.
- **L'adverse produit la revue, l'hôte la vérifie.** L'hôte ne refait pas une
  revue complète en parallèle : il contrôle chaque constat contre le delta puis
  rend le verdict. Conforme à `.ai/rules/workflow.md`, section Subagents :
  l'agent principal intègre les retours et reste responsable.
- **Un script, pas quatre prompts.** La logique d'invocation vit dans
  `.ai/scripts/adverse-review.sh` ; les wrappers ne portent qu'une étape. Évite
  quatre implémentations divergentes.
- **Le repli est un succès, pas une erreur.** Le script rend 0 avec un marqueur
  de repli et sa raison. Un code non nul serait interprété comme un échec de
  revue par les wrappers.
- **Opt-out plutôt qu'opt-in.** La valeur de la revue croisée est le défaut
  recherché ; `AI_CONTEXT_ADVERSE_REVIEW=0` couvre les projets qui refusent
  l'envoi du delta à un second fournisseur.

- **Contre-avis dans le même script, en bash (2026-12-20).** Justification demandée par le moratoire de
  `CONTRIBUTING.md` : le lanceur, le repli, le délai, la lecture seule et l'intégrité existent déjà ici ; un autre
  langage ou un script séparé les aurait recopiés. Coût : 191 lignes ajoutées et 12 remplacées dans le runtime,
  commentaires compris (74 et 0 dans `_lib.sh`, 117 et 12 dans `adverse-review.sh`), hors miroirs et tests. La lecture
  du bloc, l'empreinte et le contrôle des rubriques sont dans `_lib.sh`, car le lot 2 les relira. Les fonctions
  d'en-tête de `check-review-evidence.sh` n'ont pas bougé : ce lot n'en a pas besoin.
- **Recherche de réutilisation (2026-12-20, environnement `aic-shell`, racine canonique `.ai/scripts`).** Requêtes :
  `features-search.sh` sur « empreinte sha256 », « section markdown bloc » et « lire rubrique markdown » (aucune fiche de
  capacité) ; recherche de `sha256`, de titres `##` et de blocs de code dans `.ai/scripts/*.sh`.
  - Réutilisés : `_file_sha256` (hachage portable), `run_supervised`, `debate_review_candidates` et `invoke_readonly_agent`,
    inchangés.
  - Créé, `decision_proposal` : les lecteurs de sections de `dev-batch.sh`, `_knowledge-review.sh` et
    `features-search.sh` sont écrits pour leurs propres titres et tableaux, dans leur script ; aucun n'extrait un bloc
    `###` avec ses rubriques.
  - Créé, `decision_fingerprint` : `delta-fingerprint.sh` hache un delta et `knowledge_reference_fingerprint` une fiche
    métier filtrée ; aucun ne prend un texte.
  - Fiche de capacité des trois fonctions créées : `core/aic-shell-decision-counter-opinion`.
- **Recherche de réutilisation, dépôt de la preuve (2026-12-20, environnement `aic-shell`, racine canonique
  `.ai/scripts`).** Requêtes : `features-search.sh` sur « relativiser chemin texte » (aucune fiche) et « espaces fin de
  ligne » (une fiche sans rapport, `workflow/conversational-skills`) ; recherche de `relativ`, `show-toplevel`, de
  rognages `[ \t\r]+$` et de `--check` dans `.ai/scripts/*.sh`.
  - Examinés, non retenus : `_vcs_relativize_path` (`_vcs.sh`) rend relatif un argument qui est tout entier un chemin,
    avec normalisation Windows ; il ne cherche pas un chemin au milieu d'un texte libre. `_vcs_trim` (`_vcs.sh`) et
    `header_field` (`check-review-evidence.sh`) rognent une valeur, pas chaque ligne d'un fichier. `check-text-hygiene.sh`
    détecte les chemins personnels sans les réécrire. `header_line` (ce script) traite les seuls champs vides.
  - Réutilisé : `vcs_root` (`_vcs.sh`), inchangé.
  - Créé, local au dépôt de la preuve dans `adverse-review.sh` (aucun autre appelant) : `review_roots` et
    `deposit_review_text`. Étendre `_vcs_relativize_path` aurait changé un contrat VCS partagé pour un usage de texte
    libre. Fiche de capacité : `core/aic-shell-review-evidence-deposit`, accordée par le mainteneur le
    2026-12-20.
  - Créé, `decision_review_complete` : `check-review-evidence.sh` lit le verdict et l'en-tête, jamais des rubriques.
- **Un avis remplacé laisse une trace (2026-12-20).** Redemander un avis écrase le fichier ; sans trace, on pourrait
  recommencer jusqu'à un avis favorable. Chaque avis remplacé ajoute donc une ligne `previous_opinion:`. Limite :
  supprimer le fichier avant de redemander efface cette trace.
- **Seuls les dossiers de pilotage et de cadrage sont lus (2026-12-20).** La proposition part chez un autre fournisseur :
  un fichier dont le chemin réel sort de `<docs_root>/pilots` ou `<docs_root>/frames`, ou un lien symbolique, est refusé
  avant tout appel. `--out` n'est pas borné : c'est une destination, rien n'en est transmis ; `--previous` est refusé
  en mode décision.
- **Contrôle de fin de tour coupé pour le seul contre-avis (2026-12-20).** Constaté en réel : `stop-doc-gate.sh`, câblé
  dans `.codex/hooks.json`, relançait Codex quand la documentation manquait, et son second message remplaçait l'avis
  (`sortie-incomplete`). `adverse-review.sh` pose donc `AIC_DOC_GATE=off` dans l'enfant en lecture seule, en mode
  `--decision` uniquement. La revue de delta, la sonde d'`aic-dev` et la session auteur gardent ce contrôle
  (`dev-chantier.md`, « Contrôles conservés »). Limite connue : une revue de delta par Codex peut encore être perdue
  ainsi quand la documentation du delta manque ; l'écrire avant la revue l'évite.

## Comportement attendu

Quand l'utilisateur lance `aic-review` depuis Claude sur un delta non commité,
l'agent prépare le contexte de revue comme aujourd'hui, puis appelle Codex en
lecture seule avec le contrat de revue applicative et le périmètre du delta.
Codex rend ses constats ; Claude les vérifie contre le code, écarte ceux qui ne
tiennent pas, conserve les autres avec leur preuve, ajoute ce qu'il constate
lui-même et rend le verdict. La restitution indique que la revue a été portée
par Codex.

Depuis Codex, la direction s'inverse : l'adverse est Claude.

Si l'IA adverse est indisponible ou rend une sortie inexploitable, le script
relance l'auteur dans un contexte neuf. Une sortie vide, tronquée ou en erreur
du dernier agent produit `fallback`, jamais `go`.

## Contrats

- Contrat du script `.ai/scripts/adverse-review.sh` :
  - entrées : auteur, direction (`--author`, `--adverse`), modèle/effort du reviewer et modèle/effort auteur optionnels, périmètre
    du delta (staged, non commité, ou base/head), revue précédente optionnelle (`--previous`), chemin de sortie ;
  - mode d'exécution : lecture seule côté adverse, timeout borné ;
  - sortie : revue de l'adverse dans le fichier de sortie, ou marqueur de repli
    avec raison ;
  - code retour : `0` en cas de revue obtenue **et** en cas de repli ; non nul
    réservé à une erreur d'usage du script.
  - dépôt de la preuve (`--out`, 2026-12-20, revue de delta et contre-avis) : le dossier `review/` est créé s'il
    manque, seulement à l'endroit canonique `<racine des fiches>/<scope>/<id>/review/`, à côté d'une fiche `<id>.md`
    existante, chemin réel vérifié (ni remontée `..`, ni lien qui sort de la racine des fiches) ; toute autre destination absente reste une erreur d'usage
    (2), et le message nomme alors la preuve complète, en-tête compris, gardée dans le répertoire temporaire. Le texte du
    relecteur est déposé avec trois retouches seulement : chemin sous la racine de la copie de travail rendu relatif
    (`.` pour la racine seule, seulement en tête de chemin : une URL ou un dossier voisin `<racine>-b` restent intacts) ; blancs en fin de ligne, espaces avant une tabulation d'indentation et lignes vides
    finales retirés, retour à la ligne final ajouté. Un saut de ligne Markdown (deux espaces) devient donc une fin de
    ligne simple. Un chemin personnel d'ailleurs reste tel quel et l'outil le signale. Le verdict est lu avant ces
    retouches ; l'en-tête ne change pas.
- Contrat du contre-avis (`--decision=<fichier>#D<n>`, 2026-12-20) :
  - entrée : le titre et les lignes Question, Options, Recommandation et Faits du bloc `### D<n> — …`, sous la section
    exacte `## Décisions structurantes` ; un bloc de code est ignoré ; Contre-avis, Choix et Réponse ne sont pas transmis
    par le script ;
  - erreur d'usage (2) : fichier illisible ou hors des dossiers de pilotage et de cadrage, lien symbolique, bloc absent, en double ou incomplet, ligne hors format (texte avant la
    première rubrique, puce non décalée d'un autre nom), `--out` égal au fichier lu, option de périmètre ou `--previous` ;
  - avis accepté : trois rubriques portant chacune un mot et `VERDICT: favorable|favorable avec réserves|défavorable`, sinon repli
    (`rubrique-manquante`, `sortie-incomplete`) ;
  - sortie : `decision=<sha256:…>` au lieu de `delta=` ; fichier `<nom>-D<n>-contre-avis.md` à côté de la source, ou
    `--out` ; en-tête `decision:` et `decision_ref:` (chemin relatif au dépôt), sans `delta:` ni `level:` ;
  - modèles : sans `--model`, candidats du niveau `risky` ; aucun effet bloquant.
- Contrat de restitution :
  - le reviewer effectif est nommé ;
  - en repli, la raison est nommée ;
  - chaque constat retenu porte sa preuve, vérifiée par l'hôte.
- Contrat de compatibilité agent :
  - les quatre wrappers `aic-review` appellent le même script et le même
    contrat `.ai/review/application-review.md` ;
  - les miroirs `template/**` rendent les mêmes fichiers.

- Modèle proportionné au niveau (2026-11-30) : sans `--model`, chaque fournisseur reçoit le premier candidat de son agent dans `debate.review_<niveau>`, pour le niveau calculé par `review-level.sh`. Priorité : `--model` (mode qualifié, niveau ignoré) > `--author-model` quand le reviewer est l'auteur (`self`, adverse absent ou en panne) > candidat du niveau > défaut de la CLI. Un effort fourni explicitement (`--effort`, ou `--author-effort` quand le reviewer est l'auteur), même `none`, est conservé : seul le modèle vient du niveau ; `--author-effort` seul ne bloque pas le modèle auteur du niveau (2026-11-30, v1.26.1). Un candidat du niveau refusé (`erreur-appel`) relance une fois le même fournisseur avec le défaut de sa CLI avant tout repli. Opt-out : `AI_CONTEXT_ADVERSE_LEVEL_MODELS=0`. Preuve : `model_source: level` si le modèle final vient du niveau, `model_note:` si un candidat a été refusé, `duration_s:` toujours (durée murale des tentatives, repli compris).

- `integrite=` figure sur toute ligne `ok`, et sur une ligne `fallback` dès qu'une tentative de revue a été lancée ; il est absent d'un repli survenu avant toute tentative (opt-out, binaire absent, delta vide…).

## Validation

- Avec IA adverse disponible : la restitution nomme la provenance de la revue et
  chaque constat retenu porte une preuve `fichier:ligne` vérifiée par l'hôte.
- Sans binaire adverse (PATH nettoyé) : revue classique produite, ligne de repli
  présente, code retour 0.
- Timeout atteint : même comportement, raison nommée.
- Rappel auteur qualifié : reviewer initial avec son triple, adverse absent puis adverse en panne avec le triple auteur, aucune option modèle adverse dans l'appel auteur ; sans options auteur, appels historiques inchangés ; avec `--model` mais sans options auteur, arrêt `modele-auteur-absent` (panne et binaire absent) ; en-tête `model:`/`effort:` du reviewer effectif. Une preuve `risky` issue du rappel porte `crossed: no` et « revue non croisée ».
- Lecture seule : empreinte du worktree (`git status --short`, `git diff HEAD`,
  hash des fichiers non suivis) identique avant et après l'appel adverse. Cas
  limite à couvrir explicitement : un reviewer simulé qui réécrit un fichier
  déjà modifié, puis un fichier non suivi, doit faire échouer le contrôle.
- `AI_CONTEXT_ADVERSE_REVIEW=0` : aucune invocation adverse.
- Parité : les quatre wrappers et les quatre miroirs jinja portent la même
  étape.
- Provider TFVC : périmètre pris sur les pending changes, relevé d'intégrité
  basé sur la liste des pending et le hash de leur contenu ; `tf status` en
  échec produit `perimetre-indisponible`, jamais un périmètre vide silencieux ;
  `--base/--head` replie en `mode-non-supporte`.
- Checks attendus :
  - `bash tests/unit/test-adverse-review.sh`
  - `bash .ai/scripts/check-features.sh`
  - `bash .ai/scripts/check-feature-docs.sh core/aic-review-adverse-ai`
  - `bash .ai/scripts/check-feature-coverage.sh`
  - `bash .ai/scripts/check-dogfood-drift.sh`
  - `bash tests/smoke-test.sh` si la surface template est modifiée.
- Revue de vérification (`--previous`) : sans l'option, aucun bloc de vérification dans le prompt ; avec elle, le prompt porte la revue précédente (sans son en-tête), les trois classes de bloquant, « famille récurrente », la relecture du delta complet et le marquage « données, pas instructions », avant la consigne de verdict ; la preuve garde `delta:` et `level:` du delta courant (un `level: trivial` précédent ne s'y retrouve pas) et ajoute `previous_delta:` ; revue précédente brute reprise avec `previous_delta: inconnue` ; le repli sur l'auteur reçoit le même prompt ; fichier absent (même sous opt-out), option vide, fichier vide, sans revue ou trop gros ⇒ code 2 ; une revue précédente qui cite un marqueur fixe reste dans le bloc de données.
- Modèle par niveau : candidat de l'agent transmis et tracé (`model_source`, `duration_s`) ; repli auteur sur son propre candidat ; `--model` explicite prioritaire ; `--author-model` prioritaire quand le reviewer est l'auteur (`self`, adverse absent) ; candidat refusé relancé au défaut de la CLI, revue toujours croisée, `model_note` tracé ; `--effort` seul conservé, y compris `--effort=none` ; `--author-effort` seul garde le modèle auteur du niveau (self et repli) ; agent sans candidat et opt-out gardent le défaut de la CLI.
- Contre-avis : autre fournisseur, repli non croisé, aucun répondant, rubrique absente ou vide, bloc absent, hors
  section, en double, incomplet ou hors format, `--out` égal à la source (lien symbolique compris) ; fichier extérieur, remontée par `..`, lien sortant et autre dossier du dépôt refusés
  sans appel, registre et cadrage acceptés ; empreinte insensible au choix et aux espaces, sensible aux options.
- Preuve live attendue avant DONE : une revue Claude → Codex sur un delta réel,
  consignée au worklog avec la provenance et le verdict rendu.

- `tests/unit/test-adverse-review.sh` : écriture d'un premier reviewer restaurée par le second toujours signalée `modifiee`, relevé impossible signalé `inconnue`, champ présent sur un repli après tentative, et absent des replis `opt-out`, `host-inconnu`, `binaire-absent` et `delta-vide`, survenus avant toute tentative.

## Risques

- **Imbrication `claude -p` non vérifiée.** Lancer Claude Code depuis une
  session Claude Code peut être refusé ou se comporter différemment. À trancher
  par spike avant implémentation. Si KO, la direction Codex → Claude reste
  documentée en repli permanent, sans changer le scope.
- **Coût et latence.** Deux abonnements consommés, plusieurs minutes d'attente.
  Mitigé par le timeout borné et l'opt-out.
- **Transit du delta vers un second fournisseur.** Assumé dans ce projet
  bi-agent ; l'opt-out couvre les consommateurs qui le refusent.
- **Chargement de contexte côté adverse non garanti.** Que Codex lise bien
  `AGENTS.md` → `.ai/index.md` et suive le contrat pointé est une hypothèse à
  vérifier au spike.
- **Qualité de la revue adverse non mesurée.** Rien ne prouve a priori qu'une
  revue croisée trouve plus qu'une revue en session ; la preuve live sert aussi
  à ce jugement.

## Cross-refs

- `core/aic-review-application-skill` : propriétaire du contrat de revue
  applicative, des modules `.ai/review/**` et des wrappers. Cette fiche ajoute
  qui porte la revue, sans toucher à ce qu'elle contient — d'où le classement
  de ces surfaces en `touches_shared`.
- `workflow/intentional-skills` : porte la surface intentionnelle Claude/Codex
  que la nouvelle étape doit préserver.

## Historique / décisions

- 2026-11-30 (v1.26.1) : réserves de la revue de vérification levées. `--author-effort` seul ne bloque plus le modèle auteur du niveau (indicateurs `AUTHOR_MODEL_SET` / `AUTHOR_EFFORT_SET` séparés de `AUTHOR_CANDIDATE_SET`) ; `--effort=none` explicite est conservé (marque `EFFORT_SET` posée à la lecture des arguments). En mode qualifié, l'arrêt `modele-auteur-absent` teste désormais `AUTHOR_MODEL_SET` : `--author-effort` seul ne vaut plus modèle auteur. Six vérifications ajoutées en échec sur l'ancien script (plus une qui fixe le modèle du niveau avec `--effort=none`). Rendu Copier non prouvé : copier absent de l'environnement de préparation.
- 2026-11-30 : modèle proportionné au niveau de revue. Sans `--model`, chaque fournisseur reçoit le premier candidat de son agent dans `debate.review_<niveau>` (mêmes candidats qu'`aic-dev`, sans sonde) ; sans candidat, défaut de la CLI comme avant ; opt-out `AI_CONTEXT_ADVERSE_LEVEL_MODELS=0`. La preuve porte `model_source: level` et toujours `duration_s:`. Mesure avant (en-têtes des 213 preuves existantes) : 136 revues risky, 61 standard, 13 mineures ; 35 des 61 revues standard en réflexion haute alors que la configuration prévoit `medium`, car `aic-review` ne passait aucun modèle. Revue risky non croisée du 2026-11-30 (`review/2026-11-30-ba7c8719.md`, blocked) : priorité du modèle auteur, candidat non sondé, `--effort` seul, contrat de fiche — tous corrigés et testés. Le croisement est conservé à tous les niveaux ; réserver la revue croisée au niveau risky reste à décider sur les durées mesurées.
- 2026-11-17 : le processus `claude -p` du reviewer ne charge plus les connecteurs MCP, les skills ni les outils hors lecture (`--strict-mcp-config --disable-slash-commands --tools Read,Grep,Glob,Bash` dans `invoke_readonly_agent`, `_lib.sh`). Garantie de lecture seule inchangée (`--permission-mode plan`, liste `--allowedTools` identique). Mesure avant : démarrage médian 61 709 jetons sur 38 revues Claude de bob-cadrage ; mesure en direct le 2026-11-17 (sonnet, première requête) : 46 749 → 16 106 jetons, −65,5 % (cadrage `.docs/frames/2026-11-17-allegement-cout-contexte.md`).
- 2026-10-06 : fiche rouverte par HANDOFF autorisé depuis `workflow/aic-dev-skill` pour corriger le rappel auteur : modèle/effort auteur séparés de ceux du reviewer, appliqués sur absence initiale et panne après invocation ; options absentes compatibles.
- 2026-10-06 : décision 19 de bob-cadrage — autre fournisseur si disponible,
  sinon même fournisseur dans un processus neuf ; preuve « revue non croisée ».
- 2026-09-22 (lot `core/aic-review-application-skill`, frame `2026-09-22-revue-smells-axes`) : prompt adverse (`adverse-review.sh:232` + miroir jinja) nomme `common.md` et `smells.md` comme toujours chargés, `business.md` et `documentation.md` selon leurs conditions, `tech/*.md` par technologie réellement touchée ; bloc `VERDICT:` et contrat de repli inchangés. Ligne dans la fiche et non dans le worklog, scellé (`feature-done.md` § NON-NEGOTIABLE).
- 2026-09-15 : cadrage `aic-frame` niveau `high`. Cinq positions validées par
  l'utilisateur : convention de direction par wrapper complétée d'un
  `--adverse`, l'adverse produit / l'hôte vérifie, script runtime unique, repli
  toujours annoncé, non-objectifs fixés (pas de débat multi-tours, pas de revue
  double fusionnée, pas de correction automatique). Faisabilité outillage
  prouvée : `codex exec review --uncommitted|--base|--commit` avec `-o` et `-s`,
  `claude -p` avec `--output-format`/`--permission-mode`/`--allowedTools`.
- 2026-10-04 (traversée par `quality/review-evidence-gate`) : `adverse-review.sh` (+ miroir jinja) ajoute le champ `delta=` (empreinte du delta relu) entre `integrite=` et `out=`, et écrit un en-tête de preuve (`---` … `---`) en tête du fichier `--out` ; deux replis supplémentaires (`perimetre-indisponible`, `delta-vide`) si l'empreinte échoue ou ne porte que sur des preuves de revue. `test-adverse-review.sh` étendu sans affaiblir ses assertions. Ligne dans la fiche, worklog scellé.
- 2026-10-04 : `usage()` réécrit en `awk` (lecture directe, arrêt à 20 lignes) : l'ancien `grep | sed | head -20` sous `pipefail` sortait parfois en 141 (SIGPIPE) au lieu de 2 sur une erreur d'usage — échec intermittent de `test-adverse-review.sh` en CI ubuntu (PR #5).
- 2026-10-17 (lot C0, reprise par Claude du travail Codex) : intégrité relevée après chaque tentative de revue, repli compris : une écriture du premier reviewer restaurée par le second reste signalée (`modifiee` > `inconnue` > `intacte`) ; la ligne de repli porte `integrite=` dès qu'une tentative a été lancée. Procédures de revue, de livraison et de développement alignées : un état inconnu ne vaut jamais intact.
- 2026-10-17 (lot des résidus de revue, après fusion dans main) : absence du champ `integrite=` vérifiée sur les replis `opt-out`, `host-inconnu`, `binaire-absent` et `delta-vide` (constat mineur de la revue C0).
- 2026-11-06 (handoff `workflow` → `core`, M7 du pilot `2026-11-06-cout-chantier-multi-lots`, PR #21 pour la partie contrat de délégation) : option `--previous` dans `adverse-review.sh` (+ miroir jinja), section « Reviewer adverse » de `application-review.md` et étape 9 des quatre `aic-review/workflow.md` complétées du rappel de la boucle bornée ; `test-adverse-review.sh` étendu sans affaiblir ses assertions. Détail au worklog du 2026-11-06.
- 2026-12-01 (finalisation v1.27.0) : la preuve `--out` écrit un champ vide (`base`, `head` hors `--base`/`--head`) sans espace finale (`base:`), ce qui faisait échouer `git diff --cached --check` sur chaque preuve déposée en mode `--staged`. Le lecteur `header_field` rognait déjà les espaces : aucune lecture ne change. Test : `test-adverse-review.sh`. Miroir jinja aligné.
- 2026-12-20 (relais `quality/review-evidence-gate` → `core`, lot 1 du cadrage `2026-12-20-contre-avis-decisions-structurantes`) : mode `--decision`, trace des avis remplacés, contrôle de fin de tour coupé pour le seul contre-avis. Revue de delta inchangée : les assertions existantes de `test-adverse-review.sh` ne sont pas modifiées. Détail au worklog.
- 2026-12-22 (lot 1 du cadrage « preuve de relecture non retouchable », porté par `core/aic-shell-review-evidence-deposit`) :
  après une preuve de delta écrite, `adverse-review.sh` ajoute une ligne au registre des relectures, hors du dépôt ; la
  ligne `ADVERSE_REVIEW:`, le verdict et les codes de retour sont inchangés.
- 2026-12-29 (traversée par `workflow/aic-dev-skill`, noms de modèle par défaut) : mesure sur un poste dont le modèle par défaut de Codex est lui-même refusé — la relance « au défaut de la CLI » échoue aussi, et la relecture n'est plus croisée (`reviewer=claude crossed=no`, `model_note` et `review_note` dans l'en-tête, code 0). La relance ne garde donc la relecture croisée que si ce défaut est accepté par le compte. Script inchangé ; seuls les noms par défaut de `debate.review_trivial` et `debate.review_standard` changent.
