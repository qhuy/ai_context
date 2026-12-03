---
frame_id: "2026-11-25-socles-techniques-cahier-des-charges"
status: "done"
scope_probable: "core"
route: "pilot"
level: "high"
evidence: "Demandes de l'utilisateur du 2026-11-25 (session de cadrage) ; .docs/features/core/tech-stack-presets.md (lot 0) ; template/.ai/rules/tech-*.md.jinja et stack-auth.md.jinja (règles = spécification des socles) ; CONTRIBUTING.md (moratoire de surface, moratoire bash) ; .ai/guardrails.md § Non-goals ; .ai/workflows/dev.md, dev-annexe.md, dev-chantier.md (exécution autonome) ; essais Copier 9.19.1 consignés dans la fiche du lot 0."
next_hint: "Coller le prompt de reprise du § 0 dans une session où Codex répond. Premier geste : clore le lot 0, puis créer les fiches du § 10 et lancer le chantier."
created_at: "2026-11-25"
updated_at: "2026-11-25"
---

# Cahier des charges — ai_context : des règles et des socles techniques prêts à l'emploi

## 0. Prompt de reprise

À coller tel quel dans une nouvelle session ouverte sur le dépôt `qhuy/ai_context`, en local ou dans le cloud.

```text
Reprends le chantier « socles techniques » d'ai_context en autonomie complète, jusqu'aux PR.

1. Lis AGENTS.md, .ai/index.md, puis le cahier des charges
   .docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md en entier. Il fait foi.
   Les décisions du § 3 sont prises : applique-les sans me les redemander.
2. Récupère la branche claude/exciting-mayer-rfk4er et utilise-la comme base
   d'intégration : git fetch origin --tags, puis git checkout de cette branche. Elle
   contient le lot 0. Si des modifications locales non commitées bloquent le changement
   de branche, arrête-toi et dis-le-moi sans rien écraser.
   Si tu peux créer plusieurs branches et PR (machine locale), crée une branche et une PR
   par lot vers cette base, avec l'option de chantier autonome du dépôt (§ 11.1). Si tu
   es limité à une seule branche (session cloud), fais un commit par lot et une PR à la fin.
3. Vérifie les prérequis du § 11.1. Si Codex ne répond pas, arrête-toi et dis-moi
   exactement quoi installer ou configurer : ne remplace jamais Codex par une relecture
   faite par toi-même.
4. Clos le lot 0 (§ 2.2), puis crée les fiches du § 10. Je confirme ici leur création,
   avec les identifiants, titres, dépendances et périmètres écrits dans le cahier.
5. Exécute les lots dans l'ordre du § 10 avec la boucle du § 11 : à chaque fois que tu
   penses avoir terminé un lot, soumets-le à Codex. Tant que Codex trouve un manque ou
   un défaut, corrige, rejoue la suite complète et resoumets. Aucune limite de rondes.
6. Ne t'arrête que sur une situation du § 11.4. Tout le reste, tu le tranches toi-même
   en l'écrivant dans la fiche du lot.
7. Ne fusionne jamais. Livre des PR, puis donne-moi le compte rendu du § 11.6.
```

## 1. Vision

Aujourd'hui, `ai_context` installe des règles et des contrôles pour les agents. Demain, un projet créé avec `ai_context` démarre aussi avec un **socle technique qui fonctionne déjà** : un back dont l'authentification est construite et conforme aux normes, un front déjà branché sur ce back, une structure de dossiers, des tests et une chaîne de contrôle prêts.

Le résultat attendu tient en une phrase vérifiable : après `copier copy` avec une techno back et une techno front, **une seule commande** (`make check`) construit, teste et valide le projet généré, et **une seule commande** (`make dev`) le lance en local avec une connexion utilisateur qui fonctionne de bout en bout.

Les règles et le code ne sont pas deux produits : **les règles sont la spécification, le socle en est l'implémentation de référence**. Un écart entre les deux est un défaut.

## 2. État de départ

### 2.1 Lot 0 — règles par scope (fait, à clore)

Fiche `core/tech-stack-presets`. Livré sur la branche `claude/exciting-mayer-rfk4er` :

- questions Copier `back_tech` (`none`, `dotnet`, `go`) et `front_tech` (`none`, `react`, `expo`) ; `tech_profile` déprécié et compatible ;
- quatre presets de règles sur un socle commun de dix sections ; protocole d'authentification `stack-auth.md` ;
- test `tests/unit/test-tech-stack-presets.sh` : socle, matrice, compatibilité, mises à jour depuis v1.20.0.

### 2.2 Clôture du lot 0 (premier geste de la reprise)

1. Rejouer `bash tests/run-unit-tests.sh` et `bash tests/smoke-test.sh` sur la tête de branche.
2. Soumettre l'intervalle complet à Codex (revue adverse `risky`, § 11.2). La revue du 2026-11-25 a été faite par Claude seul (« revue non croisée ») : elle ne suffit pas.
3. Déposer la preuve de revue dans le dossier de la fiche, puis passer la fiche en `done`.

État de la suite au 2026-11-25, dans la session cloud (111 tests, 108 verts, deux passages identiques) :

- `test-dev-batch` et `test-run-unit-tests` échouent aussi sur `main` : hérités de l'environnement, à revérifier sur la machine de reprise.
- `test-hook-index-bounded-refresh` échoue quand la suite tourne en parallèle et passe seul, sur la branche comme sur `main`. **Non départagé** : rejouer `bash .ai/scripts/check-baseline-regression.sh --base=origin/main` pour savoir s'il est hérité ou introduit.
- `tests/smoke-test.sh` est vert.

## 3. Décisions prises

Ces décisions sont **arrêtées**. Elles évitent tout arrêt pendant l'exécution. Pour en changer une, modifier ce paragraphe avant de lancer la reprise.

| N° | Décision | Raison | Écarté |
|---|---|---|---|
| D1 | Le code de départ est **optionnel** : question Copier `starter_code` (booléen, défaut `false`), posée seulement si une techno est choisie. | Ajout rétro-compatible à défaut sûr : version mineure, aucun projet existant ne reçoit de code sans le demander. | Générer le code d'office. |
| D2 | Le code de départ est **généré une fois**, puis il appartient au projet. `copier update` ne le réécrit jamais, ne le recrée pas s'il a été supprimé, et ne produit aucun `.rej` dessus. | Un code applicatif diverge dès le premier jour ; le mettre à jour par gabarit détruirait le travail du projet. | Synchronisation continue du code par `copier update`. |
| D3 | Arborescence fixe : `apps/api` (back), `apps/mobile` (Expo, Flutter), `apps/web` (React), `packages/api-client` (client généré), `infra/` (services locaux), `Makefile` à la racine. | Un seul schéma à documenter, à tester et à enseigner aux agents. | Chemins configurables. |
| D4 | **Le back ne stocke aucun mot de passe.** Il valide des jetons émis par un fournisseur d'identité OpenID Connect. Le socle fournit un fournisseur d'identité de développement en conteneur et un émetteur de jetons de test. | « Ne jamais écrire son propre serveur d'identité » : c'est la pratique recommandée (RFC 9700, OWASP ASVS). Le socle reste indépendant du fournisseur. | Comptes et mots de passe gérés par le back : lot facultatif en fin de chantier (§ 10, lot 12). |
| D5 | Fournisseurs de production documentés et testés par configuration : **Supabase Auth** (profil par défaut, cohérent avec le choix « Supabase d'abord »), Keycloak, Auth0, Entra ID, Zitadel. | Changer de fournisseur = changer trois variables d'environnement. | Coupler le code à un fournisseur. |
| D6 | Le contrat d'API est un fichier **OpenAPI 3.1** versionné (`apps/api/openapi.yaml`). Le back est testé contre lui ; le client TypeScript et le client Dart sont générés depuis lui. | Une seule source de vérité entre back et front, vérifiable en CI. | Types recopiés à la main. |
| D7 | Une **suite de conformité** unique, indépendante de la techno, teste tout socle back en boîte noire par HTTP (authentification, droits, erreurs, pagination, en-têtes). | Garantit que Go, .NET et Python offrent exactement le même contrat et la même sécurité. | Tests de sécurité réécrits par techno. |
| D8 | Base de données : **PostgreSQL**. Un module d'exemple complet (« notes ») sert de modèle ; `make remove-example` le retire proprement. | Un exemple réel montre l'architecture ; il ne doit pas encombrer un vrai projet. | Socle sans exemple, ou exemple impossible à retirer. |
| D9 | Technos couvertes, dans cet ordre : Go, Expo, .NET, React/Next, Python (FastAPI), Flutter. Chaque techno livre **son preset de règles et son socle**. | Go + Expo est la paire retenue ; les autres suivent le même cahier des charges. | Applications natives séparées (Swift et Kotlin) : deux bases de code, hors périmètre. |
| D10 | Aucun script nouveau dans le moteur bash livré aux projets (`.ai/scripts`). L'outillage des socles vit dans le projet généré (`Makefile`, Go, Node) ; les preuves vivent dans `tests/`. | Moratoire bash de `CONTRIBUTING.md`. | Étendre le runtime bash. |
| D11 | Version : **mineure** pour chaque lot (questions et valeurs ajoutées, rien de retiré). Le positionnement du README et `.ai/guardrails.md` sont mis à jour : « règles, et socle technique optionnel ». | Moratoire de surface : ajout compatible. Les non-goals actuels restent vrais. | Version majeure. |
| D12 | Code et identifiants en anglais ; documentation du projet généré dans la langue de `commit_language`. | Convention courante, lisible par tous les outils. | Code en français. |
| D13 | Versions des dépendances **figées** et fichiers de verrouillage versionnés ; configuration de mise à jour automatique des dépendances générée. | Un socle doit se reconstruire à l'identique et rester à jour sans effort. | Versions flottantes. |
| D14 | Revue de chaque lot par **Codex**, sans plafond de rondes (§ 11). | Demande explicite du mainteneur. | Relecture par l'auteur. |

## 4. Principes non négociables

1. **Règle = spécification.** Toute règle d'un fichier `tech-*.md` ou de `stack-auth.md` que le socle peut respecter est respectée par le socle, et vérifiée par un test ou un contrôle statique. Si une règle se révèle fausse ou inapplicable, on corrige la règle dans le même lot.
2. **Rien n'est déclaré sans preuve.** Chaque exigence porte un identifiant et une preuve exécutable (§ 9). « Ça devrait marcher » n'existe pas.
3. **Compatibilité totale.** Un projet existant qui fait `copier update` ne reçoit aucun code, aucune question bloquante, aucun `.rej`. Preuve par test de mise à jour, comme au lot 0.
4. **Sûr par défaut.** Route protégée par défaut, entrée validée par défaut, secret absent du dépôt, dépendance figée.
5. **Démarrage en une commande.** `make dev` et `make check` fonctionnent sur un poste neuf avec Docker, sans compte externe.
6. **Retirable.** Tout ce qui est exemple se retire par une commande ; tout ce qui est optionnel s'éteint par configuration.
7. **Pas de promesse cachée.** La documentation dit ce qui est prouvé, sur quelles versions, et ce qui ne l'est pas.

## 5. Mécanique de génération (lot 1)

| Id | Exigence |
|---|---|
| GEN-1 | Question `starter_code` selon D1. Manifeste de surface mis à jour, justification écrite dans la fiche. |
| GEN-2 | Avec `starter_code=true`, `copier copy` génère `apps/api` si `back_tech` est choisi, `apps/mobile` ou `apps/web` selon `front_tech`, `packages/api-client` si les deux existent, `infra/`, `Makefile`, `.env.example`. |
| GEN-3 | Génération unique selon D2. Trois scénarios prouvés par test : code modifié puis update (intact, aucun `.rej`) ; fichier d'exemple supprimé puis update (non recréé) ; projet sans code puis `starter_code` activé à l'update (code créé). Le mécanisme Copier retenu est choisi par essai réel et justifié dans la fiche ; candidats : exclusion selon le type d'opération, `_skip_if_exists`. |
| GEN-4 | Les fichiers de code sont copiés tels quels ; seuls ceux qui portent le nom du projet sont des gabarits. Aucun conflit entre accolades Jinja et JSX, Go ou Dart (preuve : `test-template-jinja-raw-braces`). |
| GEN-5 | `Makefile` racine : `dev`, `check`, `test`, `lint`, `build`, `migrate`, `gen-client`, `remove-example`. `check` enchaîne tous les contrôles bloquants des deux applications et sort en erreur au premier échec. |
| GEN-6 | `infra/compose.yaml` : PostgreSQL et fournisseur d'identité de développement, données d'essai chargées, aucun secret réel. |
| GEN-7 | Les scopes `back` et `front` du projet généré reçoivent des `touches` cohérents avec `apps/api`, `apps/mobile`, `apps/web` ; les règles Cursor ciblent ces chemins. |
| GEN-8 | CI du projet généré (`.github/workflows/app-ci.yml`, si Git et CI activés) : contrôle, tests, construction, dépendances vulnérables, dérive du contrat OpenAPI, détection de secrets. |
| GEN-9 | Le quality gate du projet (`.ai/quality/QUALITY_GATE.md`) cite `make check` comme commande de suite complète quand le socle est présent (`quality.full_test_cmd`). |

## 6. Exigences transverses à tous les socles

### 6.1 Architecture et structure des dossiers

| Id | Exigence | Preuve |
|---|---|---|
| ARC-1 | L'arborescence générée est exactement celle de la section « Structure des dossiers » du preset. | Test de structure comparant le rendu à la liste du preset. |
| ARC-2 | Les frontières (un domaine n'importe pas un autre, l'interface ne contient pas de logique métier, une feature n'importe pas une autre) sont **verrouillées par un contrôle statique** qui échoue en CI. | Contrôle d'imports propre à la techno + un test « témoin » qui prouve que la violation est détectée. |
| ARC-3 | Un point d'entrée unique câble les dépendances ; aucune variable globale mutable. | Revue + contrôle statique quand il existe. |
| ARC-4 | Le module d'exemple « notes » traverse toutes les couches et sert de modèle documenté. | Présence + tests. |

### 6.2 Authentification et droits

| Id | Exigence | Preuve |
|---|---|---|
| AUT-1 | Le back valide chaque jeton : signature par clés publiques en cache avec rotation, émetteur, audience, expiration, liste blanche d'algorithmes. | Suite de conformité : jeton absent, expiré, mal signé, mauvais émetteur, mauvaise audience, algorithme `none` ⇒ `401`. |
| AUT-2 | Refus par défaut : toute route non déclarée publique exige un utilisateur authentifié. | Test d'inventaire qui parcourt toutes les routes en anonyme. |
| AUT-3 | Droits vérifiés côté serveur par endpoint ; rôles ou permissions lus dans le jeton ; cloisonnement par propriétaire sur le module d'exemple. | Conformité : droit insuffisant ⇒ `403` ; ressource d'un autre utilisateur ⇒ refus. |
| AUT-4 | Enregistrement de l'utilisateur à sa première requête valide (clé : émetteur + sujet) ; endpoint `GET /v1/me` ; suppression de compte `DELETE /v1/me`. | Conformité. |
| AUT-5 | Mobile : connexion dans le navigateur du système, Authorization Code + PKCE, jetons dans le trousseau sécurisé, rafraîchissement unique partagé, déconnexion avec révocation et purge. | Tests unitaires du module de session + scénario de bout en bout contre le fournisseur de développement. |
| AUT-6 | Web : aucune donnée de session accessible au JavaScript. Le back porte la session par cookie `HttpOnly; Secure; SameSite`, avec protection CSRF. | Conformité « web » : cookie non lisible, requête modifiante sans jeton CSRF ⇒ refus. |
| AUT-7 | Limitation de débit sur les endpoints sensibles ; journal de sécurité sans jeton ni donnée personnelle. | Test de déclenchement + test qui cherche un jeton dans les journaux. |
| AUT-8 | Changer de fournisseur d'identité ne demande que de la configuration. Profils documentés selon D5. | Suite de conformité rejouée avec deux émetteurs différents. |

### 6.3 Sécurité générale

| Id | Exigence | Preuve |
|---|---|---|
| SEC-1 | Entrées validées à la frontière, taille bornée, champs inconnus refusés sur les entrées publiques. | Conformité. |
| SEC-2 | Accès aux données toujours paramétré ; aucun SQL construit par concaténation. | Contrôle statique + revue. |
| SEC-3 | Erreurs au format `application/problem+json` stable ; aucun détail interne dans une réponse. | Conformité : erreur provoquée, corps inspecté. |
| SEC-4 | En-têtes de sécurité et CORS sur liste blanche, gérés en un seul endroit. | Conformité. |
| SEC-5 | Aucun secret dans le dépôt, l'image ou l'application ; `.env.example` sans valeur réelle. | Détection de secrets en CI du gabarit et du projet. |
| SEC-6 | Dépendances sans vulnérabilité connue au moment du lot ; contrôle rejoué en CI. | `govulncheck`, `npm audit`, `dotnet list package --vulnerable`, `pip-audit`, selon la techno. |
| SEC-7 | Image de production minimale, utilisateur non privilégié, système de fichiers en lecture seule possible. | Inspection de l'image en test. |
| SEC-8 | Table de correspondance livrée : chaque exigence OWASP ASVS applicable au socle (niveau 2 visé) et, pour le mobile, MASVS, pointe vers son test ou est marquée « à la charge du projet ». | Document `docs/security-baseline.md` du projet généré, relu par Codex. |

### 6.4 Modularité, réutilisabilité, maintenabilité

| Id | Exigence | Preuve |
|---|---|---|
| MOD-1 | Ajouter un domaine ou une feature = copier le module d'exemple ; la procédure est écrite et tient en une page. | Guide + exécution de la procédure par Codex sur un rendu neuf. |
| REU-1 | Front : composants `ui/` documentés dans `docs/design-system-registry.md`, pré-rempli avec les composants livrés. Back : briques transverses uniques (erreurs, pagination, validation, transaction). | Test : chaque composant générique livré figure au registry. |
| REU-2 | Le client d'API est généré, jamais écrit à la main ; `make gen-client` est reproductible. | CI : régénération sans différence. |
| MNT-1 | Typage strict, analyse statique et formatage imposés ; zéro avertissement. | `make lint`. |
| MNT-2 | Versions figées selon D13 ; configuration de mise à jour automatique générée. | Présence + construction reproductible. |
| MNT-3 | Chaque socle a un `README.md` : démarrer, structure, ajouter une feature, variables, déployer, retirer l'exemple. | Relecture par Codex en suivant le guide pas à pas. |

### 6.5 Performance et coût d'hébergement

Les seuils chiffrés ci-dessous sont des **hypothèses de départ**. Chaque lot les mesure, consigne la valeur obtenue comme référence, et la CI échoue ensuite sur une dégradation de plus de 20 %.

| Id | Exigence | Preuve |
|---|---|---|
| PRF-1 | Back : démarrage jusqu'à « prêt » en moins d'une seconde (Go), trois secondes (.NET, Python) ; arrêt propre sur signal. | Test de démarrage et d'arrêt. |
| PRF-2 | Back : aucune requête dans une boucle sur les listes ; pagination obligatoire ; index présents. | Test qui compte les requêtes SQL d'un appel de liste. |
| PRF-3 | Back : image de production de moins de 30 Mo (Go), 150 Mo (.NET, Python) ; mémoire au repos mesurée. | Mesure en test, référence consignée. |
| PRF-4 | Front : listes virtualisées, images dimensionnées, chargement différé des écrans ; taille du paquet mesurée. | Contrôle statique + mesure, référence consignée. |
| PRF-5 | Le back tourne sur un hébergement qui s'arrête au repos : aucun état en mémoire indispensable, aucune tâche de fond obligatoire. | Test : redémarrage entre deux requêtes, session toujours valide. |

### 6.6 Données, observabilité, exploitation

| Id | Exigence | Preuve |
|---|---|---|
| DAT-1 | Migrations versionnées, rejouables, exécutées dans une étape séparée du démarrage. | `make migrate` sur base vide, deux fois. |
| DAT-2 | Tests d'intégration contre une vraie base PostgreSQL, isolés et rejouables. | Suite d'intégration. |
| OBS-1 | Journaux structurés avec identifiant de requête propagé ; endpoints de santé et de disponibilité ; métriques de base exposées et désactivables. | Conformité + test. |
| EXP-1 | `Dockerfile` de production et guide de déploiement pour un hébergement à l'usage ; variables documentées dans `.env.example`. | Construction de l'image en CI. |
| EXP-2 | Mobile : profils de construction (`development`, `preview`, `production`), version d'exécution explicite, guide de publication sur les stores. | Présence + export du paquet en CI. |

### 6.7 Expérience utilisateur, accessibilité, vie privée

| Id | Exigence | Preuve |
|---|---|---|
| UX-1 | Chaque écran livré gère chargement, vide, erreur, succès ; thème clair et sombre ; textes traduits (français, anglais). | Tests de composants. |
| UX-2 | Accessibilité : libellés, rôles, taille de cible, navigation clavier sur le web. | Contrôle d'accessibilité automatisé + tests. |
| PRV-1 | Données personnelles minimales ; suppression de compte effective ; rien de personnel dans les journaux ni l'analytique. | Conformité + test de journaux. |

### 6.8 Qualité

| Id | Exigence | Preuve |
|---|---|---|
| QLT-1 | `make check` couvre : formatage, analyse statique, frontières d'architecture, tests unitaires, tests d'intégration, conformité, construction, vulnérabilités. | Exécution sur un rendu neuf. |
| QLT-2 | Couverture de tests du socle d'au moins 80 % des lignes sur la logique métier et l'authentification ; seuil imposé en CI. | Rapport de couverture. |
| QLT-3 | Chaque défaut trouvé pendant le chantier donne un test qui échoue avant la correction. | Historique des commits du lot. |

## 7. Spécification par techno

Chaque techno livre deux choses : son **preset de règles** (`tech-<techno>.md`, sur le socle de dix sections, s'il n'existe pas déjà) et son **socle de code**. Les presets Python et Flutter ajoutent une valeur à `back_tech` ou `front_tech`.

| Techno | Scope | Preset | Socle : choix imposés |
|---|---|---|---|
| Go | back | existe | Bibliothèque standard HTTP, `pgx` + `sqlc`, `goose`, `slog`, `golang-jwt` + cache de clés, binaire statique, image distroless. |
| .NET | back | existe | ASP.NET Core API minimale, structure Clean Architecture + CQRS du preset, Dapper, `JwtBearer`, xUnit, image d'exécution réduite. |
| Python | back | **à écrire** | FastAPI, Pydantic v2, SQLAlchemy 2 asynchrone ou `asyncpg`, Alembic, `pytest`, `ruff`, `mypy` strict, `uv` pour les dépendances. |
| Expo | front | existe | Expo Router, `expo-auth-session`, `expo-secure-store`, TanStack Query, React Hook Form + Zod, interface `react-native-reusables` (portage de shadcn/ui) sur NativeWind, version stable figée (révision du mainteneur du 26/11/2026), Jest, profils EAS. Cible web par cookie. |
| React/Next | front | existe | Next.js App Router, session par cookie portée par le back, TanStack Query, interface `shadcn/ui` officiel (outil `shadcn`) sur Tailwind, version stable figée (révision du mainteneur du 26/11/2026), Vitest, Playwright. |
| Flutter | front | **à écrire** | Dart, organisation par feature, `go_router`, gestion d'état unique (Riverpod), `flutter_appauth`, `flutter_secure_storage`, client généré depuis OpenAPI, interface `shadcn_ui` (portage communautaire de shadcn/ui) à la place de Material, version stable figée (révision du mainteneur du 26/11/2026), tests de widgets. |

Supabase n'est pas une techno de socle : c'est un **fournisseur** (identité, base PostgreSQL) couvert par D5 et par un guide de branchement.

Contenu minimal de tout socle back : configuration validée au démarrage, serveur avec délais et arrêt propre, chaîne de middlewares (identifiant de requête, journal, reprise sur erreur, en-têtes de sécurité, CORS, limitation de débit, taille de corps), réponses d'erreur unifiées, authentification et droits, domaine `users`, domaine d'exemple `notes` (créer, lire, lister paginé, modifier, supprimer, cloisonné par propriétaire), santé, migrations, tests, `Dockerfile`.

Contenu minimal de tout socle front : navigation avec zone publique et zone authentifiée, module de session, client d'API généré, thème, composants `ui/` de base inscrits au registry, écrans connexion, profil, liste et formulaire de notes, traduction, tests, configuration de construction.

## 8. Contrat entre back et front

| Id | Exigence |
|---|---|
| CTR-1 | `apps/api/openapi.yaml` décrit toutes les routes, les schémas, les erreurs et les droits requis. Il est identique pour Go, .NET et Python. |
| CTR-2 | Routes de référence : `GET /healthz`, `GET /readyz`, `GET /v1/me`, `DELETE /v1/me`, `GET|POST /v1/notes`, `GET|PATCH|DELETE /v1/notes/{id}` ; pour le web : `GET /auth/login`, `GET /auth/callback`, `POST /auth/logout`, `GET /auth/session`. |
| CTR-3 | Pagination par curseur, tri stable, forme d'erreur unique, codes d'erreur énumérés. |
| CTR-4 | La suite de conformité (D7) vit dans le dépôt du gabarit, se lance contre une URL, et constitue le critère d'acceptation de tout socle back. |
| CTR-5 | Toute paire back × front est prouvée : le client généré de chaque front passe un scénario complet (connexion, création, liste, déconnexion) contre chaque back. |

## 9. Stratégie de preuve

1. **Dans le projet généré** : `make check` (QLT-1).
2. **Dans le gabarit** : un test par lot rend le projet, lance `make check`, puis la suite de conformité et le scénario de bout en bout. Une matrice CI couvre toutes les paires et les cas « back seul », « front seul ».
3. **Compatibilité** : tests de mise à jour depuis la dernière version publiée, avec et sans `starter_code`.
4. **Traçabilité** : `docs/starters-traceability.md` dans le gabarit liste chaque identifiant d'exigence de ce cahier, le lot qui le livre et le test qui le prouve. Une exigence sans preuve bloque la clôture du lot.
5. **Témoins** : chaque contrôle automatique (frontière d'architecture, inventaire des routes, détection de secrets) a un test qui introduit volontairement la faute et vérifie qu'elle est détectée.

## 10. Lots et fiches

Chaque lot a sa fiche sous `.docs/features/core/`, créée en phase `spec` à la reprise. Un lot n'est commencé que si ses dépendances sont livrées.

| Lot | Fiche | Livrable | Dépend de |
|---|---|---|---|
| 0 | `core/tech-stack-presets` | Règles par scope (fait, à clore § 2.2). | — |
| 1 | `core/starter-engine` | Mécanique de génération (§ 5), `Makefile`, `infra/`, CI du projet, matrice CI vide prête. | 0 |
| 2 | `core/starter-api-contract` | OpenAPI de référence, suite de conformité, émetteur de test, fournisseur d'identité de développement (§ 6.2, § 8). | 1 |
| 3 | `core/starter-go-api` | Socle Go conforme. | 2 |
| 4 | `core/starter-expo-app` | Socle Expo branché sur le back, cibles mobile et web. | 3 |
| 5 | `core/starter-dotnet-api` | Socle .NET conforme. | 2 |
| 6 | `core/starter-react-web` | Socle React/Next avec session par cookie. | 3 |
| 7 | `core/tech-python-preset` | Preset de règles Python + valeur `python` de `back_tech`. | 0 |
| 8 | `core/starter-python-api` | Socle FastAPI conforme. | 2, 7 |
| 9 | `core/tech-flutter-preset` | Preset de règles Flutter + valeur `flutter` de `front_tech`. | 0 |
| 10 | `core/starter-flutter-app` | Socle Flutter branché sur le back. | 3, 9 |
| 11 | `core/starter-proof-and-docs` | Matrice complète des paires, traçabilité, guides fournisseurs (dont Supabase), README, positionnement, `MIGRATION.md`, `CHANGELOG.md`, exemples. | 3 à 10 |
| 12 | `core/starter-local-accounts` | Facultatif : comptes gérés par le back (Argon2id, réinitialisation, second facteur). Ne se lance que sur demande explicite. | 11 |

**Révision du mainteneur (02/12/2026, lot 10)** : deux vérifications du socle Flutter restent à la charge du projet qui l'adopte, et non du lot : le parcours d'authentification sur appareil (émulateur Android et simulateur iOS : connexion dans le navigateur du système, retour dans l'application, redémarrage avec la session gardée, déconnexion puis redémarrage sans session ; AUT-5, MNT-3) et l'analyse de sécurité des bibliothèques natives iOS (pods ou SwiftPM ; SEC-6). Motif : elles exigent Xcode, CocoaPods ou SwiftPM et les émulateurs, absents du poste de construction. La documentation du projet généré (README de `apps/mobile` et `docs/security-baseline.md`) marque ces deux points « à la charge du projet », avec la marche à suivre : outils nécessaires, étapes du parcours, inventaire des pods ou de SwiftPM.

**Terminé, pour un lot** : toutes ses exigences ont leur preuve dans la table de traçabilité ; `make check` est vert sur un rendu neuf ; la suite complète du gabarit est verte ; la compatibilité est prouvée ; la documentation est à jour ; Codex n'a plus rien à ajouter (§ 11).

## 11. Exécution autonome

### 11.1 Prérequis à vérifier avant tout

| Prérequis | Vérification |
|---|---|
| Codex répond | `bash .ai/scripts/aic-dev-probe.sh --level=risky --author=claude` annonce un relecteur `codex` et `crossed=yes`. |
| Outils | `copier`, `yq` version 4 (celui de Mike Farah, pas l'enveloppe Python), `jq`, `rsync`, Docker, Go, Node, .NET, Python avec `uv`, Flutter : chacun requis seulement pour son lot. |
| Étiquettes Git | `git fetch --tags` (les tests de mise à jour en dépendent). |
| Droits | Pouvoir pousser des branches et ouvrir des PR sur `qhuy/ai_context`. |

Sur une machine où plusieurs branches et PR sont possibles, lancer le chantier par l'option du dépôt : `AI_CONTEXT_DEV_UNATTENDED=1 bash .ai/scripts/aic.sh dev launch socles-techniques <fiches…> --base=claude/exciting-mayer-rfk4er`, puis suivre `.ai/workflows/dev-chantier.md`. Dans une session limitée à une seule branche, exécuter les mêmes étapes en session, un commit par lot, une PR à la fin.

### 11.2 Boucle d'un lot

1. **Planifier** : `aic-dev-plan` sur la fiche ; lire les presets et `stack-auth.md` ; inscrire surfaces, ordre et preuves au worklog.
2. **Implémenter**, test d'abord pour chaque exigence.
3. **Vérifier soi-même** : `make check` sur un rendu neuf, suite complète du gabarit, quality gate, table de traçabilité à jour.
4. **Soumettre à Codex**, deux questions distinctes, dans un contexte neuf :
   - revue adverse du delta : `bash .ai/scripts/adverse-review.sh --author=claude --adverse=codex --staged` au niveau calculé par `review-level.sh` ;
   - revue de complétude : « Voici le cahier des charges et la table de traçabilité. Quelles exigences du lot ne sont pas satisfaites, pas prouvées, ou prouvées par un test qui ne prouve rien ? Que manque-t-il pour qu'un développeur démarre réellement avec ce socle ? »
5. **Boucler** : tout défaut ou manque signalé est soit corrigé, soit réfuté par une preuve exécutable jointe à la soumission suivante. Puis retour à l'étape 3. **Aucun plafond de rondes.** Chaque ronde est consignée au worklog : constats, corrections, preuves.
6. **Livrer** quand Codex répond qu'il n'a plus rien à ajouter sur les deux questions : preuve de revue déposée, fiche à jour, commit en français, push, PR.
   **Révision du mainteneur (27/11/2026, lots 04 à 11)** : le lot est aussi livré dès qu'une même ronde, sur le même delta, rend une revue adverse sans constat bloquant ni majeur ouvert et une revue de complétude sans manque majeur. La question de complétude demande à Codex de classer chaque manque en majeur ou mineur ; l'agent ne reclasse jamais un constat. Les mineurs encore ouverts sont listés dans la description de la PR et sous `## À vérifier avant fusion` ; la preuve exportée est la revue Codex réelle de cette ronde, verdict inchangé.
   **Décision du mainteneur (27/11/2026, lot 04 seulement)** : le lot 04 est livré sur sa ronde 32, quel que soit son résultat ; ses constats encore ouverts sont listés dans la PR comme à corriger avant fusion.

### 11.3 Fin du chantier

Quand tous les lots sont livrés, soumettre à Codex le cahier des charges entier et la table de traçabilité complète, avec la même question de complétude. Boucler de la même façon jusqu'à ce qu'il n'ait plus rien à ajouter.

### 11.4 Seules situations d'arrêt

1. Codex ne répond plus après trois essais espacés : s'arrêter, ne pas le remplacer.
2. Un secret ou un compte externe est indispensable et absent.
3. Une action irréversible ou hors dépôt est nécessaire (publication, suppression, fusion).
4. Une exigence de ce cahier se révèle impossible ou contradictoire avec une décision du § 3 : s'arrêter avec la preuve et une proposition.
5. Un changement de contrat public exigerait une version majeure.
6. Toute autre situation classée « arrêt » par `.ai/workflows/dev-chantier.md`.

Hors de ces cas, l'agent tranche lui-même, écrit sa décision et sa raison dans la fiche du lot, et continue.

### 11.5 Interdits pendant l'exécution

- Désactiver, sauter ou affaiblir un test pour passer au vert.
- Déclarer une exigence satisfaite sans preuve exécutable.
- Fusionner une PR, forcer un push, réécrire l'historique d'une branche poussée.
- Élargir le périmètre au-delà de ce cahier ; une bonne idée hors périmètre va dans « Suites possibles » de la fiche.

### 11.6 Compte rendu final

Par lot : PR, exigences livrées, nombre de rondes avec Codex, décisions prises sans humain, mesures de performance consignées, réserves. Puis : ce qui reste à faire par le mainteneur (relire, fusionner, publier la version).

## 12. Risques et parades

| Risque | Parade |
|---|---|
| Le code généré vieillit plus vite que les règles. | D13 ; matrice CI planifiée chaque semaine sur le gabarit ; échec = alerte. |
| `copier update` abîme du code applicatif. | D2 et GEN-3, prouvés par test avant tout autre lot. |
| Les socles divergent entre technos. | D6 et D7 : un seul contrat, une seule suite de conformité. |
| Une faille dans l'authentification de référence se propage à tous les projets. | D4 (pas de mot de passe stocké), SEC-8, revue Codex centrée sécurité à chaque lot, note de sécurité dans `SECURITY.md`. |
| Le chantier est trop large pour être relu. | Un lot = une PR, dans l'ordre des dépendances ; chaque PR porte sa table de traçabilité. |
| La boucle sans plafond tourne à vide. | Chaque ronde doit fermer au moins un constat ou en réfuter un par une preuve ; sinon c'est la situation d'arrêt n° 4. |
| Comportements non documentés de Copier. | Chaque mécanisme est prouvé par essai réel et verrouillé par test, comme au lot 0. |

## 13. Hors périmètre

- Applications natives séparées en Swift et Kotlin.
- Fonctions métier au-delà du module d'exemple (paiement, notifications, messagerie).
- Infrastructure de production (réseau, bases gérées, supervision) : seuls l'image et un guide de déploiement sont livrés.
- Parité d'automatisation entre agents : inchangée par ce chantier.

## 14. Terminé, pour le chantier

1. Les lots 0 à 11 sont livrés en PR, chacun validé par Codex sans réserve restante.
2. Pour chaque paire back × front, un projet neuf passe `make check`, la suite de conformité et le scénario de bout en bout, en CI du gabarit.
3. Un projet existant se met à jour sans code imposé ni `.rej`.
4. La table de traçabilité ne contient aucune exigence sans preuve.
5. Le README d'`ai_context` décrit honnêtement ce qui est livré, prouvé, et sur quelles versions.
