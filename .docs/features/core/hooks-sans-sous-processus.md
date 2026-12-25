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
touches_shared:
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
  step: "report dans le modèle du correctif local de BOB V2 (changeset TFVC 40866), réduit et corrigé ; tests verts sous Bash 3.2 et 5.3"
  blockers: []
  resume_hint: "arbitrages du propriétaire (voir Décisions) ; mesure sous Git Bash chez un consommateur après copier update"
  updated: 2026-12-16
---

# Hooks d'édition et index des fiches sous Git Bash, avec peu de programmes lancés

## Résumé

Sous Git Bash, lancer un programme coûte de 0,2 à 5 s sur certains postes (mesures du 2026-12-12 chez un consommateur). Les hooks d'édition, limités à 3 s, en lançaient plus d'une centaine par appel et étaient interrompus à chaque édition ; une fiche au YAML illisible renvoyait toute la reconstruction de l'index au traitement fiche par fiche. Un correctif local (changeset TFVC 40866 de BOB V2, environ 2 300 lignes) a été écrit sur v1.31.0. Cette fiche porte dans le modèle la partie de ce correctif qui garde un seul chemin de code, sans changer le contenu de l'index ni le texte injecté.

## Objectif

Moins de programmes lancés par appel de hook et en fin de tour, sur toutes les plateformes, à sortie identique ; chemins Windows reconnus ; reconstruction groupée robuste à une fiche illisible et à la limite de 32 Ko de la ligne de commande Windows.

## Périmètre

### Inclus

- `_lib.sh` : outils `_aic_*_to` sans sous-processus (dossier d'un script, longueur en octets, lecture d'un fichier, horodatage, jeton d'état, chemin relatif au dépôt, lecture du payload en un seul `jq`), listes du schéma lues par un seul `jq` et à la demande dans les hooks, conversion des motifs `touches:` sans sous-shell, contrôle rapide de fraîcheur (Bash 5.1 et plus), marqueur de reconstruction qui porte le pid du constructeur.
- `features-for-path.sh` : table des fiches lue une fois, longueurs et extraits lus en bash, chemin Windows, contrôle rapide de fraîcheur en mode hook, date de l'index réel dans le journal de pertinence.
- `auto-worklog-log.sh`, `fiche-consolidation-nudge.sh` : en-tête et payload sans sous-processus superflu, chemin Windows.
- `auto-worklog-flush.sh`, `auto-progress.sh` : la fin de tour ne reconstruit l'index que s'il est périmé (contrôle complet), toujours en synchrone.
- `build-feature-index.sh` : `yq` par paquets bornés, paquet refusé coupé jusqu'à isoler la fiche fautive, valeurs passées à `jq` par fichier.

### Hors périmètre

- Les éléments du correctif d'origine écartés, listés dans Décisions.

## Invariants

- Sortie du hook identique à l'octet près à celle de v1.31.1 (mesuré sur 226 fiches réelles, Bash 3.2 et 5.3), plafond de 9 500 octets compris.
- Index identique à l'octet près hors `generated_at` ; avertissements identiques.
- Chaque outil garde un repli qui lance la commande d'avant quand Bash est trop ancien ou l'entrée inattendue.
- Un chemin POSIX reçu par un hook est traité comme avant ; seules les formes `C:\…`, `C:/…` et `\\serveur\…` sont rattachées au dépôt.

## Comportement attendu

- Hook `features-for-path.sh`, maillage de 226 fiches, édition couverte par deux fiches : 126 programmes en v1.31.1, 37 avec ce report sous Bash 5.3, 53 sous Bash 3.2 (mesure du 2026-12-16, macOS).
- Fin de tour sans fiche modifiée : aucune reconstruction (auparavant deux par tour).

## Contrats

- Consomme `aic-shell/detached-background-refresh` (`core/aic-shell-detached-index-refresh`) ; le marqueur garde son nom et son emplacement.
- `AI_CONTEXT_LAZY_SCHEMA_ENUMS=1` (interne, posé par les hooks) et `AI_CONTEXT_INDEX_YQ_ARGS_BYTES` (réglage de test) ne sont pas des clés de configuration.

## Décisions

- 2026-12-16 — **Moratoire bash** : environ 400 lignes ajoutées au moteur, toutes en remplacement de commandes existantes et sans nouvelle logique de parsing, sauf `_aic_feature_index_quick_fresh` (comparaison de dates et de liste, sans parsing YAML) ; justifiées par un coût mesuré de 0,2 à 5 s par programme sous Git Bash.
- 2026-12-16 — **Réutiliser plutôt que créer** (`.ai/rules/utility-reuse.md`) : le correctif d'origine ajoutait un second plan de correspondance et un second chemin complet du hook ; le modèle a déjà `_compile_feature_matcher_plan` et un chemin unique. Un second chemin s'était d'ailleurs déjà écarté de v1.31.1 : il ignorait le plafond de 9 500 octets (sortie mesurée à 10 646 octets).
- 2026-12-16 — **Écartés du report**, faute de justification suffisante dans le modèle ou par risque : lecteur JSON du payload et encodeur JSON écrits en bash (un `jq` suffit, analyse de 1,2 s mesurée pour un payload de 2 Mo), réparation UTF-8 en bash, CRC `cksum` en bash, lecteur bash du journal de pertinence, ajout direct au journal de pertinence, plan précalculé sur disque et mode `--plan-only`, lecture groupée awk sans `yq` (troisième lecteur YAML à maintenir identique aux deux autres ; identique sur 226 fiches réelles, 0,55 s contre 20,6 s), intervalle de 60 s entre deux contrôles de fraîcheur, reconstruction de fin de tour détachée et relecture des `touches:` par `yq` dans `auto-progress.sh`.
- 2026-12-16 — **Prudence** : la reconstruction de fin de tour reste synchrone ; la rendre détachée est un arbitrage du propriétaire (gain sous Git Bash, index possiblement périmé après le tour).

## Validation

- `tests/unit/test-hooks-sans-sous-processus.sh` (Bash 3.2 et 5.3) : outils contre les commandes remplacées, chemins Windows simulés, contrôle rapide de fraîcheur, marqueur au pid mort ou vivant, sortie et nombre de programmes du hook, fin de tour. Sur les scripts v1.31.1, quatre vérifications échouent : chemin Windows, date de l'index journalisée, nombre de programmes, reconstruction d'un index frais.
- `tests/unit/test-build-feature-index-batch.sh` : fiche illisible et ligne `--- x` isolées sans repli global, paquets d'une seule fiche ; échoue sur v1.31.1.

## Risques

- Le comportement sous Windows et Git Bash n'est pas testé ici : un dossier nommé `C:` simule le préfixe de lecteur.
- Sur un poste où démarrer `bash` coûte plusieurs secondes, un hook de 3 s peut encore échouer : le correctif d'origine le constatait aussi avec zéro programme lancé.
- La borne Bash 5.1 du contrôle rapide est prudente : seules les versions 3.2 (comparaison à la seconde) et 5.3 (sous la seconde) ont été mesurées.
- Deux reprises simultanées d'un marqueur au pid mort peuvent encore lancer deux reconstructions (fenêtre étroite, déjà présente avant).

## Cross-refs

`core/aic-shell-detached-index-refresh`, `core/feature-index-cache`, `core/session-injection-dedup`, `workflow/auto-worklog`.

## Historique / décisions

- 2026-12-16 : création ; report réduit et corrigé du changeset TFVC 40866 (BOB V2, 2026-12-14).
