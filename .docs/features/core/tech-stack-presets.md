---
id: tech-stack-presets
scope: core
title: Presets techniques par scope (Go, Expo) et socle commun
keywords:
  - une seule techno par scope back et front
  - preset Go back performant peu cher à héberger
  - preset Expo application mobile App Store Play Store
  - back_tech front_tech remplacent tech_profile
  - tech_profile déprécié sans perte des réponses existantes
  - ajouter une stack sans combinaison par paire
  - socle commun sécurité modularité maintenabilité performance réutilisabilité
  - structure des dossiers architecture quality gate par techno
  - protocole d'authentification partagé back et front stack-auth
status: done
type: feature
description: "Deux questions Copier back_tech et front_tech (une techno par scope) remplacent tech_profile ; presets Go et Expo, socle commun des presets et protocole d'authentification partagé."
depends_on:
  - core/template-engine
  - core/preset-ds-skeletons
touches:
  - copier.yml
  - template/.ai/rules/tech-go.md.jinja
  - template/.ai/rules/tech-expo.md.jinja
  - template/.ai/rules/tech-dotnet.md.jinja
  - template/.ai/rules/tech-react.md.jinja
  - template/.ai/rules/stack-fullstack-dotnet-react.md.jinja
  - template/.ai/rules/stack-auth.md.jinja
  - template/.cursor/rules/front.mdc.jinja
  - tests/unit/test-tech-stack-presets.sh
  - template/.ai/index.md.jinja
  - template/README_AI_CONTEXT.md.jinja
  - .github/workflows/copier-floor.yml
touches_shared:
  - examples/*.yml
  - docs/variables.md
  - README.md
  - MIGRATION.md
  - CHANGELOG.md
  - tests/smoke-test.sh
  - tests/unit/test-surface-manifest.sh
  - .ai/scripts/check-dogfood-drift.sh
  - CONTRIBUTING.md
  - RELEASE.md
external_refs:
  frame: .docs/frames/2026-11-25-presets-tech-go-expo.md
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
  resume_hint: "feature clôturée le 2026-12-21"
  updated: 2026-12-21
---

# Presets techniques par scope (Go, Expo) et socle commun

## Résumé

Un projet généré choisit une techno pour son scope `back` et une pour son scope `front`. Deux presets s'ajoutent : Go pour un back performant et peu cher à héberger, Expo pour une application iOS, iPadOS, Android et web publiable sur les stores. Les quatre presets suivent un même socle de dix sections et partagent un protocole d'authentification. `tech_profile` reste accepté mais déprécié.

## Objectif

`tech_profile` aplatit déjà « une techno back × une techno front » en une liste unique (`copier.yml:200-209`). Chaque nouvelle techno imposerait une valeur par combinaison. Séparer la question par scope rend l'ajout linéaire et explicite la règle « une seule techno par scope ».

## Périmètre

### Inclus

- Questions `back_tech` (`none`, `dotnet`, `go`) et `front_tech` (`none`, `react`, `expo`), posées si le profil porte le scope (`backend`, `fullstack`) ou peut le porter (`custom`), si l'ancien `tech_profile` impliquait la techno, ou si une valeur est fournie.
- Défauts dérivés de `tech_profile` pour ne perdre aucune réponse existante.
- Presets `tech-go.md` et `tech-expo.md`.
- Socle commun des quatre presets (demande du 2026-11-25) : Stack déclarée, Architecture, Structure des dossiers, Modularité, Réutilisabilité, Maintenabilité, Sécurité, Performance, Interdits explicites, Quality gate. `tech-dotnet.md` et `tech-react.md` sont réorganisés sur ce socle, règles conservées.
- Protocole d'authentification partagé `stack-auth.md` (demande du 2026-11-25) : le back l'implémente, le front s'y branche. Règles seulement.
- Rendu conditionnel des règles tech, du contrat fullstack (.NET + React) et des squelettes DS (React et Expo) sur les nouvelles questions.
- Documentation, exemples, smoke-test et note de migration.

### Hors périmètre

- Preset Python ou autre techno.
- **Code applicatif** : cette fiche ne livre que des règles. Le code de départ (back avec authentification, front branché) est décidé et cadré dans `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`, lots 1 à 12.
- Contrat d'API Go ↔ Expo au-delà de l'authentification (équivalent de `stack-fullstack-dotnet-react`).
- Profil de scopes « front seul ».
- Retrait de `tech_profile` (prévu dans une version majeure ultérieure).
- Règles Cursor `.mdc` ou skills spécifiques par techno.

### Granularité / nommage

L'id nomme le livrable : presets techniques sélectionnés par scope.

## Invariants

- Une réponse `tech_profile` existante garde tous ses fichiers de règles, sans réponse supplémentaire ni `.rej`, à la création comme après `copier update`. Elle reçoit en plus `stack-auth.md`.
- Aucune règle tech n'est rendue pour `back_tech=none` et `front_tech=none`.
- Tout preset `tech-*.md` porte les dix sections du socle, dans l'ordre, et renvoie à `stack-auth.md` et `utility-reuse.md`.
- Une valeur de `back_tech` ou `front_tech` ne combine jamais deux technos.
- Les fichiers tech restent chargés à la demande, jamais en Pack A.

## Décisions

- 2026-11-25 — Une seule techno par scope (décision humaine). Écarte le choix multiple, qui exposait les projets existants à une perte silencieuse : Copier remplace une réponse stockée hors `choices` par le défaut (`copier.yml:229-236`).
- 2026-11-25 — Go : paquet par domaine métier (`cmd/`, `internal/<domaine>/`), bibliothèque standard HTTP, `pgx` + `sqlc`, binaire statique. Clean Architecture + CQRS écartée : couches sans gain en Go.
- 2026-11-25 — Expo : organisation par feature alignée sur `tech-react`, workflow géré, EAS Build/Submit/Update. Reprise de l'existant jugée pertinente : hiérarchie `ui/primitives|common|partials`, registry de composants, seuils de tests.
- 2026-11-25 — **Bump MINOR, justification (moratoire de surface)** : deux questions ajoutées à défaut sûr (`none`), aucune valeur retirée. `tech_profile` reçoit un `when` et des libellés « déprécié » ; ses quatre valeurs restent valides et rendent un sur-ensemble de leurs fichiers antérieurs. Ce `when` est le seul changement d'un élément gelé : il ne refuse aucune entrée auparavant acceptée (réponse stockée et `--data` prouvés par test). À confirmer par le mainteneur avant publication.
- 2026-11-25 — `tech_profile` n'est ni masqué par `when: false` ni laissé posé à tous. Essais sur Copier 9.19.1 : `when: false` efface la réponse stockée (perte des règles) ; un `when` qui relit sa propre valeur garde la réponse des projets existants et cache la question aux nouveaux. `ask: false` écarté : trop récent pour `_min_copier_version: 9.0.0`.
- 2026-11-25 — `back_tech` et `front_tech` sont posées selon le profil de scopes, l'ancien `tech_profile` ou une valeur déjà fournie. Ce dernier cas répond à un piège constaté : la réponse d'une question sautée n'est pas stockée et disparaîtrait à l'update suivant.
- 2026-11-25 — Les `_exclude` retombent sur `tech_profile` quand la question n'est pas définie. Constat : `copier update` rejoue l'ancienne version du template avec les `_exclude` de la nouvelle ; sans repli, les règles tech d'un projet existant sortaient en `.rej`.
- 2026-11-25 — Authentification : un protocole unique et agnostique (`stack-auth.md`) plutôt qu'un contrat par paire de technos. Authorization Code + PKCE, jeton d'accès court à clé asymétrique, rotation du jeton de rafraîchissement, cookie `HttpOnly` sur le web, trousseau sécurisé sur mobile. Références : RFC 9700, 7636, 8252, 6750, 9457, OWASP ASVS et MASVS.
- 2026-11-25 — Un preset peut être rendu sans son scope (`custom`, valeur forcée, ancien `tech_profile` en `minimal`) : comportement hérité de `tech_profile`, conservé. Les règles citent donc un fichier qui existe toujours : `back.md`, `front.md` ou `security.md` si le scope est rendu, sinon `core.md` ; les chemins de fiche portent `docs_root`. Constat de la revue adverse du 2026-11-25, corrigé et verrouillé par test.
- 2026-11-25 — Expo sur le web : `expo-secure-store` n'y existe pas ; la session passe par cookie `HttpOnly`, avec une implémentation de `lib/auth/` par plateforme.
- 2026-11-26 — Format d'erreur unique (constat majeur de la revue Codex) : `stack-auth.md` fixe `application/problem+json` avec `type`, `title`, `status`, `code` toujours présents, `detail` et `errors` facultatifs ; le contrat `.NET`–React abandonne son format concurrent `code`, `message`, `details` et renvoie à ce format, le message affichable étant choisi par le front à partir de `code`. Verrouillé par `test-tech-stack-presets.sh` (rendu dotnet×react).
- 2026-11-26 — Plancher Copier (constat mineur de la revue Codex) : workflow CI `copier-floor` (`.github/workflows/copier-floor.yml`, fichier propre à cette fiche pour ne pas co-écrire la CI du périmètre `quality`) qui rejoue `test-tech-stack-presets.sh` sur la version `_min_copier_version` (9.0.0) plutôt que relever le minimum sans preuve ; un échec impose de corriger la compatibilité ou de relever le minimum avec une note de migration.
- 2026-12-21 — Blocage « CI GitHub non démarrée (facturation du compte en échec) : workflow copier-floor jamais exécuté » levé par une preuve rejouée sur le poste (décision humaine). Question du pilote : « Que fait-on du blocage ancien de la fiche des presets techniques : le lever par une preuve rejouée ici, ou ne rien faire ? » Réponse de l'utilisateur : « Lever le blocage ». Preuve : `copier.yml:11` déclare `_min_copier_version: "9.14.3"` (plancher relevé de 9.0.0 le 2026-11-26, `ce136dca`, raison dans `CHANGELOG.md`) ; `copier --version` répond `copier 9.14.3`, exactement le plancher, sans installation ; `bash tests/unit/test-tech-stack-presets.sh`, entrée fermée et borné à 900 s, rend 0 en 4 min 39 s, 18 groupes de vérifications verts, aucune ligne « volets rendu ignorés ». C'est ce que le job `copier-floor` devait prouver. Limite acceptée : preuve sur macOS seulement ; Linux et Windows non vérifiés ; le job `copier-floor` n'a jamais été exécuté.
- 2026-11-25 — Utilitaire : aucun script runtime créé. Le contrôle du socle vit dans un test unitaire (`tests/unit/test-tech-stack-presets.sh`), pas dans le moteur bash livré aux consommateurs.

## Comportement attendu

- `back_tech=go`, `front_tech=expo` → `.ai/rules/tech-go.md` et `.ai/rules/tech-expo.md` rendus et listés dans `.ai/index.md`.
- `back_tech=dotnet`, `front_tech=react` → rendu identique à l'ancien `fullstack-dotnet-react`.
- Ancien `tech_profile=react-next` sans nouvelle réponse → règles React et squelettes DS rendus.
- Dès qu'une techno est choisie → `.ai/rules/stack-auth.md` rendu et listé dans `.ai/index.md`.

## Contrats

- Questions Copier publiques : `back_tech`, `front_tech` ; `tech_profile` déprécié mais valide.
- Fichiers rendus : `.ai/rules/tech-{dotnet,go,react,expo}.md`, `.ai/rules/stack-auth.md`, `.ai/rules/stack-fullstack-dotnet-react.md`, `docs/design-system-registry.md`, `docs/atomic-design-map.md`.
- Socle des presets : dix sections ordonnées, contrôlées par `tests/unit/test-tech-stack-presets.sh`.

## Validation

- `tests/unit/test-tech-stack-presets.sh` : socle des presets ; matrice `back_tech × front_tech` (go×expo, dotnet×react, go×react, back seul, aucune, valeur forcée sur question sautée) ; compatibilité `tech_profile` à la création ; quatre scénarios `copier update` v1.20.0 → candidate en deux passes (aucun `.rej`, règles et réponses conservées).
- Smoke étape 28 : rendus `tech_profile` hérités inchangés + cas go×expo.
- `check-dogfood-drift.sh` : profil go×expo rendu et vérifié.
- Format d'erreur unique : rendu dotnet×react, `stack-auth.md` et le contrat de paire portent les mêmes champs `problem+json`, aucun champ concurrent (`test-tech-stack-presets.sh`).
- Plancher Copier : `test-tech-stack-presets.sh` vert sur la version minimale déclarée (9.14.3), rejoué sur le poste macOS le 2026-12-21 (voir Décisions) ; le job CI `copier-floor`, prévu pour cette preuve, n'a jamais été exécuté.
- `tests/run-unit-tests.sh` et `tests/smoke-test.sh` complets verts.

## Droits / accès

Sans objet : aucune donnée ni permission d'exécution concernée.

## Données

Sans objet : seules les réponses Copier (`.copier-answers.yml`) sont concernées, voir Déploiement / rollback.

## UX

Sans objet : pas d'interface ; les deux questions Copier sont décrites dans Contrats.

## Observabilité

Sans objet.

## Déploiement / rollback

- Feature flag : aucun.
- Migration progressive : défauts dérivés de `tech_profile` ; note dans `MIGRATION.md`.
- Plan de rollback : revert du commit ; les réponses `tech_profile` restent valides.
- Vérifications post-déploiement : `copier update` d'un projet v1.20.0 `fullstack-dotnet-react` sans changement de règles.

## Risques

- Risques connus : le montage repose sur trois comportements de Copier non documentés (un `when` qui relit sa propre réponse, le défaut d'une question dérivé d'une autre pendant l'update, les `_exclude` nouveaux rejoués sur l'ancien template). Prouvés sur Copier 9.19.1 (session cloud) et 9.18.2 (poste Windows du mainteneur, 2026-11-26), verrouillés par test ; la version minimale déclarée, 9.14.3 depuis le 2026-11-26, est prouvée sur macOS le 2026-12-21, pas sur Linux ni Windows (job CI `copier-floor` jamais exécuté).
- Risques connus : un projet qui a modifié `tech-dotnet.md` ou `tech-react.md` aura un `.rej` à fusionner (fichiers réorganisés).
- Décisions ouvertes : confirmation du bump MINOR.
- Points à revalider : règles Go, Expo et protocole d'authentification à relire par un praticien de chaque techno.

## Cross-refs

- `core/template-engine` : questions et exclusions Copier.
- `core/preset-ds-skeletons` : squelettes DS rendus quand le front est React.

## Historique / décisions

- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-presets-tech-go-expo.md`.
- 2026-11-27 — Règle `stack-auth` précisée par `core/starter-api-contract` (lot 04) : l'interdiction des données personnelles dans un JWT vise les jetons émis par le projet ; ceux du fournisseur d'identité peuvent porter `email` et `name`, jamais écrits dans un journal, une métrique ou une réponse hors du contrat (PRV-1, éprouvé par la suite de conformité). Pointeur conditionnel vers la suite de conformité ajouté dans le même lot.
- 2026-12-19 — Test `tests/unit/test-tech-stack-presets.sh` : une ligne de déclaration ajoutée en tête (modules du registre « module → tests », `quality/gate-rapide`, lot 3) ; aucun contrôle changé.
- 2026-12-20 — Test `tests/unit/test-tech-stack-presets.sh` : la source candidate ne reçoit plus que `copier.yml` et `template/` (clone sans fichiers extraits, étiquettes publiées gardées), déclaration étendue à tout le modèle (registre « module → tests », `quality/gate-rapide`, lot 3) ; mêmes contrôles verts et mêmes volets sautés.
- 2026-12-21 — Blocage CI levé par la preuve locale sur Copier 9.14.3 (voir Décisions) ; fiche clôturée.
- 2026-12-22 — surface traversée : préparation de la version 2.0.0 (retrait de `tech_profile` reporté à une version majeure ultérieure) ; aucun changement de comportement de cette fiche.
- 2026-12-25 (traversée par `quality/gate-rapide`) : `tests/unit/test-tech-stack-presets.sh` prépare ses rendus ensemble avant de les contrôler ; aucun contrôle retiré.
