---
id: utility-capability-reuse
scope: workflow
title: Réutilisation et emplacement canonique des capacités techniques
keywords: [utilitaire, helper, capacité technique, factorisation, export CSV, export Excel, réutilisation]
status: done
type: workflow
depends_on: [core/feature-mesh, core/feature-index-cache]
touches:
  - .ai/rules/utility-reuse.md
  - .ai/scripts/check-utility-capabilities.sh
  - .ai/project/utility-roots.json
  - .ai/project/index.md
  - tests/unit/test-utility-capabilities.sh
  - template/.ai/rules/utility-reuse.md.jinja
  - template/.ai/scripts/check-utility-capabilities.sh.jinja
touches_shared:
  - .ai/scripts/build-feature-index.sh
  - .ai/scripts/check-features.sh
  - .ai/scripts/features-search.sh
  - .ai/schema/feature.schema.json
  - .ai/index.md
  - .ai/review/common.md
  - .ai/quality/QUALITY_GATE.md
  - .ai/workflows/dev-plan.md
  - tests/unit/test-read-only-checks-contract.sh
  - MIGRATION.md
doc:
  level: standard
progress:
  phase: done
  step: ""
  blockers: []
  resume_hint: "feature clôturée le 2026-09-23"
  updated: 2026-09-23
---

# Réutilisation des capacités techniques

## Résumé

Les agents retrouvent les capacités techniques dans le Feature Mesh avant de
créer un utilitaire. Chaque environnement a une racine commune définie localement.

## Objectif

Empêcher la création routinière de helpers dispersés et rendre les décisions
de réutilisation vérifiables, pour Claude et Codex sur les mêmes règles.

## Périmètre

Inclus : règles communes, métadonnées additives capabilities, index/recherche,
contrôle des déclarations dans check-features, revue et tests de régression.
Hors périmètre : refactorisation des exports applicatifs et détection sémantique
exhaustive des copies de code ; installation des hooks/CI chez tous les consommateurs.

## Invariants

- Le seul registre des capacités est le Feature Mesh ; utility-roots.json est
  uniquement la configuration des emplacements par environnement.
- Un fournisseur non archivé/non déprécié par clé environnement/nom.
- Pas de nouveau helper générique hors racine, même privé dans une feature.
- Exception bornée (décision du mainteneur, 2026-10-18) : un outil de maintenance propre au dépôt, ni distribué (exclu du modèle ou du produit livré) ni appelé par un autre composant (les lanceurs de tests et de validation ne comptent pas comme appelants), n'exige pas de fiche `type: contract` ; la décision consignée dans sa fiche porteuse (requêtes, candidats, choix, racine) en tient lieu, jusqu'au second usage ou à la distribution. Il reste sous une racine déclarée.
- Les règles métier restent dans leur module et les génériques n'en dépendent pas.

## Décisions

- Recherche : features-search utilitaire et docs-search mutualisation dans les
  fiches ; les mécanismes pertinents existants sont build-feature-index,
  features-search, check-features et les helpers _lib. Ils sont étendus/réutilisés.
- Ajout optionnel capabilities (liste plate) : réutilisation des parseurs de
  listes existants, sans nouveau parseur YAML ni dépendance Python au runtime.
  Le contrôle jq reste dans un script unique ; justification du moratoire bash :
  orchestration courte et réutilisation du mesh, pas de nouveau moteur ni graphe.
- Compatibilité : ajout MINOR, défaut vide, schema_version=1 conservé ; snapshots
  de contrat mis à jour. Aucun projet historique sans déclaration n'est bloqué.
- Racines project-owned, JSON lu par jq déjà requis ; pas de nouvelle question
  Copier. Une famille Common.* peut vivre sous une racine Common Libraries.
- Candidat le plus proche examiné et écarté : `.ai/project/config.yml`, qui porte
  déjà des racines locales (`coverage.roots`, feature core/feature-intent-retrieval).
  Motif du rejet, vérifiable : ce fichier n'est lisible que par `read_config`, qui
  retourne silencieusement le fallback quand `yq` est absent (`.ai/scripts/_lib.sh`,
  fonction `read_config`). Des racines en YAML rendraient donc le gate muet — il
  conclurait « aucune racine déclarée » et laisserait passer toute déclaration —
  sur un poste sans `yq`, alors que `yq` est explicitement optionnel ici
  (`build-feature-index.sh` a un parseur awk de repli). Le JSON lu sous
  `require_cmd jq` échoue bruyamment. Un gate silencieux est pire qu'un gate absent.
- Deux fichiers sous `.ai/project/` restent donc assumés : `config.yml` pour la
  configuration tolérante au repli, `utility-roots.json` pour ce que le gate doit
  lire ou échouer. `.ai/project/index.md` énonce la frontière.
- HANDOFF workflow vers adaptation locale ticketing.apps : seulement contexte,
  configuration et documentation, déjà autorisés ; aucun changement applicatif.
- Correction Windows nécessaire à la vérification : transmettre le tableau des
  fiches sur stdin évite Argument list too long sans changer le JSON produit.

## Comportement attendu

Avant création : recherche mesh et code, lecture des candidats, décision écrite
réutiliser/étendre/créer. Une panne de recherche n'autorise pas une création aveugle.
Avant livraison : contrôle structurel et revue du delta, y compris fonctions locales.

## Contrats

capabilities: liste optionnelle de clés environnement/nom en kebab-case.
Fournisseurs type contract, keywords utiles, touches de fichiers précis dans la
racine déclarée. Tests et consommateurs utilisent touches_shared/depends_on.
utility-roots.json : version 1, roots [{environment, root}], chemins relatifs.
check-utility-capabilities.sh : 0 conforme, 1 invalide, 2 usage invalide.
Le contrôle ne valide que les capacités déclarées : un outil exempté, porté par une fiche sans `capabilities`, ne le fait pas échouer (cas couvert par `tests/unit/test-utility-capabilities.sh`).
check-features --no-write réutilise son index temporaire sans créer de cache.

## Validation

Tests comportementaux : doublon, racine incorrecte, collision de préfixe,
traversée, fichier absent, environnement inconnu, mauvais type, recherche done,
métadonnées invalides, compatibilité historique et parseur sans yq.
Auto-revue effectuée ; preuves dans utility-capability-reuse/validation.md.

## Risques

Une capacité non déclarée ne peut pas être détectée sémantiquement par ce check.
La procédure de développement et la revue restent obligatoires. L'adoption du
registre existant est progressive ; ne pas annoncer une protection exhaustive.
Pas de migration de données métier, auth, secrets ou API applicative.

## Historique / décisions

- 2026-09-16 : contrat, mesh et gate préparés, validation en cours.
- 2026-09-17 : revue croisée Claude du delta Codex. Deux `major` corrigés — gardes
  manquantes autour du contrôle dans `check-features.sh`, et candidat
  `.ai/project/config.yml` non examiné — plus quatre `minor`. Reprise consommateur
  documentée dans `MIGRATION.md` et prouvée sur un rendu Copier réel. Livré en
  v1.6.0.
- 2026-10-18 (HANDOFF depuis `product/agent-efficacy-benchmark`, autopilote du mainteneur) : `.ai/project/utility-roots.json` du dépôt source déclare la racine `bench-python` (`tests/bench`), où vivent les outils Python source-only du banc ; aucun changement de la règle.
- 2026-10-18 (décision du mainteneur) : exception inscrite dans la règle pour un outil de maintenance propre au dépôt, ni distribué ni appelé par un autre composant (ex. outillage source-only d'un modèle Copier) : la décision consignée dans la fiche porteuse vaut fiche de capacité ; la fiche `type: contract` redevient obligatoire au second usage ou à la distribution. Origine : revues Codex de l'état du parc et de la mesure des sources, qui exigeaient une fiche de capacité pour des fonctions internes.
- 2026-11-27 (HANDOFF depuis `core/starter-go-api`, revue Codex ronde 2, constat N1) : `.ai/project/utility-roots.json` reçoit la racine `starter-go` (socle commun du back Go du gabarit) ; la fiche contract `core/starter-go-platform` y déclare ses capacités ; aucun changement de la règle ni du contrôle.
- 2026-11-30 (HANDOFF depuis `core/starter-dotnet-api`, lot 07 du chantier socles-techniques) : `.ai/project/utility-roots.json` reçoit la racine `starter-dotnet` (briques transverses du back .NET du gabarit) ; la fiche contract `core/starter-dotnet-platform` y déclare ses capacités ; aucun changement de la règle ni du contrôle.
- 2026-12-01 (HANDOFF depuis `core/starter-python-api`, lot 09 du chantier socles-techniques) : `.ai/project/utility-roots.json` reçoit la racine `starter-python` (briques transverses du back Python du gabarit) ; la fiche contract `core/starter-python-platform` y déclare ses capacités ; aucun changement de la règle ni du contrôle.
