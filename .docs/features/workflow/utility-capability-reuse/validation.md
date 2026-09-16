# Validation et auto-revue — capacités techniques

Date : 2026-09-17. Reviewer : agent principal auteur, auto-revue explicite demandée
par le mainteneur. Exploration Common.* déléguée en lecture seule ; conclusions
de revue et corrections faites en session principale.

## Verdict

Contrat et contrôles vérifiés sur le périmètre modifié. Aucun code applicatif,
commit, push ou publication. Changement additif à livrer en MINOR.

## Résultat

Le Feature Mesh porte capabilities (environnement/nom), les keywords et touches.
La configuration project-owned ne contient que les racines canoniques.
Recherche, décision écrite et emplacement sont exigés avant création, y compris
pour une fonction privée générique. Le contrat est chargé depuis .ai/index.md
et contrôlé en planification, revue et quality gate pour Claude et Codex.

## Auto-revue et corrections

1. Vérifier seulement le préfixe d’un chemin était insuffisant : contrôle
   lexical, existence et emplacement physique sous la racine canonique ajoutés.
2. L’ajout des capacités à la recherche pouvait casser la tolérance historique
   aux keywords mal formés : normalisation avant concaténation corrigée ; suite
   de recherche existante repassée avec succès.
3. L’entrée publique du nouveau check devait valider le YAML brut, pas seulement
   un index tolérant : délégation à check-features, puis retour interne avec
   l’index fraîchement construit. Le fallback rejette aussi les éléments vides.
4. Une construction globale de l’index dépassait la limite Windows des arguments :
   tableau transmis sur stdin ; tests de contrat et mesh complet validés.

## Preuves exécutées

| Contrôle | Résultat |
|---|---|
| test-utility-capabilities.sh | PASS : nominal, doublons, emplacement, traversée, fichiers absents, environnement, type, mots-clés, métadonnées, fournisseurs retirés, config absente, racines dupliquées, recherche done et fallback |
| test-build-feature-index-contract.sh | PASS : contrat et stabilité de l’index, absence d’écriture en mode lecture |
| test-features-search.sh | PASS : recherche normale, index corrompu, statut done et fallback sans yq |
| test-surface-manifest.sh | PASS : ajout capabilities et pattern déclaré, contrat additif MINOR |
| test-template-jinja-raw-braces.sh | PASS |
| test-check-features-frontmatter-boundary.sh | PASS |
| test-check-features-yaml-strict.sh | PASS |
| Copier, profils Claude + Codex | PASS : rendu réel, tous les fichiers runtime modifiés identiques au rendu correspondant |
| check-shims / check-skills-parity / check-agent-config / check-ai-references | PASS |
| check-features --no-write, ai_context | PASS ; index Markdown régénérés après l’ajout de la fiche |
| check-feature-docs, dépôt source entier et fiche ciblée stricte | PASS |
| check-feature-coverage, dépôt source | PASS, aucun orphelin observé |
| check-feature-freshness --worktree --warn, dépôt source réel | PASS |
| check-touches-breadth | Advisory hérité sur des touches larges, non bloquant ; aucun élargissement introduit pour contourner le check |
| measure-context-size | Informatif ; estimation sans tiktoken, pas de seuil bloquant dépassé dans cette mesure |
| git diff --check | PASS |

Les tests sont exécutés avec Git Bash, jq 1.7.1 et yq 4.44.3 temporaires ; jq
natif Windows est invoqué en mode binaire pour éviter les CRLF sur stdout.
Copier est installé dans le dossier temporaire du chantier, sans changer les
dépendances applicatives. Les tests runtime n’ajoutent aucune dépendance Python.

## Portée et limites

Le check bloque les déclarations invalides et les capacités déclarées hors
racine. Il ne détecte pas une copie non déclarée ni une équivalence sémantique
entre deux noms différents : recherche documentée et revue restent obligatoires.
Il n’existe pas de preuve live de deux sessions Claude/Codex autonomes ; la
parité vérifiée porte sur les instructions communes, le rendu et les checks.
La suite smoke complète, les builds .NET et frontend et une refactorisation des
utilitaires historiques ne font pas partie des validations revendiquées.

## Risques et documentation

Pas de données, auth, tenancy, secrets, contrats HTTP ou schéma DB modifiés.
Champ optionnel et configuration absente compatibles avec les projets existants.
Doc impact C : contrat commun, schéma, template, fiches couvrantes et worklogs
mis à jour. Les copies historiques restent une dette explicite, sans déplacement.

---

# Revue croisée Claude — 2026-09-17

Reviewer : Claude Opus 5, en session. Le delta ayant été écrit par Codex, la
relecture est déjà croisée : `--adverse=self` par contrat
(`.ai/review/application-review.md`, section « Reviewer adverse »).
`review-delta.sh` et `pr-report.sh` n'ont pas servi — `jq` était absent du poste
au démarrage de la revue — le diff a été lu directement.

## Verdict

Verdict initial `blocked`. Six constats, tous corrigés dans le même changement.
Verdict après correction : `go`.

## Constats et suites données

| # | Sévérité | Constat | Suite |
|---|---|---|---|
| 1 | major | `check-features.sh` sortait 1 sans `❌ FAIL` quand l'index manquait ou `jq` était absent — deux cas que le script tolérait par construction | Gardes `-f "$cycle_idx"` + `command -v jq` alignées sur la détection de cycles ; échec réel via `ko` puis `❌ FAIL` |
| 2 | major | `.ai/project/utility-roots.json` créé sans examiner `.ai/project/config.yml`, qui porte déjà des racines locales — la règle introduite exige de nommer le candidat écarté | Motif inscrit dans Décisions et dans `.ai/project/index.md` ; JSON conservé, voir ci-dessous |
| 3 | minor | Le nouveau script absent du contrat read-only ; la garde `-f` le sautait en silence dans le sandbox du test | Ajouté à la liste de `test-read-only-checks-contract.sh` |
| 4 | minor | Deux capacités d'environnements différents sur une fiche : impossible par construction, mais signalé par un message de racine trompeur | Message dédié `one environment per document` + cas de test |
| 5 | minor | Décompte incluant `archived`/`deprecated`, contrairement à la validation | Même filtre de statut des deux côtés + deux cas de test |
| 6 | minor | Notes du delta placées au-dessus de `## [Unreleased]` dans le CHANGELOG | Section `## [1.6.0]` en bonne place |

Notes traitées au passage : code mort (`tmp` / `trap`) retiré, libellé d'étape du
smoke-test corrigé, section README replacée avant `## Licence`,
`.claude/settings.local.json` ajouté au `.gitignore`.

## La décision JSON vs YAML, vérifiée

`read_config` (`.ai/scripts/_lib.sh`) retourne le fallback **sans bruit** quand
`yq` est absent, et `yq` est explicitement optionnel ici — `build-feature-index.sh`
embarque un parseur awk de repli. Des racines dans `.ai/project/config.yml`
feraient donc conclure « aucune racine déclarée » à `check-utility-capabilities.sh`
sur un poste sans `yq`, et toute déclaration passerait. Le JSON lu sous
`require_cmd jq` échoue au contraire bruyamment. Un gate silencieux est pire qu'un
gate absent : c'est ce qui justifie le second fichier, pas une préférence de
syntaxe.

## Preuves exécutées — poste Windows, Git Bash, jq 1.8.2, yq 4.53.6

| Contrôle | Résultat |
|---|---|
| Régression du constat 1, reproduite avant correction | `check-features.sh` : exit 1 sans `❌ FAIL` sur le working tree ; `✅ PASS` exit 0 sur un worktree de `HEAD`, même poste |
| Régression du constat 1, après correction | `✅ PASS` exit 0 avec `PATH=/usr/bin:/bin` (sans jq) ; `✅ PASS` avec jq |
| test-utility-capabilities.sh | PASS, dont les trois cas ajoutés : fournisseur retiré hors décompte, multi-environnement refusé avec son message, fournisseurs retirés sans configuration de racines |
| test-build-feature-index-contract.sh | PASS |
| test-surface-manifest.sh | PASS |
| test-read-only-checks-contract.sh | PASS avec le nouveau script dans le périmètre |
| check-features.sh --no-write | `✅ PASS` ; `✓ utility-capabilities: 0 provider documents checked` |
| check-release-coherence.sh | PASS, accord sur v1.6.0 |
| aic-release.sh --skip-smoke | PASS : rendus Copier des profils standard, lite, strict et docs ; check-release-coherence OK |
| tests/smoke-test.sh | Non concluant sur ce poste : bloqué en `[0a2/28]` puis `[0d/28]` puis `[0d2/28]` par trois suites qui échouent à l'identique sur HEAD (matchers précompilés, dogfood drift, dogfood update). Run faisant foi : la CI, sur ubuntu, macos et windows |
| Parité source ↔ template | `utility-reuse.md`, `check-utility-capabilities.sh` identiques à leurs `.jinja` ; `check-features.sh` ne diffère que par les 4 substitutions Jinja attendues |

## Limites de vérification assumées

Quatre suites du dépôt sont inexécutables sur ce poste Windows / Git Bash. Chacune
a été rejouée sur un `git worktree` de `HEAD` et y échoue **à l'identique** : ce
sont des limites d'environnement pré-existantes, pas des régressions de ce delta.

- `test-compiled-feature-matchers.sh` : 565 cas, 121 échecs, même chiffre sur HEAD.
- `check-dogfood-drift.sh` et `test-dogfood-drift-extra.sh` : le working tree est
  en CRLF alors que le rendu Copier produit du LF ; 141 drifts sur HEAD, 133 ici.
- `test-dogfood-update-preserves-frames.sh` : même famille.
- `test-features-search.sh` cas 6 : force `PATH=/usr/bin:/bin:/usr/sbin:/sbin` pour
  simuler l'absence de `yq`, ce qui rend aussi `jq` introuvable — `/usr/bin` est
  l'arborescence Git, non inscriptible sans droits administrateur.

Conséquence directe : `tests/smoke-test.sh` ne dépasse pas `[0d2/28]` sur ce
poste. Le run faisant foi est la CI (`template-smoke-test.yml`, matrice ubuntu /
macos / windows), déclenchée par le push. Ces cinq points sont tracés pour une
tâche `quality` dédiée ; ils ne sont pas traités ici, hors scope primaire.

Ce qui remplace le smoke local pour cette livraison : `aic-release.sh --skip-smoke`
(rendus Copier des quatre profils + cohérence release), la preuve de reprise
consommateur ci-dessous sur un rendu réel, et les suites ciblées du périmètre.

## Reprise consommateur, prouvée sur un rendu réel

Rendu `copier copy --vcs-ref=HEAD` du template vers un projet neuf, puis les trois
états qu'un consommateur traverse. C'est la vérification que demandait la question
« que se passe-t-il quand cette version est déployée chez les consommateurs ? ».

| État | Observé |
|---|---|
| Rendu neuf | `.ai/rules/utility-reuse.md` et `.ai/scripts/check-utility-capabilities.sh` présents ; `.ai/project/` **absent**, conforme à `_skip_if_exists` et à l'absence du dossier dans le template |
| Consommateur existant qui met à jour sans rien adopter (fiches présentes, aucune `capabilities`, pas de `.ai/project/`) | `✓ utility-capabilities: no declared capabilities (legacy adoption pending)` puis `✅ PASS`, exit 0 — le verdict de la gate ne change pas |
| Adoption d'une capacité (racine `Common Libraries` + fiche `type: contract`) | `✓ utility-capabilities: 1 provider documents checked` puis `✅ PASS` |
| Recherche par intention après adoption | `features-search.sh --json xlsx-export` remonte `core/xlsx-export`, dont ni le titre ni les `keywords` ne contiennent la clé |

Le chemin de reprise est documenté dans `MIGRATION.md`, section
« Capacités techniques — reprise après `copier update` (v1.6+) » : ce qui arrive,
ce qui n'arrive pas, les trois pièges qui font échouer la première déclaration
(globs dans `touches`, fichiers hors racine, deux environnements sur une fiche),
et le rollback.
