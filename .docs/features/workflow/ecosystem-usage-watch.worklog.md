# Worklog — workflow/ecosystem-usage-watch

## 2026-08-20 — création et implémentation du contrat

- Origine : la veille Claude/Codex était techniquement pertinente mais ne challengait pas les trous d'usage ni les nouveaux workflows IA dans les fonctions de l'entreprise.
- Décision : conserver le socle technique et ajouter une quatrième piste obligatoire couvrant tâches, décisions, handoffs, adoption et gouvernance métier.
- Discipline de preuve : séparation explicite entre capacité technique, workflow observé et gain mesuré ; une case study fournisseur reste un signal.
- Contractualisation : matrice de couverture métiers, fiche structurée par cas d'usage, expérience falsifiable, plafond global de douze items et routage `aic-frame` / `aic-pilot`.
- Profondeur maîtrisée : balayage de toutes les fonctions, puis au plus deux approfondissements tournants selon signal, risque ou ancienneté ; populations terrain, contributeur, expert, manager et direction rendues visibles.
- Limite : aucun rapport réel n'est produit dans ce chantier ; la feature reste en phase `review` jusqu'à une exécution web sourcée et challengée.

## 2026-08-20 — HANDOFF workflow → product

- Surface partagée : `README.md`, possédée par `product/readme-positioning`.
- Demande : exposer les deux routines mainteneur versionnées — audit interne et veille externe — sans modifier la promesse ni le quickstart.
- Décision : ajout documentaire minimal dans la section Documentation ; la feature produit reste `done` et le workflow `ecosystem-usage-watch` porte le nouveau contrat.
- Validation attendue : liens valides, freshness des deux fiches et checks documentaires.

## 2026-08-20 — validation structurelle

- `check-feature-docs --strict workflow/ecosystem-usage-watch` et `check-features --no-write` : PASS.
- `check-feature-coverage --strict` : 118/118 fichiers couverts après les deux lots.
- `check-feature-freshness --worktree --strict` et `check-ai-references` : PASS.
- La feature reste en `review` : la preuve manquante est volontairement un premier rapport réel, sourcé avec accès web, pas un check statique supplémentaire.

## 2026-09-01 — premier rapport réel
- Intent : première exécution du prompt recentré (critère de sortie de `review`, moitié 1/2).
- Fichiers/surfaces : docs/veille/reports/VEILLE-2026-09-01.md (nouveau), .ai/native-context-support.tsv + miroir template (lignes claude/cursor rafraîchies).
- Résultat : fenêtre 2026-08-25→2026-09-01 (7 jours, pas de baseline), 4 items retenus / 11 écartés motivés, verdict OPPORTUNITÉ mineure. Fait décisif : lecture native AGENTS.md fermée sans implémentation, notre shim = pattern officiel de la doc memory.
- Validation : sources primaires datées + consultées dans le rapport ; surfaces ancrées prouvées par rg à HEAD (hooks Claude ×4, Codex ×2) ; parité TSV runtime/template par copie (diff vide).
- Next : revue critique de la couverture du rapport (moitié 2/2 du critère de sortie de review), puis réponse du mainteneur à la question V1 (collapse path).

## 2026-09-01 — recentrage veille technique
- Intent : adopter et shipper la passe du 2026-08-25 restée non commitée — retrait de la piste D « Usages IA et fonctions de l'entreprise », prompt recentré sur trois pistes techniques (Claude, Codex, standards).
- Fichiers/surfaces : docs/veille/WATCH_PROMPT.md (recentrage, −114 lignes nettes sur le delta global), README.md (2 lignes reformulées, couverture incidente journalisée côté product/readme-positioning), fiche mise en cohérence (titre, résumé, périmètre, invariants, décisions, contrats, validation, risques).
- Décision : pivot confirmé par le mainteneur le 2026-09-01 ; l'entrée append-only du 2026-08-20 supprimée par la passe est restaurée depuis HEAD ; id historique conservé, retrouvabilité par keywords.
- Validation : check-features, check-feature-docs --strict workflow/ecosystem-usage-watch, check-feature-freshness --staged --strict au commit.
- Next : première exécution réelle du prompt recentré (critère de sortie de review inchangé).

## 2026-08-20 — correction après revue applicative

- Finding mineur : le prompt demandait de réparer ses points d'entrée externes déplacés, mais la section Non-goals semblait limiter toute écriture hors rapport au seul registre TSV.
- Correction : liste exhaustive des trois écritures autorisées — rapport, registre TSV, et prompt uniquement pour réparer un point d'entrée.
- Aucun changement du périmètre de veille ni des critères de sélection.

## 2026-09-10 — review / échelle de coût des modèles câblée à la routine

- Origine : lot `workflow/agent-behavior` du jour (échelle de coût des modèles dans `.ai/agent/response-style.md`). Question posée : rendre la liste évolutive sans la coder en dur.
- Constat prouvé qui motive le câblage : le filtre de pertinence écartait « sortie de modèle sans changement d'API ni de prix » (`docs/veille/WATCH_PROMPT.md:117` avant édition). Un modèle sorti sur un palier tarifaire existant aurait donc été jeté alors qu'il ajoute un barreau à l'échelle — exactement le signal qui périme la table.
- Alternative écartée : registre `.ai/models-cost.tsv` + script de contrôle. `features-for-path.sh` place `.ai/*.tsv` et `.ai/scripts/check-*.sh` sous `core/dogfood-runtime-sync` et `core/agents-md-native-collapse-path` ⇒ HANDOFF vers `core`, fichier runtime neuf, script neuf, miroirs et câblage de gate, pour une table de cinq lignes qui bouge quelques fois par an. Reste ouvert si la table grossit.
- Faisabilité d'une table réellement dynamique, vérifiée avant de choisir : `GET /v1/models` renvoie `id`, `display_name`, `created_at` et, depuis mars 2026, `max_input_tokens`, `max_tokens`, `capabilities` — **aucun champ tarifaire** (skill `claude-api`, § Other API Surfaces). Ni `claude` ni `codex` n'exposent de sous-commande de listing (`--help` des deux). Aucun script de `.ai/scripts/` ne fait de réseau (`rg "curl|wget|https://api\."` : 0 résultat). Conclusion : la détection d'une sortie est automatisable, le classement d'un barreau ne l'est pas — il reste un arbitrage.
- Édits `docs/veille/WATCH_PROMPT.md` : critère de pertinence « déplace un barreau » ajouté par symétrie avec celui du TSV ; ligne « écarte sans discussion » assortie du carve-out (sans effet sur un barreau) ; ligne dans la carte des surfaces impactables ; axe (d) élargi à l'état de l'échelle ; liste limitative des écritures hors rapport des NON-GOALS étendue à la section de l'échelle ; quatrième sortie obligatoire décrivant la mise à jour, la parité template, l'interdiction de toucher au condensé et le traitement d'un modèle sous plancher.
- Fiche : `touches_shared` += `.ai/agent/response-style.md` et son miroir template ; échelle déclarée second livrable direct ; carve-out inscrit en Hors périmètre pour lever la contradiction avec « pas de relais d'actualité IA générique (modèles…) » ; ligne Décisions « adversarial au hype » alignée sur le nouveau texte du prompt.
- `docs/veille/**` n'a pas de miroir sous `template/` (`ls template/docs/veille` : absent) : aucune parité à appliquer sur ce fichier.
- État : delta non commité. Next inchangé pour cette fiche : revue critique de couverture du rapport VEILLE-2026-09-01 pour sortir de `review`.

## 2026-10-04 — couverture incidente (workflow/aic-dev-skill)

`docs/veille/WATCH_PROMPT.md` : le décompte des skills `aic-*` surveillés passe de 10 à 11. Le périmètre de la veille, ses sources et son format ne changent pas.
