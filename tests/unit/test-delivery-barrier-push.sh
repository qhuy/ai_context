#!/bin/bash
# Barrière à l'envoi et à la demande (quality/review-evidence-gate) : de vrais envois vers un
# dépôt distant local, dans des dépôts Git jetables. Elle signale sans refuser, choisit sa base
# d'après ce que le serveur possède déjà, et lit le verdict de la suite sans jamais la lancer.
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-barrier-push.XXXXXX")"
trap '[[ -n "${KEEP:-}" ]] || rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
ok() { echo "  ✓ $*"; }
# Registre des relectures jetable : le vrai registre du poste n'est ni lu ni écrit.
export AI_CONTEXT_REVIEW_REGISTRY="$tmp/registre" XDG_STATE_HOME="$tmp/etat"

barrier=.ai/scripts/check-delivery-barrier.sh
suite=.ai/scripts/check-baseline-regression.sh
log="$tmp/log"

write_fiche() { # write_fiche <id> <touches|-> <blocage|->
  {
    printf -- '---\nid: %s\nscope: back\ntitle: %s\nstatus: active\ntype: feature\ndepends_on: []\n' "$1" "$1"
    if [[ "$2" == - ]]; then echo 'touches: []'; else printf 'touches:\n  - %s\n' "$2"; fi
    printf 'progress:\n  phase: review\n  step: "x"\n'
    if [[ "$3" == - ]]; then echo '  blockers: []'; else printf '  blockers:\n    - "%s"\n' "$3"; fi
    printf '  resume_hint: "x"\n  updated: 2026-12-20\n---\n# %s\n' "$1"
  } > ".docs/features/back/$1.md"
}

make_repo() { # make_repo <dossier> : dépôt et son dépôt distant « origin », branche « main » envoyée
  mkdir -p "$1/.ai" "$1/.docs/features/back" "$1/src"
  cp -R "$repo_root/.ai/scripts" "$1/.ai/scripts"
  cp -R "$repo_root/.ai/schema" "$1/.ai/schema"
  cp -R "$repo_root/.githooks" "$1/.githooks"
  chmod +x "$1"/.githooks/*
  git init -q --bare -b main "$1.git"
  cd "$1"
  git init -q -b main
  git config user.email test@example.com
  git config user.name Test
  git config commit.gpgsign false
  git config maintenance.auto false
  git config core.hooksPath .githooks
  git remote add origin "$1.git"
  printf '.ai/.baseline-results\n.ai/.feature-index*\n.ai/.session*\n' > .gitignore
  printf 'docs_root: ".docs"\nproject_id: "barrier-test"\nknowledge:\n  rule_declaration: off\nquality:\n  full_test_cmd: "bash suite.sh"\n' > .ai/config.yml
  printf 'echo tour >> "%s"\nexit "$(cat "%s")"\n' "$tmp/tours" "$tmp/code" > suite.sh
  write_fiche libre src/libre.ts -
  write_fiche directe src/directe.ts 'attente directe'
  echo seed > src/libre.ts; echo seed > src/directe.ts; echo seed > note.txt
  git add -A
  git commit -q --no-verify -m 'chore: état initial' 2> /dev/null
  git push -q --no-verify origin main
  git remote set-head origin main
}
echo 0 > "$tmp/code"; : > "$tmp/tours"
tours() { awk 'END { print NR }' "$tmp/tours"; }

set_mode() { mkdir -p .ai/project; printf 'delivery:\n  barrier: %s\n' "$1" > .ai/project/config.yml; }
# Réglage illisible : un dossier à la place du fichier, illisible aussi pour root (Docker).
unreadable_mode() { rm -rf .ai/project; mkdir -p .ai/project/config.yml; }
journal() { cat "$(git rev-parse --git-common-dir)/aic-barriere.journal" 2>/dev/null || true; }
pushes() { journal | awk '/\tetape=envoi\t/ { n++ } END { print n + 0 }'; }
last() { journal | awk '/\tetape=envoi\t/ { l = $0 } END { print l }'; }
has() { grep -F -- "$2" >/dev/null < "$1" || { cat "$1" >&2; fail "$3"; }; }
hasnt() { if grep -F -- "$2" >/dev/null < "$1"; then cat "$1" >&2; fail "$3"; fi; }
last_has() { case "$(last)" in *"$1"*) ;; *) last >&2; cat "$log" >&2; fail "$2" ;; esac; }

register() { # register <preuve> : la ligne qu'adverse-review.sh ajoute au registre après un dépôt
  local fp
  fp="$(bash -c '. .ai/scripts/_lib.sh && review_evidence_decisive_fingerprint "$1"' _ "$1")" || fail "empreinte de $1"
  printf 'v1\t2026-12-22T10:00:00Z\tdelta=%s\tpreuve=%s\tverdict=go\treviewer=codex\tcrossed=yes\tlevel=risky\n' \
    "$(sed -n 's/^delta: //p' "$1")" "$fp" >> "$AI_CONTEXT_REVIEW_REGISTRY"
}
proof_for() { # proof_for <empreinte> [verdict] [-] : déposée et inscrite au registre, sauf avec « - »
  mkdir -p .docs/features/back/libre/review
  printf -- '---\ndelta: %s\nbase:\nhead:\nreviewer: claude\nverdict: %s\nsource: adverse-review\nlevel: risky\ncrossed: yes\n---\nRevue de fixture.\nVERDICT: %s\n' \
    "$1" "${2:-go}" "${2:-go}" > ".docs/features/back/libre/review/2026-12-20-${1:7:8}.md"
  [[ "${3:-}" == - ]] || register ".docs/features/back/libre/review/2026-12-20-${1:7:8}.md"
}
proof_range() { proof_for "$(bash .ai/scripts/delta-fingerprint.sh --base="$1" --head="$2")" "${3:-go}" "${4:-}"; }
change() { # change <fichier> : modifie et indexe ; un fichier couvert reçoit sa trace au journal de la fiche
  local id="${1#src/}"; id="${id%.ts}"
  echo "$RANDOM $RANDOM" >> "$1"; git add "$1"
  case "$1" in src/*) printf -- '- trace %s\n' "$RANDOM" >> ".docs/features/back/$id.worklog.md"; git add .docs 2>/dev/null || true ;; esac
}
commit() { git commit -q "$@" > "$tmp/commit.log" 2>&1 || { cat "$tmp/commit.log" >&2; fail "commit"; }; }
commit_proved() { # commit relu : preuve déposée avant le commit, comme en vrai
  proof_for "$(bash .ai/scripts/delta-fingerprint.sh --staged)"; git add .docs; commit -m "$1"
}
branch() { git checkout -q --no-track -b "$1" "${2:-origin/main}"; }
run_suite() { bash "$suite" > "$tmp/suite.log" 2>&1 || true; }
sent() { git push "$@" > "$log" 2>&1 || { cat "$log" >&2; fail "envoi refusé : git push $*"; }; }
denied() { local rc=0; git push "$@" > "$log" 2>&1 || rc=$?; [[ "$rc" -ne 0 ]] || fail "envoi accepté : git push $*"; }

make_repo "$tmp/repo"

# ─── Branche nouvelle ───
branch nue; change note.txt; commit -m 'chore: nue'
sent origin nue
has "$log" 'BARRIERE: signale relecture=missing' "plage sans relecture non signalée"
has "$log" "suite de tests : aucun verdict" "suite non mémorisée non signalée"
has "$log" "Signalé seulement" "envoi signalé sans dire qu'il passe"
last_has "base=$(git rev-parse origin/main)" "branche nouvelle : base autre que le dernier commit publié"
last_has "tete=$(git rev-parse HEAD)" "tête absente du journal"
last_has 'nature=nouvelle' "nature de l'envoi"
last_has 'commits=1' "nombre de commits"
last_has 'suite=non-memorisee' "suite non mémorisée absente du journal"
last_has 'issue=signale' "issue"
[[ "$(tours)" -eq 0 ]] || fail "la barrière a lancé la suite"
ok "branche nouvelle, sans relecture ni suite : signalée, envoyée"

# ─── Suite mémorisée avant le commit, relecture par commit : silence ───
branch relue; change src/libre.ts
proof_for "$(bash .ai/scripts/delta-fingerprint.sh --staged)"; git add .docs
run_suite; has "$tmp/suite.log" 'BASELINE: ok' "suite de fixture"
commit -m 'fix: relue'
before="$(tours)"
sent origin relue
hasnt "$log" 'BARRIERE' "commit relu et testé avant le commit : signalé"
last_has 'relecture=ok' "relecture"; last_has 'suite=verte' "verdict d'avant le commit non retrouvé"
last_has 'porteuse=back/libre' "fiche porteuse"; last_has 'issue=passe' "issue"
[[ "$(tours)" -eq "$before" ]] || fail "la barrière a relancé la suite"
ok "suite jouée avant le commit et retrouvée à l'envoi : silence"

# ─── Branche déjà envoyée : seul l'ajout est jugé ───
git checkout -q nue; change src/libre.ts; commit_proved 'fix: ajout'; run_suite
published="$(git rev-parse origin/nue)"
sent origin nue
hasnt "$log" 'BARRIERE' "deuxième envoi : la partie déjà publiée est rejugée"
last_has "base=$published" "deuxième envoi : base autre que la tête déjà publiée"
last_has 'nature=avance' "nature du deuxième envoi"
ok "branche déjà envoyée : la base est ce que le serveur a déjà"

# ─── Deuxième envoi après intégration de main : le contenu de main n'est pas à relire ici ───
git checkout -q main; change autre.txt; commit --no-verify -m 'chore: main avance'; git push -q --no-verify origin main
git checkout -q nue; git merge -q -m 'chore: intégrer main' main > /dev/null 2>&1; run_suite
sent origin nue
last_has 'relecture=ok' "fusion automatique de commits déjà publiés signalée"
ok "fusion sans changement propre : couverte"

# ─── Plage relue en entier ───
branch plage; change note.txt; commit -m 'chore: un'; change src/libre.ts; commit -m 'fix: deux'; worklog_file=.docs/features/back/libre.worklog.md
proof_range origin/main HEAD; echo trace >> "$worklog_file"; git add .docs; commit -m 'docs: preuve'
run_suite
sent origin plage
hasnt "$log" 'BARRIERE' "plage relue en entier signalée"
last_has 'couverture=plage' "couverture par la plage"; last_has 'commits=3' "compte"
last_has 'attestation=attestee' "preuve recopiée avant contrôle : attestation perdue"
ok "plage relue en entier : silence"
# Plage relue avec un verdict bloquant : jamais couverte.
branch bloquee; change note.txt; commit -m 'chore: a'; proof_range origin/main HEAD blocked; git add .docs; commit -m 'docs: preuve'
sent origin bloquee
last_has 'relecture=blocked' "relecture bloquante passée pour valable"

# ─── Commits hors contrôle : --no-verify, cherry-pick, rebase ───
branch contournee; change src/libre.ts; commit_proved 'fix: relu'
echo x > nv.txt; git add nv.txt; commit --no-verify -m 'chore: nv'
sent origin contournee
has "$log" "$(git rev-parse --short=10 HEAD) (no-verify)" "commit --no-verify non nommé"
last_has 'non-relus=1' "compte des commits non relus"
branch source; echo c > pick.txt; git add pick.txt; commit -m 'chore: source'
branch cueillie; git cherry-pick source > /dev/null 2>&1
sent origin cueillie
has "$log" "$(git rev-parse --short=10 HEAD) (cherry-pick)" "cherry-pick non nommé"
git checkout -q -b rejouee source; git rebase -q --force-rebase origin/nue > /dev/null 2>&1
sent origin rejouee
has "$log" "$(git rev-parse --short=10 HEAD) (rebase)" "rebase non nommé"
ok "--no-verify, cherry-pick, rebase : nommés à l'envoi"

# ─── Fiche liée bloquée ; blocage inscrit par la plage ───
branch fiche; change src/directe.ts; commit_proved 'fix: directe'; run_suite
sent origin fiche
has "$log" 'back/directe (fichier couvert, fiche ou journal indexé) — attente directe' "fiche liée bloquée non signalée"
last_has 'blocages=back/directe:touches+indexee' "blocage absent du journal"; last_has 'relecture=ok' "relecture"
branch inscrit; write_fiche libre src/libre.ts 'nouveau blocage'; change src/libre.ts; commit_proved 'fix: inscrit'; run_suite
sent origin inscrit
last_has 'blocages=aucun' "blocage inscrit par la plage signalé contre elle"
ok "blocages : fiche liée signalée, blocage inscrit par la plage ignoré"

# ─── Journaux seuls ───
branch journaux; echo trace >> "$worklog_file"; git add .docs; commit -m 'docs: journal'
sent origin journaux
hasnt "$log" 'BARRIERE' "journaux seuls signalés"
last_has 'relecture=delta-vide' "journaux seuls mal notés"; last_has 'suite=sans-objet' "suite exigée pour des journaux"
ok "journaux seuls : silence"

# ─── Suite rouge, héritée, sans lancement ───
branch rouge; change src/libre.ts; commit_proved 'fix: rouge'
echo 1 > "$tmp/code"; run_suite; has "$tmp/suite.log" 'BASELINE: preexisting' "rouge hérité attendu"
sent origin rouge
has "$log" 'rouge, héritée de la base' "rouge hérité non dit"
last_has 'suite=heritee' "rouge hérité compté autrement"; last_has 'issue=signale' "rouge hérité compté comme vert"
echo 0 > "$tmp/code"
ok "rouge hérité : jamais compté comme vert"

# ─── Étiquette, suppression, plusieurs références, cible autre que la branche par défaut ───
before="$(pushes)"
git tag v0 origin/main; sent origin v0
hasnt "$log" 'BARRIERE' "étiquette sur un commit publié signalée"
sent origin :rouge
hasnt "$log" 'BARRIERE' "suppression signalée"
[[ "$(pushes)" -eq "$before" ]] || fail "étiquette publiée ou suppression comptée comme un envoi contrôlé"
branch etiquetee; change note.txt; commit -m 'chore: étiquetée'; git tag -a v1 -m v1
sent origin v1
has "$log" 'relecture=missing' "étiquette sur un contenu neuf non contrôlée"; last_has 'nature=etiquette' "nature étiquette"
branch multi-a; change note.txt; commit -m 'chore: a'; git checkout -q -b multi-b; change src/libre.ts; commit_proved 'fix: b'
before="$(pushes)"
sent origin multi-a multi-b
[[ "$(pushes)" -eq $((before + 2)) ]] || fail "une ligne par référence attendue"
[[ "$(grep -c 'commits=1' "$log")" -eq 2 ]] || { cat "$log" >&2; fail "la seconde référence rejuge les commits de la première"; }
git checkout -q -b version origin/nue; git push -q --no-verify origin version
git checkout -q -b sur-version; change note.txt; commit -m 'chore: sur version'
sent origin sur-version
last_has "base=$(git rev-parse origin/version)" "cible autre que la branche par défaut : base fausse"; last_has 'commits=1' "commits d'une autre cible"
change note.txt; commit -m 'chore: vers version'; sent origin HEAD:version
last_has 'commits=1' "envoi vers une branche de version"
git commit -q --amend --no-edit > /dev/null 2>&1; sent --force origin HEAD:version
last_has 'nature=reecriture' "réécriture"; last_has 'commits=1' "commits d'une réécriture"
ok "étiquette, suppression, plusieurs références, autre cible, réécriture"

# ─── Base impossible à établir : dit et noté, sans deviner ───
git init -q --bare -b main "$tmp/inconnu.git"
sent "$tmp/inconnu.git" HEAD:essai
has "$log" 'base inconnue' "base inconnue tue"
last_has 'base=inconnue' "base inconnue absente du journal"; last_has 'relecture=non-mesuree' "relecture devinée"
# La même branche, déjà là : la référence envoyée suffit comme base.
change note.txt; commit -m 'chore: encore'; sent "$tmp/inconnu.git" HEAD:essai
last_has "base=$(git rev-parse HEAD^)" "base d'une branche présente sur un serveur sans nom"
sent "$tmp/repo.git" HEAD:par-adresse
last_has 'nature=nouvelle' "envoi par adresse"; hasnt "$log" 'base inconnue' "adresse d'un dépôt distant connu non reconnue"
git checkout -q --orphan racine; git rm -rqf --cached . ; git add note.txt; commit --no-verify -m 'chore: racine'
sent origin racine
last_has 'base=inconnue' "historique sans ancêtre publié : base devinée"
git checkout -qf main
ok "base inconnue : dite, notée, jamais refusée"

# ─── Preuve d'une branche qui n'est pas extraite ───
branch ailleurs; change src/libre.ts; commit_proved 'fix: ailleurs'; run_suite; git checkout -q main
sent origin ailleurs
hasnt "$log" 'BARRIERE' "preuve enregistrée dans la branche envoyée non lue"
ok "branche envoyée sans être extraite : sa preuve est lue dans son contenu"

# ─── À la demande ───
git checkout -q contournee
bash "$barrier" check --base=origin/main --head=HEAD > "$log" 2>&1 || fail "plage à la demande en échec"
has "$log" 'BARRIERE: signale relecture=missing' "plage à la demande"
has "$log" 'commits=2' "plage à la demande : compte"
before="$(pushes)"
branch demande; change note.txt; commit -m 'chore: demande'
bash "$barrier" check --envoi > "$log" 2>&1 || fail "check --envoi"
has "$log" 'commits=1' "check --envoi : plage"
git checkout -q relue; bash "$barrier" check --envoi > "$log" 2>&1
has "$log" 'BARRIERE: passe reason=rien-a-envoyer' "rien à envoyer"
[[ "$(pushes)" -eq "$before" ]] || fail "une lecture à la demande a écrit au journal"
for bad in '--base=origin/main' '--base=absente --head=HEAD' '--staged --envoi'; do
  read -ra words <<< "$bad"
  rc=0; bash "$barrier" check "${words[@]}" > /dev/null 2>&1 || rc=$?
  [[ "$rc" -eq 2 ]] || fail "check $bad : code 2 attendu, reçu $rc"
done
ok "à la demande : plage nommée, envoi simulé, rien au journal"

# ─── aic.sh ship : affiche la barrière, garde son code de sortie ───
git checkout -q demande; codes=""
for mode in eteinte refuse; do
  set_mode "$mode"; rc=0; bash .ai/scripts/aic.sh ship > "$log" 2>&1 || rc=$?
  codes="$codes $rc"
done
has "$log" '> BARRIERE: refuse relecture=' "aic.sh ship n'affiche pas la barrière"
[[ "$codes" == ' 0 0' || "$codes" == ' 1 1' ]] || fail "aic.sh ship : codes$codes selon le réglage de la barrière"
rm -rf .ai/project
ok "aic.sh ship : barrière affichée, code de sortie inchangé"

# ─── Relevé ───
bash "$barrier" report --seuil-envois=3 > "$log" 2>&1 || { cat "$log" >&2; fail "relevé"; }
has "$log" 'BARRIERE_ENVOIS: envois=' "ligne des envois"
has "$log" 'objectif=3 atteint=oui' "seuil des envois"
for rule in "tout à l'envoi" "relecture au commit, revérifiée à l'envoi" "suite à l'envoi seulement"; do has "$log" "- $rule" "règle candidate « $rule »"; done
[[ "$(sed -nE 's/^- tout à l.envoi.* : [0-9]+ commits, ([0-9]+) envois.*/\1/p' "$log")" == "$(journal | awk -F '\t' '
  /\tetape=envoi\t/ && !/base=inconnue/ { k = ""; for (i = 3; i <= NF; i++) if ($i ~ /^(tete|base)=/) k = k $i; r[k] = $0 }
  END { for (k in r) if (r[k] !~ /relecture=(ok|delta-vide)/ || r[k] ~ /suite=(non-memorisee|heritee|rouge|indisponible)/) n++; print n + 0 }')" ]] || { cat "$log" >&2; fail "compte « tout à l'envoi »"; }
bash "$barrier" report > "$log" 2>&1; has "$log" 'objectif=20' "seuil de 20 envois par défaut"
if journal | grep -E 'attente|/Users/|/home/|note\.txt|contournee|origin' >/dev/null; then fail "journal : nom de branche, de fichier, texte ou chemin"; fi
ok "relevé : envois comptés, seuil, règles candidates"

# Un envoi, ou un commit, retenté compte une fois, selon son dernier état.
tally="$(git rev-parse --git-common-dir)/aic-barriere.journal"; cp "$tally" "$tmp/journal.bak"
row() { printf 'v1\t2026-12-20T10:00:00Z\tetape=envoi\tetat=controle\tbase=b\ttete=%s\tissue=%s\trelecture=%s\tblocages=aucun\tsuite=verte\n' "$@"; }
point() { printf 'v1\t2026-12-20T10:00:00Z\tetape=commit\tetat=controle\tarbre=%s\tparent=%s\tissue=%s\trelecture=ok\tblocages=aucun\n' "$(git rev-parse 'HEAD^{tree}')" "$(git rev-parse 'HEAD^1')" "$1"; }
{ row t1 refuse missing; row t1 refuse missing; row t2 refuse missing; row t2 passe ok; row t3 passe ok; row t3 refuse missing
  point refuse; point refuse; } > "$tally"
bash "$barrier" report > "$log" 2>&1; has "$log" 'envois=1 objectif=20 atteint=non sans-base=0 refuses=2' "envoi retenté compté plusieurs fois"
has "$log" 'commits=0 objectif=50 atteint=non introuvables=0 refuses=1' "commit refusé deux fois compté deux fois"
point passe >> "$tally"; bash "$barrier" report > "$log" 2>&1
has "$log" 'commits=1 objectif=50 atteint=non introuvables=0 refuses=0' "commit refusé puis accepté encore compté refusé"
cp "$tmp/journal.bak" "$tally"
ok "relevé : un envoi ou un commit retenté compte une fois"

# ─── Script cassé ou absent : l'envoi passe ; la branche par défaut reste protégée ───
git checkout -q main; cp "$barrier" "$tmp/barriere.bak"
for state in cassée absente; do
  if [[ "$state" == cassée ]]; then printf '#!/bin/bash\nexit 7\n' > "$barrier"; else rm "$barrier"; fi
  branch "panne-$state"; git commit -q --no-verify --allow-empty -m panne 2> /dev/null
  sent origin "panne-$state"
  has "$log" 'BARRIERE: indisponible' "barrière $state : tue"
  denied --force origin HEAD~2:main
  has "$log" 'Envoi refusé' "barrière $state : protection de la branche par défaut perdue"
  set_mode refuse; git commit -q --no-verify --allow-empty -m panne2 2> /dev/null
  denied origin "panne-$state"; rm -rf .ai/project
  unreadable_mode; git commit -q --no-verify --allow-empty -m panne3 2> /dev/null
  denied origin "panne-$state"
  has "$log" 'réglage delivery.barrier illisible ; envoi refusé' "barrière $state, réglage illisible : refus non expliqué"
  has "$log" 'git push --no-verify' "barrière $state, réglage illisible : contournement non dit"
  rm -rf .ai/project
  # Le lecteur lui-même ne se charge pas : cassé avec la barrière cassée, absent avec la barrière absente.
  cp .ai/scripts/_lib.sh "$tmp/lib.bak"
  if [[ "$state" == cassée ]]; then printf 'if then\n' > .ai/scripts/_lib.sh; else rm .ai/scripts/_lib.sh; fi
  denied origin "panne-$state"
  has "$log" 'réglage delivery.barrier illisible ; envoi refusé' "barrière $state, _lib.sh hors d'usage : refus non expliqué"
  cp "$tmp/lib.bak" .ai/scripts/_lib.sh
done
cp "$tmp/barriere.bak" "$barrier"; git checkout -qf main
ok "barrière absente ou cassée : envoi accepté, refus historique intact ; réglage ou lecteur illisible : refusé"

# Bibliothèque commune en panne, vraie barrière : elle s'arrête en erreur au lieu de passer pour un succès ;
# le réglage ne se lit pas non plus, donc l'envoi est refusé, quel que soit le projet.
cp .ai/scripts/_lib.sh "$tmp/lib.bak"
for state in cassée tronquée absente; do
  branch "lib-$state"; git commit -q --no-verify --allow-empty -m lib 2> /dev/null
  case "$state" in
    cassée) printf 'if then\n' > .ai/scripts/_lib.sh ;;
    tronquée) echo 'AI_CONTEXT_FEATURES_DIR=.docs/features' > .ai/scripts/_lib.sh ;;
    absente) rm .ai/scripts/_lib.sh ;;
  esac
  set_mode signale; denied origin "lib-$state"; has "$log" 'BARRIERE: indisponible' "_lib.sh $state : panne tue"
  has "$log" 'réglage delivery.barrier illisible ; envoi refusé' "_lib.sh $state : refus non expliqué"
  rm -rf .ai/project; cp "$tmp/lib.bak" .ai/scripts/_lib.sh
done
git checkout -qf main
ok "_lib.sh tronquée, cassée ou absente avec la vraie barrière : panne dite, envoi refusé"

# ─── Réglage illisible : la vraie barrière tombe en panne, l'envoi est refusé ───
branch illisible; git commit -q --no-verify --allow-empty -m illisible 2> /dev/null
unreadable_mode
denied origin illisible
has "$log" 'réglage illisible' "réglage illisible : panne de la barrière non dite"
has "$log" 'réglage delivery.barrier illisible ; envoi refusé' "réglage illisible : refus non expliqué"
hasnt "$log" 'BARRIERE: signale' "réglage illisible lu comme « signale »"
rm -rf .ai/project; git checkout -qf main
ok "réglage illisible : barrière en panne, envoi refusé"

# ─── Éteinte, puis « refuse » ───
set_mode eteinte; before="$(pushes)"
branch eteinte; change note.txt; commit -m 'chore: e'; sent origin eteinte
hasnt "$log" 'BARRIERE' "barrière éteinte bavarde"; [[ "$(pushes)" -eq "$before" ]] || fail "journal écrit, barrière éteinte"
set_mode refuse
printf '.ai/project/\n' >> "$(git rev-parse --git-common-dir)/info/exclude"
branch refusee; change src/libre.ts; commit --no-verify -m 'fix: r'
denied origin refusee
has "$log" 'BARRIERE: refuse relecture=missing' "refus non expliqué"; last_has 'issue=refuse' "refus absent du journal"
git -C "$tmp/repo.git" rev-parse -q --verify refs/heads/refusee > /dev/null && fail "branche envoyée malgré le refus"
proof_range origin/main HEAD; git add .docs; commit --no-verify -m 'docs: preuve'
denied origin refusee
has "$log" 'relecture=ok' "relecture de la plage non vue"; has "$log" 'suite=non-memorisee' "suite non exigée"
run_suite; sent origin refusee
hasnt "$log" 'BARRIERE' "passage bavard"
git checkout -q -b inconnue; sent "$tmp/inconnu.git" HEAD:nouvelle
has "$log" 'base inconnue' "base inconnue tue en mode refuse"
# Preuve inconnue du registre : signalée à l'envoi, jamais refusée, même sous « refuse ».
branch inventee; change src/libre.ts; commit --no-verify -m 'fix: i'
proof_range origin/main HEAD go -; git add .docs; commit --no-verify -m 'docs: preuve inventée'; run_suite
sent origin inventee
has "$log" 'BARRIERE: signale relecture=ok' "plage à preuve inconnue du registre : refusée ou non signalée"
has "$log" 'le registre des relectures de ce poste ne connaît pas cette preuve' "plage à preuve inconnue : attestation non dite"
last_has 'attestation=non-attestee' "plage à preuve inconnue : journal"; last_has 'issue=signale' "plage à preuve inconnue : issue"
bash "$barrier" report > "$log" 2>&1
[[ "$(grep '^Attestation' "$log" | tail -1)" == *' 1 non attestées, 0 indisponibles, 0 déclaratives ; 0 lignes plus anciennes'* ]] \
  || { cat "$log" >&2; fail "relevé : attestation des envois"; }
rm -rf .ai/project
ok "réglage refuse : vrai refus, vrai passage ; base inconnue jamais refusée"

# ─── Reçu d'un commit abandonné ───
git checkout -q main; branch abandon
mkdir "$tmp/hooks" "$tmp/sans-ps"; cp .githooks/* "$tmp/hooks/"
printf '#!/bin/bash\nbash .ai/scripts/check-commit-features.sh "$1"\nexit 1\n' > "$tmp/hooks/commit-msg"
printf '#!/bin/bash\nexit 1\n' > "$tmp/sans-ps/ps"; chmod +x "$tmp/sans-ps/ps"
for ps in présent interdit; do
  path="$PATH"; [[ "$ps" == présent ]] || path="$tmp/sans-ps:$PATH"
  change note.txt
  PATH="$path" git -c core.hooksPath="$tmp/hooks" commit -q -m 'chore: abandonné' > "$log" 2>&1 && fail "commit de fixture non abandonné"
  has "$log" 'BARRIERE: signale' "essai non contrôlé"
  PATH="$path" git commit -q --no-verify -m 'chore: abandonné' > "$log" 2>&1
  has "$log" 'commit non contrôlé' "ps $ps : reçu d'un commit abandonné pris pour un contrôle"
  change note.txt; PATH="$path" git commit -q -m 'chore: ordinaire' > "$log" 2>&1
  hasnt "$log" 'non contrôlé' "ps $ps : commit ordinaire cru non contrôlé"
done
ok "commit abandonné puis --no-verify : visible, avec ou sans ps"

# ─── Fiches hors Git : un blocage inscrit par le commit ne se signale pas lui-même ───
make_repo "$tmp/horsgit"
git rm -rq --cached .docs; echo '/.docs/' >> .gitignore
printf 'features:\n  vcs_tracked: false\n' >> .ai/config.yml
git add -A; git commit -q --no-verify -m 'chore: fiches hors Git' > /dev/null 2>&1
hors() { # hors <blocage|-> : nouvelle version de la fiche et du code, commit relu
  write_fiche libre src/libre.ts "$1"; change src/libre.ts
  proof_for "$(bash .ai/scripts/delta-fingerprint.sh --staged)"
  local rc=0; git commit -q -m 'fix: hors' > "$log" 2>&1 || rc=$?; return "$rc"
}
for mode in signale refuse; do
  printf 'docs_root: ".docs"\nknowledge:\n  rule_declaration: off\nfeatures:\n  vcs_tracked: false\ndelivery:\n  barrier: %s\n' "$mode" > .ai/config.yml
  git add -A; git commit -q --no-verify -m 'chore: réglage' > /dev/null 2>&1
  hors "inscrit $mode" || { cat "$log" >&2; fail "$mode : inscription refusée"; }
  hasnt "$log" 'blocage ouvert' "$mode : blocage inscrit par le commit signalé contre lui"
  hors "reformulé $mode" || { cat "$log" >&2; fail "$mode : reformulation refusée"; }
  hasnt "$log" 'blocage ouvert' "$mode : blocage reformulé signalé contre le commit"
  rc=0; hors "reformulé $mode" || rc=$?
  has "$log" "reformulé $mode" "$mode : blocage ancien non signalé"
  [[ "$rc" -eq "$([[ "$mode" == refuse ]] && echo 1 || echo 0)" ]] || fail "$mode : code $rc pour un blocage ancien"
  hors - || { cat "$log" >&2; fail "$mode : levée refusée"; }
  hasnt "$log" 'blocage ouvert' "$mode : blocage levé signalé"
done
# État d'avant inconnu : jamais pris pour « aucun blocage ».
rm -f "$(git rev-parse --git-path aic-barriere.blocages)"
if hors 'sans photo'; then fail "état d'avant inconnu accepté en mode refuse"; fi
has "$log" 'docs-baseline.sh --write' "remède non dit"
# Un ancien post-commit, sans la barrière, entretient quand même cet état par docs-baseline.sh.
bash .ai/scripts/docs-baseline.sh --write > /dev/null
[[ -f "$(git rev-parse --git-path aic-barriere.blocages)" ]] || fail "docs-baseline.sh n'enregistre pas l'état des blocages"
git checkout -q -b hors; git commit -q --no-verify -m 'fix: hors' > /dev/null 2>&1
proof_range origin/main HEAD
sent origin hors   # en mode refuse : l'ancienneté du blocage est inconnue, il est seulement signalé
has "$log" 'sans photo' "fiche bloquée hors Git tue à l'envoi"; last_has 'issue=signale' "issue"
last_has 'relecture=ok' "preuve sur le disque non lue"
ok "fiches hors Git : inscrit, reformulé, ancien, levé ; signalé sans refus à l'envoi"

echo 'PASS test-delivery-barrier-push'
