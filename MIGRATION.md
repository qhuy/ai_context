# MIGRATION — projet existant → template `ai_context`

Guide pour adopter le template sur un projet déjà mature (code, docs, éventuel `CLAUDE.md` custom). L'objectif : introduire le feature mesh et les hooks **progressivement**, sans bloquer l'équipe.

---

## v3.1.0 → v3.2.0 — contrôles plus courts et quatre gestes notés

**Contrôles de livraison.** Rien à faire si `.ai/scripts/` n'a pas été modifié à la main. Sinon, `_lib.sh`, `check-features.sh`,
`check-feature-docs.sh`, `migrate-okf-indexes.sh`, `build-feature-index.sh` et `knowledge.sh` se remplacent ensemble : un mélange
d'anciens et de nouveaux fait échouer les contrôles. Une fusion sans conflit peut laisser un appel à une fonction disparue ; en cas de
doute, reprendre les six fichiers du modèle. `AI_CONTEXT_JOBS` (1 à 64) règle le nombre de parts lancées ensemble ; par défaut, le
nombre de processeurs, huit au plus. Mettre `1` sur un poste très chargé.

**Gestes notés.**

Rien n'est obligatoire et rien n'est refusé, même sous `delivery.barrier: refuse`. Sous Claude Code, une ligne `etape=geste` est ajoutée au journal de la barrière
(`<dossier Git commun>/aic-barriere.journal`, sous TFVC `.ai/.barriere.journal`) quand l'agent s'apprête à lancer, dans le
dépôt du projet : `git commit` ou `git push` avec `--no-verify` ; un envoi forcé ou une suppression sur la branche par
défaut ; un changement de `core.hooksPath` ; une écriture par commande shell dans `.claude/settings*.json`,
`.codex/hooks.json`, le journal de la barrière ou le registre des relectures. `delivery.barrier: eteinte` coupe ces notes.
Sans `origin/HEAD` enregistré, la branche par défaut est supposée être `main` ou `master`.

Pour les lire : `grep etape=geste "$(git rev-parse --git-common-dir)/aic-barriere.journal"`.

**Ce contrôle n'est pas une protection de sécurité.** Il lit le texte d'une commande, et ne voit pas :

- un geste dans un script, un interpréteur, `bash -c`, `ssh`, un alias, une variable, une fonction shell ou des accents graves ;
- un dépôt ou un dossier désigné par une variable ou une substitution (`git -C "$dossier"`, `cd "$(…)"`), ou créé par la même
  commande ;
- un envoi forcé sans nom de branche, après un passage sur une branche que la commande ne nomme pas (`git switch -`, une variable) ;
- un changement de dossier ou de branche qui échoue, ou fait dans un tube ou en arrière-plan : le contrôle le croit acquis ;
- une modification faite par l'outil d'édition de l'agent, par Git (`git checkout`, `restore`, `rm`, `mv`), par la suppression
  d'un dossier entier (`rm -rf .claude`), ou en écrivant `.git/config` à la main ;
- les réglages de l'utilisateur hors du dépôt (`~/.claude`) ;
- Codex, PowerShell, Visual Studio, le terminal de l'humain ;
- `git commit-tree`, `git update-ref`, `git merge --no-verify` et une fusion faite sur le serveur.

**Limites connues, trouvées à la relecture.** Peuvent manquer au journal :

- un envoi forcé après un changement de branche fait dans un sous-shell : `(git switch autre); git push -f` ;
- `touch` sur un fichier de réglages des hooks ;
- `git push --prune`, qui peut supprimer des branches du dépôt distant ;
- `git commit --no-verify` ou `git push --no-verify` lancé par `command -p git …` (`command git …`, sans `-p`, reste vu) ;
- un dossier de hooks changé le temps d'une commande par `git --config-env=core.hooksPath=<variable> …`
  (`git -c core.hooksPath=…` reste vu) ;
- un envoi forcé après `git switch --conflict <style> <branche>` ou `git checkout --conflict <style> <branche>`, le style
  séparé par une espace : `switch` prend le style pour la branche, `checkout` est lu comme une restauration de fichiers
  (`--conflict=<style>` reste vu pour les deux) ;
- `git commit -n` n'est pas vu quand aucune option n'y est précédée d'une espace (`-n` après une tabulation ou après une
  fin de ligne échappée). `--no-verify` écrit en entier reste vu.

Peuvent être notés à tort :

- un geste après une variable posée hors d'un sous-shell puis exportée dedans : `X=<jetable>; (export X; …)`, avec `X`
  égal à `HOME`, `XDG_CONFIG_HOME` ou `GIT_CONFIG_GLOBAL` ;
- un texte de heredoc dont le mot de fin commence par un chiffre (`<<123`), lu comme des commandes ;
- un envoi forcé vers un dépôt local écrit `file://…` (un chemin écrit sans `file://` n'est pas noté).

Cette liste n'est pas close : un lecteur écrit en shell ne suit pas tout ce qu'un shell peut faire. Avant tout passage au
refus, ce lecteur devra être repris, en commençant par le suivi des sous-shells.

La note dit qu'une commande a été demandée, pas qu'elle a réussi. La commande de mise en route
`git config core.hooksPath .githooks`, lancée par l'agent, est elle aussi notée comme un changement de ce réglage.

---

## v3.0.x → v3.1.0 — textes plus courts et essai réel

Rien n'est obligatoire. `copier update` remplace les textes de règles et ajoute les nouveaux fichiers.

- **Textes de règles modifiés à la main** (`AGENTS.md`, `.ai/index.md`, `.ai/agent/*.md`, `.ai/workflows/*.md`) : la mise à jour peut
  laisser un conflit, car ces textes ont été raccourcis. Garder ta ligne, prendre le reste de la nouvelle version.
- **Guide des règles métier** : `.ai/workflows/business-knowledge.md` devient une page d'entrée. Le détail est dans les cinq annexes
  `business-knowledge-*.md`, que la page indique. Un renvoi existant vers le guide reste valable.
- **« Crée la fiche » vaut accord** : la fiche est écrite tout de suite, en brouillon. L'agent demande encore quand une règle métier est
  nouvelle, modifiée ou ambiguë.
- **Facultatif, essai réel** : déclarer dans `.ai/project/config.yml` la commande qui lance le produit, par exemple :

  ```yaml
  quality:
    try_cmd: "npm run preview --"
  ```

  `aic.sh essai <arguments>` la lance. En fin de tour, un changement jamais essayé est signalé une fois, sans bloquer. Git seulement.

## v2.1.1 → v3.0.0 — un noyau, et le reste en modules

**Un projet existant ne perd aucun fichier.** La mise à jour garde les six modules tant que vous ne changez pas la réponse
`modules`. Le passage en version majeure vient de trois changements : la page de règles est remplacée, un projet neuf
reçoit moins de fichiers, et l'agent demande confirmation dans un cas nouveau.

### Ce qui change pour tous

- **`.ai/index.md` tient en une page.** Elle dit quoi faire avant de modifier, en modifiant et avant de finir. Le détail
  de l'ancienne page (recherche approfondie, types de commit, choix du domaine) est dans
  `.ai/workflows/recherche-documentaire.md`, avec le module `procedures`. Les sections « Pack A » et « On Demand »
  n'existent plus : un script ou une règle locale qui les cite par leur titre est à corriger.
- **Demande qui contredit une décision écrite** : l'agent cite la décision, donne sa raison et attend votre confirmation
  avant de modifier, même si la demande est explicite. Si vous citez vous-même la décision en demandant de la changer,
  c'est déjà la confirmation.
- **Contrôle de taille** : `check-shims.sh` mesure la page entière jusqu'à « À lire seulement si la tâche le demande », et
  refuse au-delà de 520 mots. Mettre ses propres règles dans `.ai/project/index.md`, pas dans `.ai/index.md`.

### Quoi faire

1. Mettre à jour comme d'habitude (`copier update --conflict=rej`). Si `.ai/index.md` avait été modifié dans le projet, le
   `.rej` contient vos ajouts : les déplacer dans `.ai/project/index.md`.
2. Vérifier : `bash .ai/scripts/aic.sh modules`, puis `bash .ai/scripts/check-shims.sh`.
3. Si vous le souhaitez, retirer des modules : `docs/upgrading.md`, « Choisir ses modules ». Le faire dans un commit
   séparé de la mise à jour, pour pouvoir l'annuler seul.

### Projet TFVC

Suivre `docs/upgrading.md`, « Mettre à jour un workspace TFVC ». La procédure a changé :

- elle ajoute par `tf add` les fichiers nouveaux, que l'ancienne oubliait. Si une mise à jour précédente l'a suivie, chercher
  dans `tf status` les fichiers de `.ai/` détectés mais jamais ajoutés ;
- elle n'utilise plus `rsync`, absent de Git Bash ;
- elle ne supprime pas les fichiers d'un module retiré : l'étape 5 bis (`bash .ai/scripts/aic.sh modules --prune`, puis
  `--apply`) les retire par `tf delete`.

Aucun hook ne tourne à l'archivage : la page de règles demande donc à l'agent de lancer lui-même le contrôle des fiches.

### Installation automatisée

Une copie neuve qui passe à la fois `docs_root` et `agents` (`--data` ou `--data-file`) ressemble à un projet existant et
reçoit les six modules. Passer `modules` pour choisir : `'modules=[]'` donne le noyau seul.

### Limites connues

- Le noyau vient d'une mesure sur huit demandes et un seul modèle : c'est une indication, pas une preuve.
- Essayé sur une copie d'un projet réel sous Git et sur un projet TFVC avec un client `tf` simulé. Ni vrai serveur TFVC,
  ni Windows, ni session d'agent réelle sur la page finale.
- **Sous Windows avec TFVC, vérifier d'abord que les changements en attente sont vus** : modifier un fichier, puis lancer
  `bash .ai/scripts/aic.sh review`, qui doit le citer. S'il ne le cite pas, ne pas se fier au contrôle des fiches.
- La consigne qui fait lancer ce contrôle a été corrigée après la mesure, sans être mesurée de nouveau. La version précédente
  donnait 7 modifications acceptées sur 12.
- **Revenir en arrière** : sous Git, annuler le commit de la mise à jour ; sous TFVC, avant l'archivage, voir la fin de la
  procédure de `docs/upgrading.md`. Aucune fiche n'est modifiée.

## v2.0.0 → v2.1.0 — un refus de commit qui devient effectif

Aucune réponse Copier ni clé de configuration n'est à changer. Depuis la v1.33.0, lire aussi la section suivante.

- **Commit lancé par Claude** : un message hors format, ou un `feat:` sans fiche, est réellement refusé. Le message
  s'affichait déjà, mais le commit partait. Quoi faire : corriger le message ou ajouter la fiche. Les hooks Git ne changent
  pas.
- **Hooks Git non exécutables** : après la mise à jour, lancer `chmod +x .githooks/*`. Copier ne change pas les droits
  d'un hook déjà installé et non modifié. `doctor.sh` signale ceux qui restent muets.
- **Fiches proches dans le rappel de tour** : actives par défaut ; `context.prompt_candidates: 0` dans `.ai/config.yml` les
  coupe.
- **Tests rapides en fin de tour** : rien ne tourne tant que `quality.fast_test_cmd` n'est pas posé dans
  `.ai/project/config.yml`. Voir `docs/variables.md`.

## v1.33.0 → v2.0.0 — des refus nouveaux et une barrière de livraison qui signale

Aucune réponse Copier ni clé de configuration n'est à changer. Projet Git : suivre « Mettre à jour » plus bas ; un projet
qui a déjà son propre `.githooks/pre-push` lit d'abord le point 3. Espace de travail TFVC : `copier update` n'y tourne pas,
suivre « Projet TFVC » plus bas et `docs/upgrading.md` § « Mettre à jour un workspace TFVC ». Des commandes et des hooks
refusent ce qu'ils laissaient passer. Les hooks Git ne concernent qu'un projet où `core.hooksPath` vaut
`.githooks` : en mode `lite`, sous TFVC ou hooks non activés, ils n'existent pas.

### Ce qui peut arrêter un projet

#### 1. `aic.sh ship` rend un code non nul

- **Ce que vous voyez** : le rapport entier, avec un ❌ dans son tableau, puis le code 1. Il rendait toujours 0. Un
  avertissement (⚠️ ou ℹ️) garde 0. Avec un nom de fiche (`aic.sh ship <scope/id>`), un blocage ouvert de cette fiche
  donne aussi 1.
- **Quoi faire** : corriger le contrôle marqué ❌ ; la sortie donne la commande à relancer. Pour le blocage, le lever
  dans la fiche, ou ne pas nommer la fiche. Un script qui ne veut que le rapport écrit `bash .ai/scripts/aic.sh ship || true` ;
  ne pas le faire dans une validation de livraison.
- **Cas le plus courant** : `check-shims.sh` limite `AGENTS.md` à 30 lignes, et le fichier livré en compte déjà 30 : une
  seule ligne ajoutée suffit à obtenir le ❌. Mettre ses propres consignes dans `.ai/project/index.md`, que les agents
  lisent et que `copier update` n'écrase pas.
- **Revenir en arrière** : aucun réglage.
- **À savoir** : la commande lance tous les contrôles structurels et peut durer plusieurs minutes sur un grand dépôt.

#### 2. Une clé secrète est refusée au commit

- **Ce que vous voyez** : `❌ Clé secrète de forme connue dans une ligne ajoutée`, suivi du fichier. La valeur n'est pas
  réaffichée.
- **Formes reconnues** : AWS `AKIA`, GitHub, GitLab, Anthropic, OpenAI `sk-proj-`, Stripe `sk_live_`, Slack. Les clés déjà
  présentes et les clés Google `AIza` passent. Une clé apportée telle quelle par une fusion ou une reprise de commit est
  signalée, pas refusée.
- **Quoi faire** : retirer la clé, et la révoquer si elle a déjà été partagée. Une fausse clé de test s'écrit avec
  `EXAMPLE`, `FAKE` ou `xxxx` dans sa valeur.
- **Revenir en arrière** : aucun réglage. Un humain peut passer par `git commit --no-verify`, qui saute aussi les autres
  contrôles.

#### 3. Un envoi forcé sur la branche par défaut est refusé

- **Ce que vous voyez** : `❌ Envoi refusé : il réécrit ou supprime <branche>, la branche par défaut de « <dépôt> »`.
- **Quoi faire** : `git fetch`, intégrer les commits du serveur, puis envoyer sans forcer. Les autres branches, les
  étiquettes et un envoi ordinaire passent.
- **Revenir en arrière** : aucun réglage. Une réécriture voulue se fait par un humain avec `git push --no-verify`, commande
  interdite aux agents.
- **Après la mise à jour** : lancer `chmod +x .githooks/*`, sinon Git ignore un hook non exécutable. Un projet qui a déjà
  un `.githooks/pre-push`, par exemple celui de Git LFS, doit réunir les deux à la main et donner à chacun les lignes
  reçues sur l'entrée standard. Sans la commande de Git LFS, ses fichiers ne partent plus. Le hook du projet doit aussi
  appeler `check-delivery-barrier.sh pre-push "$1" "$2"` et refuser l'envoi sur le code 10.

#### 4. Un hook `Stop` mal branché est refusé

- **Ce que vous voyez** : `check-agent-config.sh` (et donc `aic.sh ship`) signale
  `hook Stop qui lance check-feature-freshness.sh directement`, dans `.claude/settings.json` ou un JSON de `.codex/`, même
  dans une commande composée.
- **Quoi faire** : utiliser `stop-doc-gate.sh` ou `stop-sequence.sh` à la place.
- **Revenir en arrière** : aucun réglage.

#### 5. Un fichier de configuration illisible arrête au lieu d'être ignoré

Cela ne concerne qu'un `.ai/config.yml` ou un `.ai/project/config.yml` qui **existe mais ne se lit pas** (droits, dossier à
la place du fichier, `awk` en échec). Un fichier ou une clé absents se comportent comme avant.

| Commande | Ce que vous voyez |
|---|---|
| Commit, envoi, `tf checkin` lancé par Claude | `BARRIERE: indisponible … réglage delivery.barrier illisible` et un refus, même en mode « signale » |
| Contrôle de fraîcheur (commit, fin de tour, intégration continue) | `freshness.shared_exact_policy illisible`, code 1 |
| Commit avec mentions obligatoires | `Réglage delivery.required_commit_trailers illisible ; commit refusé` |
| `knowledge check-links --gate` | `knowledge.<réglage> non lu`, code 1, sauf si la variable d'environnement du réglage est définie |
| `review-level.sh` | `REVIEW_LEVEL: error reason=configuration-illisible:…`, au lieu d'un niveau plus bas |

- **Quoi faire** : rendre lisible le fichier nommé par la ligne `configuration illisible : …`, puis recommencer. Un
  `.ai/scripts/_lib.sh` absent ou cassé fait aussi refuser l'envoi et le `tf checkin`.
- **Revenir en arrière** : aucun réglage. `git commit --no-verify` et `git push --no-verify` sautent tous les contrôles du
  hook.
- Un hook propre au projet qui lit un réglage par `project_config_scalar` doit traiter son code non nul comme un refus.

#### 6. TFVC sous Git Bash ou Cygwin

- **Ce que vous voyez** : le contrôle de fraîcheur peut refuser, parce que les changements en attente sont enfin vus. Avant,
  aucun ne l'était et le contrôle passait sans rien vérifier.
- **Quoi faire** : mettre à jour les fiches des fichiers modifiés.

### Ce qui avertit seulement

**La barrière de livraison est en mode « signale » : elle affiche des lignes `BARRIERE:` et laisse passer** le commit,
l'envoi et l'archivage, hors le cas 5 ci-dessus.

- Elle dit s'il manque une relecture du contenu exact, si une fiche liée est bloquée et, à l'envoi, s'il manque un verdict
  vert de la suite (`check-baseline-regression.sh`, lancé sur ce contenu ; sans `quality.full_test_cmd`, la suite est notée
  « non configurée »). Voir d'avance : `bash .ai/scripts/check-delivery-barrier.sh check --envoi`.
- Compter environ une seconde de plus par commit, une seconde et demie par envoi, et une seconde par commit relu séparément.
- Réglage dans `.ai/project/config.yml` :

  ```yaml
  delivery:
    barrier: signale   # ou refuse, ou eteinte
  ```

  Sous `refuse`, une relecture absente, une fiche liée bloquée ou, à l'envoi, l'absence de suite verte refusent. `eteinte`
  coupe la barrière ; c'est aussi le retour en arrière.
- Le journal reste dans le dossier Git commun (`aic-barriere.journal`), il ne part jamais avec un envoi. Résumé :
  `bash .ai/scripts/check-delivery-barrier.sh report` (`--detail` nomme les commits).
- Un hook `post-commit` propre au projet doit appeler `check-delivery-barrier.sh post-commit` pour garder la trace des
  commits faits sans contrôle.
- **Relecture « non attestée »** : `adverse-review.sh` note chaque preuve déposée dans un registre propre au poste, hors du
  dépôt : `$XDG_STATE_HOME/ai-context/relectures.registre`, sinon `~/.local/state/ai-context/relectures.registre`
  (`AI_CONTEXT_REVIEW_REGISTRY` choisit un autre fichier). La barrière signale une preuve que ce registre ne connaît pas :
  déposée sur un autre poste ou avant cette version (cas normal, rien à corriger), ou dont l'en-tête ou le verdict a changé.
  Aucun cas d'attestation ne refuse, même sous `refuse`. Le texte des constats n'est pas vérifié. Des tests qui lancent
  `adverse-review.sh --out` doivent poser `AI_CONTEXT_REVIEW_REGISTRY` sur un fichier jetable.
- **Fiches hors Git** (`features.vcs_tracked: false`) : lancer une fois `bash .ai/scripts/docs-baseline.sh --write` après la
  mise à jour.
- **Autres avertissements nouveaux** : écarts de `check-product-links.sh` dans le tableau de `aic.sh ship` ; fiche nommée
  exactement `passage`, `global`, `misc` ou `common` ; fiche sans `.worklog.md` ou journal sans fiche ; champs
  `progress.step` ou `progress.resume_hint` de plus de 200 caractères ; blocage ouvert d'une fiche livrée ; en-tête de clé
  privée ajouté ; avec `ship <scope/id>`, phase hors test, review et done, ou journal de plus de 14 jours.

### Mettre à jour

Partir d'un dépôt sans modification en cours, sur une branche à part :

```bash
git checkout -b maj-ai-context-2.0.0
copier update --trust --defaults --conflict=rej --vcs-ref=v2.0.0
chmod +x .githooks/*        # seulement si le projet a des hooks Git
git status --short          # un fichier .rej signale une retouche locale à reporter à la main
bash .ai/scripts/aic.sh ship
```

Pour revenir à la version précédente avant d'avoir envoyé, abandonner la branche ; après fusion, annuler le commit de mise
à jour avec `git revert`.

### Projet TFVC

Rendu avec `vcs_provider` `tfvc` ou `auto`. Comme `copier update` ne tourne pas dans un workspace TFVC, reporter à la main,
par la procédure de `docs/upgrading.md` :

- les fichiers mis à jour, plus les nouveaux `.ai/scripts/tfvc-checkin-guard.sh`, `.ai/scripts/check-delivery-barrier.sh`
  et `.ai/.tfignore` ;
- dans `.claude/settings.json`, l'entrée `PreToolUse` de matcher `Bash|PowerShell`, commande
  `bash "${CLAUDE_PROJECT_DIR:-.}/.ai/scripts/tfvc-checkin-guard.sh"`, délai 120. Un fichier modifié par le projet garde ses
  entrées : ajouter seulement celle-ci.

Quand Claude lance `tf checkin`, des lignes `BARRIERE:` disent ce qui manque et la commande continue. Sous
`delivery.barrier: refuse`, elle est refusée, y compris quand rien n'a pu être jugé (`tf status` en échec, aucun changement
vu, barrière en panne ou au-delà de 90 secondes). Sous Codex, dans Visual Studio et dans un terminal, ai_context ne
branche aucun hook avant la commande : lancer `bash .ai/scripts/aic.sh ship` avant d'archiver.

### Limites connues

- La cause de tests parfois instables n'est pas trouvée.
- Vérifié sous macOS seulement : ni Linux, ni Windows, ni l'intégration continue GitHub ; TFVC sans vrai client `tf` ni vrai
  serveur.
- La barrière ne détecte pas une fraude délibérée : un faux programme de relecture, ou une ligne ajoutée à la main au
  registre, passent.

---

## v1.32.0 → v1.33.0 — références des autres dépôts dans la recherche

Aucune action obligatoire : `copier update` suffit, aucune réponse Copier ni clé de configuration ne change.

- **Pour voir les références d'autres dépôts**, indiquer leur chemin sur chaque poste : `.ai/neighbors.local` (non
  versionné, une ligne `nom=chemin`) ou la variable `AI_CONTEXT_NEIGHBOR_REPOS`. Un poste déjà réglé pour
  `knowledge check-links` n'a rien à ajouter. Un dépôt nommé dans `knowledge.reference_repos` sans chemin sur le poste
  donne « Recherche incomplète ».
- **Script qui lit `features-search.sh --json`** : avec un dépôt voisin, le tableau peut contenir ses références. Elles
  seules portent `repo` et `uri`, et leur `path` est absolu ; une fiche du dépôt courant n'a jamais `repo`. Pour ne garder
  que le dépôt courant : `jq 'map(select(has("repo") | not))'`.
- **`features-search.sh --rules`** classe par nombre de mots trouvés, puis les références applicables d'abord : la
  première ligne peut être un brouillon. Lire la ligne `applicable`, ou le champ du même nom en JSON.
- **`audit-features.sh --apply` n'existe plus** : le script refuse l'option avec le code 1. Créer chaque fiche par
  `.ai/workflows/feature-new.md`.

---

## v1.31.x → v1.32.0 — déclarer les règles métier d'une fiche

Aucune action obligatoire : `copier update` suffit, aucune réponse Copier ne change et aucune fiche existante n'est
bloquée. Un comportement nouveau, actif par défaut :

- Une fiche de type `feature` **créée** ou **close** doit répondre sur ses règles métier dans `external_refs` :
  `knowledge_applies`, `knowledge_proposes` ou `knowledge_none: "<motif en une phrase>"`. Le contrôle
  (`bash .ai/scripts/aic.sh knowledge check-links --declaration`, code de retour 0, 10 non conforme ou 11 contrôle impossible)
  tourne à la fin de tour de l'agent, au commit Git (tout ce qui appartient au dépôt courant est lu dans l'index : fiches, configuration (dont `features.vcs_tracked`), règles du hub du dépôt courant, même sans fichier suivi ; fiches non suivies par Git jugées sur les fichiers de travail et la baseline ; seuls restent lus sur le disque le hub extérieur, les dépôts voisins et le fichier de voisins du poste) et à la clôture, par l'appel explicite de
  `feature-done` seul ; une simple retouche n'exige jamais de déclaration, et la CI du modèle ne le lance pas. Les liens des
  fiches du changement sont contrôlés au même passage : un lien mal formé ou vers une fiche absente bloque.
- L'ancien champ `external_refs.knowledge` reste un lien contrôlé (existence de la cible), mais ne vaut pas réponse : une fiche
  qui ne porte que ce champ doit, à sa création ou à sa clôture, répondre aussi par `knowledge_applies`, `knowledge_proposes` ou
  `knowledge_none`. Sa simple retouche reste acceptée.
- Un dépôt dont les fiches ne portent pas de règle métier (outillage, infrastructure) se dispense avec
  `knowledge:` / `rule_declaration: off` dans `.ai/project/config.yml`.
- Le gabarit de fiche pose `knowledge_none: ""` : une fiche copiée du gabarit dont cette réponse est restée vide est
  refusée. Sous TFVC, c'est ce repère qui reconnaît la fiche nouvelle.
- Un dépôt de cadrage qui déclare `knowledge.reference_repos` peut proposer une règle vers une référence encore à créer
  dans un dépôt déclaré (acceptée jusqu'à la clôture).
- `progress.step` et `progress.resume_hint` : une phrase, environ 200 caractères (règle d'écriture, non contrôlée).
- La reprise (`feature-resume`) et la clôture (`feature-done`) lisent la dernière entrée du journal, plus le journal
  entier. Un projet qui a modifié ces procédures verra un conflit à résoudre lors de `copier update`.
- Code de départ en Go, Python ou .NET : `go.mod` et les images Docker passent à Go 1.27.5 (l'audit de sécurité
  refuse Go 1.27.4). `copier update` le fait ; un fichier modifié à la main se met à jour de la même façon.

---

## v1.30.0 → v1.31.0 — corriger un défaut

Rien à faire : `copier update` suffit, aucune réponse ni configuration ne change.

- `AGENTS.md` : la règle dure « Aucune supposition » est prolongée d'une phrase sur les corrections. Un projet qui a
  modifié cette ligne à la main verra un conflit à résoudre lors de `copier update`.
- `check-features.sh` peut afficher un avertissement nouveau, jamais bloquant, quand `knowledge_parts` est posé sur une
  fiche qui n'est ni une référence ni un contrat : le champ y est sans effet, le retirer ou changer le type de la fiche.

## v1.29.0 → v1.30.0 — dépôt de cadrage

Rien à faire : `copier update` suffit, aucune réponse ni configuration ne change.

- Un projet qui ne déclare rien garde exactement le même comportement : l'agent demande le dépôt d'une référence
  nouvelle, comme avant.
- Facultatif : un dépôt de cadrage peut ajouter `knowledge.reference_repos` dans `.ai/project/config.yml` (une ligne
  `application|dépôt|dossier` par application) ; `bash .ai/scripts/aic.sh knowledge repos` contrôle la déclaration.
  Détail : `.ai/workflows/business-knowledge.md`, « Dépôt de cadrage : application, dépôt et dossier ».

## v1.28.0 → v1.29.0 — cadrage, décisions tracées, socle Flutter

Rien à faire : `copier update` suffit, aucune réponse ni configuration ne change.

- La procédure de cadrage `aic-frame` et le modèle d'entrée des journaux de bord changent de texte ; les fiches et
  journaux déjà écrits ne sont pas à reprendre.
- Le code de départ Flutter est maintenant livré pour les projets générés avec `front_tech=flutter` et
  `starter_code=true`. La phrase « le template ne génère pas encore de code Flutter » de la section suivante ne vaut
  plus à partir de cette version.
- Un projet déjà généré avec `starter_code=true` ne reçoit pas `apps/mobile` par `copier update` : le code de départ
  n'est généré qu'une fois. Aucune procédure n'est prévue pour l'ajouter après coup à un projet existant.
- Les réponses des agents portent un tableau des processus en cours, et le guide des règles métier gagne une partie
  « Rédaction » ; rien à reprendre dans l'existant.

## v1.27.x → v1.28.0 — presets techniques par scope

Une seule action : **Copier 9.14.3 ou plus récent** (`_min_copier_version`). Copier 9.0.0 ne rend pas les règles
conditionnelles `_exclude` dont dépend le gabarit ; une version trop ancienne s'arrête maintenant avec un message
clair au lieu de produire un rendu faux. Vérifier avec `copier --version`, puis `copier update` suffit.

- **Code de départ optionnel** (`starter_code`, défaut `false`) : rien n'est généré sans le demander. Pour
  l'activer : `copier update --data starter_code=true` (une techno doit être choisie). Le code est généré une
  seule fois, puis `copier update` ne le touche plus ; ne retire pas `starter_code_generated: true` de
  `.copier-answers.yml`. Un `Makefile` ou un `.gitignore` déjà présents sont conservés : ajoute
  `include starter.mk` au `Makefile` et `.env`, `.env.*`, `!.env.example` au `.gitignore` (`make check` refuse
  tant que `.env` n'est pas ignoré par git).

- **Deux nouvelles questions** : `back_tech` (`none`, `dotnet`, `go`, `python`) et `front_tech` (`none`, `react`,
  `expo`, `flutter`). Une seule techno par scope. `copier update --defaults` leur donne la valeur équivalente à ton
  ancien `tech_profile` : `fullstack-dotnet-react` devient `back_tech=dotnet` et `front_tech=react`.
- **`tech_profile` est déprécié, pas retiré.** Ta réponse reste dans `.copier-answers.yml` et continue de
  fonctionner. Ne la supprime pas à la main avant d'avoir vérifié que la question correspondant à ta techno (`back_tech` ou `front_tech`) y figure : une question non posée pour ton profil de scopes n'est pas stockée, et `tech_profile` reste alors sa seule source.
  Retrait prévu dans une version majeure ultérieure.
- **Règles tech réorganisées.** `tech-dotnet.md` et `tech-react.md` gardent leurs règles et suivent
  désormais le même socle que les nouveaux presets, avec des sections ajoutées (réutilisabilité,
  maintenabilité, performance, sécurité côté React). Si tu avais modifié ces fichiers, `copier update
  --conflict=rej` laisse un `.rej` à fusionner.
- **Nouveau fichier `.ai/rules/stack-auth.md`** dès qu'une techno est choisie : le protocole
  d'authentification commun au back et au front. Il fixe des règles, il ne génère pas de code. S'il
  contredit un choix déjà fait dans ton projet, inscris l'écart dans une fiche feature (scope `security` s'il existe).
- **Expo reçoit les squelettes de design system** (`docs/design-system-registry.md`,
  `docs/atomic-design-map.md`), comme React.
- **Python rejoint `back_tech`** (`python`, API FastAPI) : choisir cette valeur ajoute
  `.ai/rules/tech-python.md`, sur le même socle que les autres presets, avec `.ai/rules/stack-auth.md`. Aucune
  réponse existante ne change : `copier update --defaults` garde la valeur actuelle (`none`, ou celle que `tech_profile` implique), sans `.rej`. Pour l'adopter,
  `copier update --data back_tech=python` (ou la réponse dans `.copier-answers.yml`). Règles seulement : le template ne
  génère pas encore de code Python.
- **Flutter rejoint `front_tech`** (`flutter`, application iOS et Android) : choisir cette valeur ajoute
  `.ai/rules/tech-flutter.md`, avec `.ai/rules/stack-auth.md` et les squelettes `docs/design-system-registry.md` et
  `docs/atomic-design-map.md`. Aucune réponse existante ne change : `copier update --defaults` garde la valeur
  actuelle (`none`, ou celle que `tech_profile` implique), sans `.rej`. Pour l'adopter,
  `copier update --data front_tech=flutter` (ou la réponse dans `.copier-answers.yml`). Règles seulement : le template
  ne génère pas encore de code Flutter.

## v1.26.x → v1.27.0 — fiches de référence des règles métier

Pas de nouvelle question Copier. Trois effets après `copier update` :

1. **Index des fiches reconstruit une fois** : `.ai/.feature-index.json` gagne la clé `mesh_digest`, empreinte du
   contenu des fiches (ajout compatible, `schema_version` inchangé). Un index d'une version antérieure n'a pas cette
   clé : le premier appel qui lit l'index (`features-search.sh`, `features-for-path.sh`, rappel de début de tour) le
   reconstruit, puis le réutilise tant que les fiches ne changent pas. Rien à faire, sinon accepter ce premier appel un
   peu plus lent. Un index recopié par un outil externe depuis une version plus ancienne est lui aussi reconstruit.
2. **`aic.sh knowledge publish --type business_rule` est refusé** : le hub de connaissances ne reçoit plus de
   nouvelle règle métier. Créer à la place une fiche `reference` dans le dépôt dont le code porte la règle (guide
   `.ai/workflows/business-knowledge.md`, « Créer la référence d'un projet »). Une règle déjà publiée dans le hub reste
   lisible et citable ; en campagne de reprise, `knowledge copies --check` la signale (code 3, motif
   `hub_rule_to_migrate`) et le cadrage s'arrête pour demander à l'utilisateur.
3. **Retrouver la référence d'une règle** : `bash .ai/scripts/features-search.sh --rules <mots>` ne cherche que
   les fiches `reference` et `contract`, et place devant les références applicables (`active`, `done`).

---

## v1.25.0 → v1.26.0 — revue proportionnée au niveau et fiches critiques

Pas de nouvelle question Copier. Deux effets après `copier update` :

1. **Fiches en `doc.level: full`** : tout delta qui touche leurs fichiers est désormais relu au niveau `risky`
   (raison `critical:<scope/id>`). Si une fiche n'est pas réellement critique, repasser son `doc.level` à
   `standard` ; sinon, assumer la revue `risky`. Retirer `full` dans le delta même ne baisse pas le niveau de ce delta.
2. **`doc.level` invalide ou en double** : `review-level.sh` rend une erreur (`fiche-niveau-invalide` ou
   `fiche-illisible`) qui bloque la livraison des fichiers de la fiche ; `check-feature-docs.sh` affiche
   « doc.level en double ». Corriger la valeur (`brief`, `standard` ou `full`, une seule fois sous `doc:`).

Le choix du modèle de revue selon le niveau est automatique pour `aic-review` ; `AI_CONTEXT_ADVERSE_LEVEL_MODELS=0`
rétablit le modèle par défaut de chaque CLI.

---

## v1.24.0 → v1.25.0 — règle prévue puis vérifiée, exactitude des références

**Aucune action requise.** Pas de nouvelle question Copier. Une référence sans `accuracy` reste valide pendant la
fenêtre de migration : `check-features.sh` signale son absence sans bloquer, pour les références `active` ou
`planned` seulement, et `knowledge check-links` ne contrôle l'exactitude que lorsqu'elle est déclarée. Une référence
`done` sans exactitude reste donc silencieuse : la migration ci-dessous la couvre aussi.

Recommandé, pour profiter du contrôle de l'exactitude :

1. Lancer `bash .ai/scripts/aic.sh migrate reference-accuracy` (lecture seule) pour voir la valeur proposée pour
   chaque référence.
2. Appliquer avec `bash .ai/scripts/aic.sh migrate reference-accuracy --apply`. La migration n'écrase jamais une
   valeur déclarée et ne pose jamais `aligned` : seul le propriétaire de la règle déclare que les livrables sont
   alignés.
3. Trancher à la main les fiches signalées « à décider » (aucun état lisible, ou valeur refusée pour leur statut).

Pour déclarer une règle décidée mais pas encore codée : `status: planned`, `accuracy: to_propagate` et une trace de
validation sous `<id>/review/` (`.ai/workflows/business-knowledge.md`, « Cycle de vie et exactitude d'une
référence »). Tant qu'elle reste `planned`, un livrable qui l'applique ne peut pas être clos.

---

## v1.23.0 → v1.24.0 — référence non relue et rapports scellés

**Action requise pour toute référence déjà signée** (`règle relue par`) ou relue en croisé. Pas de nouvelle question
Copier. Après `copier update`, `knowledge check-links --gate --reviews` bloque la livraison tant qu'une signature ne
cite pas un rapport au nouveau format.

Pour chaque référence concernée :

1. Lancer `bash .ai/scripts/aic.sh knowledge fingerprint <chemin de la fiche>` : il imprime `reference_sha256:` et
   `revision:`.
2. Écrire (ou compléter) le rapport sous `<id>/review/` : en-tête `reviewer`, `verdict` (go ou go avec réserves),
   `revision` égale à la ligne « Révision du code lue » de la fiche, `production: identique` ou `différente` (dans ce
   cas `production_incoherence:` nomme une incohérence ouverte de la fiche) et `reference_sha256` ; dans le corps,
   une section `## Éléments vérifiés` qui cite au moins une source `fichier:ligne`.
3. Vérifier que la ligne d'extraction la plus récente nomme un extracteur d'un autre fournisseur que le relecteur.
4. Relancer `bash .ai/scripts/aic.sh knowledge check-links --reviews` jusqu'à zéro problème.

Toute modification ultérieure du corps de la règle change l'empreinte : le rapport doit alors être refait.

Pour garder le contrôle informatif le temps de la reprise : `knowledge.reviews_strict: false` dans
`.ai/config.yml`. Les projets sans référence signée n'ont rien à faire.

Publier sans signature métier reste possible : bandeau « non relue », section `## Incohérences ouvertes` et ligne
« relecture croisée par » qui cite un rapport scellé (`.ai/workflows/business-knowledge.md`, « Référence non relue et
incohérences ouvertes »).

---

## v1.22.0 → v1.23.0 — copies des règles métier

Aucune action requise ; `copier update` suffit (pas de nouvelle question Copier). Sans signature déclarée, `knowledge
copies` n'a rien à chercher et `check-links --gate --copies` (nouvelle ligne de la gate) ne signale que les liens,
comme avant, y compris quand un dépôt voisin indiqué est illisible.

Pour reprendre les copies d'une règle, famille par famille :

1. Déclarer sur la référence `copy_terms` (termes qui trahissent une copie) et `copy_values` (seuils, durées, dates
   que toute copie fidèle écrit), une valeur par ligne.
2. Suivre « Campagne de reprise d'une famille » dans `.ai/workflows/business-knowledge.md` : inventaire
   (`knowledge copies`), classement passage par passage, contrôle `--check`, renvoi et lien après un code 0
   seulement, divergences au fichier de pilotage.
3. Clore avec `knowledge check-links --copies` ; une fiche repérée à tort se déclare dans
   `external_refs.knowledge_not_copy`.

Brancher une routine existante (documentation planifiée, reprise de masse) sur la campagne : lui faire lancer
l'inventaire et le contrôle, jamais une écriture sans code 0 ; un humain relit son delta avant tout commit. Pour
rendre les copies restantes bloquantes en gate : `knowledge.copies_strict: true` dans `.ai/config.yml`.

Limite : les références d'un dépôt voisin non indiqué ou illisible sur le poste ne sont pas lues, leurs copies ne sont
donc pas contrôlées, même en mode bloquant.

Famille sans référence dans le projet : la créer d'abord, en suivant « Créer la référence d'un projet » du même guide
(extraction du code ou rapatriement), jusqu'à une référence vérifiée contre le code et signée par le métier.

---

## v1.21.0 → v1.22.0 — livraison par gravité

Aucune action requise ; `copier update` suffit (pas de nouvelle question Copier, pas de rattrapage à lancer). Seule
l'option de chantier autonome d'`aic-dev` change (`AI_CONTEXT_DEV_UNATTENDED=1`, éteinte par défaut) : un lot est livré
quand aucun constat bloquant ni majeur ne reste dans les revues exigées, et les mineurs sont listés avant fusion.
`aic.sh dev round` prend `--review=<type>,<empreinte>,<bloquants>,<majeurs>,<mineurs>` et refuse l'ancien `--open=<n>`.
Un chantier en cours se poursuit : ses anciennes lignes de rondes sont relues comme des constats bloquants et majeurs.

---

## v1.20.0 → v1.21.0 — liens entre fiches et règles métier

Aucune action obligatoire ; `copier update` suffit (pas de nouvelle question Copier, aucune fiche à modifier). Les
fiches sans lien restent valides et se retrouvent comme avant. Contrôle facultatif après la mise à jour :
`bash .ai/scripts/aic.sh knowledge check-links` ne doit rien signaler sur un projet sans lien. Reprise facultative,
famille par famille, des règles métier recopiées dans des fiches : suivre `.ai/workflows/business-knowledge.md`
(`external_refs.knowledge_applies` et `knowledge_proposes`).

Deux points de comportement : la recherche du hub retrouve désormais une entrée quand tous les termes y figurent
(avant : la phrase entière), ce qui ne retire aucun ancien résultat mais peut en ajouter ; les liens `feature://`
doivent être écrits en minuscules.

Reprise des fiches existantes : aucune campagne à lancer. Les agents reprennent les fiches au fil des passages
(création, mise à jour, audit) : une copie identique à sa référence devient un renvoi et un lien ; une copie qui
diverge n'est jamais tranchée par l'agent et part dans un fichier de pilotage
(`.docs/pilots/<AAAA-MM-JJ>-reprise-<famille>.md`, gabarit `.docs/pilots/0000-template-reprise.md`) avec la
question métier à trancher.

Consignes locales à vérifier dans chaque projet après la mise à jour. Le guide prime seulement sur une consigne locale de niveau inférieur (prompt de routine, gabarit, procédure du projet) qui demande de résumer, recopier ou reformuler une règle ; il ne remplace jamais une instruction de l'utilisateur :

- un prompt de routine automatique (documentation planifiée, reprise de masse) qui demande de « résumer la
  règle » ou de « recopier les conditions » d'une autre fiche : le remplacer par « citer la référence et poser
  `knowledge_applies` » ;
- un gabarit ou une procédure locale (`.ai/project/**`) qui impose une section « Règles métier » remplie par
  recopie ;

À compléter, sans relever de cette priorité : une instruction de revue locale qui ne relève pas encore une règle
recopiée ou changée sans `knowledge_proposes` peut reprendre les constats de revue du guide.

Facultatif : si des fiches citent une référence d'un autre dépôt (`feature://<dépôt>/<scope>/<id>`), chaque poste
déclare ses chemins dans `.ai/neighbors.local` (une ligne `nom=chemin`, fichier ignoré par Git) ou dans la variable
`AI_CONTEXT_NEIGHBOR_REPOS` (`nom=chemin;nom=chemin`), pour que `check-links` et `impacts` les vérifient.
`knowledge.links_strict: true`, dans la configuration partagée, rend `check-links --gate` bloquant dans la gate de
livraison : un lien non vérifiable (dépôt sans chemin ou illisible sur le poste) bloque alors, intégration continue
comprise. En TFVC, exclure `.ai/neighbors.local` du contrôle de source. Sans mode strict, rien ne bloque.
Contrôles après la mise à jour : `bash .ai/scripts/aic.sh knowledge check-links`
puis `bash .ai/scripts/check-features.sh --no-write` (un lien de forme invalide y est signalé, sans bloquer).

---

## v1.19.0 → v1.20.0 — chantier autonome complet

Aucune action requise ; `copier update` suffit (pas de nouvelle question Copier, pas de rattrapage à lancer).
L'option de chantier autonome d'`aic-dev` reste éteinte par défaut. Allumée (`AI_CONTEXT_DEV_UNATTENDED=1`), elle
gagne `aic.sh dev report`, `dev finish` et `dev relaunch` : le compte rendu de chantier donne à l'opérateur un geste
précis par action. La clé `delivery.pr_update_cmd` est facultative : sans elle, `dev finish` ne met pas à jour la
description de la PR de suivi.

---

## v1.18.0 → v1.19.0 — rappel dédupliqué par défaut, fin de tâche allégée, chantier autonome

Aucune action requise ; `copier update` suffit (pas de nouvelle question Copier, pas de rattrapage à lancer). Après la
mise à jour, le rappel injecté à chaque message devient court :
le texte complet part au premier message d'une session, puis une ligne de rappel, et le texte complet revient tous les
10 messages (`context.reminder_full_every`) ou dès qu'il change. Cela vaut pour Claude et pour Codex. Le hook écrit un
petit état par session sous `.ai/.session-injected-docs/` (déjà ignoré par git). Pour garder le texte complet à chaque
message : `context.reminder_session_dedup: false` dans `.ai/config.yml`, ou `AI_CONTEXT_REMINDER_SESSION_DEDUP=0`.

Autres effets, sans réglage à faire : le contrat de restitution demande une mise en forme visuelle (titres courts,
tableaux, blocs de code) ; « Modification vérifiée » ne lance plus la suite complète de tests, réservée à « Prêt à
livrer » ; la non-régression réutilise un résultat déjà obtenu pour un delta identique. L'option de chantier autonome
d'`aic-dev` est éteinte par défaut (`AI_CONTEXT_DEV_UNATTENDED=1` l'allume) ; seulement si on l'allume, yq v4 et la clé
`delivery.pr_draft` sont requis.

---

## v1.17.0 → v1.18.0 — reviewer Claude allégé, garde-fou de taille de session

Aucune action requise ; `copier update` suffit. Le hook de rappel ajoute une ligne d'alerte quand le contexte d'une
session dépasse 250 000 jetons (`context.session_warn_tokens`, 0 pour désactiver). La dédup du rappel par message est
désactivée par défaut ; l'activer avec `context.reminder_session_dedup: true` dans `.ai/config.yml`.

---

## v1.16.0 → v1.17.0 — hooks, revue de vérification, chantiers en plusieurs lots

Aucune action requise ; `copier update` suffit. Après la mise à jour, une fiche modifiée ne fait plus dépasser leur
délai aux hooks `features-for-path.sh` et `pre-turn-reminder.sh` : l'index des fiches est reconstruit en arrière-plan,
et le hook peut annoncer une fois « index en cours de construction ». Cette reconstruction en arrière-plan a besoin de
`setsid` ou de `perl` (présents sur macOS et Linux) ; sans eux, les hooks servent l'ancien index, à reconstruire à la
main avec `bash .ai/scripts/build-feature-index.sh --write`. Le fichier `.ai/.gitignore` ignore désormais aussi les
temporaires `.feature-index.json*`.

## v1.15.0 → v1.16.0 — garde-fou du modèle des sous-agents (Claude Code)

Aucune action requise. Dans les projets où Claude est sélectionné, `copier update` ajoute le script
`.ai/scripts/agent-model-guard.sh` et une entrée `PreToolUse` à matcher `Agent` dans `.claude/settings.json`. Après la
mise à jour, quand Claude Code délègue une tâche avec l'outil `Agent` sans préciser `model`, l'appel est refusé avec un
message qui demande de le relancer avec un modèle explicite (sonnet par défaut, opus sur une raison nommée). Un fork et
un appel qui précise `model` ne sont pas concernés. Si `jq` est absent, le garde-fou laisse tout passer.

Si ton `.claude/settings.json` est personnalisé, `copier update` peut signaler un conflit sur le bloc `PreToolUse` :
conserve tes entrées et ajoute celle du garde-fou (matcher `Agent`, commande `bash .ai/scripts/agent-model-guard.sh`,
timeout 5).

Pour désactiver le garde-fou sans toucher à la configuration : `export AIC_AGENT_MODEL_GUARD=off` (ou `0`, `false`,
`no`) dans l'environnement qui lance Claude Code. Codex n'a pas d'équivalent de ce hook.

---

## v1.14.0 → v1.15.0 — fin de tâche en trois états et sources des réponses

Aucune action requise pour les dépôts qui n'utilisent pas `knowledge.sh` (les autres : voir « Action conditionnelle »
ci-dessous). Les agents distinguent désormais **Lecture terminée** (aucune modification durable du dépôt : pas de
contrôles de livraison), **Modification vérifiée** (validation complète, comme avant) et **Prêt à livrer**. Deux
avertissements apparaissent, sans jamais bloquer :

- au commit, `AIC_REVIEW_WARNING:` si aucune preuve de revue valide ne couvre le changement indexé ;
- sur chaque PR d'un dépôt git avec CI, une annotation si la preuve de revue de la PR manque ou est périmée.

L'avertissement au commit exige des hooks Git générés et activés (`git config core.hooksPath .githooks`) ; le
workflow exige un dépôt git avec CI active (`enable_ci_guard` ou `adoption_mode: strict`). Le mode `lite`, qui ne
génère ni hooks ni workflows, ne reçoit aucun des deux avertissements ; les dépôts TFVC ne reçoivent pas le
workflow. Rendre cette vérification bloquante (protection de branche, vérification exigée) reste une décision de
l'équipe ; le modèle ne l'active pas.

Les réponses des agents fondées sur le projet portent aussi une ligne « Sources : » (fiches, code, commandes
réellement utilisés), en fin de réponse ou juste avant une ligne finale imposée par un format (par exemple `VERDICT:`
d'une revue). C'est une consigne de rédaction : rien n'est bloqué si elle manque.

### Action conditionnelle — publication de connaissances (`knowledge.sh`)

Seuls les dépôts qui publient ou réutilisent des connaissances avec `.ai/scripts/knowledge.sh` sont concernés. La
publication est désormais confinée au hub :

- **Liens symboliques refusés** pour le dossier `knowledge/` du hub, les dossiers et fichiers de destination et
  `index.json`. Pour les repérer depuis la racine du hub : `find knowledge -type l` (et vérifier `index.json`).
  Remplacer chaque lien par un vrai dossier ou fichier situé dans la racine du hub ; ne pas contourner le contrôle.
- **Identifiants en kebab-case exigés** (minuscules, chiffres et tirets) : renommer une connaissance dont
  l'identifiant ne respecte pas ce format avant de la republier.
- **Connaissance retirée** : la recherche ne la propose plus, et `link` comme `import` échouent avec un code non nul.
  Une automatisation qui réutilise une connaissance retirée doit pointer vers sa remplaçante. Les copies déjà
  importées chez les consommateurs ne sont ni supprimées ni modifiées, et `freshness` affiche toujours son statut.

## v1.13.0 → v1.14.0 — la documentation seule ne fait plus avancer une fiche

Aucune action requise. Après la mise à jour, modifier un fichier sous
`docs_root` (par exemple `docs/reference/…` ou `.docs/reference/…`) ne fait plus
passer une fiche de `spec` à `implement`, ni au commit ni en fin de tour. Les
fichiers du dossier des fiches (`<docs_root>/features/**` : fiches, worklogs,
checkpoints, annexes) sont ignorés quel que soit `docs_root` ; avant, seul
`.docs/features/**` l'était. Si un document sous `docs_root` est le vrai
livrable d'une fiche dans ton dépôt, rétablis l'ancien comportement dans
`.ai/config.yml` :

```yaml
progress:
  auto_transitions:
    docs_count_as_edit: true
```

Contournement pour une version antérieure : `AI_CONTEXT_AUTO_PROGRESS_FILTER_EXT=".md" git commit …`.

## v1.12.1 → v1.13.0 — anciennes clés de débat refusées par aic-dev

**Action requise** si ton `.ai/project/config.yml` ne pose que
`debate.codex_args` et/ou `debate.claude_args` : ces arguments opaques ne
qualifient aucun modèle pour la revue adverse, étape obligatoire de tout run.
`aic-dev-probe.sh` refuse désormais ces niveaux en code 40 dès la précondition
(avant, la précondition passait et le run s'arrêtait en cas D après
l'implémentation), et `aic.sh dev` propose `en session` en nommant les tables
manquantes. Ajoute, pour chaque niveau, une liste `agent|modèle|effort` avec des
modèles acceptés par ton compte :

```yaml
debate:
  review_trivial:
    - codex|<modèle>|low
  review_standard:
    - codex|<modèle>|medium
  review_risky:
    - codex|<modèle>|high
```

Les anciennes clés peuvent rester : le cockpit les reçoit toujours pour un
fournisseur sans modèle qualifié. `aic-dev-debate-loop.sh` refuse toute valeur
`legacy` (code 2) et `adverse-review.sh`, appelé avec `--model`, refuse de
replier vers l'auteur sans `--author-model` (`reason=modele-auteur-absent`) ;
l'appel historique sans `--model` est inchangé. Les preuves de revue adverse
portent deux champs de plus, `model:` et `effort:`.

## v1.12.0 → v1.12.1 — aic-dev sans cockpit

`debate.cockpit_path` devient optionnel pour tous les niveaux de revue. Aucune
migration de configuration n'est requise : si le cockpit est absent ou si
`bin/ai-debate` est introuvable, `aic-dev` sonde directement les candidats
`agent|modèle|effort` avec leur CLI. Une revue `risky` passe alors par
`adverse-review.sh` : croisée si l'autre fournisseur répond, sinon par le même
fournisseur dans un contexte neuf avec la mention « revue non croisée ».

Les projets qui configurent un cockpit compatible gardent le débat AI Debate
pour `risky` quand Claude et Codex répondent. Sans cockpit, les listes
`debate.review_<niveau>` ou leurs valeurs par défaut pilotent l'appel direct.
Les anciennes clés `debate.codex_args` et `debate.claude_args` seules ne
suffisent plus à aic-dev : voir la section précédente.

## v1.11.0 → v1.12.0 — aic-dev à un agent

Le développement autonome ne dépend plus de deux fournisseurs. Ajouter, si
besoin, des listes `debate.review_trivial`, `debate.review_standard` et
`debate.review_risky` au format `agent|modèle|effort` ; un utilisateur mono-
fournisseur ne garde que ses lignes. Une seule réponse suffit. Les anciennes
clés `debate.codex_args` / `debate.claude_args` sans liste ne sont plus
acceptées par aic-dev (voir la première section). `--degraded-review=allow` n'est plus nécessaire et n'est pas
accepté : retirer cette option des wrappers locaux. Le repli à un seul agent
est désormais le comportement normal, signalé « revue non croisée ».

## Prérequis

- `jq` installé (obligatoire). `yq` v4 recommandé.
  - macOS : `brew install jq yq`
  - Linux : `apt install jq` + `yq` depuis https://github.com/mikefarah/yq
- `copier` installé : `pip install --user copier`
- Une branche dédiée : `git checkout -b chore/adopt-ai-context`

---

## v1.10.0 → v1.11.0 (fraîcheur des fichiers partagés, aic-dev allégé)

Aucune migration de données. Un `copier update` met à jour `_lib.sh`, le contrôle
de fraîcheur, le contrôle des messages de commit, les workflows d'`aic-ship`, le
workflow d'`aic-dev` et son annexe, et ajoute trois scripts `aic-dev-*.sh`.

- `freshness.shared_exact_policy` vaut `primary` par défaut : pour des fiches
  propriétaires exactes ou dossiers ex æquo au rang le plus précis, une seule
  trace documentaire suffit par fichier. Chaque fiche non tracée est signalée
  par un avertissement non bloquant, même en `--strict`, et par une ligne
  `CO-OWNER-UNTRACED: <fichier> <scope/id>`. Vérifier que le changement ne touche
  pas le comportement de ces fiches.
- Un dépôt client qui veut garder l'ancienne garantie pose `all` dans
  `.ai/project/config.yml` (prioritaire) ou `.ai/config.yml` : toutes les fiches
  ex æquo exactes ou dossiers doivent alors être tracées ; « une sur deux »
  bloque en `--strict`. Une valeur déclarée mais illisible, y compris vide,
  provoque une erreur explicite, jamais un défaut silencieux.
- Le propriétaire unique reste obligatoire, même par glob. Les globs multiples
  strictement ex æquo et le contrôle historique par dates restent inchangés.
- La livraison et la description de PR reprennent les lignes sous
  « Fiches co-propriétaires non tracées, à confirmer » ; sans avertissement,
  aucune rubrique ni mention vide n'est ajoutée.

```yaml
freshness:
  shared_exact_policy: all
```

- Nouvelle clé optionnelle `delivery.required_commit_trailers` (liste de préfixes
  exigés en début de ligne du message de commit) ; absente, rien ne change.

---

## v1.9.1 → v1.10.0 (aic-dev : ronde de correction, préconditions, suite parallèle)

Aucune migration de données. Un `copier update` met à jour `_lib.sh`, `aic.sh`,
`check-baseline-regression.sh`, `.ai/workflows/dev.md` et le workflow d'`aic-ship`.

Changements de comportement à connaître :

- Nouvelle clé `debate.max_iterations` (défaut 8, au moins 5) dans `.ai/config.yml`. Une valeur illisible
  est une erreur, jamais le défaut : `aic.sh dev` fait alors proposer la session. La ronde de correction
  d'`aic-dev` redépose les sorties de gate dans la même discussion AI Debate (`add-context`) ; plafond
  atteint, cas D « budget de tours épuisé ».
- `debate.grid_version` vaut 3 par défaut. Un cockpit AI Debate sans `grids/v3.md` fait proposer la
  session ; la ronde de correction exige en plus `--max-iterations` et `add-context`. Mettre `ai_debate`
  à jour, ou fixer `debate.grid_version` à l'ancienne valeur dans `.ai/config.yml`.
- Sur un dépôt qui contient du code, `quality.full_test_cmd` absent fait proposer la session de
  `aic-dev` (« commande de suite complète absente ») ; un dépôt documentaire garde son comportement.
  Les lignes `BASELINE: skipped` portent `code=present|absent|unknown`.

---

## v1.9 → v1.9.1 (empreinte en mode « fiches hors VCS »)

Aucune migration. Un `copier update` met à jour `delta-fingerprint.sh` et `check-baseline-regression.sh`.
En mode « fiches hors VCS », `review-level.sh` et l'empreinte de revue fonctionnent à nouveau, et
`check-baseline-regression.sh --reuse` rejoue toujours la suite (les fiches sont hors empreinte). Un
`docs_root` écrit sous une forme non canonique (`./docs`, `.docs/`, chemin contenant `:`) **et** ignoré
reste en erreur explicite : l'écrire sous forme relative canonique (`.docs`, `docs`).

---

## v1.8 → v1.9 (revue proportionnée au risque)

Aucune migration de données. Un `copier update` suffit ; il ajoute `.baseline-results` à
`.ai/.gitignore` (si vous personnalisez ce fichier, ajoutez la ligne, sinon `--reuse` n'écrit rien).

Changements de comportement à connaître :

- Une preuve de revue porte désormais un niveau (`level:`). Les preuves déposées en v1.8 sans ce champ
  valent `trivial` : elles restent valables pour un changement de documentation, mais sont refusées
  (`insufficient`) pour un changement `standard` ou `risky` — relancer `aic-review`.
- Une relecture en session (`source: session`) ne vaut plus que pour un changement `trivial`.
- Une fiche qui écrit `doc.requires` en ligne (`requires: {…}`) rend le niveau de revue illisible
  (`REVIEW_LEVEL: error`) : la réécrire en bloc.

Optionnel, dans `.ai/project/config.yml` : `review.risky_paths` (globs), `review.trivial_max_lines`
(défaut 40), `review.min_level` ; pour `aic-dev`, `debate.timeout_seconds` et `debate.grid_version`
(la grille 2 exige un cockpit AI Debate qui la fournit).

---

## v1.7 → v1.8 (aic-dev et plancher qualité commun)

Aucune migration de données. Un `copier update` suffit ; les fichiers upstream-managed modifiés
(`aic-ship`, `feature-done`, `quality-gate`, `QUALITY_GATE`, `initiative-contract`, reminder,
`adverse-review.sh`, `_lib.sh`) arrivent par la mise à jour — à relire en cas de `.rej` si vous les
aviez personnalisés.

Changement de comportement à connaître : **`aic-ship` rend `NO-GO` sans preuve de revue** déposée
dans `<docs_root>/features/<scope>/<id>/review/` et rattachée à l'empreinte du delta courant. La
preuve vient d'`aic-review` (`adverse-review.sh --out=…`) ou d'un run `aic-dev` ; une revue faite
en session se dépose à la main avec le même en-tête.

Optionnel, dans `.ai/project/config.yml` :

- `quality.full_test_cmd: '<commande>'` (entre apostrophes ; la commande doit restaurer ses
  dépendances) pour activer la non-régression base/branche ; sans elle, le contrôle est `skipped`.
- Pour le développement autonome : `debate.cockpit_path` (chemin absolu d'un cockpit AI Debate au
  contrat 1), au besoin `debate.codex_args` / `debate.claude_args` (par exemple un modèle accepté par
  le compte), `debate.max_turns`, et `delivery.pr_create_cmd` (commande d'ouverture de PR, reçoit
  `AIC_PR_BRANCH`, `AIC_PR_BASE`, `AIC_PR_TITLE`, `AIC_PR_BODY_FILE`). Sans cockpit, `aic-dev`
  propose l'exécution en session.

---

## v1.6 → v1.7 (mode « fiches hors VCS »)

Aucune migration. La v1.7 ajoute une clé **opt-in** `features.vcs_tracked`
(défaut `true`) : absente ou à `true`, tout se comporte exactement comme en
v1.6. Un `copier update` suffit.

La clé n'intéresse que les dépôts où ai_context est installé **sans être
versionné** (outillage exclu via `.git/info/exclude`). Procédure d'activation :
`docs/getting-started.md`, section « Installer ai_context dans un dépôt externe
sans l'exposer ».

---

## v0.14 → v1.0 (gel du contrat public)

v1.0 gèle le contrat public (surface CLI, schéma fiche, questions Copier, index
JSON, clés de config, modèle de shims, matrice de capacités). Rien n'exige d'action
avant `copier update` **sauf** si ton `.copier-answers.yml` contient `gemini`
(cas 1) ou si une fiche n'a pas de champ `type` (cas 2).

### 1. `agents: gemini` — déprécié, aucune action requise

`gemini` reste une valeur **acceptée** mais ne génère plus aucun artefact. Après
`copier update` :

- ta réponse `agents` est **conservée telle quelle** (les autres agents ne sont pas
  perdus) ;
- un `GEMINI.md` pré-v1.0 est **supprimé** par l'update, ce qui est l'effet voulu ;
- `check-shims` ne réclame plus ce shim.

Tu peux retirer `gemini` de ta réponse quand tu veux (`copier update` interactif, ou
édition de `.copier-answers.yml`) — ce n'est pas urgent : la valeur sera retirée des
choix dans une version majeure ultérieure.

> Pourquoi la valeur n'a pas été retirée dès v1.0 : vérifié empiriquement que Copier,
> face à une réponse stockée hors `choices`, jette la réponse **entière** et applique
> le défaut. Un projet en `agents: [cursor, gemini]` se retrouvait alors en
> `[claude, codex]` — perte silencieuse de `cursor` et ajout non demandé de `claude`.
> La dépréciation évite ce piège.

### 2. Champ `type` désormais requis dans les fiches

`type` (`feature | contract | workflow | reference`) était optionnel avec warning
depuis v0.14 ; il devient **requis** en v1.0 et `check-features` échoue s'il manque.
Backfill outillé, idempotent :

```bash
bash .ai/scripts/aic.sh migrate okf-type            # dry-run : liste les fiches
bash .ai/scripts/aic.sh migrate okf-type --apply    # applique
```

Le message d'erreur de `check-features` rappelle cette commande.

### 3. Commandes CLI dépréciées (fonctionnent encore)

- `aic frame-bootstrap` / `aic frame-context` → utiliser `aic frame` (ce sont des
  alias stricts).
- `aic knowledge` → l'initiative knowledge est arrêtée (`decision_state: cut`, faute
  de signal d'adoption). Le code reste fonctionnel et livré ; il sort simplement de
  la surface recommandée.

Retrait possible dans une version majeure ultérieure. `bash .ai/scripts/aic.sh --help` classe désormais chaque
route en `stable` / `stable-maintenance` / `deprecated` / `interne`.

### 4. Clés `.ai/config.yml` : deux placeholders devenus réels

`context.show_statuses` et `context.default_focus` étaient scaffoldées sans être
lues. Elles sont maintenant **effectivement consommées** par le reminder. Si tu les
avais modifiées en pensant qu'elles agissaient, elles agissent désormais — vérifie
que leur valeur correspond bien à ce que tu veux. Précédence inchangée côté env :
`AI_CONTEXT_SHOW_ALL_STATUS` / `AI_CONTEXT_FOCUS` gardent la priorité sur la config.

### 5. Workspace TFVC : `copier update` demande un détour

`copier update` refuse un projet non git-tracké. Procédure supportée (copie Git
jetable hors du workspace, puis application contrôlée) : voir
`docs/upgrading.md` § « Mettre à jour un workspace TFVC ».

---

## Shims Copilot / Cursor — élagage AGENTS.md natif

Copilot (coding agent et Code Review) et Cursor lisent `AGENTS.md` nativement
(registre `.ai/native-context-support.tsv`, statut `confirmed` avec preuve
officielle). Pour Code Review, GitHub l'a annoncé disponible généralement le
2026-06-18 ([GitHub Changelog](https://github.blog/changelog/2026-06-18-copilot-code-review-agents-md-support-and-ui-improvements/)).
Conséquences au prochain `copier update` (comportement vérifié — `copier update`
ne supprime JAMAIS un chemin passé en `_exclude`, seules les suppressions de
fichiers du template se propagent) :

- `.github/copilot-instructions.md` **n'est plus géré par le template** (défaut
  `enable_copilot_shim=false`) mais l'update **ne le supprime pas** : le fichier
  existant reste en place, non géré, et divergera d'`AGENTS.md`. Deux options :
  le supprimer toi-même (`git rm .github/copilot-instructions.md` — le coding
  agent lit AGENTS.md), ou le garder géré avec `enable_copilot_shim=true`
  comme canal de consignes spécifiques à Copilot, en complément des règles
  communes lues dans `AGENTS.md`.
- `.cursor/rules/protocol-reminder.mdc` : supprimé par l'update **seulement si
  ton profil a un scope back/front** (`.cursor` reste géré). En profil sans
  back/front, `.cursor` entier sort de la gestion du template : supprime
  manuellement `rm -r .cursor` (ou au minimum protocol-reminder.mdc, règle
  `alwaysApply` périmée qui dupliquait les hard rules). Si tu avais personnalisé
  ce fichier, déplace tes règles vers `.cursor/rules/` project-owned ou
  `.ai/project/`.
- `CLAUDE.md` et `GEMINI.md` sont **inchangés** : la lecture native n'est pas
  confirmée pour ces agents (`claude` reste `pending` au registre).

Rollback : `git revert` du commit d'update, ou regénérer avec
`enable_copilot_shim=true`.

---

## Profil strict OKF — champ `type`

Les fiches feature deviennent des concepts Open Knowledge Format valides : un champ `type` (`feature | contract | workflow | reference`) est ajouté au frontmatter.

- **Introduction** : `type` optionnel ; `check-features.sh` avertit sans casser la CI si une fiche n'en a pas.
- **Enforce (version ultérieure)** : `type` requis ; `check-features.sh` échoue si absent.

Backfill non destructif et idempotent (bash pur, identique sous Claude et Codex) :

```bash
bash .ai/scripts/aic.sh migrate okf-type            # dry-run
bash .ai/scripts/aic.sh migrate okf-type --apply    # ajoute type: feature là où il manque
```

Rollback : `git revert` du commit de backfill (les fiches t'appartiennent).

---

## Profil OKF — index Markdown progressifs du feature mesh

Les index de navigation sont dérivés des fiches project-owned : Copier livre le
générateur et le check, mais ne crée ni ne modifie automatiquement
`<docs_root>/features/index.md` ou les `<scope>/index.md` pendant l'update.

Après `copier update`, prévisualiser puis appliquer :

```bash
bash .ai/scripts/aic.sh migrate okf-indexes
bash .ai/scripts/aic.sh migrate okf-indexes --apply
```

La commande est déterministe et idempotente. Elle refuse d'écraser un `index.md`
manuel sans marqueur `generated by ai_context`. Pendant la version d'introduction,
`check-features.sh` avertit si les index sont absents ou périmés sans casser la CI.
Le futur enforcement utilise le même contrôle en mode strict :

```bash
bash .ai/scripts/check-feature-indexes.sh --strict
```

Committe les index générés pour rendre la navigation disponible sur GitHub et aux
agents sans exécuter le runtime. Rollback : `git revert` du commit de génération ;
la mise à jour Copier reste indépendante.

---

## Capacités techniques — reprise après `copier update` (v1.6+)

v1.6.0 ajoute le registre des capacités techniques. **Aucune action n'est requise
pour que ton projet continue de fonctionner**, et c'est le point important de cette
section : l'adoption est volontaire, capacité par capacité.

### Ce que l'update apporte, et ce qu'il ne fait pas

Arrivent avec `copier update` : `.ai/rules/utility-reuse.md`,
`.ai/scripts/check-utility-capabilities.sh`, une section « Capacités techniques »
dans `.ai/index.md`, des rappels dans `.ai/workflows/dev-plan.md`,
`.ai/review/common.md` et `.ai/quality/QUALITY_GATE.md`, la propriété
`capabilities` dans `.ai/schema/feature.schema.json`, et une ligne commentée dans
`FEATURE_TEMPLATE.md`.

N'arrivent **pas** : `.ai/project/utility-roots.json` et `.ai/project/index.md`.
Le template ne les livre pas et `_skip_if_exists` protège `.ai/project/**`. Tant
qu'aucune fiche ne déclare `capabilities`, `check-utility-capabilities.sh` affiche
`no declared capabilities (legacy adoption pending)` et rend 0. Ta CI et tes hooks
ne changent pas de verdict.

Ton cache `.ai/.feature-index.json` d'avant l'update reste lisible : la clé
`capabilities` y est absente, et les scripts la traitent comme une liste vide. Le
prochain `check-features.sh` le régénère de toute façon.

Seul point de friction possible : si tu as modifié `check-features.sh`,
`build-feature-index.sh` ou `features-search.sh` en local, `copier update
--conflict=rej` produira des `.rej` sur ces trois fichiers. Ils portent chacun un
ajout réellement additif — relis le `.rej` plutôt que de l'écraser.

### Adopter, quand tu le décides

1. **Nommer les environnements.** Un environnement est un ensemble qui peut
   partager une dépendance sans cycle ni incompatibilité d'exécution, et il a
   **une** racine. Une famille `Common.*` sous `Common Libraries` pour .NET ; un
   `lib/` partagé pour un front navigateur. Ne pas créer un environnement par
   feature : c'est l'échappatoire que la règle ferme.

2. **Créer `.ai/project/utility-roots.json`.** Le format est volontairement
   minimal, et JSON plutôt que YAML parce que le contrôle le lit sous
   `require_cmd jq` : un fichier illisible fait échouer la gate au lieu de la
   rendre muette.

   ```json
   {"version":1,"roots":[{"environment":"dotnet","root":"Common Libraries"}]}
   ```

3. **Déclarer une capacité à la fois.** Sur une fiche `type: contract` :

   ```yaml
   type: contract
   capabilities: [dotnet/xlsx-export]
   keywords: [export Excel, classeur, xlsx]
   touches: [Common Libraries/Common.ExcelGenerator/ExcelGenerator.cs]
   ```

   Trois pièges qui font échouer la gate au premier essai, tous volontaires :
   les `touches` d'une capacité doivent **nommer des fichiers**, pas des globs
   (`src/**` est refusé — il masquerait qui possède quoi) ; ces fichiers doivent
   exister **sous la racine** déclarée ; et une fiche ne porte qu'**un seul**
   environnement. Tests, miroirs et consommateurs se relient par `touches_shared`
   ou `depends_on`, pas par `touches`.

4. **Vérifier** : `bash .ai/scripts/check-features.sh --no-write`.

5. **Relier les consommateurs** par `depends_on` vers la fiche de capacité, au
   fil des tâches qui les touchent. Pas de chantier de masse.

### Ce que l'adoption ne doit pas être

Ne déclare pas canonique un utilitaire historique dispersé pour faire passer le
contrôle, et ne déplace pas les copies existantes en masse. Elles restent une
dette documentée dans la fiche pertinente. Le registre protège les **nouvelles**
créations ; c'est là qu'il paie, et c'est la seule promesse qu'il tient.

Le contrôle est structurel : il ne détecte ni une copie non déclarée, ni deux
noms pour la même chose. La recherche documentée avant écriture et la revue du
delta restent les vraies garanties.

### Rollback

Retirer `capabilities` des fiches, ou supprimer `.ai/project/utility-roots.json` :
le contrôle redevient un no-op. Aucune donnée, aucune fiche et aucun index ne sont
migrés par cette version, donc rien n'est à défaire ailleurs.

---

## Cockpit de migrations post-Copier (v0.14+)

Depuis v0.14.0, `okf-type` et `okf-indexes` ci-dessus peuvent être orchestrées en un
seul passage au lieu d'être lancées une par une. Après `copier update`, préférer :

```bash
bash .ai/scripts/aic.sh migrate plan        # preview : inventorie sans rien écrire
bash .ai/scripts/aic.sh migrate all --apply # applique okf-type puis okf-indexes, dans l'ordre
```

Le préflight bloque avant toute écriture sur : fichiers `.rej` non résolus,
collisions d'index Markdown ; `.copier-answers.yml` absent produit une
remédiation (`aic.sh repair-copier-metadata`) au lieu d'échouer silencieusement.
Les commandes individuelles (`migrate okf-type`, `migrate okf-indexes`) restent
disponibles et équivalentes si tu préfères les lancer séparément.

La migration legacy `aic migrate` (normalisation frontmatter des anciens projets)
n'entre **jamais** implicitement dans `migrate all` — elle reste manuelle pour
éviter le churn `schema_version` sur les fiches déjà canoniques. `aic-onboard`
(overlay projet `.ai/project/**`) reste une étape humaine séparée, signalée mais
non déclenchée par le plan.

Rollback : `git revert` des commits générés par chaque étape (les fiches
t'appartiennent).

---

## Migration de surface `aic` (v0.13+)

La surface utilisateur canonique est désormais `aic` / `aic-*`. Les anciens
verbes publics ne sont pas conservés en aliases : corrige les scripts, docs
internes et habitudes d'équipe en une fois.

| Ancien chemin public | Nouveau chemin |
|---|---|
| `bash .ai/scripts/ai-context.sh first-run` | `bash .ai/scripts/aic.sh frame "<objectif>"` |
| `bash .ai/scripts/ai-context.sh mission "<objectif>"` | `bash .ai/scripts/aic.sh frame "<objectif>"` |
| `bash .ai/scripts/ai-context.sh brief <path>` | `bash .ai/scripts/aic.sh document-feature <path>` |
| `bash .ai/scripts/ai-context.sh document-delta` | `bash .ai/scripts/aic.sh document-feature` |
| `bash .ai/scripts/ai-context.sh ship-report` | `bash .ai/scripts/aic.sh ship` |
| `bash .ai/scripts/ai-context.sh status` | `bash .ai/scripts/aic.sh status` |
| `bash .ai/scripts/ai-context.sh review` | `bash .ai/scripts/aic.sh review` |

Les commandes de maintenance non duplicatives restent sous `aic.sh` :
`doctor`, `check`, `check-docs`, `coverage`, `shims`, `repair`,
`repair-copier-metadata`, `template-diff`, `product-status`,
`product-portfolio`, `product-review`.

---

## Étape 1 — Preview en dry-run

Scaffold dans un dossier temporaire pour voir ce que produit le template **sans toucher au projet**.

```bash
copier copy gh:qhuy/ai_context /tmp/ai-ctx-preview
diff -r /tmp/ai-ctx-preview . | less
```

Identifie les fichiers qui **existent déjà** chez toi (`CLAUDE.md`, `AGENTS.md`, `.docs/`, `.github/workflows/`). Ce sont les points de conflit à traiter en étape 2.

---

## Étape 2 — Scaffold en place

```bash
copier copy gh:qhuy/ai_context .
```

Copier demande pour chaque fichier existant : **skip / overwrite / merge**.

**Règle de décision** :

| Fichier | Action |
|---|---|
| `.ai/scripts/*` | **overwrite** (scripts = source template, pas de custom local) |
| `.ai/rules/<scope>.md` | **skip** si tu as du contenu métier ; sinon overwrite |
| `.ai/index.md`, `.ai/reminder.md` | **skip** si customisé ; sinon overwrite |
| `CLAUDE.md` / `AGENTS.md` | **merge** : garde tes instructions custom, ajoute le pointeur `.ai/index.md` du shim |
| `.claude/settings.json` | **merge** manuellement les hooks (voir étape 4) |
| `.githooks/*` | **overwrite** |
| `.github/workflows/ai-context-check.yml` | **skip** si tu as déjà une CI AI ; sinon overwrite |
| `.copier-answers.yml` | **overwrite** (nécessaire pour `copier update` futur) |

Vérifie immédiatement :
```bash
bash .ai/scripts/check-shims.sh
bash .ai/scripts/check-ai-references.sh
```

---

## Étape 3 — Bootstrap du feature mesh

Le template impose `{{ docs_root }}/features/<scope>/<id>.md` avec frontmatter. Sur projet mature, tu pars de zéro. Deux stratégies :

### 3a. Big bang (recommandé si < 200 fichiers source)

Une demi-journée, tu écris un stub par domaine fonctionnel. Vise 20-50 features — pas une par fichier.

Pour chaque feature, le stub minimal :
```markdown
---
id: auth-session
scope: back
title: Session JWT + refresh
status: active
depends_on: []
touches:
  - src/auth/**
  - src/middleware/auth.ts
---

## Contexte
(À remplir au fil des modifs.)
```

Puis :
```bash
bash .ai/scripts/build-feature-index.sh --write
bash .ai/scripts/check-features.sh --no-write   # valide scope + depends_on + touches sans réécrire le cache
```

`build-feature-index.sh --write` reste l'étape explicite de création du cache.
Les diagnostics et gates doivent préférer `--no-write` pour éviter les diffs ou
réécritures implicites dans les projets existants.

### 3b. Rolling (recommandé si projet legacy volumineux)

Tu ne documentes **que ce que tu touches maintenant**. Le reste reste orphelin.
- Nouvelle feature / modif → crée ou édite le `.md` correspondant.
- Laisse `check-feature-coverage.sh --warn` (défaut) tourner pour te lister les orphelins à couvrir plus tard.
- **Ne passe pas `--strict`** tant que la couverture n'est pas raisonnable (> 60-70%).

---

## Étape 4 — Activation progressive des hooks

**Ne pas tout activer en une fois.** Ordre recommandé (du moins intrusif au plus bloquant) :

### 4.1 — Git hooks commit-msg (1er jour)
```bash
git config core.hooksPath .githooks
chmod +x .githooks/*
```
Impact : **Conventional Commits** imposé. Message mal formé → commit rejeté. `feat:` sans feature touchée → rejeté aussi.

Laisse tourner une semaine pour que l'équipe s'habitue.

### 4.2 — Hook Claude `UserPromptSubmit` (contexte injecté)
Dans Claude Code, `/hooks` → activer `UserPromptSubmit` → `bash .ai/scripts/pre-turn-reminder.sh --format=json`.

**Zéro risque** : ajoute juste du contexte à chaque tour. Mesure le coût :
```bash
bash .ai/scripts/measure-context-size.sh
```
Si trop gros, active `AI_CONTEXT_SHOW_ALL_STATUS=0` (défaut) et passe les features stables en `status: done`. Pour un mesh >100 features, `AI_CONTEXT_FOCUS=<scope>` réduit l'inventaire au scope courant + voisins 1-hop (~5× moins de tokens).

### 4.3 — Hook Claude `PreToolUse` Write/Edit/MultiEdit
Même démarche : déjà configuré dans `.claude/settings.json.jinja`. Injecte les features pertinentes avant toute écriture.

### 4.4 — Hooks Claude `PostToolUse` + `Stop` (v0.7.1 — auto-worklog)
Activer **les deux ensemble** (l'un sans l'autre ne sert à rien) :
- `PostToolUse` Write/Edit/MultiEdit → `bash .ai/scripts/auto-worklog-log.sh` (log volatile par tour).
- `Stop` → `bash .ai/scripts/auto-worklog-flush.sh` (flush du log vers les worklogs + bump `progress.updated`).

Déjà déclarés dans `.claude/settings.json.jinja` du template — vérifier dans `/hooks` qu'ils sont activés côté Claude Code.

Impact : les worklogs se remplissent **sans intervention manuelle** au fil des éditions. `/aic-feature-update` ne sert plus qu'aux changements d'intent (phase, blockers, resume_hint).

### 4.5 — CI guard (en dernier)
Le workflow `.github/workflows/ai-context-check.yml` lance `check-shims` + `check-features --no-write` + `check-ai-references`. **Active-le seulement quand les 3 passent en local.**

Optionnel, plus tard :
```bash
bash .ai/scripts/check-feature-coverage.sh --strict   # fail si orphelins
```
À n'ajouter en CI que quand la couverture est ≥ 80%.

---

## Pièges fréquents

| Symptôme | Cause | Fix |
|---|---|---|
| `check-features.sh` fail : "touches morte" | Glob dans `touches:` ne résout aucun fichier | Corrige le glob ou supprime l'entrée |
| Un check ne rafraîchit plus `.ai/.feature-index.json` | Contrat read-only : diagnostics/gates utilisent un index temporaire | Lance explicitement `bash .ai/scripts/build-feature-index.sh --write` si tu veux mettre le cache à jour |
| Reminder vide | Toutes les features sont `done/deprecated/archived` | `AI_CONTEXT_SHOW_ALL_STATUS=1` ou repasse une feature en `active` |
| Hook `PreToolUse` timeout | Trop de features + pas de cache | `bash .ai/scripts/build-feature-index.sh --write` puis rejoue |
| `copier update` écrase un fichier customisé | `.copier-answers.yml` absent ou corrompu | Restaure depuis git ou re-scaffold en skip |
| CI rouge sur `check-feature-coverage --strict` | Legacy non documenté | Passe en `--warn` jusqu'à couverture suffisante |

---

## Rollback

Tout est local et versionné. Pour annuler :
```bash
git checkout main -- .   # jette la branche de migration
git config --unset core.hooksPath   # désactive les git hooks
```
Dans Claude Code : `/hooks` → désactive les entrées ajoutées.

---

## Après la migration

- `copier update` régulier pour bénéficier des versions futures du template.
- Surveille `measure-context-size.sh` en CI (ou en dev) pour éviter la dérive tokens.
- Relis `CHANGELOG.md` à chaque `copier update` — les breaking notes y sont explicites.

## Utiliser la surface `aic-*`

Une fois le mesh bootstrappé, utilise les skills Claude/Codex pour encadrer les gestes récurrents :

| Skill | Quand |
|---|---|
| `/aic` | Override conversationnel, correction d'état, undo |
| `/aic-frame` | Avant action : cadrage, scope, plan, validation |
| `/aic-status` | Début/reprise de session : état, blockers, stale, delta |
| `/aic-diagnose` | Quand le blocage réel est incertain |
| `/aic-document-feature` | Créer, auditer, mettre à jour, handoff ou done-check d'une fiche |
| `/aic-review` | Avant review/PR : risques du delta, doc, checks |
| `/aic-ship` | Avant commit/push : quality gate, evidence, commit proposé |

Les primitives procédurales existent encore comme workflows internes sous
`.ai/workflows/` et, côté Codex, comme skills locaux minces quand utiles. La
surface utilisateur reste les commandes ci-dessus.
