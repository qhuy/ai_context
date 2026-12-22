---
id: aic-shell-review-evidence-deposit
scope: core
title: Déposer la preuve de relecture, normalisée (capacité aic-shell)
status: active
type: contract
capabilities:
  - aic-shell/review-evidence-deposit
description: "Capacité shell qui dépose la preuve d'une relecture adverse à côté de sa fiche, crée son dossier review/ à l'endroit canonique seulement, rend relatifs les chemins de la copie de travail et retire les blancs refusés par git diff --check, sans toucher au verdict ni à l'en-tête, puis consigne chaque dépôt dans un registre des relectures hors du fichier de preuve."
depends_on: []
touches:
  - .ai/scripts/adverse-review.sh
  - .ai/scripts/_lib.sh
touches_shared:
  - template/.ai/scripts/adverse-review.sh.jinja
  - template/.ai/scripts/_lib.sh.jinja
  - tests/unit/test-adverse-review.sh
product: {}
keywords:
  - dossier review absent preuve perdue
  - chemin absolu dans la preuve de relecture
  - espaces en fin de ligne dans la preuve
  - normaliser le texte du relecteur
  - créer le dossier review d'une fiche
  - registre des relectures
  - preuve de relecture retouchée à la main
  - empreinte des lignes qui décident d'une preuve
external_refs: {}
doc:
  level: standard
  requires:
    auth: false
    data: false
    ux: false
    api_contract: false
    rollout: false
    observability: false
progress:
  phase: review
  step: "registre des relectures écrit par adverse-review.sh (lot 1, sans effet sur un contrôle), en attente de relecture croisée et de livraison"
  blockers: []
  resume_hint: "lot 2 dans quality/review-evidence-gate : lire le registre en mode signale (HANDOFF dans le journal)"
  updated: 2026-12-22
---

# Déposer la preuve de relecture, normalisée (capacité aic-shell)

## Résumé

Dans `.ai/scripts/adverse-review.sh`, l'étape `--out` écrit la preuve d'une relecture : en-tête machine, puis texte du
relecteur passé par `deposit_review_text`, qui s'appuie sur `review_roots`. Une garde crée le dossier `review/` de la
première preuve d'une fiche, et seulement là. Chaque preuve de delta déposée ajoute ensuite une ligne au registre des
relectures, hors du fichier de preuve, pour qu'un contrôle puisse reconnaître plus tard une preuve retouchée à la main ou
écrite sans relecture.

## Objectif

Qu'une preuve déposée passe les contrôles du dépôt (`check-text-hygiene.sh`, `git diff --cached --check`) sans retouche
à la main, et qu'elle ne soit jamais perdue après une relecture de 25 à 45 minutes. Qu'une preuve dont le verdict a été
retouché, ou qui a été écrite sans passer par ce script, puisse être reconnue (mesure du 2026-12-21 : une preuve
« blocked » retouchée sur deux lignes, ou inventée de toutes pièces, était acceptée).

## Périmètre

### Inclus

- `review_roots` : racines de la copie de travail à rendre relatives.
- `deposit_review_text <fichier>` : texte du relecteur tel que déposé, sur la sortie standard.
- La garde qui crée `<racine des fiches>/<scope>/<id>/review/`, et le message qui nomme la preuve complète si
  l'écriture échoue.
- Le registre des relectures : la ligne écrite après chaque preuve de delta, et deux fonctions partagées de `_lib.sh`,
  `review_registry_file` (emplacement) et `review_evidence_decisive_fingerprint` (empreinte des lignes qui décident).

### Hors périmètre

- Choisir et lancer le relecteur, lire son verdict, écrire l'en-tête : `core/aic-review-adverse-ai`.
- Vérifier une preuve déposée : `quality/review-evidence-gate` (`check-review-evidence.sh`).
- Lire le registre et en tirer un verdict : lot 2, `quality/review-evidence-gate` (HANDOFF dans le journal).
- Signer une preuve ou prouver qu'un vrai relecteur a tourné : il faudrait un témoin extérieur au poste.

## Invariants

- Le verdict est lu sur la sortie brute du relecteur, avant toute retouche ; l'en-tête ne passe pas par ces fonctions.
- Aucun chemin n'est inventé : seul un chemin qui commence par la racine de la copie de travail est réécrit.
- Aucune destination n'est créée hors de l'endroit canonique.
- Dépendances autorisées : `awk`, `dirname`, `basename`, `mkdir`, `mktemp`, `git rev-parse`, `vcs_root` de `_vcs.sh`,
  `_file_sha256` et `_aic_now_utc_to` de `_lib.sh`.
- Le registre n'arrête jamais une relecture et ne change jamais son verdict ni la ligne `ADVERSE_REVIEW:` : un échec se
  dit par une ligne distincte sur la sortie d'erreur.
- Aucun chemin, nom de fichier, nom de branche, message ni texte de fiche n'entre dans le registre (même règle que le
  journal de la barrière de livraison).

## Comportement attendu

- Transformé : `<racine>/chemin` devient `chemin` ; la racine seule, suivie d'une ponctuation ou de la fin de ligne,
  devient `.` ; les blancs en fin de ligne, les espaces placés avant une tabulation d'indentation et les lignes vides
  finales sont retirés ; un retour à la ligne final est ajouté s'il manque. Un saut de ligne Markdown (deux espaces)
  devient une fin de ligne simple.
- Non transformé : une racine collée derrière un nom ou une URL (`https://exemple.invalid<racine>/f`) ; un dossier
  voisin (`<racine>-b`, `<racine>.suffixe`) ; un chemin absolu d'ailleurs, laissé tel quel avec un avertissement, car
  `check-text-hygiene.sh` le refusera ; tout le reste du texte.
- Le dossier `review/` est créé seulement si la preuve vise `<racine des fiches>/<scope>/<id>/review/<nom>.md`, à côté
  d'une fiche `<id>.md` existante qui n'est pas un lien, chemin réel vérifié : ni remontée `..`, ni lien qui sort de
  la racine des fiches (`AI_CONTEXT_FEATURES_DIR` sous `vcs_root`).

- Registre : après une preuve de delta écrite (`--out`, revue de vérification comprise), une ligne ajoutée en fin de
  registre. Aucune ligne pour un repli (aucune preuve n'est écrite) ni pour un contre-avis `--decision` (il n'a pas de
  delta ; son empreinte `decision:` le relie déjà à sa proposition). Une preuve écrite hors du dossier `review/`, puis
  copiée telle quelle (`aic-dev-export-evidence.sh` copie sans retoucher), garde sa ligne : la clé est le contenu, pas
  le chemin.
- Empreinte des lignes qui décident : la ligne `---` d'ouverture, chaque ligne de l'en-tête, la ligne `---` de
  fermeture, puis chaque ligne du corps qui commence par `VERDICT` suivi de `:` (casse et espaces tolérés, `*`, `_`, `>`
  ou blancs devant), c'est-à-dire le motif que lit `body_verdicts` dans `check-review-evidence.sh`. Chaque ligne perd son
  retour chariot et ses blancs de fin. Inchangée quand on retire un chemin d'une phrase du corps, qu'on renomme le
  fichier (`.ronde2`) ou qu'une copie Windows passe en fins de ligne CRLF. Changée par toute retouche d'un champ
  d'en-tête ou d'une ligne `VERDICT:`.

## Contrats

- Point d'entrée : `bash .ai/scripts/adverse-review.sh … --out=<fichier>` ; les deux fonctions sont locales à cette
  étape et n'ont pas d'autre appelant.
- Exemple : `--out=.docs/features/core/x/review/2026-12-20-1234abcd.md`, à côté de `.docs/features/core/x.md`, crée
  `x/review/` puis dépose la preuve ; un lien `[f](<racine>/a.sh:3)` y devient `[f](a.sh:3)`.
- Erreurs : destination impossible à écrire, ou absente hors de l'endroit canonique : code 2, rien n'est créé, et le
  message nomme la preuve complète, en-tête compris, gardée dans le répertoire temporaire.
- Registre, une ligne par preuve, champs séparés par des tabulations :
  `v1<TAB><date UTC>Z<TAB>delta=sha256:…<TAB>preuve=sha256:…<TAB>verdict=<…><TAB>reviewer=<…><TAB>crossed=<…><TAB>level=<…>`.
  `level=` est vide quand le niveau n'a pas pu être calculé (la preuve vaut alors `trivial`). Écrit par un seul appel
  d'écriture en ajout (`>>`), d'une ligne de moins de 400 octets : des sessions simultanées ne mêlent pas leurs lignes.
- `review_registry_file` (`_lib.sh`) : seul endroit qui décide de l'emplacement. `AI_CONTEXT_REVIEW_REGISTRY` s'il est
  posé, sinon `$XDG_STATE_HOME/ai-context/relectures.registre` si `XDG_STATE_HOME` est absolu, sinon
  `$HOME/.local/state/ai-context/relectures.registre` ; code 1 sans dossier utilisateur.
- `review_evidence_decisive_fingerprint <preuve>` (`_lib.sh`) : `sha256:<hex>` des lignes qui décident ; code 1 si le
  fichier ne commence pas par `---`, si l'en-tête n'est pas fermé, ou sans outil de hachage.
- Échec du registre (emplacement inconnu, empreinte impossible, dossier ou fichier non inscriptible) : code et sortie
  inchangés, avertissement `adverse-review.sh : registre des relectures non écrit (…)` sur la sortie d'erreur.
- Fournisseur unique de `aic-shell/review-evidence-deposit` ; racine `aic-shell` = `.ai/scripts`.
- Consommateur relié par `depends_on` : `core/aic-review-adverse-ai`. Consommateur prévu des deux fonctions du
  registre : `quality/review-evidence-gate` (lot 2).

## Décisions

- 2026-12-20 — **créer plutôt que réutiliser** (trace `.ai/rules/utility-reuse.md`) : requêtes et candidats consignés
  dans `core/aic-review-adverse-ai`, section Décisions. `_vcs_relativize_path` rend relatif un argument qui est tout
  entier un chemin, pas un chemin au milieu d'un texte.
- Une capacité et non deux : les fonctions et la garde servent un seul dépôt et n'ont pas de sens séparément.
- Fiche demandée par la relecture croisée (`aic-review-adverse-ai/review/2026-12-20-335f538f.md`, constat N1) et
  accordée par le mainteneur le 2026-12-20.
- 2026-12-22 — **registre des relectures, étendre plutôt que créer** (trace `.ai/rules/utility-reuse.md`). Décision du
  mainteneur : « Arrêter les raccourcis » (cadrage R19 du pilote, option « registre hors du fichier »). Requêtes :
  `features-search.sh -- empreinte preuve relecture registre journal`, recherche de `_file_sha256`, `decision_fingerprint`,
  `journal_file` et `HOME`/`XDG_` dans `.ai/scripts/*.sh`. Candidats : `_file_sha256` (réutilisé pour le hachage),
  `decision_fingerprint` (empreinte d'un texte entier normalisé en espaces, pas d'une sélection de lignes : écarté),
  le journal de la barrière (`check-delivery-barrier.sh`, dossier Git commun, absent sous TFVC, autre périmètre :
  écarté), `delta-fingerprint.sh` (empreinte du delta, pas de la preuve). Les deux fonctions étendent cette capacité
  plutôt que d'en créer une : elles n'ont de sens qu'avec le dépôt qu'elles attestent.
- 2026-12-22 — **emplacement hors dépôt, dans le dossier utilisateur**, confirmé par le mainteneur (« Dossier
  utilisateur ») : commun aux copies de travail d'un poste, sous Git comme sous TFVC, jamais versionné, sans fichier
  d'exclusion à ajouter. **C'est la première fois qu'un script d'AI Context écrit hors du dossier du projet** (relevé du
  pilote : aucun script de `.ai/scripts` n'écrivait dans le dossier utilisateur). Le fichier contient, une ligne par
  preuve déposée : la version du format, la date UTC, l'empreinte du delta relu, l'empreinte des lignes qui décident,
  le verdict, le relecteur (`codex` ou `claude`), l'indication croisé ou non et le niveau. Il ne contient ni chemin, ni
  nom de fichier, de fiche, de dépôt ou de branche, ni message, ni texte de la revue ou d'une fiche, ni identité de la
  personne. Le choix tient dans `review_registry_file` : en changer coûte une ligne.
- 2026-12-22 — **empreinte des lignes qui décident, pas du texte entier** : retirer un chemin personnel du corps, geste
  imposé par `check-text-hygiene.sh`, ne doit pas faire passer une preuve honnête pour retouchée.

## Validation

- `tests/unit/test-adverse-review.sh`, section « Dépôt de la preuve » et fin de la section « Contre-avis » : dossier
  absent, trois refus hors de l'endroit canonique, chemins et frontières, blancs, contre-avis.
- Même fichier, section « Registre des relectures » : ligne et champs, ajout en fin, rien sur repli ni sur contre-avis,
  empreinte inchangée (chemin retiré, renommage, CRLF) ou changée (verdict, champ d'en-tête), registre non inscriptible,
  emplacement (variable, `XDG_STATE_HOME`, dossier utilisateur, sans dossier utilisateur). Garde finale : tout le test
  tourne avec un registre et un `XDG_STATE_HOME` jetables, et l'emplacement par défaut n'est jamais créé ; le vrai
  registre du poste n'est jamais lu.
- `bash .ai/scripts/check-features.sh --no-write` (racine, unicité et type de la capacité).

## Risques

- Une racine écrite autrement que par le système (casse différente, chemin Windows) n'est pas reconnue : elle reste
  absolue et le contrôle d'hygiène peut la refuser.
- Retirer les blancs change le rendu d'un saut de ligne Markdown ; le sens du texte reste le même.
- **Limite du registre, connue et acceptée** : il atteste que ce script a déposé la preuve, pas qu'un vrai relecteur a
  tourné. Un faux programme `codex` placé dans le `PATH` produit une preuve et une ligne en règle (mesuré le
  2026-12-21), et une ligne peut être ajoutée à la main. Il arrête l'accident et le raccourci, pas la fraude délibérée.
- Le registre n'existe que sur le poste qui a déposé : une preuve contrôlée sur un autre poste, ou en intégration
  continue, n'y a pas de ligne. Les preuves déjà versionnées n'en ont pas non plus.
- Un chemin personnel écrit sur la ligne `VERDICT:` elle-même, puis retiré, change l'empreinte.
- Tout test qui lance `adverse-review.sh --out` sans poser `AI_CONTEXT_REVIEW_REGISTRY` écrit dans le registre réel du
  poste : `test-check-review-evidence.sh` et `test-aic-dev-export-evidence.sh` le font aujourd'hui (hors périmètre core,
  isolement prévu dans le lot 2).

## Cross-refs

`core/aic-review-adverse-ai` (producteur de la relecture), `quality/review-evidence-gate` (lecteur de la preuve),
`core/aic-shell-decision-counter-opinion` (autre capacité du même script, pour le contre-avis).

## Historique / décisions

- 2026-12-20 : création, exigée par la relecture croisée du lot « dépôt de la preuve » et accordée par le mainteneur.
- 2026-12-22 : registre des relectures (lot 1 du cadrage « preuve de relecture non retouchable ») : une ligne par preuve
  de delta déposée, deux fonctions partagées dans `_lib.sh`, aucun effet sur un contrôle.
