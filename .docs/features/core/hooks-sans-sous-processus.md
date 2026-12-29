---
id: hooks-sans-sous-processus
scope: core
title: Hooks d'édition et index des fiches sous Git Bash, avec peu de programmes lancés
status: active
type: feature
description: "Réduit le nombre de programmes lancés par les hooks d'édition et par la fin de tour, rend relatifs les chemins Windows reçus de Claude Code et isole une fiche au YAML illisible dans la lecture groupée de l'index : sous Git Bash, chaque programme lancé peut coûter plusieurs secondes."
depends_on:
  - core/aic-shell-detached-index-refresh
  - core/feature-index-cache
  - core/session-injection-dedup
  - workflow/auto-worklog
touches:
  - .ai/scripts/features-for-path.sh
  - .ai/scripts/auto-worklog-log.sh
  - .ai/scripts/fiche-consolidation-nudge.sh
  - .ai/scripts/auto-worklog-flush.sh
  - .ai/scripts/auto-progress.sh
  - .ai/scripts/_vcs.sh
  - tests/unit/test-hooks-sans-sous-processus.sh
  - tests/unit/test-controles-par-parts.sh
touches_shared:
  - .ai/scripts/check-features.sh
  - .ai/scripts/check-feature-docs.sh
  - .ai/scripts/migrate-okf-indexes.sh
  - .ai/scripts/knowledge.sh
  - template/.ai/scripts/check-features.sh.jinja
  - template/.ai/scripts/check-feature-docs.sh.jinja
  - template/.ai/scripts/migrate-okf-indexes.sh.jinja
  - template/.ai/scripts/knowledge.sh.jinja
  - .ai/scripts/_lib.sh
  - template/.ai/scripts/_lib.sh.jinja
  - template/.ai/scripts/_vcs.sh.jinja
  - template/.ai/scripts/features-for-path.sh.jinja
  - template/.ai/scripts/auto-worklog-log.sh.jinja
  - template/.ai/scripts/fiche-consolidation-nudge.sh.jinja
  - template/.ai/scripts/auto-worklog-flush.sh.jinja
  - template/.ai/scripts/auto-progress.sh.jinja
  - template/.ai/scripts/build-feature-index.sh.jinja
  - tests/unit/test-build-feature-index-batch.sh
  - .ai/scripts/build-feature-index.sh
product: {}
keywords:
  - hook trop lent sous Windows
  - Git Bash délai dépassé
  - hook interrompu à 3 secondes
  - reconstruction de l'index qui dure des heures
  - chemin Windows C:\ non reconnu par les hooks
  - une fiche au YAML invalide ralentit tout l'index
  - aic.sh ship trop long sous Windows
  - check-features prend plus d'une seconde par fiche
  - check-links --copies ne finit pas
  - contrôles lancés en parallèle par parts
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
  step: "rappel des fiches : réponse rendue avant l'écriture du journal de pertinence ; tests verts sous Bash 3.2 et 5.3 sur macOS"
  blockers: []
  resume_hint: "arbitrages du propriétaire (voir Décisions) ; rappel des fiches et contrôles de livraison découpés en parts : à mesurer sous Git Bash chez BOB V2 après mise à jour"
  updated: 2026-12-29
---

# Hooks d'édition et index des fiches sous Git Bash, avec peu de programmes lancés

## Résumé

Sous Git Bash, lancer un programme coûte de 0,2 à 5 s sur certains postes (mesures du 2026-12-12 chez un consommateur). Les hooks d'édition, limités à 3 s, en lançaient plus d'une centaine par appel et étaient interrompus à chaque édition ; une fiche au YAML illisible renvoyait toute la reconstruction de l'index au traitement fiche par fiche. Un correctif local (changeset TFVC 40866 de BOB V2, environ 2 300 lignes) a été écrit sur v1.31.0. Cette fiche porte dans le modèle la partie de ce correctif qui garde un seul chemin de code, sans changer le contenu de l'index ni le texte injecté.

## Objectif

Moins de programmes lancés par appel de hook et en fin de tour, sur toutes les plateformes, à sortie identique ; chemins Windows reconnus ; reconstruction groupée robuste à une fiche illisible et à la limite de 32 Ko de la ligne de commande Windows.

## Périmètre

### Inclus

- `_lib.sh` : outils `_aic_*_to` sans sous-processus (dossier d'un script, longueur en octets, lecture d'un fichier, horodatage, jeton d'état, chemin relatif au dépôt, lecture du payload en un seul `jq`), listes du schéma lues par un seul `jq` et à la demande dans les hooks, conversion des motifs `touches:` sans sous-shell, contrôle rapide de fraîcheur (Bash 5.1 et plus), marqueur de reconstruction qui porte le pid du constructeur.
- `features-for-path.sh` : table des fiches lue une fois, longueurs et extraits lus en bash, chemin Windows, contrôle rapide de fraîcheur en mode hook, date de l'index réel dans le journal de pertinence, écrit en arrière-plan après la réponse.
- `auto-worklog-log.sh`, `fiche-consolidation-nudge.sh` : en-tête et payload sans sous-processus superflu, chemin Windows.
- `auto-worklog-flush.sh`, `auto-progress.sh` : la fin de tour ne reconstruit l'index que s'il est périmé (contrôle complet), toujours en synchrone.
- Contrôles de livraison (2026-12-29) : `check-features.sh`, `check-feature-docs.sh`, `migrate-okf-indexes.sh`, `knowledge.sh check-links` et l'index sans `yq` lancent moins de programmes par fiche ou par règle, et découpent leur boucle en parts lancées ensemble (`_aic_parallel_lines`), sauf `migrate-okf-indexes.sh`, qui n'en a plus besoin.
- `build-feature-index.sh` : `yq` par paquets bornés, paquet refusé coupé jusqu'à isoler la fiche fautive, valeurs passées à `jq` par fichier.

### Hors périmètre

- Les éléments du correctif d'origine écartés, listés dans Décisions.

## Invariants

- Sortie du hook identique à l'octet près à celle de v1.31.1 (mesuré sur 226 fiches réelles, Bash 3.2 et 5.3), plafond de 9 500 octets compris.
- Index identique à l'octet près hors `generated_at` ; avertissements identiques.
- Chaque outil garde un repli qui lance la commande d'avant quand Bash est trop ancien ou l'entrée inattendue.
- Le hook n'attend jamais le journal de pertinence : la réponse part d'abord. Un journal perdu ou en retard ne change pas la réponse en cours. Journal coupé (`AI_CONTEXT_RELEVANCE_DISABLED=1`) : aucun programme ne survit à la réponse.
- Un chemin POSIX reçu par un hook est traité comme avant ; seules les formes `C:\…`, `C:/…` et `\\serveur\…` sont rattachées au dépôt.

## Comportement attendu

- Hook `features-for-path.sh`, maillage de 226 fiches, édition couverte par deux fiches : 126 programmes en v1.31.1, 37 avec ce report sous Bash 5.3, 53 sous Bash 3.2 (mesure du 2026-12-16, macOS).
- Fin de tour sans fiche modifiée : aucune reconstruction (auparavant deux par tour).

## Contrats

- `AI_CONTEXT_JOBS` (variable d'environnement, entier de 1 à 64) : nombre de parts des contrôles de livraison. Par défaut, le nombre de processeurs, plafonné à 8.
- Sortie d'un contrôle découpé : même contenu et même ordre qu'avant sur chacun des deux flux ; les messages d'erreur d'une part suivent sa sortie normale.
- Consomme `aic-shell/detached-background-refresh` (`core/aic-shell-detached-index-refresh`) ; le marqueur garde son nom et son emplacement.
- `AI_CONTEXT_LAZY_SCHEMA_ENUMS=1` (interne, posé par les hooks) et `AI_CONTEXT_INDEX_YQ_ARGS_BYTES` (réglage de test) ne sont pas des clés de configuration.

## Décisions

- 2026-12-16 — **Moratoire bash** : environ 400 lignes ajoutées au moteur, toutes en remplacement de commandes existantes et sans nouvelle logique de parsing, sauf `_aic_feature_index_quick_fresh` (comparaison de dates et de liste, sans parsing YAML) ; justifiées par un coût mesuré de 0,2 à 5 s par programme sous Git Bash.
- 2026-12-16 — **Réutiliser plutôt que créer** (`.ai/rules/utility-reuse.md`) : le correctif d'origine ajoutait un second plan de correspondance et un second chemin complet du hook ; le modèle a déjà `_compile_feature_matcher_plan` et un chemin unique. Un second chemin s'était d'ailleurs déjà écarté de v1.31.1 : il ignorait le plafond de 9 500 octets (sortie mesurée à 10 646 octets).
- 2026-12-16 — **Écartés du report**, faute de justification suffisante dans le modèle ou par risque : lecteur JSON du payload et encodeur JSON écrits en bash (un `jq` suffit, analyse de 1,2 s mesurée pour un payload de 2 Mo), réparation UTF-8 en bash, CRC `cksum` en bash, lecteur bash du journal de pertinence, ajout direct au journal de pertinence, plan précalculé sur disque et mode `--plan-only`, lecture groupée awk sans `yq` (troisième lecteur YAML à maintenir identique aux deux autres ; identique sur 226 fiches réelles, 0,55 s contre 20,6 s), intervalle de 60 s entre deux contrôles de fraîcheur, reconstruction de fin de tour détachée et relecture des `touches:` par `yq` dans `auto-progress.sh`.
- 2026-12-16 — **Prudence** : la reconstruction de fin de tour reste synchrone ; la rendre détachée est un arbitrage du propriétaire (gain sous Git Bash, index possiblement périmé après le tour).

- 2026-12-27 — **Grand maillage : réduire les données lues par bash, sans plan sur disque.** Sur 745 fiches et 10 340 motifs, le hook prenait 3,8 à 10 s pour une limite de 3 s : `feature_lookup` cherchait chaque clé dans la table de toutes les fiches, et `path_matches_touch` tournait une fois par motif. Le `jq` qui lit l'index écarte maintenant les motifs sans joker qui ne couvrent pas le chemin (103 motifs restants sur 10 340), et la table ne contient plus que les fiches retenues et leurs dépendances. Candidats examinés (`.ai/rules/utility-reuse.md`) : `_compile_feature_matcher_plan` (compile tous les motifs, plus lent pour un seul chemin), plan précalculé sur disque écarté le 2026-12-16. Choix : **étendre** les fonctions existantes. Le plan sur disque reste écarté : il n'est plus nécessaire.
- 2026-12-27 — **Bash 3.2** : `${texte//motif/}` est quadratique ; sur 100 Ko, compter les blocs de code prenait plus de 7 s. Le compte se fait ligne par ligne (`_ft_fences_even`), et les fins de ligne Windows passent par `tr`.
- 2026-12-28 — **Répondre avant d'écrire le journal.** Constat : sous Windows, le cas « grand maillage » a échoué dans 6 des 11 passages GitHub où il s'est joué (3 s quatre fois, 5 s et 12 s), avec le même code du hook ; 17 des 36 programmes lancés par un appel servaient au journal. Candidat examiné : `_detach_background` (`_lib.sh`), non retenu : il lance un programme de plus et n'accepte qu'une commande, alors qu'un simple sous-shell suffit à un journal dont une ligne peut se perdre. Protection à laquelle on renonce : un arrêt du groupe de processus emporte ce journal, jamais la réponse. Limite de 3 s inchangée.

- 2026-12-29 — **Découper plutôt qu'ajouter un lecteur** : l'index sans `yq` passe par le même découpage ; la lecture groupée awk du correctif de BOB V2 reste écartée (troisième lecteur YAML). Candidats examinés (`.ai/rules/utility-reuse.md`) : aucun découpage n'existait hors du lanceur de tests. Nouvelle fonction unique dans `_lib.sh`, environ 70 lignes.
- 2026-12-29 — **`check-links --copies` relisait tout pour chaque règle** : l'index complet (2 Mo) et le texte de toutes les fiches. L'index est réduit aux champs utiles et le texte réuni une fois. Une relecture de règle n'est plus faite deux fois.
- 2026-12-29 — Défaut trouvé en comparant : `check-features.sh` s'arrêtait sans message à la première fiche sans `scope:` ou sans `id:` ; il la signale et continue.

## Validation

- Essai réel (2026-12-29, Claude Code sur macOS, dépôt jetable) : un fichier couvert et un fichier non couvert modifiés par l'outil Edit, une ligne `inject` écrite pour chacun. Un seul essai ; Windows non essayé.
- Réponse avant le journal (2026-12-28, macOS, Bash 5.3) : sortie identique octet pour octet ; 19 programmes avant la réponse au lieu de 36 ; durée médiane de 675 à 560 ms sur le cas « grand maillage », neuf essais alternés. Le test remplace le journal par un script qui attend un feu vert : il échoue sur l'ancien hook. Le cas « 5 bis » mesure en millisecondes dès Bash 5 : `SECONDS` lisait parfois 3 pour 2,1 s réelles.
- Contrôles de livraison (2026-12-29, macOS, copie des 752 fiches et 304 règles signées de BOB V2) : sorties identiques octet pour octet avant et après, sous Bash 3.2 et 5.3 pour les fiches, la documentation et les liens. `check-features` 50 s → 4 s, `check-feature-docs` 58 s → 4 s, pages d'index 25 s → 4 s, `check-links --copies --reviews` 639 s → 55 s, index sans `yq` 76 s → 16 s. Programmes par fiche : `check-features` 46 → 13, `check-feature-docs` environ 100 → 8 ; par règle, copies 112 → 56.
- `tests/unit/test-controles-par-parts.sh` : même résultat avec 1 et 5 parts, code d'une part en échec, interruption, nombre de programmes borné. **Aucune mesure sous Windows.**
- Grand maillage (2026-12-27, macOS) : 18 chemins sur 745 fiches réelles, sortie identique octet pour octet avant et après sous Bash 3.2 et 5.3 ; 0,3 à 0,8 s par appel. Le cas « 5 bis » du test (1 200 fiches, 18 000 motifs) prend 5 s avec l'ancien code et échoue ; le tri préalable est comparé à `path_matches_touch` sur 19 motifs et 9 chemins.
- `tests/unit/test-hooks-sans-sous-processus.sh` (Bash 3.2 et 5.3) : outils contre les commandes remplacées, chemins Windows simulés, contrôle rapide de fraîcheur, marqueur au pid mort ou vivant, sortie et nombre de programmes du hook, fin de tour. Sur les scripts v1.31.1, quatre vérifications échouent : chemin Windows, date de l'index journalisée, nombre de programmes, reconstruction d'un index frais.
- `tests/unit/test-build-feature-index-batch.sh` : fiche illisible et ligne `--- x` isolées sans repli global, paquets d'une seule fiche ; échoue sur v1.31.1.

## Risques

- Le comportement sous Windows et Git Bash n'est pas testé ici : un dossier nommé `C:` simule le préfixe de lecteur.
- Sur un poste où démarrer `bash` coûte plusieurs secondes, un hook de 3 s peut encore échouer : le correctif d'origine le constatait aussi avec zéro programme lancé.
- La borne Bash 5.1 du contrôle rapide est prudente : seules les versions 3.2 (comparaison à la seconde) et 5.3 (sous la seconde) ont été mesurées.
- Deux reprises simultanées d'un marqueur au pid mort peuvent encore lancer deux reconstructions (fenêtre étroite, déjà présente avant).

- Sous Windows, le cas « grand maillage » a réussi aux deux passages GitHub de la correction (2026-12-29) ; deux passages seulement, durée non affichée : les passages à 5 et 12 s, sur une machine qui joue quatre tests à la fois, peuvent se reproduire.
- Sous Windows, le journal en arrière-plan garde le dossier du projet occupé un court instant après la réponse : effacer ce dossier juste à ce moment peut échouer. La survie du journal après la fin du hook n'y est pas vérifiée non plus.

## Cross-refs

`core/aic-shell-detached-index-refresh`, `core/feature-index-cache`, `core/session-injection-dedup`, `workflow/auto-worklog`.

## Historique / décisions

- 2026-12-16 : création ; report réduit et corrigé du changeset TFVC 40866 (BOB V2, 2026-12-14).
- 2026-12-28 : réponse du rappel rendue avant l'écriture du journal de pertinence.
- 2026-12-27 : rappel des fiches sous 1 s sur un grand maillage ; lecture de `tf status` sans programme par ligne (`_vcs.sh`).
- 2026-12-29 : contrôles de livraison allégés et découpés en parts, après un signalement de BOB V2 sous Git Bash.
