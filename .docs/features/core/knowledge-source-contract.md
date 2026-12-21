---
id: knowledge-source-contract
scope: core
title: Contrat knowledge source
status: done
type: contract
description: "Contrat core pour valider des fiches de connaissance partagee Git/Markdown et generer un index deterministic."
depends_on:
  - core/template-engine
  - core/aic-shell-knowledge-frontmatter-records
touches:
  - .docs/features/core/knowledge-source-contract.md
  - .docs/features/core/knowledge-source-contract.worklog.md
  - .ai/schema/knowledge.schema.json
  - template/.ai/schema/knowledge.schema.json
  - .ai/scripts/_knowledge.sh
  - template/.ai/scripts/_knowledge.sh.jinja
  - .ai/scripts/check-knowledge.sh
  - template/.ai/scripts/check-knowledge.sh.jinja
  - .ai/scripts/build-knowledge-index.sh
  - template/.ai/scripts/build-knowledge-index.sh.jinja
  - tests/unit/test-knowledge-source-contract.sh
touches_shared: []
product:
  initiative: product/knowledge-federation
  contribution: "Transforme la decision produit du hub Git/Markdown en schema maintenu, validation locale et index derive."
  evidence: "test-knowledge-source-contract PASS, check-knowledge hub vide PASS, build index vide PASS, check-dogfood-drift PASS."
keywords:
  - hub Git/Markdown partagé entre projets
  - frontmatter incomplet ou incohérent avec le path
  - convention de path source_project et id
  - champs obligatoires owner confiance fraîcheur sensibilité
  - dossier knowledge absent traité comme un hub vide
  - index déterministe sans réordonner les entrées
  - check-knowledge.sh échoue sur enum invalide
  - commandes publish search link import absentes
  - recherche du hub lente sur un gros hub
  - preuve de vérification portée par l'index
  - copie locale d'une règle canonical_ref dans l'index
  - lire toutes les fiches knowledge en une passe
external_refs: {}
doc:
  level: full
  requires:
    auth: false
    data: true
    ux: false
    api_contract: true
    rollout: true
    observability: true
progress:
  phase: done
  step: ""
  blockers: []
  resume_hint: "Reprise du 2026-11-26 close (HANDOFF workflow/knowledge-business-rule-links) : champs optionnels dans l'index et lecture en une passe ; conserver les limites documentées."
  updated: 2026-11-26
---

# Contrat knowledge source

## Résumé

Cette feature transforme la decision produit `product/knowledge-federation` en
contrat core executable : un hub Git/Markdown contient des fiches de connaissance
partagee sous `knowledge/<source_project>/<id>.md`, un check valide leur
frontmatter minimal et un builder genere un `index.json` derive pour la recherche
ou les futurs flux workflow.

## Objectif

Donner un socle stable avant les commandes `publish/search/link/import` : le
workflow pourra manipuler des connaissances partagees sans inventer son propre
format, et sans demarrer par une API centrale, une base de donnees ou une app web.

## Périmètre

### Inclus

- Schema JSON du frontmatter knowledge.
- Convention de stockage `knowledge/<source_project>/<id>.md`.
- Validation locale des champs obligatoires, enums et coherence path/frontmatter.
- Generation d'un index JSON deterministic depuis les fiches valides.
- Miroir runtime/template pour le scaffolding Copier.
- Test unitaire couvrant cas valide, index et cas invalides.

### Hors périmètre

- Commandes utilisateur `aic knowledge publish/search/link/import`.
- Publication non-tech, UI, API, MCP ou stockage base de donnees.
- Gestion avancee des droits entreprise.
- Verification de fraicheur semantique ou dereferencement de tous les `source_refs`.

### Granularité / nommage

Cette fiche couvre le contrat core et les checks bas niveau. Le flux agent reste
dans `workflow/knowledge-publish-search-link` et ne doit pas etre melange ici.

## Invariants

- Le Markdown avec frontmatter reste la source canonique ; `index.json` est derive.
- Une fiche publiee doit exposer provenance, owner, confiance, fraicheur,
  sensibilite et perimetre d'usage.
- Le path et le frontmatter doivent se recouper : parent = `source_project`,
  nom de fichier = `id`.
- Le build d'index ne doit pas reordonner aleatoirement les entrees.
- Le contrat doit fonctionner dans le repo source et dans un projet rendu par Copier.

## Décisions

- 2026-11-26 — **étendre plutôt que créer ou réutiliser** (trace `.ai/rules/utility-reuse.md`)
  pour la lecture en une passe (`knowledge_extract_records`, `knowledge_collect_records`,
  `knowledge_validate_record` dans `_knowledge.sh`). Requêtes Feature Mesh
  (`features-search.sh`, fiches `done` comprises) : « frontmatter scalaire shell », « lecture
  groupée frontmatter », « parser yaml frontmatter knowledge », « liste yaml en bloc awk » ;
  recherche de code ciblée des lecteurs de frontmatter sous la racine `aic-shell`
  (`.ai/scripts`). Candidats examinés :
  - `_lib.sh::feature_frontmatter_scalar` (capacité `aic-shell/feature-frontmatter-scalar`,
    `core/aic-shell-frontmatter-scalar`) : une clé par appel, donc un processus par champ et
    par fiche, ce qui est la cause de la lenteur ; frontmatter exigé en ligne 1, normalisation
    stricte des guillemets et états par code retour. L'adopter changerait les valeurs lues et
    les verdicts de `check-knowledge` sur des hubs existants ; il ne couvre pas les listes.
  - `build-feature-index.sh` (`extract_*_awk`, lecture groupée `batch_feature_entries`) :
    fonctions locales au constructeur de l'index des fiches, non sourçables, liées aux champs
    des fiches feature. Le principe (un awk, un yq pour tout l'ensemble, repli par fiche) est
    repris, pas le code.
  - `_knowledge.sh::knowledge_fm_scalar`, `knowledge_fm_nested_scalar`, `knowledge_fm_list`,
    `knowledge_frontmatter` : les lecteurs du contrat, dont la sémantique fait foi pour les hubs
    existants. Choix : étendre ce même fichier avec une lecture groupée qui reproduit exactement
    ces règles (équivalence testée), en gardant les helpers historiques. Ce n'est pas une
    mécanique générique : elle lit le jeu fixe des champs du schéma knowledge pour les deux
    scripts du contrat. Après la relecture croisée du 2026-11-26, la lecture est déclarée
    comme capacité `aic-shell/knowledge-frontmatter-records`, fournie par la fiche contrat
    dédiée `core/aic-shell-knowledge-frontmatter-records` (racine `.ai/scripts`, même patron
    que `core/aic-shell-frontmatter-scalar`) ; ce contrat en dépend et garde ses `touches`.
    Dette inchangée : deux familles de lecteurs de frontmatter coexistent (fiches feature et
    fiches knowledge), avec des normalisations différentes documentées ici et dans
    `core/aic-shell-frontmatter-scalar`.
- Utiliser Bash + `jq`, comme les autres scripts core, sans validateur JSON Schema
  externe obligatoire.
- Garder `knowledge.schema.json` comme reference formelle, et appliquer les regles
  bloquantes dans `check-knowledge.sh`.
- Scanner un hub racine qui contient `knowledge/` et ecrire `index.json` a la racine
  du hub en mode `--write`.
- Traiter l'absence de dossier `knowledge/` comme un hub vide valide.

## Comportement attendu

Un mainteneur ou un futur workflow fournit un chemin de hub. Le check liste les
fiches de connaissance, refuse celles dont le frontmatter est incomplet ou
incoherent avec le path, et sort non-zero en cas d'erreur. Le builder produit sur
stdout un JSON stable ; avec `--write`, il ecrit l'index derive sans modifier une
copie deja equivalente hors `generated_at`.

## Contrats

### Destination de l’index (correctif du 2026-10-17)

En `--write`, `index.json` doit être absent ou être un fichier ordinaire.
Un lien symbolique, même interne ou cassé, et un dossier sont refusés avant
écriture ; aucun index ne doit être déplacé dans un dossier extérieur. La
racine du hub elle-même peut être un lien choisi par l’appelant. Le mode JSON
sur stdout reste une lecture, et l’index régulier inchangé conserve son
comportement sans réécriture. La garde du générateur complète celle de
`knowledge publish` ; la commande directe est protégée elle aussi.

### Capacité de lecture (2026-11-26)

La lecture en une passe des fiches knowledge est la capacité
`aic-shell/knowledge-frontmatter-records`, décrite et fournie par
`core/aic-shell-knowledge-frontmatter-records` (point d'entrée, exemples,
limites). Ce contrat en est le consommateur : `build-knowledge-index.sh` et
`check-knowledge.sh`.

### Champs optionnels de l'index et lecture en une passe (2026-11-26)

- Deux champs optionnels du frontmatter sont reportés dans `index.json`, et
  seulement quand la fiche les renseigne : `freshness.evidence` (preuve de la
  dernière vérification) et `canonical_ref` (la fiche est une copie locale de
  la source citée). La valeur est reportée telle que la lisent les règles
  historiques du contrat (espaces, guillemets englobants et commentaire final
  retirés, « # » gardé entre guillemets fermés), sans autre transformation ; `knowledge.sh` normalise `canonical_ref`
  en URI. Un hub qui n'emploie pas ces
  champs produit un index identique à l'octet près hors `generated_at`.
- `knowledge.schema.json` décrit ces deux champs (chaînes non vides) ; ils ne
  sont pas obligatoires et aucune règle bloquante n'est ajoutée.
- `build-knowledge-index.sh` et `check-knowledge.sh` lisent toutes les fiches
  en un seul passage (`knowledge_collect_records` dans `_knowledge.sh`), avec les
  règles de lecture exactes de `knowledge_fm_scalar`, `knowledge_fm_nested_scalar`
  et `knowledge_fm_list`, qui restent disponibles. La validation produit les
  mêmes messages, dans le même ordre ; l'index s'arrête toujours à la première
  fiche invalide.
- Contrôle YAML (si yq est présent) : un seul appel à yq sur les frontmatters
  concaténés. Une fiche dont le frontmatter contient un marqueur de document
  (`---…`, `...`), une directive (`%`) ou un retour chariot interne est vérifiée
  seule. Si le flux échoue ou ne rend pas une ligne par document, chaque fiche
  est revérifiée seule : le verdict reste celui de
  `knowledge_frontmatter | yq -e -o=json .`.


Fichier knowledge canonique :

```text
knowledge/legacy-erp/legacy-billing-invoice-rules.md
```

Frontmatter minimal :

```yaml
---
id: legacy-billing-invoice-rules
type: domain_knowledge
title: "Regles de facturation legacy"
summary: "Regles de generation des factures dans le legacy ERP."
source_project: legacy-erp
owner: finance
confidence: high
freshness:
  checked_at: 2026-06-29
sensitivity: internal
source_refs:
  - legacy-erp:/src/billing/InvoiceService.cs
usable_by:
  - migration-project
status: published
---
```

Enums MVP :

- `confidence`: `low`, `medium`, `high`.
- `sensitivity`: `public`, `internal`, `restricted`.
- `status`: `draft`, `published`, `deprecated`, `retracted`.

Sortie index :

```json
{
  "schema_version": "1",
  "generated_at": "2026-07-03T00:00:00Z",
  "knowledge": []
}
```

## Validation

- Appel direct `--write` face à un index lié ou non fichier : code non nul,
  destination et dossier extérieur intacts ; hub racine lié admis, index normal
  et absence de réécriture inchangée. Fixtures possédées sous le temporaire.


- `check-knowledge.sh` passe sur un hub vide et sur une fiche valide.
- 2026-11-26 : l'index porte `freshness.evidence` et `canonical_ref` quand ils
  sont renseignés, et seulement alors ; la lecture en une passe rend les mêmes
  champs que les lecteurs fiche par fiche sur des frontmatters piégés ; la
  vérification YAML groupée garde le verdict fiche par fiche (frontmatter de
  commentaires, fiche vérifiée seule suivie d'un frontmatter `false`).
- Mesure (`/usr/bin/time -p`, machine locale, hub généré de 1 000 règles hors
  dépôt) : `knowledge search` 94,2 s avant, 2,4 s après ; construction de l'index
  seule 93 s avant, 1,8 s après. Comparaison différentielle ancien/nouveau sur
  27 hubs piégés, avec et sans yq : sorties, erreurs et codes de retour
  identiques de `build-knowledge-index` (hors nouveaux champs) et de
  `check-knowledge`.
- `check-knowledge.sh` echoue sur champ obligatoire manquant, enum invalide ou
  incoherence path/frontmatter.
- `build-knowledge-index.sh` produit un JSON valide et stable hors `generated_at`.
- Le miroir template est aligne par `check-dogfood-drift`.

## Droits / accès

- Aucun droit runtime n'est applique par ce contrat core.
- `sensitivity` et `usable_by` sont des metadonnees obligatoires que les futurs
  workflows devront respecter avant publication ou import.
- Un hub absent ou vide reste autorise ; il signifie simplement qu'aucune
  connaissance partagee n'est disponible localement.

## Données

- Entree : fichiers Markdown sous `knowledge/<source_project>/<id>.md`.
- Donnees derivees : `index.json`, reconstruit depuis les frontmatters.
- Confidentialite : la classification `sensitivity` est obligatoire mais ne remplace
  pas une politique d'acces ; les workflows devront respecter ce champ avant publish.
- Compatibilite : un consommateur peut ignorer l'index et relire les Markdown.

## UX

- Pas d'interface utilisateur dans cette feature core.
- Les scripts exposent une sortie CLI courte : check avec PASS/FAIL et build sur
  stdout ou `index.json`.
- Les messages d'erreur nomment le fichier et le champ fautif pour rendre le fix
  actionnable par un agent ou un mainteneur.

## Observabilité

- Les scripts affichent le nombre de fiches scannees et les erreurs par fichier.
- Les erreurs de contrat sont deterministes et nomment le path fautif.
- Aucun log de contenu sensible n'est requis : les messages se limitent aux champs
  manquants, enums et incoherences de path.

## Déploiement / rollback

- Deploiement : runtime source + template Copier dans le meme commit.
- Rollback : retirer les scripts/schema et revenir aux fiches Markdown non validees ;
  aucun format existant n'est migre automatiquement.
- Compatibilite : l'absence de `knowledge/` reste valide pour les projets sans hub.

## Risques

- Le contrôle porte sur l’état des chemins observé ; il ne remplace pas un
  confinement système contre leur remplacement par un acteur concurrent.


- Parser YAML maison trop ambitieux : le MVP accepte un frontmatter simple et documente.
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
- Lecture en une passe : les caractères de contrôle 0x1E et 0x1F, qui séparent
  les champs, sont remplacés par une espace s'ils figurent dans une valeur. Un
  index écrit avant le 2026-11-26 pour une fiche qui renseigne déjà
  `freshness.evidence` ou `canonical_ref` est signalé périmé par
  `check-knowledge` jusqu'à sa régénération (`build-knowledge-index.sh --write`).
- Survalidation prematuree : les champs metier extensibles restent libres hors enums
  strictement necessaires.
- Confusion avec le futur workflow : cette feature ne publie rien automatiquement.

## Cross-refs

- `product/knowledge-federation` decide le MVP Git/Markdown et delegue ce contrat core.
- `core/template-engine` porte le miroir `template/` attendu par Copier.

## Historique / décisions

- 2026-10-17 : reprise technique C0 autorisée par le mandat autonome et HANDOFF workflow vers core ; correction bornée dans cette fiche existante. Les réserves de livraison antérieures et les journaux scellés restent conservés. Tests, miroirs et revue Claude avant validation du lot, sans commit/push/PR.

- 2026-07-03 : creation depuis le HANDOFF `product -> core` de
  `product/knowledge-federation`.
- 2026-07-03 : contrat livre — schema `knowledge.schema.json`, helpers
  `_knowledge.sh`, validation `check-knowledge.sh`, index
  `build-knowledge-index.sh`, miroir template et test unitaire cible.

- 2026-10-17 : correctif local repris et re-clôturé avec suite complète 92/92 et smoke verts ; les métadonnées finales font partie du delta soumis à la revue exacte. Les réserves documentées restent applicables et aucun acte de livraison n’est réalisé.
- 2026-11-26 : reprise (HANDOFF workflow → core de `workflow/knowledge-business-rule-links`) : `freshness.evidence` et `canonical_ref` portés par l'index et le schéma ; lecture du hub en une passe et contrôle YAML groupé pour accélérer la recherche (94,2 s → 2,4 s sur 1 000 règles) ; `knowledge.sh` lit ces champs dans l'index au lieu du Markdown. Fiche re-close : tests ciblés verts ; suite complète 111/111 (`check-baseline-regression` : suite verte) après intégration d'origin/main (eaaf069a).
- 2026-11-26 : reprise courte (réserve de la relecture croisée `review/2026-11-26-17b22d6e.md`) : le lecteur de valeurs reconnaît `''` et `\"` avant de chercher le guillemet fermant, comme yq ; cas ajoutés à `test-knowledge-source-contract.sh` (lecteurs historiques, lecture en une passe, index), verts avec et sans yq.
- 2026-11-27 (traversée par `workflow/knowledge-business-rule-links`, chantier liens v1.21, lot 2) : `_knowledge.sh` (et miroir) porte la règle unique des URI `feature://` (`KNOWLEDGE_FEATURE_URI_JQ`), partagée par `knowledge.sh` et `check-features.sh` ; contrat du hub inchangé.
- 2026-11-27 (HANDOFF workflow → core, accord utilisateur, traversée par `workflow/knowledge-rule-copy-campaign`, lot 1) : `knowledge.schema.json` (et miroir) décrit les listes facultatives `copy_terms` et `copy_values` d'une règle du hub (signatures de copie, 3 à 80 caractères en liste blanche) ; ajout seul, champs requis inchangés. Elles sont lues par `knowledge copies` seul : `_knowledge.sh`, `build-knowledge-index.sh` et `check-knowledge.sh` sont inchangés.
- 2026-11-27 (HANDOFF workflow → core prévu au lot 2, traversée par `workflow/knowledge-rule-copy-campaign`, réserve 1 de la relecture du lot 1) : `knowledge.schema.json` (et miroir) porte `dependentRequired` (`copy_values` exige `copy_terms`) et une condition `allOf` qui réserve `copy_terms` à une `business_rule` sans `canonical_ref` ; ajout compatible, champs requis inchangés.
- 2026-12-19 (traversée par `core/rule-reference-search`, références des dépôts déclarés) : `_knowledge.sh` reçoit la lecture des dépôts voisins et de `knowledge.reference_repos`, déplacée de `knowledge.sh` ; contrat des connaissances inchangé.
- 2026-12-20 — surface traversée par le lot « boucles qui écrivent » (porteuse : `core/feature-index-cache`) : `neighbor_checkouts` (`_knowledge.sh` et miroir). Chaque boucle concernée lit désormais toute son entrée avant d'écrire : avec Bash 3.2, une boucle nourrie par `< <(…)` qui écrit dans un tube pendant que son processus enfant se termine perdait la ligne (« Interrupted system call »). Sortie, ordre et code de retour inchangés (comparés avant et après), autant de processus qu'avant ; cette fiche n'évolue pas. Détail et preuves : historique de `core/feature-index-cache`.
