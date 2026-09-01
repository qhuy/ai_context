---
id: ecosystem-usage-watch
scope: workflow
title: Veille écosystème agents
status: active
type: workflow
description: "Cadre une veille hebdomadaire technique : delta externe daté (Claude, Codex, standards), traduction en impacts fichier:ligne et triage routé vers frame/pilot."
depends_on:
  - workflow/aic-pilot
  - workflow/evidence-discipline
touches:
  - docs/veille/**
  - .docs/features/workflow/ecosystem-usage-watch.md
  - .docs/features/workflow/ecosystem-usage-watch.worklog.md
touches_shared:
  - README.md
  - .ai/native-context-support.tsv
product: {}
keywords:
  - veille hebdomadaire technique
  - delta externe daté
  - rapport hebdomadaire daté
  - entrée autoritaire WATCH_PROMPT.md
  - classes appliquer instrumenter surveiller retirer
  - parité Claude Codex asymétrie hooks
  - candidat au retrait natif
  - piste usages métiers retirée
  - recentrage veille sans radar des usages
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: true
    rollout: false
    observability: false
progress:
  phase: review
  step: "premier rapport réel produit (VEILLE-2026-09-01) ; revue critique de couverture restante"
  blockers: []
  resume_hint: "Relire docs/veille/reports/VEILLE-2026-09-01.md en critique (couverture des trois pistes, qualité des ancrages) pour sortir de review ; question V1 (collapse path) en attente de décision mainteneur."
  updated: 2026-09-01
---

# Veille écosystème agents

## Résumé

Cette feature cadre une veille hebdomadaire strictement technique : produire le delta externe daté depuis le dernier rapport (Claude/Anthropic, Codex/OpenAI, standards transverses), traduire chaque signal crédible en impact ancré sur une surface réelle du dépôt (`fichier:ligne`), puis trier et router vers la machinerie existante (`aic-frame`, `aic-pilot`) sans devenir une revue d'actualité ni une roadmap parallèle. Le radar des usages IA par fonction de l'entreprise, ajouté le 2026-08-20, a été retiré du périmètre le 2026-09-01 (recentrage confirmé par le mainteneur).

## Objectif

Éviter qu'`ai_context` devienne techniquement daté : détecter tôt ce qui casse, ce qui déprécie, ce qui change l'économie du contexte, et ce que les agents offrent désormais nativement — donc ce que le dépôt peut supprimer. La routine filtre le hype : une annonce sans conséquence sur une surface nommée du dépôt n'est pas un finding.

## Périmètre

### Inclus

- Veille datée sur trois pistes obligatoires : Claude/Anthropic (piste A), Codex/OpenAI (piste B), standards transverses `AGENTS.md`/MCP et agents tiers du TSV (piste C).
- Carte des surfaces impactables re-vérifiée à HEAD (hooks, skills, output style, shims, scripts d'enforcement, template Copier), jamais recopiée.
- Filtre de pertinence adversarial au hype et traduction de chaque item retenu en impact `fichier:ligne` + classe (`APPLIQUER`, `INSTRUMENTER`, `SURVEILLER`, `RETIRER`).
- Mise à jour de `.ai/native-context-support.tsv` (livrable direct de la veille).
- Axes imposés : ruptures/dépréciations, parité Claude/Codex, standards, économie de contexte, pratiques, sécurité, DX consommateur, candidats au retrait.
- Routage des constats retenus vers `aic-frame` (intention unique) ou `aic-pilot` (paquet).

### Hors périmètre

- Radar des usages IA et fonctions de l'entreprise (ancienne piste D) : retiré du périmètre le 2026-09-01 ; si le besoin réapparaît, il renaît comme routine distincte avec sa propre fiche.
- Auditer le code interne ; cette responsabilité reste à `docs/audit/REVIEW_PROMPT.md`.
- Implémenter les constats ou créer leurs fiches feature pendant la veille.
- Relayer l'actualité IA générique (modèles, benchmarks, levées de fonds, concurrents).
- Produire un rapport sans accès web et sans sources datées.

### Granularité / nommage

La fiche couvre le contrat récurrent de veille et son format de sortie. Chaque évolution issue d'un rapport conserve sa propre route et, si nécessaire, sa propre fiche dans le scope qui la possède. L'id historique `ecosystem-usage-watch` est conservé malgré le recentrage (pas de renommage rétroactif) ; la retrouvabilité du vocabulaire « usages » passe par `keywords`.

## Invariants

- Les trois pistes A, B et C sont toutes parcourues ; `RAS` ou « vu et écarté » est une conclusion valide.
- Tout finding s'appuie sur une source primaire datée (URL + date de publication + date de consultation) et une surface du dépôt réellement lue ; « le projet ne fait pas X » se prouve par recherche ciblée.
- Chaque item retenu est évalué sur les deux agents ; un item qui creuse ou comble l'asymétrie Claude/Codex le dit explicitement.
- Plafond de douze items retenus ; le rapport ne crée pas de roadmap parallèle : les actions passent par le routage existant.
- Une semaine calme produit un rapport court au lieu d'items artificiels.

## Décisions

- 2026-09-01 : recentrage — la piste usages sort du prompt ; la veille redevient purement technique (passe rédigée le 2026-08-25, confirmée par le mainteneur).
- Un seul prompt autoritaire versionné (`WATCH_PROMPT.md`) ; l'améliorer se fait en éditant ce fichier, jamais le rapport produit.
- Adversarial au hype : sortie de modèle sans changement d'API ni de prix, benchmarks et annonces d'entreprise sont écartés sans discussion.
- Les retours fournisseurs et billets tiers restent des signaux pour aller chercher la source primaire — jamais des preuves.
- L'axe « simplification et retraits » est obligatoire : chaque tour cherche un candidat au retrait rendu natif par les agents.
- Garder la veille non implémentante ; `aic-frame` traite une intention et `aic-pilot` un paquet transverse.

## Comportement attendu

À chaque exécution hebdomadaire, l'agent lit le dernier rapport (date de coupe, baseline, « vu et écarté »), fixe sa fenêtre, parcourt les trois pistes, passe chaque item au filtre de pertinence, ancre les items retenus sur des surfaces vérifiées à HEAD et produit au plus douze items. Le rapport livre TL;DR avec verdict (`RUPTURE` / `OPPORTUNITÉ` / `RAS`), tableau du delta classé, top 3 actionnable, ruptures datées, état de parité Claude/Codex, « vu et écarté », delta vs rapport précédent et au plus une question décisionnelle au mainteneur.

## Contrats

- **Entrée autoritaire** : `docs/veille/WATCH_PROMPT.md`.
- **Baseline** : dernier fichier daté sous `docs/veille/reports/`; à défaut, fenêtre annoncée de sept jours.
- **Sortie** : `docs/veille/reports/VEILLE-AAAA-MM-JJ.md`.
- **Écriture directe supplémentaire** : `.ai/native-context-support.tsv` seulement lorsque la vérification change ou rafraîchit une preuve ; appliquer la parité template si un miroir existe.
- **Classes** : `APPLIQUER`, `INSTRUMENTER`, `SURVEILLER`, `RETIRER`.
- **Preuve technique** : URL canonique, date de publication, date de consultation et impact `fichier:ligne` ou absence prouvée par recherche ciblée.
- **Routage** : `aic-frame` pour une intention cohérente ; `aic-pilot` pour plusieurs constats ou scopes.

## Validation

- Le prompt contient les trois pistes obligatoires, la carte des surfaces impactables, le filtre de pertinence et les huit axes (ruptures → retraits).
- Le format de rapport distingue delta classé, top 3, parité Claude/Codex, « vu et écarté » et delta vs rapport précédent.
- `bash .ai/scripts/check-feature-docs.sh --strict workflow/ecosystem-usage-watch` passe.
- `bash .ai/scripts/check-features.sh --no-write` passe.
- `bash .ai/scripts/check-feature-coverage.sh --strict` associe `docs/veille/**` à cette fiche.
- Critère de sortie de `review` : un premier rapport réel, sourcé avec accès web, respecte le contrat et fait l'objet d'une revue critique de sa couverture.

## Risques

- Le retrait de la piste usages recrée l'angle mort qui avait motivé son ajout le 2026-08-20 (idées d'usage non détectées) ; accepté par décision mainteneur — le besoin, s'il revient, prend une routine distincte.
- Les retours fournisseurs peuvent surévaluer les gains ; ils restent des signaux jusqu'à source primaire.
- Le plafond de douze items et la section « vu et écarté » rendent visibles les arbitrages de largeur ; un rapport gonflé reste un échec de la veille.
- Le prompt seul ne prouve pas la qualité de la routine ; la feature reste en `review` jusqu'au premier rapport réel.

## Cross-refs

- `workflow/aic-pilot` : reçoit les paquets de constats transverses sans créer de feature globale.
- `workflow/evidence-discipline` : impose la distinction entre preuve, hypothèse et point à vérifier.
- `product/readme-positioning` : reste propriétaire de `README.md`; le lien vers la routine est un HANDOFF documentaire, pas un changement de positionnement.

## Historique / décisions

- 2026-08-20 — Création après challenge de la veille technique : le cas d'usage « détecter les trous et nouveaux usages IA dans tous les métiers » n'était pas couvert par le prompt initial.
- 2026-08-20 — Prompt étendu aux fonctions d'entreprise, aux handoffs, à la preuve de gain et aux expériences mesurables. Phase `review` conservée jusqu'à une première exécution réelle.
- 2026-08-25 — Passe de recentrage rédigée dans le working tree (piste D retirée du prompt, README raccourci) mais restée non commitée et non journalisée pendant une semaine.
- 2026-09-01 — Pivot confirmé par le mainteneur et shippé : la veille redevient purement technique (trois pistes), titre et fiche mis en cohérence, entrée append-only du 2026-08-20 restaurée dans `product/readme-positioning`. Id historique conservé, retrouvabilité par `keywords`.
- 2026-09-01 — Premier rapport réel produit (`VEILLE-2026-09-01.md`) : 4 items retenus, verdict OPPORTUNITÉ mineure ; TSV rafraîchi (claude → evidence doc memory, cursor re-vérifié) avec miroir synchronisé. Reste la revue critique de couverture pour sortir de `review`.
