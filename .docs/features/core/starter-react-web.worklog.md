# Worklog — core/starter-react-web

## 2026-11-26 — Création en phase spec depuis le cahier des charges
- Fiche créée depuis `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md` (§ 10), création confirmée par le mainteneur avec les identifiants, titres, dépendances et périmètres du cahier.
- Scope : core
- Intent initial : Socle React/Next branché sur le back
- Cadrage : `.docs/frames/2026-11-25-socles-techniques-cahier-des-charges.md`
- Phase : spec ; rien d'implémenté.

## 2026-11-26 — Revue Codex des fiches, ronde 1 : constats corrigés
- Constat 1 : décision du coordinateur inscrite : front seul = contrat `apps/api/openapi.yaml` (sans code back) + `packages/api-client` ; contrat, validation mis à jour.

## 2026-11-26 — Revue Codex des fiches, ronde 2 : constats corrigés
- N2 : élément vide supprimé dans la liste des exigences transverses ; liste comparée aux identifiants de « Comportement attendu », cohérente.

## 2026-11-29 10:50 — auto-progress
- Bascule phase : spec → implement (édits réels détectés sur 1 fichier(s))
- Annulable via /aic undo (snapshot dans .ai/.progress-history.jsonl)

## 2026-11-30 — aic-dev (option de chantier autonome) : lot 08, plan
- Branche `aic/core-socles-techniques-08`, sans suivi amont, depuis `origin/aic/core-socles-techniques-07` ; `BASE_SHA=f08e2cf8` ; base de non-régression : `origin/aic/core-socles-techniques-07`.
- Révision de l'opérateur (fichier de lot) : interface `shadcn/ui` officiel (outil `shadcn`, sur Tailwind), version stable courante figée ; règle `tech-react.md`, cahier § 7 et fiche mis à jour dans cette branche.
- conventions= `template/.ai/rules/tech-react.md.jinja`, `template/.ai/rules/stack-auth.md.jinja` (presets que le socle rend exécutables) ; règles du dépôt présentes : `.ai/rules/core.md`, `.ai/rules/utility-reuse.md` (aucun `back.md`, `front.md`, `architecture.md`, `security.md`, `tech-*.md`, `stack-*.md` à la racine `.ai/rules`).
- Surfaces, dans l'ordre :
  1. `tests/unit/test-starter-react-web.sh` écrit d'abord (rouge constaté sur le Makefile provisoire) : volet hors ligne (pile, shadcn, ARC-1, REU-1, SEC-8, MNT-2, MNT-3, MOD-1, D2) puis volet réel (make check d'une paire Go × React neuve, REU-2, témoins, make dev, scénario Playwright contre le back Go et Keycloak, MOD-1 exécutée, remove-example, front seul).
  2. `template/apps/{% if front_tech == 'react' %}web{% endif %}/**` : Next.js App Router en export statique, session web du back (cookie `HttpOnly`, jeton CSRF en mémoire), client `openapi-fetch` sur les types générés, TanStack Query, React Hook Form + Zod, i18next FR/EN, shadcn/ui dans `ui/primitives`, Vitest + Testing Library, Playwright + axe, contrôles `scripts/` (architecture, provenance shadcn, taille du paquet, construction reproductible, retrait de l'exemple).
  3. Client généré partagé : `template/packages/api-client/*` rendu aussi pour `front_tech=react` (noms conditionnels élargis).
  4. Partagés : `template/.ai/rules/tech-react.md.jinja` (shadcn imposé, structure exacte), `template/docs/design-system-registry.md.jinja`, `template/docs/security-baseline.md.jinja` (lignes web de `apps/web`), `template/docs/starter.md.jinja`, `template/.github/workflows/app-ci.yml`, `template/.github/dependabot.yml`, `.github/workflows/starters-matrix.yml` (job `react-web`), `tests/unit/test-starter-engine.sh` (fichiers attendus du front React).
  5. Cahier § 7 (ligne React/Next) et fiche : révision de l'opérateur, décisions, traçabilité.
- Contrats : consomme `apps/api/openapi.yaml` sans le modifier ; routes `/auth/*`, `/v1/me`, `/v1/notes*` ; aucune modification du back Go ni de la suite de conformité.
- Checks : `make check` sur rendu neuf (paire Go × React et front seul), `bash tests/run-unit-tests.sh`, quality gate, `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-07`, revues Codex (adverse + complétude).

## 2026-11-30 — Implémentation (tests d'abord)

- Rouge initial constaté : `bash tests/unit/test-starter-react-web.sh` → `✗ Pile : apps/web/package.json absent, le socle React n'est pas livré` (rc=1), sortie gardée hors dépôt (`derived-tests-red.txt` du dossier temporaire du lot).
- Socle construit dans une paire Go × React rendue hors dépôt, puis copié dans `template/apps/{% if front_tech == 'react' %}web{% endif %}` (90 fichiers, dont `README.md.jinja`) ; configuration de départ prise de `create-next-app` 16.4.6 et de `shadcn init -t next -b radix -p nova` (outil 4.23.1), pas inventée.
- Repris du socle Expo (lot 06) puis adaptés au DOM et à Vitest : session web (`lib/auth/session.ts` et ses 826 lignes de tests), client HTTP unique, cache par session, faux back, traduction, contrôle d'architecture, retrait de l'exemple, scénario Playwright.
- Écrits pour ce lot : routes App Router (`app/providers.tsx` point d'entrée unique, zones `(auth)` et `(app)`), composants shadcn/ui et leur provenance (`scripts/check-shadcn.mjs`, `scripts/shadcn.json`), liste virtualisée, politique de sécurité du contenu par page (`scripts/csp.mjs`), double construction comparée (`scripts/build.mjs`), taille et découpage par écran (`scripts/bundle-size.mjs`), `Makefile`, README FR et EN.

### Défauts trouvés pendant le lot (test rouge avant chaque correction)

- `check-shadcn.mjs --record` (rouge : `ENOENT …/alert.tsx`) : le dossier temporaire de l'outil était supprimé avant la lecture ; lecture faite avant le nettoyage.
- `npm ci` du `Makefile` (rouge : `lock file's ajv@6.15.0 does not satisfy ajv@8.20.0`) : verrouillage désaligné de `package.json` ; régénéré, puis `check-shadcn --upstream` vérifié sans effet sur lui (`cmp` identique, `npm ci` vert).
- ESLint (rouge : `react-hooks/incompatible-library` sur `useVirtualizer`) : le React Compiler n'est pas activé ; neutralisation locale avec sa raison écrite.
- Scénario Playwright, axe (rouge : `color-contrast: .bg-destructive\/10`) : jeton `--destructive` clair assombri (`oklch(0.505 0.213 27.518)`).
- Scénario Playwright, axe (rouge : contrastes des liens juste après un changement de thème) : les boutons shadcn ont une transition de couleur ; le contrôle attend la fin des animations avant de mesurer.
- Tests de composants convertis de React Native (rouge : `never deletes the account of the next user (G1)`, arbre vide) : `fireEvent.click` est synchrone là où `await fireEvent.press` laissait la suppression démarrer ; aide `press()` qui attend la fin du traitement, comme un vrai clic.
- Liste virtualisée sous jsdom (rouge : `Unable to find … Note 1`) : jsdom ne calcule pas de mise en page ; hauteurs des lignes et de la zone qui défile simulées dans `lib/testing/setup.ts`.
- Volet réel, `make check` (rouge : `[warn] README.md`, Prettier) : tableaux du README rendus non alignés ; tableaux reportés dans leur forme Prettier, vérifiés en FR et EN avec un nom de projet accentué.
- Volet réel, fin de `CTR-5` (rouge : `pids: bad array subscript`, puis `rc=0`) : `${pids[-1]}` n'existe pas dans le bash 3.2 de macOS, et le piège de nettoyage rendait 0 après l'erreur, faisant passer un arrêt pour un succès. Corrigé : identifiant du back gardé à part ; le nettoyage garde le code de sortie et toute fin non prévue vaut échec (drapeau posé seulement par les fins prévues) ; vérifié sur un script témoin (`bad array subscript` → code 1). Un passage précédent s'était aussi arrêté sur une erreur de syntaxe parce que le script avait été modifié pendant son exécution ; il n'est plus modifié pendant un passage.
- Nettoyage du test du lot : la version héritée du lot 06 supprimait conteneurs, volumes et images, ce que la consigne du chantier interdit ; elle arrête désormais seulement ce que le test démarre.

### Table de traçabilité (exigences du lot)

Sauf mention contraire, les chemins sont relatifs à `apps/web` et les sections sont celles de `tests/unit/test-starter-react-web.sh` (« test du lot »).

| Exigence | Preuve |
|---|---|
| Pile (§ 7) | test du lot « Pile (§ 7), MNT-2 » (bibliothèques, App Router en export statique) ; volet réel « QLT-1 » |
| Révision de l'opérateur (shadcn/ui officiel sur Tailwind) | test du lot « Révision de l'opérateur » : huit composants, `components.json` vers `ui/primitives` et `theme/global.css`, style Radix, aucun élément HTML concurrent, Radix hors `ui/primitives` refusé, règle qui l'impose ; `scripts/check-shadcn.mjs` dans `make lint` ; témoins « composant modifié » et « ajout d'un composant » |
| Contenu minimal (§ 7), ARC-1 | test du lot « Contenu minimal (§ 7), ARC-1, ARC-4 » (rendu identique au socle, dossiers de `lib/` et `ui/` égaux à la règle) |
| ARC-2 | `scripts/check-architecture.mjs` (`make lint`) ; sept témoins de frontière du volet réel |
| ARC-3 | `app/providers.tsx` point d'entrée unique ; `check-architecture.mjs` (constructeurs hors du point d'entrée, `let` de module, mutation d'une valeur de module, `globalThis`) ; cinq témoins |
| ARC-4 | `features/notes/**/*.test.ts(x)` ; README « Ajouter une feature » |
| AUT-6 | `lib/auth/session.test.ts` (cookie, aucun stockage, CSRF, onglets, suppression) ; `check-architecture.mjs` (`localStorage`, `document.cookie`) ; `e2e/web.spec.ts` (cookie `__Host-session` `HttpOnly; Secure; SameSite`, aucun jeton dans le navigateur, CSRF sur toute requête modifiante, connexion et déconnexion complètes contre le back Go) ; conformité web du lot 2 rejouée par `make check` de la paire |
| SEC-5 | volet réel : gitleaks vert sur le rendu, secret planté détecté |
| SEC-6 | `make audit` (`npm audit`, application et client) ; témoin `minimist` 1.2.5 |
| SEC-8 | `docs/security-baseline.md` (23 exigences ASVS du navigateur et de l'application) ; test du lot « SEC-8 » (chaque preuve existe, FR et EN, preuve nue refusée, aucun contrôle mobile) ; relecture par Codex demandée en complétude |
| MOD-1 | README « Ajouter une feature » ; volet réel « MOD-1 » (feature `tasks` copiée, lint et tests verts) ; exécution par Codex demandée en complétude |
| REU-1 | test du lot « REU-1 » (chaque composant de `ui/common`, `ui/partials` et `ui/primitives` au registre) |
| REU-2 | `packages/api-client` `check` ; volet réel : `gen-client` sans différence (paire et front seul) |
| MNT-1 | `make lint` (tsc strict, ESLint `--max-warnings 0`, Prettier) ; témoins typage, `no-console`, `no-eval`, `no-new-func`, `jsx-a11y/alt-text`, format |
| MNT-2 | test du lot « Pile (§ 7), MNT-2 » (versions exactes, verrouillages alignés, image Node par empreinte, Dependabot) ; `make build` construit deux fois depuis zéro et compare tous les octets ; témoins : un octet modifié, identifiant de construction variable |
| MNT-3 | test du lot « MNT-3, MOD-1 » (six sections FR et EN, variables, versions exactes) ; relecture par Codex demandée en complétude |
| PRF-4 | `check-architecture.mjs` (liste non virtualisée, `<img>`, image sans dimensions, toutes les icônes) ; `NoteList.test.tsx` (virtualisation) ; `scripts/bundle-size.mjs` : référence `scripts/bundle-reference.json`, échec au-delà de +20 %, chaque écran avec son propre code ; témoins taille et écran regroupé |
| Configuration de construction (§ 7) | `make build` (deux constructions, même empreinte) ; `PUBLIC_BASE_URL` documentée dans `.env.example` et le README ; `lib/config/config.test.ts` |
| UX-1 | tests de `NoteList`, `NoteEditor`, `SignInView`, `ProfileView` (états, deux thèmes, deux langues) ; `lib/i18n/i18n.test.ts` ; `theme/theme.test.ts` ; témoins texte en dur, couleur en dur, couleur de palette, clé concaténée |
| UX-2 | `e2e/web.spec.ts` (axe WCAG 2.2 AA en clair et sombre, cibles de 44 × 44 sur cinq formats, parcours au clavier seul) ; tests de composants (libellés, rôles, `aria-*`) ; `jsx-a11y` et son témoin |
| PRV-1 | `ProfileView.test.tsx` (`DELETE /v1/me`, purge, requêtes retenues) ; `no-console` ; volet réel : journaux du scénario sans jeton ni donnée personnelle, compte supprimé non recréé en base |
| QLT-1 | volet réel « QLT-1 » (`make check` de la paire neuve : lint, test, contrat, build, audit, conformité) |
| QLT-2 | `vitest.config.mts` : 80 % des lignes du total, de `features/**` et de `lib/auth/**` ; témoins 101 %, logique non couverte dans `lib/auth` et dans `features` |
| QLT-3 | section « Défauts trouvés pendant le lot » ci-dessus ; rondes Codex ci-dessous |
| CTR-5 | volet réel « CTR-5 » : scénario web contre le back Go et Keycloak ; job `react-web` de `.github/workflows/starters-matrix.yml` |
| Front seul | volet réel « Front seul » : contrat et client présents sans back, `gen-client` sans différence, `make check` vert avant et après `remove-example` |
| remove-example | test du lot « tout ou rien » ; volet réel « remove-example sur une paire neuve » (profil `core`, référentiel ajusté) |

## 2026-11-30 — Vérifications avant la première ronde de Codex

- Volet réel complet de `test-starter-react-web.sh` : vert (`✅ PASS (volet réel compris)`, environ 7 minutes, cibles du front dans l'image Node 26 car le Node 25 du poste n'est pas pris en charge), après les passages rouges consignés plus haut.
- Suite complète `bash tests/run-unit-tests.sh` : 117 sur 119 ; `test-starter-engine` rouge (scénario s3c, corrigé ci-dessus, vert seul ensuite) et `test-starter-go-api` rouge (clone local de copier : `fatal: failed to copy file to …/copier._vcs.clone.*/.git/objects/…: No such file or directory`), vert seul.
- Non-régression `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-07` : `BASELINE: regression` (base verte, branche rouge sur `test-starter-go-api`, même symptôme). Suite rejouée : `test-starter-go-api` de nouveau rouge sur le même clone ; dans un passage des seuls tests de socle, c'est `test-starter-dotnet-api` qui échoue au même endroit et `test-starter-go-api` passe ; `test-starter-expo-app` (liste des tests instables) a échoué une fois au même endroit. Chaque test passe seul. **Cause non établie** : copier n'efface que ses propres dossiers, le dépôt de gabarit des tests reste sous le seuil de `git gc --auto` (770 objets) ; hypothèse : instabilité du clone local de copier sous forte charge parallèle. À rejouer avec un parallélisme réduit.
- Quality gate phase 1 verte ; fraîcheur du worktree verte après une ligne au worklog de `core/starter-engine`.

## 2026-11-30 — Ronde 1 de Codex (delta `sha256:8fab4d70…`)

- Revue adverse `risky` croisée (`codex:gpt-6-astra:high`, `reviewer=codex`, `crossed=yes`, intégrité intacte) : `VERDICT: go avec réserves`, trois constats classés majeurs par Codex : A1 le rafraîchissement d'une note efface la saisie ; A2 la construction en conteneur ignore `PUBLIC_BASE_URL` de l'environnement ; A3 la prévisualisation en conteneur n'est pas joignable depuis le poste.
- Complétude (cahier sans les paragraphes du 27/11, table de traçabilité, rendu neuf, journal du volet réel) : `COMPLETUDE: 11 manques (5 majeurs, 6 mineurs)`. C1 (majeur) = A1 ; C2 (majeur) = A2 ; C3 (majeur) V2.1.1 attribuée à une preuve qui ne la prouve pas ; C4 (majeur) contrôle d'architecture contourné par `@/…/../` et par un constructeur renommé ; C5 (majeur) résultats de la suite et de la non-régression non consignés ; C6 (mineur) prévisualisation (reconstruit, = A3) ; C7 (mineur) une page suivante en échec efface la liste ; C8 (mineur) une panne de lecture de session présentée comme une déconnexion ; C9 (mineur) deux thèmes non prouvés sur la connexion et les formulaires ; C10 (mineur) textes d'une feature ajoutée non contrôlés, MOD-1 du test trop court ; C11 (mineur) Core Web Vitals : règle et fiche contradictoires. Codex a exécuté MOD-1 (`bookmarks`, 229 tests verts) et relu le README.
- Défauts distincts ouverts : 11 (`aic.sh dev round --verdict=blocked --open=11` → `continue` ; verdict `blocked` passé à l'outil parce que des constats majeurs sont ouverts).

Corrections de la ronde 1, test rouge constaté avant chacune :
- C1/A1 : `NoteEditor.test.tsx::keeps the draft when the note changes elsewhere, says so, and loads the new version on request (R1-1)` rouge, puis vert ; le formulaire suit la version de départ, une version plus récente est annoncée et chargée sur demande.
- C2/A2 : `make -n … NODE_IN_DOCKER=1` sans `-e PUBLIC_BASE_URL` (rouge) ; le conteneur reçoit `PUBLIC_BASE_URL` et `WEB_APP_URL` ; construction réelle en conteneur avec `https://api.production.example` : adresse présente dans le code et la CSP. Test du lot : contrôle hors ligne et construction réelle.
- C6/A3 : `make preview` ne reconstruit plus et écoute sur `0.0.0.0` dans le conteneur ; essai réel : 200 sur `/sign-in/`, 404 sur une adresse inconnue. Test du lot : prévisualisation en conteneur joignable.
- C3 : ligne V2.1.1 passée « à la charge du projet » (politique du fournisseur d'identité). La même attribution existe dans les lignes web du socle Expo : signalée, non modifiée.
- C4 : quatre contournements verts au contrôle (rouge constaté) ; chemins `@/` normalisés, constructeur importé, réexporté ou atteint par espace de noms refusé hors de son module et du point d'entrée ; trois témoins ajoutés au test du lot.
- C5 : résultats consignés ci-dessus et à chaque ronde.
- C7 : `NoteList.test.tsx::keeps the notes already loaded when the next page fails, and retries that page (R1-7)` rouge, puis vert.
- C8 : `session.test.ts` (R1-8) rouge : statut `unavailable`, nouvel essai par `restore()` ; écran `SessionUnavailable` et son test ; scénario Playwright : `/auth/session` en 503 puis nouvel essai.
- C9 : scénario Playwright : connexion, formulaire vide et formulaire en erreur contrôlés par axe en clair et en sombre.
- C10 : `i18n.test.ts` trouve les textes de chaque feature (une feature copiée à qui manque un texte français est rouge) ; MOD-1 du test du lot : liste, création, édition, contrôle des textes et construction.
- C11 : règle `tech-react.md` : suivi des Core Web Vitals en production à la charge du projet, taille du paquet contrôlée par le socle.

## 2026-11-30 — Vérifications de la ronde 1 corrigée

- Volet réel complet : un passage rouge sur `govulncheck` du back Go (`lookup vuln.go.dev: no such host`, panne DNS passagère ; adresse joignable ensuite, code 200), puis vert (`✅ PASS (volet réel compris)`), nouvelles preuves comprises (construction en conteneur avec l'adresse de l'environnement, prévisualisation, MOD-1 étendue, session indisponible, deux thèmes).
- Instabilité des clones de copier : suite complète rejouée avec `--jobs=8` et `TMPDIR` dans le dossier temporaire de l'agent : trois rouges, tous sur un clone local de copier (`test-starter-dotnet-api`, `test-starter-go-api`, `test-starter-react-web` D2). Les six tests de socle lancés ensemble (16 tâches) avec le dossier temporaire du système : tous verts. **Cause rattachée au choix de `TMPDIR`** (dossier temporaire propre à l'agent), pas au delta ; mécanisme exact non établi. Les suites suivantes tournent avec le dossier temporaire du système, comme en CI.
- Non-régression sur le delta soumis en ronde 2 (dossier temporaire du système) : `BASELINE: ok reason=suite-verte` (119 tests sur 119).

## 2026-11-30 — Ronde 2 de Codex (delta `sha256:5fb94869…`)

- Revue adverse `risky` croisée (`codex:gpt-6-astra:high`, `reviewer=codex`, `crossed=yes`, intégrité intacte), avec la revue de la ronde 1 : `VERDICT: go avec réserves`. P1 (majeur, non levé) un rafraîchissement **en échec** démonte encore le formulaire et perd le brouillon ; P2 et P3 levés ; N1 (mineur, nouveau) la référence du support manque sur une suppression de compte refusée.
- Complétude : `COMPLETUDE: 6 manques (3 majeurs, 3 mineurs)`. Six manques de la ronde 1 levés (C2, C3, C6, C7, C10, C11) ; ouverts : C1 (majeur) = P1 ; C4 (majeur) accès par crochets à un constructeur non détecté ; C5 (majeur) suite complète verte non fournie à la date de la revue ; C8 (mineur) réponse de session mal formée prise pour une déconnexion ; C9 (mineur) écran d'édition contrôlé en clair seulement ; N1c (mineur, nouveau) la détection du Node local accepte 22.22.0 et 22.22.1, refusés par `engines.node`. Codex a refait MOD-1 (`bookmarks`, 241 tests verts) et relu le README.
- Défauts distincts ouverts : 7 (`aic.sh dev round --verdict=blocked --open=7` → `continue`).

Corrections de la ronde 2, test rouge constaté avant chacune :
- C1/P1 : `NoteEditor.test.tsx::keeps the draft when a refresh of the note fails, and through the new attempt (R2-1)` rouge, puis vert : une fois la note affichée, un rafraîchissement en échec s'affiche au-dessus du formulaire, avec un nouvel essai, et le brouillon reste.
- N1 : `ProfileView.test.tsx::gives the support reference of a refused deletion (R2-2)` rouge, puis vert.
- C4 : trois accès indirects (crochets, déstructuration, espace de noms passé par une variable) verts au contrôle (rouge constaté) ; import de tout un module qui définit un constructeur, `export *`, accès par crochets et déstructuration refusés hors de son module et du point d'entrée ; deux témoins ajoutés au test du lot.
- C5 : suite complète verte sur le delta de la ronde 2 (ligne ci-dessus), rejouée sur le delta de la ronde 3.
- C8 : `session.test.ts::is unavailable, not signed out, when the session answer is %s (R2-4)` rouge, puis vert : seule une réponse conforme au contrat dit connecté ou déconnecté.
- C9 : scénario Playwright : écran d'édition contrôlé en clair et en sombre.
- N1c : `scripts/node-supported.test.ts` rouge (22.22.0 et 22.22.1 acceptés), puis vert : le `Makefile` applique la plage exacte de `engines.node` (`scripts/node-supported.mjs`) ; README aligné (22.22.2).

## 2026-11-30 — Vérifications de la ronde 2 corrigée

- Volet réel complet : vert (`✅ PASS (volet réel compris)`), nouvelles preuves comprises (accès indirects aux constructeurs refusés, session mal formée, édition dans les deux thèmes).
- Suite complète avec le dossier temporaire du système, en même temps que le volet réel : 116 sur 119 (`test-debate-config` et `test-dev-batch`, de la liste des tests instables, et `test-cycle-detection-diamond`), `BASELINE: preexisting` (base rouge sur `test-cycle-detection-diamond`) ; les trois tests sont verts seuls.
- Suite complète rejouée seule : 117 sur 119 (`test-starter-expo-app` D2 et `test-tech-stack-presets`, sur un rendu ou une mise à jour par copier) ; `BASELINE: preexisting`, la base étant rouge sur `test-starter-dotnet-api` au même clone de copier. **Correction** de l'entrée précédente : l'hypothèse « dossier temporaire de l'agent » est fausse, l'échec du clone de copier se produit aussi avec le dossier du système et sur la base ; c'est une instabilité héritée, cause non établie. Une suite complète a été entièrement verte sur le delta de la ronde 2 (`BASELINE: ok`).
- `test-tech-stack-presets` et `test-starter-expo-app` relancés seuls : verts.

## 2026-11-30 — Ronde 3 de Codex (delta `sha256:d6a0f1da…`)

- Revue adverse `risky` croisée (`codex:gpt-6-astra:high`, `reviewer=codex`, `crossed=yes`) : `VERDICT: go avec réserves`, P1 à P4 levés, N1 (mineur, nouveau) un rafraîchissement en échec de la liste est caché et retire l'action de création. **`integrite=modifiee`** : une ligne ajoutée par l'auteur au worklog (hors empreinte) pendant la revue ; empreinte du delta inchangée, mais cette revue n'est pas retenue comme preuve.
- Complétude : `COMPLETUDE: 3 manques (2 majeurs, 1 mineur)`. Levés : C1, C8, C9, N1c. Ouverts : C4 (majeur) le contrôle suit des noms, pas l'identité des constructeurs (réexportation renommée depuis `lib/auth`, `QueryClient` importé sous alias) ; C5 (majeur) pas de suite complète verte sur la révision soumise (116 et 117 sur 119, rouges hérités) ; N1 (mineur) = N1 adverse. MOD-1 refaite par Codex (`bookmarks`, 261 tests verts), README relu.
- Défauts distincts ouverts : 3 (`aic.sh dev round --verdict=blocked --open=3` → `continue`).

Corrections de la ronde 3, test rouge constaté avant chacune :
- C4 : réexportation renommée de `createSession` depuis `lib/auth` et `QueryClient` importé sous alias verts au contrôle (rouge constaté) ; `scripts/check-architecture.mjs` suit désormais l'identité des constructeurs par le vérificateur TypeScript (alias et réexportations résolus jusqu'à leur déclaration) : `createSession`, `createApiClient`, `createI18n` seulement dans leur module et `app/providers.tsx`, `new QueryClient` seulement dans `lib/api/SessionCache.tsx` ; deux témoins ajoutés au test du lot.
- N1 : `NoteList.test.tsx::keeps the notes and the create action when a refresh fails, says so, and retries (R3-1)` rouge, puis vert.
- C5 : suite complète rejouée sur le delta de la ronde 4 (ci-dessous).

## 2026-11-30 — Arrêt : Docker sans plage d'adresses réseau

- Volet réel sur le delta de la ronde 4 : vert jusqu'à MOD-1 compris, puis `remove-example sur une paire neuve` rouge : `failed to create network aic-react-pair2-…_default: … all predefined address pools have been fully subnetted`.
- Cause : 28 réseaux `proj-<somme>_default` restent sur le poste ; ils viennent de `tests/unit/test-starter-api-contract.sh` (lot 04), dont `make -C "$proj" check` démarre PostgreSQL par Compose alors que son nettoyage n'arrête les services que pour `live_project` ; chaque passage de la suite complète, dans chaque copie de travail du chantier, en laisse un. Le test du lot 08 arrête les siens (aucun réseau `aic-react-*` restant).
- Consigne du chantier : ne supprimer aucun réseau Docker, s'arrêter et le signaler. Lot arrêté (`aic.sh dev round --blocked`), rien n'est commité ni poussé.
- Suite complète sur le même delta : 118 sur 119 (`test-starter-dotnet-api`, clone de copier, instabilité héritée), `BASELINE: preexisting` (base rouge sur `test-starter-api-contract`).

## 2026-12-01 — Reprise après libération de Docker

- Le coordinateur a supprimé, avec l'accord de l'utilisateur, les conteneurs et réseaux `proj-*` laissés par `test-starter-api-contract` ; le lot reprend sur le même delta (`sha256:d6a0f1da…`, corrections de la ronde 3 comprises).
- Volet réel complet de `test-starter-react-web.sh` sur ce delta : vert (`✅ PASS (volet réel compris)`).
- Suite complète par `check-baseline-regression.sh --base=origin/aic/core-socles-techniques-07` (dossier temporaire du système) : `BASELINE: ok reason=suite-verte`, 119 tests sur 119.
- Après cette suite, un réseau `proj-…_default` et un conteneur PostgreSQL sont de nouveau présents : fuite de `test-starter-api-contract` (lot 04), non supprimée par le lot, signalée.

## 2026-12-01 — Ronde 4 de Codex (delta `sha256:8fd2ff64…`)

- Revue adverse `risky` croisée (`codex:gpt-6-astra:high`, `reviewer=codex`, `crossed=yes`, intégrité intacte), avec la revue de la ronde 3 : `VERDICT: go avec réserves`. P1 à P5 levés ; N2 (majeur, nouveau) `new cache.QueryClient()` par un espace de noms échappe au contrôle du point d'entrée ; N1 (mineur) une liste **vide** cache encore l'échec de son rafraîchissement.
- Complétude (avec le résultat de la suite complète) : `COMPLETUDE: 2 manques (1 majeurs, 1 mineurs)`. C5 levé (suite 119 sur 119) ; C4 (majeur) = N2 ; N1 (mineur) = N1 adverse. MOD-1 refaite par Codex (`bookmarks`, 263 tests verts), README relu, `check-shadcn.mjs --upstream` confirmé.
- Défauts distincts ouverts : 2 (`aic.sh dev round --verdict=blocked --open=2`).

Corrections de la ronde 4, test rouge constaté avant chacune :
- N2/C4 : `new Query.QueryClient()` et `new Query['QueryClient']()` verts au contrôle (rouge constaté) ; le contrôle d'architecture demande désormais au vérificateur TypeScript ce que chaque appel et chaque `new` exécutent (signature résolue, classe de l'objet construit), quelle que soit la forme de l'expression (espace de noms, crochets, variable) ; témoin « espace de noms » ajouté au test du lot.
- N1 : `NoteList.test.tsx::says that the refresh of an empty list failed, and retries (R4-1)` rouge, puis vert : l'échec de rafraîchissement s'affiche au-dessus du contenu, liste vide comprise.
- Vérifications après les corrections de la ronde 4 : volet réel complet vert (`✅ PASS (volet réel compris)`) ; suite complète `BASELINE: ok reason=suite-verte` (119 sur 119).

## 2026-12-01 — Ronde 5 de Codex (delta `sha256:babd23c2…`)

- Revue adverse `risky` croisée (`codex:gpt-6-astra:high`, `reviewer=codex`, `crossed=yes`, intégrité intacte), avec la revue de la ronde 4 : `VERDICT: go avec réserves`. Les sept constats précédents levés ; N1 (mineur) une déconnexion refusée par le back perd la référence du support.
- Complétude : `COMPLETUDE: 1 manques (0 majeurs, 1 mineurs)`. C4 et N1 de la ronde 4 levés ; nouveau (mineur) : `check-shadcn.mjs --add` ne garde pas les composants dont dépend le composant ajouté (`command` → `dialog`, `input-group`), `make lint` rouge ensuite. MOD-1 refaite par Codex (`bookmarks`), README relu.
- Défauts distincts ouverts : 2 mineurs (`aic.sh dev round --verdict="go avec réserves" --open=2` → `deliver`). Condition de livraison fixée par le mainteneur remplie sur cette ronde et ce delta : revue adverse sans constat bloquant ni majeur, complétude sans manque majeur ; gravités de Codex, non reclassées.

## 2026-12-01 — Non-régression avant livraison : cause des clones instables établie

- Première suite complète sur le delta de la ronde 5 : `BASELINE: regression`, `test-tech-stack-presets` rouge (seconde mise à jour par copier échouée) ; vert seul. Les deux tests qui échouent ainsi sont hors du périmètre du lot.
- **Cause établie** (reproduction hors des tests) : un dépôt cloné depuis ce worktree hérite d'environ 1 150 objets git non empaquetés (le stock d'objets est partagé avec le dépôt principal). Juste après `git add` puis `git commit`, git 2.54 lance en arrière-plan sa maintenance automatique, qui empaquette ces objets ; le `git clone` local que copier fait aussitôt copie les objets un par un et échoue (`failed to copy file … No such file or directory`). Avant : 1 155 objets non empaquetés ; après : 0 objet et 5 paquets.
- Contre-épreuve : avec la maintenance automatique coupée par variables d'environnement (`GIT_CONFIG_COUNT=2`, `maintenance.auto=false`, `gc.auto=0`), trois reproductions de trois clones chacune réussissent toutes.
- Suite complète rejouée avec ces seules variables d'environnement (aucun test, aucun script ni réglage du dépôt modifié) : `UNIT_TESTS: ok total=119 passed=119`, `BASELINE: ok reason=suite-verte`.
- Après cette suite, 7 réseaux `proj-*_default` et 7 conteneurs PostgreSQL laissés par `test-starter-api-contract` (lot 04) sont présents ; le lot ne les supprime pas et les signale.

## 2026-12-01 — aic-dev : PR ouverte

- Étape 7 d'aic-dev, niveau `risky` (raisons : workflows `.github/workflows/starters-matrix.yml` et `template/.github/workflows/app-ci.yml`, code d'authentification de `apps/web/lib/auth`, et autres) ; revue adverse croisée Codex, cinq rondes ; complétude Codex à chaque ronde.
- Preuve : `.docs/features/core/starter-react-web/review/2026-12-01-babd23c2.md` (revue Codex réelle de la ronde 5, verdict inchangé ; seuls les chemins absolus du poste ont été rendus relatifs à la racine du dépôt).
- Volet réel complet et suite complète (119 sur 119, `BASELINE: ok`, maintenance automatique de git coupée par variables d'environnement) verts sur le delta livré.
- Commit `dab2c9ad` sur `aic/core-socles-techniques-08`, poussé ; PR vers `claude/exciting-mayer-rfk4er` : https://github.com/qhuy/ai_context/pull/58 (jamais de fusion par l'agent).

### À vérifier avant merge

- [ ] Déconnexion refusée par le back (`/auth/logout` en 503 avec `X-Request-Id`) : la référence du support n'est pas affichée (mineur, Codex ronde 5, revue adverse).
- [ ] `node scripts/check-shadcn.mjs --add <nom>` ne garde pas les composants shadcn dont dépend le composant ajouté (exemple : `command`) ; ajouter ces composants à la main, ou corriger le script (mineur, Codex ronde 5, complétude).
- [ ] Instabilité héritée : un clone local de copier échoue parfois juste après un commit, parce que la maintenance automatique de git empaquette en arrière-plan les objets que le clone copie (base comprise) ; la suite verte a tourné avec `maintenance.auto=false` et `gc.auto=0` en variables d'environnement. Et `tests/unit/test-starter-api-contract.sh` laisse un réseau Compose `proj-*` et un conteneur PostgreSQL à chaque passage.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-starter-react-web.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-26 — test adapté

- `test-starter-react-web.sh` rend le module `regles`, qui porte le mode de rendu dans `front.md` (`core/noyau-et-modules`). Le socle ne change pas.

## 2026-12-27 — surface traversée par `core/starter-engine`

- `make remove-example` échouait toujours sur une coupure de ligne refusée par yq. Détail et test : journal de `core/starter-engine`, même date.

## 2026-12-27 — Playwright 1.60.0 et fichiers rendus par le conteneur Node

- `npx playwright install chromium` ne se terminait jamais avec Node 26.13.1, la version fixée par le socle : le contrôle GitHub
  restait bloqué à cette étape. Reproduit avec un miroir local : Playwright 1.59.1 et Node 26 se figent à l'extraction ; Node 22, ou
  Playwright 1.60.0 avec Node 26, extraient le navigateur. Version relevée à 1.60.0, verrou régénéré ; `make lint test` vert.
- Le conteneur Node rend ses fichiers à l'utilisateur du poste, même après un arrêt (`core/starter-engine`, même date).

## 2026-12-27 — serveur de développement resté ouvert dans le volet réel

- Premier passage complet sous Linux : le scénario web échouait, « port 3000 already used ». Le test arrête `make dev` par le
  processus qui écoute sur le port ; `lsof` 4.95 ne voit pas un processus dont le nom contient une parenthèse, ce qui est le cas de
  `next-server (v16)`. Reproduit ici. Le test interroge aussi `ss` ; rejoué, le port est libéré.
