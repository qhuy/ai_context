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

## 2026-06-01 12:33 — auto
- Fichiers modifiés :
  - copier.yml

## 2026-06-19 12:39 — auto
- Fichiers modifiés :
  - .ai/index.md
  - template/.ai/index.md.jinja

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
- Mesures réexécutées depuis `/Users/huy/Documents/Perso/ai_context` après édition : Python `len`, extraction du bloc entre marqueurs et comparaison avec `git show HEAD:.ai/agent/response-style.md` à HEAD `932965d42a78da7a6638fa120ec0ee359d19dfc7`. Condensé : 799 → 734 caractères Unicode, six copies identiques ; contrat complet : 5 820 → 6 706 caractères, incluant le protocole modèles/questions. La longueur du texte ne mesure ni la consommation facturée ni les effets du cache.
- Next : observer la lisibilité en conversation ; preuve live R1/R4 distincte de la conformité des copies. Implémentation intégrée sans commit ni push.

## 2026-09-07 — publication autorisée

- Accord explicite utilisateur pour commit et push. Le commit de restitution est séparé des modifications de recherche documentaire présentes dans le même dépôt.
- HANDOFF de documentation incidente vers core, quality et les autres fiches workflow couvrantes : présentation et questions communes, aucun changement des mécanismes d'installation, de routage ou de contrôle.
- Le contrôle strict du contenu préparé pour le commit exige ces journaux couvrants, même lorsque le contrôle du répertoire de travail passe. Ils sont complétés avant la nouvelle validation.
- Le premier contrôle de rendu a observé un checkpoint temporaire pendant une vérification parallèle. Ce fichier est nettoyé automatiquement ; le rendu est revérifié seul, sans modification du générateur.
