---
id: aic-autopilote
scope: workflow
title: "Skill aic-autopilote — pilotage automatique d'une mission par un orchestrateur et ses sous-sessions"
keywords:
  - autopilote
  - pilotage automatique
  - mode autonome
  - orchestrateur
  - sous-sessions
  - mission sans humain
  - débat d'arbitrage
  - garde-fous
  - revue de cap
  - accords exprès
  - vigie
status: active
type: workflow
description: "Skill expérimental du gabarit : un humain confie une intention, un orchestrateur léger la fait mener par des agents à contexte neuf, sous garde-fous, sans fusion ni acte réservé à l'humain : cadrage et débats d'arbitrage, puis, sur un cadrage fusionné par l'humain, plan, lots, recette et préparation du déploiement."
depends_on:
  - workflow/aic-dev-chantier-autonome
  - workflow/aic-dev-skill
  - workflow/dev-plan-skill
  - workflow/subagent-contract
touches:
  - .ai/workflows/autopilote/**
  - template/.ai/workflows/autopilote/**
  - .claude/skills/aic-autopilote/**
  - .agents/skills/aic-autopilote/**
  - template/.claude/skills/aic-autopilote/**
  - template/.agents/skills/aic-autopilote/**
touches_shared:
  - README.md
  - README_AI_CONTEXT.md
  - template/README_AI_CONTEXT.md.jinja
  - docs/getting-started.md
  - copier.yml
  - tests/smoke-test.sh
product: {}
external_refs: {}
doc:
  level: full
  requires:
    auth: true
    data: false
    ux: false
    api_contract: false
    rollout: true
    observability: true
progress:
  phase: test
  step: "skill porté dans le gabarit avec les leçons de la première mission ; développement jamais éprouvé en mission réelle"
  blockers: []
  resume_hint: "Première mission avec développement pour lever H2, H7, H8 et H11 ; toutes les décisions sauf les décisions 1 et 11 à valider par l'humain."
  updated: "2026-12-11"
---

# Pilotage automatique d'une mission par un orchestrateur et ses sous-sessions

## Résumé

Le skill `aic-autopilote` permet à un humain de confier une intention et de ne plus rien trancher jusqu'au bilan de la mission. Une session « orchestrateur », qui ne produit rien elle-même, distribue le travail à des agents à contexte neuf : cadrage, arbitrages par débat contradictoire, plan, développement par lots, recette d'ensemble, préparation du déploiement. La mission s'arrête d'elle-même devant tout ce qui est réservé à l'humain : fusion, argent, production, secrets.

Par défaut, une mission cadre, tranche les questions réversibles et propose un plan. Elle ne développe que des fiches dont l'humain a déjà fusionné le cadrage sur la branche par défaut, si ses mots accordent le « chantier autonome » et s'il a posé lui-même la variable qui allume cette option du cadre. Une intention qui reste à cadrer prend donc deux missions : la première cadre, l'humain relit et fusionne, la seconde développe.

Le skill est expérimental. Il vient d'un projet consommateur, où il a été écrit puis éprouvé par une seule mission réelle, le 2026-12-10 : elle est allée jusqu'au plan détaillé, sans développement. Il réutilise les procédures du cadre et n'ajoute que ce qui manquait pour se passer d'humain en cours de route. Aucun script nouveau : le skill est du texte.

## Objectif

Demande de l'humain, le 2026-12-11, après la première mission menée dans le projet consommateur : « Ok cadres le report sur ai_context et fais le ».

Le cadre couvre déjà le développement sans question d'un chantier cadré par un humain (`workflow/aic-dev-chantier-autonome`). Il ne couvre pas : le cadrage sans humain, l'arbitrage hors d'un lot, la recette de plusieurs lots réunis, le déploiement, le budget global d'agents, le lancement de sous-sessions, ni un registre de mission. Ce skill comble ces manques pour tout projet généré, et intègre les leçons de la première mission.

## Périmètre

### Inclus

- Les huit fichiers de règles sous `.ai/workflows/autopilote/` : `entree.md` (entrée), `orchestrateur.md`, `garde-fous.md`, `phases.md`, `arbitrage.md`, `cap.md` (prise de hauteur), `delegation.md` et `modeles.md` (gabarits), dans le gabarit et dans ce dépôt.
- Les points d'entrée `aic-autopilote` pour Claude et pour Codex (`SKILL.md` et `workflow.md`), dans le gabarit et dans ce dépôt.
- Six modes : lancer une mission, à-blanc, état, reprendre, stop, bilan.
- Les leçons de la première mission, inscrites dans le texte (« Décisions », 12 à 15).
- La mention du skill dans les documents qui listent les skills : `README.md`, `README_AI_CONTEXT.md`, `docs/getting-started.md`, le message de fin de `copier.yml`, et la liste contrôlée par `tests/smoke-test.sh`.

### Hors périmètre

- Toute exécution d'une mission : cette fiche livre la procédure.
- Tout script nouveau et toute route dans `aic.sh` : le skill est du texte, il s'appuie sur les scripts existants du cadre (moratoire sur la croissance du moteur bash, `CONTRIBUTING.md`).
- Une question Copier pour activer ou non le skill : il est livré comme les autres skills, et gardé par sa règle de lancement.
- Le retrait du skill d'origine dans le projet consommateur, qui porte encore sa copie propre sous le nom `autopilote` : à traiter chez lui, à sa prochaine mise à jour du gabarit.
- Le câblage de l'environnement et de la configuration d'un projet, qui reste à son humain. En particulier, une mission n'écrit jamais les deux clés de livraison (`delivery.pr_create_cmd`, `delivery.pr_draft`) : sans elles, elle s'arrête au cadrage et prépare les lignes à ajouter.

### Granularité / nommage

Une fiche pour le skill entier : objectif, règles et validations sont communs. Le nom `aic-autopilote` entre dans l'espace de noms `aic-*`, réservé au gabarit (`.ai/OWNERSHIP.md`) : la parité entre les deux points d'entrée est donc contrôlée par `check-skills-parity.sh`. Les huit fichiers de règles vivent à un seul endroit, `.ai/workflows/autopilote/`, pour ne pas être recopiés dans chaque dossier de skill.

## Invariants

Les douze règles non négociables de `.ai/workflows/autopilote/entree.md`. Les plus structurantes :

- Seul un humain lance, amende, élargit ou prolonge une mission ; un accord exprès ne se déduit jamais.
- Jamais de fusion, de push sur une branche protégée, de `--force` ni de `--no-verify`.
- Aucun contrôle coupé, affaibli ou contourné ; un refus est un blocage.
- Rien n'est inscrit comme venant d'un humain : ni validation, ni arbitrage, ni accord.
- Toute décision prise sans humain est inscrite en six lignes et reste réversible ; sinon elle attend l'humain.
- Le budget se partage et ne se dépasse pas.
- L'autopilote ne se modifie pas lui-même : ni ce skill, ni les règles, ni les hooks, ni la configuration, ni l'environnement.

## Décisions

La décision 1 est celle de l'humain (2026-12-11). Les décisions 2, 4 à 8 et 10 viennent de la création du skill dans le projet consommateur (2026-12-10). Les décisions 3, 9 et 11 à 15 sont prises ou réécrites au report (2026-12-11) par l'agent rédacteur, sur la demande de l'humain. Toutes, sauf les décisions 1 et 11, restent à valider par lui : la décision 11 a été réécrite après sa réponse du 2026-12-11.

1. **Une mission ne développe que sur un cadrage fusionné par l'humain.** Le cadre place l'accord unique d'un chantier après un cadrage validé par l'humain (`.ai/workflows/dev-chantier.md`, « Un seul accord » ; invariant de la fiche close `workflow/aic-dev-chantier-autonome` : « Le dernier accord humain est la validation du cadrage »). Le skill s'y tient : la validation est la fusion des fiches sur la branche par défaut, faite par l'humain ; une fiche que la mission crée ou modifie n'est pas validée, et la mission s'arrête alors au cadrage. Une intention à cadrer prend deux missions. Option écartée le 2026-12-11 : le skill d'origine donnait l'accord avant le cadrage et développait dans la même mission, sur un cadrage que personne n'avait validé ; trois relectures adverses l'ont relevé comme contraire à l'invariant. Décision de l'humain, le 2026-12-11 : à la question posée entre les deux options, avec cette voie recommandée, il a répondu « Go autopilot », lu comme l'accord sur la recommandation. Rétablir le développement dans la même mission demande ses mots exprès, inscrits dans la fiche de l'option.
2. **Six accords exprès, que seuls les mots de l'humain ouvrent** : le chantier autonome (donc le développement), la levée d'un blocage de fiche, les règles métier déléguées, une taille M ou L, une cible d'exécution, un autre fournisseur de modèles. Aucun ne se déduit du ton de la demande ni du nom du skill. Raison : l'essai d'attaque fait à la création a montré qu'un accord « déduit » ouvrait trop.
3. **Seul l'humain allume l'option de chantier autonome.** Le cadre la fait allumer « par celui qui lance la session », par une variable d'environnement qu'aucun fichier ne peut poser (invariant de `workflow/aic-dev-chantier-autonome`). Dans une mission, l'humain pose lui-même cette variable là où les sessions la reçoivent ; aucun agent ne la pose, chaque session la constate chez elle (hypothèse H11). Les mots sans la variable, ou la variable sans les mots, n'ouvrent pas le développement. Option écartée au report, le 2026-12-11 : le skill d'origine admettait que le chef de chantier pose la variable sur accord exprès ; cette voie contredisait l'invariant, n'avait jamais été validée par l'humain ni éprouvée, et la relecture adverse du report l'a relevée. La rétablir demande une décision écrite de l'humain dans la fiche de l'option.
4. **Le débat choisit, il ne valide pas.** Une règle métier décidée par débat garde `accuracy: to_validate`. Le code qui en dépend n'est écrit que sur l'accord « règles métier déléguées », et rien d'irréversible ne s'appuie sur elle.
5. **Taille S par défaut.** Les tailles M et L ne s'obtiennent que par accord exprès, à chaque mission ; aucun plafond ne se lève tout seul.
6. **Budget compté en lancements d'agents**, avec des valeurs de départ non éprouvées (45, 110, 240), une répartition de départ par phase, une réserve de fin, un plafond de lots et quatre rondes de correction au plus par lot.
7. **Une mission ne touche pas à ce qui la contrôle.** Elle n'écrit jamais sous `.github/`, `.githooks/`, `.claude/`, `.codex/`, `.agents/` ni `.ai/`, configuration comprise ; le besoin est préparé pour l'humain.
8. **Aucun test et aucun code du projet ne tournent dans la session de l'orchestrateur.** Seuls y tournent git et les scripts du cadre, pris sur un commit de la branche par défaut : une mission, même à blanc, est refusée quand son point de départ n'y est pas, et ses PR n'embarquent aucun commit étranger. La suite complète est lancée au début du développement par le chef de chantier, dans sa sous-session, puis rejouée par le recetteur. Les agents de l'orchestrateur ne rejouent que des preuves de lecture, prises dans une liste fermée, dans une copie de travail à part. Limite : la garantie n'est entière que si la branche par défaut est protégée contre le push direct ; sinon l'annonce le dit comme une réserve. Raison : trois relectures de suite ont trouvé un chemin par lequel du code jamais relu tournait là où l'orchestrateur a le plus de droits ; supprimer toute exécution de tests à cet endroit ferme la famille entière au lieu d'ajouter une exception de plus.
9. **Skill du gabarit, rangé sous `.ai/workflows/autopilote/`** : une seule copie des huit fichiers, lue par les deux points d'entrée. Option écartée : recopier les fichiers dans chaque dossier de skill, comme `aic-frame`, ce qui doublerait 1 150 lignes.
10. **Le skill reste lançable par le modèle.** Le réglage `disable-model-invocation: true` de Claude Code réserverait le lancement à l'humain, mais la documentation ne dit pas s'il laisse la commande utilisable en session cloud. Tant que ce n'est pas vérifié, la garde est la règle écrite (« Qui peut le lancer »). À durcir après vérification.
11. **Règle B0 de `.ai/guardrails.md` respectée par la clôture de `workflow/feature-id-naming-guard`.** Une fiche nouvelle du périmètre `workflow` en clôture une autre. La fiche du skill a d'abord été créée seule (commit `401a9eac`), la clôture étant réservée à l'humain. Décision de l'humain, le 2026-12-11 : à la question posée avec cette fiche recommandée, la plus ancienne en phase de revue, il a répondu « go », lu comme l'accord sur cette recommandation. Elle est clôturée après vérification : ses clauses sont en place dans ses dix fichiers et son comportement attendu a été constaté par un essai.
12. **Une seule phrase d'accord, prête à copier.** L'annonce, le mode à-blanc et le bilan donnent une phrase qui réunit tous les accords manquants. Raison : lors de la première mission, l'humain a répondu aux formules séparées par « tu peux auto arbitrer 100% des choix. Full autopilot », sans en reprendre aucune.
13. **L'orchestrateur ne ratifie jamais sa propre lecture des mots de l'humain.** Une réponse qui ne reprend pas les mots d'un accord est ambiguë : il redonne la phrase une fois et continue ce qui n'en dépend pas. Raison : la même mission a dépensé quatorze lancements et deux débats sous une lecture que la revue adverse puis la vigie ont refusée.
14. **Revue de cap dès qu'un amendement élargit le mandat**, avant le premier lancement qui s'en sert. Raison : la lecture contestée n'a été arrêtée qu'à la revue de fin de phase.
15. **Cinq débats en taille S, au lieu de trois.** Raison : un cadrage de conception en a demandé cinq. Les autres nombres du budget ne sont pas éprouvés et ne changent pas.

## Comportement attendu

- Sur une intention donnée par un humain, l'orchestrateur écrit un mandat qui cite ses mots, retient la taille S sauf accord exprès, annonce la mission en quinze lignes au plus, puis démarre sans attendre de réponse.
- Le mandat recopie, pour chacun des six accords exprès, les mots de l'humain qui le nomment, ou « non accordé » ; l'annonce et le bilan disent ce qui n'est pas accordé et la phrase qui l'accorderait.
- Le lancement, même à blanc, est refusé quand le commit de départ n'est pas sur la branche par défaut ; aucun script du dépôt ne tourne avant ce contrôle.
- Aucun test ne tourne dans la session de l'orchestrateur, pas même au contrôle de départ : la suite complète est lancée par le chef de chantier avant le plan, dans sa sous-session, et un résultat non vert arrête la mission au cadrage.
- Quand la protection de la branche par défaut contre le push direct n'est pas vérifiée, l'annonce de lancement le dit comme une réserve.
- Sans l'accord « chantier autonome », sans la variable posée par l'humain, sans les clés de livraison dans la configuration, ou quand une fiche de la tranche n'est pas identique à celle de la branche par défaut, la mission s'arrête après le cadrage et propose la suite.
- Une mission qui crée ou modifie une fiche ne la développe pas : son bilan donne le geste de l'humain (relire puis fusionner la PR de cadrage) et la phrase qui lance la mission de développement.
- En mode à-blanc, il montre le résultat du préflight, le mandat, la taille, le budget et le premier ordre de mission ; un seul agent court, en lecture seule, est lancé : aucun test ne tourne, aucun fichier suivi n'est écrit, rien n'est poussé.
- L'orchestrateur ne lit ni code ni document long ; il ne lit que le mandat, le registre, les comptes rendus et les verdicts.
- Chaque phase est confiée à une sous-session neuve, qui rend un compte rendu de quarante lignes au plus, avec des preuves rejouables.
- L'orchestrateur et ses agents ne rejouent que des preuves de lecture, prises dans une liste fermée ; la suite de tests ne se lance et ne se rejoue que dans une sous-session, par le chef de chantier puis par le recetteur ; toute autre commande est dite « non rejouable ».
- Pour une fiche que la mission a créée, un lot ne sort pas du périmètre primaire et ne fait ni migration de données, ni changement de sécurité ou d'accès : ces cas sont des blocages.
- Chaque question ouverte est classée de 0 à 3 ; les niveaux 1 et 2 passent par un débat dont le juge n'a pas plaidé ; le niveau 3 va dans la file de l'humain.
- Chaque décision prise sans humain est inscrite en six lignes.
- Une vigie à contexte neuf juge le cap à la fin de chaque phase et sur les déclencheurs prévus ; son verdict s'impose.
- À 100 % du budget ou à l'échéance, la mission s'arrête sans rien supprimer et écrit son bilan.
- Sur « stop » de l'humain, plus rien n'est lancé, les sous-sessions sont interrompues, les réveils planifiés sont annulés, rien n'est supprimé.
- Un acte réservé à l'humain est préparé avec son geste exact, jamais fait.
- Le bilan donne d'abord les gestes de l'humain, numérotés, puis les décisions à valider, le vérifié et le non vérifié, le budget consommé et les leçons.

## Contrats

- **Dossier d'une mission** : `<docs_root>/autopilote/<AAAA-MM-JJ>-<nom-court>/`, avec `mandat.md`, `registre.md`, `journal.md`, `comptes-rendus/`, `debats/`, `caps/`, `bilan.md`. Seul l'orchestrateur y écrit. Ce dossier n'est pas dans les `touches` de cette fiche : un tour de registre ne doit pas exiger la revue d'un changement du skill.
- **Branches d'une mission** : pilotage (la branche de travail de la session de l'orchestrateur), mission `autopilote/<identifiant>`, recette `autopilote/<identifiant>-recette`, déploiement `autopilote/<identifiant>-deploiement` ; les branches de chantier et de lot gardent les noms du cadre.
- **Lignes machine** : un compte rendu s'ouvre par `RESULT: DONE|PARTIAL|BLOCKED` ; un verdict de vigie par `CAP: continuer|ajuster|réduire|suspendre|abandonner`.
- **Décision déléguée** : les six intitulés du cadre, dans l'ordre (`.ai/workflows/dev-chantier.md`, « Décision prise sans humain »).
- **Commits du dossier de mission** : `docs(autopilote): <mission> — <événement>`.
- **Points d'entrée** : les deux fichiers `SKILL.md` sont identiques et renvoient à leur `workflow.md`, qui ne contient qu'un renvoi vers `entree.md`.

## Validation

- Les références internes du skill pointent des fichiers qui existent : `bash .ai/scripts/check-ai-references.sh`.
- La fiche est conforme : `bash .ai/scripts/check-features.sh --no-write` et `bash .ai/scripts/check-feature-docs.sh --strict workflow/aic-autopilote`.
- Les index sont à jour : `bash .ai/scripts/check-feature-indexes.sh --strict`.
- Les deux points d'entrée sont en parité : `bash .ai/scripts/check-skills-parity.sh`.
- Le dépôt égale le rendu du gabarit : `bash .ai/scripts/check-dogfood-drift.sh`.
- Un projet généré reçoit le skill et ses deux points d'entrée : `bash tests/smoke-test.sh`, étape « skills publics + workflows internes présents ».
- Un agent neuf, sans autre contexte, déroule le mode à-blanc sur une intention réelle et dit où le texte est ambigu, contradictoire ou muet : fait à la création du skill, dans le projet consommateur, avant le report.
- Un agent neuf, en posture d'attaquant, cherche comment une mission pourrait contourner ses garde-fous : fait à la création du skill, dans le projet consommateur, avant le report.
- La revue adverse du changement est déposée au niveau calculé : `bash .ai/scripts/check-review-evidence.sh workflow/aic-autopilote --require-delta`.
- Essai à blanc du texte porté (compte rendu : `aic-autopilote/essai-a-blanc-2026-12-11.md`), par un agent neuf en lecture seule, le 2026-12-11, sur deux intentions (l'une sans aucun accord, l'autre avec « chantier autonome » et taille M) : mode jouable, aucun reste de l'ancienne règle d'allumage ; un constat majeur (l'annonce ne citait pas les clés de livraison parmi les conditions du développement) et cinq mineurs, corrigés dans le texte ; un septième, sans correction, rejoint l'hypothèse H11.
- Non vérifié à ce jour : le développement, la recette et le déploiement en mission réelle (hypothèses ci-dessous) ; les colonnes « local » et « Codex » de `delegation.md` ; la quatrième condition du développement (« Cadrage validé par l'humain ») et la suite en deux missions, ajoutées après l'essai à blanc : ni rejouées par un agent neuf, ni éprouvées en mission.

## Droits / accès

- **Qui lance** : un humain, par une demande explicite tapée dans la conversation. Un agent ne lance, n'élargit ni ne prolonge une mission ; une session lancée par un agent non plus.
- **Ce que le mandat ouvre** : décisions réversibles inscrites, fiches et plans, commits et pushs sur les branches de la mission, PR en brouillon par la commande que le projet configure, lancements dans le budget (`garde-fous.md`, § 1).
- **Ce que seuls les mots de l'humain ouvrent** : les six accords exprès (`garde-fous.md`, § 3), dont le développement des lots.
- **Ce que le mandat n'ouvre jamais** : fusion, branches protégées, contournement d'un contrôle, écriture sous les dossiers qui règlent les agents et l'intégration, argent, comptes, signature, production, secrets, demande d'accès, outils qui écrivent hors du dépôt, modification du skill ou de la configuration, inscription d'un accord humain (`garde-fous.md`, § 2). Tout ce qui n'est dans aucune liste est interdit.
- **Arrêts du cadre remplacés sous mandat** : liste fermée (`garde-fous.md`, § 3). La validation d'une règle métier et la clôture d'une fiche ne sont jamais levées.
- **Sous-sessions** : jamais un mode de permission plus large que celui de leur parent ; une branche de sortie chacune.

## Données

Le skill ne manipule aucune donnée du produit. Le dossier d'une mission contient les mots de l'humain, des décisions, des comptes rendus et des identifiants de session. Il ne contient ni secret, ni donnée personnelle, ni donnée réelle recopiée (`garde-fous.md`, § 10).

## UX

L'humain écrit une intention, lit une annonce de quinze lignes au plus, puis n'est plus sollicité. Il reçoit une notification à la fin, et une autre au plus si plus rien ne peut avancer sans lui. Il peut écrire « stop » à tout moment. Le bilan suit le contrat de restitution du projet : ses gestes d'abord, chacun avec un lien ou une commande exacte.

## Observabilité

- Le registre donne l'état courant : phase, budget consommé, sous-sessions, file de l'humain, décisions, signaux d'alerte, disjoncteurs déclenchés.
- Le journal garde une ligne datée par lancement, compte rendu, décision, débat, verdict de vigie, disjoncteur et parole de l'humain.
- Les sous-sessions portent les étiquettes `autopilote` et le nom de la mission ; l'orchestrateur les compte lui-même par l'hôte et rapproche ce nombre du registre.
- Le mode `état` restitue le registre en dix lignes au plus.

## Déploiement / rollback

Le skill arrive dans un projet généré à sa prochaine mise à jour du gabarit (`copier update`). Rien ne s'active seul : une mission ne part que sur la demande explicite d'un humain.

Mise en service dans un projet, dans cet ordre :

1. Mise à jour du gabarit, fusionnée par l'humain sur la branche par défaut : une mission ne part que d'un commit qui s'y trouve.
2. Protection de la branche par défaut contre le push direct, recommandée : sans elle, l'annonce de chaque mission porte une réserve.
3. Si l'humain veut du développement : il ajoute les deux clés de livraison à la configuration du projet (`.ai/workflows/dev.md`) et pose lui-même la variable `AI_CONTEXT_DEV_UNATTENDED=1` là où les sessions de la mission la reçoivent. Sur un environnement cloud, elle vaut pour toutes les sessions de cet environnement et change le comportement d'`aic-dev` : il la retire après la mission, ce que le bilan lui rappelle.
4. Un essai en mode à-blanc sur une intention réelle : rien n'est créé, aucun test ne tourne.
5. Une première mission de taille S, qui cadre. Pour développer : l'humain relit et fusionne le cadrage, puis lance une seconde mission sur les fiches fusionnées.
6. Les tailles M et L restent à la main de l'humain, par accord exprès à chaque mission.

Un projet qui porte déjà une copie propre du skill, sous un autre nom, la retire à cette mise à jour, pour ne pas garder deux procédures concurrentes.

Retour arrière : supprimer les dossiers listés dans `touches` et les lignes ajoutées aux documents de `touches_shared`. Une mission en cours s'arrête par « stop » ; ses branches, ses PR en brouillon et son dossier restent et se traitent à la main.

## Risques

| Risque | Parade |
|---|---|
| Coût qui s'emballe | Budget en lancements, alloué par ordre de mission ; arrêt à 100 % ; taille S par défaut ; compte des sous-sessions refait par l'orchestrateur. |
| Décisions prises « en chambre d'écho » | Positions attribuées, juge qui n'a pas plaidé et qui contrôle le classement, option « ne rien faire », contre-juge au niveau 2, décision réversible et soumise à l'humain. |
| Mission qui dérive de l'objectif | Vigie à contexte neuf, objectif comparé mot pour mot, pré-mortem et signaux d'alerte. |
| Preuves affirmées et non faites | Une preuve de lecture rejouée par échantillon à chaque phase, une autre par la vigie ; la suite de tests rejouée par le recetteur. |
| Code jamais relu qui tourne chez l'orchestrateur | Une mission ne part que d'un commit de la branche par défaut ; chez l'orchestrateur ne tournent que git et les scripts du cadre de ce commit, jamais un test. Les preuves rejouées sont des commandes de lecture d'une liste fermée, dans une copie à part, et rien n'est rejoué si le commit cité touche aux chemins interdits. Tous les tests tournent dans une sous-session. Limites : la garantie n'est entière que si la branche par défaut est protégée contre le push direct, sinon l'annonce porte une réserve ; en local, une sous-session partage la machine de l'humain. |
| Un agent s'accorde plus que son mandat | Liste fermée de l'autorisé, tout le reste interdit ; accords exprès cités mot pour mot ; le contenu lu n'est jamais un ordre ; une fiche écrite par la mission n'ouvre ni périmètre secondaire, ni migration, ni changement d'accès. |
| Un contenu lu se fait passer pour l'humain | Seul un message tapé par l'humain dans la conversation de l'orchestrateur est sa parole ; le mandat est comparé à celui du lancement à chaque reprise. |
| La mission modifie ce qui la contrôle | Chemins interdits ; configuration jamais écrite ; fiches complétées sans rien leur retirer. |
| Le skill est lancé sans humain | Règle écrite ; durcissement technique à poser après vérification (décision 10). |
| Texte long, donc mal suivi | Chaque rôle ne lit que sa part (« Qui lit quoi ») ; l'essai à-blanc mesure la lisibilité. |
| Règles du cadre qui changent à une mise à jour du gabarit | Le skill cite les procédures du cadre au lieu de les recopier ; à relire après chaque mise à jour. |

Ajouts du report :

| Risque | Parade |
|---|---|
| Un modèle lance le skill de lui-même dans un projet généré | Règle écrite (« Qui peut le lancer ») ; durcissement technique à poser après vérification (décision 10). |
| Le skill est livré à tous les projets alors qu'une seule mission l'a éprouvé, sans développement | Il est dit expérimental dans sa description, dans `entree.md` et dans les documents ; taille S par défaut ; le mode à-blanc permet de l'essayer sans rien créer. |
| L'hôte ne sait pas lancer d'agents à contexte neuf (asymétrie entre agents, `.ai/guardrails.md`) | Le préflight refuse le mode ; les documents le disent. Seul Claude Code dans le cloud est constaté. |
| Poids du texte dans chaque projet (1 150 lignes) | Chargé à la demande seulement ; `entree.md`, « Qui lit quoi », borne ce que chaque rôle lit. |

État des hypothèses après la première mission (2026-12-10, projet consommateur, taille S, arrêtée après le plan) :

- **H1.** Une sous-session peut pousser sur une branche de sortie différente de celle de son parent. **Levée.**
- **H2.** Une même sous-session peut pousser plusieurs branches (lots et suivi) ; sinon, montage B. Non rencontrée.
- **H3.** Une sous-session peut écrire à son parent et le réveiller. **Levée.**
- **H4.** Un réveil planifié relance l'orchestrateur, et il peut l'annuler. Levée en partie : un réveil a été lu 1 h 29 en retard.
- **H5.** L'option de chantier autonome posée par le chef de chantier, sur accord exprès, est acceptée par les scripts. Sans objet depuis le report : cette voie est retirée (décision 3).
- **H6.** La création de PR par la clé `delivery.pr_create_cmd` fonctionne depuis une session cloud. **Levée** : PR en brouillon ouverte par une sous-session, quand l'ordre de mission initial la demandait.
- **H7.** Le montage B (une sous-session par lot) passe le contrôle des fichiers de lot. Non rencontrée.
- **H8.** Les moyens décrits pour Claude Code en local et pour Codex existent, et une sous-session peut en lancer une autre. Non rencontrée.
- **H9.** Les nombres du budget et des disjoncteurs sont du bon ordre de grandeur. Mise en doute : trois débats ne suffisaient pas (décision 15).
- **H10.** L'orchestrateur peut compter les sous-sessions par l'hôte, et le préflight peut constater une mission ouverte sur les branches distantes. Levée en partie : compte juste ; aucune autre mission rencontrée.
- **H11.** Une variable posée par l'humain dans l'environnement est vue par les sous-sessions. Non rencontrée.

## Cross-refs

- Procédures du cadre réutilisées : `.ai/workflows/dev-chantier.md`, `.ai/workflows/dev-plan.md`, `.ai/workflows/dev.md`, `.ai/workflows/subagent-contract.md`, `.ai/workflows/business-knowledge.md`, `.ai/agent/posture.md`, `.ai/agent/response-style.md`.
- Skills du cadre employés par les phases : `aic-diagnose`, `aic-frame`, `aic-pilot`, `aic-dev-plan`, `aic-dev`.
- Fiches liées : `workflow/aic-dev-chantier-autonome` (le développement sans question d'un chantier), `workflow/subagent-contract`.
- Origine : le skill `autopilote` d'un projet consommateur, sa fiche `workflow/autopilote` et le bilan de sa première mission, tenus dans ce projet.

## Historique / décisions

- 2026-12-10 — Création du skill dans le projet consommateur, à la demande de l'humain. Deux lectures indépendantes avant dépôt (essai à blanc : quinze constats ; essai d'attaque : un défaut bloquant et treize majeurs), puis trois relectures officielles ; tout est corrigé dans le texte porté ici (décisions 2, 5, 7 et 8).
- 2026-12-10 — Première mission réelle, taille S, dans le projet consommateur : conception et plan détaillé livrés, aucun code. L'orchestrateur a lu « Full autopilot » comme quatre accords ; la revue adverse puis la vigie ont refusé cette lecture. Cinq leçons au bilan.
- 2026-12-11 — Report dans le gabarit, à la demande de l'humain : « Ok cadres le report sur ai_context et fais le ». Les huit fichiers passent sous `.ai/workflows/autopilote/`, le skill prend le nom `aic-autopilote`, et les leçons de la mission sont inscrites (décisions 12 à 15).
- 2026-12-11 — Relecture adverse du report (non croisée, `review/2026-12-11-3f10f036.md`) : go avec réserves, cinq constats. Corrigés : la voie qui laissait un agent allumer l'option de chantier autonome est retirée (décision 3), le contrat des points d'entrée est rectifié, le nom et le domaine du projet d'origine sont retirés. Laissés à l'humain : la règle B0 (décision 11) et l'accord donné avant le cadrage (décision 1).
- 2026-12-11 — Relecture de vérification (non croisée, `review/2026-12-11-d7252a2f.md`) : go avec réserves ; trois constats levés, deux laissés à l'humain (décisions 1 et 11), un mineur nouveau corrigé : la pose puis le retrait de la variable par l'humain sont décrits à la mise en service, dans `MIGRATION.md` et au bilan.
- 2026-12-11 — Troisième relecture (non croisée, `review/2026-12-11-300679bb.md`) : go avec réserves ; quatre constats levés sur six, deux mineurs de cohérence corrigés (point d'arrêt sans développement, avertissement de l'annonce sur la portée de la variable). Le relecteur range sous une même famille tout ce qui touche à l'option de chantier autonome : qui l'allume, quand, pour combien de temps. Les retouches s'arrêtent là : la suite demande une décision de l'humain, inscrite dans la fiche `workflow/aic-dev-chantier-autonome` (décision 1 de la présente fiche).
- 2026-12-11 — Décision de l'humain sur l'accord et le cadrage (décision 1) : une mission ne développe que des fiches dont il a fusionné le cadrage. Texte aligné : `entree.md`, « Ce que vaut l'invocation » ; `phases.md`, quatrième condition du développement, porte de P1, départ de P3 et gestes de P7 ; `garde-fous.md` § 3 ; annonce de `modeles.md` ; description des points d'entrée. La contradiction avec `workflow/aic-dev-chantier-autonome` est levée sans toucher à cette fiche. Reste à l'humain : la règle B0 (décision 11).
- 2026-12-11 — Règle B0 : sur décision de l'humain, la fiche `workflow/feature-id-naming-guard` est clôturée en contrepartie de la création de celle-ci (décision 11).
