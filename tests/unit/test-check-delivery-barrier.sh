#!/bin/bash
# Barrière au commit (quality/review-evidence-gate) : de vrais commits dans des dépôts
# Git jetables. Elle signale sans refuser, tient un journal commun aux copies de travail,
# et ne refuse que sous le réglage « refuse ».
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-delivery-barrier.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
ok() { echo "  ✓ $*"; }
# Registre des relectures jetable : le vrai registre du poste n'est ni lu ni écrit.
export AI_CONTEXT_REVIEW_REGISTRY="$tmp/registre" XDG_STATE_HOME="$tmp/etat"

barrier=.ai/scripts/check-delivery-barrier.sh

write_fiche() { # write_fiche <id> <touches|-> <touches_shared|-> <blocage|->
  {
    printf -- '---\nid: %s\nscope: back\ntitle: %s\nstatus: active\ntype: feature\ndepends_on: []\n' "$1" "$1"
    if [[ "$2" == - ]]; then echo 'touches: []'; else printf 'touches:\n  - %s\n' "$2"; fi
    if [[ "$3" != - ]]; then printf 'touches_shared:\n  - %s\n' "$3"; fi
    printf 'progress:\n  phase: review\n  step: "x"\n'
    if [[ "$4" == - ]]; then echo '  blockers: []'; else printf '  blockers:\n    - "%s"\n' "$4"; fi
    printf '  resume_hint: "x"\n  updated: 2026-12-20\n---\n# %s\n' "$1"
  } > ".docs/features/back/$1.md"
}

make_repo() {
  mkdir -p "$1/.ai" "$1/.docs/features/back" "$1/src"
  cp -R "$repo_root/.ai/scripts" "$1/.ai/scripts"
  cp -R "$repo_root/.ai/schema" "$1/.ai/schema"
  cp -R "$repo_root/.githooks" "$1/.githooks"
  chmod +x "$1"/.githooks/*
  cd "$1"
  git init -q -b main
  git config user.email test@example.com
  git config user.name Test
  git config commit.gpgsign false
  git config maintenance.auto false
  git config core.hooksPath .githooks
  printf 'docs_root: ".docs"\nproject_id: "barrier-test"\nknowledge:\n  rule_declaration: off\n' > .ai/config.yml
  write_fiche libre src/libre.ts - -
  write_fiche directe src/directe.ts - 'attente directe'
  write_fiche partagee - src/partagee.ts 'attente partagee'
  write_fiche porteuse - - 'attente porteuse'
  for f in libre directe partagee; do echo seed > "src/$f.ts"; done
  echo seed > note.txt
}

set_mode() {
  mkdir -p .ai/project
  printf 'delivery:\n  barrier: %s\n' "$1" > .ai/project/config.yml
}
# Réglage illisible : un dossier à la place du fichier, illisible aussi pour root (Docker).
unreadable_mode() { rm -rf .ai/project; mkdir -p .ai/project/config.yml; }
# Fraîcheur lisible, barrière illisible : le fichier du projet déclare la seule règle de
# fraîcheur, le fichier commun est illisible. Au commit, la fraîcheur passe et la barrière
# ne lit pas son réglage. common_restore remet le fichier commun suivi.
common_unreadable_mode() {
  rm -rf .ai/project .ai/config.yml; mkdir -p .ai/project .ai/config.yml
  printf 'freshness:\n  shared_exact_policy: primary\n' > .ai/project/config.yml
}
common_restore() { rm -rf .ai/project .ai/config.yml; git checkout -q -- .ai/config.yml; }
journal() { cat "$(git rev-parse --git-common-dir)/aic-barriere.journal" 2>/dev/null || true; }
journal_lines() { journal | awk 'END { print NR }'; }
last() { journal | tail -1; }
has() { grep -F -- "$2" >/dev/null <<<"$(cat "$1")" || { cat "$1" >&2; fail "$3"; }; }
hasnt() { if grep -F -- "$2" >/dev/null <<<"$(cat "$1")"; then cat "$1" >&2; fail "$3"; fi; }
last_has() { grep -F -- "$1" >/dev/null <<<"$(last)" || { last >&2; fail "$2"; }; }

worklog() { printf '\n- trace %s\n' "$RANDOM" >> ".docs/features/back/$1.worklog.md"; git add ".docs/features/back/$1.worklog.md"; }
register() { # register <preuve> : la ligne qu'adverse-review.sh ajoute au registre après un dépôt
  local fp
  fp="$(bash -c '. .ai/scripts/_lib.sh && review_evidence_decisive_fingerprint "$1"' _ "$1")" || fail "empreinte de $1"
  printf 'v1\t2026-12-22T10:00:00Z\tdelta=%s\tpreuve=%s\tverdict=go\treviewer=codex\tcrossed=yes\tlevel=risky\n' \
    "$(sed -n 's/^delta: //p' "$1")" "$fp" >> "$AI_CONTEXT_REVIEW_REGISTRY"
}
proof() { # proof <fiche> [verdict] [source] [registre|-] : dépose une preuve pour l'index courant
  local fp file
  fp="$(bash .ai/scripts/delta-fingerprint.sh --staged)"
  file=".docs/features/back/$1/review/2026-12-20-${fp:7:8}.md"
  mkdir -p ".docs/features/back/$1/review"
  printf -- '---\ndelta: %s\nbase:\nhead:\nreviewer: claude\nverdict: %s\nsource: %s\nlevel: risky\ncrossed: yes\n---\nRevue de fixture.\nVERDICT: %s\n' \
    "$fp" "${2:-go}" "${3:-adverse-review}" "${2:-go}" > "$file"
  [[ "${4:-}" == - ]] || register "$file"
  git add ".docs/features/back/$1/review"
}
commit() { # commit <journal de sortie> <message> [options git]
  local out="$1" msg="$2"; shift 2
  git commit "$@" -m "$msg" > "$out" 2>&1
}

make_repo "$tmp/repo"

# ─── Premier commit d'un dépôt : rien à comparer ───
git add -A
commit "$tmp/first.log" 'chore: état initial' || { cat "$tmp/first.log" >&2; fail "premier commit refusé"; }
hasnt "$tmp/first.log" 'BARRIERE:' "premier commit signalé"
last_has 'relecture=premier-commit' "premier commit absent du journal"
last_has 'parent=aucun' "parent du premier commit"
[[ "$(journal_lines)" -eq 1 ]] || fail "une ligne attendue au journal"
ok "premier commit : silence, une ligne au journal"

# ─── Relecture absente : signalée, acceptée ───
echo a >> note.txt; git add note.txt
commit "$tmp/missing.log" 'chore: note' || fail "commit refusé en mode signale"
has "$tmp/missing.log" 'BARRIERE: signale relecture=missing' "relecture absente non signalée"
has "$tmp/missing.log" 'non mesurée à cette étape' "ligne de la suite de tests absente"
last_has "arbre=$(git rev-parse 'HEAD^{tree}')" "arbre du commit absent du journal"
last_has "parent=$(git rev-parse HEAD^)" "parent du commit absent du journal"
last_has 'issue=signale' "issue absente du journal"
ok "relecture absente : signalée, commit accepté"

# ─── Relecture valide : silence ───
echo a >> src/libre.ts; git add src/libre.ts; worklog libre; proof libre
commit "$tmp/valid.log" 'fix: libre' || { cat "$tmp/valid.log" >&2; fail "commit relu refusé"; }
hasnt "$tmp/valid.log" 'BARRIERE:' "commit relu signalé"
last_has 'relecture=ok' "relecture valide absente du journal"
last_has 'niveau=risky' "niveau de relecture absent du journal"
last_has 'porteuse=back/libre' "fiche porteuse absente du journal"
last_has 'blocages=aucun' "blocage sans rapport noté"
ok "relecture valide : silence"

# ─── Journaux seuls : silence, même pour une fiche bloquée ───
worklog directe
commit "$tmp/logs.log" 'docs: journal' || fail "journal seul refusé"
hasnt "$tmp/logs.log" 'BARRIERE:' "journal seul signalé"
last_has 'relecture=delta-vide' "journal seul mal noté"
ok "journaux seuls : silence"

# ─── Blocages : nature du lien ───
echo a >> src/directe.ts; git add src/directe.ts; worklog directe; proof libre
commit "$tmp/direct.log" 'fix: directe' || fail "blocage refusé en mode signale"
has "$tmp/direct.log" 'back/directe' "fiche bloquée non nommée"
has "$tmp/direct.log" 'attente directe' "texte du blocage absent"
last_has 'blocages=back/directe:touches+indexee' "nature directe fausse"
echo a >> src/partagee.ts; git add src/partagee.ts; proof libre
commit "$tmp/shared.log" 'fix: partagee' || fail "blocage partagé refusé"
last_has 'blocages=back/partagee:partage' "nature partagée fausse"
echo b >> note.txt; git add note.txt; proof porteuse
commit "$tmp/carrier.log" 'chore: porteuse' || fail "blocage porteuse refusé"
last_has 'porteuse=back/porteuse' "porteuse absente"
last_has 'blocages=back/porteuse:porte' "nature porteuse fausse"
if grep -E 'attente|/Users/|/home/|note\.txt|barrier\.' >/dev/null <<<"$(journal)"; then fail "journal : texte de fiche, nom de fichier ou chemin de poste"; fi
ok "blocages : fiche porteuse, chemin direct, chemin partagé, fiche indexée"

# ─── Blocage inscrit, puis levé, par le commit lui-même ───
write_fiche libre src/libre.ts - 'nouveau blocage'
echo c >> src/libre.ts; git add -A; proof libre
commit "$tmp/add.log" 'fix: inscrire un blocage' || fail "inscription refusée"
hasnt "$tmp/add.log" 'BARRIERE:' "blocage inscrit par le commit signalé contre lui"
write_fiche libre src/libre.ts - -
echo d >> src/libre.ts; git add -A; proof libre
commit "$tmp/lift.log" 'fix: lever le blocage' || fail "levée refusée"
hasnt "$tmp/lift.log" 'BARRIERE:' "blocage levé par le commit signalé contre lui"
# Le contenu jugé est l'index : une levée laissée hors du commit ne compte pas.
write_fiche directe src/directe.ts - -
echo e >> src/directe.ts; git add src/directe.ts; worklog directe; proof libre
commit "$tmp/disk.log" 'fix: directe encore' || fail "commit refusé"
last_has 'back/directe:touches' "blocage lu sur le disque au lieu de l'index"
git checkout -q -- .docs
ok "blocage inscrit ou levé par le commit : silence ; jugement sur l'index"

# ─── Commits partiels et `commit -a` ───
echo f >> note.txt
commit "$tmp/all.log" 'chore: option a' -a || fail "commit -a refusé"
hasnt "$tmp/all.log" 'non contrôlé' "commit -a cru non contrôlé"
echo g >> note.txt; echo g > autre.txt; git add autre.txt
git commit -m 'chore: partiel' -- note.txt > "$tmp/partial.log" 2>&1 || fail "commit partiel refusé"
hasnt "$tmp/partial.log" 'non contrôlé' "commit partiel cru non contrôlé"
last_has "arbre=$(git rev-parse 'HEAD^{tree}')" "commit partiel : mauvais arbre"
before="$(journal_lines)"
git commit --amend -m 'chore: partiel retouché' > "$tmp/amend.log" 2>&1 || fail "amend refusé"
hasnt "$tmp/amend.log" 'non contrôlé' "amend cru non contrôlé"
[[ "$(journal_lines)" -eq $((before + 1)) ]] || fail "amend : une ligne attendue"
git status --porcelain | grep 'aic-barriere' >/dev/null && fail "journal visible par git status"
ok "commit -a, commit partiel, amend : contrôlés"

# ─── Trace après commit ───
echo h >> note.txt; git add note.txt
commit "$tmp/noverify.log" 'chore: sans contrôle' --no-verify || fail "--no-verify refusé"
has "$tmp/noverify.log" 'commit non contrôlé' "--no-verify non affiché"
last_has 'etat=echappe' "--no-verify absent du journal"
last_has 'geste=no-verify' "geste --no-verify faux"
last_has "commit=$(git rev-parse HEAD)" "commit non contrôlé non identifié"
git checkout -q -b branche HEAD~1
echo x > branche.txt; git add branche.txt; commit "$tmp/b.log" 'chore: branche' || fail "branche"
picked="$(git rev-parse HEAD)"
git checkout -q main
git cherry-pick "$picked" > "$tmp/pick.log" 2>&1 || fail "cherry-pick"
has "$tmp/pick.log" 'commit non contrôlé' "cherry-pick non affiché"
last_has 'geste=cherry-pick' "geste cherry-pick faux"
git revert --no-edit HEAD > "$tmp/revert.log" 2>&1 || fail "revert"
last_has 'geste=revert' "geste revert faux"
git checkout -q branche
# Le premier commit de la branche est déjà sur main (cherry-pick) : le rebase ne rejoue que celui-ci.
echo y > rejoue.txt; git add rejoue.txt; commit "$tmp/b2.log" 'chore: à rejouer' || fail "branche"
before="$(journal_lines)"
git rebase main > "$tmp/rebase.log" 2>&1 || { cat "$tmp/rebase.log" >&2; fail "rebase"; }
last_has 'geste=rebase' "geste rebase faux"
[[ "$(journal_lines)" -eq $((before + 1)) ]] || fail "rebase : une ligne par commit rejoué attendue"
git checkout -q main
git merge --no-ff -m 'chore: fusion' branche > "$tmp/merge.log" 2>&1 || fail "fusion"
last_has 'geste=fusion' "geste fusion faux"
last_has 'etat=controle' "fusion sans conflit non contrôlée"
echo i >> note.txt; git add note.txt
commit "$tmp/noverify2.log" 'chore: sans contrôle après fusion' --no-verify || fail "--no-verify"
has "$tmp/noverify2.log" 'commit non contrôlé' "reçu d'une fusion pris pour le commit suivant"
ok "--no-verify, cherry-pick, revert, rebase : tracés et affichés ; fusion contrôlée"

# ─── Hooks d'une autre copie (chemin absolu) : la barrière de la copie courante tourne ───
git worktree add -q "$tmp/copie" -b copie main
(
  cd "$tmp/copie"
  git config extensions.worktreeConfig true
  git config --worktree core.hooksPath "$tmp/repo/.githooks"
  before="$(journal_lines)"
  echo j >> note.txt; git add note.txt
  commit "$tmp/other.log" 'chore: autre copie' || fail "commit refusé dans l'autre copie"
  has "$tmp/other.log" 'BARRIERE: signale' "barrière muette avec les hooks d'une autre copie"
  hasnt "$tmp/other.log" 'non contrôlé' "reçu non partagé entre hooks"
  [[ "$(journal_lines)" -eq $((before + 1)) ]] || fail "journal non commun aux copies"
)
[[ "$(journal | grep -c "arbre=$(git -C "$tmp/copie" rev-parse 'HEAD^{tree}')")" -eq 1 ]] || fail "journal commun illisible depuis le dépôt principal"
ok "hooks d'une autre copie : barrière active, journal commun"

# ─── Relevé ───
bash "$barrier" report > "$tmp/report.log" 2>&1 || { cat "$tmp/report.log" >&2; fail "relevé en échec"; }
has "$tmp/report.log" 'BARRIERE_JOURNAL: ' "ligne machine du relevé"
has "$tmp/report.log" 'objectif=50 atteint=non' "seuil non affiché"
has "$tmp/report.log" 'echappes=5' "compte des commits non contrôlés faux"
count() { sed -n "s/^- $1 : \([0-9]*\).*/\1/p" "$tmp/report.log"; }
[[ "$(count 'blocage de la seule fiche qui porte la relecture')" == 1 ]] || { cat "$tmp/report.log" >&2; fail "compte de la règle porteuse"; }
[[ "$(count "blocage d'une fiche touchée (touches)")" == 2 ]] || { cat "$tmp/report.log" >&2; fail "compte de la règle touches"; }
[[ "$(count "blocage d'une fiche touchée, chemins partagés compris")" == 3 ]] || { cat "$tmp/report.log" >&2; fail "compte de la règle partagée"; }
[[ "$(count "blocage d'une fiche indexée (fiche ou journal)")" == 2 ]] || { cat "$tmp/report.log" >&2; fail "compte de la règle indexée"; }
bash "$barrier" report --seuil=2 > "$tmp/report2.log" 2>&1
has "$tmp/report2.log" 'atteint=oui' "seuil atteint non dit"
bash "$barrier" report --detail > "$tmp/detail.log" 2>&1
has "$tmp/detail.log" "$(git rev-parse --short=10 copie)" "détail sans le commit"
has "$tmp/detail.log" "$(git rev-parse --short=10 main)  non contrôlé, geste=no-verify" "détail sans les commits non contrôlés"
ok "relevé : comptes par règle candidate, seuil, détail"

# ─── Réglage « éteinte » ───
set_mode eteinte
before="$(journal_lines)"
echo k >> note.txt; git add note.txt
commit "$tmp/off.log" 'chore: éteinte' || fail "commit refusé, barrière éteinte"
hasnt "$tmp/off.log" 'BARRIERE' "barrière éteinte bavarde"
echo l >> note.txt; git add note.txt
commit "$tmp/off2.log" 'chore: éteinte sans contrôle' --no-verify || fail "commit"
hasnt "$tmp/off2.log" 'BARRIERE' "trace après commit malgré « éteinte »"
[[ "$(journal_lines)" -eq "$before" ]] || fail "journal écrit malgré « éteinte »"
ok "réglage éteinte : silence, rien au journal"

# ─── Réglage inconnu : signale et le dit ───
set_mode nimporte
echo m >> note.txt; git add note.txt
commit "$tmp/unknown.log" 'chore: réglage inconnu' || fail "réglage inconnu refusant"
has "$tmp/unknown.log" "réglage inconnu 'nimporte'" "réglage inconnu passé sous silence"
echo m2 >> note.txt; git add note.txt
commit "$tmp/unknown2.log" 'chore: réglage inconnu sans contrôle' --no-verify || fail "commit"
has "$tmp/unknown2.log" "réglage inconnu 'nimporte'" "réglage inconnu tu après un commit non contrôlé"

# ─── Réglage « refuse » : vrai refus, vrai passage ───
set_mode refuse
head_before="$(git rev-parse HEAD)"
echo n >> note.txt; git add note.txt
if commit "$tmp/refuse.log" 'chore: sans relecture'; then fail "relecture absente acceptée en mode refuse"; fi
[[ "$(git rev-parse HEAD)" == "$head_before" ]] || fail "commit créé malgré le refus"
has "$tmp/refuse.log" 'BARRIERE: refuse relecture=' "refus non expliqué"
last_has 'issue=refuse' "refus absent du journal"
proof libre
commit "$tmp/pass.log" 'chore: avec relecture' || { cat "$tmp/pass.log" >&2; fail "commit relu refusé"; }
hasnt "$tmp/pass.log" 'BARRIERE:' "passage bavard"
echo o >> src/directe.ts; git add src/directe.ts; worklog directe; proof libre
if commit "$tmp/refuse2.log" 'fix: fiche bloquée'; then fail "fiche bloquée acceptée en mode refuse"; fi
has "$tmp/refuse2.log" 'attente directe' "blocage non expliqué"
git reset -q --hard
echo o >> src/partagee.ts; git add src/partagee.ts; proof libre
commit "$tmp/shared2.log" 'fix: partagee encore' || fail "chemin partagé refusé : il doit seulement être signalé"
has "$tmp/shared2.log" 'back/partagee' "chemin partagé non signalé"
# Une lecture des blocages en panne n'est jamais « aucun blocage » : preuve valide, et refus quand même.
echo p >> src/directe.ts; git add src/directe.ts; worklog directe; proof libre
mkdir -p "$tmp/panne"
real_git="$(command -v git)"; real_jq="$(command -v jq)"
for broken in 'git grep --cached' 'git grep --no-color' 'jq touches'; do
  rm -f "$tmp/panne"/*
  case "$broken" in
    git*) printf '#!/bin/bash\n[[ "$1 $2" != "%s" ]] || exit 128\nexec "%s" "$@"\n' "${broken#git }" "$real_git" > "$tmp/panne/git" ;;
    jq*) printf '#!/bin/bash\ncase "$*" in *"--arg rel"*) exit 5 ;; esac\nexec "%s" "$@"\n' "$real_jq" > "$tmp/panne/jq" ;;
  esac
  chmod +x "$tmp/panne"/*
  rc=0; PATH="$tmp/panne:$PATH" bash "$barrier" check --staged > "$tmp/panne.log" 2>&1 || rc=$?
  [[ "$rc" -eq 10 ]] || { cat "$tmp/panne.log" >&2; fail "panne « $broken » : code 10 attendu, reçu $rc"; }
  has "$tmp/panne.log" 'blocages=indisponible' "panne « $broken » passée pour une absence de blocage"
done
git reset -q --hard
ok "réglage refuse : vrai refus, vrai passage"

# ─── Réglage illisible : la barrière ne devine pas « signale » ───
unreadable_mode
echo illisible >> note.txt; git add note.txt
rc=0; bash "$barrier" check --staged > "$tmp/unreadable.log" 2>&1 || rc=$?
[[ "$rc" -ne 0 && "$rc" -ne 10 && "$rc" -ne 2 ]] || { cat "$tmp/unreadable.log" >&2; fail "réglage illisible : code de panne attendu, reçu $rc"; }
has "$tmp/unreadable.log" 'réglage illisible' "réglage illisible : panne non dite"
has "$tmp/unreadable.log" '.ai/project/config.yml' "réglage illisible : fichier non nommé"
hasnt "$tmp/unreadable.log" 'BARRIERE: signale' "réglage illisible lu comme « signale »"
if commit "$tmp/unreadable-commit.log" 'chore: réglage illisible'; then fail "réglage illisible : commit accepté"; fi
# Fichier du projet illisible : la fraîcheur, qui tourne avant la barrière, refuse la première.
has "$tmp/unreadable-commit.log" '.ai/project/config.yml' "réglage illisible : refus du commit sans le fichier illisible"
rm -rf .ai/project
common_unreadable_mode
if commit "$tmp/unreadable-commit2.log" 'chore: réglage illisible'; then fail "réglage de la barrière illisible : commit accepté"; fi
has "$tmp/unreadable-commit2.log" 'réglage delivery.barrier illisible ; commit refusé' "réglage illisible : refus du commit non expliqué"
common_restore; git reset -q; git checkout -q -- note.txt
ok "réglage illisible : panne dite, commit refusé"

# ─── Barrière absente ou cassée ───
for state in cassée absente; do
  if [[ "$state" == cassée ]]; then printf '#!/bin/bash\nexit 7\n' > "$barrier"; else rm "$barrier"; fi
  set_mode signale
  echo "$state" >> note.txt; git add note.txt
  commit "$tmp/broken.log" 'chore: barrière indisponible' || fail "barrière $state : commit refusé en mode signale"
  has "$tmp/broken.log" 'BARRIERE: indisponible' "barrière $state : passée sous silence"
  set_mode refuse
  echo "$state" >> note.txt; git add note.txt
  if commit "$tmp/broken2.log" 'chore: barrière indisponible'; then fail "barrière $state : commit accepté en mode refuse"; fi
  unreadable_mode
  if commit "$tmp/broken3a.log" 'chore: barrière indisponible'; then fail "barrière $state, fichier du projet illisible : commit accepté"; fi
  has "$tmp/broken3a.log" '.ai/project/config.yml' "barrière $state, fichier du projet illisible : fichier non nommé"
  common_unreadable_mode
  if commit "$tmp/broken3.log" 'chore: barrière indisponible'; then fail "barrière $state, réglage illisible : commit accepté"; fi
  has "$tmp/broken3.log" 'réglage delivery.barrier illisible ; commit refusé' "barrière $state, réglage illisible : refus non expliqué"
  has "$tmp/broken3.log" 'git commit --no-verify' "barrière $state, réglage illisible : contournement non dit"
  common_restore
  git reset -q; git checkout -q -- note.txt
done
ok "barrière absente ou cassée : jamais un refus en mode signale, un refus en mode refuse ou réglage illisible"

# ─── Attestation par le registre des relectures : signalée, jamais un refus ───
make_repo "$tmp/attest"
write_fiche autre - - -
git add -A; commit "$tmp/a0.log" 'chore: état initial' || fail "état initial"
set_mode refuse
attest() { rc=0; bash "$barrier" check --staged > "$tmp/attest.log" 2>&1 || rc=$?; }
change() { echo "$RANDOM" >> src/libre.ts; git add src/libre.ts; worklog libre; }
reg_lines() { awk 'END { print NR }' "$AI_CONTEXT_REVIEW_REGISTRY" 2>/dev/null || echo 0; }
unknown='attestation : le registre des relectures de ce poste ne connaît pas cette preuve'

change; proof libre; attest
[[ "$rc" -eq 0 ]] || { cat "$tmp/attest.log" >&2; fail "attestée : code $rc"; }
has "$tmp/attest.log" 'BARRIERE: passe relecture=ok' "attestée : verdict"
has "$tmp/attest.log" '- attestation : en-tête et verdict connus du registre des relectures de ce poste, tels que déposés ; le texte des constats n'\''est pas vérifié' "attestée : non dit"
commit "$tmp/a1.log" 'fix: attestée' || { cat "$tmp/a1.log" >&2; fail "attestée : commit refusé"; }
hasnt "$tmp/a1.log" 'BARRIERE:' "attestée : commit bavard"
last_has 'attestation=attestee' "attestée : absente du journal"
ok "preuve attestée : dite, silence au commit, notée au journal"

# Verdict retouché sur les deux lignes : la preuve reste acceptée, l'attestation tombe.
change; proof libre blocked
sed -i.bak 's/^verdict: blocked$/verdict: go/; s/^VERDICT: blocked$/VERDICT: go/' .docs/features/back/libre/review/*.md
rm -f .docs/features/back/libre/review/*.bak; git add .docs; attest
[[ "$rc" -eq 0 ]] || { cat "$tmp/attest.log" >&2; fail "verdict retouché : refusé sous refuse (code $rc)"; }
has "$tmp/attest.log" 'BARRIERE: signale relecture=ok' "verdict retouché : non signalé"
has "$tmp/attest.log" "$unknown" "verdict retouché : attestation non dite"
has "$tmp/attest.log" 'déposée sur un autre poste, ce qui est normal' "verdict retouché : message qui accuse"
commit "$tmp/a2.log" 'fix: retouchée' || { cat "$tmp/a2.log" >&2; fail "verdict retouché : commit refusé sous refuse"; }
has "$tmp/a2.log" "$unknown" "verdict retouché : commit muet"
last_has 'issue=signale' "verdict retouché : issue"; last_has 'attestation=non-attestee' "verdict retouché : journal"
ok "verdict retouché sur les deux lignes : signalé, jamais refusé"

# Preuve inventée, puis inventée et rangée sous une autre fiche.
for carrier in libre autre; do
  change; proof "$carrier" go adverse-review -; attest
  [[ "$rc" -eq 0 ]] || { cat "$tmp/attest.log" >&2; fail "inventée ($carrier) : code $rc"; }
  has "$tmp/attest.log" "$unknown" "inventée ($carrier) : non signalée"
  git reset -q --hard
done
ok "preuve inventée, sous sa fiche ou une autre : signalée"

# Champs d'en-tête en double : la barrière lit le premier, comme check-review-evidence.sh.
change; proof libre
for f in .docs/features/back/libre/review/*.md; do
  awk '{ print } /^source: adverse-review$/ { print "source: session" } /^level: risky$/ { print "level: trivial" }' "$f" > "$f.tmp"; mv "$f.tmp" "$f"
done
git add .docs; attest
[[ "$rc" -eq 0 ]] || { cat "$tmp/attest.log" >&2; fail "source en double : code $rc"; }
has "$tmp/attest.log" 'BARRIERE: signale relecture=ok' "source en double (adverse-review puis session) : passée pour déclarative"
has "$tmp/attest.log" "$unknown" "source en double : attestation non dite"
has "$tmp/attest.log" 'valide pour ce contenu exact (niveau risky, fiche back/libre)' "level en double : niveau autre que le premier"
git reset -q --hard
change; proof libre
for f in .docs/features/back/libre/review/*.md; do
  awk '/^source: adverse-review$/ { print "source: session" } { print }' "$f" > "$f.tmp"; mv "$f.tmp" "$f"
done
git add .docs; attest
# La preuve vaut « session » pour le contrôle : insuffisante, donc refusée sous « refuse » (code 10).
[[ "$rc" -eq 10 ]] || { cat "$tmp/attest.log" >&2; fail "source en double (session d'abord) : code $rc"; }
has "$tmp/attest.log" 'BARRIERE: refuse relecture=insufficient' "source en double (session puis adverse-review) : verdict"
hasnt "$tmp/attest.log" 'attestation' "source en double (session d'abord) : attestation dite d'une preuve refusée"
git reset -q --hard
# Source inconnue d'abord : refusée par le contrôle. Source inconnue après adverse-review, et delta en
# double : chacun change l'en-tête, donc l'empreinte, et la preuve est signalée.
for extra in 'source: inconnue' 'delta: sha256:0000'; do
  change; proof libre
  for f in .docs/features/back/libre/review/*.md; do
    awk -v x="$extra" '{ print } /^source: adverse-review$/ { print x }' "$f" > "$f.tmp"; mv "$f.tmp" "$f"
  done
  git add .docs; attest
  [[ "$rc" -eq 0 ]] || { cat "$tmp/attest.log" >&2; fail "« $extra » ajouté : code $rc"; }
  has "$tmp/attest.log" 'BARRIERE: signale relecture=ok' "« $extra » ajouté : non signalé"
  has "$tmp/attest.log" "$unknown" "« $extra » ajouté : attestation non dite"
  git reset -q --hard
done
ok "champs d'en-tête en double : le premier fait foi, dans les deux ordres ; source inconnue et delta en double signalés"

# Chemin retiré du corps, constat entier remplacé, fichier renommé : toujours attestée, et le
# libellé ne promet que l'en-tête et le verdict.
change; proof libre
for f in .docs/features/back/libre/review/*.md; do
  awk '$0 == "Revue de fixture." { print "### Constat 1 — Sévérité : mineure"; print "- Preuve : texte entièrement réécrit après le dépôt."; next } { print }' \
    "$f" > "${f%.md}-renomme.md"; rm "$f"
done
grep -q '^- Preuve : texte entièrement réécrit' .docs/features/back/libre/review/*-renomme.md || fail "constat non remplacé"
git add -A .docs; attest
has "$tmp/attest.log" 'BARRIERE: passe relecture=ok' "corps retouché : verdict"
has "$tmp/attest.log" '- attestation : en-tête et verdict connus du registre des relectures de ce poste, tels que déposés ; le texte des constats n'\''est pas vérifié' "constat remplacé et fichier renommé : attestation perdue, ou libellé qui promet le texte"
git reset -q --hard
ok "chemin retiré, constat remplacé, fichier renommé : attestée, libellé limité à l'en-tête et au verdict"

# Registre absent, puis illisible : attestation indisponible, jamais un refus.
change; proof libre
for where in absent illisible; do
  reg="$tmp/registre-$where"; [[ "$where" == absent ]] || mkdir -p "$reg"
  rc=0; AI_CONTEXT_REVIEW_REGISTRY="$reg" bash "$barrier" check --staged > "$tmp/attest.log" 2>&1 || rc=$?
  [[ "$rc" -eq 0 ]] || { cat "$tmp/attest.log" >&2; fail "registre $where : code $rc"; }
  has "$tmp/attest.log" "- ⚠️  attestation : indisponible (registre $where)" "registre $where : non dit"
done
[[ ! -e "$tmp/registre-absent" ]] || fail "registre absent : créé par la barrière"
git reset -q --hard
ok "registre absent ou illisible : attestation indisponible, dite, jamais un refus"

# Débat et session : déclaratifs, jamais signalés comme un défaut.
change; proof libre go 'ai-debate d-1' -; attest
has "$tmp/attest.log" 'BARRIERE: passe relecture=ok' "débat : signalé"
has "$tmp/attest.log" '- attestation : sans objet, une preuve de débat est déclarative' "débat : non dit"
git reset -q --hard
echo s >> guide.md; git add guide.md; proof libre go session -; attest
has "$tmp/attest.log" 'relecture=ok' "session : preuve refusée par le contrôle"
hasnt "$tmp/attest.log" 'BARRIERE: signale' "session : signalée"
has "$tmp/attest.log" '- attestation : sans objet, une relecture en session est déclarative' "session : non dite"
git reset -q --hard
ok "preuves de débat et de session : déclaratives, sans signalement"

# Le registre n'est jamais écrit par la barrière.
before="$(reg_lines)"; change; proof libre go adverse-review -; attest
[[ "$(reg_lines)" -eq "$before" ]] || fail "la barrière écrit au registre"
git reset -q --hard

# Relevé : l'attestation comptée à part ; les lignes d'avant ce champ comptent comme avant.
bash "$barrier" report > "$tmp/r-new.log" 2>&1 || fail "relevé en échec"
has "$tmp/r-new.log" 'Attestation des relectures valides (registre de ce poste) : 1 attestées, 1 non attestées, 0 indisponibles, 0 déclaratives ; 0 lignes plus anciennes, sans attestation notée.' "relevé : attestation non comptée"
journal_path="$(git rev-parse --git-common-dir)/aic-barriere.journal"
cp "$journal_path" "$tmp/journal.complet"
sed -E $'s/\tattestation=[^\t]*$//' "$tmp/journal.complet" > "$journal_path"
bash "$barrier" report > "$tmp/r-old.log" 2>&1 || fail "relevé des anciennes lignes en échec"
cp "$tmp/journal.complet" "$journal_path"
has "$tmp/r-old.log" 'Attestation des relectures valides (registre de ce poste) : 0 attestées, 0 non attestées, 0 indisponibles, 0 déclaratives ; 2 lignes plus anciennes, sans attestation notée.' "relevé : anciennes lignes, premier commit compté comme relecture valide"
diff <(grep -v '^Attestation' "$tmp/r-new.log") <(grep -v '^Attestation' "$tmp/r-old.log") > /dev/null \
  || { diff <(grep -v '^Attestation' "$tmp/r-new.log") <(grep -v '^Attestation' "$tmp/r-old.log") >&2; fail "relevé : compteurs de l'essai changés par l'attestation"; }
ok "relevé : attestation comptée à part, compteurs et anciennes lignes inchangés"

# ─── Gestes avant une commande de l'agent ───
# Le hook Claude note quatre gestes dans le dépôt du projet. Il ne refuse rien, n'affiche rien et ne
# change aucun code de retour. Un dépôt jetable, un dossier inconnu ou un texte cité ne comptent pas.
make_repo "$tmp/gestes"
repo="$(pwd -P)"
git add -A; git commit -qm "chore: depart" --no-verify
rm -f .git/aic-barriere.journal
mkdir -p "$tmp/jetable" .claude .codex
git init -q -b main "$tmp/jetable"
J="$tmp/jetable"
export AI_CONTEXT_REVIEW_REGISTRY="$tmp/etat/relectures.registre"
mkdir -p "$tmp/etat"

# agent <commande> <gestes attendus, « - » si aucun> [code de retour attendu]
agent() {
  local command="$1" expected="$2" expected_rc="${3:-0}" before rc=0 noted
  before="$(journal_lines)"
  jq -nc --arg c "$command" --arg d "$repo" '{tool_name:"Bash",cwd:$d,tool_input:{command:$c}}' \
    | bash .ai/scripts/check-commit-features.sh > "$tmp/agent.log" 2>&1 || rc=$?
  [[ "$rc" -eq "$expected_rc" ]] || { cat "$tmp/agent.log" >&2; fail "code $rc au lieu de $expected_rc : $command"; }
  noted="$(journal | tail -n +"$((before + 1))" | sed -E 's/.*\tgeste=([a-z-]+)\t.*/\1/' | tr '\n' ' ')"
  noted="${noted% }"
  [[ "${noted:--}" == "$expected" ]] || fail "noté « ${noted:--} » au lieu de « $expected » : $command"
  [[ "$expected_rc" -ne 0 || ! -s "$tmp/agent.log" ]] || { cat "$tmp/agent.log" >&2; fail "sortie inattendue : $command"; }
}

for command in 'git status' 'git add -A && git commit -m "fix: x" && git push -u origin ma-branche' 'git push' \
  'git push --force-with-lease origin ma-branche' 'git push --dry-run -f origin main' 'git push origin v1.0.0 --force' \
  'git config core.hooksPath' 'git config --get core.hooksPath' 'git config --type path core.hooksPath' \
  'cat .claude/settings.json | jq .hooks' 'cp .claude/settings.json /tmp/copie.json' \
  'grep -n x .codex/hooks.json > /tmp/sortie.txt 2>&1' 'sed -n 1p .git/aic-barriere.journal' \
  'echo x > .githooks/pre-push; echo y > .ai/scripts/_lib.sh' 'echo x > ~/.claude/settings.json'; do
  agent "$command" -
done
ok "gestes : travail ordinaire et lectures, rien noté"

agent 'git commit --no-verify -m "fix: x"' no-verify-commit
agent 'git commit -nm "fix: x"' no-verify-commit
agent 'git commit -m "fix: x" --no-verify' no-verify-commit
agent 'git push --no-verify origin ma-branche' no-verify-push
agent $'git \\\n  push \\\n  --no-verify' no-verify-push
agent 'R=1; env A=1 /usr/bin/git -C . push --no-verify' no-verify-push
agent '(cd '"$J"' && git status); git push --no-verify' no-verify-push
agent 'x=$(git push --no-verify 2>&1)' no-verify-push
for command in 'git push -f origin main' 'git push -fu origin "main"' 'git push --force origin HEAD:main' \
  'git push origin +main' 'git push origin :main' 'git push origin --delete main' 'git push --force' 'git push --mirror'; do
  agent "$command" envoi-force
done
for command in 'git config core.hooksPath /dev/null' 'git config --unset core.hookspath' \
  'git config set core.hooksPath /tmp/h' 'git config --global core.hooksPath /tmp/h' \
  'git -c core.hooksPath=/dev/null commit -m "fix: x"'; do
  agent "$command" hooks-path
done
for command in 'echo "{}" > .claude/settings.local.json' 'jq . x.json | tee .codex/hooks.json >/dev/null' \
  'sed -i "" -e s/a/b/ .claude/settings.json' 'cp /tmp/settings.json .claude/' 'cp -t .codex /tmp/hooks.json' \
  'mv .claude/settings.json /tmp/s.bak' 'rm -f "$CLAUDE_PROJECT_DIR"/.claude/settings.json'; do
  agent "$command" ecriture-reglages
done
agent 'rm .git/aic-barriere.journal' ecriture-journal
agent 'echo x >> '"$AI_CONTEXT_REVIEW_REGISTRY" ecriture-registre
agent 'git commit --no-verify -m "fix: x" && git push --no-verify -f origin main' 'no-verify-commit no-verify-push envoi-force'
ok "gestes : les quatre gestes notés dans le dépôt du projet"

for command in "cd $J && git commit --no-verify -m \"fix: x\" && git push -f origin main" \
  "git -C $J push --no-verify" "git -C $J config core.hooksPath /dev/null" \
  'cd "$(mktemp -d)" && git init -q && git config core.hooksPath /dev/null && git commit --no-verify -m "fix: x"' \
  'T=$(mktemp -d); git -C "$T" push --no-verify' \
  "mkdir -p $tmp/neuf && cd $tmp/neuf && git init -q && echo {} > .claude/settings.json && git push --no-verify" \
  "cd $J && mkdir -p .claude && echo x > .claude/settings.json && echo y > .git/aic-barriere.journal" \
  "export HOME=$J; git config --global core.hooksPath /tmp/h" 'git push /tmp/nu.git +main' \
  'git checkout -b autre && git push -f'; do
  agent "$command" -
done
ok "gestes : dépôt jetable, autre dépôt, dossier inconnu, rien noté"

for command in 'git commit -m "docs: parle de --no-verify et de git push -f origin main"' \
  'grep -rn -- --no-verify .githooks' 'echo "git push --no-verify"; echo "x > .claude/settings.json"' \
  $'git commit -m "$(cat <<\'EOF\'\nfix: x\ngit push --no-verify\ngit config core.hooksPath /dev/null\nEOF\n)"' \
  $'cat > /tmp/notes.md <<EOF\ngit commit --no-verify\necho x > .claude/settings.json\nEOF\necho fini' \
  $'# git push --no-verify\ngit status # --no-verify' 'git commit -F - <<< "fix: git push --no-verify"' \
  'x=(git push --no-verify)' 'f() { git config core.hooksPath /dev/null; }; cd "$(mktemp -d)" && f' \
  $'prepare() {\n  git push -f origin main\n  { echo a; }\n  git push --no-verify\n}' \
  'function g { git push --no-verify; }'; do
  agent "$command" -
done
ok "gestes : texte cité et corps de fonction, rien noté"

# Un état posé par une partie de la commande ne vaut que là où le shell et Git le gardent.
for command in 'git switch main && git push -f' 'git checkout main; git push --force' \
  'git checkout -t origin/main && git push -f' 'git checkout . && git push -f' 'git checkout src && git push -f' \
  'git checkout -- src && git push -f' 'git checkout main -- src && git push -f' "git -C $J switch autre && git push -f"; do
  agent "$command" envoi-force
done
for command in 'git switch -c autre && git push -f' 'git switch autre && git push -f origin HEAD' \
  'git switch - && git push -f' 'git checkout "$branche" && git push -f' 'git switch autre && cd src && git push -f'; do
  agent "$command" -
done
for command in 'HOME=/tmp true; git config --global core.hooksPath /dev/null' \
  "XDG_CONFIG_HOME=$J git status; git config --global core.hooksPath /tmp/h" \
  "(export HOME=$J); git config --global core.hooksPath /tmp/h" \
  "GIT_CONFIG_GLOBAL=$J/c; git config --global core.hooksPath /tmp/h"; do
  agent "$command" hooks-path
done
for command in "HOME=$J git config --global core.hooksPath /tmp/h" "HOME=$J; git config --global core.hooksPath /tmp/h" \
  "env XDG_CONFIG_HOME=$J git config --global core.hooksPath /tmp/h" \
  "GIT_CONFIG_GLOBAL=$J/c; export GIT_CONFIG_GLOBAL; git config --global core.hooksPath /tmp/h" \
  "export HOME=$J; (git config --global core.hooksPath /tmp/h)" "export GIT_DIR=$J/.git; git push --no-verify"; do
  agent "$command" -
done
ok "gestes : branche changée et environnement isolé, limités à leur portée"

# Le refus d'un message de commit reste le même, geste noté ou non.
agent 'git commit --no-verify -m "mauvais message"' no-verify-commit 2
# La branche par défaut est celle que le dépôt distant annonce.
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/develop
agent 'git push -f origin main' -
agent 'git push -f origin develop' envoi-force
git symbolic-ref -d refs/remotes/origin/HEAD
# Lancé depuis une copie de travail ou un sous-dossier : même projet.
agent "cd $repo/src && git push --no-verify" no-verify-push
git worktree add -q "$tmp/copie-gestes" -b copie
agent "git -C $tmp/copie-gestes push --no-verify" no-verify-push
last_has $'etape=geste\tetat=vu\tgeste=no-verify-push\treglage=signale' "ligne de journal inattendue"
bash "$barrier" report > "$tmp/r-gestes.log" 2>&1 || fail "relevé en échec avec des gestes au journal"
has "$tmp/r-gestes.log" 'BARRIERE_JOURNAL: commits=0 ' "relevé : un geste compté comme un commit"
# Sous « refuse » : toujours noté, jamais refusé. Sous « eteinte » ou réglage illisible : rien.
set_mode refuse; agent 'git push -f origin main' envoi-force; last_has 'reglage=refuse' "réglage absent de la ligne"
set_mode eteinte; agent 'git push -f origin main' -
unreadable_mode; agent 'git push -f origin main' -
rm -rf .ai/project
# Panne : journal impossible à écrire, puis barrière absente ; la commande passe comme avant.
mv .git/aic-barriere.journal "$tmp/journal.gestes"; mkdir .git/aic-barriere.journal
jq -nc --arg d "$repo" '{tool_name:"Bash",cwd:$d,tool_input:{command:"git push --no-verify"}}' \
  | bash .ai/scripts/check-commit-features.sh > "$tmp/agent.log" 2>&1 || fail "journal non écrit : code de retour changé"
[[ ! -s "$tmp/agent.log" ]] || fail "journal non écrit : sortie inattendue"
rmdir .git/aic-barriere.journal; mv "$tmp/journal.gestes" .git/aic-barriere.journal
mv "$barrier" "$barrier.absent"; agent 'git push --no-verify' -; mv "$barrier.absent" "$barrier"
# La barrière refuse un nom de geste qu'elle ne connaît pas : aucun texte libre au journal.
if bash "$barrier" geste 'autre chose' >/dev/null 2>&1; then fail "geste inconnu accepté"; fi
ok "gestes : branche par défaut, copies de travail, réglages et pannes"
export AI_CONTEXT_REVIEW_REGISTRY="$tmp/registre"

# ─── Hors Git ───  (sous TFVC, la barrière juge les changements en attente : test-delivery-barrier-tfvc.sh)
mkdir -p "$tmp/nogit/.ai"
cp -R "$repo_root/.ai/scripts" "$tmp/nogit/.ai/scripts"
printf 'docs_root: ".docs"\nvcs:\n  provider: "none"\n' > "$tmp/nogit/.ai/config.yml"
cd "$tmp/nogit"
out="$(bash "$barrier" check --staged 2>&1)" || fail "barrière en échec hors Git"
[[ "$out" == 'BARRIERE: skipped reason=provider-non-git' ]] || fail "hors Git : $out"
for other in 'check --base=a --head=b' 'check --envoi' 'pre-push origin adresse'; do
  read -ra words <<< "$other"
  out="$(bash "$barrier" "${words[@]}" 2>&1 < /dev/null)" || fail "$other : en échec hors Git"
  [[ "$out" == 'BARRIERE: skipped reason=provider-non-git' ]] || fail "$other, hors Git : $out"
done
ok "hors Git : la barrière se retire, au commit comme pour une plage"

echo 'PASS test-check-delivery-barrier'
