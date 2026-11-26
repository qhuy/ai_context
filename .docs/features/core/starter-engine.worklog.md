# Worklog — core/starter-engine

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Mécanique de génération du code de départ
- Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`
- Phase : spec ; rien d'implémenté.

## 2026-11-26 — Revue Codex des fiches, ronde 1 : constats corrigés
- Constat 1 : décision du coordinateur inscrite : front seul = contrat `apps/api/openapi.yaml` (sans code back) + `packages/api-client` ; contrat, validation mis à jour.

## 2026-11-26 — Revue Codex des fiches, ronde 2 : constats corrigés
- N1 : profil de conformité déduit de `apps/api/openapi.yaml` par `make check` (valeur explicite prioritaire) ; `remove-example` n'écrit plus de profil ; décision, post-condition et validation (témoin `CONFORMANCE_PROFILE=full`) mises à jour.
