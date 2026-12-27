# Worklog — core/starter-flutter-app

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Socle Flutter branché sur le back
- Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`
- Phase : spec ; rien d'implémenté.

## 2026-11-26 — Revue Codex des fiches, ronde 1 : constats corrigés
- Constat 1 : décision du coordinateur inscrite : front seul = contrat `apps/api/openapi.yaml` (sans code back) + `packages/api-client` ; contrat, validation mis à jour.

## 2026-11-26 — Revue Codex des fiches, ronde 2 : constats corrigés
- N2 : élément vide supprimé dans la liste des exigences transverses ; liste comparée aux identifiants de « Comportement attendu », cohérente.

## 2026-11-29 10:50 — auto-progress
- Bascule phase : spec → implement (édits réels détectés sur 1 fichier(s))
- Annulable via /aic undo (snapshot dans .ai/.progress-history.jsonl)

## 2026-12-01 — aic-dev, lot 10 du chantier « socles techniques » : plan
- Branche `aic/core-socles-techniques-10`, créée sans suivi amont depuis `origin/aic/core-socles-techniques-09` ; `BASE_SHA=af980f621e9017d86cc7b5f350c388e0dc0286b1`. Option de chantier autonome (`AI_CONTEXT_DEV_UNATTENDED=1`).
- Révision de l'opérateur (demande du mainteneur) : interface `shadcn_ui` (portage communautaire de shadcn/ui) à la place de Material, version stable courante figée ; la règle `tech-flutter.md` l'impose ; cahier § 7 et fiche mis à jour dans cette branche.
- conventions= template/.ai/rules/tech-flutter.md.jinja, template/.ai/rules/stack-auth.md.jinja, template/.ai/rules/front.md.jinja, template/.ai/rules/security.md.jinja, template/.ai/rules/architecture.md.jinja
- Héritage lu : fiches `core/starter-engine`, `core/starter-expo-app` (session native, client, rondes Codex), `core/starter-react-web`, `core/starter-go-api`, `core/starter-dotnet-api` ; tests `test-starter-react-web.sh`, `test-starter-expo-app.sh`, `test-starter-engine.sh`.
- Constat d'environnement : Flutter 3.50.1 local, mais ni SDK Android ni Xcode complet ; aucune image publique Flutter 3.50 avec SDK Android (cirruslabs s'arrête à 3.44.0, instrumentisto à 3.41.6). Choix : image d'outillage du socle (`apps/mobile/Dockerfile.toolchain`, linux/amd64, Flutter, SDK et NDK Android, JDK, osv-scanner, tout figé par version et empreinte), patron du `Dockerfile.toolchain` des back.
- Surfaces, dans l'ordre :
  1. Test du lot `tests/unit/test-starter-flutter-app.sh` écrit d'abord (rouge constaté : socle absent), volet hors ligne et volet réel (`AIC_STARTER_LIVE=1`).
  2. Socle `template/apps/{% if front_tech == 'flutter' %}mobile{% endif %}/` : `lib/main.dart`, `lib/app/` (`ShadApp.router`, routeur, thème), `lib/core/{api,auth,config,storage,logging}`, `lib/features/{account,notes}/{presentation,application,data,domain}`, `lib/ui/{primitives,common,partials}`, `lib/l10n/`, `test/` (miroir, `architecture_test.dart`), `e2e/` (scénario de la paire), `tool/` (frontières, couverture, taille, retrait de l'exemple), `android/`, `ios/`, `Makefile`, `README.md`.
  3. Client Dart généré `packages/api-client` (openapi-generator `dart-dio`, image figée par empreinte, puis `build_runner`), `Makefile` du client étendu ; noms conditionnels `front_tech == 'flutter'`.
  4. Gabarits partagés : royaume de développement (retour `com.example.<nom>://auth/callback` pour Flutter), `docs/security-baseline.md.jinja` (MASVS pour Flutter), `docs/design-system-registry.md.jinja`, Dependabot (`pub`), règle `tech-flutter.md.jinja`, cahier § 7, matrice CI (`flutter-app`), `test-starter-engine.sh` (fichiers du client Dart).
- Contrats : OpenAPI consommé sans modification ; routes `GET/DELETE /v1/me`, `GET/POST /v1/notes`, `GET/PATCH/DELETE /v1/notes/{id}` ; cibles `make` du contrat moteur (`lint test build audit dev remove-example`) + `e2e`, `bundle-reference`.
- Checks par étape : `bash tests/unit/test-starter-flutter-app.sh` (hors ligne), puis `AIC_STARTER_LIVE=1` (make check sur rendu neuf, témoins, scénario contre le back Go et Keycloak, front seul, retrait de l'exemple) ; `test-starter-engine.sh`, `test-tech-stack-presets.sh` ; suite complète avant chaque soumission à Codex.

## 2026-12-01 — Implémentation, défauts trouvés pendant le lot (QLT-3)

- Rouge initial du test du lot (socle absent) : `✗ Pile : apps/mobile/pubspec.yaml absent, le socle Flutter n'est pas livré`, rc=1.
- Défaut 1 — cache d'une session gardé après sa fin : `test/features/notes/application/notes_providers_test.dart::the cached notes are dropped at the end of the session` rouge (`AsyncLoading(value: Instance of 'NotesListState')`, attendu `null`) ; correction : fournisseurs de données indexés par l'époque de session ; vert.
- Défaut 2 — éditeur ouvert par un lien sans page précédente : `note_editor_screen_test.dart::saves a new note, then goes back` rouge (`GoError: There is nothing to pop`) ; correction : retour à la liste ; vert.
- Défaut 3 — contraste du rouge destructif : `meetsGuideline(textContrastGuideline)` rouge (3,60 et 3,76 pour 4,5) dans les tests d'écran ; correction : jetons destructifs du thème ; vert.
- Défaut 4 — contrôleur de compte après démontage : `account_screens_test.dart::sign-out from the profile` rouge (`UnmountedRefException`) ; correction : état écrit seulement si le fournisseur est monté ; vert.
- Défaut 5 — construction en conteneur avec le `local.properties` du poste : `make build` rouge (`Included build '/opt/homebrew/share/flutter/packages/flutter_tools/gradle' does not exist`) ; correction : fichier dérivé effacé avant chaque construction ; vert (deux constructions, même empreinte).
- Défaut 7 — volet réel, `make check` rouge : `Gradle build daemon disappeared unexpectedly` pendant `assembleProductionRelease` (mémoire du moteur Docker, 8 Go, partagée avec la suite complète lancée en parallèle) ; le journal montre aussi la plateforme Android 35 et CMake 3.22.1 installées pendant la construction (téléchargées à chaque fois, entrée non figée). Correction : les deux ajoutés à l'image d'outillage ; Gradle à 2,5 Go, Kotlin dans le même processus, deux travailleurs ; volet réel rejoué seul.
- Défaut 8 — requêtes sans jeton après la déconnexion (journal du back Go pendant le scénario : `GET /v1/me` 401 « no credentials ») : `session_adapter_test.dart::without a session, nothing is sent to the back` rouge (la requête partait) ; correction : sans session, l'adaptateur refuse localement ; vert, scénario de la paire vert (3 tests).
- Défaut 9 — MOD-1 exécutée : les tests copiés de `notes` reposaient sur `noteJson` et `noteId` du dossier commun `test/support/` ; renommés, ils cherchaient `taskJson` (`flutter analyze` : `undefined_function`). Correction : données de test de la feature dans `test/features/notes/support/notes_fixture.dart`, copiées avec elle ; procédure rejouée verte (lint, tests, couverture).
- Témoins du volet réel corrigés : deux témoins d'analyse étaient refusés au formatage avant l'analyse (code non formaté) ; scénario : attente de l'état de session au lieu d'un délai fixe, minuteries d'inactivité HTTP vidées en fin de test.
- Défaut 10 — volet réel, SEC-5 rouge : gitleaks signale `jwt` dans `test/core/logging/logger_test.dart` (chaîne de test en forme de jeton) ; correction : valeur construite à l'exécution ; aucun texte en forme de jeton dans le dépôt.
- Défaut 11 — retrait de l'exemple : `test/app/app_test.dart` absent de la liste des fichiers nettoyés (édition écrasée) ; `make test` rouge après `make remove-example` (« My notes » introuvable) ; correction : fichier rétabli dans la liste ; tests verts après retrait (paire et front seul).
- Défaut 12 — volet réel, « remove-example : l'exemple reste cité » : les traductions générées par `flutter pub get` avant la modification des ARB gardaient `notesListTitle` ; correction : le retrait efface les traductions générées, régénérées par la cible suivante ; `make lint` vert après retrait.
- Défaut 6 — `make audit` rouge sur `js` 0.7.2 abandonné, transitif de `shadcn_ui` ; décision : exception nommée et justifiée (fiche, « Décisions »).

### Table de traçabilité (exigences du lot)

Sauf mention contraire, les chemins sont relatifs à `apps/mobile` et les sections sont celles de `tests/unit/test-starter-flutter-app.sh` (« test du lot »).

| Exigence | Preuve |
|---|---|
| Pile (§ 7) | test du lot « Pile (§ 7), MNT-2, EXP-2 » ; volet réel « QLT-1 » |
| Révision de l'opérateur (`shadcn_ui`) | test du lot « Révision de l'opérateur » (ShadApp.router, primitives shadcn_ui, aucun import ni widget Material, règle et cahier) ; `tool/architecture.dart` (Material refusé) et son témoin |
| Contenu minimal (§ 7), ARC-1 | test du lot « Contenu minimal (§ 7), ARC-1, ARC-4 » (rendu identique au socle, dossiers égaux à la règle) |
| ARC-2 | `tool/architecture.dart` (`make lint`, `test/architecture_test.dart`) ; onze témoins de frontière du volet réel (import, relatif, export, conditionnel, couches, client généré, réseau, stockage) |
| ARC-3 | `lib/main.dart` + `lib/app/composition.dart` ; `tool/architecture.dart` (globales, champs statiques, constructions hors du point d'entrée résolues par type, conteneur Riverpod) ; six témoins |
| ARC-4 | `test/features/notes/**` (domaine, dépôt, fournisseurs, écrans) ; README « Ajouter une feature » |
| AUT-5 | `test/core/auth/session_test.dart`, `oidc_test.dart`, `token_vault_test.dart`, `authorization_agent_test.dart`, `test/core/api/session_adapter_test.dart` ; `e2e/pair_test.dart` (PKCE réel, rotation, révocation vérifiée chez le fournisseur) ; parcours sur appareil (navigateur du système, retour, redémarrage, déconnexion) à la charge du projet, décision du mainteneur du 02/12/2026, marche à suivre dans le README de `apps/mobile` (« À la charge du projet ») |
| AUT-8 | `test/core/auth/session_test.dart::switching provider is configuration only (AUT-8): the same code signs in, refreshes and revokes at two issuers` ; volet réel « CTR-5 » : `e2e/pair_test.dart` contre un second royaume du fournisseur de développement (connexion, rotation, révocation) ; test du lot « AUT-5, AUT-8 » (aucune adresse dans `lib/`) |
| SEC-5 | volet réel : gitleaks vert sur le rendu, secret planté détecté |
| SEC-6 | `make audit` (`osv-scanner` sur les deux verrous, paquets abandonnés) ; `make build` : bibliothèques natives Android listées par Gradle (`tool/android_dependencies.dart`) et analysées par `osv-scanner` ; témoins `dio` 4.0.0, exception retirée, `gson` 2.8.5 natif ; SDK Flutter de la version figée (framework, moteur, Dart) : `make audit` interroge OSV par paquet Pub, étiquettes Git de `flutter/flutter` et `dart-lang/sdk` et révisions (`tool/flutter_advisories.dart`) ; témoin réel CVE-2022-3095 sur Dart 2.17.0, témoins hors ligne ; pods iOS ou SwiftPM à la charge du projet (décision du mainteneur du 02/12/2026, MASVS-CODE-3, inventaire et analyse décrits dans le README de `apps/mobile`) |
| SEC-8 | `docs/security-baseline.md` (24 contrôles MASVS) ; test du lot « SEC-8 » (preuve existante, FR et EN, front seul, preuve nue et titre inconnu refusés) ; relecture par Codex demandée en complétude |
| MOD-1 | README « Ajouter une feature » ; volet réel « MOD-1 » (feature `tasks` ajoutée au back Go et au front selon leurs README, `make check` racine vert, création, liste, modification et suppression contre le back) ; exécution par Codex demandée en complétude |
| REU-1 | test du lot « REU-1 » (chaque classe de `lib/ui/` au registre) |
| REU-2 | `packages/api-client` `check` (régénération à l'écart) ; volet réel : `gen-client` sans différence (paire et front seul) |
| MNT-1 | `make lint` (`dart format`, `flutter analyze` sans aucun signalement en mode strict, `tool/architecture.dart`) ; témoins format, analyse, typage |
| MNT-2 | test du lot « Pile » (versions exactes = verrous, images et Gradle par empreinte, Dependabot `pub`) ; `make build` deux fois depuis zéro ; témoins version flottante et empreinte |
| MNT-3 | test du lot « MNT-3, MOD-1 » (six sections FR et EN, variables, section « À la charge du projet ») ; relecture par Codex demandée en complétude ; démarrage sur appareil à la charge du projet (décision du mainteneur du 02/12/2026) |
| PRF-4 | `tool/architecture.dart` (liste non virtualisée, liste construite d'un coup, image sans dimensions) ; `tool/bundle_size.dart` (référence 19 650 941 octets, +20 %) ; `test/app/app_test.dart` (profil lu à l'ouverture de son écran seulement) ; témoins |
| EXP-2 | test du lot (trois profils, saveurs Android, Flutter figé partout, guide) ; `test/platform_config_test.dart::three build profiles, the runtime pinned (EXP-2)` ; `make build` (paquet construit dans `make check`, job `flutter-app` en CI) |
| UX-1 | `test/features/**/presentation/*_test.dart` (quatre états, deux thèmes, deux langues) ; `test/l10n_test.dart` ; `tool/architecture.dart` (texte en dur, couleur en dur) et témoins |
| UX-2 | `expectAccessible` (cibles iOS et Android, cibles nommées, contraste) dans les tests d'écran ; `test/ui/ui_test.dart` ; sémantique des lignes et en-têtes ; `notes_screen_test.dart::a note row opens by the action of the accessibility services (UX-2)` |
| PRV-1 | `account_providers_test.dart` (`DELETE /v1/me`, purge, requêtes retenues), `logger_test.dart` ; volet réel : journaux du scénario sans jeton ni donnée personnelle, compte supprimé non recréé en base |
| QLT-1 | volet réel « QLT-1 » (`make check` de la paire neuve) |
| QLT-2 | `tool/coverage.dart` dans `make test` (80 % métier et session, chacun à part, fichier absent du rapport refusé) ; trois témoins |
| QLT-3 | section « Défauts trouvés pendant le lot » ci-dessus ; rondes Codex ci-dessous |
| CTR-5 | volet réel « CTR-5 » : `make e2e` contre le back Go et Keycloak ; job `flutter-app` de `.github/workflows/starters-matrix.yml` |
| Front seul | volet réel « Front seul » |
| remove-example | test du lot « tout ou rien » ; volet réel « remove-example sur une paire neuve » et front seul |

## 2026-12-01 — Vérifications avant la première ronde de Codex

- `bash tests/unit/test-starter-flutter-app.sh` : volet hors ligne vert ; `AIC_STARTER_LIVE=1` vert au cinquième passage (69 min ; les quatre premiers rouges ont donné les défauts 7, 10, 11, 12 et la correction de témoins consignés plus haut) : `make check` vert sur une paire Go × Flutter neuve (le front et sa construction dans l'image d'outillage : ni SDK Android ni Xcode complet sur le poste), tous les témoins rouges, `make dev`, scénario de la paire contre le back Go et Keycloak (3 tests), MOD-1 (`tasks`), retrait de l'exemple sur une paire neuve (`make check` en profil core), front seul (`gen-client` sans différence, `make check` avant et après le retrait).
- Mesures : paquet Android de publication arm64 19 650 941 octets (référence) ; deux constructions identiques (307 entrées) ; couverture logique métier 100 %, session 92 % ; deux constructions en conteneur émulé ≈ 9 min.
- Suite complète `bash tests/run-unit-tests.sh` : `UNIT_TESTS: ok total=121 passed=121` (9 210 s, allongée par une coupure réseau ; maintenance automatique de git coupée par `GIT_CONFIG_COUNT` comme l'autorise le chantier). Tests voisins : `test-starter-engine`, `test-tech-stack-presets`, `test-surface-manifest` verts.
- Non-régression : `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-09` → `BASELINE: ok reason=suite-verte` (26 min).
- Quality gate phase 1 verte (shims, parité des skills, configuration d'agent, références, fiches, couverture, dérive, hygiène du texte : aucun chemin personnel) ; `check-feature-docs --strict core/starter-flutter-app` vert ; fraîcheur du worktree verte après traces chez `core/starter-engine`, `core/tech-flutter-preset`, `core/tech-python-preset`, `core/tech-stack-presets`.
- Docker : aucun conteneur, réseau ni volume supprimé ; le test du lot arrête ses services (`docker compose down`) ; les caches pub et Gradle des projets rendus restent en volumes nommés d'après chaque projet (≈ 1 à 2 Go par passage du volet réel).

## 2026-12-01 — Ronde 1 de Codex (delta `sha256:3e6f1e62…`)

Revue adverse croisée (`reviewer=codex crossed=yes`, `gpt-6-astra`, effort `high`, `integrite=intacte`, verdict `blocked`) et revue de complétude (copie isolée du dépôt : `COMPLETUDE: 6 manques (5 majeurs, 1 mineur)`). Ronde inscrite `blocked`, 9 défauts distincts ouverts (`ROUND: continue`).

- A1 (majeur) : un second 401 après un rafraîchissement réussi ne termine pas la session.
- A2 (bloquant) = C2 (majeur) : `make dev` passe toujours `--flavor development`, refusé par Flutter sur iOS (aucun schéma par profil).
- A3 (majeur) : `TokenRefused` à l'échange du code laisse le contrôleur en « connexion en cours ».
- A4 (majeur) : `make remove-example` retire les notes du contrat avant de vérifier ses prérequis.
- C1 (majeur) : MOD-1 non prouvée jusqu'au back (routes non écrites côté back, pas de `make check` racine, pas de parcours contre le back).
- C3 (majeur) : appel réseau direct par `dart:io` dans un widget non refusé.
- C4 (majeur) : AUT-8 prouvé par une simple comparaison de configurations.
- C5 (majeur) : MASVS-STORAGE-1, AUTH-1, NETWORK-1, PLATFORM-2 présentées comme prouvées au-delà de leurs tests.
- C6 (mineur) : commandes de publication du README à lancer depuis `apps/mobile` sans le dire.

### Ronde 1 : corrections (tests rouges d'abord, consignés)

- A1 : `session_adapter_test.dart::a 401 again after a successful renewal ends the session` rouge (resté connecté) ; corrigé (`AuthTransport.reject`, la session se termine).
- A2 = C2 : `make dev` avec un faux `flutter` et un seul appareil iOS lançait `--flavor development` ; corrigé (`tool/dev_device.dart`, profil Android pour Android seulement) ; nouveau contrôle hors ligne du test du lot (iOS, Android, `DEVICE`, aucun appareil). Lancement réel sur simulateur ou émulateur non vérifié (aucun sur le poste).
- A3 : `session_test.dart::an authorization code the provider refuses is a sign-in error` et `account_providers_test.dart::a refused authorization code is told, and the sign-in can be tried again` rouges ; corrigés.
- A4 : rendu de l'état précédent, `shell.dart` absent : `make remove-example` rouge mais contrat déjà modifié ; corrigé (vérification d'abord) ; contrôle par `make` dans le test du lot.
- C1 : MOD-1 du volet réel étendue au back Go, au `make check` racine et à un parcours des tâches contre le back.
- C3 : témoin `dart:io` dans un widget accepté (« no violation ») ; corrigé ; témoins `dart:io` et `package:http` ajoutés au volet réel.
- C4 : test de session à deux émetteurs ; second royaume réel dans le volet réel (scénario à quatre tests).
- C5 : quatre lignes MASVS requalifiées (preuve partielle + « à la charge du projet », FR et EN), contrôle des preuves sur toutes les lignes.
- C6 : commandes de publication précédées de `cd apps/mobile &&` (FR et EN).
- Format : le premier passage du volet réel après correction s'est arrêté sur `dart format` (trois fichiers de test ajoutés non formatés : `session_test.dart`, `account_providers_test.dart`, `support/fakes.dart`) ; formatés, 81 fichiers sans changement.
- MOD-1 complète éprouvée d'abord seule : l'essai lançait `make contract` avant `make gen-client`, à l'inverse du README (le client se vérifie après sa régénération) ; ordre du test aligné sur le README, puis vert. Le scénario des tâches vérifie aussi qu'une tâche supprimée disparaît de la liste.
- Volet réel complet après corrections (`AIC_STARTER_LIVE=1`, passage 7) : vert en 3 702 s, dont le second émetteur (quatre tests du scénario), MOD-1 jusqu'au back et les témoins `dart:io` et `package:http`.
- Suite complète après corrections : `UNIT_TESTS: ok total=121 passed=121 failed=0` (1 553 s).
- Non-régression contre `origin/aic/core-socles-techniques-09` : `BASELINE: preexisting reason=rouge-sur-base-et-branche`. Rouges d'environnement, sans lien avec le lot : au premier passage, `docker compose` introuvable dans la configuration Docker de l'essai (corrigée) ; au second, `test-build-feature-index-batch` rouge sur la base et `test-starter-api-contract` rouge sur la branche au seul nettoyage final (`rm` refusé sur le `node_modules` d'un front React rendu, tous ses contrôles verts). Rejoués seuls sur la branche : `UNIT_TESTS: ok total=2 passed=2`.

### Ronde 2 : non soumise (Codex sans crédits)

- Delta corrigé indexé (`sha256:9ad26c3f…` avant cette entrée), gate phase 1 verte, fraîcheur `--staged --strict` OK, niveau `risky`.
- `aic-dev-probe.sh` : Codex refusé (« Your workspace is out of credits »), quatre fois en quinze minutes. Aucune revue de substitution : la ronde 2 attend la recharge des crédits Codex ; aucune ronde inscrite.

### Ronde 2 : revues Codex

- Crédits Codex rechargés (sonde : `reviewer=codex:gpt-6-astra:high crossed=yes`), copie de travail intacte, delta `sha256:9ad26c3f…`.
- Revue adverse : `VERDICT: go avec réserves`, trois majeurs (B1 déconnexion liée au profil, B2 pagination tardive, B3 échec du contrat masqué). Complétude (copie isolée du dépôt) : `COMPLETUDE: 8 manques (7 majeurs, 1 mineurs)` (C1 appareil, C2 natifs, C3 sauvegarde, C4 manifeste fusionné, C5 minimisation, C6 entrées, C7 contrôle des données, C8 iOS 15 mineur). Ronde inscrite `blocked`, 11 défauts ouverts (`ROUND: continue rounds=1 next=2`).

### Ronde 2 : corrections (tests rouges d'abord, consignés)

- B1 : `account_screens_test.dart::sign-out stays at hand while the profile loads or fails` rouge sur l'ancien écran ; corrigé.
- B2 : `notes_providers_test.dart::a next page that arrives after a reload never brings back the replaced notes` rouge ; corrigé (génération de chargement).
- B3 : `make remove-example` avec un `yq` factice en échec : ancien Makefile vert et exemple retiré, nouveau rouge et exemple intact ; contrôle ajouté au volet hors ligne du test du lot.
- C3 : le test de sauvegarde, rouge contre les anciennes règles, exige maintenant les neuf domaines, `device_*` compris, dans chaque section.
- C4, C5 : `tool/check_manifest.dart` dans `make build` ; manifeste fusionné réel accepté ; permission caméra, sauvegarde, règles d'extraction absentes, activité et service ouverts, retour de connexion en https refusés (témoins du volet réel).
- C6 : `api_error_test.dart::drops a request id that is not one, before it is shown or logged (MASVS-CODE-4)` rouge ; corrigé.
- C2, C7, C8 : lignes CODE-3, PRIVACY-4 et CODE-1 requalifiées ; accord iOS contrôlé par le test du lot.
- C1 : non vérifiable sur ce poste (ni Xcode, ni SDK Android) ; README « À vérifier sur appareil », décision dans la fiche.
- Flutter : 197 tests verts, couverture 98,9 % (métier) et 92,1 % (session), analyse et format propres ; volet hors ligne du test du lot vert.
- Volet réel, passage 8 : `make check` vert, contrôle du manifeste compris ; rouge sur un témoin mal planté (la substitution visait le `<data android:scheme="https">` des `<queries>`, pas le retour de connexion) ; témoin ciblé sur le schéma de l'application, refusé comme attendu.
- Volet réel, passage 9 : bloqué 5 h 30 dans la section MOD-1, sur le `flutter build` du `make check` racine, dans l'image émulée (conteneur à 0,3 % de processeur ; démon Gradle 2,8 Go ne répondant plus à `jcmd`, tous ses fils en `rt_mutex_schedule` ; `aapt2` en attente sur son tube ; deux constructions du même passage réussies trois heures plus tôt en 3 min). Cause : interblocage de la JVM amd64 émulée par Rosetta, intermittent. Test arrêté avec son conteneur et ses services ; rien d'autre touché.
- Correction : chaque `flutter build` de `make build` est borné par `timeout -k 60 $(BUILD_TIMEOUT)` (40 min) là où GNU timeout existe (l'image), refait une fois, puis échoue ; contrôle hors ligne ajouté (faux `timeout` et faux `flutter`) : rouge sur l'ancien Makefile (aucun appel à `timeout`), vert sur le nouveau.
- Volet réel, passage 10 (borne en place) : vert en 3 937 s, sans déclenchement de la borne ; manifeste fusionné accepté et ses six témoins refusés, MOD-1 jusqu'au back, retraits de l'exemple.
- Suite complète après corrections de la ronde 2 : 120/121, seul rouge `test-features-for-path-session-dedup` sur une mesure de durée sous charge (« appel trop long (4s) »), vert trois fois sur trois seul, hors du delta. Non-régression contre `origin/aic/core-socles-techniques-09` : `BASELINE: ok reason=suite-verte` (branche 121/121).

### Ronde 3 : revues Codex

- Delta `sha256:adb99d70…`. Revue adverse : `VERDICT: go avec réserves`, deux majeurs (D1 formulaire quitté pendant l'opération, D2 marqueurs incomplets acceptés par le retrait) et un mineur (D3 référence d'une réponse vide non filtrée). Complétude : `COMPLETUDE: 2 manques (2 majeurs, 0 mineurs)` (C1 action d'accessibilité de la ligne de note, C2 SEC-6 sans les bibliothèques natives). Ronde inscrite `blocked`, 5 défauts ouverts (`ROUND: continue rounds=2 next=3`).

### Ronde 3 : corrections (tests rouges d'abord, consignés)

- D1 : `notes_providers_test.dart::leaving the form during a save still refreshes the list` et `… a deletion …` rouges ; corrigé (l'éditeur se garde en vie pendant son opération, `ref.keepAlive()`).
- D2 : routeur sans son dernier `example:end` accepté par l'ancien outil ; corrigé (marqueurs appariés dans l'ordre, résultat simulé sans référence à l'exemple, avant toute modification) ; trois témoins au volet hors ligne.
- D3 : `api_error_test.dart::a success without body is an internal error, not data` complété, rouge ; corrigé.
- C1 : `notes_screen_test.dart::a note row opens by the action of the accessibility services (UX-2)` rouge ; corrigé (`onTap` sur la sémantique de la ligne).
- C2 : `make build` liste par Gradle les bibliothèques natives Android de l'application construite (61 sur le rendu de travail : AppAuth 0.11.1, AndroidX, Kotlin, moteur) et les passe à `osv-scanner` : aucun constat ; `gson` 2.8.5 planté : rouge (GHSA-4jrv-ppp4-jm57). Pods iOS (pas de `Podfile.lock` sans CocoaPods ni Xcode) et moteur Flutter : à la charge du projet, MASVS-CODE-3 requalifiée.
- Flutter : 200 tests verts, couverture 98,9 % (métier) et 92,1 % (session), analyse et format propres ; volet hors ligne du test du lot vert.
- Volet réel, passage 11 : arrêté au premier `make check` sur `dart format` (`tool/android_dependencies.dart` vérifié mais non réécrit) ; formaté, 83 fichiers sans changement.
- Volet réel, passage 12 (corrections de la ronde 3) : vert en 7 901 s (21 contrôles), sans déclenchement de la borne ; inventaire natif (AppAuth, moteur) et témoin `gson` 2.8.5 compris.
- Suite complète après corrections de la ronde 3 : 121/121 (1 862 s). Non-régression : premier passage `regression` (`test-build-feature-index-batch` et `test-dev-batch` rouges sur la branche sous charge, hors du delta, verts trois fois sur trois seuls), second passage `BASELINE: ok reason=suite-verte` (branche 121/121).

### Ronde 4 : revues Codex

- Delta `sha256:4eec30d0…`. Revue adverse : `VERDICT: go avec réserves`, deux majeurs (E1 session non liée au fournisseur, E2 aucune place pour le clavier). Complétude : `COMPLETUDE: 4 manques (4 majeurs, 0 mineurs)` (C1 `make dev` sans redirection `adb`, C2 parcours natif sur appareil non prouvé, C3 SEC-6 sans bibliothèques iOS ni moteur, C4 lectures non annulées à la sortie d'un écran). Ronde inscrite `blocked`, 6 défauts ouverts (`ROUND: continue rounds=3 next=4`).

### Ronde 4 : corrections (tests rouges d'abord, consignés)

- E1 : jetons enregistrés avec leur émetteur et leur client ; une session d'un autre fournisseur, ou sans fournisseur (version antérieure), est purgée au démarrage sans aucune requête. Deux tests de `session_test.dart`, rouges sur l'ancien code.
- E2 : `AppPage` réserve la hauteur du clavier ; `note_editor_screen_test.dart::with the keyboard open on a small screen, the form still reaches its buttons` rouge sur l'ancien code.
- C1 : `make dev` sur Android trouve `adb` (`PATH`, SDK ou `ADB=`), exige les deux redirections et s'arrête en le disant sinon ; ancien Makefile sans `adb` : code 0 et application lancée ; nouveau : code 2, non lancée ; trois cas au volet hors ligne.
- C4 : `RequestCancel` (`lib/core/api`) annule les lectures d'un fournisseur détruit ; liste, page suivante et note ; `notes_providers_test.dart::leaving the screen cancels the reads it started (rule tech-flutter.md)` rouge sur l'ancien code.
- Flutter : 204 tests verts, couverture 98,9 % (métier) et 92,5 % (session), analyse et architecture propres ; volet hors ligne du test du lot vert. Volet réel, suite complète et non-régression non rejoués après ces corrections.
- C2 et C3 : non corrigeables sur ce poste. Le parcours natif demande un émulateur Android et un simulateur iOS ; l'inventaire iOS demande Xcode avec CocoaPods ou SwiftPM. Ni Xcode complet, ni SDK Android, ni émulateur ne sont installés (`xcodebuild` : « requires Xcode » ; `flutter doctor` : « Unable to locate Android SDK », « Xcode installation is incomplete », « CocoaPods not installed »), et la consigne du lot interdit d'installer un logiciel système. Lot arrêté `blocked` sur ces outils.

### Reprise après la décision du mainteneur (02/12/2026)

- Révision de l'opérateur du 02/12/2026 (fichier de lot, commit c64baabf) : parcours sur appareil (AUT-5, MNT-3) et analyse des bibliothèques natives iOS (SEC-6) à la charge du projet. Appliquée : README de `apps/mobile` (section « À la charge du projet », FR et EN : outils, quatre étapes du parcours, inventaire `Podfile.lock` ou `Package.resolved`, analyse), `docs/security-baseline.md` (MASVS-AUTH-1 et MASVS-CODE-3 y renvoient), cahier § 10, fiche, table de traçabilité. Transmise à Codex comme exigence du lot dans la revue de complétude.
- Base de la PR : `main` (décision du coordinateur ; lots 01 à 09 fusionnés par la PR #66, v1.28.0). Fusion à blanc de l'index sur `origin/main` (8f272315) : aucun conflit ; le delta ne touche pas `CHANGELOG.md` (rédigé au lot 11).
- Volet réel, passage 13 (corrections de la ronde 4 et révision du 02/12) : vert en 3 844 s (21 contrôles), sans déclenchement de la borne.
- Suite complète avant la ronde 5 : 121/121 (1 555 s). Non-régression contre `origin/aic/core-socles-techniques-09` : `BASELINE: ok reason=suite-verte` (branche 121/121).

### Ronde 5 : revues Codex

- Delta `sha256:92a0dd3e…`. Revue adverse : `VERDICT: go avec réserves`, un majeur (requête renvoyée après son expiration quand le renouvellement finit tard) et un mineur (lecture du profil non annulée). Complétude : `COMPLETUDE: 2 manques (1 majeurs, 1 mineurs)` (C1 SEC-6 : moteur Flutter sans contrôle, hors de l'exemption du mainteneur ; C2 README : contrôle Dart attribué à `make build`). Ronde inscrite `blocked`, 4 défauts ouverts (`ROUND: continue rounds=4 next=5`).

### Ronde 5 : corrections (tests rouges d'abord, consignés)

- Majeur adverse : chaque requête a son état d'expiration ; à l'échéance, son échange est annulé et aucun nouvel envoi n'a lieu, le renouvellement partagé continuant pour les autres. `session_adapter_test.dart::past its time, a request is never sent again, even when the renewal ends later` rouge sur l'ancien code (2 POST au lieu de 1) et `… a request past its time has its exchange cancelled` rouge.
- Mineur adverse : la lecture du profil passe par `RequestCancel` ; `account_providers_test.dart::leaving the profile cancels its read` rouge sur l'ancien code.
- C1 (affirmation inexacte, corrigée en ronde 6 : OSV indexe des avis du SDK par dépôt Git) : aucune base d'avis ne publie aujourd'hui d'avis pour le SDK ou le moteur Flutter (OSV, écosystème Pub, paquet `flutter` : 0 ; base GitHub Advisory : 0 ; avis du dépôt `flutter/flutter` : 0). `make audit` interroge désormais OSV, qui reprend les avis GitHub, sur la version figée par `.fvmrc` et échoue sur tout avis (`tool/flutter_advisories.dart`) ; requête réelle : Flutter 3.50.1 sans avis ; témoins hors ligne (avis nommé et refusé, réponse vide acceptée, réponse illisible refusée). Les artefacts Android du moteur (`io.flutter`) restaient dans l'inventaire de `make build`. MASVS-CODE-3 : seules les bibliothèques natives iOS restent à la charge du projet.
- C2 : README corrigé (`make audit` pour les paquets Dart et les avis du SDK, `make build` pour les bibliothèques Android, les deux dans `make check`).
- Flutter : 207 tests verts, couverture 98,9 % (métier) et 92,5 % (session), analyse et architecture propres ; volet hors ligne du test du lot vert.
- Volet réel, passage 14 (corrections de la ronde 5) : vert en 3 692 s (21 contrôles).
- Suite complète avant la ronde 6 : 121/121 (1 559 s). Non-régression : `BASELINE: ok reason=suite-verte` (branche 121/121).

### Ronde 6 : revues Codex

- Delta `sha256:c50a013a…`. Revue adverse : `VERDICT: go avec réserves`, un majeur (écriture des jetons refusée puis aboutie : suppression sans écrasement ni signalement). Complétude : `COMPLETUDE: 1 manques (1 majeurs, 0 mineurs)` (C1 : la requête Pub ne couvre pas les avis indexés par dépôt Git, CVE-2022-3095 pour `dart-lang/sdk` et `flutter/flutter`). Ronde inscrite `blocked`, 2 défauts ouverts (`ROUND: continue rounds=5 next=6`).
- Correction d'une affirmation de la ronde 5 : « aucune base ne publie d'avis pour Flutter » était faux ; OSV indexe des avis du SDK par dépôt Git (CVE-2022-3095), pas comme paquet Pub.

### Ronde 6 : corrections (tests rouges d'abord, consignés)

- Majeur adverse : `TokenVault` purge l'écriture tardive par la même purge que `erase()` (écrasement de secours, `erasurePending`) ; `token_vault_test.dart::a write that ends too late, then a refused removal: overwritten, told, erased again later` rouge sur l'ancien code (jetons restés).
- C1 : `tool/flutter_advisories.dart` interroge OSV en une requête groupée : paquet Pub `flutter`, étiquettes Git de `flutter/flutter` et `dart-lang/sdk` (Flutter 3.50.1, Dart 3.14.0), révisions du framework, du moteur et de Dart. Requête réelle : aucun avis sur les six ; ancienne version (`--flutter=3.0.0 --dart=2.17.0`) : refusée avec CVE-2022-3095 (témoin du volet réel). Constat : OSV ne remonte rien par étiquette ou révision de `flutter/flutter`, même sur des versions touchées ; les avis du SDK passent par `dart-lang/sdk`.
- Flutter : 208 tests verts, couverture 98,9 % (métier) et 92,6 % (session), analyse propre.
- Volet réel, passage 15 (corrections de la ronde 6) : vert en 3 817 s (21 contrôles), témoin réel CVE-2022-3095 compris.
- Suite complète avant la ronde 7 : 121/121 (1 567 s). Non-régression : `BASELINE: ok reason=suite-verte` (branche 121/121).

### Ronde 7 : revues Codex

- Delta `sha256:cc6db1f6…`. Revue adverse : `VERDICT: go avec réserves`, un majeur (réponse d'OSV mal formée lue comme « aucun avis »). Complétude : `COMPLETUDE: 1 manques (0 majeurs, 1 mineurs)` (C1 : la preuve de modification d'une note citée par MASVS-PRIVACY-4 teste une création). Ronde inscrite `blocked`, 2 défauts ouverts (`ROUND: continue rounds=6 next=7`).

### Ronde 7 : corrections

- Majeur adverse : `advisoriesIn` exige un objet par question, une liste pour `vulns` et un identifiant par avis ; toute autre réponse échoue (« unreadable answer of OSV »). Ancien outil : trois réponses mal formées acceptées (code 0), un avis sans identifiant annoncé « affected by null » ; nouveau : quatre refus ; quatre témoins hors ligne ajoutés.
- Mineur : MASVS-PRIVACY-4 cite aussi `notes_repository_test.dart::creates, reads, updates and deletes a note`, qui modifie une note existante.
- Volet hors ligne du test du lot vert.
- Volet réel, passage 16 (corrections de la ronde 7) : vert en 3 793 s (21 contrôles).
- Suite complète avant la ronde 8 : 121/121 (1 564 s). Non-régression : `BASELINE: ok reason=suite-verte` (branche 121/121).

### Ronde 8 : revues Codex

- Delta `sha256:5164e256…`. Revue adverse : `VERDICT: go`, aucun constat (remarque sans défaut établi : `git diff --cached --check` signale des espaces dans le client généré). Complétude : `COMPLETUDE: 0 manque` ; Codex n'a pas pu rejouer Docker ni les tests Flutter dans son bac à sable (socket Docker et ports refusés) et s'appuie pour ces points sur le journal du passage réel 16. Ronde inscrite `go`, 0 défaut ouvert (`ROUND: deliver`).

### Livraison : arrêt sur l'épuisement des réseaux Docker

- Preuve de revue exportée (`review/2026-12-03-5164e256.md`, liens rendus relatifs) : `REVIEW_EVIDENCE: ok reviewer=codex verdict=go`. Fraîcheur `--staged --strict` verte. Test du lot hors ligne vert.
- Non-régression avant livraison (`--reuse --base=origin/main`, la branche du lot 09 ayant été supprimée après la PR #66) : `BASELINE: preexisting`, seul rouge `test-starter-api-contract` des deux côtés. Branche : coupure réseau de npm (`ECONNRESET`) pendant `make lint`. Base : « all predefined address pools have been fully subnetted ».
- Sonde : la création d'un réseau Docker nommé par le lot échoue de la même façon ; 28 réseaux `proj-*` laissés par `test-starter-api-contract` (défaut connu du lot 04), non supprimés (interdit). Livraison suspendue selon la consigne (arrêt si Docker manque de plage d'adresses) ; rien n'est commité ni poussé.
- Reprise après le nettoyage de Docker par le mainteneur (option A) : non-régression `--reuse --base=origin/main` → `BASELINE: ok reason=suite-verte` (branche 121/121, 1 528 s), sans coupure npm ; le test du contrat d'API laisse de nouveau un réseau `proj-*` (défaut connu du lot 04), non supprimé.
- PR d'aic-dev ouverte vers `main` : https://github.com/qhuy/ai_context/pull/72 (commit 80810f33).

## 2026-12-16 10:45 — DONE

### Evidence
- Build : `bash tests/smoke-test.sh` ✅ (rendus du gabarit)
- Tests : `tests/unit/test-starter-flutter-app.sh`, rejoué par la suite complète exigée avant le commit de clôture
- Revue du delta : `starter-flutter-app/review/2026-12-16-268e75af.md` (codex, go avec réserves ; les deux contrôles que son bac à sable n'a pas pu lancer sont verts hors bac à sable)
- Non-régression : la clôture n'est commitée que sur `BASELINE: ok`

### Résumé livré
- Socle Flutter iOS et Android avec connexion, client Dart généré et écrans d'exemple (PR #72, sur `main`).

### Commit suggéré
docs(core): clôturer la fiche starter-flutter-app

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-starter-flutter-app.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-27 — surface traversée par `core/starter-engine`

- `make remove-example` échouait toujours sur une coupure de ligne refusée par yq. Détail et test : journal de `core/starter-engine`, même date.
- Le scénario complet passait dans GitHub Actions, mais `test-starter-flutter-app.sh` le déclarait en échec : `flutter test` y écrit
  « 🎉 4 tests passed. » au lieu de « +4: All tests passed! ». Les deux formes sont lues, toujours pour exactement quatre essais.

## 2026-12-27 — traversée par `core/starter-engine` : fichiers rendus après un arrêt

- Le conteneur d'outils Flutter transmet l'arrêt à la cible, attend sa fin et rend les fichiers à l'utilisateur du poste.
  Cause et preuves : worklog de `core/starter-engine`, même date.
