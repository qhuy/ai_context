# Couverture du chantier `2026-11-26-socles-techniques`

Base : `origin/claude/exciting-mayer-rfk4er`. Chaque élément des sections « Comportement attendu » et « Validation » des fiches est couvert par au moins un lot.

| Élément | Lots | Texte |
|---|---|---|
| `core/tech-python-preset#attendu-1` | 01 | PRE-1 : `tech-python.md` porte les dix sections du socle, dans l'ordre, avec les trois sous-sections du quality gate, et renvoie à `.ai/rules/stack-auth.md` et |
| `core/tech-python-preset#attendu-2` | 01 | PRE-2 : `back_tech` accepte la valeur `python` ; le défaut reste `none` et les valeurs existantes sont inchangées. |
| `core/tech-python-preset#attendu-3` | 01 | PRE-3 : avec `back_tech=python`, `.ai/rules/tech-python.md` et `.ai/rules/stack-auth.md` sont rendus et listés dans `.ai/index.md` ; aucun autre preset back n' |
| `core/tech-python-preset#attendu-4` | 01 | PRE-4 : un projet existant qui fait `copier update` ne reçoit aucune question bloquante ni `.rej` ; ses règles et réponses sont conservées, y compris celles |
| `core/tech-python-preset#attendu-5` | 01 | PRE-5 : la documentation (`docs/variables.md`, exemple, `MIGRATION.md`, `CHANGELOG.md`) et le contrôle de dérive du dogfood décrivent et vérifient la nouvel |
| `core/tech-python-preset#attendu-6` | 01 | PRE-6 : les règles du preset reflètent la pile du § 7 et listent des commandes bloquantes exécutables par le futur socle : `ruff` (formatage et analyse), `m |
| `core/tech-python-preset#validation-1` | 01 | PRE-1 : `tests/unit/test-tech-stack-presets.sh`, volet « socle commun », vérifie les dix sections, leur ordre, les trois sous-sections et les renvois ; le te |
| `core/tech-python-preset#validation-2` | 01 | PRE-2 : volet « une techno par scope » étendu : rendu avec `back_tech=python` et `tests/unit/test-surface-manifest.sh` vert avec la nouvelle valeur. |
| `core/tech-python-preset#validation-3` | 01 | PRE-3 : cas de matrice ajoutés à `test-tech-stack-presets.sh` (python seul côté back, python × react, python × expo, python avec `front_tech=none`) : fich |
| `core/tech-python-preset#validation-4` | 01 | PRE-4 : scénarios `copier update` depuis la dernière étiquette publiée, en deux passes, avec et sans la nouvelle valeur : aucun `.rej`, réponses et règles |
| `core/tech-python-preset#validation-5` | 01 | PRE-5 : étape du smoke-test et `.ai/scripts/check-dogfood-drift.sh` exécutés avec la nouvelle valeur ; relecture des notes de migration. |
| `core/tech-python-preset#validation-6` | 01 | PRE-6 : vérification que chaque commande bloquante citée existe dans la pile du § 7 ; revue par un praticien de la techno (point à revalider). |
| `core/tech-flutter-preset#attendu-1` | 02 | PRE-1 : `tech-flutter.md` porte les dix sections du socle, dans l'ordre, avec les trois sous-sections du quality gate, et renvoie à `.ai/rules/stack-auth.md` e |
| `core/tech-flutter-preset#attendu-2` | 02 | PRE-2 : `front_tech` accepte la valeur `flutter` ; le défaut reste `none` et les valeurs existantes sont inchangées. |
| `core/tech-flutter-preset#attendu-3` | 02 | PRE-3 : avec `front_tech=flutter`, `.ai/rules/tech-flutter.md` et `.ai/rules/stack-auth.md` sont rendus et listés dans `.ai/index.md` ; aucun autre preset fron |
| `core/tech-flutter-preset#attendu-4` | 02 | PRE-4 : un projet existant qui fait `copier update` ne reçoit aucune question bloquante ni `.rej` ; ses règles et réponses sont conservées, y compris celles |
| `core/tech-flutter-preset#attendu-5` | 02 | PRE-5 : la documentation (`docs/variables.md`, exemple, `MIGRATION.md`, `CHANGELOG.md`) et le contrôle de dérive du dogfood décrivent et vérifient la nouvel |
| `core/tech-flutter-preset#attendu-6` | 02 | PRE-6 : les règles du preset reflètent la pile du § 7 et listent des commandes bloquantes exécutables par le futur socle : `dart format`, `flutter analyze`, |
| `core/tech-flutter-preset#attendu-7` | 02 | PRE-7 : la règle Cursor `front.mdc` prend en compte Flutter (chemins `apps/mobile`, étape design system) sans rien changer pour React et Expo. |
| `core/tech-flutter-preset#validation-1` | 02 | PRE-1 : `tests/unit/test-tech-stack-presets.sh`, volet « socle commun », vérifie les dix sections, leur ordre, les trois sous-sections et les renvois ; le te |
| `core/tech-flutter-preset#validation-2` | 02 | PRE-2 : volet « une techno par scope » étendu : rendu avec `front_tech=flutter` et `tests/unit/test-surface-manifest.sh` vert avec la nouvelle valeur. |
| `core/tech-flutter-preset#validation-3` | 02 | PRE-3 : cas de matrice ajoutés à `test-tech-stack-presets.sh` (flutter × go, flutter × dotnet, flutter avec `back_tech=none`, flutter × python une fois le  |
| `core/tech-flutter-preset#validation-4` | 02 | PRE-4 : scénarios `copier update` depuis la dernière étiquette publiée, en deux passes, avec et sans la nouvelle valeur : aucun `.rej`, réponses et règles |
| `core/tech-flutter-preset#validation-5` | 02 | PRE-5 : étape du smoke-test et `.ai/scripts/check-dogfood-drift.sh` exécutés avec la nouvelle valeur ; relecture des notes de migration. |
| `core/tech-flutter-preset#validation-6` | 02 | PRE-6 : vérification que chaque commande bloquante citée existe dans la pile du § 7 ; revue par un praticien de la techno (point à revalider). |
| `core/tech-flutter-preset#validation-7` | 02 | PRE-7 : test de rendu de `.cursor/rules/front.mdc` avec `front_tech=flutter` et avec `react` et `expo` (sortie inchangée pour ces deux-là). |
| `core/starter-engine#attendu-1` | 03 | GEN-1 : `starter_code` est une question booléenne à défaut `false`, posée seulement si `back_tech` ou `front_tech` n'est pas `none` ; le manifeste de surfac |
| `core/starter-engine#attendu-2` | 03 | GEN-2 : avec `starter_code=true`, `copier copy` génère `apps/api` si `back_tech` est choisi, `apps/mobile` ou `apps/web` selon `front_tech`, `apps/api/openapi |
| `core/starter-engine#attendu-3` | 03 | GEN-3 : le code de départ est généré une seule fois ; code modifié puis update, fichier d'exemple supprimé puis update, projet sans code puis `starter_cod |
| `core/starter-engine#attendu-4` | 03 | GEN-4 : les fichiers de code sont copiés tels quels ; seuls ceux qui portent le nom du projet sont des gabarits, et les accolades de JSX, Go ou Dart ne déclen |
| `core/starter-engine#attendu-5` | 03 | GEN-5 : le `Makefile` racine expose `dev`, `check`, `test`, `lint`, `build`, `migrate`, `gen-client`, `remove-example` ; `check` enchaîne tous les contrôles b |
| `core/starter-engine#attendu-6` | 03 | GEN-6 : `infra/compose.yaml` démarre PostgreSQL et le fournisseur d'identité de développement avec des données d'essai chargées et aucun secret réel. |
| `core/starter-engine#attendu-7` | 03 | GEN-7 : les scopes `back` et `front` du projet généré reçoivent des `touches` cohérents avec `apps/api`, `apps/mobile`, `apps/web`, et les règles Cursor c |
| `core/starter-engine#attendu-8` | 03 | GEN-8 : un projet avec Git et CI activés reçoit `.github/workflows/app-ci.yml` qui exécute contrôle, tests, construction, audit des dépendances, dérive du |
| `core/starter-engine#attendu-9` | 03 | GEN-9 : quand le socle est présent, `quality.full_test_cmd` vaut `make check` et `.ai/quality/QUALITY_GATE.md` du projet le cite comme commande de suite compl� |
| `core/starter-engine#attendu-10` | 03 | Matrice CI (§ 9, point 2) : le gabarit porte un workflow de matrice des paires back × front et des cas « back seul » et « front seul », exécutable à vid |
| `core/starter-engine#validation-1` | 03 | GEN-1 : `tests/unit/test-surface-manifest.sh` vert avec la question déclarée ; test de rendu : `starter_code` absente si les deux technos valent `none`, prés |
| `core/starter-engine#validation-2` | 03 | GEN-2 : `tests/unit/test-starter-engine.sh` rend les combinaisons (back seul, front seul, paire) avec et sans `starter_code` et compare la liste des chemins gé |
| `core/starter-engine#validation-3` | 03 | GEN-3 : `tests/unit/test-starter-engine.sh` rejoue les trois scénarios `copier update` depuis la dernière étiquette publiée, deux passes, et vérifie conten |
| `core/starter-engine#validation-4` | 03 | GEN-4 : `tests/unit/test-template-jinja-raw-braces.sh` rend un fichier d'essai contenant des accolades JSX, Go et Dart et vérifie qu'il sort octet pour octet. |
| `core/starter-engine#validation-5` | 03 | GEN-5 : test qui rend le projet, exécute `make -n` sur chaque cible puis `make check` avec une première étape volontairement en échec et vérifie l'arrêt e |
| `core/starter-engine#validation-6` | 03 | GEN-6 : test qui valide `infra/compose.yaml` (`docker compose config`) et cherche toute valeur ressemblant à un secret réel. |
| `core/starter-engine#validation-7` | 03 | GEN-7 : test de rendu qui compare les `touches` des fiches de scope et les globs des règles Cursor aux chemins de l'arborescence. |
| `core/starter-engine#validation-8` | 03 | GEN-8 : test qui rend le projet avec Git et CI, vérifie la présence des six étapes du workflow `app-ci.yml` et son absence sans CI. |
| `core/starter-engine#validation-9` | 03 | GEN-9 : test de rendu du quality gate : `make check` est cité quand `starter_code=true`, absent sinon. |
| `core/starter-engine#validation-10` | 03 | Matrice CI : lancement à vide du workflow `starters-matrix.yml` (dry-run) listant toutes les paires et les deux cas à un seul scope. |
| `core/starter-engine#validation-11` | 03 | Compatibilité : mise à jour depuis la dernière version publiée avec et sans `starter_code`, aucun `.rej`, réponses conservées (§ 9, point 3). |
| `core/starter-api-contract#attendu-1` | 04 | CTR-1 : `apps/api/openapi.yaml` décrit toutes les routes, les schémas, les erreurs et les droits requis, et le fichier est le même pour Go, .NET et Python. |
| `core/starter-api-contract#attendu-2` | 04 | CTR-2 : (profil `full`) les routes de référence sont décrites : `GET /healthz`, `GET /readyz`, `GET /v1/me`, `DELETE /v1/me`, `GET` et `POST /v1/notes`, `GET |
| `core/starter-api-contract#attendu-3` | 04 | CTR-3 : le contrat impose la pagination par curseur, un tri stable, une forme d'erreur unique et des codes d'erreur énumérés. |
| `core/starter-api-contract#attendu-4` | 04 | CTR-4 : la suite de conformité se lance contre une URL et son verdict constitue le critère d'acceptation de tout socle back. |
| `core/starter-api-contract#attendu-5` | 04 | AUT-1 : la suite répond `401` pour un jeton absent, expiré, mal signé, d'un mauvais émetteur, d'une mauvaise audience ou d'algorithme `none`. |
| `core/starter-api-contract#attendu-6` | 04 | AUT-2 : un test d'inventaire parcourt toutes les routes de l'OpenAPI en anonyme et vérifie que toute route non déclarée publique répond `401`. |
| `core/starter-api-contract#attendu-7` | 04 | AUT-3 : un droit insuffisant donne `403` et la ressource d'un autre utilisateur est refusée. |
| `core/starter-api-contract#attendu-8` | 04 | AUT-4 : la première requête valide enregistre l'utilisateur (clé : émetteur + sujet), `GET /v1/me` le renvoie et `DELETE /v1/me` supprime le compte. |
| `core/starter-api-contract#attendu-9` | 04 | AUT-6 : la conformité « web » constate que le cookie de session n'est pas lisible par JavaScript et qu'une requête modifiante sans jeton CSRF est refusée. |
| `core/starter-api-contract#attendu-10` | 04 | AUT-7 : la suite déclenche la limitation de débit sur les endpoints sensibles et, après chaque scénario, lit le fichier désigné par `CONFORMANCE_LOG_FILE` |
| `core/starter-api-contract#attendu-11` | 04 | PRV-1 (journaux) : après chaque scénario, la suite lit le même fichier et y cherche toute donnée personnelle injectée par le scénario (adresse e-mail, nom |
| `core/starter-api-contract#attendu-12` | 04 | Profils : `CONFORMANCE_PROFILE=full` (défaut) exige toutes les routes de CTR-2 ; `core` exige santé, `/v1/me` et `/auth/*` web, sans `/v1/notes`. L'inventaire |
| `core/starter-api-contract#attendu-13` | 04 | AUT-8 : la suite est rejouée avec deux émetteurs différents ; le résultat est identique. |
| `core/starter-api-contract#attendu-14` | 04 | Émetteur de jetons de test : il produit à la demande un jeton valide, expiré, mal signé, d'émetteur ou d'audience erronés, d'algorithme `none`, avec les r |
| `core/starter-api-contract#attendu-15` | 04 | Fournisseur d'identité de développement : il démarre en conteneur avec `make dev`, avec des utilisateurs et rôles d'essai. |
| `core/starter-api-contract#validation-1` | 04 | CTR-1 : validation du fichier par un linter OpenAPI 3.1 et test qui compare chaque route de l'OpenAPI à l'inventaire de la suite ; un écart échoue. |
| `core/starter-api-contract#validation-2` | 04 | CTR-2 : test qui vérifie, selon le profil, la présence des treize routes (`full`) ou des routes sans notes (`core`) de référence et de leurs droits dans l'O |
| `core/starter-api-contract#validation-3` | 04 | CTR-3 : cas de conformité sur curseur invalide, tri stable sur deux appels, forme d'erreur et code énuméré. |
| `core/starter-api-contract#validation-4` | 04 | CTR-4 : la suite tourne contre un serveur factice minimal fourni avec le test, vert sur la version conforme, rouge sur chaque variante défectueuse (témoin). |
| `core/starter-api-contract#validation-5` | 04 | AUT-1 : six cas de conformité (jeton absent, expiré, mal signé, mauvais émetteur, mauvaise audience, algorithme `none`), tous attendus en `401`. |
| `core/starter-api-contract#validation-6` | 04 | AUT-2 : test d'inventaire anonyme ; témoin : une route publique non déclarée fait échouer le test. |
| `core/starter-api-contract#validation-7` | 04 | AUT-3 : cas `403` pour droit insuffisant et refus sur ressource d'un autre utilisateur, avec deux identités de test. |
| `core/starter-api-contract#validation-8` | 04 | AUT-4 : cas d'enregistrement à la première requête, lecture et suppression via `/v1/me`. |
| `core/starter-api-contract#validation-9` | 04 | AUT-6 : cas « web » : lecture du cookie impossible côté script, requête modifiante sans jeton CSRF refusée. |
| `core/starter-api-contract#validation-10` | 04 | AUT-7 : cas de déclenchement de `429` et recherche de jeton dans le fichier `CONFORMANCE_LOG_FILE` ; témoin : la suite tourne contre le serveur factice avec u |
| `core/starter-api-contract#validation-11` | 04 | AUT-8 : exécution de la suite avec deux émetteurs configurés, résultats identiques. |
| `core/starter-api-contract#validation-12` | 04 | Émetteur de jetons et fournisseur d'identité : test unitaire de chaque type de jeton produit et démarrage du conteneur de développement sur un rendu neuf. |
| `core/starter-api-contract#validation-13` | 04 | SEC-1, SEC-3, SEC-4, OBS-1, PRV-1 : cas de conformité présents dans la suite (entrée invalide et champ inconnu, corps d'erreur sans détail interne, en-tête |
| `core/starter-api-contract#validation-14` | 04 | Profils : serveur factice sans notes, suite verte en `core` et rouge en `full` sur ce même serveur ; serveur factice complet vert en `full`. |
| `core/starter-go-api#attendu-1` | 05 | Pile (§ 7) : bibliothèque standard HTTP, `pgx` + `sqlc`, `goose`, `slog`, `golang-jwt` avec cache de clés, binaire statique, image distroless. |
| `core/starter-go-api#attendu-2` | 05 | Contenu minimal (§ 7) : le socle contient tout ce que liste la section Périmètre, du chargement de configuration validée à l'image de production. |
| `core/starter-go-api#attendu-3` | 05 | ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-go.md. |
| `core/starter-go-api#attendu-4` | 05 | ARC-2 : les frontières de domaines sont verrouillées par un contrôle statique d'imports propre à Go qui échoue en CI. |
| `core/starter-go-api#attendu-5` | 05 | ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable. |
| `core/starter-go-api#attendu-6` | 05 | ARC-4 : le module `notes` traverse toutes les couches (créer, lire, lister paginé, modifier, supprimer, cloisonné par propriétaire) et sert de modèle docum |
| `core/starter-go-api#attendu-7` | 05 | AUT-1 : chaque jeton est validé (signature par clés publiques en cache avec rotation, émetteur, audience, expiration, liste blanche d'algorithmes) ; jeton ab |
| `core/starter-go-api#attendu-8` | 05 | AUT-2 : toute route non déclarée publique exige un utilisateur authentifié. |
| `core/starter-go-api#attendu-9` | 05 | AUT-3 : les droits sont vérifiés côté serveur par endpoint, rôles ou permissions lus dans le jeton ; droit insuffisant donne `403` et la ressource d'un aut |
| `core/starter-go-api#attendu-10` | 05 | AUT-4 : l'utilisateur est enregistré à sa première requête valide (clé : émetteur + sujet) ; `GET /v1/me` le renvoie et `DELETE /v1/me` supprime son compt |
| `core/starter-go-api#attendu-11` | 05 | AUT-6 : le back porte la session web par cookie `HttpOnly; Secure; SameSite` avec protection CSRF et expose `GET /auth/login`, `GET /auth/callback`, `POST /auth |
| `core/starter-go-api#attendu-12` | 05 | AUT-7 : les endpoints sensibles sont limités en débit ; le journal de sécurité ne contient ni jeton ni donnée personnelle. |
| `core/starter-go-api#attendu-13` | 05 | AUT-8 : changer de fournisseur d'identité ne demande que de la configuration (trois variables d'environnement). |
| `core/starter-go-api#attendu-14` | 05 | SEC-1 : les entrées sont validées à la frontière, leur taille est bornée et les champs inconnus sont refusés sur les entrées publiques. |
| `core/starter-go-api#attendu-15` | 05 | SEC-2 : l'accès aux données est toujours paramétré ; aucun SQL n'est construit par concaténation. |
| `core/starter-go-api#attendu-16` | 05 | SEC-3 : les erreurs sortent en `application/problem+json` stable, sans détail interne. |
| `core/starter-go-api#attendu-17` | 05 | SEC-4 : en-têtes de sécurité et CORS sur liste blanche sont gérés en un seul endroit. |
| `core/starter-go-api#attendu-18` | 05 | SEC-5 : aucun secret dans le dépôt, l'image ou l'application ; `.env.example` sans valeur réelle. |
| `core/starter-go-api#attendu-19` | 05 | SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI. |
| `core/starter-go-api#attendu-20` | 05 | SEC-7 : l'image de production est minimale, tourne sans privilège et supporte un système de fichiers en lecture seule. |
| `core/starter-go-api#attendu-21` | 05 | SEC-8 : chaque exigence OWASP ASVS applicable au back (niveau 2 visé) pointe vers son test ou est marquée « à la charge du projet » dans `docs/security-bas |
| `core/starter-go-api#attendu-22` | 05 | MOD-1 : ajouter un domaine = copier le module d'exemple, procédure écrite en une page. |
| `core/starter-go-api#attendu-23` | 05 | REU-1 : les briques transverses (erreurs, pagination, validation, transaction) existent une seule fois. |
| `core/starter-go-api#attendu-24` | 05 | MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement. |
| `core/starter-go-api#attendu-25` | 05 | MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique des dépendances générée. |
| `core/starter-go-api#attendu-26` | 05 | MNT-3 : le `README.md` du socle explique démarrer, structure, ajouter une feature, variables, déployer et retirer l'exemple. |
| `core/starter-go-api#attendu-27` | 05 | PRF-1 : le back est prêt en moins de une seconde et s'arrête proprement sur signal. |
| `core/starter-go-api#attendu-28` | 05 | PRF-2 : aucune requête dans une boucle sur les listes, pagination obligatoire, index présents. |
| `core/starter-go-api#attendu-29` | 05 | PRF-3 : l'image de production fait moins de 30 Mo ; la mémoire au repos est mesurée et la valeur consignée comme référence. |
| `core/starter-go-api#attendu-30` | 05 | PRF-5 : après un redémarrage entre deux requêtes, la session reste valide. |
| `core/starter-go-api#attendu-31` | 05 | DAT-1 : les migrations sont versionnées, rejouables et exécutées dans une étape séparée du démarrage. |
| `core/starter-go-api#attendu-32` | 05 | DAT-2 : les tests d'intégration tournent contre une vraie base PostgreSQL, isolés et rejouables. |
| `core/starter-go-api#attendu-33` | 05 | OBS-1 : journaux structurés avec identifiant de requête propagé, endpoints de santé et de disponibilité, métriques de base exposées et désactivables. |
| `core/starter-go-api#attendu-34` | 05 | EXP-1 : un `Dockerfile` de production et un guide de déploiement pour un hébergement à l'usage existent ; les variables sont documentées dans `.env.example` |
| `core/starter-go-api#attendu-35` | 05 | PRV-1 : les données personnelles sont minimales, la suppression de compte est effective, rien de personnel dans les journaux. |
| `core/starter-go-api#attendu-36` | 05 | QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests unitaires, tests d'intégration, conformité, construction et vulnér |
| `core/starter-go-api#attendu-37` | 05 | QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de l'authentification, seuil imposé en CI. |
| `core/starter-go-api#attendu-38` | 05 | QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction. |
| `core/starter-go-api#attendu-39` | 05 | CTR-4 : la suite de conformité du lot 2 est verte contre ce back. |
| `core/starter-go-api#validation-1` | 05 | `remove-example` par variante : rendu back seul, `packages/api-client` absent, `make remove-example` puis `make check` verts sans créer de client ; rendu paire |
| `core/starter-go-api#validation-2` | 05 | Pile (§ 7) : `make check` sur un rendu neuf `back_tech=go`, `starter_code=true`, construit le socle avec les outils imposés et les versions figées. |
| `core/starter-go-api#validation-3` | 05 | Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée (configuration, middlewares, erreurs, `users`, `notes`, santé, mi |
| `core/starter-go-api#validation-4` | 05 | ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset. |
| `core/starter-go-api#validation-5` | 05 | ARC-2 : contrôle d'imports Go qui échoue en CI sur toute dépendance interdite entre domaines ; test témoin qui introduit une violation de frontière et vér |
| `core/starter-go-api#validation-6` | 05 | ARC-3 : revue et contrôle statique sur l'absence de variable globale mutable ; test du point d'entrée unique. |
| `core/starter-go-api#validation-7` | 05 | ARC-4 : présence du module `notes` et de ses tests sur toutes les couches. |
| `core/starter-go-api#validation-8` | 05 | AUT-1 : suite de conformité, six cas de jeton fautif attendus en `401` ; test unitaire de rotation du cache de clés. |
| `core/starter-go-api#validation-9` | 05 | AUT-2 : test d'inventaire de la suite de conformité, toutes les routes en anonyme. |
| `core/starter-go-api#validation-10` | 05 | AUT-3 : conformité `403` et refus sur ressource d'un autre utilisateur. |
| `core/starter-go-api#validation-11` | 05 | AUT-4 : conformité `/v1/me` : enregistrement à la première requête, lecture, suppression. |
| `core/starter-go-api#validation-12` | 05 | AUT-6 : conformité « web » : cookie non lisible, requête modifiante sans jeton CSRF refusée. |
| `core/starter-go-api#validation-13` | 05 | AUT-7 : test de déclenchement de la limitation de débit et test qui cherche un jeton dans les journaux. |
| `core/starter-go-api#validation-14` | 05 | AUT-8 : suite de conformité rejouée avec deux émetteurs différents. |
| `core/starter-go-api#validation-15` | 05 | SEC-1 : conformité sur entrée trop grande, champ inconnu, type invalide. |
| `core/starter-go-api#validation-16` | 05 | SEC-2 : requêtes `sqlc` générées et paramétrées, contrôle statique qui échoue sur un SQL concaténé et revue. |
| `core/starter-go-api#validation-17` | 05 | SEC-3 : conformité : erreur provoquée, corps inspecté. |
| `core/starter-go-api#validation-18` | 05 | SEC-4 : conformité sur en-têtes de sécurité et CORS ; un seul point de configuration. |
| `core/starter-go-api#validation-19` | 05 | SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté. |
| `core/starter-go-api#validation-20` | 05 | SEC-6 : `govulncheck` rejoué en CI ; témoin sur une dépendance vulnérable connue. |
| `core/starter-go-api#validation-21` | 05 | SEC-7 : inspection de l'image en test : utilisateur non privilégié, démarrage avec système de fichiers en lecture seule. |
| `core/starter-go-api#validation-22` | 05 | SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p |
| `core/starter-go-api#validation-23` | 05 | MOD-1 : exécution de la procédure d'ajout de domaine par Codex sur un rendu neuf. |
| `core/starter-go-api#validation-24` | 05 | REU-1 : test que chaque brique transverse est unique (erreurs, pagination, validation, transaction). |
| `core/starter-go-api#validation-25` | 05 | MNT-1 : `make lint` sans avertissement (formatage, `go vet` et analyse statique du preset). |
| `core/starter-go-api#validation-26` | 05 | MNT-2 : présence du fichier de verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite. |
| `core/starter-go-api#validation-27` | 05 | MNT-3 : relecture par Codex en suivant le `README.md` pas à pas. |
| `core/starter-go-api#validation-28` | 05 | PRF-1 : test de démarrage et d'arrêt sur signal ; référence consignée. |
| `core/starter-go-api#validation-29` | 05 | PRF-2 : test qui compte les requêtes SQL d'un appel de liste. |
| `core/starter-go-api#validation-30` | 05 | PRF-3 : mesure de la taille de l'image et de la mémoire au repos ; référence consignée, échec de la CI au-delà de 20 % de dégradation. |
| `core/starter-go-api#validation-31` | 05 | PRF-5 : test de redémarrage entre deux requêtes, session toujours valide. |
| `core/starter-go-api#validation-32` | 05 | DAT-1 : `make migrate` sur base vide, deux fois. |
| `core/starter-go-api#validation-33` | 05 | DAT-2 : suite d'intégration sur PostgreSQL réel, rejouable. |
| `core/starter-go-api#validation-34` | 05 | OBS-1 : conformité sur santé et identifiant de requête ; test de désactivation des métriques. |
| `core/starter-go-api#validation-35` | 05 | EXP-1 : construction de l'image de production en CI. |
| `core/starter-go-api#validation-36` | 05 | PRV-1 : conformité de suppression de compte et test de journaux. |
| `core/starter-go-api#validation-37` | 05 | QLT-1 : exécution de `make check` sur un rendu neuf. |
| `core/starter-go-api#validation-38` | 05 | QLT-2 : rapport de couverture avec seuil imposé en CI. |
| `core/starter-go-api#validation-39` | 05 | QLT-3 : historique des commits du lot, test rouge avant chaque correction. |
| `core/starter-go-api#validation-40` | 05 | CTR-4 : exécution de la suite de conformité contre le back démarré par `make dev`. |
| `core/starter-go-api#validation-41` | 05 | `remove-example` : rendu neuf, `make remove-example`, puis `make check` sans variable ajoutée : la suite tourne en profil `core` et reste verte ; témoin : `CO |
| `core/starter-expo-app#attendu-1` | 06 | Pile (§ 7) : Expo Router, `expo-auth-session`, `expo-secure-store`, TanStack Query, React Hook Form + Zod, Jest, profils EAS ; cible web par cookie. |
| `core/starter-expo-app#attendu-2` | 06 | Contenu minimal (§ 7) : l'application contient tout ce que liste la section Périmètre, de la navigation à la configuration de construction. |
| `core/starter-expo-app#attendu-3` | 06 | ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-expo.md. |
| `core/starter-expo-app#attendu-4` | 06 | ARC-2 : les frontières (une feature n'importe pas une autre, l'interface ne contient pas de logique métier) sont verrouillées par un contrôle statique d'imp |
| `core/starter-expo-app#attendu-5` | 06 | ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable. |
| `core/starter-expo-app#attendu-6` | 06 | ARC-4 : le module « notes » traverse toutes les couches (écran liste, formulaire, requêtes, validation) et sert de modèle documenté. |
| `core/starter-expo-app#attendu-7` | 06 | AUT-5 : la connexion se fait dans le navigateur du système en Authorization Code + PKCE ; les jetons sont dans le trousseau sécurisé ; le rafraîchissement e |
| `core/starter-expo-app#attendu-8` | 06 | AUT-6 : sur la cible web, aucune donnée de session n'est accessible au JavaScript ; la session passe par le cookie `HttpOnly; Secure; SameSite` porté par le b |
| `core/starter-expo-app#attendu-9` | 06 | AUT-8 : changer de fournisseur d'identité ne demande que de la configuration côté application (adresse de l'émetteur et identifiant de client public). |
| `core/starter-expo-app#attendu-10` | 06 | SEC-5 : aucun secret dans le dépôt ni dans l'application ; `.env.example` sans valeur réelle. |
| `core/starter-expo-app#attendu-11` | 06 | SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI. |
| `core/starter-expo-app#attendu-12` | 06 | SEC-8 : chaque exigence applicable (ASVS pour le web, MASVS pour le mobile) pointe vers son test ou est marquée « à la charge du projet » dans `docs/securit |
| `core/starter-expo-app#attendu-13` | 06 | MOD-1 : ajouter une feature = copier le module d'exemple, procédure écrite en une page. |
| `core/starter-expo-app#attendu-14` | 06 | REU-1 : les composants `ui/` sont documentés dans `docs/design-system-registry.md`, pré-rempli avec les composants livrés. |
| `core/starter-expo-app#attendu-15` | 06 | REU-2 : le client d'API est généré depuis l'OpenAPI ; `make gen-client` ne produit aucune différence sur un rendu neuf. |
| `core/starter-expo-app#attendu-16` | 06 | MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement. |
| `core/starter-expo-app#attendu-17` | 06 | MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique générée. |
| `core/starter-expo-app#attendu-18` | 06 | MNT-3 : le `README.md` explique démarrer, structure, ajouter une feature, variables, déployer, retirer l'exemple. |
| `core/starter-expo-app#attendu-19` | 06 | PRF-4 : listes virtualisées, images dimensionnées, chargement différé des écrans ; taille du paquet mesurée et valeur consignée comme référence. |
| `core/starter-expo-app#attendu-20` | 06 | EXP-2 : profils de construction `development`, `preview`, `production`, version d'exécution explicite et guide de publication sur les stores sont livrés. |
| `core/starter-expo-app#attendu-21` | 06 | UX-1 : chaque écran livré gère chargement, vide, erreur, succès, en thème clair et sombre, avec textes en français et en anglais. |
| `core/starter-expo-app#attendu-22` | 06 | UX-2 : libellés, rôles et taille de cible sont corrects, la navigation au clavier fonctionne sur la cible web. |
| `core/starter-expo-app#attendu-23` | 06 | PRV-1 : données personnelles minimales ; la suppression de compte déclenche `DELETE /v1/me` et purge l'état local ; rien de personnel dans les journaux ni l' |
| `core/starter-expo-app#attendu-24` | 06 | QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests, construction et vulnérabilités du front. |
| `core/starter-expo-app#attendu-25` | 06 | QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de la session, seuil imposé en CI. |
| `core/starter-expo-app#attendu-26` | 06 | QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction. |
| `core/starter-expo-app#attendu-27` | 06 | CTR-5 : le client généré passe un scénario complet (connexion, création, liste, déconnexion) contre le back Go. |
| `core/starter-expo-app#validation-1` | 06 | Pile (§ 7) : `make check` sur un rendu neuf `front_tech=expo`, `starter_code=true`, avec les versions figées. |
| `core/starter-expo-app#validation-2` | 06 | Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée. |
| `core/starter-expo-app#validation-3` | 06 | ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset. |
| `core/starter-expo-app#validation-4` | 06 | ARC-2 : contrôle d'imports TypeScript qui échoue en CI sur toute dépendance interdite entre features ; test témoin qui introduit une violation de frontière |
| `core/starter-expo-app#validation-5` | 06 | ARC-3 : revue et contrôle statique sur le point d'entrée unique et l'absence de variable globale mutable. |
| `core/starter-expo-app#validation-6` | 06 | ARC-4 : présence du module « notes » et de ses tests. |
| `core/starter-expo-app#validation-7` | 06 | AUT-5 : tests unitaires du module de session (rafraîchissement unique, purge à la déconnexion, stockage dans le trousseau) et scénario de bout en bout contr |
| `core/starter-expo-app#validation-8` | 06 | AUT-6 : test de la cible web : aucun jeton dans le stockage du navigateur ni dans le JavaScript, en-tête CSRF envoyé sur les requêtes modifiantes, scénario  |
| `core/starter-expo-app#validation-9` | 06 | AUT-8 : test de configuration de la session avec deux émetteurs différents, sans changement de code. |
| `core/starter-expo-app#validation-10` | 06 | SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté. |
| `core/starter-expo-app#validation-11` | 06 | SEC-6 : `npm audit` rejoué en CI. |
| `core/starter-expo-app#validation-12` | 06 | SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p |
| `core/starter-expo-app#validation-13` | 06 | MOD-1 : exécution de la procédure d'ajout de feature par Codex sur un rendu neuf. |
| `core/starter-expo-app#validation-14` | 06 | REU-1 : test : chaque composant générique livré figure au registry. |
| `core/starter-expo-app#validation-15` | 06 | REU-2 : CI : régénération du client sans différence. |
| `core/starter-expo-app#validation-16` | 06 | MNT-1 : `make lint` sans avertissement (formatage, analyse statique et typage strict TypeScript). |
| `core/starter-expo-app#validation-17` | 06 | MNT-2 : présence du verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite. |
| `core/starter-expo-app#validation-18` | 06 | MNT-3 : relecture par Codex en suivant le `README.md` pas à pas. |
| `core/starter-expo-app#validation-19` | 06 | PRF-4 : contrôle statique de virtualisation et d'images dimensionnées ; mesure de la taille du paquet, référence consignée, échec de la CI au-delà de 20  |
| `core/starter-expo-app#validation-20` | 06 | EXP-2 : présence des trois profils EAS, de la version d'exécution et du guide ; export du paquet en CI. |
| `core/starter-expo-app#validation-21` | 06 | UX-1 : tests de composants sur les quatre états de chaque écran, les deux thèmes et les deux langues. |
| `core/starter-expo-app#validation-22` | 06 | UX-2 : contrôle d'accessibilité automatisé et tests de composants sur libellés, rôles et taille de cible ; navigation clavier testée sur la cible web. |
| `core/starter-expo-app#validation-23` | 06 | PRV-1 : test de suppression de compte (appel `DELETE /v1/me`, état local purgé) et test qui cherche une donnée personnelle dans les journaux. |
| `core/starter-expo-app#validation-24` | 06 | QLT-1 : exécution de `make check` sur un rendu neuf. |
| `core/starter-expo-app#validation-25` | 06 | QLT-2 : rapport de couverture avec seuil imposé en CI. |
| `core/starter-expo-app#validation-26` | 06 | QLT-3 : historique des commits du lot, test rouge avant chaque correction. |
| `core/starter-expo-app#validation-27` | 06 | CTR-5 : scénario de bout en bout (connexion, création, liste, déconnexion) lancé contre le back Go et le fournisseur d'identité de développement, rejoué  |
| `core/starter-expo-app#validation-28` | 06 | Front seul : rendu avec `back_tech=none` ; vérifier `apps/api/openapi.yaml` et `packages/api-client`, puis `make gen-client` et `make check` verts. |
| `core/starter-expo-app#validation-29` | 06 | `make remove-example` : retire les écrans d'exemple (notes) s'ils sont présents et régénère le client depuis l'OpenAPI sans notes ; `make check` reste vert |
| `core/starter-dotnet-api#attendu-1` | 07 | Pile (§ 7) : ASP.NET Core API minimale, structure Clean Architecture + CQRS du preset, Dapper, `JwtBearer`, xUnit, image d'exécution réduite. |
| `core/starter-dotnet-api#attendu-2` | 07 | Contenu minimal (§ 7) : le socle contient tout ce que liste la section Périmètre, du chargement de configuration validée à l'image de production. |
| `core/starter-dotnet-api#attendu-3` | 07 | ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-dotnet.md. |
| `core/starter-dotnet-api#attendu-4` | 07 | ARC-2 : les frontières de domaines sont verrouillées par un contrôle statique d'imports propre à .NET qui échoue en CI. |
| `core/starter-dotnet-api#attendu-5` | 07 | ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable. |
| `core/starter-dotnet-api#attendu-6` | 07 | ARC-4 : le module `notes` traverse toutes les couches (créer, lire, lister paginé, modifier, supprimer, cloisonné par propriétaire) et sert de modèle docum |
| `core/starter-dotnet-api#attendu-7` | 07 | AUT-1 : chaque jeton est validé (signature par clés publiques en cache avec rotation, émetteur, audience, expiration, liste blanche d'algorithmes) ; jeton ab |
| `core/starter-dotnet-api#attendu-8` | 07 | AUT-2 : toute route non déclarée publique exige un utilisateur authentifié. |
| `core/starter-dotnet-api#attendu-9` | 07 | AUT-3 : les droits sont vérifiés côté serveur par endpoint, rôles ou permissions lus dans le jeton ; droit insuffisant donne `403` et la ressource d'un aut |
| `core/starter-dotnet-api#attendu-10` | 07 | AUT-4 : l'utilisateur est enregistré à sa première requête valide (clé : émetteur + sujet) ; `GET /v1/me` le renvoie et `DELETE /v1/me` supprime son compt |
| `core/starter-dotnet-api#attendu-11` | 07 | AUT-6 : le back porte la session web par cookie `HttpOnly; Secure; SameSite` avec protection CSRF et expose `GET /auth/login`, `GET /auth/callback`, `POST /auth |
| `core/starter-dotnet-api#attendu-12` | 07 | AUT-7 : les endpoints sensibles sont limités en débit ; le journal de sécurité ne contient ni jeton ni donnée personnelle. |
| `core/starter-dotnet-api#attendu-13` | 07 | AUT-8 : changer de fournisseur d'identité ne demande que de la configuration (trois variables d'environnement). |
| `core/starter-dotnet-api#attendu-14` | 07 | SEC-1 : les entrées sont validées à la frontière, leur taille est bornée et les champs inconnus sont refusés sur les entrées publiques. |
| `core/starter-dotnet-api#attendu-15` | 07 | SEC-2 : l'accès aux données est toujours paramétré ; aucun SQL n'est construit par concaténation. |
| `core/starter-dotnet-api#attendu-16` | 07 | SEC-3 : les erreurs sortent en `application/problem+json` stable, sans détail interne. |
| `core/starter-dotnet-api#attendu-17` | 07 | SEC-4 : en-têtes de sécurité et CORS sur liste blanche sont gérés en un seul endroit. |
| `core/starter-dotnet-api#attendu-18` | 07 | SEC-5 : aucun secret dans le dépôt, l'image ou l'application ; `.env.example` sans valeur réelle. |
| `core/starter-dotnet-api#attendu-19` | 07 | SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI. |
| `core/starter-dotnet-api#attendu-20` | 07 | SEC-7 : l'image de production est minimale, tourne sans privilège et supporte un système de fichiers en lecture seule. |
| `core/starter-dotnet-api#attendu-21` | 07 | SEC-8 : chaque exigence OWASP ASVS applicable au back (niveau 2 visé) pointe vers son test ou est marquée « à la charge du projet » dans `docs/security-bas |
| `core/starter-dotnet-api#attendu-22` | 07 | MOD-1 : ajouter un domaine = copier le module d'exemple, procédure écrite en une page. |
| `core/starter-dotnet-api#attendu-23` | 07 | REU-1 : les briques transverses (erreurs, pagination, validation, transaction) existent une seule fois. |
| `core/starter-dotnet-api#attendu-24` | 07 | MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement. |
| `core/starter-dotnet-api#attendu-25` | 07 | MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique des dépendances générée. |
| `core/starter-dotnet-api#attendu-26` | 07 | MNT-3 : le `README.md` du socle explique démarrer, structure, ajouter une feature, variables, déployer et retirer l'exemple. |
| `core/starter-dotnet-api#attendu-27` | 07 | PRF-1 : le back est prêt en moins de trois secondes et s'arrête proprement sur signal. |
| `core/starter-dotnet-api#attendu-28` | 07 | PRF-2 : aucune requête dans une boucle sur les listes, pagination obligatoire, index présents. |
| `core/starter-dotnet-api#attendu-29` | 07 | PRF-3 : l'image de production fait moins de 150 Mo ; la mémoire au repos est mesurée et la valeur consignée comme référence. |
| `core/starter-dotnet-api#attendu-30` | 07 | PRF-5 : après un redémarrage entre deux requêtes, la session reste valide. |
| `core/starter-dotnet-api#attendu-31` | 07 | DAT-1 : les migrations sont versionnées, rejouables et exécutées dans une étape séparée du démarrage. |
| `core/starter-dotnet-api#attendu-32` | 07 | DAT-2 : les tests d'intégration tournent contre une vraie base PostgreSQL, isolés et rejouables. |
| `core/starter-dotnet-api#attendu-33` | 07 | OBS-1 : journaux structurés avec identifiant de requête propagé, endpoints de santé et de disponibilité, métriques de base exposées et désactivables. |
| `core/starter-dotnet-api#attendu-34` | 07 | EXP-1 : un `Dockerfile` de production et un guide de déploiement pour un hébergement à l'usage existent ; les variables sont documentées dans `.env.example` |
| `core/starter-dotnet-api#attendu-35` | 07 | PRV-1 : les données personnelles sont minimales, la suppression de compte est effective, rien de personnel dans les journaux. |
| `core/starter-dotnet-api#attendu-36` | 07 | QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests unitaires, tests d'intégration, conformité, construction et vulnér |
| `core/starter-dotnet-api#attendu-37` | 07 | QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de l'authentification, seuil imposé en CI. |
| `core/starter-dotnet-api#attendu-38` | 07 | QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction. |
| `core/starter-dotnet-api#attendu-39` | 07 | CTR-4 : la suite de conformité du lot 2 est verte contre ce back. |
| `core/starter-dotnet-api#validation-1` | 07 | `remove-example` par variante : rendu back seul, `packages/api-client` absent, `make remove-example` puis `make check` verts sans créer de client ; rendu paire |
| `core/starter-dotnet-api#validation-2` | 07 | Pile (§ 7) : `make check` sur un rendu neuf `back_tech=dotnet`, `starter_code=true`, construit le socle avec les outils imposés et les versions figées. |
| `core/starter-dotnet-api#validation-3` | 07 | Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée (configuration, middlewares, erreurs, `users`, `notes`, santé, mi |
| `core/starter-dotnet-api#validation-4` | 07 | ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset. |
| `core/starter-dotnet-api#validation-5` | 07 | ARC-2 : test d'architecture .NET qui échoue en CI sur toute dépendance de couche interdite ; test témoin qui introduit une violation de frontière et vérifi |
| `core/starter-dotnet-api#validation-6` | 07 | ARC-3 : revue et contrôle statique sur l'absence de variable globale mutable ; test du point d'entrée unique. |
| `core/starter-dotnet-api#validation-7` | 07 | ARC-4 : présence du module `notes` et de ses tests sur toutes les couches. |
| `core/starter-dotnet-api#validation-8` | 07 | AUT-1 : suite de conformité, six cas de jeton fautif attendus en `401` ; test unitaire de rotation du cache de clés. |
| `core/starter-dotnet-api#validation-9` | 07 | AUT-2 : test d'inventaire de la suite de conformité, toutes les routes en anonyme. |
| `core/starter-dotnet-api#validation-10` | 07 | AUT-3 : conformité `403` et refus sur ressource d'un autre utilisateur. |
| `core/starter-dotnet-api#validation-11` | 07 | AUT-4 : conformité `/v1/me` : enregistrement à la première requête, lecture, suppression. |
| `core/starter-dotnet-api#validation-12` | 07 | AUT-6 : conformité « web » : cookie non lisible, requête modifiante sans jeton CSRF refusée. |
| `core/starter-dotnet-api#validation-13` | 07 | AUT-7 : test de déclenchement de la limitation de débit et test qui cherche un jeton dans les journaux. |
| `core/starter-dotnet-api#validation-14` | 07 | AUT-8 : suite de conformité rejouée avec deux émetteurs différents. |
| `core/starter-dotnet-api#validation-15` | 07 | SEC-1 : conformité sur entrée trop grande, champ inconnu, type invalide. |
| `core/starter-dotnet-api#validation-16` | 07 | SEC-2 : requêtes Dapper paramétrées, contrôle statique qui échoue sur un SQL concaténé et revue. |
| `core/starter-dotnet-api#validation-17` | 07 | SEC-3 : conformité : erreur provoquée, corps inspecté. |
| `core/starter-dotnet-api#validation-18` | 07 | SEC-4 : conformité sur en-têtes de sécurité et CORS ; un seul point de configuration. |
| `core/starter-dotnet-api#validation-19` | 07 | SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté. |
| `core/starter-dotnet-api#validation-20` | 07 | SEC-6 : `dotnet list package --vulnerable` rejoué en CI ; témoin sur une dépendance vulnérable connue. |
| `core/starter-dotnet-api#validation-21` | 07 | SEC-7 : inspection de l'image en test : utilisateur non privilégié, démarrage avec système de fichiers en lecture seule. |
| `core/starter-dotnet-api#validation-22` | 07 | SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p |
| `core/starter-dotnet-api#validation-23` | 07 | MOD-1 : exécution de la procédure d'ajout de domaine par Codex sur un rendu neuf. |
| `core/starter-dotnet-api#validation-24` | 07 | REU-1 : test que chaque brique transverse est unique (erreurs, pagination, validation, transaction). |
| `core/starter-dotnet-api#validation-25` | 07 | MNT-1 : `make lint` sans avertissement (formatage, analyseurs avec avertissements traités en erreurs et analyse statique du preset). |
| `core/starter-dotnet-api#validation-26` | 07 | MNT-2 : présence du fichier de verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite. |
| `core/starter-dotnet-api#validation-27` | 07 | MNT-3 : relecture par Codex en suivant le `README.md` pas à pas. |
| `core/starter-dotnet-api#validation-28` | 07 | PRF-1 : test de démarrage et d'arrêt sur signal ; référence consignée. |
| `core/starter-dotnet-api#validation-29` | 07 | PRF-2 : test qui compte les requêtes SQL d'un appel de liste. |
| `core/starter-dotnet-api#validation-30` | 07 | PRF-3 : mesure de la taille de l'image et de la mémoire au repos ; référence consignée, échec de la CI au-delà de 20 % de dégradation. |
| `core/starter-dotnet-api#validation-31` | 07 | PRF-5 : test de redémarrage entre deux requêtes, session toujours valide. |
| `core/starter-dotnet-api#validation-32` | 07 | DAT-1 : `make migrate` sur base vide, deux fois. |
| `core/starter-dotnet-api#validation-33` | 07 | DAT-2 : suite d'intégration sur PostgreSQL réel, rejouable. |
| `core/starter-dotnet-api#validation-34` | 07 | OBS-1 : conformité sur santé et identifiant de requête ; test de désactivation des métriques. |
| `core/starter-dotnet-api#validation-35` | 07 | EXP-1 : construction de l'image de production en CI. |
| `core/starter-dotnet-api#validation-36` | 07 | PRV-1 : conformité de suppression de compte et test de journaux. |
| `core/starter-dotnet-api#validation-37` | 07 | QLT-1 : exécution de `make check` sur un rendu neuf. |
| `core/starter-dotnet-api#validation-38` | 07 | QLT-2 : rapport de couverture avec seuil imposé en CI. |
| `core/starter-dotnet-api#validation-39` | 07 | QLT-3 : historique des commits du lot, test rouge avant chaque correction. |
| `core/starter-dotnet-api#validation-40` | 07 | CTR-4 : exécution de la suite de conformité contre le back démarré par `make dev`. |
| `core/starter-dotnet-api#validation-41` | 07 | `remove-example` : rendu neuf, `make remove-example`, puis `make check` sans variable ajoutée : la suite tourne en profil `core` et reste verte ; témoin : `CO |
| `core/starter-react-web#attendu-1` | 08 | Pile (§ 7) : Next.js App Router, session par cookie portée par le back, TanStack Query, Tailwind, Vitest, Playwright. |
| `core/starter-react-web#attendu-2` | 08 | Contenu minimal (§ 7) : l'application contient tout ce que liste la section Périmètre, de la navigation à la configuration de construction. |
| `core/starter-react-web#attendu-3` | 08 | ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-react.md. |
| `core/starter-react-web#attendu-4` | 08 | ARC-2 : les frontières (une feature n'importe pas une autre, l'interface ne contient pas de logique métier) sont verrouillées par un contrôle statique d'imp |
| `core/starter-react-web#attendu-5` | 08 | ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable. |
| `core/starter-react-web#attendu-6` | 08 | ARC-4 : le module « notes » traverse toutes les couches (écran liste, formulaire, requêtes, validation) et sert de modèle documenté. |
| `core/starter-react-web#attendu-7` | 08 | AUT-6 : aucune donnée de session n'est accessible au JavaScript ; le back porte la session par cookie `HttpOnly; Secure; SameSite` avec protection CSRF, et le  |
| `core/starter-react-web#attendu-8` | 08 | SEC-5 : aucun secret dans le dépôt ni dans l'application ; `.env.example` sans valeur réelle. |
| `core/starter-react-web#attendu-9` | 08 | SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI. |
| `core/starter-react-web#attendu-10` | 08 | SEC-8 : chaque exigence applicable (ASVS pour le web, MASVS pour le mobile) pointe vers son test ou est marquée « à la charge du projet » dans `docs/securit |
| `core/starter-react-web#attendu-11` | 08 | MOD-1 : ajouter une feature = copier le module d'exemple, procédure écrite en une page. |
| `core/starter-react-web#attendu-12` | 08 | REU-1 : les composants `ui/` sont documentés dans `docs/design-system-registry.md`, pré-rempli avec les composants livrés. |
| `core/starter-react-web#attendu-13` | 08 | REU-2 : le client d'API est généré depuis l'OpenAPI ; `make gen-client` ne produit aucune différence sur un rendu neuf. |
| `core/starter-react-web#attendu-14` | 08 | MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement. |
| `core/starter-react-web#attendu-15` | 08 | MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique générée. |
| `core/starter-react-web#attendu-16` | 08 | MNT-3 : le `README.md` explique démarrer, structure, ajouter une feature, variables, déployer, retirer l'exemple. |
| `core/starter-react-web#attendu-17` | 08 | PRF-4 : listes virtualisées, images dimensionnées, chargement différé des écrans ; taille du paquet mesurée et valeur consignée comme référence. |
| `core/starter-react-web#attendu-18` | 08 | Configuration de construction (§ 7) : la construction de production du web est reproductible et ses variables sont documentées dans `.env.example`. |
| `core/starter-react-web#attendu-19` | 08 | UX-1 : chaque écran livré gère chargement, vide, erreur, succès, en thème clair et sombre, avec textes en français et en anglais. |
| `core/starter-react-web#attendu-20` | 08 | UX-2 : libellés, rôles et taille de cible sont corrects, la navigation au clavier fonctionne. |
| `core/starter-react-web#attendu-21` | 08 | PRV-1 : données personnelles minimales ; la suppression de compte déclenche `DELETE /v1/me` et purge l'état local ; rien de personnel dans les journaux ni l' |
| `core/starter-react-web#attendu-22` | 08 | QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests, construction et vulnérabilités du front. |
| `core/starter-react-web#attendu-23` | 08 | QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de la session, seuil imposé en CI. |
| `core/starter-react-web#attendu-24` | 08 | QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction. |
| `core/starter-react-web#attendu-25` | 08 | CTR-5 : le client généré passe un scénario complet (connexion, création, liste, déconnexion) contre le back Go. |
| `core/starter-react-web#validation-1` | 08 | Pile (§ 7) : `make check` sur un rendu neuf `front_tech=react`, `starter_code=true`, avec les versions figées. |
| `core/starter-react-web#validation-2` | 08 | Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée. |
| `core/starter-react-web#validation-3` | 08 | ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset. |
| `core/starter-react-web#validation-4` | 08 | ARC-2 : contrôle d'imports TypeScript qui échoue en CI sur toute dépendance interdite entre features ; test témoin qui introduit une violation de frontière |
| `core/starter-react-web#validation-5` | 08 | ARC-3 : revue et contrôle statique sur le point d'entrée unique et l'absence de variable globale mutable. |
| `core/starter-react-web#validation-6` | 08 | ARC-4 : présence du module « notes » et de ses tests. |
| `core/starter-react-web#validation-7` | 08 | AUT-6 : test Playwright : le cookie de session n'est pas lisible par le script de la page, une requête modifiante sans jeton CSRF est refusée, connexion et d� |
| `core/starter-react-web#validation-8` | 08 | SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté. |
| `core/starter-react-web#validation-9` | 08 | SEC-6 : `npm audit` rejoué en CI. |
| `core/starter-react-web#validation-10` | 08 | SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p |
| `core/starter-react-web#validation-11` | 08 | MOD-1 : exécution de la procédure d'ajout de feature par Codex sur un rendu neuf. |
| `core/starter-react-web#validation-12` | 08 | REU-1 : test : chaque composant générique livré figure au registry. |
| `core/starter-react-web#validation-13` | 08 | REU-2 : CI : régénération du client sans différence. |
| `core/starter-react-web#validation-14` | 08 | MNT-1 : `make lint` sans avertissement (formatage, analyse statique et typage strict TypeScript). |
| `core/starter-react-web#validation-15` | 08 | MNT-2 : présence du verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite. |
| `core/starter-react-web#validation-16` | 08 | MNT-3 : relecture par Codex en suivant le `README.md` pas à pas. |
| `core/starter-react-web#validation-17` | 08 | PRF-4 : contrôle statique de virtualisation et d'images dimensionnées ; mesure de la taille du paquet, référence consignée, échec de la CI au-delà de 20  |
| `core/starter-react-web#validation-18` | 08 | Configuration de construction (§ 7) : construction de production en CI, deux fois de suite, sortie identique en structure. |
| `core/starter-react-web#validation-19` | 08 | UX-1 : tests de composants sur les quatre états de chaque écran, les deux thèmes et les deux langues. |
| `core/starter-react-web#validation-20` | 08 | UX-2 : contrôle d'accessibilité automatisé dans Playwright et tests de composants sur libellés, rôles, taille de cible et navigation clavier. |
| `core/starter-react-web#validation-21` | 08 | PRV-1 : test de suppression de compte (appel `DELETE /v1/me`, état local purgé) et test qui cherche une donnée personnelle dans les journaux. |
| `core/starter-react-web#validation-22` | 08 | QLT-1 : exécution de `make check` sur un rendu neuf. |
| `core/starter-react-web#validation-23` | 08 | QLT-2 : rapport de couverture avec seuil imposé en CI. |
| `core/starter-react-web#validation-24` | 08 | QLT-3 : historique des commits du lot, test rouge avant chaque correction. |
| `core/starter-react-web#validation-25` | 08 | CTR-5 : scénario de bout en bout (connexion, création, liste, déconnexion) lancé contre le back Go et le fournisseur d'identité de développement, rejoué  |
| `core/starter-react-web#validation-26` | 08 | Front seul : rendu avec `back_tech=none` ; vérifier `apps/api/openapi.yaml` et `packages/api-client`, puis `make gen-client` et `make check` verts. |
| `core/starter-react-web#validation-27` | 08 | `make remove-example` : retire les écrans d'exemple (notes) s'ils sont présents et régénère le client depuis l'OpenAPI sans notes ; `make check` reste vert |
| `core/starter-python-api#attendu-1` | 09 | Pile (§ 7) : FastAPI, Pydantic v2, SQLAlchemy 2 asynchrone ou `asyncpg`, Alembic, `pytest`, `ruff`, `mypy` strict, `uv` pour les dépendances. |
| `core/starter-python-api#attendu-2` | 09 | Contenu minimal (§ 7) : le socle contient tout ce que liste la section Périmètre, du chargement de configuration validée à l'image de production. |
| `core/starter-python-api#attendu-3` | 09 | ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-python.md. |
| `core/starter-python-api#attendu-4` | 09 | ARC-2 : les frontières de domaines sont verrouillées par un contrôle statique d'imports propre à Python qui échoue en CI. |
| `core/starter-python-api#attendu-5` | 09 | ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable. |
| `core/starter-python-api#attendu-6` | 09 | ARC-4 : le module `notes` traverse toutes les couches (créer, lire, lister paginé, modifier, supprimer, cloisonné par propriétaire) et sert de modèle docum |
| `core/starter-python-api#attendu-7` | 09 | AUT-1 : chaque jeton est validé (signature par clés publiques en cache avec rotation, émetteur, audience, expiration, liste blanche d'algorithmes) ; jeton ab |
| `core/starter-python-api#attendu-8` | 09 | AUT-2 : toute route non déclarée publique exige un utilisateur authentifié. |
| `core/starter-python-api#attendu-9` | 09 | AUT-3 : les droits sont vérifiés côté serveur par endpoint, rôles ou permissions lus dans le jeton ; droit insuffisant donne `403` et la ressource d'un aut |
| `core/starter-python-api#attendu-10` | 09 | AUT-4 : l'utilisateur est enregistré à sa première requête valide (clé : émetteur + sujet) ; `GET /v1/me` le renvoie et `DELETE /v1/me` supprime son compt |
| `core/starter-python-api#attendu-11` | 09 | AUT-6 : le back porte la session web par cookie `HttpOnly; Secure; SameSite` avec protection CSRF et expose `GET /auth/login`, `GET /auth/callback`, `POST /auth |
| `core/starter-python-api#attendu-12` | 09 | AUT-7 : les endpoints sensibles sont limités en débit ; le journal de sécurité ne contient ni jeton ni donnée personnelle. |
| `core/starter-python-api#attendu-13` | 09 | AUT-8 : changer de fournisseur d'identité ne demande que de la configuration (trois variables d'environnement). |
| `core/starter-python-api#attendu-14` | 09 | SEC-1 : les entrées sont validées à la frontière, leur taille est bornée et les champs inconnus sont refusés sur les entrées publiques. |
| `core/starter-python-api#attendu-15` | 09 | SEC-2 : l'accès aux données est toujours paramétré ; aucun SQL n'est construit par concaténation. |
| `core/starter-python-api#attendu-16` | 09 | SEC-3 : les erreurs sortent en `application/problem+json` stable, sans détail interne. |
| `core/starter-python-api#attendu-17` | 09 | SEC-4 : en-têtes de sécurité et CORS sur liste blanche sont gérés en un seul endroit. |
| `core/starter-python-api#attendu-18` | 09 | SEC-5 : aucun secret dans le dépôt, l'image ou l'application ; `.env.example` sans valeur réelle. |
| `core/starter-python-api#attendu-19` | 09 | SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI. |
| `core/starter-python-api#attendu-20` | 09 | SEC-7 : l'image de production est minimale, tourne sans privilège et supporte un système de fichiers en lecture seule. |
| `core/starter-python-api#attendu-21` | 09 | SEC-8 : chaque exigence OWASP ASVS applicable au back (niveau 2 visé) pointe vers son test ou est marquée « à la charge du projet » dans `docs/security-bas |
| `core/starter-python-api#attendu-22` | 09 | MOD-1 : ajouter un domaine = copier le module d'exemple, procédure écrite en une page. |
| `core/starter-python-api#attendu-23` | 09 | REU-1 : les briques transverses (erreurs, pagination, validation, transaction) existent une seule fois. |
| `core/starter-python-api#attendu-24` | 09 | MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement. |
| `core/starter-python-api#attendu-25` | 09 | MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique des dépendances générée. |
| `core/starter-python-api#attendu-26` | 09 | MNT-3 : le `README.md` du socle explique démarrer, structure, ajouter une feature, variables, déployer et retirer l'exemple. |
| `core/starter-python-api#attendu-27` | 09 | PRF-1 : le back est prêt en moins de trois secondes et s'arrête proprement sur signal. |
| `core/starter-python-api#attendu-28` | 09 | PRF-2 : aucune requête dans une boucle sur les listes, pagination obligatoire, index présents. |
| `core/starter-python-api#attendu-29` | 09 | PRF-3 : l'image de production fait moins de 150 Mo ; la mémoire au repos est mesurée et la valeur consignée comme référence. |
| `core/starter-python-api#attendu-30` | 09 | PRF-5 : après un redémarrage entre deux requêtes, la session reste valide. |
| `core/starter-python-api#attendu-31` | 09 | DAT-1 : les migrations sont versionnées, rejouables et exécutées dans une étape séparée du démarrage. |
| `core/starter-python-api#attendu-32` | 09 | DAT-2 : les tests d'intégration tournent contre une vraie base PostgreSQL, isolés et rejouables. |
| `core/starter-python-api#attendu-33` | 09 | OBS-1 : journaux structurés avec identifiant de requête propagé, endpoints de santé et de disponibilité, métriques de base exposées et désactivables. |
| `core/starter-python-api#attendu-34` | 09 | EXP-1 : un `Dockerfile` de production et un guide de déploiement pour un hébergement à l'usage existent ; les variables sont documentées dans `.env.example` |
| `core/starter-python-api#attendu-35` | 09 | PRV-1 : les données personnelles sont minimales, la suppression de compte est effective, rien de personnel dans les journaux. |
| `core/starter-python-api#attendu-36` | 09 | QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests unitaires, tests d'intégration, conformité, construction et vulnér |
| `core/starter-python-api#attendu-37` | 09 | QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de l'authentification, seuil imposé en CI. |
| `core/starter-python-api#attendu-38` | 09 | QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction. |
| `core/starter-python-api#attendu-39` | 09 | CTR-4 : la suite de conformité du lot 2 est verte contre ce back. |
| `core/starter-python-api#validation-1` | 09 | `remove-example` par variante : rendu back seul, `packages/api-client` absent, `make remove-example` puis `make check` verts sans créer de client ; rendu paire |
| `core/starter-python-api#validation-2` | 09 | Pile (§ 7) : `make check` sur un rendu neuf `back_tech=python`, `starter_code=true`, construit le socle avec les outils imposés et les versions figées. |
| `core/starter-python-api#validation-3` | 09 | Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée (configuration, middlewares, erreurs, `users`, `notes`, santé, mi |
| `core/starter-python-api#validation-4` | 09 | ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset. |
| `core/starter-python-api#validation-5` | 09 | ARC-2 : contrôle d'imports Python qui échoue en CI sur toute dépendance interdite entre domaines ; test témoin qui introduit une violation de frontière et  |
| `core/starter-python-api#validation-6` | 09 | ARC-3 : revue et contrôle statique sur l'absence de variable globale mutable ; test du point d'entrée unique. |
| `core/starter-python-api#validation-7` | 09 | ARC-4 : présence du module `notes` et de ses tests sur toutes les couches. |
| `core/starter-python-api#validation-8` | 09 | AUT-1 : suite de conformité, six cas de jeton fautif attendus en `401` ; test unitaire de rotation du cache de clés. |
| `core/starter-python-api#validation-9` | 09 | AUT-2 : test d'inventaire de la suite de conformité, toutes les routes en anonyme. |
| `core/starter-python-api#validation-10` | 09 | AUT-3 : conformité `403` et refus sur ressource d'un autre utilisateur. |
| `core/starter-python-api#validation-11` | 09 | AUT-4 : conformité `/v1/me` : enregistrement à la première requête, lecture, suppression. |
| `core/starter-python-api#validation-12` | 09 | AUT-6 : conformité « web » : cookie non lisible, requête modifiante sans jeton CSRF refusée. |
| `core/starter-python-api#validation-13` | 09 | AUT-7 : test de déclenchement de la limitation de débit et test qui cherche un jeton dans les journaux. |
| `core/starter-python-api#validation-14` | 09 | AUT-8 : suite de conformité rejouée avec deux émetteurs différents. |
| `core/starter-python-api#validation-15` | 09 | SEC-1 : conformité sur entrée trop grande, champ inconnu, type invalide. |
| `core/starter-python-api#validation-16` | 09 | SEC-2 : requêtes paramétrées (SQLAlchemy ou `asyncpg`), contrôle statique qui échoue sur un SQL concaténé et revue. |
| `core/starter-python-api#validation-17` | 09 | SEC-3 : conformité : erreur provoquée, corps inspecté. |
| `core/starter-python-api#validation-18` | 09 | SEC-4 : conformité sur en-têtes de sécurité et CORS ; un seul point de configuration. |
| `core/starter-python-api#validation-19` | 09 | SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté. |
| `core/starter-python-api#validation-20` | 09 | SEC-6 : `pip-audit` rejoué en CI ; témoin sur une dépendance vulnérable connue. |
| `core/starter-python-api#validation-21` | 09 | SEC-7 : inspection de l'image en test : utilisateur non privilégié, démarrage avec système de fichiers en lecture seule. |
| `core/starter-python-api#validation-22` | 09 | SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p |
| `core/starter-python-api#validation-23` | 09 | MOD-1 : exécution de la procédure d'ajout de domaine par Codex sur un rendu neuf. |
| `core/starter-python-api#validation-24` | 09 | REU-1 : test que chaque brique transverse est unique (erreurs, pagination, validation, transaction). |
| `core/starter-python-api#validation-25` | 09 | MNT-1 : `make lint` sans avertissement (`ruff` et `mypy` strict sans avertissement). |
| `core/starter-python-api#validation-26` | 09 | MNT-2 : présence du fichier de verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite. |
| `core/starter-python-api#validation-27` | 09 | MNT-3 : relecture par Codex en suivant le `README.md` pas à pas. |
| `core/starter-python-api#validation-28` | 09 | PRF-1 : test de démarrage et d'arrêt sur signal ; référence consignée. |
| `core/starter-python-api#validation-29` | 09 | PRF-2 : test qui compte les requêtes SQL d'un appel de liste. |
| `core/starter-python-api#validation-30` | 09 | PRF-3 : mesure de la taille de l'image et de la mémoire au repos ; référence consignée, échec de la CI au-delà de 20 % de dégradation. |
| `core/starter-python-api#validation-31` | 09 | PRF-5 : test de redémarrage entre deux requêtes, session toujours valide. |
| `core/starter-python-api#validation-32` | 09 | DAT-1 : `make migrate` sur base vide, deux fois. |
| `core/starter-python-api#validation-33` | 09 | DAT-2 : suite d'intégration sur PostgreSQL réel, rejouable. |
| `core/starter-python-api#validation-34` | 09 | OBS-1 : conformité sur santé et identifiant de requête ; test de désactivation des métriques. |
| `core/starter-python-api#validation-35` | 09 | EXP-1 : construction de l'image de production en CI. |
| `core/starter-python-api#validation-36` | 09 | PRV-1 : conformité de suppression de compte et test de journaux. |
| `core/starter-python-api#validation-37` | 09 | QLT-1 : exécution de `make check` sur un rendu neuf. |
| `core/starter-python-api#validation-38` | 09 | QLT-2 : rapport de couverture avec seuil imposé en CI. |
| `core/starter-python-api#validation-39` | 09 | QLT-3 : historique des commits du lot, test rouge avant chaque correction. |
| `core/starter-python-api#validation-40` | 09 | CTR-4 : exécution de la suite de conformité contre le back démarré par `make dev`. |
| `core/starter-python-api#validation-41` | 09 | `remove-example` : rendu neuf, `make remove-example`, puis `make check` sans variable ajoutée : la suite tourne en profil `core` et reste verte ; témoin : `CO |
| `core/starter-flutter-app#attendu-1` | 10 | Pile (§ 7) : Dart, organisation par feature, `go_router`, gestion d'état unique (Riverpod), `flutter_appauth`, `flutter_secure_storage`, client Dart généré |
| `core/starter-flutter-app#attendu-2` | 10 | Contenu minimal (§ 7) : l'application contient tout ce que liste la section Périmètre, de la navigation à la configuration de construction. |
| `core/starter-flutter-app#attendu-3` | 10 | ARC-1 : l'arborescence générée est exactement celle de la section « Structure des dossiers » du preset tech-flutter.md. |
| `core/starter-flutter-app#attendu-4` | 10 | ARC-2 : les frontières (une feature n'importe pas une autre, l'interface ne contient pas de logique métier) sont verrouillées par un contrôle statique d'imp |
| `core/starter-flutter-app#attendu-5` | 10 | ARC-3 : un point d'entrée unique câble les dépendances ; aucune variable globale mutable. |
| `core/starter-flutter-app#attendu-6` | 10 | ARC-4 : le module « notes » traverse toutes les couches (écran liste, formulaire, requêtes, validation) et sert de modèle documenté. |
| `core/starter-flutter-app#attendu-7` | 10 | AUT-5 : la connexion se fait dans le navigateur du système en Authorization Code + PKCE ; les jetons sont dans le trousseau sécurisé ; le rafraîchissement e |
| `core/starter-flutter-app#attendu-8` | 10 | AUT-8 : changer de fournisseur d'identité ne demande que de la configuration côté application (adresse de l'émetteur et identifiant de client public). |
| `core/starter-flutter-app#attendu-9` | 10 | SEC-5 : aucun secret dans le dépôt ni dans l'application ; `.env.example` sans valeur réelle. |
| `core/starter-flutter-app#attendu-10` | 10 | SEC-6 : aucune dépendance avec vulnérabilité connue à la date du lot ; le contrôle est rejoué en CI. |
| `core/starter-flutter-app#attendu-11` | 10 | SEC-8 : chaque exigence applicable (ASVS pour le web, MASVS pour le mobile) pointe vers son test ou est marquée « à la charge du projet » dans `docs/securit |
| `core/starter-flutter-app#attendu-12` | 10 | MOD-1 : ajouter une feature = copier le module d'exemple, procédure écrite en une page. |
| `core/starter-flutter-app#attendu-13` | 10 | REU-1 : les composants `ui/` sont documentés dans `docs/design-system-registry.md`, pré-rempli avec les composants livrés. |
| `core/starter-flutter-app#attendu-14` | 10 | REU-2 : le client d'API est généré depuis l'OpenAPI ; `make gen-client` ne produit aucune différence sur un rendu neuf. |
| `core/starter-flutter-app#attendu-15` | 10 | MNT-1 : typage strict, analyse statique et formatage sont imposés, zéro avertissement. |
| `core/starter-flutter-app#attendu-16` | 10 | MNT-2 : versions figées (D13), verrouillage versionné, configuration de mise à jour automatique générée. |
| `core/starter-flutter-app#attendu-17` | 10 | MNT-3 : le `README.md` explique démarrer, structure, ajouter une feature, variables, déployer, retirer l'exemple. |
| `core/starter-flutter-app#attendu-18` | 10 | PRF-4 : listes virtualisées, images dimensionnées, chargement différé des écrans ; taille du paquet mesurée et valeur consignée comme référence. |
| `core/starter-flutter-app#attendu-19` | 10 | EXP-2 : profils de construction `development`, `preview`, `production`, version d'exécution explicite et guide de publication sur les stores sont livrés. |
| `core/starter-flutter-app#attendu-20` | 10 | UX-1 : chaque écran livré gère chargement, vide, erreur, succès, en thème clair et sombre, avec textes en français et en anglais. |
| `core/starter-flutter-app#attendu-21` | 10 | UX-2 : libellés, rôles et taille de cible sont corrects. |
| `core/starter-flutter-app#attendu-22` | 10 | PRV-1 : données personnelles minimales ; la suppression de compte déclenche `DELETE /v1/me` et purge l'état local ; rien de personnel dans les journaux ni l' |
| `core/starter-flutter-app#attendu-23` | 10 | QLT-1 : `make check` couvre formatage, analyse statique, frontières d'architecture, tests, construction et vulnérabilités du front. |
| `core/starter-flutter-app#attendu-24` | 10 | QLT-2 : la couverture atteint 80 % des lignes de la logique métier et de la session, seuil imposé en CI. |
| `core/starter-flutter-app#attendu-25` | 10 | QLT-3 : chaque défaut trouvé pendant le lot a un test qui échoue avant la correction. |
| `core/starter-flutter-app#attendu-26` | 10 | CTR-5 : le client généré passe un scénario complet (connexion, création, liste, déconnexion) contre le back Go. |
| `core/starter-flutter-app#validation-1` | 10 | Pile (§ 7) : `make check` sur un rendu neuf `front_tech=flutter`, `starter_code=true`, avec les versions figées. |
| `core/starter-flutter-app#validation-2` | 10 | Contenu minimal (§ 7) : test de structure qui vérifie la présence de chaque brique listée. |
| `core/starter-flutter-app#validation-3` | 10 | ARC-1 : test de structure comparant le rendu à la liste « Structure des dossiers » du preset. |
| `core/starter-flutter-app#validation-4` | 10 | ARC-2 : contrôle d'imports Dart qui échoue en CI sur toute dépendance interdite entre features ; test témoin qui introduit une violation de frontière et v� |
| `core/starter-flutter-app#validation-5` | 10 | ARC-3 : revue et contrôle statique sur le point d'entrée unique et l'absence de variable globale mutable. |
| `core/starter-flutter-app#validation-6` | 10 | ARC-4 : présence du module « notes » et de ses tests. |
| `core/starter-flutter-app#validation-7` | 10 | AUT-5 : tests unitaires du module de session (rafraîchissement unique, purge à la déconnexion, stockage dans le trousseau) et scénario de bout en bout contr |
| `core/starter-flutter-app#validation-8` | 10 | AUT-8 : test de configuration de la session avec deux émetteurs différents, sans changement de code. |
| `core/starter-flutter-app#validation-9` | 10 | SEC-5 : détection de secrets en CI sur le rendu ; témoin : un faux secret planté est détecté. |
| `core/starter-flutter-app#validation-10` | 10 | SEC-6 : le contrôle de dépendances Dart du lot (outil justifié dans la fiche) rejoué en CI. |
| `core/starter-flutter-app#validation-11` | 10 | SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p |
| `core/starter-flutter-app#validation-12` | 10 | MOD-1 : exécution de la procédure d'ajout de feature par Codex sur un rendu neuf. |
| `core/starter-flutter-app#validation-13` | 10 | REU-1 : test : chaque composant générique livré figure au registry. |
| `core/starter-flutter-app#validation-14` | 10 | REU-2 : CI : régénération du client sans différence. |
| `core/starter-flutter-app#validation-15` | 10 | MNT-1 : `make lint` sans avertissement (`dart format` et `flutter analyze` sans avertissement). |
| `core/starter-flutter-app#validation-16` | 10 | MNT-2 : présence du verrouillage et de la configuration de mise à jour ; construction reproductible deux fois de suite. |
| `core/starter-flutter-app#validation-17` | 10 | MNT-3 : relecture par Codex en suivant le `README.md` pas à pas. |
| `core/starter-flutter-app#validation-18` | 10 | PRF-4 : contrôle statique de virtualisation et d'images dimensionnées ; mesure de la taille du paquet, référence consignée, échec de la CI au-delà de 20  |
| `core/starter-flutter-app#validation-19` | 10 | EXP-2 : présence des trois profils de construction, de la version explicite et du guide ; construction du paquet en CI. |
| `core/starter-flutter-app#validation-20` | 10 | UX-1 : tests de composants sur les quatre états de chaque écran, les deux thèmes et les deux langues. |
| `core/starter-flutter-app#validation-21` | 10 | UX-2 : tests de widgets sur libellés sémantiques, rôles et taille de cible, et contrôle d'accessibilité de la plateforme. |
| `core/starter-flutter-app#validation-22` | 10 | PRV-1 : test de suppression de compte (appel `DELETE /v1/me`, état local purgé) et test qui cherche une donnée personnelle dans les journaux. |
| `core/starter-flutter-app#validation-23` | 10 | QLT-1 : exécution de `make check` sur un rendu neuf. |
| `core/starter-flutter-app#validation-24` | 10 | QLT-2 : rapport de couverture avec seuil imposé en CI. |
| `core/starter-flutter-app#validation-25` | 10 | QLT-3 : historique des commits du lot, test rouge avant chaque correction. |
| `core/starter-flutter-app#validation-26` | 10 | CTR-5 : scénario de bout en bout (connexion, création, liste, déconnexion) lancé contre le back Go et le fournisseur d'identité de développement, rejoué  |
| `core/starter-flutter-app#validation-27` | 10 | Front seul : rendu avec `back_tech=none` ; vérifier `apps/api/openapi.yaml` et `packages/api-client`, puis `make gen-client` et `make check` verts. |
| `core/starter-flutter-app#validation-28` | 10 | `make remove-example` : retire les écrans d'exemple (notes) s'ils sont présents et régénère le client depuis l'OpenAPI sans notes ; `make check` reste vert |
| `core/starter-proof-and-docs#attendu-1` | 11 | DOC-1 : la matrice CI du gabarit rend un projet pour chaque paire back × front (Go, .NET, Python × Expo, React, Flutter) et pour les cas « back seul » et « |
| `core/starter-proof-and-docs#attendu-2` | 11 | CTR-5 : pour chaque paire, le client généré du front passe le scénario complet (connexion, création, liste, déconnexion) contre le back. |
| `core/starter-proof-and-docs#attendu-3` | 11 | DOC-2 : `docs/starters-traceability.md` liste chaque identifiant d'exigence du cahier (GEN, ARC, AUT, SEC, MOD, REU, MNT, PRF, DAT, OBS, EXP, UX, PRV, QLT, CTR) |
| `core/starter-proof-and-docs#attendu-4` | 11 | DOC-3 : les témoins existent pour chaque contrôle automatique (frontière d'architecture, inventaire des routes, détection de secrets) : un test introduit la |
| `core/starter-proof-and-docs#attendu-5` | 11 | AUT-8 : les guides fournisseurs décrivent, pour Supabase Auth, Keycloak, Auth0, Entra ID et Zitadel, les trois variables à changer ; la suite de conformité e |
| `core/starter-proof-and-docs#attendu-6` | 11 | SEC-8 : `docs/security-baseline.md` du projet généré est complet : chaque exigence ASVS applicable (niveau 2 visé) et, pour le mobile, MASVS, pointe vers so |
| `core/starter-proof-and-docs#attendu-7` | 11 | DOC-4 : le README d'`ai_context` et `.ai/guardrails.md` annoncent « règles, et socle technique optionnel », disent ce qui est prouvé et sur quelles versions |
| `core/starter-proof-and-docs#attendu-8` | 11 | DOC-5 : `MIGRATION.md`, `CHANGELOG.md`, `docs/variables.md` et les exemples de configuration décrivent `starter_code` et les socles sans rien imposer aux proje |
| `core/starter-proof-and-docs#attendu-9` | 11 | DOC-6 : la compatibilité est prouvée : mise à jour d'un projet existant depuis la dernière version publiée, avec et sans `starter_code`, sans code imposé  |
| `core/starter-proof-and-docs#attendu-10` | 11 | § 14 : les cinq critères de fin de chantier sont vérifiables : lots 0 à 11 livrés en PR validés par Codex, chaque paire verte, mise à jour sans `.rej`, t |
| `core/starter-proof-and-docs#validation-1` | 11 | DOC-1 : exécution de la matrice complète en CI du gabarit et d'un passage planifié ; témoin : une paire volontairement cassée fait échouer la matrice. La  |
| `core/starter-proof-and-docs#validation-2` | 11 | CTR-5 : scénario de bout en bout rejoué sur les neuf paires (trois back × trois front) et consigné dans la table. |
| `core/starter-proof-and-docs#validation-3` | 11 | DOC-2 : `tests/unit/test-starters-traceability.sh` extrait les identifiants du cahier et ceux en tête des puces de `## Comportement attendu` des fiches des lot |
| `core/starter-proof-and-docs#validation-4` | 11 | DOC-3 : un test témoin par contrôle automatique (frontière, inventaire des routes, détection de secrets) introduit la faute et vérifie la détection. |
| `core/starter-proof-and-docs#validation-5` | 11 | AUT-8 : suite de conformité rejouée avec deux émetteurs ; chaque guide fournisseur est relu par Codex en suivant les étapes, Supabase d'abord. |
| `core/starter-proof-and-docs#validation-6` | 11 | SEC-8 : test qui vérifie que chaque ligne de `docs/security-baseline.md` pointe vers un test existant ou porte la mention « à la charge du projet » ; relu p |
| `core/starter-proof-and-docs#validation-7` | 11 | DOC-4 : relecture du README par Codex contre la table de traçabilité ; `.ai/scripts/check-dogfood-drift.sh` et `tests/unit/test-surface-manifest.sh` verts. |
| `core/starter-proof-and-docs#validation-8` | 11 | DOC-5 : relecture de `MIGRATION.md`, `CHANGELOG.md` et des exemples ; rendu de chaque exemple modifié en essai. |
| `core/starter-proof-and-docs#validation-9` | 11 | DOC-6 : tests de mise à jour depuis la dernière version publiée, avec et sans `starter_code`, deux passes, aucun `.rej`. |
| `core/starter-proof-and-docs#validation-10` | 11 | § 14 : revue de complétude finale par Codex sur le cahier entier et la table de traçabilité (§ 11.3), bouclée jusqu'à « rien à ajouter ». |
