---
id: starter-local-accounts
scope: core
title: Comptes locaux gérés par le back
keywords:
  - comptes et mots de passe gérés par le back
  - hachage Argon2id des mots de passe
  - réinitialisation du mot de passe
  - second facteur d'authentification
  - option facultative sans fournisseur d'identité externe
status: draft
type: feature
description: "Option facultative : comptes gérés par le back avec Argon2id, réinitialisation et second facteur, lancée seulement sur demande explicite du mainteneur."
depends_on:
  - core/starter-proof-and-docs
touches:
  - template/.ai/rules/stack-auth.md.jinja
touches_shared:
  - README.md
  - CHANGELOG.md
external_refs:
  frame: .docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md
doc:
  level: full
  requires:
    auth: true
    data: true
    ux: false
    api_contract: true
    rollout: true
    observability: true
progress:
  phase: implement
  step: "fiche créée depuis le cahier des charges ; ne se lance que sur demande explicite du mainteneur"
  blockers:
    - "Facultatif : ne démarre que sur demande explicite du mainteneur (§ 10, lot 12)"
  resume_hint: "Lot 12 du cahier. Ne PAS commencer sans demande explicite du mainteneur. S'il la donne : lot 11 livré d'abord, puis détailler les décisions ouvertes de cette fiche avec lui avant tout code."
  updated: 2026-11-29
---

# Comptes locaux gérés par le back

## Résumé

Option facultative qui permet au back de gérer lui-même des comptes : mots de passe hachés avec Argon2id, réinitialisation du mot de passe, second facteur. Par défaut, le socle n'en a pas besoin : le back valide les jetons d'un fournisseur d'identité (D4). **Ce lot ne se lance que sur demande explicite du mainteneur** ; tant qu'il ne la donne pas, la fiche reste en phase `spec` et aucun code n'est écrit.

## Objectif

Offrir une voie pour les projets qui ne veulent aucun fournisseur d'identité externe, sans affaiblir le profil par défaut. Le cahier écarte cette voie du chemin principal parce qu'écrire son propre serveur d'identité est déconseillé (RFC 9700, OWASP ASVS) ; elle n'est donc ouverte qu'en option, avec les mêmes preuves que le reste.

## Périmètre

### Inclus

- Hachage des mots de passe en Argon2id.
- Réinitialisation du mot de passe.
- Second facteur d'authentification.
- Extension de la suite de conformité et de la table de traçabilité pour ces comptes.
- Hypothèse : option activée par une question Copier ou une variable d'environnement propre, éteinte par défaut ; forme exacte à décider avec le mainteneur au lancement.
- Chemins prévus, à inscrire dans `touches` à leur création (le contrôle des fiches refuse un chemin qui n'existe pas encore) : `template/apps/api/**`, `template/docs/security-baseline.md.jinja`, `tests/conformance/**`, `tests/unit/test-starter-local-accounts.sh`, `template/apps/api/openapi.yaml`, `docs/providers/**`.

### Hors périmètre

- Socles et contrat par défaut fondés sur des jetons de fournisseur d'identité : lots 1 à 11 (`core/starter-engine` à `core/starter-proof-and-docs`).
- Fournisseurs de production (D5) et leurs guides : lot 11.
- Fonctions métier au-delà du module d'exemple (messagerie d'envoi de courriels de production, notifications) : hors périmètre du cahier (§ 13).
- Applications natives séparées : hors périmètre du cahier.

### Granularité / nommage

L'id nomme le livrable : les comptes locaux gérés par le back, séparés du profil par défaut sans mot de passe.

## Invariants

- Option éteinte par défaut ; le profil par défaut reste « le back ne stocke aucun mot de passe » (D4).
- Aucun mot de passe en clair, jamais, ni dans la base, ni dans les journaux, ni dans une réponse.
- Les exigences AUT-1 à AUT-8, SEC et PRV du socle restent vraies avec l'option activée.
- Mêmes preuves que le reste du chantier : suite de conformité, `make check` vert, traçabilité complète.

## Décisions

- 2026-11-25 — Décision du cahier (D4) : le back ne stocke aucun mot de passe. Il valide des jetons émis par un fournisseur d'identité OpenID Connect ; le socle fournit un fournisseur d'identité de développement en conteneur et un émetteur de jetons de test. Raison : ne jamais écrire son propre serveur d'identité (RFC 9700, OWASP ASVS). Écarté : comptes et mots de passe gérés par le back (lot facultatif 12).
- 2026-11-25 — Décision du cahier (D7) : une suite de conformité unique, indépendante de la techno, teste tout socle back en boîte noire par HTTP (authentification, droits, erreurs, pagination, en-têtes). Écarté : tests de sécurité réécrits par techno.
- 2026-11-25 — Décision du cahier (D11) : version mineure pour chaque lot (questions et valeurs ajoutées, rien de retiré). Le positionnement du README et `.ai/guardrails.md` sont mis à jour : « règles, et socle technique optionnel ». Raison : moratoire de surface, ajout compatible. Écarté : version majeure.
- 2026-11-25 — Décision du cahier (D14) : revue de ce lot par Codex, sans plafond de rondes (§ 11). Écarté : relecture par l'auteur.
- 2026-11-25 — Décision du cahier (§ 10, lot 12) : lot facultatif, ne se lance que sur demande explicite ; il dépend du lot 11.
- 2026-11-26 — Décision de rédaction : les exigences ACC-1 à ACC-6 de cette fiche sont des cibles de travail tirées de la ligne du lot (« Argon2id, réinitialisation, second facteur ») ; le cahier ne les détaille pas. Elles seront précisées avec le mainteneur au lancement.

## Comportement attendu

- ACC-1 : un compte local stocke le mot de passe haché en Argon2id avec des paramètres documentés ; aucun mot de passe n'apparaît en clair nulle part.
- ACC-2 : la réinitialisation du mot de passe passe par un jeton à usage unique et à durée courte, sans révéler si un compte existe.
- ACC-3 : un second facteur peut être activé et devient exigé à la connexion pour le compte concerné.
- ACC-4 : l'option est éteinte par défaut ; éteinte, aucune route de compte local n'existe et le back ne stocke aucun mot de passe (D4).
- ACC-5 : avec l'option active, les routes protégées valident toujours des jetons selon AUT-1 à AUT-4 ; le back émet ses propres jetons avec la même forme que ceux d'un fournisseur externe.
- ACC-6 : les endpoints de compte sont limités en débit et le journal de sécurité ne contient ni mot de passe, ni jeton, ni code de second facteur (AUT-7).

## Contrats

- Contrat HTTP : routes de compte local ajoutées à l'OpenAPI uniquement quand l'option est active (hypothèse : routes d'inscription, de connexion, de réinitialisation et de second facteur, noms à fixer au lancement) ; forme d'erreur et pagination inchangées (CTR-3).
- Configuration : variables documentées dans `.env.example`, sans valeur réelle.
- Erreurs : `application/problem+json` ; les messages ne distinguent pas compte inexistant et mot de passe erroné.
- Pré-condition : lot 11 livré et demande explicite du mainteneur.

## Validation

- ACC-1 : test unitaire des paramètres Argon2id et test d'intégration qui lit la base et ne trouve aucun mot de passe en clair.
- ACC-2 : cas de conformité : jeton de réinitialisation à usage unique, expiré refusé, réponse identique pour un compte existant et inexistant.
- ACC-3 : cas de conformité : connexion refusée sans second facteur valide, acceptée avec.
- ACC-4 : cas de conformité et inventaire des routes avec l'option éteinte (aucune route de compte) puis allumée.
- ACC-5 : suite de conformité complète rejouée avec l'option active, AUT-1 à AUT-4 inchangés.
- ACC-6 : test de déclenchement du `429` et test qui cherche mot de passe, jeton et code dans les journaux.

Terminé, pour ce lot (§ 10 du cahier) : toutes ses exigences ont leur preuve dans la table de traçabilité ; `make check` est vert sur un rendu neuf ; la suite complète du gabarit est verte ; la compatibilité est prouvée ; la documentation est à jour ; Codex n'a plus rien à ajouter (§ 11).

## Droits / accès

- Acteurs / rôles concernés : visiteur anonyme (inscription, connexion, réinitialisation), utilisateur avec compte local, administrateur du projet.
- Permissions requises : les routes d'inscription, de connexion et de réinitialisation sont publiques et limitées en débit ; toutes les autres restent protégées par défaut (AUT-2).
- Données visibles / modifiables : un utilisateur gère uniquement son propre mot de passe et son propre second facteur.
- Cas refusés : mot de passe erroné, jeton de réinitialisation expiré ou déjà utilisé, second facteur invalide, dépassement de débit.
- Réponse attendue en cas d'accès interdit : `401` ou `429` en `application/problem+json`, sans détail interne ni indication sur l'existence du compte.

## Données

- Modèles / tables / index : hypothèse : empreintes Argon2id, jetons de réinitialisation hachés, secrets de second facteur chiffrés, avec index sur l'identifiant de compte ; schéma exact fixé au lancement.
- Migrations : versionnées et rejouables comme le reste du socle (DAT-1), activées avec l'option.
- Rétention / confidentialité : durée de vie courte des jetons de réinitialisation ; suppression de compte effective, y compris les secrets (PRV-1).
- Compatibilité / backfill : sans objet pour les projets sans l'option ; le code appartient au projet après génération (D2).

## UX

Sans objet : aucun écran dans ce lot ; les écrans de connexion éventuels relèvent des socles front, à étendre par décision séparée si le mainteneur lance le lot.

## Observabilité

- Logs : événements de sécurité (échec de connexion, réinitialisation demandée, second facteur) sans mot de passe, jeton ni code (ACC-6).
- Métriques : compteurs d'échecs de connexion et de déclenchements de limitation de débit.
- Alertes : seuil d'échecs de connexion répétés, à définir au lancement.
- Debug / support : identifiant de requête repris dans les erreurs ; aucun secret dans les traces.

## Déploiement / rollback

- Feature flag : l'option elle-même, éteinte par défaut.
- Migration progressive : version mineure (D11) ; activation par le projet, jamais par une mise à jour.
- Plan de rollback : éteindre l'option ou revert du commit ; les tables de l'option peuvent rester inertes.
- Vérifications post-déploiement : suite de conformité option éteinte puis allumée sur un rendu neuf.

## Risques

- Risques connus : une faille dans un serveur d'identité fait maison se propage à tous les projets qui l'activent (§ 12) ; c'est la raison de D4 et du statut facultatif de ce lot.
- Décisions ouvertes : forme de l'option (question Copier ou configuration), routes exactes, canal d'envoi du jeton de réinitialisation, type de second facteur ; toutes à trancher avec le mainteneur avant tout code.
- Points à revalider : revue Codex centrée sécurité avant et après l'implémentation ; relecture par un praticien de la sécurité.

## Cross-refs

- `core/starter-proof-and-docs` : fournit la traçabilité et la suite complète sur lesquelles ce lot s'appuie ; son démarrage en dépend.
- `core/starter-api-contract` : la suite de conformité et l'OpenAPI sont étendus ici, jamais contournés.

## Historique / décisions

- 2026-11-25 — Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`.
- 2026-11-26 — Création en phase spec depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
