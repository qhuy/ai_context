# Worklog — core/starter-python-api

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Socle Python conforme au contrat d'API
- Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`
- Phase : spec ; rien d'implémenté.

## 2026-11-26 — Revue Codex des fiches, ronde 0 : constats corrigés
- Constat 1 (blocker) : puce « Journaux » ajoutée aux contrats : journaux JSON sur la sortie standard, compatibles avec l'entrée `CONFORMANCE_LOG_FILE` du lot 2.

## 2026-11-26 — Revue Codex des fiches, ronde 1 : constats corrigés
- Constat 2 : décision du coordinateur inscrite : profils de conformité `full` et `core` via `CONFORMANCE_PROFILE`, `remove-example` bascule à `core` dans `.env.example` ; contrat, post-condition et validation mis à jour.

## 2026-11-26 — Revue Codex des fiches, ronde 2 : constats corrigés
- N1 : profil de conformité déduit de `apps/api/openapi.yaml` par `make check` (valeur explicite prioritaire) ; `remove-example` n'écrit plus de profil ; décision, post-condition et validation (témoin `CONFORMANCE_PROFILE=full`) mises à jour.

## 2026-11-26 — Revue Codex des fiches, ronde 3 : constat corrigé

- « Sans le modifier » et « inchangé » distinguent désormais le rendu initial (contrat commun sans divergence) de la variante réduite produite par `make remove-example`.

## 2026-11-26 — Revue Codex des fiches, ronde 4 : constat corrigé

- `make remove-example` ne régénère le client que s'il existe ; validation ajoutée pour le back seul et pour une paire.

## 2026-11-29 10:50 — auto-progress
- Bascule phase : spec → implement (édits réels détectés sur 1 fichier(s))
- Annulable via /aic undo (snapshot dans .ai/.progress-history.jsonl)
