# Worklog — workflow/knowledge-reference-extraction

## 2026-11-28 — création
- Feature créée via `.ai/workflows/feature-new.md`
- Scope : workflow
- Intent initial : Extraire ou rapatrier les règles métier d'un projet dans ses propres fiches de référence
- Cadrage validé par l'utilisateur (aic-frame) ; recherche préalable : aucune fiche existante ne couvre l'extraction ou le rapatriement de références.

## 2026-11-28 — convention de nommage
- Décision utilisateur : un seul dossier `reference/` par projet ; id `<domaine>-<objet>-<aspect>` en vocabulaire métier ; règle transverse (RGPD) = une seule référence sous le domaine qui la décide, exceptions de domaine en petites références dépendantes.
- Option « un dossier par domaine » écartée : nouveau dossier à chaque domaine et pas de place naturelle pour une règle transverse.

## 2026-11-28 — lot 1 documentaire
- Guide `.ai/workflows/business-knowledge.md` : nouvelle section « Créer la référence d'un projet » (nommage et rangement, extraction du code, rapatriement).
- Gabarit `.docs/pilots/0000-template-reprise.md` : section « Création de la référence ».
- Miroirs `template/` régénérés par la seule substitution `.docs` → `{{ docs_root }}` (seul écart historique, vérifié sur HEAD).
- Comportement cité, lu dans le code : une référence `deprecated` sort de l'inventaire des copies (`.ai/scripts/knowledge.sh:665-666`, `673-674`) ; un lien vers une fiche obsolète est signalé `retired` (`knowledge.sh:766`).
- Preuves : `check-dogfood-drift.sh` rc=0 ; tests unitaires business-knowledge-pointers, features-search-rules, knowledge-business-links, knowledge-copy-campaign, knowledge-copy-control, knowledge-large-index, knowledge-neighbor-repos, knowledge-rule-copies : tous rc=0.
- Statut passé à `active`. Restent : essai sur copie jetable de bobv2, essai réel avec temps humain.

## 2026-11-28 — essai de rapatriement sur copie jetable d'un dépôt de test
- Copies jetables dans le dossier temporaire de la session : dépôt de test `ticketing.apps` (ce n'est pas bobv2, qui est le dépôt TFVC ; `docs/` réel, outillage rendu par `copier copy --vcs-ref=HEAD` avec ses réponses Copier, car le dépôt est en v1.4.0 sans commande `copies`) et bob-cadrage (`.docs`, `.ai`). `.ai/neighbors.local` de la copie de test pointe la copie de bob-cadrage. Dépôts réels intacts : empreintes `docs` ticketing.apps `2f7c3a81e222` et `.docs` bob-cadrage `b01edbb94b63` identiques avant et après.
- Référence rapatriée : `feature://bob-cadrage/bobv2/beneficiaire-conditions-modification` → `docs/features/reference/billet-beneficiaire-modifiable.md` (scope `reference`, statut `done` conservé, signatures de l'essai du 2026-11-27). `check-features` : la fiche passe (les autres échecs viennent des chemins de code absents de la copie) ; `check-feature-docs` PASS.
- Constat 1 (erreur d'agent, déjà couverte par le guide) : valeurs `copy_values` écrites entre guillemets → inventaire refusé (« caractère hors liste blanche ») ; le guide l'interdit déjà (« sans guillemets »). Corrigé dans la copie.
- Constat 2 (manque du guide, corrigé) : le statut de la référence rapatriée n'était pas dit. Guide précisé : même statut, ligne d'historique citant l'ancienne, citable mais non vérifiée tant qu'aucune relecture n'est reprise ou refaite. L'originale n'avait d'ailleurs aucune ligne de relecture signée.
- Constat 3 : dans ticketing.apps, aucune fiche ne vise l'ancienne référence ; l'étape « relier en local » a été testée par un lien simulé (`front/ticketing-customer-orders`).
- Contrôles : lien vers l'ancienne active → aucun problème ; ancienne passée `deprecated` avec renvoi → `check-links` signale « fiche obsolète ou archivée » ; lien réécrit en local → aucun problème ; `copies` sur l'ancienne refusé (« référence retirée ») ; `check-links --copies` : une seule copie probable, `front/ticketing-admin-second-market-settings` l.158 par `NB_MOD_BENEF` (faux positif connu de l'essai du 2026-11-27) ; `impacts` sur la nouvelle : la fiche reliée.
- Temps : 87 s d'outillage machine pour l'essai (recréation à contrôles) ; temps humain non mesuré ici, réservé à l'essai réel.
- Guide et miroir : `check-dogfood-drift` rc=0, `test-business-knowledge-pointers` rc=0.

## 2026-11-28 — essai réel d'extraction : seuil fiscal de revente (bobv2, dépôt TFS)
- Famille choisie par l'utilisateur : seuil fiscal de revente au second marché. Code lu en lecture seule dans `<dépôt bobv2>` (bobv2, TFVC, Copier v1.19.0, `docs_root: .docs`) : `sp_2nd_get_tax_info.sql` (défauts 30 et 2 000 lignes 25-26, `2NDSEUILNIF` ligne 34, paramétrage lignes 37-40, conditions lignes 112-119 et 206-213) ; `sp_ws_2ndsetlisting.sql` (blocage `2ND_IS_TAXID_MD` lignes 208-210, ajout de la mise en vente en cours lignes 781-782, appel ligne 842, B2B/B2C lignes 859-861, erreur 120384 ligne 869).
- Brouillon écrit dans le dépôt TFS : `.docs/features/reference/revente-vendeur-seuil-fiscal.md` (fichier local, non ajouté à TFVC ; l'enregistrement reste à l'humain). `check-feature-docs` PASS, `check-features` : la fiche passe.
- 5 questions métier consignées, aucune tranchée : Q1 client sans pays fiscal (règle changée en octobre 2026, fiche de cadrage en retard) ; Q2 asymétrie client/société ; Q3 contrôle préalable (indicateur étroit) contre mise en vente (indicateur large) ; Q4 période de décompte ; Q5 paramétrage sans filtre d'année à la mise en vente, contre filtre annuel et repli 1 revente / 50 € pour le blocage du paiement des vendeurs (`back/nif-payout-blocage-defaut.md`).
- Règle voisine repérée et laissée hors de la référence : blocage du paiement des vendeurs sans identifiant fiscal.
- Inventaire (copie jetable du dépôt TFS, outillage rendu depuis `main`) : 6 fiches candidates — `back/adyen-lien-paiement-payout-revente`, `back/marche-secondaire-creation-listing-ws-partenaire`, `back/marche-secondaire-parametrage-fiscalite-frais`, `back/nif-payout-blocage-defaut`, `back/payout-forcage-manuel-generique`, `sql/proprietaire-billet-second-marche`. Côté bob-cadrage (non repris : autre dépôt) : `bobv2/revente-controle-fiscal`, work items 27843, 27895, 27909, 27944, 28063.
- Constats sur le guide, corrigés : (1) une fiche `reference` est contrôlée avec les sections d'une fiche (Résumé, Objectif, Décisions, Validation) : 9 puis 6 avertissements tant qu'elles manquaient ; (2) `copy_values` choisie trop tôt : les copies écrivent le seuil de plusieurs façons (`2 000`, `2000`, `seuil_CA`) ; à fixer à la préparation de la campagne. Retiré de la référence.
- Erreur d'agent corrigée en cours : une insertion de sections est tombée dans la citation d'en-tête (première occurrence du titre « Historique / décisions ») ; repérée par l'avertissement restant.
- Guide et miroir : `check-dogfood-drift` rc=0 ; tests business-knowledge-pointers et features-search-rules rc=0.
- Reste : relecture métier chronométrée (temps humain), puis décision du lot 2.

## 2026-11-28 — relecture humaine chronométrée (seuil fiscal)
- Relecture de `revente-vendeur-seuil-fiscal.md` (dépôt TFS) : début 11:05:59, fin 11:07:54, soit **1 min 55 s** de temps humain.
- Décision : « le code est correct partout » ; Q1 à Q5 tranchées en faveur du comportement actuel, reportées dans « Décisions » de la référence.
- Ligne de relecture signée non encore posée : signataire à confirmer. Référence toujours `draft`.
- Lecture : temps humain très court par rapport à l'extraction ; les questions posées en langage métier, avec le comportement actuel du code en regard, ont permis une décision en bloc. Une mesure isolée : à confirmer sur une autre famille avant d'en tirer une règle.
- Signataire confirmé par l'utilisateur : qhuy. Ligne de relecture signée ajoutée, référence passée `active`, bandeau « brouillon » retiré. Toujours non ajoutée à TFVC.

## 2026-11-28 — campagne de reprise des copies de `revente-vendeur-seuil-fiscal` (dépôt TFS)
- Écritures dans la copie de travail réelle `<dépôt bobv2>/.docs/`, pas de `tf add` : `features/reference/revente-vendeur-seuil-fiscal.md` (modifiée : `copy_values: [2000]` + ligne d'historique) et `pilots/2026-11-28-reprise-seuil-fiscal.md` (nouveau). Outillage : miroir jetable rendu depuis ai_context `main`, `.docs` réel resynchronisé avant chaque commande ; le miroir n'est jamais une source.
- `copy_values` : « 30 » refusé par l'outil (3 caractères minimum), « 2 000 » écrit seulement dans la référence ; seule `2000` figure dans une copie connue. Une copie fidèle écrite « 2 000 » serait classée divergente (sens sûr).
- Classement : 6 fiches candidates, **aucune copie fidèle**, donc **aucune reprise** et aucun lien `knowledge_applies` posé. Divergences : R1 `back/marche-secondaire-parametrage-fiscalite-frais` (seuils présentés comme saisis librement par le club, sans défaut, règle « non lue », alors que le code a des défauts 30 et 2000, `sp_2nd_get_tax_info.sql` l.25-26 et 37-40) ; R2 `back/marche-secondaire-creation-listing-ws-partenaire` l.120-125 (aucune valeur de seuil ni période, `--check` code 2). Faux positifs (règle voisine ou historique) : `adyen-lien-paiement-payout-revente`, `nif-payout-blocage-defaut`, `payout-forcage-manuel-generique`, `sql/proprietaire-billet-second-marche` ; `knowledge_not_copy` proposé, non écrit.
- Enseignement sur l'outil : `--check` rend « fidèle » (code 0) pour `parametrage-fiscalite-frais` l.129-135 par la seule présence de `2000`, alors que l'agent juge la fiche divergente : le code 0 est nécessaire, pas suffisant.
- Preuves (miroir resynchronisé) : `copies` liste toujours les 6 candidates ; `check-links --copies` rc=0 ; `impacts` = « Aucun livrable lié » (attendu : rien n'est repris). `check-features.sh` du dépôt TFS : rc=1 (échecs préexistants hors fiche touchée, non énumérés), la référence est ✓ ; `check-feature-docs.sh` rc=0, référence ✓.
- Survie au `copier update` (preuve) : `copier.yml` d'ai_context ne déclare `_skip_if_exists` que pour `.ai/project`, mais Copier ne touche que les chemins rendus par le sous-dossier `template/` ; ce gabarit ne contient sous `{{docs_root}}/features` que des `.gitkeep` et sous `pilots/` que `0000-template*.md.jinja` : la fiche `features/reference/…` et le pilote daté ne sont pas rendus. Réserve : un `copier update` fait un merge à trois voies, il ne supprime pas un fichier absent du gabarit. Non exécuté ici (dépôt TFS en v1.19.0, non Git).
- Reste : décisions R1 et R2 ; enregistrement TFVC par l'humain.

## 2026-11-28 — lot 3 cadré et décidé (références non relues, incohérences visibles)
- Demande utilisateur : consigner les incohérences dans les références, les remonter à chaque question sur le sujet, statut « publiable avec incohérences », pour migrer en masse sans intervention humaine.
- Cadrage (aic-frame, niveau élevé) : la séparation « en vigueur » / « vérifiée » existe déjà pour les règles du hub (`.ai/scripts/knowledge.sh:212-245`, `932-935`) mais pas pour les références d'un projet ; les divergences des copies ne vivent que dans le fichier de pilotage, introuvable par une recherche.
- Décision utilisateur (« Oui ») : l'invariant « jamais publiée sans relecture signée » est remplacé : publication `active` sans signature, bandeau « non relue » en tête du corps, section `## Incohérences ouvertes` (écarts de la règle + copies divergentes), étiquette dans la recherche, contrôle `check-links` des divergences périmées. Garde-fous : l'agent ne tranche, ne signe ni ne remplace une copie divergente.
- Fiche mise à jour : Périmètre (lot 3), Hors périmètre, Invariants, Décisions, Validation, Historique, `progress`. Aucun code écrit.
- Reste : implémenter le lot 3 (guide, gabarits, recherche, check-links, tests), puis essai sur la référence du seuil fiscal.

## 2026-11-28 — lot 3 implémenté (non commité)
- Calcul depuis le corps, jamais stocké : `knowledge_reference_review_json` (`.ai/scripts/_knowledge.sh`) lit la ligne « - AAAA-MM-JJ : règle relue par <auteur> » de « Historique / décisions » (la plus récente fait foi) et les lignes du tableau « Incohérences ouvertes » avec leurs liens `feature://` ; blocs de code ignorés ; identique en locale C et UTF-8.
- `features-search.sh` : champ JSON additif `review` sur les seules fiches `reference`/`contract` ; texte « relecture : relue le … par … » ou « non relue par le métier », puis « incohérences ouvertes : N (ids) ». Champ interne `_type` retiré de la sortie.
- `knowledge check-links` : problème `stale_divergence` (incohérence qui cite une fiche locale absente ou close) ; compte comme un problème de lien (bloque en `--strict`). Non contrôlés : le passage cité, les fiches d'un autre dépôt. Écart à la fiche corrigé : `knowledge search` ne couvre que le hub, l'étiquette va dans `features-search.sh` seulement.
- Guide : nouvelle sous-section « Référence non relue et incohérences ouvertes » (bandeau, format du tableau, calculs, interdits de l'agent) ; extraction étape 1 et 4, campagne étape 6, liste des problèmes de `check-links`, tableau « Retrouver ». Gabarit de pilotage : renvoi vers la section de la référence. Miroirs `template/` mis à jour.
- Preuves : `check-dogfood-drift` rc=0 ; 13 tests du périmètre rc=0 (`test-knowledge-reference-review` nouveau, `test-features-search*`, `test-knowledge-*`, `test-business-knowledge-pointers`) ; suite complète non lancée.
- Essai réel (dépôt TFS, copie de travail, sans `tf add`) : R1 et R2 inscrites en « Incohérences ouvertes » de `revente-vendeur-seuil-fiscal.md` ; recherche sur le miroir : « relue le 2026-11-28 par qhuy » et « incohérences ouvertes : 2 (R1, R2) » ; `check-links` : 0 `stale_divergence` ; `check-feature-docs` du dépôt TFS : PASS sur la référence.
- Reste avant commit : traces chez les propriétaires des scripts (core/knowledge-source-contract, core/aic-shell-knowledge-frontmatter-records, core/feature-intent-retrieval, workflow/knowledge-publish-search-link) ; les trois premiers sont du scope core (HANDOFF).

## 2026-11-28 — lot 3 : traces des propriétaires et suite unitaire
- Traces d'historique ajoutées (exigées par la porte de fin de tour) chez `core/aic-shell-knowledge-frontmatter-records`, `core/knowledge-source-contract`, `core/feature-intent-retrieval` (HANDOFF workflow → core annoncé à l'utilisateur) et `workflow/knowledge-publish-search-link` ; `check-feature-freshness --worktree --strict` OK.
- `tests/run-unit-tests.sh` : 121/121 PASS (243 s).
- Non lancé : `check-baseline-regression.sh` et Phases 1 à 3 bis de `.ai/workflows/quality-gate.md` ; l'état reste « Modification vérifiée », pas « Prêt à livrer ». Rien de commité.

## 2026-11-28 — validation « Prêt à livrer » du lot 3 : revue bloquée, corrections
- Phase 1 et 2 : tous les contrôles structurels rc=0 (shims, skills, config, références, check-features, check-feature-docs, couverture, fraîcheur, check-links --gate --copies, dérive, hygiène) ; contexte 3 207 caractères. Phase 3 : check-feature-docs --strict PASS ; `progress.phase` reste `implement` (avertissement). Phase 3 bis : `BASELINE: ok reason=suite-verte`.
- Revue adverse Codex (gpt-5.6-sol, effort high, niveau risky) : `blocked`, preuve `review/2026-11-28-537b8ae3.md`. Trois constats, vérifiés contre le code :
  1. parcours sans humain contradictoire (comportement attendu de la fiche, gabarit de pilotage) — corrigé : fiche (description, comportement attendu), gabarit et miroir, guide ;
  2. le parseur de corps partagé n'a pas de contrat de capacité (la capacité `aic-shell/knowledge-frontmatter-records` exclut la lecture des fiches) — fondé ; décision humaine demandée (contrat du scope core) ;
  3. une signature vide comptait comme relecture — corrigé : auteur et preuve non vides exigés (séparateur « — » ou virgule), grammaire écrite dans le guide, 6 cas ajoutés au test (deux locales).
- Après corrections : dérive rc=0 ; test-knowledge-reference-review, test-knowledge-copy-campaign, test-business-knowledge-pointers rc=0. Revue de vérification (`--previous`) à relancer après le constat 2 ; boucle bornée à cette ronde.

## 2026-11-28 — deux revues Codex bloquées : arrêt humain
- Option A appliquée (accord utilisateur) : lecteur sorti dans `.ai/scripts/_knowledge-review.sh`, contrat `core/aic-shell-knowledge-reference-review` ; `_knowledge.sh` revenu à l'identique, traces retirées des deux fiches core concernées ; contrôles et 8 tests verts.
- Revue de vérification Codex (`review/2026-11-28-07471285.md`) : `blocked`. P1 et P3 levés ; P2 non levé (recherche de réutilisation non consignée, `.ai/rules/utility-reuse.md:14-24`) ; N1 manqué au premier passage, confirmé : la recherche étiquette « non relue par le métier » toute fiche `contract`, y compris les contrats techniques (essai : `core/aic-shell-knowledge-frontmatter-records`) ; N2 confirmé : un bloc à tildes `~~~` n'est pas ignoré (essai : fausse relecture acceptée). Second `blocked` : boucle bornée atteinte, décision humaine.
- Relecture Codex de la migration dans le dépôt TFS (lecture seule, `review/2026-11-28-migration-seuil-fiscal-codex.md`) : `blocked`. Confirmé dans `sp_2nd_get_tax_info.sql:44-104` : la référence signée se trompe sur la période (années des reventes depuis l'an dernier sans borne haute, plus toutes les années de séance des annonces en vente) et sur ce qui est compté (annonces en vente ou en achat incluses, statut « payé » seul jamais compté). Autres constats : C6 contient une copie partielle (rôle de `2NDSEUILNIF`), passage C3 l.203-204 oublié, R1 et sa question imprécis, 30 / 2 000 sont des valeurs de repli, effet du montant du lot sur chaque colisteur absent de la référence.
- Enseignement : la relecture humaine de 1 min 55 s n'a pas détecté ces erreurs d'extraction ; la relecture croisée par un second modèle, si.

## 2026-11-28 — référence du seuil fiscal corrigée (dépôt TFS) et relue par Codex
- Accord utilisateur (« go ») sur les recommandations : étape 1, correction de la référence d'abord.
- Référence réécrite depuis `sp_2nd_get_tax_info.sql` et `sp_ws_2ndsetlisting.sql` : seuils paramétrés avec repli 30 / 2000 valeur par valeur, valeur 0 appliquée, cumul d'annonces (vendues ou non), période réelle, cas des annonces payées, montant du lot ajouté à chaque vendeur. Repassée « non relue » (bandeau) ; la ligne de relecture de qhuy est annotée « ne vaut plus » (elle portait sur le texte faux) ; Q4 caduque, reprise en I3. Incohérences I1-I4 (règle) et R1-R3 (copies) ; pilote mis à jour (C6 → R3, C3 l.203-204, questions R1 et R2 reformulées).
- Relecture Codex de la référence corrigée (`review/2026-11-28-reference-corrigee-codex.md`) : 11 constats précédents sur 12 levés ; `blocked` sur le pilote qui disait encore la référence signée et sur la version du code non relevée. Corrigé : pilote aligné, exception « sinon elle passe » restreinte au contrôle fiscal, citations complétées, statut 3 ajouté, C6 qualifiée « divergente par omission ».
- Version du code (`tf history`, lecture seule) : `Src` au changeset 39789 (23/11/2026) pour les deux procédures ; `Recette` 39369 (02/11/2026), antérieure ; `Production` 39813 (24/11/2026, fusion Sprint 173), contenu non comparé (`tf view` mal appelé) : « À vérifier ».
- Pas de nouvelle relecture Codex après ces dernières corrections (citations et formulations).

## 2026-11-28 — relecture croisée obligatoire et constats N1, N2, P2
- Décision utilisateur (« Oui ») : relecture croisée par un second modèle obligatoire avant toute publication non relue par le métier ; consignée dans la fiche (Décisions, Périmètre) et le guide (« Référence non relue et incohérences ouvertes », étape 4 de l'extraction) ; ligne `relecture croisée par <relecteur> — <preuve>` ; gabarit de pilotage : ligne « Relecture croisée ».
- Lecteur `_knowledge-review.sh` : relecture croisée, bandeau, `issues_section`, `rule_state` ; clôtures de bloc à accents graves ou tildes, fermées seulement par le même caractère au moins aussi long (N2).
- Recherche : `review` posé sur toute fiche `reference` et sur un `contract` seulement si `rule_state` (N1) ; texte « relecture croisée par … le … » ou « sans relecture croisée ». `check-links` : `cross_review_missing` pour une référence à bandeau sans relecture croisée ni métier.
- P2 : recherche de réutilisation consignée dans `core/aic-shell-knowledge-reference-review` (requêtes, candidats, choix « créer »).
- Preuves : check-features --no-write PASS, check-feature-docs --strict PASS sur les deux fiches, dérive alignée, fraîcheur OK, hygiène OK, check-links --gate --copies sans problème ; 15 tests du périmètre verts (dont test-knowledge-reference-review étendu : tildes, clôtures, relecture croisée, contrats technique et métier, cross_review_missing).

## 2026-11-28 — première relecture croisée appliquée (seuil fiscal, dépôt TFS)
- Relecture de contrôle Codex de la référence corrigée : `go avec réserves`, aucun bloquant ni majeur ; réserve mineure (citations de I1 à I3) corrigée le même jour.
- Ligne ajoutée à la référence : « relecture croisée par codex (gpt-5.6-sol) — <rapport>, verdict go avec réserves » ; les trois rapports Codex sont conservés dans le dépôt TFS sous `.docs/features/reference/revente-vendeur-seuil-fiscal/review/` (local, à enregistrer par l'humain). Lecteur : `reviewed=false, cross_reviewed=true, banner=true, open_issues=7` ; check-feature-docs du dépôt TFS PASS.

## 2026-11-28 — troisième revue Codex : blocked, arrêt humain
- Revue `review/2026-11-28-75d077ee.md` : les cinq constats précédents (P1 à P3, N1, N2) sont levés. Deux nouveaux bloquants : B1 (introduit par la correction) une ligne « relecture croisée » est acceptée sans vérifier le verdict ni que le relecteur diffère du modèle extracteur ; B2 (manqué au premier passage) le rapatriement peut publier une référence active non relue sans bandeau, et le contrôle ne se déclenche que si le bandeau existe ; la recherche dit « d'après le code » pour toute référence non relue.
- Intégrité `modifiee` : j'ai ajouté une entrée à ce worklog pendant la revue ; la preuve ne correspond plus au delta exact.
- Boucle bornée dépassée (troisième `blocked`) : aucune correction sans décision humaine.

## 2026-11-28 — ronde de correction B1, B2 (accord utilisateur : « Oui, une ronde »)
- B1 : relecture croisée valide seulement si la preuve porte `verdict go` ou `verdict go avec réserves`, si le fournisseur du relecteur diffère de celui du modèle extracteur (ligne « règle extraite du code par <modèle> ») et si le rapport cité entre accents graves existe (racine ou dossier de la fiche) ; champs `cross_review_present`, `cross_review_problem`, `cross_verdict`, `cross_proof_path`, `extracted_by`.
- B2 : « d'après le code » affiché seulement sous bandeau ; `check-links --reviews` (Phase 1 de la gate, `.ai/workflows/quality-gate.md` et miroir) signale `unreviewed_reference`, `cross_review_missing`, `cross_review_invalid` sur toute règle publiée (reference, ou contract avec état de relecture ; ni brouillon ni close) ; bloquant seulement avec `--strict` ou `knowledge.reviews_strict: true`. Guide : rapatriement sans signature reprise = brouillon ou parcours complet non relu.
- Référence TFS : ligne « règle extraite du code par claude » ajoutée ; relecture croisée Codex valide, rapport présent. Constat : une autre session a appliqué R1 à R3 dans les fiches de copie (décision de qhuy) et les a retirées des incohérences de la référence.
- Preuves : check-features --no-write, check-feature-docs --strict (deux fiches), dérive, fraîcheur --strict, hygiène, check-links --gate --copies --reviews : verts ; 16 tests du périmètre verts ; miroir TFS : aucune règle non relue signalée, recherche « relecture croisée par codex (gpt-5.6-sol) le 2026-11-28 ».

## 2026-11-28 — quatrième revue Codex : blocked, arrêt humain
- Revue `review/2026-11-28-a371a12c.md` (intégrité intacte) : P1 à P5 levés ; restent P6 (la preuve se fie à la ligne d'historique, pas au rapport ; « go » mal borné ; fournisseur comparé sur le premier mot déclaré), P7 (la gate n'est pas bloquante par défaut : `reviews_strict` absent de la configuration livrée), N1 (contrôle muet si le lecteur manque ou échoue), N2 (`QUALITY_GATE.md`, configurations et fiches qualité non propagées).
- Lecture : les constats glissent d'un défaut de code vers deux choix de conception (preuve structurée lue dans le rapport ; contrôle bloquant par défaut pour tous les dépôts) ; arrêt et décision humaine.

## 2026-11-28 — ronde P6, P7, N1, N2 (décision utilisateur relayée : « Bloquant par défaut, corrige les quatre constats »)
- P6 : la relecture croisée ne vaut que par son rapport, rangé dans `<id>/review/` à côté de la fiche, avec un en-tête `reviewer:` et `verdict:` (`go` ou `go avec réserves`) ; la ligne d'historique doit annoncer le même verdict ; fournisseur canonique (`knowledge_review_provider` : claude, openai, google) ; motifs `preuve_absente`, `preuve_hors_dossier`, `preuve_sans_entete`, `verdict`, `preuve_contredit`, `extracteur_inconnu`, `meme_modele`.
- P7 : `check-links --gate --reviews` bloquant par défaut ; `knowledge.reviews_strict: false` le rend informatif.
- N1 : `--reviews` s'arrête en erreur si le lecteur manque ; une fiche illisible donne `review_unavailable`.
- N2 (HANDOFF workflow → quality et core) : `QUALITY_GATE.md` et miroir, `quality-gate.md` et miroir, `.ai/config.yml` et modèle (clé documentée en commentaire), guide, contrat `core/aic-shell-knowledge-reference-review`, trace dans `quality/gate-strict-perimeter`.
- Dépôt TFS : en-tête ajouté aux trois rapports Codex de `review/` (reviewer codex, verdict tel que la ligne `VERDICT:` de chaque rapport) ; la référence n'est pas modifiée ; relecture croisée reconnue valide (`go avec réserves`, extracteur claude).
- Preuves : check-features --no-write, check-feature-docs --strict (trois fiches), dérive, fraîcheur --strict, hygiène, shims, références, check-links --gate --copies --reviews : verts ; 16 tests du périmètre verts (test-knowledge-reference-review : rapports avec en-tête, verdict, ligne contredite, hors dossier, sans en-tête, codex et gpt-5 même fournisseur, gate bloquante par défaut, reviews_strict=false, lecteur absent) ; miroir TFS : aucune règle non relue.

## 2026-11-28 — cinquième revue Codex : blocked, arrêt humain
- Revue `review/2026-11-28-4368e1c5.md` (intégrité intacte) : sept constats précédents levés. Ouverts : P6 (en-tête `reviewer: 'codex'` entre apostrophes lu vide donc accepté ; chemin cité non résolu exactement, rapport extérieur homonyme accepté), C1 manqué jusqu'ici (une relecture croisée valide dispense à tort du bandeau et de la section « Incohérences ouvertes »), P9 (guide l.355-357 et fiche encore contradictoires sur `reviews_strict`), C2 majeur (échecs du lecteur et fiche illisible non testés en `--strict` et `--gate`).
- Constats concrets et bornés ; cinquième passe : arrêt et décision humaine sur une ronde finale et une règle d'arrêt.

## 2026-11-28 — ronde finale P6, C1, P9, C2 (décision utilisateur relayée : « Ronde finale avec règle d'arrêt, go »)
- P6 : en-tête lu entre guillemets doubles ou simples ; fournisseur vide refusé (`fournisseur_inconnu`) ; chemin du rapport exact (relatif, sans `..`, `<id>/review/<rapport>` depuis la fiche ou le même dossier depuis la racine du dépôt) ; fiche illisible : le lecteur échoue.
- C1 : sans relecture métier, une publication exige relecture croisée valide, bandeau et section des incohérences ; `banner_missing`, `issues_section_missing` ; `unreviewed_reference` seul si ni relecture croisée consignée ni bandeau.
- P9 : guide (configuration partagée : trois clés dont `reviews_strict`, bloquant par défaut) et fiche alignés ; plus aucune mention « informatif sauf true ».
- C2 : tests du lecteur absent en `--strict` et `--gate`, du lecteur en erreur (`review_unavailable`, codes 0 / 1 / 1 en normal / strict / gate) et de la fiche illisible.
- Preuves : contrôles de fiches (trois fiches), dérive, fraîcheur --strict, hygiène, shims, références, check-links --gate --copies --reviews : verts ; 16 tests du périmètre verts ; miroir TFS : `check-links --gate --reviews` code 0.
- Règle d'arrêt pour la revue qui suit : plus aucun bloquant, suite complète, non-régression, preuve de revue et proposition de commit ; sinon arrêt et choix humain (livrer le lot 3 sans contrôle automatique de la relecture croisée, ou le mettre de côté).

## 2026-11-28 — revue finale Codex : blocked, règle d'arrêt appliquée
- Revue `review/2026-11-28-d0eddc2e.md` (intégrité intacte) : aucun nouveau bloquant distinct, mais trois restent ouverts : P6 (un rapport lien symbolique vers un fichier extérieur est accepté), P10 (`unreviewed_reference` n'énumère pas bandeau et section manquants), P9 (le commentaire de `.ai/config.yml` et du modèle dit encore « sans section, comportement inchangé »). Majeurs : P11 (fiche illisible non testée par `check-links`), N1 (contrat de code retour du lecteur à mettre à jour). Mineur : N2 (variable `problem` inutilisée, ShellCheck SC2034).
- Règle d'arrêt : encore un bloquant, arrêt ; choix humain entre livrer le lot 3 sans contrôle automatique de la relecture croisée et le mettre de côté. Rien de commité.

## 2026-11-28 — lot 3 mis de côté (décision utilisateur)
- Décision de l'utilisateur, relayée par la session de cadrage avec ses mots : « Mettre le lot 3 de côté ».
- Base : revue finale Codex `review/2026-11-28-d0eddc2e.md` (verdict blocked, intégrité intacte) ; règle d'arrêt appliquée (un bloquant restant après la ronde finale ⇒ arrêt et choix humain).
- Points restants : P6 (un rapport lien symbolique vers un fichier extérieur est accepté), P10 (`unreviewed_reference` n'énumère pas bandeau et section manquants), P9 (commentaire de `.ai/config.yml` et du modèle : « sans section, comportement inchangé » contredit le blocage par défaut) ; majeurs P11 (fiche illisible non testée par `check-links`) et N1 (contrat de code retour du lecteur) ; mineur N2 (variable `problem` inutilisée, ShellCheck SC2034).
- Aucune ronde, revue ni commit ; rien retiré du code. Rangement du lot 3 et séparation d'avec le lot 1 : à décider par la session principale avec l'utilisateur.

## 2026-11-28 — Séparation des lots 1 et 3

- Décision utilisateur : « Séparer les deux lots, go ».
- Sauvegarde : tout le delta (lots 1 et 3 mêlés, 32 fichiers) est sur la branche `wip/knowledge-reference-lot3`, commit d'instantané créé par `git commit-tree` sur un index temporaire, sans toucher l'arbre de travail ni `main`. Écart annoncé à l'utilisateur : commit hors « Prêt à livrer », accordé par le choix de l'option ; branche non poussée.
- Retirés de `main` (restent sur la branche) : `_knowledge-review.sh`, `knowledge.sh`, `features-search.sh` et leurs miroirs, `test-knowledge-reference-review.sh`, fiche `core/aic-shell-knowledge-reference-review`, `QUALITY_GATE.md`, `quality-gate.md`, `.ai/config.yml` et leurs miroirs, traces dans `core/feature-intent-retrieval`, `quality/gate-strict-perimeter`, `workflow/knowledge-publish-search-link`, six rapports de revue Codex du lot 3.
- Fichiers mêlés ramenés au lot 1 : guide (`business-knowledge.md`, seule la section « Créer la référence d'un projet » ajoutée ; étape 1 de l'extraction consigne en `## Questions métier`, étape 4 = relecture signée, rapatriement sans relecture reprise = brouillon) ; gabarit de pilotage (référence relue et signée, ligne « Relecture croisée » et paragraphe des divergences retirés) ; miroirs identiques au runtime. Fiche : dépendances, touches et invariant du lot 1 rétablis, lot 3 marqué « mis de côté ».
- Conservés : copies des relectures Codex de la référence TFS (`review/2026-11-28-migration-seuil-fiscal-codex.md`, `review/2026-11-28-reference-corrigee-codex.md`), preuves de la campagne.

## 2026-11-28 — Revue Codex du commit du lot 1 et corrections

- Revue adverse Codex (`gpt-5.6-sol`, effort élevé) sur `84b93e11~1..84b93e11` : `review/2026-11-28-84b93e11-lot1.md`, verdict blocked, intégrité intacte, revue croisée.
- Décision utilisateur : « Oui, corrige les quatre ».
- Constat 1 (bloquant) : étape 4 ajoutée à l'extraction, vérification contre le code par un relecteur autre que l'extracteur, rapport conservé, aucun constat bloquant ouvert avant la signature ; la signature métier (étape 5) cite ce rapport. Ligne « Vérification contre le code » ajoutée au gabarit de pilotage.
- Constat 2 (majeur) : `copy_values` vérifié sur toutes les candidates de l'inventaire, valeur retirée si une copie fidèle l'écrit autrement, garde-fou et non preuve ; fidélité jugée élément par élément.
- Constat 3 (majeur) : rapatriement, étape de recensement des projets consommateurs avant le retrait `deprecated` ; ligne « Autres projets recensés » au gabarit.
- Constat 4 (mineur) : section Contrats de la fiche réécrite (règles de procédure durables) ; correctif classé `feat(workflow)`.
- Miroirs `template/` mis à jour à l'identique.

## 2026-11-28 — Deuxième revue Codex du lot 1 et regroupement

- Revue `review/2026-11-28-d85238a0-lot1.md` sur `84b93e11~1..d85238a0` : verdict blocked, intégrité intacte ; levé : projets consommateurs ; ouverts : rapatriement avec signature reprise sans rapport (bloquant), révision du code non nommée (nouveau bloquant), gabarit limité aux « copies connues » (majeur), premier commit classé `docs` (mineur).
- Décision utilisateur : « Oui, corrige et regroupe ».
- Corrections : la section `## Règle` et le rapport de vérification nomment dépôt, branche, révision et comparaison à la production ; une révision inconnue ou non comparée laisse en brouillon ; une référence rapatriée arrive en brouillon et ne reprend une signature qu'avec un rapport de vérification de ce code ; gabarit : lignes « Sources lues » et « Signatures vérifiées » alignées.
- Les commits du lot 1 (non poussés) sont regroupés en un seul commit `feat(workflow)` ; pas de troisième revue Codex (arrêt proposé et accepté).

## 2026-11-29 — Reprise du lot 3

- Décision utilisateur : « Reprendre le lot 3 », après le constat que la campagne sur bobv2 exige une référence signée tant que le lot 3 n'est pas livré.
- Branche `feat/knowledge-reference-extraction-lot3` depuis `main` (lot 1 livré en v1.23.0) ; instantané `64fb600b` de `wip/knowledge-reference-lot3` appliqué sans commit.
- Conflits résolus à la main : guide (étapes 4 et 5 de l'extraction fusionnées : la vérification contre le code du lot 1 vaut relecture croisée ; publication signée ou non relue ; rapatriement en brouillon puis l'un des deux parcours), gabarit de pilotage (ligne « Vérification contre le code » portant la relecture croisée), fiche (invariants, comportement attendu, contrats publics du lot 3), worklogs (version de `main` gardée). Miroirs `template/` régénérés depuis le runtime (seule différence : `{{ docs_root }}`).
- Reste : constats P6, P9, P10, P11, N1, N2 de `review/2026-11-28-d0eddc2e.md`.

## 2026-11-29 — Constats de la revue d0eddc2e corrigés

- P6 (bloquant) : `_knowledge-review.sh` résout physiquement le dossier du rapport et refuse un rapport lien symbolique ; trois cas ajoutés au test (rapport lien, dossier `review` lien en chemin court et depuis la racine) ; le test échoue sans la correction, passe avec.
- P9 (bloquant) : commentaire de `.ai/config.yml` et de son miroir : sans section `knowledge`, `links_strict` et `copies_strict` sont informatifs, `reviews_strict` bloque par défaut.
- P10 (bloquant) : `review_problems_json` ne s'arrête plus à `unreviewed_reference` : synthèse ajoutée aux manques détaillés (`cross_review_missing`, `banner_missing`, `issues_section_missing`) ; attendus du test mis à jour ; guide aligné.
- P11 (majeur) : par la commande publique, une fiche illisible n'atteint pas `review_unavailable` : `build-feature-index` échoue avant (« index des fiches indisponible »), code non nul dans les trois modes. Test ajouté sur ce comportement réel ; `review_unavailable` reste couvert par le lecteur en erreur ; guide précisé.
- N1 (majeur) : contrat des codes retour du lecteur réécrit dans `core/aic-shell-knowledge-reference-review` (HANDOFF workflow → core, même périmètre que les rondes précédentes) ; échec du dernier `jq` propagé ; tests : fichier absent, analyse en erreur, `jq` en erreur.
- N2 (mineur) : variable `problem` retirée ; `shellcheck -S warning` rc=0 sur les scripts touchés et le test.
- Hygiène : chemins personnels retirés de trois rapports de revue copiés depuis la branche mise de côté (`check-text-hygiene`).
- Preuves : `test-knowledge-reference-review.sh` vert ; miroirs `template/` recopiés.

## 2026-11-29 — Revue 9e3733da bloquée, quatre constats corrigés

- Revue Codex de vérification (`gpt-5.6-sol`, effort élevé, `--staged`, `--previous` sur `d0eddc2e`) : `review/2026-11-29-9e3733da-lot3.md`, verdict blocked, intégrité intacte ; les treize constats antérieurs levés ; nouveaux : B1, B2 (bloquants, manqués au premier passage), M1 (majeur), N1 (mineur).
- Décision utilisateur : « Oui, corrige les quatre » ; règle d'arrêt annoncée : un bloquant à la revue suivante ⇒ arrêt et choix humain.
- B1 : `knowledge_review_provider` reconnaît les fournisseurs par préfixe (`gpt5`, `claude-3-5-sonnet`, `gemini-2-5-pro`, `o3-mini`).
- B2 : le lecteur ignore les commentaires HTML (sur une ou plusieurs lignes, hors bloc de code) et les lignes indentées de quatre espaces ou d'une tabulation.
- M1 : nouveau motif `relecteur_contredit` quand la ligne d'historique et l'en-tête `reviewer:` du rapport ne désignent pas le même fournisseur ; l'en-tête fait foi.
- N1 : espaces finales retirées des lignes `base:` et `head:` des rapports ; `git diff --cached --check main` rc=0.
- Preuve que les tests protègent : chaque correction désactivée isolément (B1, M1, B2 commentaire, B2 indentation) fait échouer `test-knowledge-reference-review.sh` ; toutes réunies, il passe.
- Guide, contrat de la capacité (HANDOFF workflow → core) et miroirs `template/` mis à jour.

## 2026-11-29 — Revue 156ea2f8 bloquée, tous les constats corrigés

- Revue Codex de vérification (`--previous` sur `9e3733da`) : `review/2026-11-29-156ea2f8-lot3.md`, verdict blocked, intégrité intacte ; B1, B2, M1, N1 levés ; nouveaux : B1 et B2 (bloquants, manqués au premier passage), S1 et S2 (majeurs), S3 (mineur).
- Règle d'arrêt appliquée ; décision utilisateur d'abord « Corriger S1-S3, livrer », puis « tout corriger » en cours de travail.
- B1 : la signature « règle relue par » ne vaut (`reviewed`) que si sa preuve cite un rapport de vérification valide ; sinon `review_problem` et, dans `check-links --reviews`, `review_invalid`, puis contrôle comme règle non relue.
- B2 : rapport de vérification commun à la signature et à la relecture croisée ; en-tête `revision:` égale à la ligne `Révision du code lue :` de la fiche, `production:` `identique` ou `différente`, `reference_sha256:` égale à l'empreinte de la règle (`knowledge_reference_fingerprint` : corps sans frontmatter, bandeau, historique ni incohérences ouvertes) ; commande `aic.sh knowledge fingerprint <fiche>`.
- S1 : `features-search.sh` donne `review: {unavailable: true}` et « état inconnu » pour une fiche `reference` si le lecteur manque ou échoue.
- S2 : lignes indentées de quatre espaces ou d'une tabulation traitées avant la détection des clôtures ; une clôture n'admet que trois espaces.
- S3 : contrat de `core/aic-shell-knowledge-reference-review` : motifs complets, dans l'ordre de test (HANDOFF workflow → core).
- Preuve que les tests protègent : chacune des sept protections (signature, révision absente, révision différente, production, empreinte, S1, S2 ; S2 aussi dans l'ancien ordre) retirée isolément fait échouer `test-knowledge-reference-review.sh`.
- Effet de migration à annoncer : une signature ou relecture croisée sans rapport scellé devient invalide, bloquant par défaut sous `--gate` ; la référence du seuil fiscal de bobv2 devra recevoir un nouveau rapport (révision, production, empreinte).

## 2026-11-29 — Revue 80fc6686 bloquée, tous les constats corrigés

- Revue Codex (`--previous` sur `156ea2f8`) : `review/2026-11-29-80fc6686-lot3.md`, verdict blocked, intégrité intacte ; ouverts : P18, P19 (repris), B3, B4 (nouveaux bloquants), P20, S4 (majeurs), S5 (mineur).
- Décision utilisateur : « Tout corriger » (option P19 comprise).
- P18 : `extracteur_inconnu` aussi pour une signature. B4 : la ligne « règle extraite du code par » la plus récente en date fait foi ; deux extracteurs différents à cette date ⇒ `extracteur_ambigu`.
- B3 : `production: différente` exige `production_incoherence: <ID>` nommant une incohérence ouverte de la fiche (`production_ecart_absent`).
- P19 : le corps du rapport doit avoir une section « ## Éléments vérifiés » citant au moins une source `<fichier>:<ligne>` (`rapport_sans_elements`). Limite écrite dans le guide : l'outil contrôle forme et rattachement, pas la justesse.
- P20 : recherche, lecteur absent ou en erreur ⇒ état inconnu sur les références et les contrats. S4 : `check-links` ordinaire ⇒ `divergences_unavailable` par fiche quand le lecteur manque ou échoue. S5 : exemple de « Comportement attendu » corrigé.
- Preuve : chacune des sept corrections retirée isolément fait échouer `test-knowledge-reference-review.sh`.
- Suite entière : deux tests (`test-knowledge-copy-control`, `test-knowledge-business-links`) construisaient un projet sans `_knowledge-review.sh` ; avec S4, `check-links` y signale à juste titre `divergences_unavailable`. Les deux tests copient désormais le lecteur, comme une installation réelle.

- 2026-11-29 — surface traversée : release v1.24.0 (CHANGELOG, MIGRATION, PROJECT_STATE ; aucun changement de comportement de cette fiche).

## 2026-12-03 — Rédaction des références

- Guide `business-knowledge.md` (et miroir du modèle) : sous-section « Rédaction » insérée entre « Nommage et rangement » et « Extraire une règle du code », avec un exemple de `## Règle` en tableau. Décision utilisateur du 2026-12-03 (option « commencer par les références »).
- Écarté : étendre la règle à toutes les fiches (gabarit commun) ; remettre en forme les références existantes.
- Non tranché, hors de ce lot : préciser dans la référence les fichiers de code qui portent la règle (`touches`).
- Vérifié : miroir identique au guide hors chemins `docs_root` ; aucun script de production modifié, le test du guide est étendu (voir la relecture ci-dessous).
- Relecture croisée `review/2026-12-03-redaction.md` (Codex, bloquée, 4 constats) : exigences de rédaction ajoutées au périmètre, au comportement attendu, aux contrats et à la validation de la fiche ; place des tableaux précisée (conditions sous `## Règle`, exceptions sous `## Exceptions`, sans reprise) avec un exemple à deux exceptions ; test de présence ajouté ; chiffres du constat de départ retirés de l'historique, faute de commande consignée.
- Relecture croisée `review/2026-12-03-redaction-2.md` (Codex, bloquée ; constats 2 et 4 levés, 1 et 3 maintenus, un nouveau constat mineur) : comportement attendu aligné sur les seuils du contrat (deux éléments) ; cas d'un élément seul écrit dans le guide et le contrat ; test étendu aux deux seuils, à la colonne de source et à l'élément seul, chacun vérifié par un essai négatif ; traces corrigées sur l'extension du test.

## 2026-12-07 — test rendu robuste

- 2026-12-07 : test `tests/unit/test-knowledge-reference-review.sh` rendu robuste ; le cas de la fiche illisible suppose un compte non privilégié (chmod 000 sans effet en superutilisateur) et la locale UTF-8 n'était pas toujours en_US.UTF-8 ; chaque cas sauté est annoncé. Aucun changement de comportement du produit.

## 2026-12-15 — avancement remis à jour

- L'avancement disait encore « validation complète puis commit avec accord » (2026-11-28) : le lot 3 est sur `main` (`37b74a4a`, v1.24.0), suivi de `d77ac73f` et `0fcda4a2` (v1.29.0). Phase passée à `review`, reste la vérification des critères d'acceptation et la clôture avec accord humain. Aucun code touché.
