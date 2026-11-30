---
delta: sha256:347942810fa039d14838695db3c4e9d4621ccf76cb0edff3964bb6e421391be4
base:
head:
reviewer: codex
verdict: blocked
source: adverse-review
level: risky
mode: staged
crossed: yes
model: gpt-5.6-sol
effort: high
duration_s: 261
---
**Décision : blocked.** La barrière qui interdit de remplacer une copie depuis une référence non vérifiée n’est pas garantie. Niveau retenu : risqué. Reviewer effectif : Codex, sans délégation.

## Métier

### 1. La commande autorise la suite depuis une référence non vérifiée

- **Sévérité :** blocker.
- **Preuve :** la fiche exige un rapport valide avant tout remplacement (`.docs/features/workflow/knowledge-rule-copy-campaign.md:121`). Pourtant, la commande calcule `next` uniquement selon la présence des valeurs et renvoie « confirmer puis remplacer » (`.ai/scripts/knowledge.sh:1813-1823`). Le test attend cette réponse avant de créer le rapport (`tests/unit/test-knowledge-copy-campaign.sh:108-117`), puis confirme que la même référence n’est pas encore vérifiée (`tests/unit/test-knowledge-copy-campaign.sh:229-233`).
- **Impact :** un agent suivant la sortie de la commande peut supprimer une règle locale au profit d’une référence qui n’a pas été vérifiée contre le code. Le garde-fou central n’est donc pas assuré.
- **Correction attendue :** faire vérifier la référence par la commande avant de produire une consigne de remplacement, ou rendre la réponse explicitement bloquante jusqu’à cette vérification.
- **Validation :** couvrir une référence locale non vérifiée, puis vérifiée, et confirmer qu’aucune sortie JSON ou texte n’autorise le remplacement dans le premier cas.

### 2. La vérification préalable n’est pas définie pour toutes les références acceptées

- **Sévérité :** blocker.
- **Preuve :** la feature accepte les références d’un dépôt voisin et du hub (`.docs/features/workflow/knowledge-rule-copy-campaign.md:92-95,210-219`), tout en exigeant universellement un rapport valide (`:121-123`). Le guide demande `check-links --reviews` (`.ai/workflows/business-knowledge.md:757-761`), mais ce contrôle parcourt seulement les fiches du dépôt courant (`.ai/scripts/knowledge.sh:964-974,1103-1107`). Le test court-circuite d’ailleurs ce contrôle pour une référence voisine (`tests/unit/test-knowledge-copy-campaign.sh:182-192`) et ne couvre pas ce garde-fou pour le hub.
- **Impact :** le comportement central est **non vérifiable depuis la doc feature** pour ces deux types de références. Une campagne doit soit s’arrêter sans solution documentée, soit accepter une preuve moins forte que celle promise.
- **Correction attendue :** définir et implémenter une vérification explicite pour chaque type de référence : locale, dépôt voisin et hub. La même commande doit rendre un état exploitable par la campagne.
- **Validation :** ajouter des cas positifs et négatifs complets pour les trois types, notamment rapport invalide dans un dépôt voisin et preuve de fraîcheur invalide dans le hub.

## Standards

### 3. Le contrat d’empreinte se contredit dans le guide canonique

- **Sévérité :** major.
- **Preuve :** le guide affirme que seules les sections « Historique / décisions » et « Incohérences ouvertes » sont exclues de l’empreinte et que toute autre modification périme le rapport (`.ai/workflows/business-knowledge.md:246-250`). Plus loin, il affirme aussi que « Copies remplacées » est exclue (`:305-309`), conformément au code (`.ai/scripts/_knowledge-review.sh:199-205`).
- **Impact :** un lecteur ne peut pas déterminer si l’ajout d’une trace doit invalider le rapport de vérification.
- **Correction attendue :** énoncer une seule fois la liste complète des trois sections exclues et faire renvoyer les autres passages vers ce contrat.
- **Validation :** ajouter une assertion documentaire qui vérifie cette liste, en plus du test d’empreinte existant.

### 4. Le test peut considérer une erreur du contrôle comme une vérification réussie

- **Sévérité :** major.
- **Preuve :** le résultat de `check-links --reviews` est affecté sans vérifier le code de sortie, puis une valeur vide est comparée numériquement à zéro (`tests/unit/test-knowledge-copy-campaign.sh:191-192`). La sonde `bash -c` exécutée pendant cette revue confirme qu’une affectation en échec suivie de `[[ "$n" -eq 0 ]]` est acceptée lorsque la fonction est appelée dans une condition.
- **Impact :** une panne du contrôle peut produire un test vert et permettre au scénario de supprimer une copie comme si sa référence était vérifiée.
- **Correction attendue :** faire échouer immédiatement la fonction si la commande ou le filtre JSON échoue, puis vérifier explicitement que la sortie est un nombre valide égal à zéro.
- **Validation :** forcer `check-links --reviews` à échouer et vérifier que la référence est refusée et que la fiche reste inchangée.

### 5. Le tableau d’aide conserve l’ancien contrat

- **Sévérité :** minor.
- **Preuve :** le tableau « Retrouver » affirme qu’une copie ne peut devenir un renvoi qu’avec un code 0 (`.ai/workflows/business-knowledge.md:887`), alors que la procédure autorise aussi un code 2 après comparaison au code et consignation (`:805-827`).
- **Impact :** le raccourci documentaire contredit la procédure et masque le nouveau parcours des copies contredites par le code.
- **Correction attendue :** décrire les deux parcours autorisés et leurs préconditions dans cette ligne.
- **Validation :** étendre `test-business-knowledge-pointers.sh` pour refuser le texte « code 0 seulement ».

## Vérifications

`git diff --cached --check`, la syntaxe Bash et ShellCheck au niveau avertissement passent. Les scripts et leurs miroirs sont identiques ; les écarts des documents miroirs se limitent aux chemins paramétrés attendus. Les tests fonctionnels n’ont pas pu être lancés, car le bac à sable interdit leurs fichiers temporaires. Aucun fichier n’a été modifié.

Sources : contrats `.ai/review/application-review.md`, `common.md`, `smells.md`, `business.md` et `documentation.md` ; fiches `workflow/knowledge-rule-copy-campaign`, `workflow/knowledge-reference-extraction`, `workflow/knowledge-business-rule-links` et `core/aic-shell-knowledge-reference-review` ; guide, scripts et tests cités ; commandes Git ciblées, `bash -n`, ShellCheck, `cmp`, `diff`, `rg` et sonde Bash.

VERDICT: blocked