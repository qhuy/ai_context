---
frame_id: "2026-12-20-barriere-obligatoire-au-commit"
status: "draft"
scope_probable: "quality (relais vers workflow et core)"
route: "feature"
level: "high"
evidence: "Lecture du dépôt au commit 605c8529 (hooks .githooks, check-commit-features.sh, check-review-evidence.sh, check-baseline-regression.sh, delta-fingerprint.sh, aic.sh ship, copier.yml, tests/smoke-test.sh, inventaire du 19 décembre) ; recompte des blocages ouverts sur l'index des fiches calculé à la volée ; recombinaison des données brutes du rejeu de la note de mesure du 20 décembre, hors dépôt, sans nouveau rejeu."
next_hint: "Faire trancher D1 à D3 (section finale). Puis lot 0 (nettoyer deux blocages) et lot 1 (la barrière entière en mode « signale », avec journal), porté par quality/review-evidence-gate."
created_at: "2026-12-20"
updated_at: "2026-12-20"
---

# Frame 2026-12-20 — Barrière obligatoire au commit

## Intention

Objectif du mainteneur, ses mots : « rendre [le gabarit] beaucoup plus fiable ; moins de règles littéraires, plus de
vérification ; un contrôle absolu de ce que fait l'IA, et par projection rendre les projets [qui l'utilisent] beaucoup
plus fiables ; un encadrement absolu dans les règles appliquées ». Règle de méthode : « Bloquer si c'est sûr ».

Décision du 2026-12-20 : « Oui, la barrière ». Un seul mécanisme, obligatoire au commit, qui s'exécute sans que l'agent y
pense, trouve seul les fiches touchées par le contenu indexé, refuse si l'une a un blocage ouvert, et exige une relecture
valide et une suite verte pour ce contenu exact.

## Verdict

La barrière est faisable avec ce qui existe déjà : trois contrôles existent (preuve de relecture, blocages d'une fiche,
verdict de suite mémorisé), il manque seulement de les réunir en un point et de les rendre refusants. Mais, appliquée à
la lettre, elle aurait refusé 136 commits sur 216 en deux mois, et la plupart de ces refus auraient été faux ou sans
rapport avec le commit. Je recommande trois écarts à la lettre de la décision, soumis au mainteneur (D1 à D3) : refuser
seulement le blocage de la fiche qui porte la relecture ; vérifier relecture et suite à l'envoi de la branche plutôt
qu'à chaque commit ; livrer d'abord la barrière entière en mode « signale », avec un journal, et ne refuser qu'après
mesure.

Ce que « contrôle absolu » peut être avec des hooks locaux, en une phrase : un contrôle qui ne laisse rien passer en
silence, car tout commit ou envoi qui lui échappe devient visible, mais pas un contrôle impossible à contourner, car
une personne ou un agent peut toujours le désactiver sur sa machine, et rien de local ne voit les fusions faites sur le
serveur ni les archivages TFVC.

## Mesures reprises de la note du 20 décembre

Source : note de mesure du 20 décembre, hors dépôt. Méthode : scripts du dépôt du jour appliqués au contenu de chaque
commit dans des clones jetables, du 28 octobre au 20 décembre 2026 : 216 commits hors fusion et 104 fusions. La
recherche des fiches touchées a été refaite en Python et donne le même résultat que les fonctions du dépôt sur les 12
commits comparés.

### Blocage ouvert

| Règle essayée | Commits refusés sur 216 |
|---|---:|
| Toute fiche touchée directement (`touches:`) | 90 |
| Toute fiche touchée, chemins partagés compris | 113 |
| Fiche ou journal présent dans le commit | 76 |
| Fiche `.md` elle-même modifiée | 31 |
| Fiche dont le dossier porte la preuve de relecture valide | 5 |

Les 90 refus viennent de cinq blocages ; un commit peut en cumuler plusieurs.

| Fiche | Commits | Blocage | État au 20 décembre |
|---|---:|---|---|
| `core/aic-surface-canonical` | 67 | « contrôles GitHub à confirmer avant fusion » | Périmé ; levé par `39058bf6` |
| `quality/doc-freshness` | 19 | copie de `aic-ship` « protégée en lecture seule » | Périmé, revérifié : fichier modifiable, les deux copies identiques (`cmp`) |
| `core/tech-stack-presets` | 17 | intégration continue non démarrée, facturation | Vrai, sans rapport avec ces commits |
| `product/agent-efficacy-benchmark` | 8 | trois points d'un benchmark futur | Ouvert, vise une étape suivante |
| `core/starter-local-accounts` | 2 | « facultatif, sur demande explicite » | Condition de départ inscrite comme blocage (fiche `draft`) |

La note a lu les cinq textes et les titres des 90 commits, pas chaque différence : aucun blocage ne désigne un défaut du
commit refusé. Les 5 refus de la règle étroite portent tous sur le blocage périmé de `core/aic-surface-canonical` ; le
premier aurait suffi à le faire nettoyer. Piège relevé : un commit qui inscrit un blocage serait refusé par ce blocage
(`174a9b5b`, `cc61c717`).

Fiches touchées directement par commit : médiane 4, maximum 70 ; 141 commits en touchent plusieurs, 52 aucune.

### Preuve de relecture

| Résultat au commit | Commits sur 216 |
|---|---:|
| Preuve valide pour ce contenu exact | 105 |
| Journaux ou preuves seuls (empreinte vide) | 23 |
| Refus | 88 |

Détail des 88 refus, recompté sur les données brutes (ligne de verdict et titre de chaque commit) : 66 preuves périmées
ou absentes hors commits de version, 15 commits de version (`chore(release)`), 5 preuves d'un niveau insuffisant, 2
« non abouti ». Selon la note, 12 de ces 88 commits appartiennent à une branche dont la plage entière porte une preuve
valide : refus à tort au niveau du commit. 61 n'ont de preuve ni seuls ni en branche ; la note ne les a pas lus un par
un, les dire tous justifiés reste une hypothèse. Au niveau des 104 branches fusionnées : 55 ont une preuve valide pour
la plage, 48 non, 1 a une empreinte vide. L'option `--require-delta` refuserait en plus les 23 commits de journaux
seuls : la barrière ne doit pas la passer.

Blocage (règle large) ou preuve absente : 136 commits refusés sur 216.

### Suite verte

Non rejouable : le verdict vit dans `.ai/.baseline-results`, ignoré par Git, dix entrées au plus par copie de travail.
Les 49 entrées trouvées dans les copies de travail ont été rapprochées des commits : depuis le 19 décembre, 12 commits
sur 15 ont un verdict mémorisé pour leur contenu exact, dont au moins un `preexisting` (rouge hérité, `7d9d0910`).

### Gestes Git et hooks (essai dans un dépôt jetable, Git 2.54)

| Geste | `pre-commit` | `commit-msg` | `post-commit` |
|---|---|---|---|
| commit, amend, commit après conflit | oui | oui | oui |
| fusion sans conflit (`--no-ff`) | non | oui | non |
| `--no-verify` | non | non | oui |
| cherry-pick, revert, rebase | non | non | oui |
| avance rapide | non | non | non |
| `core.hooksPath` vers un dossier absent, `commit-tree` | non | non | non |

Un refus de `commit-msg` arrête aussi une fusion sans conflit. 10 copies de travail sur 22 désignent les hooks d'une
autre copie par un chemin absolu ; ces hooks appellent `.ai/scripts/...` en chemin relatif, donc les scripts de la
copie courante. 40 des 85 fusions de la branche principale sont faites sur GitHub. 64 des 85 branches fusionnées n'ont
qu'un commit. L'inventaire du 19 décembre compte 0 commit contournant les contrôles sur le vrai dépôt
(`docs/audit/2026-12-19-inventaire-regles.md:32`).

### Durées (machine peu chargée, deux passages)

| Contrôle | Durée |
|---|---:|
| `check-commit-features.sh` | 2,3 à 2,6 s |
| `check-review-evidence.sh` | 2,4 s |
| `review-level.sh` | 2,2 s |
| Empreinte du delta | 0,1 s |
| Index des fiches | 0,4 s |

Le hook de commit lance déjà les deux premiers, soit environ 5 s.

## Réponses aux huit questions

### 1. Où poser la barrière pour qu'on ne puisse pas l'omettre

**Réponse : dans le script que le hook `commit-msg` appelle déjà, et dans le hook `pre-push`, qui doit lui aussi
seulement appeler un script ; `post-commit` rend visible ce qui a échappé.** Aucun endroit local n'est impossible à
omettre.

- **`commit-msg`, par `check-commit-features.sh`.** Il tourne sans action de l'agent pour un commit, un amend, un commit
  après conflit et une fusion sans conflit, et un refus arrête aussi la fusion (essai de la note). Il voit l'index final,
  après les re-stages du `pre-commit` (`.githooks/pre-commit:80-99`). Le contrôle doit vivre dans le script, pas dans le
  fichier de hook : `.githooks/commit-msg:5` appelle `check-commit-features.sh` en chemin relatif, donc les 10 copies qui
  pointent vers les hooks d'une autre copie exécutent quand même le script à jour. Il y existe déjà un refus du même type
  (clé secrète, `.ai/scripts/check-commit-features.sh:146-187`) et le dernier refus, la fraîcheur stricte, est à la
  ligne 320 : la barrière se place après.
- **`pre-push`.** Il voit le résultat de tous les gestes locaux qui échappent à `commit-msg` : cherry-pick, revert,
  rebase, avance rapide, amend (dont l'empreinte au commit ne couvre que la retouche), et commit fait avec
  `--no-verify`. Le hook actuel est écrit en entier dans le fichier (`.githooks/pre-push:10-29`) : une copie qui pointe
  vers les hooks d'une copie plus ancienne exécuterait l'ancienne version. Il faut donc le réduire à un appel de script.
- **`post-commit`.** Il tourne même après `--no-verify`, cherry-pick, revert et rebase (essai de la note). Il peut
  comparer l'arbre du commit créé à un reçu laissé par la barrière et, à défaut, écrire « commit non contrôlé » dans un
  journal local ignoré par Git et sur la sortie d'erreur, que l'agent lit.
- **`aic.sh ship`** recalcule tout sur la branche, sans croire un reçu ; c'est aussi la seule place sous TFVC.

Contournements, et ce qui les rend visibles :

| Contournement | Commit | Envoi | Visible après coup ? |
|---|---|---|---|
| `git commit --no-verify` | échappe | vu par `pre-push` | oui : `post-commit`, puis refus à l'envoi |
| `git push --no-verify` | — | échappe | non, localement ; seulement par la relecture de la PR |
| Hooks non installés (`core.hooksPath` absent) | échappe | échappe | seulement si on lance `doctor.sh` (`.ai/scripts/doctor.sh:134-139`) ; voir lot 3 |
| `core.hooksPath` vers une autre copie | tourne (script relatif) | tourne si le hook ne fait qu'appeler un script | `doctor.sh:135` alerte à tort : il n'accepte que la valeur exacte `.githooks` |
| Commit humain | tourne, comme pour un agent | tourne | identique |
| Fusion locale sans conflit | tourne | tourne | — |
| Cherry-pick, revert, rebase | échappe | vu par `pre-push` | oui : `post-commit` |
| `commit-tree`, dossier de hooks absent | échappe | échappe si hooks absents | non |
| Fusion faite sur le serveur (40 sur 85) | échappe | échappe | non ; contrôles serveur écartés par le mainteneur |
| Archivage TFVC | aucun hook | aucun hook | voir question 2 |

Écartés : le hook Claude avant commande n'est pas une barrière, car son code 1 n'est qu'un avertissement
(`docs/audit/2026-12-19-inventaire-regles.md:103`), son délai est de 5 s (`.claude/settings.json:22-23`) et Codex n'a pas
de hook avant commande (`.codex/hooks.json`) ; `pre-commit` ne tourne pas pour une fusion et se veut non bloquant
(`.githooks/pre-commit:19`). Une marque écrite dans le message de chaque commit (ligne de fin portant l'empreinte du
contenu contrôlé) rendrait l'omission visible même sur le serveur, mais elle modifie tous les messages des projets et se
recopie à la main : à garder pour plus tard.

### 2. TFVC

**Aujourd'hui, aucun hook ne tourne à l'archivage, et le gabarit le dit.** `.githooks` n'est pas rendu
(`copier.yml:108`) et le message d'installation renvoie aux contrôles manuels avant archivage (`copier.yml:134`).
Fonctionnent sous TFVC : le contrôle de fin de tour (Claude et Codex), la fraîcheur, l'empreinte et la preuve sur les
changements en attente (`delta-fingerprint.sh --staged`, `.ai/scripts/delta-fingerprint.sh:12`). Ne fonctionne pas : la
suite, qui rend `skipped reason=provider-non-git` (`.ai/scripts/check-baseline-regression.sh:93`). Le hook Claude ne
reconnaît que les commandes contenant `git` et `commit` (`.ai/scripts/check-commit-features.sh:49`) : `tf checkin`
passe sans contrôle.

**Équivalent le plus simple** : la même barrière lancée par `aic.sh ship` sur les changements en attente, et le hook
Claude avant commande qui reconnaît `tf checkin` et `tf vc checkin` et refuse par la réponse `deny`, mécanisme déjà
éprouvé dans le dépôt (`.ai/scripts/agent-model-guard.sh:19` et `:58`).

**Reste non couvert, franchement** : l'archivage depuis Visual Studio ou une autre interface, l'archivage partiel d'une
partie des changements en attente, Codex (aucun hook avant commande), toute commande que le hook ne reconnaît pas, et la
suite verte. Sous TFVC, la barrière n'est donc qu'une consigne outillée pour les humains et Codex, et un refus réel
seulement pour Claude en ligne de commande.

### 3. Quels commits passent la barrière complète

| Commit | Règle recommandée | Trou laissé |
|---|---|---|
| Journaux et preuves seuls (empreinte vide) | Passe sans relecture, comme aujourd'hui (pas de `--require-delta`) | Un journal peut porter du texte non relu ; il n'a pas d'effet de comportement (exclusion décidée dans `quality/review-evidence-gate`) |
| Commit de livraison | Blocage de la fiche porteuse au commit ; relecture et suite pour la branche à l'envoi (D2) | Un commit local jamais envoyé n'est jamais refusé |
| Commit d'étape | Signalé au commit s'il n'a pas de relecture ; couvert à l'envoi par la relecture de la plage | Aucun, si la plage est relue avant l'envoi |
| Amend | Couvert à l'envoi (plage) ; au commit, l'empreinte `--staged` ne couvre que la retouche, car HEAD est encore l'ancien commit | Avec la lettre de la décision (D2 option A), un amend relu sur sa seule retouche passerait |
| Commit de version | Aucune exemption par le titre (un titre se recopie) ; mesuré au lot 1 ; s'ils restent refusés, la commande de version dépose sa propre preuve de niveau trivial | 15 refus au rejeu tant que rien n'est fait |
| Premier commit d'un dépôt | Passe : rien à comparer | Le contenu initial n'est pas relu |
| Fusion locale sans conflit | Passe si chaque commit fusionné est couvert et que la fusion n'ajoute aucun changement propre ; Hypothèse à vérifier au lot 1 | Une résolution de conflit est un contenu propre : elle doit être relue |

Le trou principal de la règle recommandée : entre le commit et l'envoi, un commit sans relecture existe dans l'historique
local. Avec la lettre de la décision (tout au commit), ce trou disparaît, mais cherry-pick, rebase et amend restent non
vus, et le coût d'une relecture par commit d'étape s'ajoute.

### 4. Faux refus

Les chiffres du rejeu sont dans la section « Mesures ». Recombinés pour la règle recommandée au commit (blocage de la
fiche porteuse) : 5 refus sur 216, tous dus au même blocage périmé. Pour la relecture exigée au commit : 88 refus, dont
au moins 12 à tort, 15 de version, 61 non lus un par un. Les 5 refus de blocage et les 88 refus de relecture ne se
recouvrent pas, car la règle étroite ne s'applique qu'aux commits qui ont une preuve valide : 93 refus au total si tout
était exigé au commit, 78 si les commits de version étaient exemptés.

**Non rejouable : la suite.** Seule mesure possible : le mode « signale » du lot 1 écrit, à chaque commit et à chaque
envoi, le verdict des trois contrôles dans un journal local ignoré par Git, puis on classe chaque refus qui aurait eu
lieu. Deux défauts du verdict mémorisé sont déjà connus et à corriger avant tout refus :

- La clé mémorisée couvre HEAD, la base, la commande et le contenu non commité, journaux et preuves compris
  (`.ai/scripts/check-baseline-regression.sh:119-153`). Une suite lancée avant le commit n'a donc plus la même clé après
  le commit, alors que le contenu est identique : elle serait refusée à tort à l'envoi. La clé doit porter l'arbre du
  contenu testé.
- `--reuse` lance la suite quand rien n'est mémorisé (`:24-31`) : la barrière a besoin d'un mode qui lit sans lancer.

Le verdict `preexisting` (rouge sur la base et sur la branche) ne serait que signalé, comme la règle actuelle qui ne
traite en NO-GO que `regression` et `inconclusive` (`docs/audit/2026-12-19-inventaire-regles.md:296`). Une suite rouge
une fois le 20 décembre sur un test intermittent (`test-knowledge-copy-control`, verte au second passage, cause non
établie) : la barrière hérite de ce risque ; il coûte du temps (relancer la suite), pas un faux vert.

**Projet neuf rendu par le gabarit.** Le test de fumée crée un projet, active les hooks, puis fait deux vrais commits :
« chore: seed hook fixture » et « chore: prepare post-checkout hook fixture » (`tests/smoke-test.sh:486-503`), sous
`set -euo pipefail` (`:7`). Aucun des deux n'a de preuve de relecture ni de suite mémorisée : une barrière qui refuse
arrêterait le test. Le premier passe (premier commit) ; le second serait refusé. 21 fichiers de test activent les vrais
hooks (`grep -l hooksPath tests/`). La barrière doit donc avoir un réglage par dépôt (signale, refuse, éteinte) que les
tests et le test de fumée posent, et le test de fumée doit garder un cas où elle refuse réellement. Un projet neuf a
`quality.full_test_cmd: "make -f starter.mk check"` quand le code de départ est rendu (`template/.ai/config.yml.jinja:61`) ;
sans commande de suite, le contrôle rend `skipped`, que la barrière ne peut que signaler.

### 5. Fiches touchées

**Le lien chemin vers fiche est sûr pour signaler, pas pour refuser.** Il est déterministe (les globs `touches:`, lus par
`features_matching_path`, `.ai/scripts/_lib.sh:1727`), mais large : 4 fiches couvrent `check-commit-features.sh`, 6
couvrent `_lib.sh` (recompte du 20 décembre), et un commit en touche 4 en médiane, jusqu'à 70. Qu'un blocage d'une de ces
fiches concerne le commit, aucun chemin ne le dit. La fiche qui porte la preuve de relecture, elle, a été désignée par
l'agent comme propriétaire du changement : son blocage concerne la livraison. Attention : `features-for-path.sh` n'affiche
que les trois premières fiches (`.ai/scripts/features-for-path.sh:566`) ; la barrière doit utiliser la fonction, pas
l'affichage.

Pour éviter le piège du commit qui inscrit un blocage, ne compter que les blocages présents à la fois avant le commit
(HEAD) et dans le contenu indexé : un blocage ajouté par le commit ne le refuse pas, un blocage levé par le commit non plus.

**Recompte du 20 décembre** (index des fiches calculé à la volée) : 4 fiches sur 120 ont un blocage ouvert.

| Fiche | Statut | Blocage | Jugement |
|---|---|---|---|
| `core/starter-local-accounts` | draft | « Facultatif : ne démarre que sur demande explicite » | Pas un blocage : une condition de départ |
| `core/tech-stack-presets` | active | intégration continue GitHub non démarrée, facturation | Vrai |
| `product/agent-efficacy-benchmark` | active | benchmark de valeur propre à définir | Vrai, étape suivante |
| `quality/doc-freshness` | active | copie de `aic-ship` « protégée en lecture seule » | Périmé : fichier modifiable, copies identiques, modifié depuis par `18b9ea16` |

Conséquence directe : `quality/doc-freshness` couvre `check-commit-features.sh`, où la barrière doit vivre. Avec la
règle large, le lot qui construit la barrière serait refusé par ce blocage périmé.

### 6. Ce qu'on retire du texte, et le chiffre des règles bloquées sans action de l'agent

**Départ recompté : 11, pas 9.** La mesure du matin du 20 décembre (avant les lots du jour) comptait 9 règles bloquées
par un hook Git ou un hook de l'outil : D4, C40, C46, C47, C48, C49, P14, P17, P60. Depuis `50526d04`, deux refus par
hook Git couvrent en partie deux règles de plus : C36 (clé secrète de forme connue dans une ligne ajoutée ; la règle
vise tout secret) et P36 (envoi forcé ou suppression sur la branche par défaut ; la règle vise aussi la fusion, l'envoi
sur la base et `--no-verify`). Le refus de `aic.sh ship <scope/id>` ajouté par `39058bf6` ne compte pas : il faut lancer
la commande. Toutes ces règles supposent les hooks activés, ce qui reste une consigne manuelle dans un projet neuf
(`copier.yml:134`).

**Visé : 17**, si les lots 2 et 3 refusent ce qui suit. Vérifié règle par règle dans
`docs/audit/2026-12-19-inventaire-regles.md` :

| Règle | Texte (inventaire) | Couverture par la barrière |
|---|---|---|
| C42 | Preuve de relecture liée à l'empreinte exacte et au niveau exigé avant « Prêt à livrer » (`:295`) | Entière : refus sans preuve valide |
| P23 | Une relecture rend `go` ou `go avec réserves` ; sortie vide ou en erreur jamais `go` ; delta inchangé (`:311`) | Entière : verdict et empreinte vérifiés |
| C43 | Suite complète, `regression` et `inconclusive` en NO-GO (`:296`) | En partie : sans commande de suite ou sous TFVC, rien à exiger |
| C51 | Avant la validation d'une fiche : phase, blocages vides, journal récent (`:145`) | En partie : les blocages seulement, pour la fiche porteuse |
| P8 | Niveau de relecture calculé par le script, jamais abaissé (`:152`) | En partie : niveau exigé vérifié, recalcul après correction non vérifié |
| P9 | Relecteur de l'autre fournisseur, sinon « non croisée » marqué (`:254`) | En partie : la marque est exigée au niveau `risky` seulement |

Ne comptent pas, couvertes trop partiellement : C41 et D5 (les trois états de fin de tâche ; la barrière n'exige qu'une
partie de « Prêt à livrer »), C65 (clôture d'une fiche : la preuve de construction et de tests n'est pas contrôlée). La
note proposait 15 (9 + 6) ; la différence vient des deux refus livrés depuis.

**Texte à retirer une fois le refus en place**, en remplaçant chaque paragraphe par un renvoi d'une ligne vers la
barrière (emplacements de l'inventaire, à revérifier au lot 2) : `QUALITY_GATE.md:44-45` (C42, C43) et leurs copies
`quality-gate.md:61-62`, `feature-done.md:32` et `:47`, `subagent-contract.md:288` ; `quality-gate.md:55` et
`feature-done.md:16-17` (C51) ; `dev.md:93` et `:104`, `dev-annexe.md:43` (P23) ; dans `.githooks/README.md:17-19`, la
description de l'avertissement de relecture. Le volume de texte doit baisser ; il n'est pas chiffré ici.

### 7. Preuves à réunir avant de passer de « signale » à « refuse »

1. **Rejeu de la règle finale** sur l'historique de ce dépôt, au commit et à l'envoi : chaque refus restant classé
   « justifié » ou « à tort », zéro refus à tort attendu (les 12 de la plage disparaissent avec D2 option C).
2. **Journal du mode « signale »** sur ce dépôt : au moins 50 commits et 20 envois après le lot 1, chaque refus qui aurait
   eu lieu classé, zéro à tort. C'est la seule mesure possible pour la suite verte.
3. **Non-omission** : un test par geste du tableau de la question 1 (commit, amend, fusion, cherry-pick, rebase,
   `--no-verify`, avance rapide, hooks d'une autre copie), chacun refusé ou rendu visible.
4. **Projet généré** : le test de fumée avec la barrière en mode « refuse », un vrai refus et un vrai passage.
   L'intégration continue n'est pas une preuve disponible : elle ne démarre pas (facturation) et le mainteneur a écarté
   les contrôles dans les pipelines du serveur ; le test de fumée local en tient lieu, et il faut le dire.
5. **Coût** : durée du hook avant et après, nombre de relectures et de suites supplémentaires par lot, relevés dans le
   journal.

À demander au mainteneur pour l'essai sur deux projets, sans y toucher soi-même : lesquels (un dépôt Git avec code et
commande de suite configurée ; si possible un second de nature différente) ; son accord pour les mettre à jour vers la
version qui porte le lot 1 et y poser le réglage « signale » ; la durée de l'essai (deux semaines proposées) ; et qui
relève le journal à la fin. Un projet TFVC ne peut servir qu'à éprouver `aic.sh ship` et le refus côté Claude.

### 8. Coût, version et migration

- **Par commit** : environ 5 s aujourd'hui. Au commit, la relecture est déjà calculée (`.githooks/commit-msg:11`) :
  la rendre refusante ne coûte rien ; lire les blocages ajoute environ 0,4 s (index des fiches). À l'envoi : 2,4 s pour la
  plage, plus 2,4 s par commit seulement si la plage n'a pas de preuve, plus 0,1 s pour l'empreinte de la suite.
  Hypothèse, d'après les durées mesurées.
- **Par livraison** : une relecture quand le contenu a changé depuis la dernière (médiane 174 s, neuvième décile 245 s,
  maximum 588 s sur 108 relectures tracées, d'après le cadrage du contre-avis du même jour) ; une suite complète quand
  le contenu a changé depuis la dernière exécution (une mesure de 25 min 34 s dans
  `.docs/features/core/starter-go-api.worklog.md:137` ; durée sur ce dépôt non mesurée).
- **Version** : `CONTRIBUTING.md:103-113` gèle la matrice d'application des contrôles par profil ; un refus nouveau
  activé par défaut est un resserrement, donc version majeure (v2.0.0 après v1.33.0) et section `MIGRATION.md`. Le test
  du manifeste ne le verra pas : il ne fige que les conditions de rendu des hooks
  (`tests/unit/test-surface-manifest.sh:242-262`). Le mode « signale », ou un refus activé seulement par un réglage du
  projet, relève d'une version mineure avec justification dans la fiche. La rubrique non publiée de `CHANGELOG.md`
  contient déjà deux refus nouveaux (clé secrète, envoi forcé) sans version décidée : trancher les trois ensemble.
- **Migration** : `copier update`, puis `chmod +x .githooks/*` (déjà demandé, `MIGRATION.md:38`) ; poser le réglage de
  la barrière ; que faire devant un refus (déposer une preuve, relancer la suite, lever ou corriger un blocage) ; pour
  un projet qui a déjà un `pre-push`, réunir les deux comme pour Git LFS (`MIGRATION.md:36-37`).

## Solution la plus simple d'abord

| Voie | Ce qu'elle apporte | Ce qu'elle ne couvre pas |
|---|---|---|
| A. Rien de neuf : rendre refusant l'appel existant de `check-review-evidence.sh` dans `commit-msg` | Une ligne changée ; la relecture devient obligatoire au commit | Blocages, suite, cherry-pick, rebase, amend ; 88 refus au rejeu dont 12 à tort |
| B. A, plus le blocage de la fiche porteuse au commit et une vérification de la plage à l'envoi | Les trois contrôles, un seul point de calcul, les gestes locaux couverts | Suite verte ; envoi `--no-verify` ; serveur ; TFVC |
| C. B, plus la suite verte lue à l'envoi et la trace `post-commit` | La barrière décidée, en mode « signale » puis « refuse » | Serveur, TFVC, `git push --no-verify`, hooks non installés hors signalement |

La voie A est la plus simple et ne suffit pas : elle refuse à tort et ne couvre ni blocage ni suite. **Recommandation :
C, construite en une fois (lot 1, mode « signale »), refusante par étapes après preuve (lot 2).** Elle s'appuie sur
l'existant : `check-review-evidence.sh` (plage comprise, `--base/--head`), la lecture des blocages de
`check_named_feature` et `warn_staged_blockers` (`.ai/scripts/aic.sh:782-834`), `features_matching_path`, et le verdict
mémorisé de `check-baseline-regression.sh`, auquel il faut une lecture sans lancement et une clé par arbre de contenu.

## Lots

| Lot | Contenu | Fichiers | Tests rouges puis verts | Non-régression |
|---|---|---|---|---|
| 0. Nettoyer deux blocages | Lever le blocage périmé de `quality/doc-freshness` ; sortir la condition de `core/starter-local-accounts` du champ des blocages. Décision du mainteneur, comme pour `39058bf6` | Les deux fiches seulement | Recompte : 2 fiches bloquées sur 120 | `check-features.sh`, `check-feature-docs.sh --strict` |
| 1. La barrière en mode « signale », avec journal | Un script de barrière (contenu indexé, plage, changements TFVC en attente) qui réunit relecture, blocages et suite et rend un verdict par contrôle ; appelé par `check-commit-features.sh` en mode message, par `pre-push` réduit à un appel de script, par `aic.sh ship` ; reçu lu par `post-commit` ; lecture sans lancement et clé par arbre dans `check-baseline-regression.sh` ; réglage du dépôt (signale, refuse, éteinte), défaut « signale » | Script de barrière, `check-commit-features.sh`, `.githooks/pre-push`, `.githooks/post-commit`, `aic.sh`, `check-baseline-regression.sh`, `_lib.sh` (lecture des blocages mise en commun), miroirs `template/`, `.githooks/README.md`, `CHANGELOG.md`, `MIGRATION.md` | Un test par geste de la question 1 dans un dépôt Git jetable : signal attendu pour preuve absente, fiche porteuse bloquée, suite non mémorisée, commit non contrôlé ; silence pour journaux seuls, premier commit, preuve valide, blocage inscrit par le commit lui-même ; suite mémorisée avant commit retrouvée à l'envoi | Tests existants verts sans retouche de leurs attentes, dont `test-commit-review-warning.sh`, `test-pre-push-base-branch.sh`, `test-check-baseline-regression.sh` ; test de fumée ; suite complète |
| 2. Refuser ce qui est prouvé sûr | Après les preuves de la question 7 : réglage « refuse » dans ce dépôt, contrôle par contrôle ; puis dans le gabarit selon D3 ; retrait du texte de la question 6 | Réglage, procédures listées en question 6 et leurs miroirs, `MIGRATION.md` | Vrai commit et vrai envoi refusés sur chaque cas rouge, acceptés sur les verts ; test de fumée en mode « refuse » | Rejeu de la règle finale sans refus à tort ; suite complète |
| 3. TFVC et visibilité côté agent | Hook Claude avant commande : `tf checkin` refusé par `deny` si la barrière échoue ; contrôle de fin de tour (Claude et Codex) qui signale des hooks Git inactifs ou un commit du tour non contrôlé ; `doctor.sh` accepte un chemin de hooks qui appelle les scripts | `check-commit-features.sh` ou un garde dédié, `stop-doc-gate.sh`, `doctor.sh`, miroirs | Commande `tf checkin` simulée refusée, autre commande ignorée ; hooks inactifs signalés | Tests du contrôle de fin de tour et de `doctor.sh` |

Le lot 1 est livrable seul et utile seul : il ne refuse rien, mais chaque commit et chaque envoi disent ce qui manque,
et le journal fournit la seule mesure possible des faux refus.

**Fiche porteuse : `quality/review-evidence-gate` suffit comme fiche principale, à condition de rouvrir son contrat.**
Elle couvre l'empreinte, la preuve et la suite (`.docs/features/quality/review-evidence-gate.md:13-29`). Son « Hors
périmètre » exclut seulement la vérification bloquante en intégration continue et la protection de branche (`:125`),
pas un refus local. Mais deux de ses engagements changent : `aic.sh ship` « ne rend un code non nul que pour un contrôle
structurel bloquant, jamais pour l'état de la preuve de revue » (`:129-131`) et la phase A « signaler sans bloquer un
commit » (`:95-96`). Il faut une entrée de décision dans la fiche. Relais nécessaires : `workflow/git-hooks` (close ;
`pre-push`, `post-commit`), `core/aic-surface-canonical` (`aic.sh`), `quality/doc-freshness` (propriétaire de
`check-commit-features.sh`, après le lot 0), `workflow/stop-turn-doc-gate` (lot 3). Propriétaires relevés avec
`features_matching_path`. Pas de fiche neuve.

## Incertitudes classées

| Point | Classe |
|---|---|
| Les 61 commits « sans preuve » sont-ils de vrais manques ou des retouches après relecture ? | Bloquant pour le lot 2 ; mesuré par le journal du lot 1 |
| Faux refus de la suite verte | Bloquant pour refuser la suite ; non rejouable, mesuré au lot 1 |
| La relecture d'une plage à l'envoi suffit-elle pour une fusion locale de la branche principale ? | Hypothèse de travail, à tester au lot 1 |
| Le `pre-commit` peut faire passer une fiche de `spec` à `implement` après la relecture (`.ai/scripts/auto-progress.sh:7-12`), ce qui la périme | Risque accepté, rare ; visible dans le journal |
| Durée de la suite complète sur ce dépôt | Hypothèse ; une seule mesure, sur une autre branche |
| Les commits de version : exemption, ou preuve déposée par la commande de version | À valider au lot 2 |
| Essai sur deux projets | Dépend du mainteneur (question 7) |
| Le gain réel en erreurs évitées | Non mesurable avant le lot 1 ; voir l'argument contre |

## Meilleur argument contre cette recommandation

Contre la barrière elle-même : sur 216 commits, aucun incident n'est attribué à un commit qui serait passé sans elle ;
88 n'ont pas de relecture pour leur contenu exact, et la barrière changerait surtout la façon de travailler (une
relecture et parfois une suite de plusieurs minutes par livraison) pour un gain non mesuré, alors que 40 fusions sur 85
passent par le serveur, hors de sa portée.

Contre ma propre recommandation : en déplaçant relecture et suite à l'envoi (D2 option C), je m'éloigne des mots du
mainteneur (« au commit ») et je laisse exister des commits locaux non relus jusqu'à l'envoi ; un dépôt qui n'envoie
jamais n'est jamais contrôlé, et `git push --no-verify` ne laisse aucune trace locale. Et en ne refusant que la fiche
porteuse (D1 option A), je laisse passer un commit qui modifie le code d'une fiche réellement bloquée, si l'agent a
déposé sa preuve dans une autre fiche.

## Critères d'acceptation

- Chaque geste du tableau de la question 1 est soit vu par la barrière, soit écrit dans le journal, soit nommé comme
  non couvert dans `MIGRATION.md`.
- Le mode « signale » ne change le code de retour d'aucun hook ni de `aic.sh ship`.
- Aucun refus activé sans le rejeu et le journal de la question 7.

## Evidence

Cadrage écrit en lecture seule au commit `605c8529`. Seules sources hors dépôt : la note de mesure du 20 décembre et ses
données brutes, lues sans nouveau rejeu.

## Next hint

Présenter D1 à D3 au mainteneur, l'une après l'autre. Après ses choix : lot 0, puis lot 1 porté par
`quality/review-evidence-gate`, réouverture de son contrat inscrite dans la fiche.

## Décisions structurantes

### D1 — Quelles fiches bloquées peuvent faire refuser un commit

- Question : quand une fiche a un blocage ouvert, quels commits la barrière doit-elle refuser ?
- Options :
  - A — Seulement les commits dont la relecture est rangée dans cette fiche ; un blocage d'une autre fiche concernée
    par les fichiers du commit est affiché sans refuser.
  - B — Tous les commits qui modifient un fichier rattaché à cette fiche, comme le disent les mots de la décision
    (« les fiches touchées »).
  - C — Aucun refus : la barrière affiche les blocages des fiches concernées, sans jamais refuser.
- Recommandation : A — c'est le seul cas où le blocage concerne sûrement le commit : l'agent a désigné cette fiche comme
  propriétaire de la livraison. B aurait refusé 90 commits sur 216 pour cinq blocages dont aucun ne visait le commit, et
  refuserait le lot qui construit la barrière tant que le blocage périmé de `quality/doc-freshness` reste inscrit. A
  est plus étroit que les mots de la décision : un commit qui modifie le code d'une fiche bloquée passe si sa relecture
  est rangée ailleurs. C ne refuse rien et ne change rien à aujourd'hui.
- Faits : rejeu sur deux mois, note de mesure du 20 décembre : B refuse 90 commits sur 216, A en refuse 5, tous dus au
  même blocage périmé ; un fichier est rattaché à plusieurs fiches (4 pour `check-commit-features.sh`, 6 pour
  `_lib.sh`) ; aujourd'hui 4 fiches sur 120 ont un blocage ouvert, dont un périmé et une condition de départ inscrite
  comme blocage ; seuls comptent les blocages présents avant et après le commit, pour qu'un commit qui inscrit ou lève
  un blocage ne se refuse pas lui-même.
- Contre-avis : voir le fichier voisin (D1 et D2 défavorables, D3 favorable avec réserves).
- Choix : reporté. Décision du mainteneur du 2026-12-20, « Signaler d'abord » : la barrière signale et mesure ; le refus sera tranché sur le journal, après 50 commits et 20 envois sur ce dépôt.
- Réponse au contre-avis : les objections sont retenues ; le lot 1 mesure les variantes au lieu d'en choisir une.

### D2 — À quel moment exiger la relecture et la suite de tests verte

- Question : la barrière doit-elle exiger une relecture et une suite verte à chaque commit, ou une fois pour toute la
  branche au moment de l'envoyer ?
- Options :
  - A — Tout à chaque commit, comme le disent les mots de la décision : blocage, relecture et suite verte pour le
    contenu exact de chaque commit.
  - B — Blocage et relecture à chaque commit ; suite verte une fois, à l'envoi de la branche.
  - C — Blocage à chaque commit ; relecture et suite verte à l'envoi, pour la branche entière (relecture de toute la
    branche, ou de chacun de ses commits) ; au commit, ce qui manque est seulement affiché.
- Recommandation : C — l'envoi voit ce que le commit ne voit pas (rebase, cherry-pick, amend, commit fait en sautant
  les contrôles) ; il supprime les 12 refus à tort des commits dont la branche entière était relue ; il laisse libres
  les commits d'étape ; et 64 branches sur 85 n'ont qu'un commit, donc ne changent rien. La suite verte à chaque commit
  coûterait une exécution complète à chaque retouche. Contre C : il s'éloigne des mots « au commit » et laisse des
  commits locaux non relus jusqu'à l'envoi.
- Faits : rejeu, note de mesure du 20 décembre : relecture exigée au commit, 88 refus sur 216, dont 12 à tort et 15
  commits de version ; au niveau des branches, 55 sur 104 ont une relecture valide de la plage ; le hook de commit ne
  tourne ni pour un rebase, ni pour un cherry-pick, ni pour une avance rapide ; pour un amend, son empreinte ne couvre
  que la retouche ; le verdict de suite n'est pas rejouable et sa clé actuelle change au commit même si le contenu est
  identique ; une suite complète mesurée à 25 min 34 s sur une branche ; un test intermittent a rendu la suite rouge
  une fois le 20 décembre ; `git push --no-verify` et les fusions sur le serveur échappent dans les trois options.
- Contre-avis : voir le fichier voisin (D1 et D2 défavorables, D3 favorable avec réserves).
- Choix : reporté. Décision du mainteneur du 2026-12-20, « Signaler d'abord » : la barrière signale et mesure ; le refus sera tranché sur le journal, après 50 commits et 20 envois sur ce dépôt.
- Réponse au contre-avis : les objections sont retenues ; le lot 1 mesure les variantes au lieu d'en choisir une.

### D3 — Mise en service dans les projets générés

- Question : dans les projets qui utilisent le gabarit, la barrière doit-elle refuser d'office, seulement signaler
  d'office, ou rester à activer par chaque projet ?
- Options :
  - A — Refuser d'office, dans la prochaine version majeure, dès que ce dépôt a montré zéro refus à tort.
  - B — Signaler d'office dans une version mineure ; chaque projet peut passer en refus par un réglage ; le refus
    d'office vient ensuite, dans une version majeure, après l'essai volontaire sur deux projets.
  - C — Rien d'office : chaque projet active la barrière s'il le veut.
- Recommandation : B — c'est la règle « bloquer si c'est sûr » appliquée aux projets : la preuve d'absence de faux refus
  vient de projets réels, pas seulement de ce dépôt. A impose sans cette preuve. C laisse la plupart des projets sans
  barrière, contraire à l'objectif d'un encadrement de tous les projets.
- Faits : les hooks Git ne sont actifs qu'après une commande manuelle dans un projet neuf ; ils ne sont pas rendus en
  mode « lite » ni sous TFVC ; un refus nouveau activé par défaut impose une version majeure et une consigne de migration
  (`CONTRIBUTING.md`) ; deux refus livrés le 20 décembre attendent déjà leur numéro de version ; le test de fumée d'un
  projet neuf fait un commit sans relecture, qu'une barrière refusante arrêterait ; l'intégration continue ne démarre pas
  (facturation), donc la preuve « passe en intégration continue sur un projet généré » ne peut venir que du test de fumée
  local ; le contre-avis du 20 décembre demandait un essai volontaire sur deux projets avant d'imposer la barrière.
- Contre-avis : voir le fichier voisin (D1 et D2 défavorables, D3 favorable avec réserves).
- Choix : reporté. Décision du mainteneur du 2026-12-20, « Signaler d'abord » : la barrière signale et mesure ; le refus sera tranché sur le journal, après 50 commits et 20 envois sur ce dépôt.
- Réponse au contre-avis : les objections sont retenues ; le lot 1 mesure les variantes au lieu d'en choisir une.
