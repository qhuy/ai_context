# Worklog — core/starter-api-contract

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Contrat OpenAPI de référence et suite de conformité
- Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`
- Phase : spec ; rien d'implémenté.

## 2026-11-26 — Revue Codex des fiches, ronde 0 : constats corrigés
- Constat 1 (blocker) : entrée explicite `CONFORMANCE_LOG_FILE` (journaux JSON, une ligne par événement, fichier créé neuf avant la suite, lu à la fin de chaque cas) ajoutée aux invariants, au comportement (AUT-7, PRV-1), aux contrats, à l'observabilité et à la validation.
- Témoin ajouté : serveur factice avec journal sain (vert), puis jeton volontairement journalisé (rouge) ; témoin PRV-1 avec une adresse e-mail journalisée.
- La suite reste en boîte noire HTTP (D7).

## 2026-11-26 — Revue Codex des fiches, ronde 1 : constats corrigés
- Constat 2 : décision du coordinateur inscrite : profils de conformité `full` et `core` via `CONFORMANCE_PROFILE`, `remove-example` bascule à `core` dans `.env.example` ; contrat, post-condition et validation mis à jour.

## 2026-11-26 — Revue Codex des fiches, ronde 2 : constats corrigés
- N1 : profil de conformité déduit de `apps/api/openapi.yaml` par `make check` (valeur explicite prioritaire) ; `remove-example` n'écrit plus de profil ; décision, post-condition et validation (témoin `CONFORMANCE_PROFILE=full`) mises à jour.

## 2026-11-26 — Revue Codex des fiches, ronde 5 : constat corrigé

- Décision des profils : la régénération du client par `make remove-example` est conditionnée à sa présence, comme dans les fiches back.
