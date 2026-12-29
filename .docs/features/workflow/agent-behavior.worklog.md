# Worklog — workflow/agent-behavior

## 2026-05-03 — création

- Feature créée pour tracer la couche comportementale agent.
- Scope : workflow.
- Intent initial : améliorer la posture, l'initiative, le style de réponse et le diagnostic sans gonfler les shims ni le reminder.

## 2026-05-04 — freshness
- Impact indirect : les nouveaux wrappers Codex restent on-demand et ne changent pas le Pack A.
- Validation associée : check-shims et smoke-test complet PASS.
## 2026-05-05 — freshness
- Impact transversal : l'index principal ajoute le chargement optionnel `.ai/project/index.md` sans élargir Pack A.
- Validation associée : `check-shims.sh` PASS.

## 2026-05-06 — freshness
- Impact indirect : le nouveau skill documente les fiches feature sans modifier la posture agent ni le Pack A.
- `legacy` y est traité comme scope custom seulement si le repo l'active.
- Validation associée : `check-shims.sh`, smoke-test PASS.
## 2026-05-06 — freshness
- Intent : tracer l'impact Copier indirect sur la couche comportementale et `aic-diagnose`.
- Validation : couvert par `check-shims`, `measure-context-size` et `tests/smoke-test.sh`.

## 2026-05-06 22:50 — freshness
- Impact indirect : `copier.yml` mis à jour pendant le durcissement post-cross-check (round 4 workflow/intentional-skills).
- Aucun changement sur la posture agent ni le Pack A.
- Validation associée : `check-feature-freshness.sh` (staged) PASS attendu.
## 2026-05-12 — conventions commit et doc.level

- Fichiers/surfaces : `.ai/index.md`, `template/.ai/index.md.jinja`.
- Contexte : l'item AI Debate `0013/Q3` demande une pedagogie explicite sans modifier la gate `commit-msg`.
- Documentation :
  - arbre de decision pour `feat:`, `fix:`, `refactor:`, `chore:` et `docs:` ;
  - usage de `doc.level=brief|standard|full` selon risque et durabilite du contrat.
- Impact : comportement agentique clarifie dans l'entrypoint lean ; aucun changement runtime.
- Validation portée par les checks Q3.

## 2026-07-03 — done
- Intent : clôturer la couche comportementale agent après vérification Pack A, coût contexte et dogfood.
- Fichiers/surfaces : `.docs/features/workflow/agent-behavior.md`, `.docs/features/workflow/agent-behavior.worklog.md`.
- Décision : statut `done`; `.ai/agent/*` et `aic-diagnose` restent on-demand.
- Validation : `bash .ai/scripts/check-shims.sh`; `bash .ai/scripts/measure-context-size.sh`; `bash .ai/scripts/check-dogfood-drift.sh`; `bash .ai/scripts/check-feature-docs.sh --strict workflow/agent-behavior`; `bash tests/smoke-test.sh`.
- Next : aucune action immédiate.

## 2026-07-06 — couverture incidente (workflow/evidence-discipline)
- workflow.md des skills d'analyse (aic-review/diagnose/pilot/frame, Claude+Codex+templates) : une règle non négociable « discipline de preuve » ajoutée — toute affirmation prouvée (source citée) ou étiquetée Hypothèse / À vérifier. Aucun changement du contrat propre de cette fiche. Validation portée par `workflow/evidence-discipline`.

## 2026-07-08 — couverture audit strict
- Surfaces couvertes touchées dans le delta d'audit strict : `.ai/index.md` et `template/.ai/index.md.jinja`.
- Rattachement documentaire pour le gate `check-feature-freshness --staged --strict`; aucun nouveau changement du contrat propre de cette fiche.
- Validation : gate ship relancée avant commit.

## 2026-08-07 — correction post-review du chantier restitution
- Intent : rendre la « source unique » vérifiable, corriger les métriques de contexte et aligner l'état réel de la feature après livraison des lots 1+2.
- Fichiers/surfaces : fiche `workflow/agent-behavior`, registre pilot, `CHANGELOG.md` ; HANDOFF confirmé vers les contrôles core/quality propriétaires.
- Décision : `progress.phase: review` ; les blocs session AGENTS/output style sont égaux octet-à-octet au condensé canonique, tandis que l'ancre reminder reste une projection courte mesurée séparément.
- Mesure (corrigée en review du 2026-08-08 — les valeurs initiales 535→674/+139 ne se reproduisaient pas sur le repo source) : `measure-context-size.sh` compte 560 → 706 caractères statiques, soit +146 (`grep '^- Restitution' .ai/reminder.md | wc -c` → 146) ; estimation du script ~37–49 tokens/tour.
- Validation : `check-shims`, test dynamique, dogfood, smoke complet et quality gate documentaire PASS ; couverture stricte 114/114, 0 orphelin.
- Next : preuve live R1/R4 sur un même prompt Claude/Codex, puis diagnostic R3.

## 2026-09-07 — modèle conseillé après chaque question

- Intent : appliquer l'accord utilisateur sur le choix du modèle et du niveau des agents délégués, avec préconisation à la fin de chaque question.
- Fichiers/surfaces : contrats `response-style.md` et `initiative-contract.md`, leurs templates, condensés session Claude/Codex et fiche couvrante.
- Décision : modèle, niveau et raison courte après la question ; mention du modèle courant sans délégation utile. Aucun nom ou niveau inventé, aucune substitution silencieuse, aucune confusion entre recommandation et lancement.
- HANDOFF workflow → core : propagation mécanique du condensé vers `AGENTS.md` et son template, couverte par l'accord utilisateur sur l'intégration de la règle ; responsabilités `core/agents-md-shim-canonical` et `core/dogfood-runtime-sync`. Le scope primaire reste workflow ; aucun mécanisme core modifié.
- Isolation : préparation sous `/private/tmp/ai-context-reponses-modeles`, branche `codex/reponses-modeles`, pour préserver une autre tâche active. Après confirmation de sa fin par l'outil de suivi des tâches, patch intégré sans commit au checkout principal ; son ajout concurrent au worklog dogfood a été préservé.
- Documentation : décision C, fiche mise à jour. Aucun impact sur les données, la sécurité, les migrations ou la compatibilité des fichiers générés.
- Validation exécutée dans `/private/tmp/ai-context-reponses-modeles` : toutes les commandes de `.ai/workflows/quality-gate.md` PASS, ainsi que `bash .ai/scripts/check-feature-docs.sh --strict workflow/agent-behavior`, `bash .ai/scripts/check-feature-freshness.sh --worktree --strict`, `bash tests/unit/test-check-shims-dynamic-agents.sh`, `bash .ai/scripts/check-dogfood-drift.sh` et `git diff --check`. Aucun test applicatif requis pour ce contrat documentaire.
- Mesure : extraction Python du bloc balisé depuis `git show HEAD:.ai/agent/response-style.md` et le fichier de travail ; assertion de longueur Unicode non accrue et égalité des copies PASS. Le coût réel en tokens et le respect systématique en conversation ne sont pas mesurés.
- Relecture Sol High : distinction conseil/lancement et disponibilité relues. La suggestion de regrouper les questions est écartée car contraire à la demande explicite « questions 1 par 1 » ; la relecture ne disposait pas de cette préférence antérieure.
- Next : reprendre la refonte globale des formats et la preuve live R1/R4 ; le lot modèles est intégré sans commit.

## 2026-09-07 — restitution adaptative et questions expliquées

- Intent : appliquer le go utilisateur sur les formats par besoin, le vocabulaire courant, les questions une par une et la sobriété de l'ensemble de l'échange.
- Exécution : implémentation déléguée à GPT-5.6 Sol avec réflexion High ; agent principal chargé des docs et de la validation. Accord non ambigu = travail proposé et modèle/niveau annoncés, sans nouvelle confirmation ni élargissement de l'autorisation.
- Fichiers/surfaces : contrats agent, condensés session, ancre reminder ; présentation des workflows de cadrage, diagnostic, pilotage, état, livraison, documentation, revue, planification et questionnement projet ; copies Claude/Codex et templates.
- Décision : un format adapté au message, aucune rubrique vide ni prochaine action artificielle ; données exactes, risques importants et critères des rapports conservés. Les questions expliquent le choix puis attendent la réponse ; le modèle conseillé reste après chaque question.
- HANDOFF workflow → core : propagation du condensé et de l'ancre, et adaptation de la présentation de revue dans application-review.md, nécessaires à la refonte autorisée. Aucun mécanisme d'injection, contrôle, schéma d'artefact ou verdict n'est assoupli. Les lectures du diagnostic deviennent ciblées, avec les obligations communes de style et de gate conservées. Le scope primaire reste workflow.
- Documentation : décision C, feature et fiches impactées actualisées. Aucun changement de données, migration, sécurité ou compatibilité des formats de fichiers.
- Relecture : préserver les schémas et preuves des rapports complets ; distinguer demande de fait et décision ; garder les codes internes dans les artefacts ; exiger un nouvel accord pour changer un modèle/niveau déjà validé. Les lectures ciblées du diagnostic conservent le contrat de clôture.
- Validation : toutes les commandes de `.ai/workflows/quality-gate.md` PASS ; complétude stricte de `workflow/agent-behavior`, `workflow/dev-plan-skill`, `workflow/project-overlay-onboarding`, `workflow/project-guardrails`, `workflow/intentional-skills` et `core/aic-review-application-skill` PASS ; fraîcheur du répertoire de travail en mode strict et `git diff --check` PASS. `bash .ai/scripts/check-dogfood-drift.sh` PASS sur les trois profils Copier ; `bash tests/smoke-test.sh` PASS. Le smoke précède la dernière précision textuelle sur le changement de modèle ; rendu Copier et contrôles ciblés relancés sur cette précision.
- Preuves locales : rapport des commandes et journaux sous `/private/tmp/aic-style-final-checks/rapport.md`, smoke dans `/private/tmp/aic-style-smoke.log`, rendu dans `/private/tmp/aic-style-drift.log`. Aucun échec ; seul conseil informatif de couverture documentaire large, préexistant, dans `check-touches-breadth`.
- Mesures réexécutées depuis `{dépôt}/` après édition : Python `len`, extraction du bloc entre marqueurs et comparaison avec `git show HEAD:.ai/agent/response-style.md` à HEAD `932965d42a78da7a6638fa120ec0ee359d19dfc7`. Condensé : 799 → 734 caractères Unicode, six copies identiques ; contrat complet : 5 820 → 6 706 caractères, incluant le protocole modèles/questions. La longueur du texte ne mesure ni la consommation facturée ni les effets du cache.
- Next : observer la lisibilité en conversation ; preuve live R1/R4 distincte de la conformité des copies. Implémentation intégrée sans commit ni push.

## 2026-09-07 — publication autorisée

- Accord explicite utilisateur pour commit et push. Le commit de restitution est séparé des modifications de recherche documentaire présentes dans le même dépôt.
- HANDOFF de documentation incidente vers core, quality et les autres fiches workflow couvrantes : présentation et questions communes, aucun changement des mécanismes d'installation, de routage ou de contrôle.
- Le contrôle strict du contenu préparé pour le commit exige ces journaux couvrants, même lorsque le contrôle du répertoire de travail passe. Ils sont complétés avant la nouvelle validation.
- Le premier contrôle de rendu a observé un checkpoint temporaire pendant une vérification parallèle. Ce fichier est nettoyé automatiquement ; le rendu est revérifié seul, sans modification du générateur.

## 2026-09-08 16:16 — review / lot transparence intégré

- Intent : rendre observable ce que l'agent charge, lance et arbitre. Origine : analyse comparée d'un CLAUDE.md tiers (arbres « Rules loaded » / « agents dispatched », conflit de règle annoncé) ; go utilisateur sur le cadrage `aic-frame` (niveau high).
- Décision de routage : reprise de cette fiche plutôt que nouvelle fiche — règle B0 (`.ai/guardrails.md`), trois fiches workflow en review ; porteur par tour = ligne reminder ; condensé intact ; `.ai/rules/workflow.md` exclu (ex-aequo de fraîcheur) ; renfort dans l'en-tête du hook core différé.
- Fichiers/surfaces : `.ai/agent/response-style.md` (+ § Transparence, + un point « À éviter »), `.ai/agent/initiative-contract.md` (+ § Conflit entre une règle et une instruction), `.ai/workflows/subagent-contract.md` (+ § Annonce avant lancement), `.ai/reminder.md` (+1 ligne) et leurs quatre miroirs template (FR + EN pour le reminder) ; fiche et ce worklog ; lignes d'historique dans `workflow/subagent-contract`, `workflow/pre-turn-reminder`, `core/dogfood-runtime-sync` ; registre pilot `2026-08-07-retour-ux-restitution` (R6) et worklog `workflow/aic-pilot`.
- Éditions faites par script (ancres vérifiées), donc sans passage par les hooks Write/Edit : aucune entrée auto-worklog, cette entrée manuelle en tient lieu.
- Mesures (re-exécutées après la dernière édition, depuis la racine du repo) : `wc -c .ai/reminder.md` 904 → 1099 octets ; ligne FR 194 octets / 186 caractères Unicode, ligne EN 192 ; `measure-context-size.sh` total 1411 → 1606 caractères, statique 903 → 1098, estimation 352–470 → 401–535 tokens/tour (tiktoken absent : fourchette). La taille du texte ne mesure ni la facturation ni les effets du cache.
- Validation : `check-shims.sh` PASS ; `check-dogfood-drift.sh` PASS (profils minimal, fullstack-cursor, codex-hooks) ; `tests/unit/test-pre-turn-reminder-compact.sh` PASS (default_chars=1829 < 3500) ; `git diff --check` OK. Contrôles documentaires (features, docs strict, fraîcheur worktree et staged) : voir l'entrée suivante ou la sortie de ship.
- HANDOFF workflow → core (confirmé par l'utilisateur au cadrage) : rendu runtime `.ai/reminder.md` couvert par `core/dogfood-runtime-sync` ; propagation mécanique, aucun mécanisme core modifié. Bloc ci-dessous.
- Suites hors lot : lots 2 à 4 (délégation parallèle non bloquante, conventions Git dans `aic-ship`, mode autonome) et renfort hook core → section « Hors périmètre » de la fiche.
- Next : preuve live — deux transcripts Claude/Codex sur un même prompt montrant les annonces (R6) et la lisibilité (R1/R4), à consigner au registre pilot ; puis `aic-ship`. Aucun commit dans ce tour.

```
HANDOFF
  from_scope: workflow
  to_scope: core
  status: prêt
  files_touched: [.ai/reminder.md]
  pending: [aucun — ligne d'historique ajoutée à core/dogfood-runtime-sync dans ce tour]
  risks: [aucun — texte seul, check-dogfood-drift PASS]
```

## 2026-09-08 16:18 — review / contrôles documentaires du lot transparence

- Exécutés depuis la racine du repo, codes de sortie capturés un par un (tous 0) : `check-features.sh` PASS ; `check-feature-docs.sh --strict workflow/agent-behavior` PASS ; `check-feature-docs.sh` PASS pour `workflow/subagent-contract`, `workflow/pre-turn-reminder`, `core/dogfood-runtime-sync`, `workflow/aic-pilot` ; `check-feature-freshness.sh --worktree --strict` OK ; prévisualisation `--staged --strict` OK sur l'ensemble du delta (staging temporaire puis `git reset`, index revenu à zéro) ; `check-shims.sh` PASS ; `check-skills-parity.sh` PASS ; `test-pre-turn-reminder-compact.sh` PASS ; `check-dogfood-drift.sh` PASS (minimal, fullstack-cursor, codex-hooks) ; `git diff --check` OK.
- Non exécuté : `tests/smoke-test.sh` (rendu Copier complet), réservé à `aic-ship`.
- État : delta non commité, 15 fichiers modifiés. Next inchangé : preuve live R6/R1/R4 puis `aic-ship`.

## 2026-09-08 17:08 — review / aic-ship : quality gate GO

- Gate complète (`.ai/workflows/quality-gate.md`, phases 1 à 3) exécutée depuis la racine, codes de sortie capturés un par un, tous 0 : `check-shims`, `check-skills-parity`, `check-agent-config`, `check-ai-references`, `check-features --no-write`, `check-feature-docs` repo-wide et `--strict workflow/agent-behavior`, `check-feature-coverage` (0 orphelin), `check-feature-freshness --worktree --warn`, `check-touches-breadth` (un avis informatif préexistant sur `.githooks/**`, hors delta), `measure-context-size` (1606 caractères par tour, seuil 5000), `check-feature-freshness --staged --strict` sur les 15 fichiers stagés, `git diff --cached --check`. Phase 3 : phase `review`, `blockers` vide, worklog du jour.
- Tests ciblés : `bash tests/smoke-test.sh` PASS (exit 0) — rendu Copier du projet de test cohérent avec les quatre gabarits modifiés. Aucun fichier parasite laissé dans le dépôt.
- Risk ledger : aucun changement breaking, aucune migration, aucun impact sécurité/auth/tenancy, compatibilité arrière conservée (texte ajouté aux contrats et au reminder ; aucun script, schéma ou hook modifié). Doc Impact Decision : C — fiche mise à jour dans le même delta.
- Verdict : GO. Commit proposé `feat(workflow)`, attente de l'autorisation explicite ; aucun push.

## 2026-09-10 — review / lot échelle de coût des modèles

- Demande : privilégier le modèle le moins cher (Claude `Sonnet 5 → Opus 5 → Fable 5.1`, Codex `GPT 5.6 Sol → GPT 6 Astra`), liste évolutive à chaque nouvelle sortie. Constat déclencheur du mainteneur : une session ouverte sur Fable 5.1 voyait l'agent traiter toutes les tâches sur ce modèle.
- Cause dans le contrat : `.ai/agent/response-style.md` § « Questions et choix du modèle » posait « Sans délégation utile, écrire : modèle courant » comme cas par défaut, et le critère de choix des délégués était « difficulté, risque et coût » sans ordre de préférence — rien ne poussait vers un barreau inférieur.
- Édits runtime : `.ai/agent/response-style.md` (ligne modèle du condensé réécrite sans gagner de ligne ; section modèle réordonnée avec préférence au barreau le moins cher, escalade sur raison nommée, proposition de délégation ou de redescente du modèle de session, « modèle courant » restreint ; nouvelle sous-section « Échelle de coût des modèles » avec table Claude/Codex et règle de mise à jour ; exemple final rebasculé sur `Sonnet 5`), `.ai/agent/initiative-contract.md` (critère de choix des délégués aligné).
- Rendus du condensé propagés à l'identique : `AGENTS.md`, `.claude/output-styles/aic-restitution.md`.
- Miroirs template : `template/.ai/agent/response-style.md.jinja`, `template/.ai/agent/initiative-contract.md.jinja`, `template/AGENTS.md.jinja`, `template/.claude/output-styles/aic-restitution.md.jinja`.
- Choix d'emplacement : table dans `response-style.md` et non dans un quatrième fichier `.ai/agent/` — deux sauts (condensé → contrat) au lieu de trois, un seul jeu de miroirs. Reminder par tour laissé inchangé : la règle ne se déclenche qu'aux questions, l'injecter à chaque tour coûterait sans servir.
- Statut de la table : ordre déclaré par le mainteneur, pas une grille tarifaire mesurée — écrit tel quel dans le contrat.
- Ordre vérifié contre les tarifs API first-party (skill `claude-api`, table en cache du 2026-06-24, $/1M entrée-sortie) : Sonnet 5 `$2/$10` < Opus 5 `$5/$25` < Fable 5.1 `$10/$50`. L'ordre fourni par le mainteneur est confirmé. Haiku 4.5 relevé à `$1/$5`.
- Arbitrage mainteneur du 2026-09-10 : **Haiku 4.5 exclu de l'échelle, jugé trop faible ; Sonnet 5 est le plancher et le compromis retenu.** Inscrit dans le contrat avec sa raison, plus la règle générale « un modèle moins cher ne gagne pas un barreau par son seul prix » — sinon la veille reproposera un barreau bon marché à chaque sortie sous le plancher. La règle de mise à jour est conditionnée en conséquence (« l'insérer à son rang s'il tient le travail »).
- Budget re-mesuré après la dernière édition : condensé 812 → 888 caractères, 11 lignes inchangées (+76 caractères, comparaison `git show HEAD:.ai/agent/response-style.md` contre le fichier courant) ; contrat complet 8743 → 10806 caractères (re-mesuré après l'ajout du plancher) ; injection par tour inchangée à 1606 caractères (`measure-context-size.sh`, reminder non touché). Caractères mesurés, pas de tokens facturés déduits.
- Contrôles exécutés depuis la racine, codes capturés séparément (tous 0) : `check-feature-docs.sh --strict workflow/agent-behavior` PASS ; `check-shims.sh` PASS (condensé égal sur les trois surfaces après réécriture) ; `check-dogfood-drift.sh` PASS (minimal, fullstack-cursor, codex-hooks) ; `check-feature-freshness.sh --worktree --strict` OK.
- Édits faits en Python : ni `features-for-path.sh` ni l'auto-worklog n'ont été déclenchés, cette entrée est manuelle.
- État : delta non commité. Next : gate documentaire complète puis `aic-ship`, après arbitrage du point Haiku.

## 2026-09-10 (suite) — plancher Sonnet, note de portée, entretien de l'échelle

- Arbitrage mainteneur appliqué : Haiku 4.5 exclu (jugé trop faible), **Sonnet 5 = plancher Claude**. Inscrit avec sa raison, plus la règle générale « un modèle moins cher ne gagne pas un barreau par son seul prix » et la conditionnalité de la règle de mise à jour (« l'insérer à son rang s'il tient le travail »). Sans cette règle générale, la veille reproposerait un barreau bon marché à chaque sortie sous le plancher.
- Note de portée ajoutée à la section échelle : l'échelle gouverne le modèle de l'agent et de ses délégués, pas les identifiants de modèle écrits dans du code applicatif ou de la documentation produit. Motif : le skill `claude-api` impose l'inverse pour le code généré (« never downgrade for cost ») ; sans cette ligne, un agent confondra les deux domaines. Aucun conflit réel — deux périmètres distincts, désormais nommés.
- Entretien de l'échelle câblé sur la veille dans `workflow/ecosystem-usage-watch` (critère de pertinence, carte des surfaces, axe (d), quatrième sortie obligatoire, liste des écritures autorisées). `.ai/agent/response-style.md` devient une écriture autorisée de la routine de veille, avec obligation de consigner l'édition dans ce worklog et interdiction de toucher au bloc `AIC-RESTITUTION-CONDENSE`.
- Budget re-mesuré après cette dernière édition : condensé inchangé à 888 caractères et 11 lignes (l'ajout est hors marqueurs, `check-shims.sh` le confirme) ; contrat complet 8743 → 11088 caractères (mesuré, non estimé). Injection par tour inchangée (reminder non touché).
- Gate `--staged --strict` a d'abord échoué (exit 1) : la réécriture de la ligne du condensé touche les rendus consommateurs, dont les propriétaires n'étaient pas dans le delta — `core/agents-md-shim-canonical` (`AGENTS.md`, `template/AGENTS.md.jinja`), `core/dogfood-runtime-sync` (`.claude/output-styles/aic-restitution.md`, `AGENTS.md`) et `workflow/conversational-skills` (`template/AGENTS.md.jinja`). Le lot transparence du 2026-09-08 n'avait pas ce cas : ses ajouts étaient hors marqueurs, donc `AGENTS.md` restait inchangé.
- **HANDOFF workflow → core** exécuté au strict nécessaire documentaire : une entrée append-only d'historique par fiche propriétaire, sur le patron de `a9d5b0c`, décrivant la propagation mécanique et les contrôles verts. Aucun contrat de shim, mécanisme dogfood ou skill conversationnel modifié. Gate repassée : `--staged --strict` OK sur les 16 fichiers, `git diff --cached --check` OK, index remis à zéro.
- Gate complète re-jouée après ces entrées, codes capturés un par un, tous 0 : `check-shims`, `check-skills-parity`, `check-agent-config`, `check-ai-references`, `check-features --no-write`, `check-feature-docs` repo-wide et `--strict` sur les cinq fiches touchées, `check-feature-coverage` (0 orphelin), `check-feature-freshness --worktree --strict`, `check-dogfood-drift` (trois profils), `tests/smoke-test.sh`, `measure-context-size` (1606 caractères par tour, seuil 5000). `check-touches-breadth` : un avis informatif préexistant sur `.githooks/**`, hors delta.
- Verdict gate : GO. Commit `feat(workflow)` proposé, en attente d'autorisation explicite ; aucun push.

## 2026-09-10 (suite) — fix condensé : modèle conseillé mal compris comme un changement du modèle de session

- Constat remonté par un mainteneur, usage réel des dépôts consommateurs `bob-cadrage` et `fxp.accesscontrol` (overlay v1.3.3, cadrage puis implémentation d'une feature backend) : l'agent écrivait pendant toute la session « Modèle Opus 5, niveau standard — <raison> » au lieu d'une recommandation pour la suite, jusqu'à ce que l'utilisateur demande explicitement « si je dis Go, tu utilises quel modèle, celui de la session ou celui préconisé ? ».
- Cause vérifiée : la ligne modèle du condensé (réécrite le jour même par le lot échelle de coût, commit `c5ef6dc`) disait « Après chaque question : modèle, niveau, raison ; … » — trois champs sans dire à quoi ils se rapportent. Le contrat complet (`response-style.md` § « Questions et choix du modèle ») impose la formule littérale « Modèle conseillé pour la suite : <modèle> — <niveau de réflexion> · <raison courte>. » et la clause « Elle ne change jamais le modèle de la conversation en cours. » — ni l'une ni l'autre n'était dans le condensé, avant comme après `c5ef6dc`.
- Édits runtime : `.ai/agent/response-style.md` — ligne condensée réécrite pour porter la formule imposée et la clause de non-changement (924 → 1094 caractères, 11 lignes inchangées) ; nouvelle règle ajoutée à la section « Questions et choix du modèle » du contrat complet, juste après la clause de non-changement : toute condensation de cette section doit conserver mot pour mot la formule et la clause, le reste peut être résumé (11440 → 11993 caractères).
- Rendus du condensé propagés à l'identique : `AGENTS.md`, `.claude/output-styles/aic-restitution.md`.
- Miroirs template : `template/.ai/agent/response-style.md.jinja` (ligne + nouvelle règle), `template/AGENTS.md.jinja`, `template/.claude/output-styles/aic-restitution.md.jinja`.
- Budget re-mesuré : `AGENTS.md` reste à 21 lignes non vides (plafond 30, `check-shims.sh` MAX_LINES_AGENTS), 11 lignes et marqueurs du condensé inchangés.
- HANDOFF workflow → core exécuté au strict nécessaire documentaire, patron `c5ef6dc` : entrée append-only dans `core/agents-md-shim-canonical` (AGENTS.md + template/AGENTS.md.jinja réalignés) et `core/dogfood-runtime-sync` (rendus runtime réalignés) ; entrée dans `workflow/conversational-skills` pour `template/AGENTS.md.jinja` (aucun impact sur les skills conversationnels).
- Contrôles exécutés depuis la racine, codes capturés séparément (tous 0) : `check-shims.sh` PASS (condensé égal sur les trois surfaces) ; `check-dogfood-drift.sh` PASS (dogfood-minimal, fullstack-cursor, codex-hooks).
- Reste ouvert, non traité dans ce lot : le constat 2 du même retour (gate de fraîcheur bloquant en cascade sans coverer exact) — arbitrage en attente, aucun correctif engagé.
- État : delta non commité. Next : gate documentaire complète (`check-feature-docs --strict`, `check-feature-freshness --staged --strict`, `tests/smoke-test.sh`) puis proposition de commit `fix(workflow)`, en attente d'autorisation explicite.

## 2026-09-11 — review / lot frontière de délégation

- Origine : capture d'écran Codex fournie par l'utilisateur (session GPT-6 Astra, quota 19 %) montrant l'utilisateur écrivant lui-même l'ordre de délégation vers un sous-agent GPT-5.6 Sol, faute d'automatisme. Diagnostic posé dans ce tour : la règle de délégation existante (`.ai/agent/response-style.md` § « Questions et choix du modèle ») ne se déclenche qu'en fin de question (« Finir chaque question par… ») ; un ordre direct sans question (le `git push` du même tour) ne déclenche donc jamais l'arbitrage de modèle, alors que c'est le flux dominant d'une session.
- Options posées à l'utilisateur : (A) déplacer le déclencheur avant chaque tâche jugée non triviale, encore déclaratif ; (B) inverser le défaut, délégation systématique routée par la session ; (C) sortir du déclaratif via une politique de modèle de session. Recommandation : B + déclencheur de A. Utilisateur : « mixte B et traiter les petites tâches dans la session courante », validé après ma proposition de frontière à trois conditions objectives (aucun fichier écrit, résultat en une ou deux commandes, aucun arbitrage) — validée sans seuil sur l'exploration multi-fichiers.
- `go` reçu avec bascule de session sur `claude-sonnet-5` (`/model`) : traité comme accord sur le travail ET sur le barreau (Sonnet 5, réflexion élevée déjà annoncée au tour précédent) — cette tâche elle-même reste en session, cohérent avec la nouvelle frontière (production de fichiers, mais barreau déjà réglé par l'utilisateur, aucune délégation supplémentaire utile).
- Édits runtime : `.ai/agent/response-style.md` — bloc condensé (bullet « Finir chaque question » allégé de sa clause désormais redondante, nouvelle bullet « Avant toute tâche non triviale… » ajoutée, 11 → 12 lignes) ; section « Questions et choix du modèle » (bullet « Une session ouverte… » reformulé en délégation par défaut) et nouvelle sous-section « Frontière de délégation » (trois conditions, déclencheurs, renvoi au régime de confirmation d'`initiative-contract.md`, renvoi à l'annonce de `subagent-contract.md`, exemple court).
- Rendus du condensé propagés à l'identique (remplacement Python exact-match, vérifié unique avant écriture) : `AGENTS.md`, `.claude/output-styles/aic-restitution.md`.
- Miroirs template : `template/.ai/agent/response-style.md.jinja` (bloc condensé + section complète), `template/AGENTS.md.jinja`, `template/.claude/output-styles/aic-restitution.md.jinja`. Diff runtime/template de `response-style.md` limité à la ligne de titre (`{{ project_name }}`), vérifié après édition.
- `subagent-contract.md` et `initiative-contract.md` délibérément non touchés : leurs critères (autonomie/bornage de la tâche déléguée ; choix libre du modèle/niveau des délégués sans confirmation) restent corrects sous la nouvelle frontière — celle-ci ajoute *quand* déclencher la décision, pas *comment* la mener.
- Budget re-mesuré après la dernière édition (commandes exécutées, pas de chiffre hérité) : condensé 1095 → 1251 caractères, 11 → 12 lignes (`wc -c`/`wc -l` sur le bloc balisé de `.ai/agent/response-style.md`) ; contrat complet 11993 → 13909 caractères, 198 → 230 lignes (`wc -c`/`wc -l` sur le fichier) ; injection par tour inchangée à 1606 caractères (`measure-context-size.sh`, reminder non modifié) ; `AGENTS.md` 27 → 28 lignes non vides, `.claude/output-styles/aic-restitution.md` 17 → 18 lignes (`MAX_LINES_AGENTS=30` : marge de 2 lignes).
- Contrôles exécutés depuis la racine, codes capturés séparément : `check-shims.sh` PASS (condensé égal sur les trois surfaces après trim + ajout) ; `check-dogfood-drift.sh` PASS (dogfood-minimal, fullstack-cursor, codex-hooks).
- HANDOFF workflow → core exécuté au strict nécessaire documentaire, patron `600a419`/`a9d5b0c` : entrée append-only dans `core/agents-md-shim-canonical`, `core/dogfood-runtime-sync` et `workflow/conversational-skills`, décrivant la propagation mécanique du condensé (aucun contrat de shim, mécanisme dogfood ou skill conversationnel modifié).
- Reste ouvert, non traité dans ce lot : preuve live de la frontière (un ordre direct sans question suivi d'une délégation non demandée) ; preuve live R1/R4/R6 du lot transparence, toujours en attente.
- État : delta non commité. Next : gate documentaire complète (`check-feature-docs --strict`, `check-feature-freshness --staged --strict`, `tests/smoke-test.sh`) puis proposition de commit `feat(workflow)`, en attente d'autorisation explicite.

## 2026-09-12 — review / C1 : frontière de délégation fondée sur la mesure

- Origine : demande mainteneur d'auditer le coût d'exécution des agents sur le cas Bobv3 « Paramétrage > Séances ». Registre ouvert : `.docs/pilots/2026-09-12-cout-execution-agents.md` (16 items, C1 actif).
- Correction de périmètre en cours d'audit : le premier lot chiffré (session Claude Desktop `34781297`, bob-cadrage) n'est pas la migration — il porte sur la recherche par intention d'ai_context et ne fait que mentionner « Séances ». Le mainteneur a signalé que le chantier tournait sur Codex ; le lot Codex a été retrouvé par son objectif déclaré (`thread_goal_updated`) et mesuré séparément. La session Claude reste comme lot de référence Claude Code.
- Mesures qui fondent la règle, exécutées dans ce tour (jq/awk sur les transcripts, aucun chiffre hérité) : briefings de délégation 147 625 caractères écrits pour 39 636 rendus (**3,7:1**) ; cache réécrit au premier appel de chaque délégué **22 936 tokens** en moyenne sur 36 délégués ; matière gardée hors session **122 406 tokens** par délégué ; A/B sur une tâche de ~2 200 tokens de matière — variante en session ~0,11 $ contre ~0,44 $ déléguée (**4:1**), avec la réserve explicite que les deux variantes n'ont pas rendu le même résultat (le délégué a trouvé les vrais appelants, la commande en session a rendu du bruit documentaire) : l'A/B établit le plancher de coût de la délégation, pas une équivalence de qualité.
- Pièges de comptage vérifiés et documentés au registre : Claude écrit une ligne par bloc de contenu (2 061 lignes pour 683 requêtes, **×3,02**) et les lignes intermédiaires portent un `output_tokens` partiel (sorties déléguées sous-comptées d'un facteur **8,4** si l'on garde la première ligne) — dédup par `requestId` en gardant le maximum ; Codex réconcilie à **+0,00 %** sans dédup ; les conventions diffèrent (`input_tokens` inclut le cache chez OpenAI, pas chez Anthropic).
- Édits runtime : `.ai/agent/response-style.md` — sous-section « Frontière de délégation » entièrement réécrite (trois grandeurs puis quatre règles de décision, encart daté des deux ordres de grandeur avec consigne de re-mesure, exemple court réécrit) ; ligne condensée remplacée sans gagner de ligne ; clause « session ouverte sur un barreau cher » débarrassée de son « par défaut » devenu incohérent.
- Rendus du condensé propagés à l'identique (remplacement Python exact-match, unicité vérifiée avant écriture) : `AGENTS.md`, `.claude/output-styles/aic-restitution.md`.
- Miroirs template : `template/.ai/agent/response-style.md.jinja` (section + condensé + clause), `template/AGENTS.md.jinja`, `template/.claude/output-styles/aic-restitution.md.jinja`. Diff runtime/template de `response-style.md` vérifié après édition : limité à la ligne de titre (`{{ project_name }}`).
- Budget re-mesuré après la dernière édition : condensé 1251 → 1275 caractères, 12 lignes inchangé ; contrat complet 13909 → 15087 caractères, 230 → 249 lignes ; `AGENTS.md` 22 lignes non vides (`MAX_LINES_AGENTS=30`) ; output style 18 lignes ; injection par tour inchangée à 1606 caractères (`measure-context-size.sh`, reminder non modifié).
- Contrôles exécutés depuis la racine, codes capturés séparément (tous 0) : `check-shims.sh` PASS (condensé égal sur les trois surfaces), `check-dogfood-drift.sh` PASS.
- HANDOFF workflow → core au strict nécessaire documentaire, patron `600a419`/`a9d5b0c` : entrée append-only dans `core/agents-md-shim-canonical`, `core/dogfood-runtime-sync` et `workflow/conversational-skills`.
- Items mesurés puis **abandonnés**, pour ne pas les rouvrir sans mesure contraire : dédoublonner le condensé entre `AGENTS.md` et l'output style (~0,06 $ par lot ; l'ensemble de ce qu'ai_context injecte d'office pèse ~2 % du préfixe fixe Claude) ; cacher les résultats de checks (`aic ship` : 23 s, 2 738 caractères).
- Reste ouvert, non traité dans ce lot : C2 échelle d'effort, C3 bornage des sorties d'outils, C5 contrat de briefing, C6 mesure par lot (rouvrirait `product/agent-efficacy-benchmark`), C7 invalidation des preuves ; items B1–B5 hors ai_context (bob-cadrage, ticketing.apps) ; preuve live de la frontière refondée ; preuve live R1/R4/R6 du lot transparence.
- Aucun nouveau skill proposé : B0 (`.ai/guardrails.md` § Budget méta-process) gèle le méta-process avec six fiches en review, et les items restants sont des règles ou de l'outillage, pas des points d'entrée conversationnels.
- État : delta non commité. Next : gate documentaire complète (`check-feature-docs --strict`, `check-feature-freshness --staged --strict`, `tests/smoke-test.sh`) puis proposition de commit `fix(workflow)`, en attente d'autorisation explicite.

## 2026-09-12 — review / C2 : échelle des niveaux de réflexion

- Origine : item C2 du registre `.docs/pilots/2026-09-12-cout-execution-agents.md`, ouvert après C1. Constat mesuré : l'échelle du 2026-09-10 ne gouvernait que le modèle, alors que le niveau de réflexion était au maximum partout — coordinateur et 36 délégués à `max` côté Claude, `high` global avec `ultra` sur 54 tours côté Codex.
- Niveaux inscrits d'après les valeurs réellement relevées dans les `turn_context` Codex et les champs `effort` des transcripts Claude, pas d'après une documentation : Claude `low → medium → high → xhigh → max`, Codex `low → medium → high → xhigh → ultra`. L'ordre suit celui des noms ; la règle « un niveau absent ne s'invente pas » reprend la clause équivalente des barreaux.
- Édits runtime : `.ai/agent/response-style.md` § « Échelle de coût des modèles » — seconde table des niveaux et quatre règles (le plus bas qui tient ; délégué un cran sous le coordinateur, sans dépasser `high` sans raison nommée ; `max`/`ultra` réservés aux cas où la correction compte plus que le coût ; repère daté sur le coût du raisonnement en sortie). La phrase « Cette table est la source unique de l'ordre de préférence » devient « Ces deux tables sont… », ce qui rattache la révision des niveaux à la veille `workflow/ecosystem-usage-watch` sans ajouter de canal.
- Condensé : aucune ligne gagnée (12 lignes inchangées). La ligne de délégation passe de « au barreau le moins cher qui tient » à « au barreau et au niveau les moins chers qui tiennent », propagée à l'identique sur les cinq autres rendus (remplacement Python exact-match, unicité vérifiée avant écriture).
- Miroirs template : `template/.ai/agent/response-style.md.jinja`, `template/AGENTS.md.jinja`, `template/.claude/output-styles/aic-restitution.md.jinja`. Diff runtime/template de `response-style.md` vérifié après édition : limité à la ligne de titre.
- Budget re-mesuré après la dernière édition : condensé 1275 → 1293 caractères, 12 lignes ; contrat complet 15087 → 16322 caractères, 249 → 270 lignes ; `AGENTS.md` 22 lignes non vides (`MAX_LINES_AGENTS=30`) ; output style 18 lignes ; injection par tour inchangée à 1606 caractères.
- Contrôles exécutés depuis la racine, codes capturés séparément (tous 0) : `check-shims.sh` PASS, `check-dogfood-drift.sh` PASS.
- Écarté et tracé : un niveau imposé par type de tâche — le même travail change de niveau selon le risque, pas selon sa forme ; une table par modèle — l'échelle sert à choisir, pas à cataloguer.
- Reste ouvert : preuve live d'une délégation lancée un cran sous le niveau du coordinateur ; C3, C5, C7 côté workflow ; C6 exige un HANDOFF workflow → core + product, non engagé.
- État : delta non commité. Next : gate documentaire puis proposition de commit `feat(workflow)`, en attente d'autorisation explicite.

## 2026-09-12 — pilotage / C3, C5, C7 livrés hors de cette fiche

- Suite du registre `.docs/pilots/2026-09-12-cout-execution-agents.md` après C1 et C2. Les trois items portent le même mécanisme : limiter ce qui entre dans le contexte du coordinateur, et ne pas repayer ce qui est déjà prouvé.
- C3 → `core/dogfood-runtime-sync` (HANDOFF documentaire : `.ai/reminder.md`, `.ai/index.md` et miroirs). C5 → `workflow/subagent-contract` (sections Briefing et Relecture). C7 → `workflow/evidence-discipline` (§ Réutilisation d'une preuve). Aucune nouvelle fiche : B0 respecté.
- Cette fiche reste le porteur du pilotage ; son contrat (`response-style.md`, condensé, output style) n'est pas touché par ce lot.
- Reste ouvert : C6 (mesure par lot) exige un HANDOFF workflow → core + product non engagé ; preuves live de C1, C2, C3, C5 et C7 ; items B1–B5 hors ai_context.

## 2026-09-23 — langage imposé, règle absolue

- Demande utilisateur : imposer le langage de l'IA — langue humaine, compréhensible, formulation simple et claire — en règle absolue.
- Édits runtime : condensé de `.ai/agent/response-style.md` (ligne « mots courants et précis » remplacée par une règle sans exception), nouvelle section « Langage imposé » dans le contrat complet, puce « Principes » redondante remplacée par un renvoi ; `.ai/reminder.md` gagne une ligne FR (fusionnée ensuite dans la ligne Restitution, voir l'entrée « correctifs de la passe 2 »).
- Rendus alignés : `AGENTS.md`, `.claude/output-styles/aic-restitution.md` ; miroirs `template/.ai/agent/response-style.md.jinja`, `template/AGENTS.md.jinja`, `template/.claude/output-styles/aic-restitution.md.jinja`, `template/.ai/reminder.md.jinja` (branches FR et EN).
- Budget mesuré à ce stade en octets (`wc -c` ; la commande `wc -m` publiée à l'origine comptait des octets sous la locale C du shell) : condensé 1216 → 1325 octets, 10 lignes inchangées ; rappel par tour 1232 → 1403 octets ; contrat complet 295 lignes. Mesures finales dans l'entrée « correctifs de la passe 2 ».
- Contrôles : `check-shims.sh` PASS, `check-dogfood-drift.sh` PASS.
- Reste ouvert : trace chez `core/dogfood-runtime-sync` et `core/agents-md-shim-canonical` (HANDOFF workflow → core, confirmation demandée) ; preuve live que les réponses suivent la règle ; delta non commité.

## 2026-09-23 — identité des sous-agents (emoji et poste)

- Demande utilisateur : attribuer à chaque sous-agent un emoji et un poste, pour savoir qui parle et qui répond. Règle portée par `workflow/subagent-contract` (fiche close, ligne d'historique ajoutée) ; cette fiche porte ses rendus.
- Édits : `.ai/agent/response-style.md` § « Transparence », puce « Délégations » (identité annoncée, passages rapportés préfixés) ; `.ai/reminder.md`, ligne « Transparence » (identité citée, renvoi au contrat). Miroirs template alignés, branche EN du rappel comprise.
- Budget mesuré à ce stade : rappel par tour 1403 → 1487 octets (`wc -c`, voir la correction d'unité plus haut).
- Contrôles : `check-shims.sh` rc 0, `check-dogfood-drift.sh` PASS, miroir `subagent-contract.md` identique.

## 2026-09-23 — corrections après revue croisée (Codex, verdict blocked)

- Revue Codex vérifiée en session. Corrigé : renvoi « ci-dessous » devenu « ci-dessus » (`response-style.md`, section Principes) ; exemple d'annonce du contexte réécrit en mots courants (il contredisait la règle de langage) ; « sans exception » précisé en « sans exception pour tout texte adressé à l'utilisateur » dans le condensé, ses copies et le rappel FR/EN ; libellé de lancement rendu conditionnel à l'outil (nom technique sans emoji côté Codex) ; identité des agents inscrite dans les sections normatives de `workflow/subagent-contract`.
- Écarté : le constat « traces de lots absents dans la sélection » — la fiche citée n'était pas dans la sélection isolée ; ces lignes appartenaient à l'autre session, commitées depuis.
- HANDOFF workflow → core confirmé par l'utilisateur (« go ») : lignes d'historique dans `core/dogfood-runtime-sync` et `core/agents-md-shim-canonical` ; traces aussi dans `workflow/pre-turn-reminder`, `workflow/intentional-skills`, `workflow/conversational-skills`.
- Reste ouvert : preuve en conversation (Claude et Codex) de la règle de langage et de l'identité des agents.

## 2026-09-23 — correctifs de la passe 2 de revue croisée (Codex, verdict blocked)

- Ancre par tour ramenée à une ligne, comme l'exige l'invariant de la fiche : la règle de langage est fusionnée dans la ligne « Restitution » de `.ai/reminder.md` et de `template/.ai/reminder.md.jinja` (FR et EN) ; le rappel revient à 9 puces.
- Unité des mesures corrigée : le shell de session tourne en locale C, où `wc -m` compte des octets. Mesures finales, HEAD → arbre de travail, en octets (`wc -c`) / caractères (`wc -m`, locale UTF-8) : rappel par tour 1232/1185 → 1464/1413 ; condensé 1216/1166 → 1367/1312.
- Exemple d'annonce du contexte (`response-style.md`, section Transparence) débarrassé de « hook » et « runtime ».
- `workflow/subagent-contract` rouvert (constat 1 de la passe 2), voir son worklog.
- Règle d'arrêt validée par l'utilisateur : pas de troisième passe Codex si les corrections restent du texte déjà relu ; contrôles relancés en session.

## 2026-09-24 — rendu du tri des retours d'agents

- `.ai/agent/response-style.md` § Transparence, puce « Délégations » (+ miroir) : identité complète (emoji, poste, sujet, modèle, niveau) et mention du tri de chaque retour (suffisant, à continuer, bloqué). Fond porté par `workflow/subagent-contract`, voir son worklog du jour.

## 2026-09-24 — précision du rendu « Délégations »

- `.ai/agent/response-style.md` § Transparence (+ miroir) : modèle et niveau de l'identité d'un agent écrits seulement s'ils sont connus. Fond porté par `workflow/subagent-contract` (précisions après revue croisée).

## 2026-10-04 — couverture incidente (workflow/aic-dev-skill)

`initiative-contract` (runtime et miroir template) gagne la section « Proposer un lot : la ligne `Exécution` » : toute proposition de lancement de lot porte `Exécution : aic-dev (…) | en session (raison : …)` ; un `go` sur `Exécution : aic-dev` vaut accord pour le commit, le push de la branche du run et la PR de ce run, jamais pour un merge ; le `go` n'est jamais détecté lexicalement. La liste « Toujours demander confirmation » renvoie à cette exception unique. Les autres règles (agir, proposer puis attendre, conflit règle/instruction) ne changent pas. Détail : `workflow/aic-dev-skill`.

## 2026-10-04 — revue proportionnée au risque (`quality/review-depth-by-risk`)

Contrat d'initiative : la ligne `Exécution` d'une proposition de lot porte `revue <niveau> (raisons)` (estimée avant delta, calculée ensuite par `review-level.sh`, jamais abaissée). Le préfixe `Exécution : aic-dev (autonome → PR par fiche)` du nudge est inchangé.

## 2026-10-04 — révision aic-dev : préconditions et non-régression (feature voisine)
- `workflow/aic-dev-skill` : `.ai/agent/initiative-contract.md` (et miroir template) : raison de session ajoutée à la ligne `Exécution` — « commande de suite complète absente » sur un dépôt qui contient du code (précondition 8 de `dev.md`).

## 2026-10-18 — Sources des réponses (lot A1)
- Intention : rendre visible d'où vient une réponse (fiche, code, commande), demande du mainteneur après le questionnaire du 2026-10-18 ; cap « maîtrise avant coût ».
- Surfaces : `.ai/agent/response-style.md` § Transparence (+ miroir), `.ai/reminder.md` ligne Transparence (+ miroir FR/EN).
- Écart annoncé au mainteneur : la règle devait rester hors du texte injecté à chaque tour ; l'historique montre que le contrat complet n'est pas chargé en flux normal, donc forme courte ajoutée au rappel (+182 octets par tour, exception de fin imposée comprise).
- Mesure : injection par tour 2 763 → 2 945 octets (`measure-context-size.sh` compte en locale C, donc des octets) ; `reminder.md` 1 791 → 1 973 octets, 1 724 → 1 898 caractères (`wc -c`, `LC_ALL=en_US.UTF-8 wc -m`) (`measure-context-size.sh`).
- Revue Codex 1 (blocked) : « se termine par Sources » contredisait le contrat de `adverse-review.sh` (`VERDICT:` en dernière ligne, `adverse-review.sh:382-386`, test `test-adverse-review.sh:195-199`). Exception ajoutée : en fin de réponse, ou juste avant une fin imposée par un format. Rapport non déposé : dossier `review/` absent, `adverse-review.sh` l'a laissé en temporaire.
- Preuve en usage réel (2026-10-18, branche A1, même question « Que fait check-features.sh si jq échoue pendant la détection des cycles, et pourquoi ? », lecture seule) : **Codex** (`codex exec --model gpt-5.6-sol -s read-only`) lit `.ai/index.md`, la fiche `quality/cycle-detection` puis le script, et finit par « Sources : fiche `quality/cycle-detection` ; `.ai/scripts/check-features.sh:391-411` », fidèle à ses lectures (journal d'exécution). **Claude** (`claude -p`, outils Read/Grep/Glob) répond depuis le code et finit par « Sources : `.ai/scripts/check-features.sh:369-420`, `.ai/index.md` » : il n'a pas cité la fiche, et la ligne rend visible que la réponse vient du code. Revues Codex 1 et 2 : « Sources : » placé juste avant `VERDICT:`. Limite : la fidélité côté Claude n'est vérifiée que par cohérence avec la réponse, la sortie texte ne listant pas les lectures.
- Preuve Claude avec trace d'outils (revue 3) : `claude -p … --output-format stream-json`, même question. Appels : `Grep` puis `Read` sur `.ai/scripts/check-features.sh` (lignes 383-417), aucune fiche ouverte ; fin : « Sources : `.ai/scripts/check-features.sh:369-417` (lu). » Aucune source omise ni inventée (369-372 vient de la sortie du `Grep`).
- HANDOFF `workflow` → `core` : périmètre mécanique, une ligne d'historique dans `core/dogfood-runtime-sync` (propriétaire de la copie d'exécution de `.ai/reminder.md` et `.ai/agent/response-style.md`), aucun code `core` modifié. Confirmation : go du mainteneur du 2026-10-18 sur le lot A1 ; l'extension au rappel par tour lui a été annoncée en session avant réalisation, avec son coût.

## 2026-11-06 — frontière de délégation réévaluée à chaque étape d'un chantier long

- Intention : dans une migration réelle en plusieurs lots, le coordinateur sur le modèle le plus cher a fait lui-même fusions, gates, recette et PR ; la frontière de délégation se lisait au premier message et n'était plus réévaluée ensuite (pilot `.docs/pilots/2026-11-06-cout-chantier-multi-lots.md`, D5).
- Surface : `.ai/agent/response-style.md` § Frontière de délégation (+ miroir template) : une puce « Réévaluer à chaque étape d'un chantier long » qui renvoie vers `.ai/workflows/subagent-contract.md`. Condensé de session et rappel par tour inchangés.
- Porteur principal : `workflow/subagent-contract`.

## 2026-11-23 — déclencheur du contrat complet (lot 3 de quality/allegement-regles-fin-de-tache)

- HANDOFF depuis `quality/allegement-regles-fin-de-tache` accepté par Huy (« Lancer le lot 3 »). Condensé : « charger avant une clôture significative » devient « à charger avant une question, un lancement de sous-agent, une décision ou une revue ; pas pour un résultat, une explication ou un avancement sans question » (source, `AGENTS.md`, output style, gabarits ; `check-shims` vert). `aic-diagnose` reprend le déclencheur. Condensé 1 367 → 1 483 octets.
- Test `tests/unit/test-restitution-load-trigger.sh` : rouge sur une copie de la base, vert après.
- Sondes avant/après : Codex sans question 2/2 → 0/2 lectures du contrat ; témoin avec question inchangé (lecture et « Modèle conseillé »). Claude ne lit le contrat dans aucun cas, avant comme après.
- Tailles re-mesurées avant publication : contrat complet 19 683 octets sur `bfc4f15` ; condensé 1 367 octets sur `bfc4f15`, 1 483 dans le delta.
- CHANGELOG [Unreleased] > « Changé » ; fiche quality mise à jour (progression, résumé, Historique) ; lignes de worklog de surface traversée dans `core/agents-md-shim-canonical`, `core/aic-surface-canonical` et `workflow/aic-dev-skill` à la demande de `check-feature-freshness --staged --strict` (vert).
- Relecture Codex (`gpt-6-astra`, croisée, niveau `risky`) : **go** sans constat, passe unique. Preuve : `quality/allegement-regles-fin-de-tache/review/2026-11-23-19735783.md` (chemins personnels retirés).
- Validation : `tests/smoke-test.sh` PASS ; `tests/run-unit-tests.sh` 100/105 pendant que la relecture chargeait la machine. Seul rouge persistant : `test-compiled-feature-matchers`, rouge connu sur la base. `test-bench-evidence`, `test-feature-index-freshness`, `test-features-for-path-session-dedup` et `test-hook-index-bounded-refresh` ont échoué sur des délais (« appel trop long », « hook > 2,9 s ») et passent relancés seuls.

## 2026-11-24 — contrat d'initiative : option de chantier autonome (surface traversée)

- `.ai/agent/initiative-contract.md` et son gabarit gagnent la section « Option de chantier autonome » : le
  lancement d'un chantier vaut l'accord des sections « Proposer un lot » et « Toujours demander confirmation »
  pour les lots de ce chantier seulement ; les cas « proposer puis attendre » suivent le classement de
  `.ai/workflows/dev-chantier.md` ; fusion, push sur la base, publication et clôture des fiches restent hors du
  chantier. Texte existant inchangé. Référence :
  [workflow/aic-dev-chantier-autonome](aic-dev-chantier-autonome.md) (lot 6) ; cette fiche n'évolue pas.

## 2026-11-24 — mise en forme visuelle des réponses

- Décision de Huy (réponses de ses collègues dans VS Code plus lisibles que le texte suivi du contrat). Ajout d'une ligne « Structurer visuellement … » au condensé (source `template/.ai/agent/response-style.md.jinja`, `template/AGENTS.md.jinja`, `template/.claude/output-styles/aic-restitution.md.jinja` et les trois copies racine) ; section « Mise en forme » dans le contrat complet (source et copie) ; paragraphe « Hors champ » de « Langage imposé » étendu aux cellules de tableau et aux titres. Règle « Langage imposé » inchangée. Décision datée ajoutée à la fiche.
- Relecture croisée Codex (niveau risqué) : « go avec réserves ». Réserve retenue : le condensé ne dispensait que les tableaux, alors que le contrat complet dispense aussi les titres. Le condensé dit désormais « le texte hors tableaux et titres reste en phrases complètes », dans les six copies et la fiche.

## 2026-12-02 — balises émojis, plafond de structure, repères re-mesurés

- `response-style.md` (+ miroir) : plafond de structure, pas de récit de la démarche, table fermée de balises émojis avec exemple, modèle de clarté, repères de démarrage 75 000 / 90 000 jetons (mesure du 2026-12-02), règle de redescente du modèle de session, deux puces « À éviter ». Condensé propagé aux six rendus ; deux variantes rendues au coordinateur (raccourcie à 1855 octets, complète) ; l'utilisateur a choisi la complète le 2026-12-02 : le condensé passe de 1860 à 2129 octets et le test en tient la borne. Rappel par tour (`.ai/reminder.md`) laissé inchangé : sa ligne « Restitution » ne contredit rien et le grossir coûterait à chaque message. Détail dans la fiche.

## 2026-12-02 — tableau des processus en cours, repère de longueur reproductible

- `response-style.md` (+ miroir) : tableau des processus en cours dans « Transparence du contexte et des délégations » ; ⏳ en cours et ⏸️ en attente ajoutés à la table fermée des états (demande de Huy du 2026-12-02).
- Réserve 2 de la relecture Codex (`review/2026-12-02-e703a9ac.md`) : repère d'origine reconstitué (cinq sessions closes et deux textes d'une session encore active, donc non reproductible) puis remplacé par une mesure figée sur six sessions nommées, dont cinq closes et une limitée par l'heure, registre `.docs/pilots/2026-12-02-longueur-reponses.md`.
- Résumé des règles chargé à chaque session inchangé (2 129 octets).
- Correction après la relecture croisée de Codex (`review/2026-12-02-941d804c.md`, verdict « blocked ») : fin du tableau tranchée (dernier affichage avec ✅, puis plus de tableau) ; scénarios de validation ajoutés aux fiches ; vérifications ajoutées à `test-restitution-load-trigger.sh`, `test-aic-dev-workflow-contract.sh` et `test-pre-turn-reminder-session.sh` ; extrait de délégation refait compteur par compteur (identique, totaux égaux à `usage-report.sh`).
- Seconde relecture de Codex (`review/2026-12-02-0572fd6d.md`, « blocked ») et accord de Huy du 2026-12-02 (« Oui, élargis ») : déclencheur du condensé étendu au lancement d'un processus de fond dans les six copies (2 129 → 2 153 octets, plafond du test relevé) ; cycle d'un processus bloqué précisé (maintenu jusqu'à relance ou abandon, abandon annoncé puis retiré) ; exception de relais décrite dans « Comportement attendu » et « Validation » des fiches `workflow/pre-turn-reminder` et `workflow/intentional-skills`.
- Troisième relecture de Codex (`review/2026-12-02-50b7d52c.md`, « go avec réserves ») et décision de Huy du 2026-12-02 (« Corrige d'abord ») : extraction des longueurs bornée à `2026-12-02T15:39:00Z` (la session `234070ee` n'était pas close ; l'extraction bornée redonne l'extrait figé ligne pour ligne, chiffres inchangés) ; mentions « sessions closes » corrigées ; commentaire du test et ligne de validation alignés sur 2 153 octets et le déclencheur « processus de fond ».

- 2026-12-07 — surface traversée : `.ai/agent/initiative-contract.md` et sa copie du modèle, section « Décision prise sans l'utilisateur » ajoutée (`workflow/decision-trace-format`) ; les règles existantes du contrat ne changent pas.

## 2026-12-09 — corriger un défaut : cause prouvée, puis seuil de recul

- Retour de Huy du 2026-12-09, sur tous ses projets : corrections non abouties (une correction en entraîne d'autres) et empilées (jusqu'à « annule tout, reprends l'analyse à zéro »). Choix « Règle + ancrages ».
- `posture.md` (+ copie du modèle) : section « Corriger un défaut » — quatre points avant de corriger (cause, semblables, dépendants, reste), remède suggéré traité comme une piste, préférence pour la correction qui supprime la cause, seuil de recul sur trois signaux (deuxième correction, défaut révélé ou introduit, « famille récurrente ») ; deux anti-patterns.
- Règle dure « Aucune supposition » d'`AGENTS.md` prolongée d'une phrase (+ copie du modèle ; une ligne de plus aurait donné 31 lignes pour une limite de 30 dans `check-shims.sh`, limite laissée intacte ; 3 174 → 3 387 octets, `wc -c AGENTS.md`). Renvois là où une correction se décide : « Ronde de correction » de `dev-annexe.md` (+ copie) ; étape 9 du skill `aic-review` (quatre copies).
- Rectification en cours de lot : le premier diagnostic affirmait que la « cause racine » n'apparaissait dans aucune règle de correction ; la recherche n'avait pas couvert `.ai/scripts` ni `.ai/review`. Le relecteur nomme déjà la famille (« même cause racine ») en revue de vérification (`adverse-review.sh`, bloc de vérification, point 3). Le manque réel est côté auteur : rien ne consommait ce signal. Conséquence : aucun changement du script ni des consignes du relecteur, le signal existant devient un déclencheur du seuil de recul.
- Vérifié : `test-correction-discipline.sh` (nouveau), `test-pre-turn-reminder-session.sh`, `test-pre-turn-reminder-compact.sh`, `test-task-completion-states.sh`, `test-aic-dev-workflow-contract.sh`, `test-agents-md-self-sufficient.sh`, `test-restitution-load-trigger.sh`, `check-shims.sh`, `check-dogfood-drift.sh` : tous passants le 2026-12-09. Suite complète non lancée ; aucun commit.
- Non couvert, à décider : règle absente de `template/.github/copilot-instructions.md.jinja`, comme la règle voisine sur les suppositions ; première revue sans nom de famille ; aucun contrôle mécanique des quatre points.
- Emplacement révisé le même jour, sur objection de Huy (« si on met dans AGENTS.md, pourquoi on a besoin de rappeler ? ») : la première version mettait la ligne dans le rappel de tour, avec une exception à l'invariant « posture hors reminder ». Ligne et exception retirées avant tout commit (`.ai/reminder.md` et sa copie identiques au dernier commit, `git diff --quiet`). Raison : `AGENTS.md` est présent à chaque appel pour tous les agents ; le rappel n'envoie son texte entier qu'un tour sur dix et chaque envoi s'ajoute à l'historique ; l'effet d'un rappel en plus n'était pas mesuré.
- Leçon consignée : la première proposition s'est greffée sur le mécanisme le plus visible (le rappel) sans comparer d'abord l'emplacement le plus simple. Le constat d'origine de Huy (corrections empilées, manque de recul) s'est reproduit dans la conception même de la règle.
- Complément accepté par Huy le même jour (« Oui, l'ajouter ») : `posture.md` (+ copie du modèle) gagne la posture « Part de la solution la plus simple » — nommer d'abord la solution la plus simple et la moins chère, n'en retenir une plus lourde que pour une raison prouvée, coût récurrent chiffré — et l'anti-pattern correspondant. Rien n'est ajouté à `AGENTS.md` ni au rappel de tour ; le test `test-correction-discipline.sh` vérifie la phrase.
- Critère d'emplacement donné par Huy le 2026-12-09 : le rappel de tour convient à une règle occasionnelle ; une règle appliquée presque tout le temps prend la voie la moins chère qui garde la même fiabilité. Consigné en § Décisions ; non appliqué aux règles déjà présentes dans le rappel (hors périmètre de ce lot).
- Relecture du lot par Claude Opus en contexte neuf (`review/2026-12-09-4b4cf6c7.md`, « go avec réserves », non croisée : Codex a refusé, « workspace is out of credits »). Constat principal, vérifié : la phrase « se propose à l'utilisateur avant de s'appliquer » créait un arrêt non classé par l'option de chantier autonome. Seuil de recul atteint (défaut révélé par le lot) : au lieu d'ajouter une ligne à l'inventaire des arrêts et un paragraphe à l'annexe, comme le suggérait la relecture, l'arrêt est retiré — il doublonnait `initiative-contract.md`. Suites des autres constats : renvoi de `dev-annexe.md` réécrit sans copie partielle ; deux numéros de ligne recalés dans l'inventaire des arrêts (`posture.md:64`, `aic-review/workflow.md:42-45`) ; preuves citées désormais livrées par le commit `22a85323` d'une autre session ; `progress.step` et `resume_hint` complétés.
- Checkout partagé : le commit `22a85323` d'une autre session (2026-12-09, 12:06) a embarqué la ligne de trace de ce lot dans `core/dogfood-runtime-sync.md`, avant que le lot lui-même soit commité. Si ce lot n'est pas livré, cette ligne est à retirer.

## 2026-12-09 — renvois vers des registres du dépôt source

- Constat remonté d'un projet généré (relecture de la mise à jour v1.28.0 → v1.31.0 de `foud`) : `response-style.md` citait `.docs/pilots/2026-12-02-longueur-reponses.md` et `.docs/pilots/2026-09-12-cout-execution-agents.md` comme s'ils étaient dans le projet, alors que le modèle ne livre que `0000-template*.md` dans ce dossier.
- Cause : ces registres ne vivent que dans le dépôt source, et `check-ai-references.sh` ne contrôle que les liens Markdown `[texte](chemin)`, pas les chemins cités entre accents graves.
- Correction : `response-style.md` (+ copie du modèle) dit que les deux registres, et les six sessions mesurées, sont ceux du dépôt source du gabarit ai_context, absents d'un projet généré. Même défaut corrigé dans `subagent-contract.md` (`workflow/subagent-contract`).
- Non couvert, à décider : commentaires « Origine » de `usage-report.sh` et `codex-usage.sh`, et deux commentaires de `knowledge.sh` citant des fiches du dépôt source ; aucun contrôle mécanique des chemins entre accents graves.

## 2026-12-18 — tubes dont le lecteur sort tôt (core/tubes-lecteur-sortie-precoce)

- Correction transversale, sans changement de comportement attendu : sous `pipefail`, un lecteur qui sort tôt (`grep -q`, `grep -m`, `head`, `awk … exit`) derrière un tube faisait échouer la commande au hasard ; il est remplacé par `<<<` ou par un lecteur qui lit toute son entrée.
- Fichiers concernés : `tests/unit/test-correction-discipline.sh`.
- Preuves et décomptes : `.docs/features/core/tubes-lecteur-sortie-precoce.worklog.md`.

## 2026-12-19 — règles contradictoires

- Sujet 7 (`docs/audit/2026-12-19-inventaire-regles.md`) : `.ai/agent/initiative-contract.md` (+ miroir) nomme les deux exceptions à l'accord avant commit (proposition `Exécution : aic-dev`, chantier autonome) au lieu d'une « seule exception », et renvoie aux bonnes sections. Aucune autorisation nouvelle.
- HANDOFF du lot — from_scope: workflow ; to_scope: quality (`quality/doc-freshness`) ; status: accepté (accord utilisateur du 2026-12-19) ; files_touched: rappel de session, `feature-resume`, `business-knowledge`, `knowledge.sh`, miroir `audit-features`, `initiative-contract` ; pending: `QUALITY_GATE.md` (sujets 2 et 3) ; risks: retrait d'une option de script distribuée.

## 2026-12-25 — contrat de restitution raccourci

- Demande du mainteneur du 2026-12-25 (« Ok, on attaque tes préconisations »), lot « allègement rapide » : corps de `response-style.md` (+ miroir) réécrit, de 26 915 à 10 103 octets ; plafond ajouté au test.
- Projets installés : le fichier garde son chemin et les titres cités ailleurs ; la mise à jour ne demande rien, TFVC compris.
- HANDOFF du lot — from_scope: workflow ; to_scope: quality (`quality/gate-rapide`, `quality/review-evidence-gate`, `quality/touches-breadth-guard`), core (`core/dogfood-runtime-sync`, `core/starter-engine`, `core/tech-stack-presets`, `core/template-engine`) ; status: accepté (même demande) ; pending: liens fichiers-fiches à valider par le mainteneur ; risks: consigne utile perdue dans le raccourci.

## 2026-12-26 — confirmation avant de contredire une décision écrite

- Choix de Huy sur carte de décision : `.ai/agent/initiative-contract.md` (+ miroir) sépare « Décision écrite » (citer, puis attendre la confirmation) et « Autre règle » (appliquer et signaler).
- La couche `.ai/agent/` devient le module `contrats` (`core/noyau-et-modules`) ; une mise à jour la garde.

## 2026-12-27 — démarrer, répondre, travail important

- Plan 3.1, module 4 : condensé en six points, contrat complet, posture, contrat d'initiative et rappel raccourcis (+ copies du modèle) ; « Travail important » ajouté à l'index. Tableau du sort de chaque consigne : plan validé par Huy le 2026-12-27.
- Le rappel de tour ne répète plus la fiche obligatoire avant `feat:` : l'index et AGENTS.md la portent, le contrôle au commit la garantit.
- Phrases exigées changées dans `test-restitution-load-trigger.sh` : « Pas de récit de démarche » devient « On coupe le récit, jamais une preuve » ; « la matière absorbée, les appels restants et le coût de coordination » devient « décider s'il faut déléguer ». Plafonds abaissés à 1 900 et 7 200 octets.
- HANDOFF du lot — from_scope: workflow ; to_scope: core (`core/agents-md-shim-canonical`, `core/template-engine`) ; status: accepté (même plan) ; pending: essais « après ».
- Décision : premier ajustement après 26 essais — les réponses s'allongeaient (médiane 317 puis 427 mots, et 83 puis 159 pour une petite demande) — une réserve utile pourrait être coupée. « Seulement s'il y en a » au point 2, « une petite demande reçoit quelques lignes » et la règle de coupe d'avant reviennent. Plafonds du test : 2 000 et 7 300 octets.
- Essais après : 44, rapport `docs/benchmarks/reports/2026-12-27-repondre-apres.md`. Texte gardé ; longueur des réponses à surveiller.

## 2026-12-29 — limite de parité Codex : dire ce que le dépôt branche

- « Codex n'a pas de hook PreToolUse » devient « ai_context ne branche pas de hook PreToolUse pour Codex ».
- Essai réel du 2026-12-29 (Codex 0.154.0, `codex exec`, dossier jetable) : un hook avant commande est appelé avant
  chaque commande shell et son code 2 la refuse ; détail dans le cadrage
  `.docs/frames/2026-12-28-supervision-des-actions-agents.md`, « Essai réel de Codex ».
- Non vérifié : que ce hook puisse injecter l'annonce des fiches par chemin (aucun canal documenté,
  `.ai/workflows/codex-hooks-parity.md`).
- HANDOFF — from_scope: quality (`quality/review-evidence-gate`, lot 0 du cadrage) ; to_scope: workflow ; status: fait
  dans le même changement ; pending: aucun.
