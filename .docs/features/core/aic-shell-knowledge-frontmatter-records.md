---
id: aic-shell-knowledge-frontmatter-records
scope: core
title: Lire toutes les fiches knowledge d'un hub en une passe (capacité aic-shell)
status: done
type: contract
capabilities:
  - aic-shell/knowledge-frontmatter-records
description: "Capacité shell qui lit le frontmatter de toutes les fiches d'un hub knowledge en un seul passage, avec les règles de lecture du contrat knowledge, et contrôle leur YAML en un seul appel à yq."
depends_on: []
touches:
  - .ai/scripts/_knowledge.sh
touches_shared:
  - template/.ai/scripts/_knowledge.sh.jinja
  - tests/unit/test-knowledge-source-contract.sh
product: {}
keywords:
  - lire toutes les fiches knowledge en une passe
  - recherche du hub lente sur un gros hub
  - enregistrement par fiche knowledge
  - contrôle yaml groupé avec repli fiche par fiche
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: true
    ux: false
    api_contract: true
    rollout: false
    observability: false
progress:
  phase: done
  step: "capacité déclarée le 2026-11-26 à la demande de la relecture croisée Codex ; consommée par build-knowledge-index.sh et check-knowledge.sh"
  blockers: []
  resume_hint: "aucune action immédiate"
  updated: 2026-11-26
---

# Lire toutes les fiches knowledge d'un hub en une passe (capacité aic-shell)

## Résumé

`knowledge_collect_records` dans `.ai/scripts/_knowledge.sh` lit en un seul awk
le frontmatter de toutes les fiches d'un hub knowledge et rend un
enregistrement par fiche. Elle remplace un appel de lecteur par champ et par
fiche, qui coûtait une centaine de processus par fiche (recherche du hub :
94,2 s pour 1 000 règles avant, 2,4 s après).

## Objectif

Donner aux scripts du contrat `core/knowledge-source-contract` une lecture
rapide et unique des fiches knowledge, sans changer une seule valeur lue ni un
seul verdict de validation.

## Périmètre

### Inclus

- `knowledge_extract_records`, `knowledge_add_yaml_state`,
  `knowledge_collect_records`, `knowledge_split_record`,
  `knowledge_validate_record` et l'interface `knowledge_validate_file`.

### Hors périmètre

- Le schéma, l'index et la validation métier du hub : `core/knowledge-source-contract`.
- La lecture des fiches feature : `aic-shell/feature-frontmatter-scalar`
  (`core/aic-shell-frontmatter-scalar`) et `build-feature-index.sh`.

## Invariants

- Mêmes règles de lecture que `knowledge_frontmatter`, `knowledge_fm_scalar`,
  `knowledge_fm_nested_scalar` et `knowledge_fm_list`, qui restent disponibles et
  font foi : première occurrence d'une clé, frontmatter entre les deux premières
  lignes `---`, commentaire final et guillemets englobants retirés (« # » gardé
  entre guillemets fermés).
- Un enregistrement par fiche reçue, dans l'ordre reçu, fiche vide comprise.
- Verdict YAML identique à `knowledge_frontmatter | yq -e -o=json .`.
- Validation : mêmes messages, dans le même ordre, que la validation fiche par fiche.

## Comportement attendu

- Une fiche sans frontmatter, vide ou illisible donne un enregistrement dont
  `KR_HAS_FM` vaut 0 ; la validation rend « frontmatter YAML manquant ».
- Contrôle YAML : un seul appel à yq sur les frontmatters concaténés. Une fiche
  dont le frontmatter contient un marqueur de document (`---…`, `...`), une
  directive (`%`) ou un retour chariot interne est vérifiée seule. Si le flux
  échoue ou ne rend pas une ligne par document, chaque fiche est revérifiée seule.
- Sans yq, l'état YAML vaut `none` et seule la validation des champs s'applique,
  comme avant.

## Contrats

- `knowledge_collect_records <sortie>` : liste de fiches sur l'entrée standard
  (un chemin par ligne), un enregistrement par ligne dans `<sortie>` ; code non
  nul si un temporaire ne peut pas être créé.
- Enregistrement : champs séparés par `KNOWLEDGE_FS` (0x1F), éléments de liste
  par `KNOWLEDGE_LS` (0x1E), sentinelle finale `.`.
  `knowledge_split_record "<ligne>"` remplit le tableau global `KR`, lu par les indices `KR_FILE`,
  `KR_HAS_FM`, `KR_RISKY`, `KR_ID`, `KR_TYPE`, `KR_TITLE`, `KR_SUMMARY`,
  `KR_SOURCE_PROJECT`, `KR_OWNER`, `KR_CONFIDENCE`, `KR_CHECKED_AT`,
  `KR_FRESHNESS_STATUS`, `KR_EVIDENCE`, `KR_SENSITIVITY`, `KR_STATUS`,
  `KR_CANONICAL_REF`, `KR_SOURCE_REFS`, `KR_USABLE_BY`, `KR_YAML` (`ok`,
  `invalid` ou `none`).
- `knowledge_validate_record <hub>` : valide l'enregistrement courant, écrit les
  problèmes sur la sortie standard, code 1 si la fiche est invalide.
- Exemple : `knowledge_find_files "$hub" | knowledge_collect_records "$rec"`,
  puis pour chaque ligne `knowledge_split_record "$ligne"` et
  `knowledge_validate_record "$hub"`.
- Dépendances : `awk` POSIX, `yq` facultatif ; compatible bash 3.2.
- Fournisseur unique de `aic-shell/knowledge-frontmatter-records` ; racine
  `aic-shell` = `.ai/scripts` (`.ai/project/utility-roots.json`). Consommateur :
  `core/knowledge-source-contract` (`build-knowledge-index.sh`, `check-knowledge.sh`).

## Données

- Entrée : les fiches Markdown du hub, lues sans jamais être modifiées.
- Sortie : des enregistrements en mémoire ou dans un temporaire de l'appelant,
  jamais un fichier du hub ; les temporaires internes sont supprimés.

## Décisions

- 2026-11-26 — **étendre** `_knowledge.sh` (trace `.ai/rules/utility-reuse.md`) :
  requêtes, candidats et motifs consignés dans `core/knowledge-source-contract`
  § Décisions. Fiche de capacité dédiée, sur le patron de
  `core/aic-shell-frontmatter-scalar`, pour que le contrat garde la propriété de
  son schéma et de ses scripts.

## Validation

- `tests/unit/test-knowledge-source-contract.sh` : équivalence avec les lecteurs
  historiques sur six frontmatters piégés ; frontmatter fait de commentaires et
  fiche vérifiée seule suivie d'un frontmatter `false`.
- Comparaison différentielle ancien/nouveau (27 hubs piégés, avec et sans yq) :
  sorties, erreurs et codes de retour identiques.
- `bash .ai/scripts/check-features.sh --no-write` (inclut `check-utility-capabilities.sh`).

## Risques

- Les caractères 0x1E et 0x1F d'une valeur sont remplacés par une espace.
- Commentaire et guillemets (corrigé le 2026-11-26, à la demande de l'utilisateur) : le
  commentaire final n'est retiré qu'après une valeur entre guillemets fermés ; à
  l'intérieur, « # » est gardé (`evidence: "Revue PR #123"` → `Revue PR #123`, comme
  yq). Le changement vaut pour les lecteurs historiques (`knowledge_strip_scalar`) et
  pour la lecture en une passe ; seul effet observé sur les hubs piégés :
  `title: "'abc'"` est lu `'abc'`, comme yq, au lieu de `abc`. Les éléments de liste
  gardent leur règle antérieure.
- Échappements entre guillemets (corrigé le 2026-11-26, réserve de la relecture croisée
  `review/2026-11-26-17b22d6e.md`) : une apostrophe doublée entre apostrophes et un
  guillemet échappé entre guillemets doubles ne ferment plus la valeur
  (`'L''audit #123'` → `L'audit #123`, `"preuve \"CRM\" #412"` → `preuve "CRM" #412`,
  comme yq). Seuls `''`, `\"` et `\\` sont décodés ; les autres échappements entre
  guillemets doubles (`\n`, `\t`…) restent tels quels, comme avant.
- Non vérifié localement : l'awk de la CI Linux (mawk ou gawk).

## Cross-refs

`core/knowledge-source-contract` (consommateur et contrat du hub),
`core/aic-shell-frontmatter-scalar` (capacité voisine pour les fiches feature),
`.ai/rules/utility-reuse.md` (registre des capacités).

## Historique / décisions

- 2026-11-26 : création comme fiche `type: contract` à la demande de la relecture croisée Codex du lot `core/knowledge-source-contract` (HANDOFF de `workflow/knowledge-business-rule-links`) : le lecteur groupé n'avait pas de fournisseur déclaré.
- 2026-11-26 : `KNOWLEDGE_STRIP_SCALAR_AWK` décode les apostrophes doublées et les guillemets échappés avant de chercher le guillemet fermant (réserve de la relecture croisée de `core/knowledge-source-contract`) ; les deux lecteurs restent équivalents ; tests verts avec et sans yq.
- 2026-12-19 (traversée par `core/rule-reference-search`, références des dépôts déclarés) : `_knowledge.sh` reçoit la lecture des dépôts voisins, déplacée de `knowledge.sh` ; lecture du frontmatter inchangée.
- 2026-12-20 — surface traversée par le lot « boucles qui écrivent » (porteuse : `core/feature-index-cache`) : `neighbor_checkouts` (`_knowledge.sh` et miroir). Chaque boucle concernée lit désormais toute son entrée avant d'écrire : avec Bash 3.2, une boucle nourrie par `< <(…)` qui écrit dans un tube pendant que son processus enfant se termine perdait la ligne (« Interrupted system call »). Sortie, ordre et code de retour inchangés (comparés avant et après), autant de processus qu'avant ; cette fiche n'évolue pas. Détail et preuves : historique de `core/feature-index-cache`.
