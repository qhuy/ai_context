# Worklog — core/noyau-et-modules

## 2026-12-26 — création et livraison

- Demande de Huy du 2026-12-25 : « On peut enchaîner. Autant tout faire pour parfaitionner ai_context ».
- Essai préalable : retirer un module par `copier update` supprime ses fichiers sous Git, y compris depuis une version
  sans la question `modules`. Copier rejoue l'ancien gabarit avec les nouvelles exclusions : chacune teste donc
  `modules is defined`.
- Taille d'un rendu : noyau 92 fichiers et 880 Ko sous `.ai/` ; tout, 193 fichiers et 1 565 Ko.
- Copie d'un projet réel en v2.1.1 : tout garder modifie 14 fichiers et en ajoute 3 ; noyau seul en retire 99. Aucun `.rej`,
  contrôles bloquants de `aic.sh ship` réussis.
- HANDOFF du lot, from_scope: core ; to_scope: workflow (`agent-behavior`, `aic-dev-skill`, `intentional-skills`),
  quality (`review-evidence-gate`, `smoke-test`), product (`readme-positioning`) ; status: accepté (même demande) ;
  pending: essai TFVC réel et session d'agent réelle ; risks: consigne utile sortie de la page.

## 2026-12-26 — relecture par un second agent, défauts corrigés

- Relecture du même fournisseur, dans un contexte neuf, sans preuve déposée : `adverse-review.sh` ne peut pas tourner ici
  (`ADVERSE_REVIEW: fallback reason=erreur-appel`, Claude Code non connecté dans le conteneur, Codex absent).
- `regles` sans `procedures` : lien mort dans `quality.md`, donc `aic.sh ship` en échec. Lien conditionnel ; le test lance
  maintenant `ship` sur chaque installation partielle.
- Procédure TFVC : l'extraction des fichiers supprimés empêchait leur retrait. `--diff-filter=d` ajouté et testé.
- `aic-ship`, `quality-gate` et `feature-done` ignoraient `sans-module` et auraient refusé toute livraison sans relectures.
- `modules --prune` vidait un dossier de skill entier : la liste nomme maintenant chaque fichier, un ajout du projet reste.
- Renvois du noyau vers des fichiers absents (`aic.sh status`, `README_AI_CONTEXT.md`) corrigés.
- Suite complète jouée avant ces corrections : 152 fichiers sur 161 réussis. Les 9 autres supposaient tous les modules, ou
  l'ancienne page ; ils ont été adaptés, puis relancés un par un avec succès.
- Un contrôle a été retiré : `test-task-completion-states.sh` ne cherche plus les trois états de fin de tâche dans
  `.ai/index.md`, parce que la nouvelle page ne les porte pas. Il les vérifie toujours dans `AGENTS.md`, le rappel de tour,
  `QUALITY_GATE.md` et les procédures.

## 2026-12-26 — préparation de la 3.0.0, procédure TFVC corrigée

- Huy demande de sortir la 3.0.0 (« Déploie la v3.0 ») avant les essais bobv2, Windows et agent réel, qui restent à faire.
- Défaut trouvé en répétant la mise à jour vers `main` : la liste à extraire (`git diff HEAD`) ignore les fichiers nouveaux et
  la procédure ne citait pas `tf add`. Fichiers oubliés : 3 depuis la v2.1.1, 11 depuis la v1.19.0. `rsync` manque sous Git Bash.
- Correction : deux listes (modifiés, nouveaux), `tf checkout` ou `tf add` fichier par fichier, copie par `cp`. Le test joue
  le bloc de `docs/upgrading.md` lui-même sur des fichiers en lecture seule et compare fichiers changés et changements en attente.
- Hypothèse non corrigée : Git Bash peut transformer `/recursive` en chemin dans `_vcs.sh` (`tf status /recursive`) et rendre
  une liste vide sans erreur. À vérifier sous Windows ; signalé dans `MIGRATION.md`.

## 2026-12-26 — défauts de la 3.0.0 corrigés après relecture

- Huy demande de corriger les défauts de la 3.0.0 (« L'étiquette 3.0 est en ligne. Corriger ses défauts »), après la
  relecture de la plage v2.0.0 → v3.0.0 par trois agents en contexte neuf.
- **Retrait d'un module, modification du projet perdue.** Cause : `aic.sh modules` affichait
  `copier update --data 'modules=[…]'` sans `--conflict=rej`. Rejoué avec Copier 9.19.2 : une règle ajoutée à
  `.ai/rules/architecture.md` et commitée disparaît, code 0, aucun `.rej`, aucun message. Avec l'option, le `.rej` existe.
  Correction : la commande affichée porte l'option et dit pourquoi ; `docs/upgrading.md` dit que sans elle rien ne reste,
  et qu'un module remis revient tel que livré.
- **Noyau seul renvoyé vers des outils absents.** Le rappel de tour proposait `aic-dev` (module `lots`) à chaque tour ;
  `aic.sh init` et `aic.sh frame` conseillaient les skills du module `procedures` ; `onboard`, `pilot` et `dev-plan`
  renvoyaient à un skill absent. Correction : ces sorties passent par `module_installed`, et les trois commandes sortent en
  2 comme `dev` et `knowledge`. Deux textes du gabarit suivent : `.ai/context-ignore.md` (grille de qualité) et la section
  « Scopes » de `README_AI_CONTEXT.md` (règles par domaine). Avec tous les modules, les sorties sont inchangées.
- **Liste abîmée.** `modules --prune --apply` supprimait `.ai/project/index.md` si une ligne `chemin` le nommait, et
  appelait `tf delete` sur un chemin en `..`. Correction : un chemin absolu, avec `..`, avec `\` ou sous `.ai/project/`
  rend la liste illisible (code 2) avant toute suppression.
- **Semblables cherchés** : `rg` des skills `aic-*` dans les scripts hors modules (restent l'aide statique d'`aic.sh` et des
  commentaires) ; `rg` de `QUALITY_GATE.md` dans les fichiers du noyau du gabarit (seul `context-ignore.md`).
- **Test** : trois étapes ajoutées (8, 9, 10). Rejoué sans les corrections : échec à « le rappel de tour propose aic-dev »,
  puis, avec le seul `modules.sh` d'origine, à « liste abîmée acceptée ». Le retrait puis la remise d'un module, annoncés
  par la fiche mais absents du test, y sont maintenant. Sans l'étiquette `v2.1.1`, le test annonce « PASS partiel ».
- **Reste, non corrigé** : une commande tapée à la main sans `--conflict=rej` perd encore la modification, sans message de
  Copier. Un refus par le gabarit a été étudié et écarté pour l'instant (voir « Décisions » de la fiche). Un fichier du
  noyau nommé dans une liste abîmée n'est pas reconnu. `--prune` supprime toujours un fichier dont la modification est
  déjà enregistrée : c'est le contrat écrit dans l'en-tête du script, la phrase du CHANGELOG 3.0.0 était trop large.
- **Écart tracé** : le commit de ces corrections est poussé sur la branche de travail `claude/blissful-euler-t6160h` à la
  demande du crochet de fin de tour de l'environnement distant, qui exige un dépôt sans changement en attente. Il précède
  l'accord humain et la preuve de relecture de niveau `risky` que demande « Prêt à livrer ». Aucune demande de fusion
  n'est ouverte et rien n'est fusionné : la relecture et l'accord restent dus avant toute fusion.
- **Défaut introduit par la correction, trouvé par la suite complète** (159 verts sur 161) : `test-debate-config` et
  `test-pre-turn-reminder-compact` lancent le rappel sans `_vcs.sh`. `module_installed` y est inconnue, la condition
  valait faux et la ligne `aic-dev` disparaissait. Hypothèse démentie : la fonction n'est pas toujours chargée là où le
  rappel tourne. Correction : sans la fonction, le module vaut installé, comme le veut l'invariant « fichier ou ligne
  manquants : installé » ; même garde dans `aic-init.sh`. Les neuf tests qui utilisent le rappel ou `init` repassent.

## 2026-12-26 — quatre constats de la relecture, corrigés avant livraison

Relecture en contexte neuf de la plage `v3.0.0..addddda` : « go avec réserves », preuve `review/2026-12-26-af41d8b4.md`.

- **`.ai//project/…` contournait le refus** (prouvé : l'ancien filtre l'acceptait). Le filtre refuse `//` partout et
  ignore la casse (`.AI/Project/` désigne le même dossier sur un disque qui ne la distingue pas). Deux chemins ajoutés au
  test.
- **Le guide conseillait encore `/aic-frame` et `/aic-pilot` dans « Premier pas »** : étapes 4 et 6 conditionnées au module
  `procedures`. La promesse était trop large : l'invariant et le journal des versions la ramènent à ce qui est tenu.
- **L'alerte de session longue renvoyait à `.ai/workflows/feature-handoff.md`**, fichier de `procedures` : la parenthèse
  ne sort que si le module est là. Test : alerte déclenchée dans le noyau seul et dans l'installation complète.
- **`docs/upgrading.md`** dit que `onboard`, `pilot` et `dev-plan` refusent sans `procedures`.
- **Semblables, mesurés** dans un projet au noyau seul : chaque chemin de module absent cherché dans tous les fichiers
  livrés. Hors guide et hors liste, 25 renvois dans 13 fichiers : commentaires de scripts, glossaire, gabarit de fiche,
  schéma, messages de `ship` et d'`audit-features`. **Reste, non corrigé** : ils informent sans faire échouer ; l'avertissement
  du guide les couvre. Un contrôle général de ces renvois serait une évolution à part.

## 2026-12-26 — seconde relecture et préparation de la 3.0.1

- Seconde relecture en contexte neuf sur `3f97083` : « go avec réserves », les quatre constats levés, preuve
  `review/2026-12-26-016377e7.md`. Un constat mineur de plus : l'étape 3 du « Premier pas » gardait la phrase sur
  `.ai/rules/<scope>.md` ; elle dépend maintenant du module `regles`, et le test refuse `.ai/rules/` dans cette section.
  Vérifié sur un projet au noyau seul : les sections « Premier pas » et « Scopes » ne citent plus que des fichiers présents,
  et `.ai/project/index.md`, que le projet est invité à créer.
- Version 3.0.1 préparée : `CHANGELOG.md`, `PROJECT_STATE.md`. Pas de section dans `MIGRATION.md` : aucun réglage à changer.

## 2026-12-26 — troisième relecture : arrêter de corriger un renvoi à la fois

- Troisième relecture en contexte neuf sur `c14154a` : « go avec réserves », preuve `review/2026-12-26-034f9790.md`. Deux
  constats mineurs de plus, chacun d'une famille déjà corrigée ailleurs. Troisième correction du même problème : reprise
  du problème de départ par un recensement complet, au lieu d'un constat à la fois.
- **Consignes de changement de modules sans `--conflict=rej`**, cherchées dans le gabarit, `copier.yml`, `docs/` et
  `README.md` : trois, toutes corrigées (`README_AI_CONTEXT.md`, `.ai/OWNERSHIP.md`, en-tête de `.ai/modules.tsv`). Les
  commentaires de `modules.sh` décrivent Copier sans donner de commande : laissés.
- **Messages de Copier** rendus pour le noyau seul : un renvoi à `.ai/rules/<scope>.md` après installation, un à
  `aic-onboard` après mise à jour ; les deux dépendent maintenant de leur module.
- Test : le message d'installation du noyau seul ne cite plus les règles par domaine ; aucune consigne de changement de
  modules sans l'option dans les trois fichiers.
- **Règle d'arrêt** : une relecture de plus porte sur ce contenu. Un constat mineur qu'elle ajouterait est noté ici comme
  reste connu, sans nouvelle correction, pour que la preuve porte sur le contenu livré.

## 2026-12-26 — quatrième relecture, sur le contenu livré

- Quatrième relecture en contexte neuf sur `a5db42a` : « go avec réserves », aucun défaut bloquant, tous les constats
  précédents levés, preuve `review/2026-12-26-509ac959.md`. Relecture « non croisée » : Codex absent de l'environnement.
- **Reste connu, non corrigé (règle d'arrêt)** : aucun test ne protège le message affiché après une mise à jour vers le
  noyau seul (`copier.yml`, ligne `aic-onboard`). Le test des modules joue cette mise à jour sans erreur ; il ne lit pas
  le message. À ajouter dans une prochaine évolution.
- **Suite complète sur le contenu livré** (`a5db42a`, sur une copie munie des étiquettes) : `UNIT_TESTS: ok total=161
  passed=161 failed=0`, 1 745 s ; `tests/smoke-test.sh` : PASS. `test-noyau-et-modules` y joue la mise à jour depuis la
  v2.1.1 et le volet TFVC simulé. Seize tests sautent une partie de leurs étapes faute de Docker ou d'outils absents de
  cette machine. Les commits suivants n'ajoutent que des preuves de relecture et des lignes de journal.

## 2026-12-27 — message de mise à jour protégé par un test

- Reste connu depuis la quatrième relecture : le message affiché après une mise à jour vers le noyau seul n'avait pas de test.
  `test-noyau-et-modules.sh` le lit maintenant : `aic-onboard` y est absent sans le module `procedures`, présent avec.
- Le contrôle général des renvois vers des modules absents reste à faire, à part.

## 2026-12-27 — Windows (core/aic-shell-windows-arguments)

- `modules.sh` retire le retour chariot du libellé d'un module dans une instruction à part, seule forme sûre sous Windows.

## 2026-12-27 — contrôle général des renvois vers des modules absents

- Demande du mainteneur, par une autre relecture : aucun contrôle ne repérait ces renvois (25 dans 13 fichiers à la mesure du
  2026-12-26). `test-noyau-et-modules.sh` cherche maintenant chaque chemin de `.ai/modules.tsv` dans tous les fichiers suivis d'un
  projet au noyau seul.
- **Admis** : une ligne qui nomme le module à installer, un commentaire de script, et une liste de couples « fichier, chemin »
  avec leur raison. Une entrée devenue inutile fait échouer le test. Témoin : un renvoi ajouté au glossaire est vu.
- **Textes corrigés**, selon le module installé : modèle de fiche (6 renvois), glossaire (2), `.ai/OWNERSHIP.md`, commentaire de
  `.ai/config.yml`, messages d'`audit-features.sh` (2). Le schéma des fiches nomme le module (3).
- **Limites** : `README_AI_CONTEXT.md` est admis en entier, son avertissement couvre ses six renvois et le test vérifie qu'il est là.
  Seul le noyau seul est contrôlé, pas chaque installation partielle. Un renvoi sans chemin complet, un nom de skill par exemple,
  n'est pas cherché.

## 2026-12-27 — essai réel signalé en fin de tour

- L'index gagne une ligne : essayer pour de vrai un changement de comportement avant de le dire terminé (412 mots sur 520). `essai.sh` est dans le noyau.

## 2026-12-27 — démarrer et répondre plus court

- (porteur `workflow/agent-behavior`) index : section « Travail important » ajoutée au noyau, sans renvoi vers un module ; AGENTS.md du modèle garde ses balises de module.

## 2026-12-28 — déléguer et livrer plus court

- (porteur `workflow/subagent-contract`) Module `contrats` : nouveau fichier `subagent-lots.md` (modules.tsv, copier.yml). Index : « Livrer » nomme `aic-ship`.

## 2026-12-28 — fiches et règles métier plus courtes

- (porteur `workflow/knowledge-business-rule-links`) Module `inter-depots` : cinq annexes `business-knowledge-*.md` (modules.tsv, copier.yml).
