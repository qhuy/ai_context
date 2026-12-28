---
id: required-commit-trailers
scope: workflow
title: Lignes contractuelles requises dans les commits
status: done
type: feature
description: "Permettre à un projet d'exiger des préfixes de lignes dans chaque message de commit via le hook commit-msg."
depends_on:
  - workflow/git-hooks
touches:
  - .ai/scripts/check-commit-features.sh
  - template/.ai/scripts/check-commit-features.sh.jinja
  - tests/unit/test-required-commit-trailers.sh
  - docs/variables.md
keywords:
  - exiger une ligne Co-Authored-By dans chaque commit
  - vérifier mécaniquement l'attribution d'un commit
  - refuser un commit sans trailer contractuel
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: false
    observability: false
progress:
  phase: done
  step: "contrôle optionnel livré, gate complète verte"
  blockers: []
  resume_hint: "Reprise du 2026-12-21 close (lecture du réglage en échec : commit refusé) ; aucune action ; configurer la clé project-owned dans les dépôts qui exigent des lignes contractuelles"
  updated: 2026-12-21
---

# Lignes contractuelles requises dans les commits

## Résumé

Un dépôt peut déclarer les préfixes de lignes qui doivent figurer dans chaque message de commit. Le hook `commit-msg` refuse explicitement un message incomplet ; un dépôt sans configuration garde le comportement actuel.

## Objectif

Rendre mécaniquement vérifiables les consignes d'attribution ou de traçabilité portées par les lignes finales d'un commit.

## Périmètre

### Inclus

- La clé optionnelle `delivery.required_commit_trailers`, liste YAML de préfixes littéraux.
- La lecture par `project_config_list` depuis `.ai/project/config.yml`, puis `.ai/config.yml`.
- Le contrôle du message complet reçu par le vrai hook Git `commit-msg`.
- Un refus qui nomme chaque préfixe absent.

### Hors périmètre

- L'ajout automatique d'une ligne dans le message.
- La validation de la valeur située après le préfixe.
- La vérification anticipée du hook agent, qui ne dispose pas toujours du message final complet.

## Invariants

- Clé absente ou liste vide : aucun contrôle supplémentaire.
- Chaque préfixe configuré doit commencer une ligne distincte du message complet.
- La validation Conventional Commits, la règle `feat:` et la fraîcheur documentaire gardent leur ordre et leur comportement.

## Décisions

- Recherche effectuée avec `features-search.sh` sur « commit message trailers attribution delivery hook », `docs-search.sh` sur `commit-msg`, puis recherche ciblée dans `.ai/scripts/_lib.sh` et les tests. Le helper `project_config_list` existe déjà : choix **réutiliser**, sans nouvelle capacité ni nouveau helper. La racine canonique reste `.ai/scripts` selon `.ai/project/utility-roots.json`.
- Le contrôle est exécuté seulement quand le script reçoit un fichier de message, contrat du vrai hook `commit-msg`. L'extraction best-effort du hook agent ne représente pas forcément le message final et ne peut donc pas prouver l'absence d'une ligne.
- Le préfixe est comparé littéralement au début d'une ligne. Le projet reste libre d'exiger `Co-Authored-By:` ou un préfixe plus précis.

## Comportement attendu

Avec `delivery.required_commit_trailers: ['Co-Authored-By:']`, un commit dont le message complet contient une ligne commençant par `Co-Authored-By:` passe les contrôles existants. Sans cette ligne, le hook refuse le commit et affiche le préfixe manquant. Sans clé, ou avec une liste vide, aucun nouveau refus n'apparaît.

## Contrats

- Entrée : liste YAML bloc `delivery.required_commit_trailers` dans la configuration projet prioritaire ou la configuration commune.
- Sortie en succès : aucun texte supplémentaire, code 0 si les autres contrôles passent.
- Sortie en échec, préfixe absent : code 1, message explicite et liste des préfixes absents.
- Lecture du réglage en échec : si la lecture du réglage échoue (fichier de configuration présent mais illisible), un message qui nomme `delivery.required_commit_trailers` s'affiche aussitôt ; les contrôles suivants tournent quand même et peuvent refuser avec leur propre message ; sinon le commit est refusé à la fin du script, code 1.
- La comparaison est sensible à la casse et porte sur le début exact d'une ligne.

## Validation

- Clé absente : message valide accepté.
- Liste vide : message valide accepté.
- Liste présente et tous les préfixes satisfaits : message accepté.
- Liste présente et un préfixe manquant : message refusé, préfixe nommé.
- Clé absente d'un fichier présent : message valide accepté.
- Lecture du réglage en échec : voir Contrats.
- Parité stricte entre le script dogfood et son miroir Jinja.

## Risques

- Un préfixe mal orthographié dans la configuration bloque tous les commits ; le message de refus donne la correction attendue.
- Une analyse anticipée de commande ne voit pas toujours le corps final ; elle est volontairement exclue du nouveau contrôle.

## Cross-refs

- `workflow/git-hooks` fournit le hook Git qui délègue au script contrôlé ici.

## Historique / décisions

- 2026-11-17 : `docs/variables.md` étendu (clés `context.*`) ; règles de trailers inchangées.
- 2026-10-05 : contrat initial issu du lot B du chantier d'amélioration `aic-dev`.
- 2026-10-05 : implémentation dans `check-commit-features.sh`, miroir Jinja et référence de configuration ajoutés ; tests ciblés verts.
- 2026-10-05 : clôture après suite unitaire, smoke, non-régression, parités, contrôles structurels, fraîcheur staged et shellcheck complets verts.
- 2026-11-01 (HANDOFF core → `core/feature-index-cache`, correctif des hooks qui dépassent leur délai) : `check-commit-features.sh` (+ jinja) : réutilise l'index en cache s'il est frais ; contrôle des trailers inchangé. Contrôles : `test-hook-index-bounded-refresh.sh`, mesure avant/après sur copie de bob-cadrage.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`) : `check-commit-features.sh` gagne le contrôle de déclaration des règles métier du lot indexé ; la vérification des mentions obligatoires du message n'est pas modifiée.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, revue du lot) : le contrôle de déclaration lit la version de travail : une fiche indexée dont la version de travail diffère est refusée ; une erreur du contrôle arrête le commit au lieu de l'autoriser en silence.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, reprise de la conception du verdict) : le contrôle de déclaration décide sur le code de retour de `knowledge.sh` (0, 10, 11), jamais sur un texte ; au commit il juge l'index git (fiches du lot et références locales) ; une lecture de l'index qui échoue arrête le commit.
- 2026-12-18 (traversée par `workflow/rangement-regles-metier-et-decisions`, cinquième passe) : `.ai/scripts/check-commit-features.sh` touché pour le contrôle de déclaration des règles métier (au commit, configuration, fiches et hub du dépôt courant lus dans l'index) ; sans changement du comportement de cette fiche.
- 2026-12-20 (traversée par `core/aic-surface-canonical`, contrôles des règles, lot 2) : `check-commit-features.sh` (et miroir) refuse au commit une clé secrète de forme connue dans une ligne ajoutée ; la vérification des mentions obligatoires, qui passe avant, n'est pas modifiée.
- 2026-12-20 (traversée par `core/aic-surface-canonical`, contrôles des règles, lot 2, réserve de la relecture) : une clé secrète qui contient `0000`, `1234` ou `abcd` est refusée ; seuls `xxxx`, `EXAMPLE` et `FAKE` marquent un exemple, comme la documentation le disait déjà. Comportement de cette fiche inchangé.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, barrière au commit) : `check-commit-features.sh` appelle la barrière de livraison en dernier ; miroirs alignés, comportement de cette fiche inchangé.
- 2026-12-20 (traversée par `quality/review-evidence-gate`, lot « lecteur de configuration », décision du mainteneur « Oui, le lecteur d'abord ») :
  `check-commit-features.sh` refuse le commit quand la barrière est en panne et que son réglage ne se lit pas. Constat
  laissé hors du lot : la lecture de `delivery.required_commit_trailers` (`done < <(project_config_list …)`) masque une
  lecture en échec, et le commit passe alors sans les mentions exigées ; la ligne d'erreur du lecteur s'affiche. À suivre
  à part.
- 2026-12-21 (reprise, lot « mentions obligatoires : lecture en échec ») : le constat du 2026-12-20 est corrigé ; le refus est prononcé à la fin du script, pour que les contrôles suivants gardent leurs messages ; règle dans Contrats, « Lecture du réglage en échec ». Passage de relais confirmé par l'utilisateur pour ce seul lot :

  ```
  HANDOFF
    from_scope: workflow
    to_scope: core, quality
    status: prêt
    files_touched: [.ai/scripts/check-commit-features.sh, template/.ai/scripts/check-commit-features.sh.jinja]
    pending: []
    risks: [accord limité à ce lot : deux endroits du script (la lecture du réglage et le refus juste avant la sortie finale), son miroir et les traces exigées]
  ```

  Question du pilote : « Confirmes-tu le passage de relais du périmètre workflow vers core et quality pour le lot des mentions obligatoires du message de commit, ou préfères-tu attendre la fin du lot en cours ? » Réponse : « Oui, je confirme ».
- 2026-12-22 — surface traversée : préparation de la version 2.0.0 (docs/variables.md) ; aucun changement de comportement de cette fiche.
- 2026-12-25 (demande de Huy, « réparer les vérifications », porté par `workflow/git-hooks`) : `check-commit-features.sh` rend 2 au lieu de 1 quand Claude l'appelle, seul code qui bloque une commande dans Claude Code ; en hook Git et en appel explicite, le code 1 et les règles de cette fiche ne changent pas.
- 2026-12-28 (traversée par `quality/review-evidence-gate`) : `check-commit-features.sh`, en hook Claude, note quatre gestes qui contournent la supervision au journal de la barrière ; les règles de cette fiche et les codes de retour ne changent pas.
