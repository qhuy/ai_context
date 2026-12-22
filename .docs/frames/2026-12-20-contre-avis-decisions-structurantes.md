---
frame_id: "2026-12-20-contre-avis-decisions-structurantes"
status: "draft"
scope_probable: "quality (relais vers core et workflow)"
route: "feature"
level: "high"
evidence: "Lecture de v1.33.0 (640d50d3) : adverse-review.sh, check-review-evidence.sh, delta-fingerprint.sh, aic.sh, .githooks/commit-msg ; rejeu de l'historique de .docs/pilots (57 commits) ; durées de 108 preuves de relecture ; registre de pilotage du 2026-12-20, non commité à cette date."
next_hint: "Décision du 2026-12-20 : lots 1 à 3, sans le lot 4 (bloc D1 en fin de document). Lot 1 fait ; lot suivant : 2, vérifier en signalant."
created_at: "2026-12-20"
updated_at: "2026-12-20"
---

# Frame 2026-12-20 — Contre-avis contrôlé sur les décisions structurantes

## Intention

Le mainteneur trouve le pilote « trop docile et peu challenger ». Entre un profil écrit et une étape contrôlée, il a
choisi l'étape contrôlée : un autre modèle donne un contre-avis avant qu'une décision structurante soit inscrite, et
un contrôle refuse une décision sans contre-avis.

## Verdict

Faisable, en réutilisant le lanceur de la relecture croisée et avec un petit contrôle neuf. Deux corrections à la
demande :

1. Le contre-avis porte sur la **proposition**, avant que la question soit posée, pas sur la décision déjà prise.
2. Un **essai sans code** passe avant la construction : rien ne prouve encore qu'un contre-avis change une décision.

## Challenge de la demande

- **Le commit arrive trop tard.** Le 2026-12-20, treize décisions étaient inscrites et deux lots commités alors que le
  registre lui-même n'était pas suivi par Git. Dans l'historique, après la création d'un registre, les commits ne
  montrent que 1 sujet ajouté et 2 abandonnés : la croissance d'un périmètre ne se voit pas dans Git. Un refus au
  commit garantit la trace, pas le moment.
- **Le modèle invoqué n'est pas bloquant.** « Comme pour la relecture du code » : aujourd'hui `.githooks/commit-msg`
  avertit et accepte, `aic.sh ship` rend 0, et le refus est une consigne de `aic-ship`. Le contrôle des décisions
  serait plus strict que celui du code.
- **Les deux symptômes ne prouvent pas de mauvaise décision.** Cinq choix sur cinq conformes à la recommandation
  peuvent aussi venir de bonnes recommandations. Sur les vingt-quatre sujets, douze sont en `inbox` et six en
  `triage` : notés, pas lancés. Une partie vient de demandes du mainteneur.
- **Conséquence** : le contre-avis doit viser aussi les demandes du mainteneur (ouvrir un chantier), pas seulement les
  recommandations de l'agent.

## 1. Périmètre : reconnaître une décision structurante

Critère humain, un seul suffit : elle ouvre, élargit ou abandonne un chantier ; elle adopte, retire ou affaiblit une
règle ou une protection ; revenir en arrière coûte plus qu'un lot. Appliqué aux treize décisions du 2026-12-20, il en
retient cinq. Les autres (ordre des lots, accord de commit, consignes de travail) sont ordinaires.

Marqueur lu par le script : un bloc sous le titre exact `## Décisions structurantes`, dans un fichier daté de
`<docs_root>/pilots/` ou `<docs_root>/frames/`. Le titre de section est nécessaire : des registres et cadrages
existants utilisent déjà `### D1 —` pour des constats (`.docs/pilots/2026-11-06-cout-chantier-multi-lots.md:60`,
`.docs/frames/2026-09-22-revue-smells-axes.md:188`). Aucun fichier existant ne porte ce titre de section.

```text
## Décisions structurantes

### D1 — <titre>

- Question : <ce qui est à trancher>
- Options : A — <…> ; B — <…>
- Recommandation : A — <raison>
- Faits : <preuves utiles>
- Contre-avis : <fichier> | dispensé — <raison>
- Choix : <vide tant que rien n'est décidé> | A — <mots du mainteneur>
- Réponse au contre-avis : <ce qui est retenu ou écarté, et pourquoi>
```

Hors d'atteinte : une décision restée dans la conversation ; une décision structurante inscrite comme ordinaire ; un
dépôt qui n'utilise ni registre ni cadrage ; l'ordre réel des faits (contre-avis obtenu après le choix).

## 2. Contre-avis

- **Contenu exigé**, quatre rubriques non vides : `Objection`, `Coût si la décision est fausse`, `Meilleur argument
  contre la recommandation`, puis `VERDICT: favorable | favorable avec réserves | défavorable`.
- **Auteur** : l'autre fournisseur que l'agent qui recommande. S'il ne répond pas, le même fournisseur dans un
  processus neuf, avec la mention « non croisé » : c'est déjà le repli de `adverse-review.sh`. Si personne ne répond :
  la décision reste sans choix, ou le mainteneur dispense, avec une raison écrite. Une dispense est acceptée et
  toujours affichée. Le script ne peut pas prouver qu'elle vient du mainteneur.
- **Pas de veto** : un avis défavorable n'empêche pas la décision ; il rend obligatoire la ligne « Réponse au
  contre-avis ». C'est la différence de fond avec la relecture du code, où `blocked` refuse.
- **Emplacement** : à côté du registre, fichier daté `<nom du registre>-D1-contre-avis.md`. Il n'est pas sous
  `features/…/review/` : une décision de pilotage n'a pas toujours de fiche, et ce dossier est exclu de l'empreinte.
- **Lien au texte exact** : `decision: sha256:…` calculé sur le titre et les lignes Question, Options, Recommandation,
  Faits (espaces normalisés). Toute retouche périme le contre-avis. Les lignes Contre-avis, Choix et Réponse sont hors
  empreinte : inscrire le choix ne périme rien. La lettre du choix doit exister dans Options ; une réponse hors liste
  oblige à compléter Options, donc à redemander un contre-avis sur la vraie option.

## 3. Contrôle

| Constat | Effet | Pourquoi |
|---|---|---|
| Bloc avec un Choix, sans contre-avis ni dispense motivée | Refus | Marqueur explicite, aucune interprétation |
| Contre-avis introuvable, d'une autre décision, périmé, rubrique vide ou verdict illisible | Refus | Comparaison exacte |
| Choix dont la lettre n'est pas dans Options | Refus | Comparaison exacte |
| Avis défavorable ou avec réserves sans réponse | Refus | Champ vide |
| Bloc sans Choix | Accepté | Proposition en cours |
| Contre-avis non croisé ; dispense | Signalé | Légitime avec un seul fournisseur |
| Sujet abandonné, ou ajouté à un registre existant, sans décision structurante qui le cite | Signalé | Peut être un détail : le script ne sait pas juger |

Où : `commit-msg` (lit le contenu indexé, ne se déclenche que si un registre ou un cadrage est indexé) et la liste des
contrôles de `aic.sh ship`. Pas de hook de session au départ : les écritures par Bash leur échappent.

Preuve d'absence de faux refus : cas rouges (une ligne du tableau chacun) ; cas verts : registre ancien sans la
section, cadrage avec `### D1 —` hors section, proposition sans choix, choix conforme, retouche de Choix seule,
dispense motivée, avis non croisé, fichier non indexé modifié, commit sans registre ; rejeu du contrôle sur tous les
commits de l'historique qui touchent `pilots/` ou `frames/`, zéro refus attendu. Le refus n'est activé que si ce rejeu
est vert ; sinon le contrôle signale.

## 4. Solution la plus simple

| Voie | Ce qu'elle apporte | Coût | Avis |
|---|---|---|---|
| A. Module de relecture « décision » ajouté à la relecture du delta, aucun script | Un avis quand le registre est livré | Presque nul | Écartée : arrive après l'exécution, et tout changement du delta la périme |
| B. Objection écrite par le même modèle dans la question | Objection visible au bon moment | Presque nul | Écartée comme réponse seule : règle écrite de plus, mêmes angles morts |
| C. Mode décision dans `adverse-review.sh` et dans `check-review-evidence.sh` | Réutilise tout | Moyen | À moitié : le contrôle de preuve suppose un delta, un niveau et un veto, trois notions fausses ici |
| D. Mode décision dans `adverse-review.sh`, petit contrôle neuf | Lanceur, repli, délai, lecture seule et intégrité repris ; contrôle court | Moyen | **Retenue** |
| E. Mécanisme entièrement nouveau | Rien de plus que D | Élevé | Écartée |

Les fonctions de lecture d'en-tête de `check-review-evidence.sh` (lignes 121, 133 et 208) passent dans `_lib.sh` au lieu
d'être recopiées. Le moratoire de `CONTRIBUTING.md` sur la croissance du bash demande une justification dans la fiche.

Coût par décision :

- **Durée** : médiane de 174 s, neuvième décile de 245 s, maximum de 588 s sur 108 relectures de code tracées
  (`duration_s`). Hypothèse : un contre-avis, qui lit moins, dure au plus autant. Cinq décisions structurantes par
  jour de pilotage représentent alors environ 15 minutes d'attente.
- **Jetons** : 16 106 au démarrage d'une relecture Claude (mesure du 2026-11-17, fiche `core/aic-review-adverse-ai`).
  Total par contre-avis : Hypothèse, de 30 000 à 100 000 jetons lus ; aucune preuve du dépôt ne trace ce total.

## 5. Limites

| Risque | Ce qui le réduit | Ce qui reste |
|---|---|---|
| Contre-avis creux | Quatre rubriques, autre fournisseur, réponse obligatoire | Le script ne juge pas la qualité |
| Rituel rempli pour passer | Critère étroit, dispense autorisée et affichée, règle d'arrêt | Un agent peut inscrire une décision comme ordinaire |
| Contre-avis obtenu après coup | Empreinte sur la proposition ; objection citée dans la question | Ordre réel non prouvable |
| Ralentissement | Décisions structurantes seulement ; une passe, jamais de boucle | Environ trois minutes par décision |
| Proposition biaisée par l'agent | Le relecteur lit le registre et les preuves citées | Un fait omis reste invisible |

Règle d'arrêt : après dix décisions structurantes, si aucun contre-avis n'a changé un choix, une option, un périmètre
ou une condition, retirer l'étape.

## 6. Rattachement

- **Fiche porteuse proposée** : `quality/review-evidence-gate` (active), étendue de « preuve liée au delta » à « preuve
  liée à une proposition ». À confirmer par le mainteneur.
- **Pas** `workflow/decision-trace-format` : elle traite les décisions prises *sans* l'utilisateur et exclut le contrôle
  automatique et le registre séparé. **Pas** de fiche neuve : budget B0 de `.ai/guardrails.md`.
- **Relais** : `quality` vers `core` (`core/aic-review-adverse-ai`, mode décision ; `core/aic-surface-canonical`, liste
  de `aic.sh ship`) ; `quality` vers `workflow` (`workflow/aic-pilot` et `workflow/git-hooks`, toutes deux closes : une
  ligne d'historique, ou une réouverture si le contrat change).
- **Miroirs `template/`** : `adverse-review.sh`, nouveau contrôle, `_lib.sh`, `aic.sh`, `commit-msg`, gabarit de
  registre, procédure `aic-pilot` (surfaces Claude et Codex).

## 7. Lots

| Lot | Domaine | Fichiers | Tests et preuve attendue |
|---|---|---|---|
| 0. Essai sans code | aucun | Aucun fichier du dépôt | Cinq propositions passées, réécrites sans leur issue, soumises à l'autre fournisseur ; durée et jetons relevés ; le mainteneur dit pour chacune « utile » ou « inutile ». Moins de deux utiles : arrêt |
| 1. Produire le contre-avis | core | `adverse-review.sh` (`--decision=<fichier>#D1`), `_lib.sh` (lecture du bloc, empreinte), miroirs, `test-adverse-review.sh` | CLI simulée : autre fournisseur, repli non croisé, aucun répondant, rubrique manquante, bloc absent ; mode existant inchangé (tests actuels verts) ; un appel réel |
| 2. Vérifier, en signalant | quality | `check-decision-review.sh`, miroir, test dédié, gabarit de registre | Chaque refus du tableau en rouge, chaque cas vert ; rejeu de l'historique sans refus |
| 3. Poser l'étape dans le pilotage | workflow | `aic-pilot/workflow.md` (deux surfaces, deux miroirs) | Les phrases « challenger » remplacées, pas ajoutées : volume de texte constant ou en baisse ; parité des skills ; un pilotage réel avec un bloc complet |
| 4. Refuser | quality, relais core et workflow | `commit-msg`, liste de `aic.sh ship`, miroirs, `MIGRATION.md` | Vrai commit refusé sur le cas rouge, accepté sur les verts ; commit sans registre : aucun appel au contrôle |

Le lot 4 attend la fusion du lot qui donne à `aic.sh ship` un code de refus, et le rejeu vert du lot 2.

## Non couverts

- Décisions inscrites dans les fiches ; décisions prises seulement dans la conversation.
- Cadrages : même format accepté par le script, mais la procédure `aic-frame` n'est modifiée qu'après la règle d'arrêt.
- Rendre bloquante la preuve de relecture du code : sujet distinct, déjà suivi dans le registre de pilotage.
- Contrôle dans les pipelines serveur ; débat à plusieurs tours ; note de qualité d'un contre-avis.

## Incertitudes classées

| Point | Classe |
|---|---|
| Un contre-avis change-t-il réellement des décisions ? | Bloquant pour les lots 1 à 4 ; tranché par le lot 0 |
| Fiche porteuse | À valider avec le lot 1 |
| Durée et jetons d'un contre-avis | Hypothèse de travail, mesurée au lot 0 |
| Classement « ordinaire » abusif | Risque accepté ; signalements relus au bout de dix décisions |
| TFVC : pas de hook Git | À valider au lot 4 ; seul `aic.sh ship` couvrirait ce cas |

## Meilleur argument contre cette recommandation

L'essai du lot 0 juge cinq décisions dont le mainteneur connaît déjà l'issue : l'échantillon est petit et l'avis peut
être biaisé. Il peut faire abandonner une étape utile, ou valider une étape qui deviendra un rituel. Il est retenu
quand même parce qu'il ne coûte qu'une quinzaine de minutes et n'ajoute aucune ligne au dépôt, alors que la construction
touche un hook diffusé à tous les projets.

## Décisions structurantes

### D1 — Construire l'outil de contre-avis sans blocage

- Question : après l'essai du lot 0, faut-il construire l'outil de contre-avis, et jusqu'où ?
- Options :
  - A — Outil sans blocage : lots 1 à 3 (une commande produit l'avis, un contrôle le vérifie et signale, la procédure de
    pilotage pose l'étape), sans le lot 4.
  - B — Outil complet : lots 1 à 4, avec refus au commit et à la livraison d'une décision sans contre-avis.
  - C — Aucun code : redemander un avis à la main, avec la consigne de l'essai, quand une décision le mérite.
- Recommandation : A — l'essai montre que les avis apportent des arguments nouveaux, mais rien ne prouve encore qu'ils
  changent une décision ; un refus diffusé à tous les projets serait prématuré. Le lot 4 reste possible plus tard.
- Faits : cinq avis obtenus en 432 secondes (54 à 134 secondes chacun), tous avec un fait ou un argument absent du
  registre de pilotage ; aucun avis pleinement favorable, et aucun témoin fait avec une bonne décision connue ; objectif
  du mainteneur : « moins de règles littéraires, plus de vérification ; un contrôle absolu de ce que fait l'IA » ; règle
  d'arrêt prévue après dix décisions (section 5) ; moratoire sur la croissance du bash dans `CONTRIBUTING.md`.
- Contre-avis : 2026-12-20-contre-avis-decisions-structurantes-D1-contre-avis.md
- Choix : A — décision du mainteneur du 2026-12-20, prise après l'essai du lot 0 et avant ce contre-avis, demandé pour
  éprouver l'outil.
- Réponse au contre-avis : à donner avant le lot 2. L'avis est défavorable : il propose de s'arrêter au lot 1 et de
  l'essayer sur de vraies décisions ouvertes.
