---
pilot_id: "2026-09-12-cout-execution-agents"
status: "active"
source: "Demande mainteneur (session 2026-09-12) : optimiser le coût d'exécution des agents sans perdre qualité, contrôles ni traçabilité. Cas concret : migration Bobv3 « Paramétrage > Séances »."
scope_primary: "workflow"
created_at: "2026-09-12"
updated_at: "2026-09-22"
active_item: "C1, C2, C3, C5, C6, C7"
active_question: "Les sept items du framework (C1 à C7) sont livrés. Tous restent en review, en attente de preuve live à observer sur des sessions réelles à venir. Les items B1 à B5, hors ai_context, n'ont pas été transmis aux dépôts consommateurs."
next_hint: "C1 est écrit dans .ai/agent/response-style.md et propagé. Preuve manquante : une session réelle où la frontière évite une délégation inutile ET une où elle en déclenche une. Les items B* vivent dans bob-cadrage / ticketing.apps, pas ici."
---

# Pilot 2026-09-12-cout-execution-agents — Coût d'exécution des agents

## Intention

Réduire la consommation de tokens des agents pilotés par ai_context sans diminuer
la qualité fonctionnelle, les contrôles de sécurité ni la traçabilité. L'audit part
d'un cas réel — la migration Bobv3 « Paramétrage > Séances » — et sépare ce qui
relève du framework générique de ce qui relève des skills de migration Bobv3.

## Résultat attendu

- Les règles du framework qui décident à chaque tâche (délégation, modèle, effort,
  contrat de sous-agent) sont fondées sur des grandeurs mesurées, pas déclarées.
- Le coût d'un lot est mesurable de façon reproductible, pour Claude et pour Codex,
  avec les deux conventions de comptage réconciliées.
- Aucune économie n'est annoncée en pourcentage sans avant/après à résultat et
  contrôles équivalents.

## Périmètre mesuré et réconcilié

**Lot Codex « Séances »** — `cwd=bob-cadrage`, 2026-08-25 → 2026-09-12, 94 rollouts
sélectionnés par correspondance de contenu, classés par `thread_source` :

| catégorie | rollouts | appels | entrée totale | dont cache | hors cache | sorties |
|---|---:|---:|---:|---:|---:|---:|
| `user` | 4 | 3 918 | 540 815 564 | 97,9 % | 11 566 412 | 1 355 346 |
| `subagent` | 28 | 4 666 | 631 866 661 | 98,0 % | 12 422 821 | 2 612 469 |
| `guardian_review` | 62 | 1 037 | 128 558 589 | 82,5 % | 22 458 109 | 143 227 |
| **total** | **94** | **9 621** | **1 301 240 814** | 96,4 % | **46 447 342** | **4 111 042** |

**Lot Claude** — session Desktop `34781297` (bob-cadrage, 2026-08-21 → 08-24,
47 tours, 36 subagents) : coordinateur `claude-fable-5` effort `max` (183 requêtes,
63 666 376 tokens de cache lu, 1 192 975 écrits, 226 023 sorties) ; délégués
`claude-sonnet-5` effort `max` (495 requêtes, 60 207 027 lus, 8 773 596 écrits,
2 251 927 sorties). Cette session **n'est pas** la migration : elle porte sur la
recherche par intention d'ai_context et ne fait que mentionner « Séances ».
Elle sert de lot de référence Claude, pas de mesure du chantier Bobv3.

### Pièges de comptage (vérifiés)

- **Claude** : le transcript écrit une ligne par bloc de contenu — 2 061 lignes
  pour 683 requêtes (**×3,02**). Et les lignes intermédiaires portent un
  `output_tokens` partiel : garder la première ligne sous-compte les sorties
  déléguées d'un facteur **8,4**. Dédup par `requestId` en gardant le **maximum**.
- **Codex** : somme des `usage` par appel = `thread_token_usage` cumulé, écart
  **+0,00 %**, zéro `response_id` dupliqué. Aucune dédup nécessaire.
- **Conventions incompatibles** : chez OpenAI `input_tokens` **inclut**
  `cached_input_tokens` ; chez Anthropic `cache_read_input_tokens` est un champ
  séparé. Additionner sans normaliser produit un chiffre faux.
- **Aucune conversion monétaire** : les tarifs `gpt-6-astra` / `gpt-5.6-sol` /
  `codex-auto-review` ne sont pas connus de l'agent et ne sont pas inventés.

### Mécanismes de coût identifiés

- **M1 — threads courts à cache froid.** Les 62 `guardian_review` (évaluateurs
  automatiques d'actions) tiennent 82,5 % de cache contre 98 % ailleurs :
  **48 % des entrées hors cache pour 11 % des appels**, soit 21 657 tokens hors
  cache par appel contre ~2 800 ailleurs. Propriétaire : harnais Codex. Aucun
  équivalent observé côté Claude.
- **M2 — contexte gonflé par les sorties d'outils.** Les 4 coordinateurs Codex ont
  ingéré 25,4 M caractères de sorties (`exec` 56 %, `js` navigateur 43 %) ;
  113 compactions. Côté Claude, `Bash` rend 881 caractères par appel et `Read`
  2 257 — 6 à 10× moins.
- **M3 — réglages hauts par défaut.** `~/.codex/config.toml` : `gpt-6-astra` /
  `high` global ; `ultra` sur 54 tours ; 37 tours de délégués sur le barreau cher.
  Côté Claude, coordinateur **et** 36 délégués à effort `max`.
- **M4 — coordination plus chère que le résultat.** Sur le lot Claude, les
  briefings de délégation pèsent 147 625 caractères écrits pour 39 636 rendus
  (**3,7:1**), et chaque délégué réécrit **22 936 tokens** de contexte de départ
  avant de travailler.

### Ce que la mesure infirme

- La délégation n'est pas le poste principal : les délégués tiennent 98 % de cache,
  167 appels chacun côté Codex, et portent l'essentiel du travail.
- La duplication d'instructions n'est pas un levier : le condensé chargé deux fois
  coûte ~0,06 $ sur le lot Claude ; l'ensemble de ce qu'ai_context injecte d'office
  pèse ~2 % du préfixe fixe Claude et ~8 % du prompt froid d'un guardian.
- La réutilisation des résultats de checks n'est pas un levier dans ce dépôt :
  `aic ship` prend 23 s et rend 2 738 caractères.

## Carte des sujets

| ID | Sujet | Statut | Scope probable | Route | Preuve attendue |
|---|---|---|---|---|---|
| C1 | Frontière de délégation fondée sur matière absorbée × appels restants × coût de coordination ; regrouper plutôt que fragmenter | review | workflow | fix (`workflow/agent-behavior`) | règle écrite et propagée ; session réelle où la frontière évite une délégation inutile et une où elle en déclenche une |
| C2 | Échelle d'effort à côté de l'échelle de modèle (Claude `low…max`, Codex `low…ultra`) ; délégués un cran sous le coordinateur | review | workflow | fix (`workflow/agent-behavior`) | table présente ; une délégation réelle lancée sous le niveau du coordinateur ; `ecosystem-usage-watch` produit un item « effort » |
| C3 | Borner les sorties de commande avant lecture ; l'agent qui tient une sortie volumineuse la résume | review | core (`dogfood-runtime-sync`, HANDOFF documentaire) | fix | caractères par appel `exec`/`Bash` sur un lot suivant |
| C4 | Mode autonome : classes d'actions pré-autorisées, points de contrôle, budget d'appels (lot 4 déjà en « Hors périmètre » d'`agent-behavior`) | triage | workflow | reprise de lot, pas de nouvelle fiche (B0) | nombre d'évaluations automatiques pour 100 actions |
| C5 | Contrat sous-agent : briefing par pointeurs, pas de recopie ; pas de relecture de contrôle sauf preuve manquante ou check rouge | review | workflow | fix (`subagent-contract`) | ratio briefing/résultat < 1 sur un lot suivant |
| C6 | Mesure par lot : `usage-report.sh` (Claude) + `codex-usage.sh` (Codex), exposés par `aic usage-claude`/`aic usage-codex` | review | product (`agent-efficacy-benchmark`) + core (`aic-surface-canonical`, ajout additif) | feature-update | tableau reproduit sur les deux lots déjà mesurés, aucun tarif inventé |
| C7 | Invalidation explicite des preuves : `executed-and-verified` reste valable tant que le delta couvert n'a pas bougé | review | workflow | docs (`evidence-discipline`) | clause présente ; reprise par B3 |
| C8 | Dédoublonner le condensé entre `AGENTS.md` et l'output style | dropped | — | dropped | mesuré à ~0,06 $ par lot : hygiène, pas levier |
| C9 | Cache des résultats de checks dans `aic ship` | dropped | — | dropped | 23 s / 2 738 caractères : coût négligeable |
| B1 | Sortir le navigateur du coordinateur (`bobv3-migrate-menu` § navigateur partagé) | handoff | hors ai_context | handoff bob-cadrage | caractères `js` dans le thread coordinateur |
| B2 | Réduire le chargement à froid par sous-agent : `AGENTS.md` 1,8 k + `.ai/index.md` 6,5 k + skill canonique 20,1 k + `browser-parity.md` 9,7 k ≈ 10 k tokens × 28 agents | triage | hors ai_context | handoff ticketing.apps | préfixe froid du premier appel d'un sous-agent |
| B3 | Remplacer la re-vérification systématique du coordinateur par C7 | handoff | hors ai_context | handoff bob-cadrage | appels `exec` du coordinateur par page migrée |
| B4 | Réglages modèle/effort : barreau bas pour les délégués, `ultra`/`max` réservés | handoff | hors ai_context | manual | distribution modèle/effort d'un lot suivant |
| B5 | Politique d'approbation du mode autonome (M1) | triage | hors ai_context | manual + C4 | évaluations automatiques pour 100 actions |

Statuts : `inbox`, `triage`, `validated`, `blocked`, `handoff`, `doing`, `review`, `done`, `dropped`.

Routes : `feature`, `fix`, `docs`, `refactor`, `chore`, `diagnose`, `handoff`, `manual`, `dropped`.

## Question active

Contexte affiché :

- C1 à C7 sont livrés côté framework et restent en review, en attente de preuve live (voir `active_question`) ; B1 à B5 vivent dans les dépôts consommateurs. Réaligné le 2026-09-22 : « restent ouverts » avait été lu comme des items à instruire, ce qui a produit une proposition redondante (cf. `workflow/agent-behavior`, historique 2026-09-22).
- B0 (`.ai/guardrails.md` § Budget méta-process) gèle les nouvelles fiches `workflow/*` :
  tout item C doit reprendre une fiche existante, jamais en créer une.

Question à traiter maintenant :

- Après validation de C1 en usage réel : ouvrir C2 (échelle d'effort, même fiche) ou
  C6 (mesure par lot, rouvre `product/agent-efficacy-benchmark`) ?

## Décisions actées

| Date | Item | Décision | Raison | Suite |
|---|---|---|---|---|
| 2026-09-12 | périmètre | Le lot mesuré d'abord (`34781297`) n'est pas la migration Bobv3 ; il reste comme lot de référence Claude | Session Claude Desktop portant sur la recherche par intention, mentionnant « Séances » sans être le chantier | Lot Codex mesuré séparément et classé par `thread_source` |
| 2026-09-12 | C8, C9 | Abandonnés | Mesurés comme négligeables (~0,06 $ ; 23 s) | Ne pas rouvrir sans mesure contraire |
| 2026-09-12 | C1 | Réécrire la frontière de délégation sur trois variables mesurées, sans supprimer le déclenchement avant chaque tâche acquis le 2026-09-11 | La règle livrée déclenchait sur « un fichier est écrit » — critère qui ignore les deux variables qui décident du coût | Livré dans `workflow/agent-behavior` |
| 2026-09-12 | C2 | Deux tables (modèle, niveau), délégué un cran sous le coordinateur, `max`/`ultra` réservés | Réglage haut partout : coordinateur et 36 délégués à `max` côté Claude, `high` global + `ultra` sur 54 tours côté Codex ; rien n'arbitrait le niveau | Livré dans `workflow/agent-behavior` ; révision routée sur `ecosystem-usage-watch` |
| 2026-09-12 | C6 | Scripts promus sous `.ai/scripts/` + miroirs template, routés `aic usage-claude`/`usage-codex` (niveau interne) | Outil déjà écrit et vérifié dans le scratchpad de session, disparaissait à sa fermeture ; c'est exactement le leading indicator de `product/agent-efficacy-benchmark` | Livré ; distinction tracée entre l'outil de mesure générique et le protocole avec/sans ai_context de `tests/bench/`, non livré |
| 2026-09-12 | C3, C5, C7 | Bornage des sorties dans le Pack A et le reminder ; sections Briefing et Relecture dans `subagent-contract` ; § Réutilisation d'une preuve dans `evidence-discipline` | Trois faces du même mécanisme : limiter ce qui entre dans le contexte du coordinateur et ne pas repayer ce qui est déjà prouvé | Livrés ; C3 coûte +133 caractères par tour (1606 → 1739), amorti au premier dump évité |
| 2026-09-12 | B1, B3, B4 | Transmis à bob-cadrage | Rétro Stade côté consommateur : navigateur tenu par un worker dédié, re-vérification remplacée par l'invalidation sélective (C7), délégués un cran sous le coordinateur ; règles écrites dans le skill, preuve live attendue sur la prochaine migration | B2 reste à transmettre à ticketing.apps ; B5 attend C4 |
| 2026-09-12 | skills | Aucun nouveau skill | B0 gèle le méta-process ; les items sont des règles ou de l'outillage, pas des points d'entrée conversationnels | Réexaminer seulement si C4/B5 devient un protocole rejoué |

## Handoffs

```text
HANDOFF
  from_scope: workflow
  to_scope: hors ai_context (bob-cadrage, ticketing.apps)
  status: B1, B3, B4 transmis à bob-cadrage le 2026-09-12 (fiche workflow/bobv3-migration-browser-parity, skill bobv3-migrate-feature, règles écrites non mesurées) ; B2 à transmettre à ticketing.apps ; B5 en triage
  files_touched: []
  pending: [B2, B5]
  risks: ["M1 et M2 portent le poids le plus lourd du lot Codex et ne sont pas gouvernés par le framework"]
```

```text
HANDOFF
  from_scope: workflow
  to_scope: core + product
  status: exécuté, confirmé par l'utilisateur (go, 2026-09-12)
  files_touched:
    - .ai/scripts/usage-report.sh
    - .ai/scripts/codex-usage.sh
    - template/.ai/scripts/usage-report.sh.jinja
    - template/.ai/scripts/codex-usage.sh.jinja
    - .ai/scripts/aic.sh (+ template)
    - tests/unit/test-surface-manifest.sh
    - .docs/features/product/agent-efficacy-benchmark.md (+ worklog)
    - .docs/features/core/aic-surface-canonical.worklog.md
    - .docs/features/core/dogfood-runtime-sync.worklog.md
  pending: []
  risks: ["l'outil mesure une session/rollout quelconque, pas le protocole avec/sans ai_context de tests/bench/ — distinction tracée dans la fiche"]
```

## Suivi d'exécution

| Item | Action liée | Owner | Statut | Validation |
|---|---|---|---|---|
| C1 | `.ai/agent/response-style.md` § Frontière de délégation + condensé propagé + miroirs template | workflow/agent-behavior | review | `check-shims`, `check-dogfood-drift` |
| C2 | `.ai/agent/response-style.md` § Échelle de coût : seconde table des niveaux + règles + condensé | workflow/agent-behavior | review | `check-shims`, `check-dogfood-drift` |
| C3 | `.ai/reminder.md` + `.ai/index.md` (Pack A) : borner une sortie avant de la lire | core/dogfood-runtime-sync | review | `measure-context-size` 1606 → 1739 caractères |
| C5 | `.ai/workflows/subagent-contract.md` : sections Briefing et Relecture après délégation | workflow/subagent-contract | review | `check-ai-references`, `check-dogfood-drift` |
| C7 | `.ai/workflows/evidence-discipline.md` : § Réutilisation d'une preuve | workflow/evidence-discipline | review | `check-ai-references`, `check-dogfood-drift` |
| C6 | `.ai/scripts/usage-report.sh`, `.ai/scripts/codex-usage.sh` + miroirs + routage `aic.sh` | product/agent-efficacy-benchmark, core/aic-surface-canonical | review | `check-shims`, `check-dogfood-drift`, `test-surface-manifest.sh` |

### Mesure du 2026-12-02 (session Claude Code `038f7538` du dépôt consommateur bob-cadrage)

Origine : script `bash .ai/scripts/usage-report.sh --lot <session.jsonl>` et comptage `jq` des transcripts des sous-agents ; 1 session principale Opus, 30 sous-agents Sonnet, 2 007 requêtes. Pondération : lecture en cache ×0,1, écriture en cache ×2, sortie ×5. Les chiffres ont été re-mesurés le 2026-12-02 à 16 h 01 (CET), sur le poste du mainteneur, à partir de transcripts qui restent hors dépôt (session `038f7538` de bob-cadrage ; session du coordinateur `fd919368`). Les valeurs valent à l'heure de la mesure : la session mesurée appartient à un autre dépôt et peut encore grandir. Les re-mesures ont donné exactement les valeurs du tableau.

Preuve recalculable depuis le dépôt (ajoutée le 2026-12-02 après la relecture croisée de Codex) : `.docs/pilots/2026-12-02-extrait-mesure-delegation.md` porte l'extrait chiffré sans texte (une ligne par requête), sa commande d'extraction et une commande de recalcul par repère ; le recalcul redonne toutes les valeurs du tableau ci-dessous. Commandes d'origine, gardées pour l'historique (le script `mesure-delegation.sh` était un utilitaire de session, non versionné) :

```bash
bash mesure-delegation.sh "$PWD" 038f7538.jsonl fd919368.jsonl
# 1. compteurs par modèle et rôle, pondérés (lecture en cache x0,1 ; écriture x2 ; sortie x5)
bash .ai/scripts/usage-report.sh --lot 038f7538.jsonl
# 2. par sous-agent (jq sur <session>/subagents/*.jsonl) : requêtes uniques par requestId,
#    contexte = cache_read_input_tokens + cache_creation_input_tokens ;
#    premier appel, maximum, appel où 250 000 est franchi
jq -r 'select(.type=="assistant" and .message.usage) | [.requestId, (.message.usage.cache_read_input_tokens//0), (.message.usage.cache_creation_input_tokens//0)] | @tsv'
# 3. premier appel de la session du coordinateur (session séparée)
jq -c 'select(.type=="assistant" and .message.usage) | {modele:.message.model, lus:.message.usage.cache_read_input_tokens, ecrits:.message.usage.cache_creation_input_tokens}' fd919368.jsonl | head -1
```

Résultats obtenus : 30 sous-agents Sonnet et 1 794 appels ; 2 007 requêtes réelles au total ; démarrage d'un sous-agent 28 985 lus + 46 415 écrits ; session séparée 47 664 lus + 42 192 écrits ; relecture 44,5 M sur 67,4 M pondérés (66 %) ; 14 agents sur 30 au-delà de 250 000, historique maximal 590 346 ; les cinq agents aux plus nombreux appels portent 52 % de la relecture ; seuil franchi entre le 25ᵉ et le 58ᵉ appel (médiane 38ᵉ) ; 363 670 jetons écrits sur les deux appels du changement de modèle. Aucun écart avec les valeurs du contrat, des fiches et du CHANGELOG.

| Repère | Valeur |
|---|---|
| Démarrage d'un sous-agent (avant sa première action) | environ 75 000 jetons : 28 985 lus en cache et 46 415 écrits en moyenne |
| Démarrage d'une session séparée | environ 90 000 jetons : 47 664 lus, 42 192 écrits |
| Relecture de son propre historique, part du coût pondéré des agents | 66 % (44,5 M sur 67,4 M) |
| Agents ayant dépassé 250 000 jetons d'historique | 14 sur 30, le plus long 590 346 ; les cinq plus longs portent 52 % de la relecture |
| Franchissement du seuil, en nombre d'appels (14 agents, une seule session) | entre le 25ᵉ et le 58ᵉ appel, médiane au 38ᵉ : repère estimatif, pas un seuil |
| Deux appels après un changement de modèle en cours de session | 363 670 jetons écrits |

Conséquences : le repère « 23 000 tokens » du 2026-09-12 est périmé (remplacé dans `response-style.md`, à re-mesurer) ; le ratio « 3,7 fois » du briefing n'est pas re-mesuré ; plafond d'historique d'environ 250 000 jetons dans `subagent-contract.md` (Hypothèse : le seuil vient d'une seule session).

## Validation de clôture

- Tous les items sont `done`, `dropped`, `handoff` ou explicitement reportés.
- Aucun pourcentage d'économie n'est publié sans avant/après à résultat et contrôles
  équivalents, mesuré par l'outillage de C6.
- Les items B ont été transmis aux dépôts consommateurs ou explicitement abandonnés.

## Next hint

C1 est écrit et propagé ; la preuve live manque. Observer deux sessions réelles :
une où la frontière évite une délégation que l'ancienne règle aurait déclenchée
(petit fichier écrit depuis ce qui est déjà lu), une où elle en déclenche une
(exploration large tôt dans la session). Consigner dans le worklog d'`agent-behavior`.
Le protocole d'avant/après Codex (même page migrée deux fois, à résultat
`executed-and-verified` égal) reste à lancer et coûte de l'argent réel : demander
l'accord avant.
