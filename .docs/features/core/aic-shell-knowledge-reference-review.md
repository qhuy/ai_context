---
id: aic-shell-knowledge-reference-review
scope: core
title: Lire la relecture et les incohérences ouvertes d'une référence (capacité aic-shell)
status: active
type: contract
capabilities:
  - aic-shell/knowledge-reference-review
description: "Capacité shell qui lit, dans le corps d'une fiche reference ou contract, la relecture métier et la relecture croisée les plus récentes, le bandeau « non relue » et les lignes du tableau des incohérences ouvertes, et les rend en JSON, sans rien écrire."
depends_on: []
touches:
  - .ai/scripts/_knowledge-review.sh
touches_shared:
  - template/.ai/scripts/_knowledge-review.sh.jinja
  - tests/unit/test-knowledge-reference-review.sh
product: {}
keywords:
  - savoir si une référence a été relue par le métier
  - lire les incohérences ouvertes d'une référence
  - référence non relue étiquetée dans la recherche
  - lecture du corps d'une fiche reference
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
  phase: review
  step: "capacité déclarée le 2026-11-28 à la demande de la relecture croisée Codex du lot 3 de workflow/knowledge-reference-extraction ; consommée par features-search.sh et knowledge.sh"
  blockers: []
  resume_hint: "Revue de vérification Codex du lot 3, puis clôture avec le lot."
  updated: "2026-11-28"
---

# Lire la relecture et les incohérences ouvertes d'une référence (capacité aic-shell)

## Résumé

`knowledge_reference_review_json <fichier>` dans `.ai/scripts/_knowledge-review.sh`
lit le corps d'une fiche `reference` ou `contract` et rend sur une ligne
`{review_present, review_problem, reviewed, reviewed_at, reviewed_by,
review_proof_path, revision, cross_review_present, cross_review_problem,
cross_reviewed, cross_reviewed_at, cross_reviewed_by, cross_verdict,
cross_proof_path, extracted_by, banner, issues_section, rule_state,
open_issues, issues: [{id, uris}]}`.
`knowledge_reference_fingerprint <fichier>` rend l'empreinte sha256 de la
règle, que tout rapport de vérification doit citer.

## Objectif

Donner à la recherche et au contrôle des liens une seule lecture de l'état de
relecture d'une référence et de ses incohérences ouvertes, calculée depuis le
texte que lisent aussi les humains, jamais recopiée dans le frontmatter
(décision du lot 3 de `workflow/knowledge-reference-extraction`).

## Périmètre

### Inclus

- La ligne de relecture de la section `## Historique / décisions` :
  `- AAAA-MM-JJ : règle relue par <auteur> — <preuve>` ou
  `<auteur>, <preuve>` ; auteur et preuve non vides ; la plus récente fait foi
  (`review_present`). Valide (`reviewed`) seulement si le premier chemin
  entre accents graves de la preuve (`review_proof_path`) désigne un rapport
  de vérification valide (voir « Rapport de vérification » ci-dessous) ;
  sinon `review_problem` donne le motif.
- La révision du code lue (`revision`) : première ligne visible
  `Révision du code lue : <révision>` (ou en puce), hors historique.
- La ligne de relecture croisée de la même section :
  `- AAAA-MM-JJ : relecture croisée par <relecteur> — <preuve>`, mêmes
  séparateurs et exigences ; la plus récente fait foi. Valide
  (`cross_reviewed`) seulement si son rapport (premier chemin entre accents
  graves, `cross_proof_path`) est un rapport de vérification valide, si la
  ligne annonce le même verdict, si le relecteur de la ligne et celui de
  l'en-tête sont du même fournisseur et si le modèle extracteur est déclaré
  (`- AAAA-MM-JJ : règle extraite du code par <modèle>`).
- **Rapport de vérification** valide : rangé dans
  `<dossier de la fiche>/<id>/review/` (confinement physique, sans lien
  symbolique vers l'extérieur) et existant ; en-tête `reviewer:` et `verdict:`
  (`go` ou `go avec réserves`) ; `revision:` égale à `revision` de la fiche ;
  `production:` `identique` ou `différente` ; `reference_sha256:` égale à
  l'empreinte actuelle ; si `production: différente`,
  `production_incoherence:` nomme une incohérence ouverte de la fiche ; un
  corps avec une section `## Éléments vérifiés` dont au moins une ligne cite
  une source de code `<fichier>:<ligne>` entre accents graves ; extracteur
  déclaré (ligne la plus récente en date ; deux extracteurs différents à
  cette date : ambiguïté) et d'un autre fournisseur canonique que le
  relecteur (`knowledge_review_provider` : claude, openai, google par
  préfixe, sinon premier mot).
- Motifs de `review_problem` et `cross_review_problem`, dans l'ordre où ils
  sont testés :
  - `preuve_absente` : aucun chemin cité, ou rapport inexistant ;
  - `preuve_hors_dossier` : rapport hors de `<id>/review/` ;
  - `preuve_sans_entete` : `reviewer:` ou `verdict:` absent ;
  - `verdict` : verdict ni `go` ni `go avec réserves` ;
  - `preuve_contredit` (relecture croisée) : la ligne n'annonce pas le
    verdict du rapport ;
  - `relecteur_contredit` (relecture croisée) : la ligne et l'en-tête
    nomment deux fournisseurs différents ;
  - `revision_absente` : la fiche ou le rapport ne déclare pas de révision ;
  - `revision_differente` : le rapport porte sur une autre révision ;
  - `production_non_comparee` : `production:` absente ou autre que
    `identique` ou `différente` ;
  - `empreinte_differente` : `reference_sha256:` absente ou différente de
    l'empreinte actuelle (règle modifiée depuis le rapport) ;
  - `production_ecart_absent` : `production: différente` sans
    `production_incoherence:` nommant une incohérence ouverte de la fiche ;
  - `rapport_sans_elements` : pas de section « Éléments vérifiés » citant
    une source `<fichier>:<ligne>` ;
  - `extracteur_ambigu` : deux extracteurs différents à la date la plus
    récente ;
  - `extracteur_inconnu` : modèle extracteur non déclaré ;
  - `fournisseur_inconnu` : fournisseur du relecteur ou de l'extracteur
    illisible ;
  - `meme_modele` : relecteur et extracteur du même fournisseur.
- Empreinte (`knowledge_reference_fingerprint`) : sha256 du corps sans
  frontmatter, sans bandeau, sans les sections `## Historique / décisions`,
  `## Incohérences ouvertes` et `## Copies remplacées` (trace des copies que
  le code contredisait, inscrite par une campagne), fins de ligne `\r`
  retirées.
- Le bandeau `> Règle décrite d'après le code, non relue par le métier.` avant
  la première section `##`.
- `rule_state` : vrai si le corps porte bandeau, relecture, relecture croisée
  ou section des incohérences ; c'est ce qui distingue un contrat portant une
  règle métier d'un contrat technique.
- Les lignes du tableau de la section `## Incohérences ouvertes` (en-tête,
  séparateur et lignes vides exclus) : identifiant (première cellule) et liens
  `feature://` cités.
- Consommateurs : `features-search.sh` (champ `review`, texte « relecture » et
  « incohérences ouvertes ») et `knowledge.sh check-links` (`stale_divergence` ;
  avec `--reviews`, `review_invalid`, `cross_review_invalid`, `cross_review_missing`,
  `unreviewed_reference`, `review_unavailable` ; `--reviews` s'arrête en
  erreur si ce lecteur manque).

### Hors périmètre

- Le frontmatter des fiches : capacité `aic-shell/knowledge-frontmatter-records`
  (`core/aic-shell-knowledge-frontmatter-records`) pour le hub, index des
  fiches pour le reste.
- Toute écriture, tout jugement sur le fond d'une incohérence, la présence du
  bandeau « non relue ».

## Invariants

- Lecture seule ; aucune sortie autre que la ligne JSON.
- Les commentaires HTML et les blocs de code indentés (quatre espaces ou une
  tabulation) sont ignorés comme les blocs clôturés : seul compte ce qui est
  visible une fois la fiche affichée.
- Les blocs de code clôturés sont ignorés : un exemple de relecture dans un
  bloc ne vaut pas relecture. Une clôture est une ligne de trois accents
  graves ou tildes au moins ; le bloc ne se ferme que sur une ligne du même
  caractère, au moins aussi longue, sans autre texte.
- Même résultat en locale C et UTF-8.
- Fichier absent : `reviewed: false`, aucune incohérence.

## Comportement attendu

Une référence qui déclare `Révision du code lue : r1`, une ligne
`- 2026-10-30 : règle extraite du code par claude.` et la signature
une signature datée « règle relue par equipe-b » qui cite le rapport
`<id>/review/v.md`, dont
le rapport valide porte `revision: r1`, `production: identique`,
`reference_sha256:` égale à l'empreinte et une section « Éléments vérifiés »
citant une source `fichier:ligne`, rend `reviewed: true,
reviewed_by: "equipe-b"`. La même signature avec une preuve libre
(« décision écrite ») rend `review_present: true, reviewed: false,
review_problem: "preuve_absente"`. Une ligne
`- 2026-11-28 : règle relue par equipe-x` (sans preuve) n'est pas une
signature (`review_present: false`).

## Contrats

- Entrée : chemin d'un fichier Markdown.
- Sortie : une ligne JSON, champs ci-dessus ; `reviewed_at` et
  `reviewed_by` décrivent la signature la plus récente, `reviewed` dit si
  elle est valide.
- Codes retour :
  - 0 et une ligne JSON : fichier lu, ou fichier absent (ou qui n'est pas un
    fichier ordinaire) ; dans ce dernier cas tous les champs valent faux, 0
    ou `null` ;
  - 1 et **aucune sortie** : fichier présent mais illisible, échec de
    l'analyse (`awk`), échec de `jq`, ou empreinte impossible (aucun outil
    sha256) alors qu'une signature ou une relecture croisée est à vérifier. Un consommateur sous `set -e` doit
    donc traiter le code 1 comme « relecture inconnue », jamais comme « non
    relue » (`knowledge check-links --reviews` en fait `review_unavailable`).
- Fonction awk partagée `md_fence_line(<ligne>)`, dans la variable
  `KNOWLEDGE_MD_FENCE_AWK` (à placer en tête d'un programme `awk`) : rend 1
  quand la ligne ouvre ou ferme un bloc de code délimité et tient l'état
  global `md_fence` ; clôture du même caractère, au moins aussi longue que
  l'ouverture, indentée de trois espaces au plus, sans texte après elle.
  L'appelant remet `md_fence` à 0 avant chaque fichier. Consommateurs : ce
  lecteur et `features-search.sh --rules` (`core/rule-reference-search`).

## Données

Aucune donnée persistée : la valeur est recalculée à chaque appel.

## Décisions

- 2026-11-28 : capacité dédiée plutôt qu'extension de
  `aic-shell/knowledge-frontmatter-records`, dont le contrat exclut la lecture
  du corps des fiches (choix utilisateur, option A de la revue Codex).
- 2026-11-28 — recherche de réutilisation (`.ai/rules/utility-reuse.md`),
  racine `aic-shell` = `.ai/scripts` (`.ai/project/utility-roots.json`) :
  - requêtes `features-search.sh` (sans filtre de statut) : « lire le corps
    d'une fiche section markdown », « parser une section markdown d'une
    fiche », « historique décisions ligne datée », « relecture signée
    référence vérifiée », « bloc de code clôturé ignoré » ; candidats :
    `core/feature-mesh-progressive-indexes` et `quality/pr-report`
    (génèrent du Markdown, n'en lisent pas le corps), aucune capacité de
    lecture de corps ;
  - code (`rg` dans `.ai/scripts`) : `check-feature-docs.sh:101-109`
    (`section_body`, locale au script, sans gestion des blocs de code ni
    lecture de lignes signées), `knowledge.sh` (`copies`, découpe en
    passages pour la recherche de copies, frontmatter exclu, pas de
    sections), `_knowledge.sh` (frontmatter seulement, contrat
    `aic-shell/knowledge-frontmatter-records`) ;
  - choix **créer** : aucun candidat ne lit des lignes signées dans une
    section ni n'ignore les blocs de code ; étendre `section_body` aurait
    déplacé une fonction locale d'un contrôle de complétude vers deux
    consommateurs sans contrat. Capacité retenue :
    `aic-shell/knowledge-reference-review`, fichier
    `.ai/scripts/_knowledge-review.sh`.
- 2026-11-28 : relecture croisée lue et rendue (décision utilisateur :
  relecture croisée obligatoire avant publication non relue) ; blocs à tildes
  ignorés ; `rule_state` limite l'étiquette aux contrats portant une règle
  (constats N1, N2 de la revue Codex).
- 2026-11-29 : confinement physique du rapport de relecture croisée (un
  rapport ou un dossier `<id>/review` lien symbolique vers l'extérieur rend
  `preuve_hors_dossier`) ; codes retour documentés (0 avec JSON, 1 sans
  sortie) et échec du dernier `jq` propagé (constats P6 et N1 de la revue
  `d0eddc2e` de `workflow/knowledge-reference-extraction`).
- 2026-11-29 : fournisseurs reconnus par préfixe (variantes versionnées) ;
  relecteur de la ligne et de l'en-tête du rapport rapprochés
  (`relecteur_contredit`) ; commentaires HTML et blocs indentés ignorés
  (constats B1, B2 et M1 de la revue `9e3733da`).
- 2026-11-29 : signature métier valide seulement avec un rapport de
  vérification ; rapport lié à la révision déclarée, comparé à la production
  et scellé par l'empreinte de la règle (`knowledge_reference_fingerprint`) ;
  liste complète des motifs ; clôture indentée de quatre espaces ignorée
  (constats B1, B2, S2 et S3 de la revue `156ea2f8`).
- 2026-11-29 : extracteur exigé pour la signature aussi, le plus récent en
  date, ambiguïté refusée ; `production_incoherence:` exigé pour un écart
  avec la production ; section « Éléments vérifiés » exigée dans le
  rapport ; exemple de « Comportement attendu » corrigé (constats P18, P19,
  B3, B4 et S5 de la revue `80fc6686`).

## Validation

- `tests/unit/test-knowledge-reference-review.sh` : relecture la plus récente,
  signatures incomplètes refusées, tableau lu, bloc de code ignoré, deux
  locales, étiquette de recherche, `stale_divergence`.
- `tests/unit/test-knowledge-copy-campaign.sh` : une ligne ajoutée à
  `## Copies remplacées` ne change pas l'empreinte ; la référence reste
  vérifiée (échec vérifié sans l'exclusion).

## Risques

- Une grammaire de signature différente (autre séparateur) fait lire la
  référence comme non relue : le défaut va vers « non relue », jamais vers
  une relecture inventée.

## Cross-refs

- `workflow/knowledge-reference-extraction` (lot 3, consommateur de la décision).
- `core/feature-intent-retrieval`, `workflow/knowledge-publish-search-link`
  (scripts consommateurs).

## Historique / décisions

- 2026-11-28 : création comme fiche `type: contract` à la demande de la
  relecture croisée Codex du lot 3 de `workflow/knowledge-reference-extraction`
  (HANDOFF workflow → core, accord utilisateur) ; lecteur déplacé de
  `_knowledge.sh` vers `_knowledge-review.sh`.
- 2026-11-28 : relecture croisée, bandeau, `rule_state`, clôtures `~~~` et de
  longueur variable ; recherche de réutilisation consignée en « Décisions ».
- 2026-11-28 : relecture croisée vérifiable (verdict, fournisseur différent
  de l'extracteur, chemin de la preuve) ; constat B1 de la revue Codex.
- 2026-11-28 : verdict et relecteur lus dans l'en-tête du rapport, rangé
  dans `<id>/review/` ; ligne contredite refusée ; fournisseur canonique
  (constat P6 de la quatrième revue Codex).
- 2026-11-28 : en-tête lu entre guillemets doubles ou simples ; fournisseur
  vide refusé (`fournisseur_inconnu`) ; chemin du rapport exact (relatif, sans
  `..`, dans `<id>/review/` de la fiche) ; fiche illisible : échec, jamais
  « non relue » (constats P6 et C2 de la cinquième revue Codex).
- 2026-11-30 (traversée par `core/feature-reference-lifecycle-accuracy`) : le lecteur lit aussi la trace de validation d'une règle `planned` (ligne « règle validée, à implémenter, par », fichier confiné dans `<id>/review/`, en-tête `kind: validation`, `validator:`, `decision:`, `reference_sha256:`) ; nouveaux champs JSON `validation_present`, `validated`, `validated_at`, `validated_by`, `validation_path`, `validation_problem` (absente, entete_incomplet, empreinte_differente, validateur_modele) ; `rule_state` compte aussi la validation. Relecture signée et relecture croisée inchangées.
- 2026-11-30 (HANDOFF workflow → core, traversée par `workflow/knowledge-rule-copy-campaign`, accord utilisateur) : l'empreinte exclut aussi `## Copies remplacées` ; contrat et validation mis à jour.
- 2026-12-01 (traversée par `core/rule-reference-search`) : la reconnaissance des blocs de code délimités est extraite dans la fonction awk partagée `md_fence_line` (`KNOWLEDGE_MD_FENCE_AWK`), utilisée par ce lecteur et par `features-search.sh --rules`. Comportement du lecteur inchangé (`test-knowledge-reference-review.sh` vert).
