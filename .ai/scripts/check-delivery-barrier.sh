#!/bin/bash
# check-delivery-barrier.sh — Barrière de livraison : dit ce qui manque à un commit ou à un envoi, et le note.
#
# Elle tourne sans que personne y pense : check-commit-features.sh l'appelle à chaque commit, le
# hook post-commit après, le hook pre-push à chaque envoi, et `aic.sh ship` l'affiche. Par défaut
# elle SIGNALE et ne refuse rien : son journal sert à décider quelle règle pourra refuser sans se
# tromper.
#
# Usage :
#   bash .ai/scripts/check-delivery-barrier.sh check --staged [--hook]
#   bash .ai/scripts/check-delivery-barrier.sh check --base=<ref> --head=<ref>
#   bash .ai/scripts/check-delivery-barrier.sh check --envoi
#   bash .ai/scripts/check-delivery-barrier.sh pre-push <dépôt distant> <adresse>   (références sur stdin)
#   bash .ai/scripts/check-delivery-barrier.sh pre-checkin
#   bash .ai/scripts/check-delivery-barrier.sh post-commit
#   bash .ai/scripts/check-delivery-barrier.sh geste <nom>…
#   bash .ai/scripts/check-delivery-barrier.sh snapshot
#   bash .ai/scripts/check-delivery-barrier.sh report [--seuil=<n>] [--seuil-envois=<n>] [--detail]
#
# check --staged : trois contrôles sur le contenu indexé, une ligne de verdict chacun.
#   relecture  check-review-evidence.sh --staged : une preuve existe-t-elle pour ce contenu exact ?
#   blocages   fiches liées au contenu avec un blocage ouvert (progress.blockers) présent AVANT
#              (HEAD) et APRÈS (index) le commit : un commit qui inscrit, lève ou reformule un
#              blocage ne se signale pas lui-même. Nature du lien :
#                porte    la fiche dont le dossier porte la preuve de relecture
#                touches  un fichier du commit est couvert par `touches:`
#                partage  un fichier du commit est couvert par `touches_shared:`
#                indexee  la fiche ou son journal est dans le commit
#   suite      non mesurée par --hook ; sinon affichée, sans compter dans le verdict.
#   attestation  pour une preuve acceptée : le registre des relectures de ce poste la connaît-il ?
#              adverse-review.sh y ajoute une ligne à chaque dépôt, hors du dépôt
#              (AI_CONTEXT_REVIEW_REGISTRY, sinon $XDG_STATE_HOME/ai-context/, sinon
#              ~/.local/state/ai-context/relectures.registre). Même empreinte des lignes
#              qui décident (tout l'en-tête, delta compris, et lignes VERDICT) : « attestée » ; le texte des
#              constats n'est pas vérifié. Sinon signalée : déposée sur un autre poste (cas
#              normal), ou en-tête ou verdict modifié depuis son dépôt. Registre
#              absent ou illisible : « indisponible », signalée. Débat ou session : déclaratives,
#              jamais signalées. Jamais un refus, même sous « refuse ». Le registre atteste un dépôt
#              par le script, pas qu'un vrai relecteur a tourné : un faux programme de relecture
#              ou une ligne ajoutée à la main passent. Même règle à l'envoi et sous TFVC.
#   Sans objet : premier commit d'un dépôt ; journaux et preuves seuls (empreinte vide).
#   --hook : écrit le journal et le reçu du commit, et se tait quand rien ne manque.
#
# TFVC : check --staged juge tous les changements en attente (`tf status`, lu une seule fois) ;
#   pre-checkin fait de même pour tfvc-checkin-guard.sh, écrit le journal et se tait quand rien ne
#   manque. Même relecture et mêmes blocages, avec deux différences :
#   ancienneté  l'état du serveur n'est pas lu. Une fiche bloquée absente des changements en attente
#               porte un blocage antérieur ; si elle en fait partie, son blocage est signalé, jamais
#               refusé (nature « non-date »), car ces changements l'ont peut-être inscrit.
#   suite       toujours non mesurée : la mémoire des verdicts repose sur les arbres Git.
#   Un archivage partiel est jugé sur l'ensemble des changements en attente. Plage, envoi,
#   post-commit et snapshot n'existent pas sous TFVC.
#
# Plage (envoi, ou --base/--head) : les commits que l'envoi AJOUTE au serveur.
#   Le serveur possède déjà : ses références suivies par ce poste (refs/remotes/<dépôt>/*), la
#   version de la référence envoyée que Git annonce au hook, et les références précédentes du même
#   envoi. Tout le reste est jugé. La base est donc un commit déjà publié, jamais une devinette :
#     branche nouvelle          le dernier commit publié dont elle part
#     branche déjà envoyée      sa tête sur le serveur ; la partie publiée n'est pas rejugée
#     cible autre que la branche par défaut   même règle, la cible n'a pas besoin d'être connue
#     réécriture (envoi forcé)  le dernier commit commun
#     étiquette                 jugée si elle publie des commits neufs, sinon rien
#     suppression               rien : elle ne publie aucun contenu
#   Base inconnue (dépôt distant jamais récupéré, historique sans ancêtre publié) : dit et noté,
#   jamais refusé.
#   relecture  valable si une preuve couvre la plage entière (depuis toute base déjà publiée : celle
#              ci-dessus, ou l'embranchement de la branche par défaut), ou si chaque commit a la
#              sienne. Une fusion automatique sans changement propre est couverte par ses commits.
#              Les preuves sont lues dans la branche envoyée, puis sur le disque.
#   blocages   ouverts à la base et à la tête, pour les fichiers des commits envoyés.
#   suite      verdict mémorisé pour le contenu de la tête (check-baseline-regression.sh --lookup),
#              jamais lancé. Absent, rouge ou rouge hérité : signalé. Non configurée ou non
#              mesurable (fiches ignorées par Git) : noté seulement.
#   Sans objet : journaux et preuves seuls.
# check --envoi : même contrôle sur ce que l'envoi de la branche courante publierait ; ni journal.
# post-commit : note et affiche un commit qui n'a pas passé la barrière (--no-verify, cherry-pick,
#   revert, rebase). Toujours code 0.
# geste : appelé par check-commit-features.sh quand Claude s'apprête à lancer une commande qui
#   contourne ou modifie la supervision (no-verify-commit, no-verify-push, envoi-force, hooks-path,
#   ecriture-reglages, ecriture-journal, ecriture-registre). Une ligne `etape=geste etat=vu` par geste,
#   sous « signale » comme sous « refuse » : rien n'est refusé, rien n'est affiché. La ligne dit que la
#   commande a été demandée, pas qu'elle a réussi. report ne la compte pas.
# snapshot : en mode « fiches hors VCS », enregistre les blocages ouverts au dernier commit, seul
#   moyen de distinguer ensuite un blocage ancien d'un blocage inscrit par le commit suivant. Appelé
#   par docs-baseline.sh --write, que tous les hooks post-commit livrés lancent dans ce mode.
# report : compte, d'après le journal, les commits et les envois vus, et ceux que chaque règle
#   candidate aurait refusés ; --seuil (50 commits) et --seuil-envois (20) disent si l'essai en a vu
#   assez ; --detail les nomme. L'attestation est comptée à part, sans entrer dans aucune règle ; une
#   ligne d'avant ce champ est dite « plus ancienne ». Un commit ou un envoi refusé puis retenté compte une fois, selon son
#   dernier état. Sous TFVC : demandes d'archivage vues par le hook de Claude, par empreinte ; ni
#   leur réussite, ni un archivage fait hors de Claude ou non reconnu n'y figurent.
#
# Réglage `delivery.barrier` (.ai/project/config.yml, puis .ai/config.yml) :
#   signale  (défaut) affiche et note ; le commit ou l'envoi est toujours accepté
#   refuse   refuse sans preuve valide, ou si une fiche liée par porte, touches ou indexee est
#            bloquée ; à l'envoi, aussi sans suite verte. Un lien `partage` seul est signalé, comme
#            un blocage à l'envoi quand les fiches sont hors VCS (son ancienneté est inconnue). Un
#            contrôle impossible refuse aussi, sauf une base inconnue.
#   eteinte  aucun contrôle, aucune trace
#
# Journal : <dossier Git commun>/aic-barriere.journal, une ligne par commit ou par référence
# envoyée, champs `clé=valeur` séparés par des tabulations ; `attestation=` en dernier (attestee,
# non-attestee, indisponible, declarative ou sans-objet), absent des lignes plus anciennes. Ce dossier est partagé par toutes les
# copies de travail d'un dépôt et Git ne le versionne jamais. Aucun chemin, nom de fichier ou de
# branche, message ni texte de fiche n'y entre. Sous TFVC : `.ai/.barriere.journal`, propre à chaque
# dossier de travail, ignoré par `.ai/.tfignore` et retiré des changements en attente par _vcs.sh.
#
# Sortie : `BARRIERE: <issue> relecture=<…> blocages=<n> suite=<…>`, plus `plage=<base>..<tête>
# commits=<n>` pour une plage, puis une ligne par contrôle.
# Codes : 0 accepté ; 10 refus (réglage « refuse ») ; 2 erreur d'usage. Tout autre code est une
# panne : l'appelant la signale, et ne refuse que sous le réglage « refuse » ou si ce réglage ne se
# lit pas. Un réglage illisible est lui-même une panne (code 1, « réglage illisible »).
# Aucun gestionnaire de versions, ou commande propre à Git sous TFVC : `BARRIERE: skipped`, code 0 ;
# pre-checkin sans TFVC : silence sous Git, panne (code 3) sans gestionnaire.

set -uo pipefail
set +e

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_lib.sh
. "$script_dir/_lib.sh" || { echo "check-delivery-barrier.sh : _lib.sh illisible." >&2; exit 1; }
# Une bibliothèque chargée à moitié passerait pour « aucun VCS », donc pour un passage.
declare -F vcs_provider vcs_root project_config_scalar >/dev/null \
  || { echo "check-delivery-barrier.sh : _lib.sh incomplet." >&2; exit 1; }

usage() { echo "check-delivery-barrier.sh : $1" >&2; exit 2; }

command_name="${1:-}"
[[ $# -gt 0 ]] && shift
hook=0
detail=0
staged=0
sending=0
range_base=""
range_head=""
threshold=50
push_threshold=20
push_args=()
gestures=()
positive() { case "$2" in ''|*[!0-9]*|0*) usage "$1 doit être un entier positif." ;; esac; }
for arg in "$@"; do
  case "$command_name:$arg" in
    check:--staged) staged=1 ;;
    check:--hook) hook=1 ;;
    check:--envoi) sending=1 ;;
    check:--base=?*) range_base="${arg#*=}" ;;
    check:--head=?*) range_head="${arg#*=}" ;;
    report:--detail) detail=1 ;;
    report:--seuil=*) threshold="${arg#*=}"; positive --seuil "$threshold" ;;
    report:--seuil-envois=*) push_threshold="${arg#*=}"; positive --seuil-envois "$push_threshold" ;;
    pre-push:*) push_args+=("$arg") ;;
    geste:no-verify-commit|geste:no-verify-push|geste:envoi-force|geste:hooks-path) gestures+=("$arg") ;;
    geste:ecriture-reglages|geste:ecriture-journal|geste:ecriture-registre) gestures+=("$arg") ;;
    *) usage "argument inconnu '$arg'." ;;
  esac
done
case "$command_name" in
  check)
    [[ -z "$range_base$range_head" || ( -n "$range_base" && -n "$range_head" ) ]] || usage "--base et --head vont ensemble."
    [[ $((staged + sending)) -eq $([[ -n "$range_base" ]] && echo 0 || echo 1) ]] \
      || usage "check attend --staged, --envoi, ou --base avec --head."
    [[ "$hook" -eq 0 || "$staged" -eq 1 ]] || usage "--hook n'existe qu'avec --staged."
    ;;
  pre-push) [[ -n "${push_args[1]+x}" && -z "${push_args[2]+x}" ]] || usage "pre-push attend le dépôt distant et son adresse."; hook=1 ;;
  pre-checkin) staged=1; hook=1 ;;
  geste) [[ -n "${gestures[0]:-}" ]] || usage "geste attend au moins un nom de geste."; staged=1; hook=1 ;;
  post-commit|snapshot|report) ;;
  -h|--help) awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"; exit 0 ;;
  *) usage "commande attendue : check, pre-push, pre-checkin, post-commit, geste, snapshot ou report." ;;
esac

cd "$(vcs_root)" || exit 1
provider="$(vcs_provider)"
if [[ "$provider" == tfvc && ( "$staged" -eq 1 || "$command_name" == report ) ]]; then
  journal_file=.ai/.barriere.journal
elif [[ "$provider" == git && "$command_name" != pre-checkin ]] && git rev-parse --git-dir >/dev/null 2>&1; then
  journal_file="$(git rev-parse --git-common-dir)/aic-barriere.journal"
  receipt_file="$(git rev-parse --git-path aic-barriere.recu)"
  snapshot_file="$(git rev-parse --git-path aic-barriere.blocages)"
else
  case "$command_name" in
    post-commit) ;;
    # Hook TFVC rendu, mais aucun gestionnaire trouvé (détection automatique sans `tf` dans le
    # PATH) : rien n'est jugé, c'est une panne pour le hook, qui refuse sous « refuse ».
    pre-checkin) [[ "$provider" == git ]] || { echo "BARRIERE: indisponible reason=provider-$provider ; ajouter le client tf au PATH ou poser vcs.provider: tfvc"; exit 3; } ;;
    *) echo "BARRIERE: skipped reason=provider-non-git" ;;
  esac
  exit 0
fi

barrier_mode=""
barrier_unknown=""
# Réglage illisible : la barrière ne devine pas « signale », elle tombe en panne (code 1) et le dit.
# Le commit et l'envoi refusent alors, quel que soit le projet. post-commit garde son code 0.
read_mode() {
  local value
  if ! value="$(project_config_scalar delivery barrier)"; then
    echo "BARRIERE: réglage illisible (delivery.barrier) ; contrôle impossible, aucune ligne au journal." >&2
    [[ "$command_name" != post-commit ]] || exit 0
    exit 1
  fi
  case "$value" in
    ''|signale) barrier_mode=signale ;;
    refuse) barrier_mode=refuse ;;
    eteinte|éteinte) barrier_mode=eteinte ;;
    *) barrier_mode=signale; barrier_unknown="$value" ;;
  esac
}

warn_unknown_mode() {
  [[ -z "$barrier_unknown" ]] || echo "BARRIERE: réglage inconnu '$barrier_unknown' (delivery.barrier) ; lu comme « signale »." >&2
}

# Une seule écriture par ligne : deux copies de travail qui commitent ensemble ne se mélangent pas.
journal_add() {
  local line field
  line="v1"$'\t'"$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  for field in "$@"; do line="$line"$'\t'"$field"; done
  if ! printf '%s\n' "$line" 2>/dev/null >> "$journal_file"; then
    echo "BARRIERE: journal non écrit ; cette ligne manquera au relevé." >&2
  fi
}

# ─── Après le commit ──────────────────────────────────────────────────────────────────
# Commande Git en cours : numéro et heure de départ du processus `git` qui a lancé ce hook. Si `ps`
# manque, est interdit ou ne sait pas répondre (Git pour Windows) : horodatage fin du fichier de
# message, que chaque `git commit` réécrit, même avec --no-verify.
git_invocation() {
  local message
  git_process && return 0
  message="$(git rev-parse --git-path COMMIT_EDITMSG)"
  { stat -c '%y' "$message" 2>/dev/null || stat -f '%Fm' "$message" 2>/dev/null; } | tr ' ' '_'
}
git_process() {
  local pid="$PPID" steps=0 line parent day month date hour year name
  while [[ "$pid" =~ ^[0-9]+$ && "$pid" -gt 1 && "$steps" -lt 12 ]]; do
    line="$(LC_ALL=C ps -o ppid= -o lstart= -o comm= -p "$pid" 2>/dev/null)" || return 1
    read -r parent day month date hour year name <<< "$line"
    if [[ "${name##*/}" == git ]]; then printf '%s\n' "$pid-$day-$month-$date-$hour-$year"; return 0; fi
    pid="$parent"
    steps=$((steps + 1))
  done
  return 1
}

# Le reçu porte l'arbre et le parent que la barrière a vus, et la commande Git qui l'a appelée ; il
# ne sert qu'une fois. Laissé par un commit abandonné après le contrôle, il vient d'une autre
# commande : il ne couvre pas un nouvel essai fait avec --no-verify. Commande inconnue d'un côté :
# arbre et parent suffisent.
run_post_commit() {
  local tree parent seen_tree="" seen_head="" seen_git="" current_git gesture subject
  [[ "$barrier_mode" != eteinte ]] || { rm -f "$receipt_file"; return 0; }
  tree="$(git rev-parse -q --verify 'HEAD^{tree}')" || return 0
  parent="$(git rev-parse -q --verify 'HEAD^1' || echo aucun)"
  if [[ -f "$receipt_file" ]]; then
    read -r seen_tree seen_head seen_git < "$receipt_file"
    rm -f "$receipt_file"
    current_git="$(git_invocation)"
    [[ -z "$seen_git" || -z "$current_git" || "$seen_git" == "$current_git" ]] || seen_tree=""
  fi
  if [[ "$seen_tree" == "$tree" ]]; then
    [[ "$seen_head" != "$parent" ]] || return 0
    # Amend : la barrière a vu l'ancien commit comme parent ; les deux ont le même parent.
    if [[ "$seen_head" != aucun && "$(git rev-parse -q --verify "$seen_head^1" || echo aucun)" == "$parent" ]]; then
      return 0
    fi
  fi
  warn_unknown_mode
  subject="$(git log -g -1 --format=%gs HEAD 2>/dev/null)"
  case "$subject" in
    cherry-pick*) gesture=cherry-pick ;;
    revert*) gesture=revert ;;
    rebase*|pull*) gesture=rebase ;;
    commit*) gesture=no-verify ;;
    *) gesture=autre ;;
  esac
  journal_add etape=commit etat=echappe "geste=$gesture" "arbre=$tree" "parent=$parent" \
    "commit=$(git rev-parse HEAD)" "reglage=$barrier_mode"
  echo "BARRIERE: commit non contrôlé ($(git rev-parse --short HEAD), geste : $gesture) ; ni relecture ni blocage vérifiés, noté au journal." >&2
  return 0
}

# ─── Geste vu avant une commande de l'agent ───────────────────────────────────────────
run_gestures() {
  local gesture
  warn_unknown_mode
  for gesture in "${gestures[@]}"; do
    journal_add etape=geste etat=vu "geste=$gesture" "reglage=$barrier_mode"
  done
}

# ─── Relevé ───────────────────────────────────────────────────────────────────────────
# Le journal ne connaît pas l'identifiant d'un commit contrôlé (le hook tourne avant sa création) :
# on le retrouve par son arbre et son parent. Une ligne sans commit est un commit abandonné après
# le contrôle, ou un historique supprimé depuis : comptée à part, hors du seuil. Un envoi est une
# tête jugée depuis une base : le même envoi retenté ne compte qu'une fois, son dernier état fait foi.
# Le hook tourne avant le transfert : un envoi ensuite rejeté par le serveur est compté.
# Fonctions awk communes aux deux relevés.
# shellcheck disable=SC2016 # texte awk, rien à développer
awk_fields='
      function field(name,   i) {
        for (i = 3; i <= NF; i++) if (index($i, name "=") == 1) return substr($i, length(name) + 2)
        return ""
      }
      # Nature de lien présente dans « scope/id:touches+indexee,scope/id:partage ».
      function linked(list, nature,   i, j, n, m, items, parts, kinds) {
        n = split(list, items, ",")
        for (i = 1; i <= n; i++) {
          split(items[i], parts, ":")
          if (parts[2] ~ /non-date/) continue
          m = split(parts[2], kinds, "+")
          for (j = 1; j <= m; j++) if (kinds[j] == nature) return 1
        }
        return 0
      }
      # Attestation par le registre des relectures, comptée à part : aucune règle ne la lit. Seules
      # les relectures valides (relecture=ok) comptent ; une ligne d\047avant ce champ compte comme
      # « plus ancienne ».
      function attest_tally(kind,   a) {
        if (field("relecture") != "ok") return
        a = field("attestation")
        if (a == "") a = "ancienne"
        if (a != "sans-objet") att[kind, a]++
      }
      function attest_print(kind) {
        printf "Attestation des relectures valides (registre de ce poste) : %d attestées, %d non attestées, %d indisponibles, %d déclaratives ; %d lignes plus anciennes, sans attestation notée.\n", att[kind, "attestee"], att[kind, "non-attestee"], att[kind, "indisponible"], att[kind, "declarative"], att[kind, "ancienne"]
      }'

# Sous TFVC, une ligne par demande d'archivage, sans identifiant de ce que le serveur a reçu : la même
# empreinte retentée compte une fois, son dernier état fait foi.
run_pending_report() {
  { cat "$journal_file" 2>/dev/null || true; } | LC_ALL=C awk -F '\t' -v goal="$threshold" -v detail="$detail" "$awk_fields"'
      $1 != "v1" || field("etape") != "archivage" { next }
      {
        key = field("empreinte"); if (key !~ /^sha256:/) key = NR
        if (!(key in row)) order[++total] = key
        row[key] = $0
      }
      END {
        for (k = 1; k <= total; k++) {
          $0 = row[order[k]]
          if (field("issue") == "refuse") { refused++; continue }
          seen++
          attest_tally("a")
          review = field("relecture"); list = field("blocages")
          if (review == "delta-vide") exempted++
          if (review == "aucun-changement") unseen++
          hit[1] = (review != "ok" && review != "delta-vide" && review != "aucun-changement")
          hit[2] = (linked(list, "porte") || linked(list, "touches") || linked(list, "indexee"))
          hit[3] = (list == "indisponible")
          names = ""
          for (r = 1; r <= 3; r++) if (hit[r]) { count[r]++; names = names (names == "" ? "" : ",") "A" r }
          if (names != "") lines[++nlines] = sprintf("%s  règles %s  relecture=%s  blocages=%s", $2, names, review, list)
        }
        printf "BARRIERE_ARCHIVAGES: demandes=%d objectif=%d atteint=%s refuses=%d\n", seen, goal, (seen >= goal ? "oui" : "non"), refused
        printf "Demandes d\047archivage contrôlées : %d, dont %d sans objet (journaux seuls) et %d sans aucun changement vu.\n", seen, exempted, unseen
        print "Ce que chaque règle candidate aurait refusé :"
        printf "- relecture absente ou non valide pour ce contenu exact : %d (règle A1)\n", count[1]
        printf "- blocage antérieur d\047une fiche liée, chemins partagés exclus : %d (règle A2)\n", count[2]
        if (count[3]) printf "Blocages illisibles : %d (repère A3).\n", count[3]
        attest_print("a")
        print "Inconnu ici : un archivage fait hors de Claude (Visual Studio, Codex, terminal) ou non reconnu, et la réussite de chaque archivage."
        if (detail) { print "Demandes concernées :"; for (k = 1; k <= nlines; k++) print "- " lines[k] }
      }'
}

run_report() {
  if [[ "$provider" == tfvc ]]; then run_pending_report; return 0; fi
  if [[ ! -s "$journal_file" ]]; then
    echo "BARRIERE_JOURNAL: commits=0 objectif=$threshold atteint=non introuvables=0 refuses=0 echappes=0"
    echo "BARRIERE_ENVOIS: envois=0 objectif=$push_threshold atteint=non sans-base=0 refuses=0"
    return 0
  fi
  { git log --all --reflog --format='C%x09%H%x09%T%x09%P' 2>/dev/null; cat "$journal_file"; } \
    | LC_ALL=C awk -F '\t' -v goal="$threshold" -v push_goal="$push_threshold" -v detail="$detail" "$awk_fields"'
      $1 == "C" {
        split($4, p, " "); first = (p[1] == "" ? "aucun" : p[1])
        parent_of[$2] = first; commit_of[$3 SUBSEP first] = $2
        next
      }
      $1 != "v1" { next }
      field("etape") == "envoi" {
        key = field("tete") SUBSEP field("base")
        if (!(key in push_row)) push_order[++push_total] = key
        push_row[key] = $0
        next
      }
      field("etape") != "commit" { next }
      field("etat") == "echappe" {
        escaped++; gestures[field("geste")]++
        uncontrolled[escaped] = sprintf("%s  non contrôlé, geste=%s", substr(field("commit"), 1, 10), field("geste"))
        next
      }
      {
        key = field("arbre") SUBSEP field("parent")
        if (!(key in row)) order[++total] = key
        row[key] = $0
      }
      END {
        for (k = 1; k <= total; k++) {
          $0 = row[order[k]]
          if (field("issue") == "refuse") { refused++; continue }
          tree = field("arbre"); parent = field("parent")
          commit = commit_of[tree SUBSEP parent]
          if (commit == "" && parent in parent_of) commit = commit_of[tree SUBSEP parent_of[parent]]
          if (commit == "") { lost++; continue }
          seen++
          attest_tally("c")
          if (field("geste") == "fusion") merges++
          review = field("relecture"); list = field("blocages")
          exempt = (review == "delta-vide" || review == "premier-commit")
          if (exempt) exempted++
          hit[1] = (!exempt && review != "ok")
          hit[2] = linked(list, "touches")
          hit[3] = (hit[2] || linked(list, "partage"))
          hit[4] = linked(list, "porte")
          hit[5] = linked(list, "indexee")
          hit[6] = (hit[1] || hit[2])
          hit[7] = (list == "indisponible")
          names = ""
          for (r = 1; r <= 7; r++) if (hit[r]) { count[r]++; names = names (names == "" ? "" : ",") r }
          if (names != "") lines[++nlines] = sprintf("%s  règles %s  relecture=%s  blocages=%s  geste=%s", substr(commit, 1, 10), names, review, list, field("geste"))
        }
        printf "BARRIERE_JOURNAL: commits=%d objectif=%d atteint=%s introuvables=%d refuses=%d echappes=%d\n", seen, goal, (seen >= goal ? "oui" : "non"), lost, refused, escaped
        printf "Commits contrôlés : %d, dont %d fusions et %d sans objet (premier commit, journaux seuls).\n", seen, merges, exempted
        print "Ce que chaque règle candidate aurait refusé :"
        label[1] = "relecture absente ou non valide pour ce contenu exact"
        label[2] = "blocage d\047une fiche touchée (touches)"
        label[3] = "blocage d\047une fiche touchée, chemins partagés compris"
        label[4] = "blocage de la seule fiche qui porte la relecture"
        label[5] = "blocage d\047une fiche indexée (fiche ou journal)"
        label[6] = "relecture absente, ou blocage d\047une fiche touchée (touches)"
        for (r = 1; r <= 6; r++) printf "- %s : %d (règle %d)\n", label[r], count[r], r
        if (count[7]) printf "Blocages illisibles : %d (repère 7).\n", count[7]
        attest_print("c")
        if (escaped) {
          printf "Commits non contrôlés :"
          for (g in gestures) printf " %s %d ;", g, gestures[g]
          print ""
        }
        for (k = 1; k <= push_total; k++) {
          $0 = push_row[push_order[k]]
          if (field("issue") == "refuse") { push_refused++; continue }
          if (field("base") == "inconnue") { baseless++; continue }
          pushes++
          attest_tally("e")
          review = field("relecture"); list = field("blocages"); tests = field("suite")
          if (review == "delta-vide") push_exempted++
          hit[1] = (review != "ok" && review != "delta-vide")
          hit[2] = (tests == "non-memorisee" || tests == "rouge" || tests == "heritee" || tests == "indisponible")
          hit[3] = (hit[1] || hit[2])
          hit[4] = linked(list, "touches")
          hit[5] = linked(list, "porte")
          if (hit[2]) suites[tests]++
          names = ""
          for (r = 1; r <= 5; r++) if (hit[r]) { push_count[r]++; names = names (names == "" ? "" : ",") "E" r }
          if (names != "") push_lines[++npush] = sprintf("%s  règles %s  relecture=%s  non-relus=%s sur %s  suite=%s  blocages=%s", substr(field("tete"), 1, 10), names, review, field("non-relus"), field("commits"), tests, list)
        }
        print ""
        printf "BARRIERE_ENVOIS: envois=%d objectif=%d atteint=%s sans-base=%d refuses=%d\n", pushes, push_goal, (pushes >= push_goal ? "oui" : "non"), baseless, push_refused
        printf "Envois contrôlés : %d, dont %d sans objet (journaux seuls).\n", pushes, push_exempted
        print "Ce que chaque règle candidate aurait refusé à l\047envoi :"
        push_label[1] = "ni la plage ni chacun de ses commits n\047a de relecture valide"
        push_label[2] = "suite de tests non verte pour le contenu envoyé"
        push_label[3] = "relecture absente ou suite non verte"
        push_label[4] = "à l\047envoi, blocage d\047une fiche touchée (touches)"
        push_label[5] = "à l\047envoi, blocage de la seule fiche qui porte la relecture"
        for (r = 1; r <= 5; r++) printf "- %s : %d (règle E%d)\n", push_label[r], push_count[r], r
        printf "Suites non vertes : %d sans verdict, %d rouges, %d rouges hérités, %d illisibles.\n", suites["non-memorisee"], suites["rouge"], suites["heritee"], suites["indisponible"]
        attest_print("e")
        print "Selon le moment choisi (commits et envois refusés) :"
        printf "- tout à l\047envoi (relecture et suite) : 0 commits, %d envois\n", push_count[3]
        printf "- relecture au commit, revérifiée à l\047envoi avec la suite : %d commits, %d envois\n", count[1], push_count[3]
        printf "- suite à l\047envoi seulement, relecture au commit seulement : %d commits, %d envois\n", count[1], push_count[2]
        if (detail) { print "Envois concernés (tête) :"; for (k = 1; k <= npush; k++) print "- " push_lines[k] }
        if (detail) { print "Commits concernés :"; for (k = 1; k <= nlines; k++) print "- " lines[k]; for (k = 1; k <= escaped; k++) print "- " uncontrolled[k] }
      }'
}

# ─── Contrôles communs au commit et à l'envoi ─────────────────────────────────────────
work_dir=""
tmp_dir=""
cleanup() { [[ -z "$work_dir" ]] || rm -rf "$work_dir"; }
trap cleanup EXIT
# Dossier neuf pour chaque contenu jugé ; le tout est supprimé à la sortie.
new_tmp_dir() {
  [[ -n "$work_dir" ]] || work_dir="$(mktemp -d "${TMPDIR:-/tmp}/aic-barriere.XXXXXX")" || return 1
  tmp_dir="$(mktemp -d "$work_dir/lot.XXXXXX")"
}

# blocked_index <commit|index|disque|photo> <dossier> : index JSON des fiches qui portent peut-être
# un blocage dans cette version. Le filtre ne fait que limiter le nombre de fiches lues : c'est
# build-feature-index.sh, sur une copie jetable, qui lit leur contenu. `photo` : l'état enregistré
# par `snapshot` au dernier commit. Code 1 : lecture impossible ; 3 : aucun état enregistré.
blocked_index() {
  local version="$1" root="$2" path out wanted=0 found listed="" rc=0
  # Tout `blockers:` sauf une liste vide écrite sur sa ligne.
  local pattern='blockers["'"'"']?[[:space:]]*:[[:space:]]*([^[:space:][]|\[[[:space:]]*[^][:space:]]|\[?[[:space:]]*$)'
  local grep_cmd
  if [[ "$version" == photo ]]; then
    [[ -f "$snapshot_file" ]] || return 3
    mkdir -p "$root" && cp "$snapshot_file" "$root/index.json" || return 1
    jq -e '.features | type == "array"' "$root/index.json" >/dev/null 2>&1
    return
  fi
  case "$version" in
    index) grep_cmd=(git grep --cached --no-color -lE "$pattern") ;;
    disque) grep_cmd=(grep -rlE "$pattern") ;;
    *) grep_cmd=(git grep --no-color -lE "$pattern" "$version") ;;
  esac
  if [[ "$version" == disque ]]; then grep_cmd+=(-- "$AI_CONTEXT_FEATURES_DIR"); else grep_cmd+=(-- ":(glob)$AI_CONTEXT_FEATURES_DIR/*/*.md"); fi
  # Codes de grep : 0 trouvé, 1 rien ; tout autre code est une panne, jamais « aucun blocage ».
  if [[ "$version" != disque || -d "$AI_CONTEXT_FEATURES_DIR" ]]; then
    listed="$("${grep_cmd[@]}" 2>/dev/null)" || rc=$?
    [[ "$rc" -le 1 ]] || return 1
  fi
  mkdir -p "$root/.ai" "$root/$AI_CONTEXT_FEATURES_DIR" || return 1
  while IFS= read -r path; do
    [[ -n "$path" ]] || continue
    case "$version" in index|disque) ;; *) path="${path#"$version:"}" ;; esac
    is_canonical_feature_doc "$path" "$AI_CONTEXT_FEATURES_DIR" || continue
    out="$root/$path"
    mkdir -p "${out%/*}" || return 1
    case "$version" in
      index) git show ":$path" > "$out" 2>/dev/null || return 1 ;;
      disque) cp "$path" "$out" || return 1 ;;
      *) git show "$version:$path" > "$out" 2>/dev/null || return 1 ;;
    esac
    wanted=$((wanted + 1))
  done <<< "$listed"
  if [[ "$wanted" -eq 0 ]]; then echo '{"features":[]}' > "$root/index.json"; return 0; fi
  ln -s "$script_dir" "$root/.ai/scripts" || return 1
  bash "$root/.ai/scripts/build-feature-index.sh" > "$root/index.json" 2>/dev/null || return 1
  # Une fiche illisible est ignorée par la construction : ne pas la prendre pour une fiche sans blocage.
  found="$(jq -r '.features | length' "$root/index.json" 2>/dev/null)"
  [[ "$found" == "$wanted" ]]
}

# list_blockers <porteuses> <version avant> <version après> <fichiers> : une ligne
# `scope/id<TAB>nature+nature<TAB>texte` par fiche liée à ces fichiers et bloquée avant comme après.
# Code 1 : mesure impossible ; 3 : état d'avant jamais enregistré (fiches hors VCS).
list_blockers() {
  local carriers="$1" version_before="$2" version_after="$3" paths="$4" ref doc texts natures rel touch globs
  command -v jq >/dev/null 2>&1 || return 1
  blocked_index "$version_after" "$tmp_dir/apres" || return 1
  # Aucun blocage après : l'état d'avant ne change rien, inutile de le lire.
  if jq -e '[.features[] | (.progress.blockers // [])[]] | length == 0' "$tmp_dir/apres/index.json" >/dev/null 2>&1; then return 0; fi
  blocked_index "$version_before" "$tmp_dir/avant" || return $?
  jq -r --slurpfile before "$tmp_dir/avant/index.json" '
    ([$before[0].features[] | {key: (.scope + "/" + .id), value: [(.progress.blockers // [])[] | tostring]}] | from_entries) as $old
    | .features[] | (.scope + "/" + .id) as $ref
    | [(.progress.blockers // [])[] | tostring | select(. as $b | ($old[$ref] // []) | index($b))]
    | select(length > 0) as $still | [$ref, (join(" ; ") | gsub("[\t\n\r]"; " ") | .[0:120])] | @tsv
  ' "$tmp_dir/apres/index.json" > "$tmp_dir/bloquees" || return 1
  while IFS=$'\t' read -r ref texts; do
    [[ -n "$ref" ]] || continue
    natures=""
    case ",$carriers," in *",$ref,"*) natures=porte ;; esac
    for rel in touches touches_shared; do
      globs="$(jq -r --arg ref "$ref" --arg rel "$rel" '.features[] | select(.scope + "/" + .id == $ref) | (.[$rel] // [])[]' "$tmp_dir/apres/index.json")" || return 1
      while IFS= read -r touch; do
        [[ -n "$touch" ]] || continue
        if any_path_matches "$touch" "$paths"; then
          if [[ "$rel" == touches ]]; then natures="$natures+touches"; else natures="$natures+partage"; fi
          break
        fi
      done <<< "$globs"
    done
    doc="$AI_CONTEXT_FEATURES_DIR/$ref"
    case $'\n'"$paths"$'\n' in *$'\n'"$doc.md"$'\n'*|*$'\n'"$doc.worklog.md"$'\n'*) natures="$natures+indexee" ;; esac
    [[ -z "$natures" ]] || printf '%s\t%s\t%s\n' "$ref" "${natures#+}" "$texts"
  done < "$tmp_dir/bloquees"
  return 0
}

any_path_matches() {
  local touch="$1" path
  while IFS= read -r path; do
    _FEATURES_MATCHING_POLICY=silent path_matches_touch "$path" "$touch" && return 0
  done <<< "$2"
  return 1
}

# review_gap — vrai s'il manque une relecture valable. Projet sans le module « relectures » :
# rien ne manque, sauf si le projet a choisi `delivery.barrier: refuse`.
review_gap() {
  case "$review" in
    ok) return 1 ;;
    sans-module) [[ "$barrier_mode" == refuse ]] ;;
    *) return 0 ;;
  esac
}

# read_evidence <ligne> <dossier des preuves> : positionne review, et proof_file, proof_carrier et
# proof_level quand une preuve porte l'empreinte exacte de ce contenu, quel que soit son verdict.
review="" proof_file="" proof_carrier="" proof_level=""
read_evidence() {
  local line="$1" root="$2" file=""
  proof_file=""; proof_carrier=""; proof_level=""
  case "$line" in
    'ok reason=delta-vide') review=delta-vide ;;
    *) review="$(sed -E 's/[^a-z-].*$//' <<<"$line")" ;;
  esac
  [[ -n "$review" ]] || review=indisponible
  case "$line" in
    *file=*) file="$(sed -E 's/^.*file=//; s/ (reviewer|reason)=.*$//' <<<"$line")" ;;
  esac
  case "$file" in
    "$root"/*/*/review/*.md)
      proof_file="$file"
      proof_carrier="${file#"$root"/}"
      proof_carrier="${proof_carrier%/review/*}"
      # Première ligne `level:` seulement, comme check-review-evidence.sh.
      proof_level="$(sed -n '2,/^---$/s/^level:[[:space:]]*//p' "$file" 2>/dev/null)"
      proof_level="$(tr -cd 'a-z' <<<"${proof_level%%$'\n'*}")"
      proof_level="${proof_level:-trivial}"
      ;;
  esac
}

# Attestation : le registre des relectures de ce poste (core/aic-shell-review-evidence-deposit)
# connaît-il la preuve acceptée, telle qu'adverse-review.sh l'a déposée ? Une ligne de même
# empreinte des lignes qui décident : tout l'en-tête, `delta:` compris, et les lignes VERDICT
# (review_registry_file et review_evidence_decisive_fingerprint, _lib.sh). Jamais un refus, sous aucun réglage : la
# barrière le dit et le note. Le registre n'existe que sur le poste qui a déposé ; il atteste un
# dépôt par le script, pas qu'un vrai relecteur a tourné. La barrière ne l'écrit jamais.
#   attestee      ligne de même `preuve=` trouvée : en-tête et verdict tels que déposés ; le reste
#                 du corps (texte des constats, chemins) n'entre pas dans l'empreinte
#   non-attestee  aucune ligne : déposée sur un autre poste, en-tête ou verdict modifié depuis, ou
#                 écrite à la main
#   indisponible  registre absent ou illisible, emplacement inconnu, empreinte impossible
#   declarative   une seule ligne `source:`, `ai-debate` ou `session` (suivi au plus d'un mot) : le
#                 registre ne les suit pas ; toute autre source, ou un champ en double, y est cherchée
#   sans-objet    aucune preuve acceptée
# Plusieurs preuves (envoi commit par commit) : l'état le plus faible l'emporte, dans l'ordre
# non-attestee, indisponible, declarative, attestee.
attestation=sans-objet attestation_why=""
attest_rank() { case "$1" in attestee) echo 1 ;; declarative) echo 2 ;; indisponible) echo 3 ;; non-attestee) echo 4 ;; *) echo 0 ;; esac; }
attest_merge() { # attest_merge <état> <raison>
  [[ "$(attest_rank "$1")" -gt "$(attest_rank "$attestation")" ]] || return 0
  attestation="$1"; attestation_why="$2"
}
# attest_evidence <preuve> : fusionne l'attestation de cette preuve acceptée.
attest_evidence() {
  local file="$1" sources registry fp rc=0
  [[ -f "$file" ]] || { attest_merge indisponible "preuve illisible"; return 0; }
  # Seule exemption du registre : une unique ligne `source:` qui vaut `ai-debate` ou `session`,
  # seul ou suivi d'un mot. Tout le reste (adverse-review, source inconnue, champ en double) est
  # cherché au registre : l'empreinte couvre chaque ligne de l'en-tête, donc un champ ajouté,
  # retiré ou doublé n'y est pas trouvé. Aucune seconde lecture de l'en-tête à tenir alignée sur
  # check-review-evidence.sh.
  sources="$(sed -n '2,/^---$/s/^source:[[:space:]]*//p' "$file" 2>/dev/null | tr -d '\r')"
  if [[ "$sources" =~ ^(ai-debate|session)([[:space:]]+[^[:space:]]+)?[[:space:]]*$ ]]; then
    if [[ "${BASH_REMATCH[1]}" == ai-debate ]]; then
      attest_merge declarative "une preuve de débat est déclarative"
    else
      attest_merge declarative "une relecture en session est déclarative"
    fi
    return 0
  fi
  if ! registry="$(review_registry_file)"; then attest_merge indisponible "emplacement du registre inconnu"; return 0; fi
  if [[ ! -e "$registry" ]]; then attest_merge indisponible "registre absent"; return 0; fi
  if [[ ! -f "$registry" || ! -r "$registry" ]]; then attest_merge indisponible "registre illisible"; return 0; fi
  if ! fp="$(review_evidence_decisive_fingerprint "$file")"; then attest_merge indisponible "empreinte de la preuve impossible"; return 0; fi
  # Recherche par `preuve=` seul : le `delta:` de la preuve est une ligne de l'en-tête, donc déjà
  # dans l'empreinte ; une même empreinte implique le même delta.
  LC_ALL=C awk -F '\t' -v p="preuve=$fp" '
      $1 == "v1" && $4 == p { found = 1; exit }
      END { exit !found }' "$registry" 2>/dev/null || rc=$?
  case "$rc" in
    0) attest_merge attestee "" ;;
    1) attest_merge non-attestee "" ;;
    *) attest_merge indisponible "registre illisible" ;;
  esac
}
# print_attestation : la ligne du verdict ; rien sans preuve acceptée.
print_attestation() {
  case "$attestation" in
    attestee) echo "- attestation : en-tête et verdict connus du registre des relectures de ce poste, tels que déposés ; le texte des constats n'est pas vérifié" ;;
    non-attestee) echo "- ⚠️  attestation : le registre des relectures de ce poste ne connaît pas cette preuve ; elle n'a pas été déposée ici par adverse-review.sh (déposée sur un autre poste, ce qui est normal), ou son en-tête ou son verdict a été modifié depuis son dépôt ; signalé seulement, jamais refusé" ;;
    indisponible) echo "- ⚠️  attestation : indisponible ($attestation_why) ; signalé seulement, jamais refusé" ;;
    declarative) echo "- attestation : sans objet, $attestation_why (le registre ne suit que adverse-review.sh)" ;;
  esac
}

# read_suite <commit ou arbre> : verdict mémorisé pour ce contenu ; rien n'est lancé.
suite="" suite_text=""
read_suite() {
  local line warn='⚠️  suite de tests :'
  line="$(bash "$script_dir/check-baseline-regression.sh" --lookup="$1" 2>/dev/null </dev/null | sed -n 's/^BASELINE: //p')"
  case "$line" in
    ok\ *) suite=verte; suite_text="suite de tests : verte pour ce contenu exact (verdict du ${line##*reused=})" ;;
    preexisting\ *) suite=heritee; suite_text="$warn rouge, héritée de la base ; ce n'est pas un vert" ;;
    regression\ *) suite=rouge; suite_text="$warn rouge pour ce contenu" ;;
    'unmeasured reason=aucun-verdict-memorise')
      suite=non-memorisee; suite_text="$warn aucun verdict pour ce contenu exact ; lancer check-baseline-regression.sh" ;;
    unmeasured\ *) suite=non-mesurable; suite_text="suite de tests : non mesurable (${line#*reason=})" ;;
    skipped\ *) suite=non-configuree; suite_text="suite de tests : non mesurée, aucune commande configurée (quality.full_test_cmd)" ;;
    *) suite=indisponible; suite_text="$warn lecture du verdict impossible" ;;
  esac
}

# sum_blockers : résume `blockers` et `blockers_rc` pour le journal et le verdict.
blockers="" blockers_rc=0 blockers_key="" blockers_n=0 blocking=0
sum_blockers() {
  local ref natures texts
  blockers_key=aucun; blockers_n=0; blocking=0
  if [[ "$blockers_rc" -ne 0 ]]; then blockers_key=indisponible; blockers_n=indisponible; blocking=1; return 0; fi
  [[ -n "$blockers" ]] || return 0
  blockers_key=""
  while IFS=$'\t' read -r ref natures texts; do
    blockers_key="$blockers_key,$ref:$natures"
    blockers_n=$((blockers_n + 1))
    case "$natures" in partage|*non-date) ;; *) blocking=1 ;; esac
  done <<< "$blockers"
  blockers_key="${blockers_key#,}"
}

in_lot=indexé
print_blockers() {
  local ref natures texts
  if [[ "$blockers_rc" -eq 3 ]]; then
    echo "- ⚠️  blocages : état des fiches au dernier commit inconnu ; l'enregistrer : bash .ai/scripts/docs-baseline.sh --write"
  elif [[ "$blockers_rc" -ne 0 ]]; then
    echo "- ⚠️  blocages : lecture des fiches impossible"
  elif [[ "$blockers_key" == sans-objet ]]; then
    echo "- blocages : sans objet"
  elif [[ "$blockers_key" == non-mesures ]]; then
    echo "- blocages : non mesurés sans base"
  elif [[ "$blockers_n" -eq 0 ]]; then
    echo "- blocages : aucun sur les fiches liées à ce contenu"
  else
    while IFS=$'\t' read -r ref natures texts; do
      natures="$(sed -E "s/\\+/, /g; s/porte/porte la relecture/; s/touches/fichier couvert/; s/partage/chemin partagé/; s/indexee/fiche ou journal $in_lot/; s/non-date/peut-être inscrit par ces changements/" <<<"$natures")"
      echo "- ⚠️  blocage ouvert : $ref ($natures) — $texts"
    done <<< "$blockers"
  fi
}

# print_verdict : lignes du contrôle avant un commit ou un archivage ; code 10 sur un refus.
print_verdict() {
  echo "BARRIERE: $issue relecture=$review blocages=$blockers_n suite=$suite"
  case "$review" in
    ok) echo "- relecture : valide pour ce contenu exact (niveau $level, fiche $carrier)" ;;
    premier-commit) echo "- relecture : sans objet, premier commit du dépôt" ;;
    delta-vide) echo "- relecture : sans objet, rien à relire (journaux, preuves ou contenu inchangé)" ;;
    sans-module) echo "- relecture : module « relectures » non installé, aucune preuve cherchée" ;;
    missing|stale) echo "- ⚠️  relecture : aucune preuve pour ce contenu exact" ;;
    aucun-changement) echo "- ⚠️  aucun changement en attente vu sous $PWD : rien à archiver, archivage d'un autre dossier (le lancer depuis son projet), ou « tf status » écrit ce chemin autrement (lien symbolique, lecteur substitué : ouvrir le projet par le chemin qu'affiche tf status) ; rien n'a été contrôlé" ;;
    insufficient) echo "- ⚠️  relecture : preuve d'un niveau insuffisant (${level:-inconnu})" ;;
    *) echo "- ⚠️  relecture : preuve non valide ou contrôle impossible ($review)" ;;
  esac
  print_attestation
  print_blockers
  echo "- $suite_text"
  if [[ "$issue" == refuse ]]; then
    if [[ "$provider" == tfvc ]]; then
      echo "  Archivage refusé (delivery.barrier: refuse) : déposer une relecture de tous les changements en attente, ou lever le blocage, puis relancer."
      return 10
    fi
    echo "  Commit refusé (delivery.barrier: refuse) : déposer une relecture de ce contenu, ou lever le blocage, puis relancer."
    return 10
  fi
  if [[ "$issue" == signale && "$provider" == tfvc ]]; then
    echo "  Signalé seulement : l'archivage n'est pas empêché."
    return 0
  fi
  [[ "$issue" != signale ]] || echo "  Signalé seulement : le commit est accepté."
  return 0
}

# ─── Avant un archivage TFVC ──────────────────────────────────────────────────────────
run_pending() {
  local paths="" level="" carrier="" fingerprint ref natures texts dated="" incomplete=0 refusing=0 issue=passe
  new_tmp_dir || return 1
  in_lot="en attente"
  suite=non-mesuree
  suite_text="suite de tests : non mesurée sous TFVC ; la lancer et lire son résultat avant d'archiver"
  # `tf status` interroge parfois le serveur : une seule lecture, la même pour tous les contrôles.
  if _vcs_tf_status_output > "$tmp_dir/tf-status" 2>/dev/null; then
    export AI_CONTEXT_TFVC_STATUS_FILE="$tmp_dir/tf-status"
    read_evidence "$(bash "$script_dir/check-review-evidence.sh" --staged --warn 2>/dev/null </dev/null | sed -n 's/^REVIEW_EVIDENCE: //p')" "$AI_CONTEXT_FEATURES_DIR"
    carrier="$proof_carrier"
    level="$proof_level"
    [[ "$review" != ok ]] || attest_evidence "$proof_file"
    fingerprint="$(bash "$script_dir/delta-fingerprint.sh" --staged 2>/dev/null </dev/null)"
    case "$fingerprint" in sha256:*) ;; 'DELTA: empty') fingerprint=vide ;; *) fingerprint=inconnue ;; esac
  else
    review=tf-status-en-echec; fingerprint=inconnue
  fi

  if [[ "$review" == delta-vide ]]; then
    blockers_key=sans-objet
    suite=sans-objet; suite_text="suite de tests : sans objet"
    # Un archivage demandé alors que rien n'est vu : rien en attente, autre dossier, ou chemins que
    # le client écrit autrement (lien symbolique, lecteur substitué). Rien n'a pu être jugé : comme
    # une panne, signalé, et refusé sous « refuse ».
    if [[ "$hook" -eq 1 && -z "$(vcs_pending_paths 2>/dev/null)" ]]; then review=aucun-changement; incomplete=1; refusing=1; fi
  else
    if [[ "$review" == tf-status-en-echec ]] || ! paths="$(vcs_pending_paths 2>/dev/null)"; then
      blockers_rc=1
    else
      blockers="$(list_blockers "$carrier" disque disque "$paths")" || blockers_rc=$?
    fi
    while IFS=$'\t' read -r ref natures texts; do
      [[ -n "$ref" ]] || continue
      if ! features_vcs_tracked || grep -Fx -- "$AI_CONTEXT_FEATURES_DIR/$ref.md" >/dev/null <<< "$paths"; then
        natures="$natures+non-date"
      fi
      dated="${dated:+$dated$'\n'}$ref"$'\t'"$natures"$'\t'"$texts"
    done <<< "$blockers"
    blockers="$dated"
    sum_blockers
    [[ "$blockers_key" == aucun ]] || incomplete=1
    [[ "$blocking" -eq 0 ]] || refusing=1
    ! review_gap || { incomplete=1; refusing=1; }
    # Attestation absente : signalée, jamais refusée (refusing n'est pas touché).
    [[ "$attestation" != non-attestee && "$attestation" != indisponible ]] || incomplete=1
  fi
  [[ "$incomplete" -eq 0 ]] || issue=signale
  [[ "$refusing" -eq 0 || "$barrier_mode" != refuse ]] || issue=refuse

  if [[ "$hook" -eq 1 ]]; then
    journal_add etape=archivage etat=controle "empreinte=$fingerprint" "reglage=$barrier_mode" "issue=$issue" \
      "relecture=$review" "niveau=${level:-aucun}" "porteuse=$(tr -cd 'A-Za-z0-9._/-' <<<"${carrier:-aucune}")" \
      "blocages=$blockers_key" "suite=$suite" "attestation=$attestation"
    warn_unknown_mode
    [[ "$issue" != passe ]] || return 0
  fi
  print_verdict
}

# ─── Avant le commit ──────────────────────────────────────────────────────────────────
run_check() {
  local head tree gesture=commit level="" carrier="" paths op
  local incomplete=0 refusing=0 issue=passe
  new_tmp_dir || return 1
  head="$(git rev-parse -q --verify 'HEAD^{commit}' || echo aucun)"

  for op in MERGE_HEAD:fusion CHERRY_PICK_HEAD:cherry-pick REVERT_HEAD:revert; do
    [[ ! -e "$(git rev-parse --git-path "${op%%:*}")" ]] || gesture="${op#*:}"
  done
  [[ ! -d "$(git rev-parse --git-path rebase-merge)" && ! -d "$(git rev-parse --git-path rebase-apply)" ]] || gesture=rebase

  # Relecture : le verdict appartient à check-review-evidence.sh.
  if [[ "$head" == aucun ]]; then
    review=premier-commit
  else
    read_evidence "$(bash "$script_dir/check-review-evidence.sh" --staged --warn 2>/dev/null </dev/null | sed -n 's/^REVIEW_EVIDENCE: //p')" "$AI_CONTEXT_FEATURES_DIR"
    carrier="$proof_carrier"
    level="$proof_level"
    [[ "$review" != ok ]] || attest_evidence "$proof_file"
  fi

  case "$review" in
    premier-commit|delta-vide) blockers_key=sans-objet ;;
    *)
      if ! paths="$(git -c core.quotepath=off diff --cached --name-only --no-renames 2>/dev/null)"; then
        blockers_rc=1
      elif features_vcs_tracked; then
        blockers="$(list_blockers "$carrier" HEAD index "$paths")" || blockers_rc=$?
      else
        blockers="$(list_blockers "$carrier" photo disque "$paths")" || blockers_rc=$?
      fi
      sum_blockers
      [[ "$blockers_key" == aucun ]] || incomplete=1
      [[ "$blocking" -eq 0 ]] || refusing=1
      ! review_gap || { incomplete=1; refusing=1; }
      # Attestation absente : signalée, jamais refusée (refusing n'est pas touché).
      [[ "$attestation" != non-attestee && "$attestation" != indisponible ]] || incomplete=1
      ;;
  esac
  [[ "$incomplete" -eq 0 ]] || issue=signale
  [[ "$refusing" -eq 0 || "$barrier_mode" != refuse ]] || issue=refuse

  # L'arbre est calculé sur une copie de l'index : `git commit -a` tient le verrou de l'original.
  cp -p "${GIT_INDEX_FILE:-$(git rev-parse --git-path index)}" "$tmp_dir/index" 2>/dev/null
  tree="$(GIT_INDEX_FILE="$tmp_dir/index" git write-tree 2>/dev/null)"
  suite=non-mesuree; suite_text="suite de tests : non mesurée à cette étape"
  if [[ "$hook" -eq 1 ]]; then
    [[ -n "$tree" ]] || return 1
    journal_add etape=commit etat=controle "geste=$gesture" "arbre=$tree" "parent=$head" \
      "reglage=$barrier_mode" "issue=$issue" "relecture=$review" "niveau=${level:-aucun}" \
      "porteuse=$(tr -cd 'A-Za-z0-9._/-' <<<"${carrier:-aucune}")" "blocages=$blockers_key" suite=non-mesuree \
      "attestation=$attestation"
    [[ "$issue" == refuse ]] || printf '%s %s %s\n' "$tree" "$head" "$(git_invocation)" > "$receipt_file"
    warn_unknown_mode
    [[ "$issue" != passe ]] || return 0
  elif [[ "$blockers_key" == sans-objet ]]; then
    suite=sans-objet; suite_text="suite de tests : sans objet"
  else
    read_suite "${tree:-aucun}"
    suite_text="$suite_text ; demandée à l'envoi seulement"
  fi

  print_verdict
}

# ─── À l'envoi ────────────────────────────────────────────────────────────────────────
# find_proof <base> <tête> <commit envoyé> : réunit les preuves qui portent cette empreinte, lues
# dans la branche envoyée puis sur le disque. Positionne review : trouvee, missing, delta-vide ou
# indisponible ; proof_root : leur dossier.
proof_root="" disk_proofs=()
find_proof() {
  local fp path rest listed rc=0
  fp="$(bash "$script_dir/delta-fingerprint.sh" --base="$1" --head="$2" 2>/dev/null </dev/null)"
  case "$fp" in
    'DELTA: empty') review=delta-vide; return 0 ;;
    sha256:*) ;;
    *) review=indisponible; return 0 ;;
  esac
  proof_root="$tmp_dir/preuves/${fp#sha256:}"
  listed="$(git grep --no-color -lF "delta: $fp" "$3" -- ":(glob)$AI_CONTEXT_FEATURES_DIR/*/*/review/*.md" 2>/dev/null)" || rc=$?
  [[ "$rc" -le 1 ]] || { review=indisponible; return 0; }
  while IFS= read -r path; do
    [[ -n "$path" ]] || continue
    path="${path#"$3:"}"; rest="${path#"$AI_CONTEXT_FEATURES_DIR"/}"
    mkdir -p "$proof_root/${rest%/*}" && git show "$3:$path" > "$proof_root/$rest" 2>/dev/null \
      || { review=indisponible; return 0; }
  done <<< "$listed"
  if [[ -n "${disk_proofs[0]+x}" ]]; then
    while IFS= read -r path; do
      [[ -n "$path" ]] || continue
      rest="${path#"$AI_CONTEXT_FEATURES_DIR"/}"
      [[ ! -f "$proof_root/$rest" ]] || continue
      mkdir -p "$proof_root/${rest%/*}" && cp "$path" "$proof_root/$rest" || { review=indisponible; return 0; }
    done <<< "$(grep -lF "delta: $fp" "${disk_proofs[@]}" 2>/dev/null)"
  fi
  if [[ -d "$proof_root" ]]; then review=trouvee; else review=missing; fi
}

# check_proof <base> <tête> : verdict de check-review-evidence.sh sur les preuves réunies.
check_proof() {
  read_evidence "$(bash "$script_dir/check-review-evidence.sh" --base="$1" --head="$2" --warn --evidence-root="$proof_root" 2>/dev/null </dev/null \
    | sed -n 's/^REVIEW_EVIDENCE: //p')" "$proof_root"
}

# merge_is_automatic <commit> : 0 si cette fusion de deux parents n'ajoute aucun changement propre.
# Sans `git merge-tree --write-tree` (Git antérieur à 2.38) : 1, la fusion demande sa relecture.
merge_is_automatic() {
  local merged
  ! git rev-parse -q --verify "$1^3" >/dev/null || return 1
  merged="$(git merge-tree --write-tree "$1^1" "$1^2" 2>/dev/null)" || return 1
  [[ "${merged%%$'\n'*}" == "$(git rev-parse "$1^{tree}")" ]]
}

gesture_of() { # geste noté pour un commit qui a échappé à la barrière, sinon rien
  [[ -f "$journal_file" ]] || return 0
  awk -F '\t' -v want="commit=$1" '
    /\tetat=echappe\t/ { g = ""; hit = 0; for (i = 3; i <= NF; i++) { if ($i == want) hit = 1; if (index($i, "geste=") == 1) g = substr($i, 7) } if (hit) found = g }
    END { if (found != "") printf " (%s)", found }' "$journal_file"
}

# judge_range <nature> <tête> <bases publiées, une par ligne> <ce que le serveur a déjà…>
# Positionne nothing_sent=1 sans rien écrire si la plage est vide.
nothing_sent=0
max_commits=50   # environ une seconde par commit relu : au-delà, seule la plage entière est cherchée
judge_range() {
  local nature="$1" head="$2" bases="$3" base commits total c first candidate negative="" other=""
  local coverage=aucune carriers="" level="" uncovered="" uncovered_n=0 pending="" too_long=0
  local incomplete=0 refusing=0 issue=passe paths before after
  shift 3
  nothing_sent=0
  commits="$(git rev-list --reverse "$head" --not "$@" 2>/dev/null)" || return 1
  [[ -n "$commits" ]] || { nothing_sent=1; return 0; }
  total="$(awk 'END { print NR }' <<< "$commits")"
  new_tmp_dir || return 1
  base="${bases%%$'\n'*}"
  disk_proofs=()
  for c in "$AI_CONTEXT_FEATURES_DIR"/*/*/review/*.md; do [[ ! -f "$c" ]] || disk_proofs+=("$c"); done
  blockers=""; blockers_rc=0; blockers_n=0

  attestation=sans-objet; attestation_why=""
  add_carrier() {
    attest_evidence "$proof_file"
    case ",$carriers," in *",$proof_carrier,"*) ;; *) carriers="${carriers:+$carriers,}$proof_carrier" ;; esac
    if [[ -z "$level" ]]; then level="$proof_level"; elif [[ "$level" != "$proof_level" ]]; then level=mixte; fi
  }
  add_uncovered() {
    uncovered_n=$((uncovered_n + 1))
    [[ "$uncovered_n" -gt 5 ]] || uncovered="${uncovered:+$uncovered, }$(git rev-parse --short=10 "$1")$(gesture_of "$1")"
  }

  if [[ -z "$base" ]]; then
    review=non-mesuree; blockers_key=non-mesures; incomplete=1
    read_suite "$head"
  else
    # 1. Une preuve pour la plage entière, depuis n'importe laquelle de ces bases publiées.
    while IFS= read -r candidate; do
      find_proof "$candidate" "$head" "$head"
      [[ "$review" != trouvee ]] || check_proof "$candidate" "$head"
      case "$review" in
        ok) coverage=plage; add_carrier; break ;;
        delta-vide) break ;;
        blocked|not-converged) negative="$review" ;;
        missing) ;;
        *) other="$review" ;;
      esac
    done <<< "$bases"
    # 2. Sinon, une preuve pour chaque commit ; un refus rendu sur la plage entière l'emporte.
    if [[ "$review" != ok && "$review" != delta-vide && -n "$negative" ]]; then
      review="$negative"
    elif [[ "$review" != ok && "$review" != delta-vide && "$total" -gt "$max_commits" ]]; then
      review="${other:-missing}"; too_long=1
    elif [[ "$review" != ok && "$review" != delta-vide ]]; then
      while IFS= read -r c; do
        first="$(git rev-parse -q --verify "$c^1")" || { add_uncovered "$c"; continue; }
        if git rev-parse -q --verify "$c^2" >/dev/null && merge_is_automatic "$c"; then continue; fi
        find_proof "$first" "$c" "$head"
        case "$review" in
          delta-vide) ;;
          trouvee) pending="$pending$first $c"$'\n' ;;
          *) [[ "$review" == missing ]] || other="$review"; add_uncovered "$c" ;;
        esac
      done <<< "$commits"
      # La validation d'une preuve coûte cher : inutile si un commit n'en a déjà aucune.
      if [[ "$uncovered_n" -eq 0 ]]; then
        while read -r first c; do
          [[ -n "$c" ]] || continue
          find_proof "$first" "$c" "$head"
          [[ "$review" != trouvee ]] || check_proof "$first" "$c"
          if [[ "$review" == ok ]]; then add_carrier; else other="$review"; add_uncovered "$c"; fi
        done <<< "$pending"
      fi
      if [[ "$uncovered_n" -eq 0 ]]; then review=ok; coverage=commits; else review="${other:-missing}"; fi
    fi

    if [[ "$review" == missing ]] && ! module_installed relectures; then review=sans-module; fi
    if [[ "$review" == delta-vide ]]; then
      blockers_key=sans-objet; suite=sans-objet; suite_text="suite de tests : sans objet"
    else
      before="$base"; after="$head"
      if ! features_vcs_tracked; then before=disque; after=disque; fi
      # Fichiers des commits envoyés ; pour une fusion, seulement ceux qu'elle change elle-même.
      if paths="$(git -c core.quotepath=off log --format= --name-only -c --no-renames "$head" --not "$@" 2>/dev/null)"; then
        blockers="$(list_blockers "$carriers" "$before" "$after" "$(LC_ALL=C sort -u <<< "$paths" | sed '/^$/d')")" || blockers_rc=$?
      else
        blockers_rc=1
      fi
      sum_blockers
      [[ "$blockers_key" == aucun ]] || incomplete=1
      # Fiches hors VCS : rien ne dit si ce blocage est plus ancien que les commits envoyés.
      [[ "$blocking" -eq 0 ]] || { [[ "$blockers_rc" -eq 0 ]] && ! features_vcs_tracked; } || refusing=1
      ! review_gap || { incomplete=1; refusing=1; }
      # Attestation absente : signalée, jamais refusée (refusing n'est pas touché).
      [[ "$review" != ok || ( "$attestation" != non-attestee && "$attestation" != indisponible ) ]] || incomplete=1
      read_suite "$head"
      case "$suite" in verte|non-configuree|non-mesurable) ;; *) incomplete=1; refusing=1 ;; esac
    fi
  fi
  [[ "$incomplete" -eq 0 ]] || issue=signale
  [[ "$refusing" -eq 0 || "$barrier_mode" != refuse ]] || issue=refuse

  if [[ "$hook" -eq 1 ]]; then
    journal_add etape=envoi etat=controle "nature=$nature" "base=${base:-inconnue}" "tete=$head" \
      "arbre=$(git rev-parse "$head^{tree}")" "commits=$total" "reglage=$barrier_mode" "issue=$issue" \
      "relecture=$review" "couverture=$coverage" "non-relus=$uncovered_n" "niveau=${level:-aucun}" \
      "porteuse=$(tr -cd 'A-Za-z0-9._/,-' <<<"${carriers:-aucune}")" "blocages=$blockers_key" "suite=$suite" \
      "attestation=$([[ "$review" == ok ]] && echo "$attestation" || echo sans-objet)"
    [[ "$issue" != passe ]] || return 0
  fi

  echo "BARRIERE: $issue relecture=$review blocages=$blockers_n suite=$suite plage=$([[ -z "$base" ]] && echo inconnue || git rev-parse --short=10 "$base")..$(git rev-parse --short=10 "$head") commits=$total"
  case "$review:$coverage" in
    ok:plage) echo "- relecture : valide pour toute la plage (niveau $level, fiche $carriers)" ;;
    ok:*) echo "- relecture : valide pour chacun des commits de la plage" ;;
    sans-module:*) echo "- relecture : module « relectures » non installé, aucune preuve cherchée" ;;
    delta-vide:*) echo "- relecture : sans objet, rien à relire (journaux, preuves ou contenu inchangé)" ;;
    non-mesuree:*) echo "- ⚠️  base inconnue : ce poste ne sait pas ce que le dépôt distant possède déjà ; relecture et blocages non mesurés" ;;
    *)
      if [[ "$too_long" -eq 1 ]]; then
        echo "- ⚠️  relecture : aucune preuve valide pour la plage entière ; plus de $max_commits commits, non cherchée commit par commit"
      elif [[ "$uncovered_n" -gt 0 ]]; then
        echo "- ⚠️  relecture : aucune preuve valide pour la plage, ni pour $uncovered_n de ses $total commits : $uncovered$([[ "$uncovered_n" -le 5 ]] || echo ", …")"
        [[ "$review" == missing ]] || echo "  Une preuve existe, mais elle n'est pas valide ($review)."
      else
        echo "- ⚠️  relecture : preuve de la plage non valable ($review)"
      fi
      ;;
  esac
  [[ "$review" != ok ]] || print_attestation
  print_blockers
  echo "- $suite_text"
  if [[ "$issue" == refuse ]]; then
    echo "  Envoi refusé (delivery.barrier: refuse) : relire la plage, lever le blocage ou lancer la suite, puis relancer."
    return 10
  fi
  if [[ "$issue" == signale ]]; then echo "  Signalé seulement$([[ "$hook" -eq 0 ]] || echo " : l'envoi est accepté")."; fi
  return 0
}

# judge_ref <nom du dépôt distant ou vide> <objet> <référence distante> <objet distant actuel>
sent_tips=()
judge_ref() {
  local name="$1" head remote_ref="$3" published="" nature=nouvelle bases="" c limits=0 known=()
  head="$(git rev-parse -q --verify "$2^{commit}" 2>/dev/null)" || return 0
  if [[ -n "$name" && -n "$(git for-each-ref --count=1 "refs/remotes/$name/")" ]]; then known+=("--remotes=$name"); fi
  if [[ ! "$4" =~ ^0+$ ]]; then
    nature=reecriture
    # Absent de ce poste : quelqu'un d'autre l'a envoyé ; les références suivies servent de base.
    if published="$(git rev-parse -q --verify "$4^{commit}" 2>/dev/null)"; then
      known+=("$published")
      if git merge-base --is-ancestor "$published" "$head" 2>/dev/null; then nature=avance; bases="$published"; fi
    fi
  fi
  case "$remote_ref" in refs/tags/*) nature=etiquette ;; esac
  known+=(${sent_tips[@]+"${sent_tips[@]}"})
  if [[ -n "${known[0]+x}" ]]; then
    c="$(git rev-list --boundary "$head" --not "${known[@]}" 2>/dev/null)" || return 1
    c="$(sed -n 's/^-//p' <<< "$c")"
    # shellcheck disable=SC2086 # une suite d'identifiants Git, un par mot
    [[ -z "$c" ]] || c="$(git merge-base --independent $c 2>/dev/null)" || return 1
    # Embranchement de la branche par défaut : publié lui aussi, et base usuelle d'une relecture.
    if [[ -n "$c$bases" && -n "$name" ]]; then
      c="$c"$'\n'"$(git merge-base "refs/remotes/$name/HEAD" "$head" 2>/dev/null)"
    fi
    while IFS= read -r c; do
      [[ -n "$c" && "$limits" -lt 10 ]] || continue
      case $'\n'"$bases"$'\n' in *$'\n'"$c"$'\n'*) continue ;; esac
      bases="${bases:+$bases$'\n'}$c"
      limits=$((limits + 1))
    done <<< "$c"
  fi
  sent_tips+=("$head")
  judge_range "$nature" "$head" "$bases" ${known[@]+"${known[@]}"}
}

run_pre_push() {
  local remote="$1" url="$2" name="" candidate lines line object target current refused=0 failed=0 rc
  lines="$(cat)"
  while IFS= read -r candidate; do
    [[ -n "$candidate" ]] || continue
    if [[ "$candidate" == "$remote" ]]; then name="$candidate"; break; fi
    # Envoi par adresse : le dépôt distant qui porte cette adresse, s'il y en a un.
    if [[ -z "$name" ]] && grep -Fx -- "$url" >/dev/null <<< "$(git remote get-url --push --all "$candidate" 2>/dev/null)"; then name="$candidate"; fi
  done <<< "$(git remote)"
  warn_unknown_mode
  while IFS= read -r line; do
    # Quatre champs ; le premier, la référence locale, peut contenir des espaces.
    read -r object target current <<< "$(awk 'NF >= 4 { print $(NF - 2), $(NF - 1), $NF }' <<< "$line")"
    [[ -n "$object" && ! "$object" =~ ^0+$ ]] || continue   # ligne vide, ou suppression
    rc=0; judge_ref "$name" "$object" "$target" "$current" || rc=$?
    case "$rc" in 0) ;; 10) refused=1 ;; *) failed=1 ;; esac
  done <<< "$lines"
  [[ "$refused" -eq 0 ]] || return 10
  return "$failed"
}

# Ce que `git push` publierait depuis la branche courante.
run_sending() {
  local branch name="" target="" published=0 head rc=0
  head="$(git rev-parse -q --verify 'HEAD^{commit}')" || { echo "BARRIERE: passe reason=rien-a-envoyer"; return 0; }
  if branch="$(git symbolic-ref -q --short HEAD)"; then
    name="$(git for-each-ref --format='%(push:remotename)' "refs/heads/$branch" | sed -n 1p)"
    target="$(git for-each-ref --format='%(push)' "refs/heads/$branch" | sed -n 1p)"
  fi
  [[ -n "$name" && "$name" != . ]] || { name=origin; target=""; }
  [[ -z "$branch" ]] || published="$(git rev-parse -q --verify "${target:-refs/remotes/origin/$branch}^{commit}" || echo 0)"
  judge_ref "$name" "$head" "refs/heads/$branch" "$published" || rc=$?
  [[ "$nothing_sent" -eq 0 ]] || echo "BARRIERE: passe reason=rien-a-envoyer"
  return "$rc"
}

run_range() {
  local base head rc=0
  base="$(git rev-parse -q --verify "$range_base^{commit}")" || usage "référence '$range_base' introuvable."
  head="$(git rev-parse -q --verify "$range_head^{commit}")" || usage "référence '$range_head' introuvable."
  judge_range demande "$head" "$(git merge-base --all "$base" "$head" 2>/dev/null)" "$base" || rc=$?
  [[ "$nothing_sent" -eq 0 ]] || echo "BARRIERE: passe reason=plage-vide"
  return "$rc"
}

# ─── Blocages au dernier commit, fiches hors VCS ──────────────────────────────────────
run_snapshot() {
  if features_vcs_tracked || [[ "$barrier_mode" == eteinte ]]; then rm -f "$snapshot_file"; return 0; fi
  if new_tmp_dir && blocked_index disque "$tmp_dir/photo" && mv "$tmp_dir/photo/index.json" "$snapshot_file"; then return 0; fi
  # Un ancien état ferait passer un blocage levé ou ajouté depuis pour ce qu'il n'est pas.
  rm -f "$snapshot_file"
  echo "BARRIERE: état des blocages non enregistré." >&2
  return 1
}

read_mode
case "$command_name" in
  check|pre-push|pre-checkin|geste)
    if [[ "$barrier_mode" == eteinte ]]; then
      [[ "$hook" -eq 1 ]] || echo "BARRIERE: eteinte"
      exit 0
    fi
    ;;
esac
case "$command_name" in
  check)
    if [[ "$provider" == tfvc ]]; then run_pending; elif [[ "$staged" -eq 1 ]]; then run_check; elif [[ "$sending" -eq 1 ]]; then run_sending; else run_range; fi
    exit $?
    ;;
  pre-push) run_pre_push "${push_args[0]}" "${push_args[1]}"; exit $? ;;
  pre-checkin) run_pending; exit $? ;;
  post-commit) run_post_commit; exit 0 ;;
  geste) run_gestures; exit 0 ;;
  snapshot) run_snapshot; exit $? ;;
  report) run_report; exit $? ;;
esac
