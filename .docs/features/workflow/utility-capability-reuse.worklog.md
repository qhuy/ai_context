# Worklog — utility-capability-reuse

## 2026-09-16 — Implémentation

- Doc impact C : nouveau contrat commun et métadonnées additives.
- Source préparée dans une copie de travail ; déploiement limité aux fichiers modifiés.
- Règles et contrôles identiques pour Claude et Codex via .ai et check-features.
- Vérifications et auto-revue en cours ; aucun commit ni refactor applicatif.

## 2026-09-17 — Validation et auto-revue achevées

Sept suites ciblées passent ; rendu Copier Claude/Codex et parité du runtime
modifié vérifiés. Gates structurels, mesh, documentation et fraîcheur source
passent. Corrections de revue : containment physique, recherche tolérante aux
keywords corrompus, validation brute/fallback. Rapport complet :
[validation](utility-capability-reuse/validation.md). Aucun commit.

## 2026-09-17 — Revue croisée Claude et corrections

Revue du delta produit par Codex, portée en session Claude (`--adverse=self` par
contrat : l'agent en session n'est pas l'auteur du code, la relecture est déjà
croisée). Verdict initial `blocked`, deux `major` et quatre `minor`, tous corrigés
ici. Détail et preuves dans [validation](utility-capability-reuse/validation.md).

Corrections livrées :

- `check-features.sh` : le contrôle des capacités est gardé comme la détection de
  cycles (`-f "$cycle_idx"` + `command -v jq`) et son échec passe par `ko` puis
  `❌ FAIL`. Sans cela, le script sortait 1 en silence dès que l'index manquait ou
  que `jq` était absent — régression reproduite puis vérifiée corrigée.
- `.ai/project/utility-roots.json` conservé en JSON, avec le candidat écarté
  désormais nommé : `.ai/project/config.yml` n'est lisible que par `read_config`,
  qui retombe silencieusement sur le fallback sans `yq`. Des racines en YAML
  rendraient le gate muet au lieu de le faire échouer.
- `check-utility-capabilities.sh` : décompte filtré sur le statut, message dédié
  pour deux environnements sur une même fiche, code mort retiré.
- `tests/unit/test-read-only-checks-contract.sh` couvre le nouveau script ; trois
  cas de régression ajoutés au test de capacités.
- Reprise consommateurs documentée dans `MIGRATION.md` (section v1.6+) ; release
  v1.6.0 préparée (CHANGELOG, PROJECT_STATE).

HANDOFF vers `core` — non traité ici, hors scope primaire `workflow` : la racine
`aic-shell` est configurée mais aucune fiche ne déclare encore de capacité. Les
premiers fournisseurs naturels sont `_vcs.sh` (fiche `core/vcs-provider-abstraction`,
aujourd'hui `type: feature`) et les helpers de `_lib.sh`. Les déclarer suppose de
passer ces fiches en `type: contract`, ce qui est un changement de contrat sur des
fiches `done` d'un autre scope. À traiter dans une tâche `core` dédiée.

## 2026-09-23 15:02 — DONE

### Evidence
- Tests : `bash tests/unit/test-utility-capabilities.sh` ✅ (doublon, racine incorrecte, collision de préfixe, traversée, fichier absent, environnement inconnu, mauvais type, recherche done, métadonnées invalides, compatibilité historique, parseur sans yq)
- Preuve d'usage réel : premier fournisseur déclaré et contrôlé le 2026-09-22 — `core/aic-shell-frontmatter-scalar` (`aic-shell/feature-frontmatter-scalar`, racine `.ai/scripts`), `check-features.sh --no-write` → « utility-capabilities: 1 provider documents checked » ✅ ; trois consommateurs reliés par `depends_on`, graphe acyclique.
- Structure : `bash .ai/scripts/check-feature-docs.sh --strict workflow/utility-capability-reuse` ✅ ; smoke ✅ (2026-09-23).

### Résumé livré
- Registre des capacités techniques dans le Feature Mesh (fiches `type: contract`, `capabilities`, racines `.ai/project/utility-roots.json`), contrôle `check-utility-capabilities.sh` intégré à `check-features`, règle `.ai/rules/utility-reuse.md` exercée sur un cas réel.

### Commit suggéré
`docs(workflow): clore la fiche utility-capability-reuse`

## 2026-12-27 — contrôles GitHub allégés

- (porteur `quality/gate-rapide`, § Lot 4) `.ai/project/index.md` reçoit la règle de la suite complète sur GitHub. Règles de réutilisation inchangées.
