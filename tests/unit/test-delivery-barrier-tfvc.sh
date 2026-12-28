#!/bin/bash
# Barrière sous TFVC (quality/review-evidence-gate) : changements en attente, hook avant `tf checkin`,
# journal et relevé. `tf` est simulé ; aucun serveur n'est joint.
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
# shellcheck source=../lib/windows.sh
. "$repo_root/tests/lib/windows.sh"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/aic-barrier-tfvc.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
failures=0
# AIC_TEST_CONTINUE=1 : joue tout, pour compter les cas rouges sur un ancien code.
fail() { echo "FAIL: $*" >&2; failures=$((failures + 1)); [[ -n "${AIC_TEST_CONTINUE:-}" ]] || exit 1; }
ok() { echo "  ✓ $*"; }
# Registre des relectures jetable : le vrai registre du poste n'est ni lu ni écrit.
export AI_CONTEXT_REVIEW_REGISTRY="$tmp/registre" XDG_STATE_HOME="$tmp/etat"
command -v jq >/dev/null 2>&1 || { echo "⏭️  test-delivery-barrier-tfvc SKIP (jq absent)"; exit 0; }

barrier=.ai/scripts/check-delivery-barrier.sh
guard=.ai/scripts/tfvc-checkin-guard.sh
log="$tmp/log"
export FAKE_TF_ROOT="$tmp/proj" FAKE_TF_PENDING="$tmp/pending" FAKE_TF_CALLS="$tmp/calls"
unset AI_CONTEXT_VCS_PROVIDER AI_CONTEXT_REPO_ROOT FAKE_TF_FAIL FAKE_TF_SLEEP
mkdir -p "$tmp/bin" "$tmp/proj/.ai" "$tmp/proj/.docs/features/back" "$tmp/proj/src"
cat > "$tmp/bin/tf" <<'TF'
#!/bin/bash
echo "$*" >> "$FAKE_TF_CALLS"
[[ "$1" == status ]] || exit 1
[[ -z "${FAKE_TF_SLEEP:-}" ]] || sleep "$FAKE_TF_SLEEP"
[[ -z "${FAKE_TF_FAIL:-}" ]] || exit 42
while IFS= read -r rel; do
  [[ -n "$rel" ]] && printf '  Server item: $/Projet/%s\n  Change: edit\n  Local item: [POSTE] %s/%s\n\n' "$rel" "$FAKE_TF_ROOT" "$rel"
done < "$FAKE_TF_PENDING"
# Comme le vrai client, liste aussi un fichier présent mais jamais ajouté.
[[ ! -f "$FAKE_TF_ROOT/.ai/.barriere.journal" ]] || printf '  Change: add\n  Local item: [POSTE] %s/.ai/.barriere.journal\n' "$FAKE_TF_ROOT"
exit 0
TF
chmod +x "$tmp/bin/tf"
export PATH="$tmp/bin:$PATH"
[[ "$(command -v tf)" == "$tmp/bin/tf" ]] || { echo "FAIL: le vrai client tf serait appelé" >&2; exit 1; }

cd "$tmp/proj"
cp -R "$repo_root/.ai/scripts" "$repo_root/.ai/schema" .ai/
printf 'docs_root: ".docs"\nvcs:\n  provider: "tfvc"\n' > .ai/config.yml
echo '# index' > .ai/index.md
fiche() { # fiche <id> <touches|-> <blocage|->
  {
    printf -- '---\nid: %s\nscope: back\ntitle: %s\nstatus: active\ntype: feature\ndepends_on: []\n' "$1" "$1"
    if [[ "$2" == - ]]; then echo 'touches: []'; else printf 'touches:\n  - %s\n' "$2"; fi
    printf 'touches_shared:\n  - src/%s.partage\n' "$1"
    printf 'progress:\n  phase: review\n  step: "x"\n'
    if [[ "$3" == - ]]; then echo '  blockers: []'; else printf '  blockers:\n    - "%s"\n' "$3"; fi
    printf '  resume_hint: "x"\n  updated: 2026-12-20\n---\n# %s\n' "$1"
  } > ".docs/features/back/$1.md"
}
fiche libre src/libre.cs -; fiche bloquee src/bloquee.cs 'attente serveur'
for f in libre.cs bloquee.cs bloquee.partage; do echo seed > "src/$f"; done
for f in libre bloquee; do echo journal > ".docs/features/back/$f.worklog.md"; done

pending() { printf '%s\n' "$@" > "$FAKE_TF_PENDING"; }
set_mode() { mkdir -p .ai/project; printf 'delivery:\n  barrier: %s # réglage\n' "$1" > .ai/project/config.yml; }
register() { # register <preuve> : la ligne qu'adverse-review.sh ajoute au registre après un dépôt
  local fp
  fp="$(bash -c '. .ai/scripts/_lib.sh && review_evidence_decisive_fingerprint "$1"' _ "$1")" || fail "empreinte de $1"
  printf 'v1\t2026-12-22T10:00:00Z\tdelta=%s\tpreuve=%s\tverdict=go\treviewer=codex\tcrossed=yes\tlevel=risky\n' \
    "$(sed -n 's/^delta: //p' "$1")" "$fp" >> "$AI_CONTEXT_REVIEW_REGISTRY"
}
proof() { # proof [-] : déposée et inscrite au registre, sauf avec « - »
  local fp; fp="$(bash .ai/scripts/delta-fingerprint.sh --staged)"
  mkdir -p .docs/features/back/libre/review
  printf -- '---\ndelta: %s\nbase:\nhead:\nreviewer: claude\nverdict: go\nsource: adverse-review\nlevel: risky\ncrossed: yes\n---\nRevue.\nVERDICT: go\n' "$fp" > ".docs/features/back/libre/review/2026-12-20-${fp:7:8}.md"
  [[ "${1:-}" == - ]] || register ".docs/features/back/libre/review/2026-12-20-${fp:7:8}.md"
}
has() { grep -F -- "$1" "$log" >/dev/null || { cat "$log" >&2; fail "$2"; }; }
hasnt() { if grep -F -- "$1" "$log" >/dev/null; then cat "$log" >&2; fail "$2"; fi; }
journal_lines() { if [[ -f .ai/.barriere.journal ]]; then awk 'END { print NR }' .ai/.barriere.journal; else echo 0; fi; }
check() { rc=0; bash "$barrier" check --staged > "$log" 2>&1 || rc=$?; }

# ─── Les trois contrôles sur les changements en attente ───
pending src/libre.cs; check
[[ "$rc" -eq 0 ]] || fail "code $rc en mode signale"
has 'BARRIERE: signale relecture=missing blocages=0 suite=non-mesuree' "changement sans relecture non signalé"
has 'suite de tests : non mesurée sous TFVC' "suite : absence de mesure non dite"
proof; check
has 'BARRIERE: passe relecture=ok blocages=0' "changement relu signalé"
echo autre >> src/libre.cs; check; has 'relecture=stale' "contenu modifié après relecture accepté"
pending src/bloquee.cs .docs/features/back/bloquee.worklog.md; proof; check
has 'BARRIERE: signale relecture=ok blocages=1' "fiche bloquée non signalée"
has 'back/bloquee (fichier couvert, fiche ou journal en attente) — attente serveur' "nature du lien absente"
pending src/bloquee.partage; proof; check; has 'back/bloquee (chemin partagé)' "chemin partagé non nommé"
pending .docs/features/back/libre.worklog.md; check
has 'BARRIERE: passe relecture=delta-vide' "journal seul signalé"
[[ "$(journal_lines)" -eq 0 ]] || fail "check --staged écrit au journal"
: > "$FAKE_TF_CALLS"; pending src/libre.cs; check
[[ "$(awk 'END { print NR }' "$FAKE_TF_CALLS")" -eq 1 ]] || fail "tf status lancé plusieurs fois pour un seul contrôle"
for words in 'check --base=a --head=b' 'check --envoi' 'pre-push origin adresse' 'snapshot'; do
  # shellcheck disable=SC2086
  [[ "$(bash "$barrier" $words 2>&1 < /dev/null)" == 'BARRIERE: skipped reason=provider-non-git' ]] || fail "$words : commande propre à Git jouée sous TFVC"
done
ok "changements en attente : relecture, blocages, suite non mesurée, un seul tf status"

# ─── Hook avant commande ───
hook() { # hook <commande> [outil] : sortie du hook dans $log
  MSYS2_ARG_CONV_EXCL='*' jq -cn --arg c "$1" --arg t "${2:-Bash}" '{session_id:"s",transcript_path:"/x/y.jsonl",cwd:"/x",hook_event_name:"PreToolUse",tool_name:$t,tool_input:{command:$c,description:"Archive"},tool_use_id:"t"}' \
    | bash "$guard" > "$log" 2> "$tmp/err" || fail "hook en échec sur : $1"
  [[ ! -s "$tmp/err" ]] || { cat "$tmp/err" >&2; fail "hook : sortie d'erreur sur : $1"; }
}
decision() { jq -r '.hookSpecificOutput.permissionDecision // "aucune"' "$log"; }
hook 'tf checkin -comment:"Ajoute"'
[[ -s "$log" ]] && jq -e . "$log" >/dev/null || fail "archivage : pas de JSON"
[[ "$(decision)" == aucune ]] || fail "archivage empêché en mode signale"
jq -r '.systemMessage' "$log" | grep 'BARRIERE: signale relecture=' >/dev/null || fail "signal absent du message à l'utilisateur"
jq -r '.hookSpecificOutput | select(.hookEventName == "PreToolUse") | .additionalContext' "$log" | grep 'BARRIERE: signale relecture=' >/dev/null || fail "signal absent du contexte de l'agent"
[[ "$(journal_lines)" -eq 1 ]] || fail "archivage absent du journal"
hook 'tf checkin'; [[ "$(sed -E 's/.*(empreinte=[^\t ]*).*/\1/' .ai/.barriere.journal | cut -f1 | LC_ALL=C sort -u | awk 'END { print NR }')" -eq 1 ]] || fail "le journal change l'empreinte des changements en attente"
if grep -E 'attente|/Users/|/home/|\.cs|Ajoute' .ai/.barriere.journal >/dev/null; then fail "journal : fichier, commentaire ou chemin"; fi

seen() { hook "$@"; [[ -s "$log" ]] || fail "archivage non reconnu : $1"; }
quiet() { : > "$FAKE_TF_CALLS"; hook "$@"; [[ ! -s "$log" && ! -s "$FAKE_TF_CALLS" ]] || fail "pris pour un archivage : $1"; }
seen 'tf vc checkin /noprompt'; seen 'TF.exe CheckIn src'; seen '/opt/tee/tf ci'; seen 'tf commit'; seen 'tf submit -all'
seen '"C:\Program Files\Team Explorer\TF.exe" vc checkin'; seen 'cd src && tf checkin'; seen $'tf status\ntf checkin'
seen 'A=1 tf checkin; echo fin'; seen 'if tf checkin; then echo oui; fi'; seen 'x="$(tf checkin 2>&1)"'; seen '(tf checkin)'
seen 'bash -lc "tf checkin"'; seen 'cmd //c "tf checkin"'; seen 'timeout 60 tf checkin > sortie.log 2>&1'; seen 'echo y | tf checkin'
seen 'powershell.exe -NoProfile -Command "tf vc checkin"'; seen $'cat <<EOF > note\ntexte\nEOF\ntf checkin'
seen 'C:\outils\tf.exe checkin' PowerShell; seen '& "C:\outils\TF.exe" vc checkin /noprompt' PowerShell
quiet 'tf status'; quiet 'tf get'; quiet 'tf help checkin'; quiet 'tf shelve checkin'; quiet 'tf checkout src/a.cs'; quiet 'ls'
quiet 'git commit -m "tf checkin"'; quiet "echo 'tf checkin'"; quiet 'rg "tf checkin" docs'; quiet '# tf checkin'
quiet 'git status && git commit -m x'; quiet 'mytf checkin'; quiet 'echo tf checkin'; quiet 'grep checkin < tf'
quiet $'git commit -m "$(cat <<\'EOF\'\ntf checkin\nles "ci" passent\nEOF\n)"'; quiet $'cat > note.md <<EOF\ntf checkin\nEOF'
quiet 'Write-Host "tf checkin"' PowerShell; quiet $'@"\ntf checkin\n"@ | Out-File a' PowerShell
jq -cn '{tool_name:"Write",tool_input:{command:"tf checkin"}}' | bash "$guard" > "$log"; [[ ! -s "$log" ]] || fail "autre outil contrôlé"
before="$(journal_lines)"; pending src/libre.cs; proof; quiet_tf_checkin() { hook 'tf checkin'; [[ ! -s "$log" ]] || { cat "$log" >&2; fail "$1"; }; }
quiet_tf_checkin "changements relus signalés"; [[ "$(journal_lines)" -eq $((before + 1)) ]] || fail "archivage sans manque absent du journal"
pending .docs/features/back/libre.worklog.md; quiet_tf_checkin "journaux seuls signalés"
pending; hook 'tf checkin'; has 'aucun changement en attente vu' "archivage sans changement vu : silence"
# La minuterie arrêtée ne doit rien écrire : avec Bash 3.2, « Terminated » sortait une fois sur deux
# selon la charge. hook() refuse toute sortie d'erreur ; dix passages rendent l'oubli visible.
for _ in 1 2 3 4 5 6 7 8 9 10; do hook 'tf checkin'; done
ok "hook : archivage reconnu et signalé par les deux canaux, autres commandes ignorées"

# ─── Sans jq ───
mkdir -p "$tmp/sansjq"
IFS=: read -ra dirs <<< "$PATH"
for d in "${dirs[@]}"; do for f in "$d"/*; do n="${f##*/}"; n="${n%.exe}"; [[ -x "$f" && ! -d "$f" && "$n" != jq && ! -e "$tmp/sansjq/$n" ]] && link_tool "$f" "$tmp/sansjq"; done; done 2>/dev/null || true
pending src/libre.cs; echo n >> src/libre.cs
nojq() { printf '%s' "$1" | PATH="$tmp/sansjq" "$tmp/sansjq/bash" "$guard" > "$log"; }
nojq '{"tool_name":"Bash","tool_input":{"command":"cd src \u0026\u0026 tf status\ntf checkin -comment:\"a\"","description":"x"}}'
has 'BARRIERE: signale' "sans jq : archivage non reconnu"
nojq '{"tool_name":"Bash","tool_input":{"command":"tf status","description":"puis tf checkin"}}'; [[ ! -s "$log" ]] || fail "sans jq : description prise pour la commande"
ok "sans jq : même reconnaissance"

# ─── Réglage « refuse » ───
set_mode refuse
hook 'tf checkin'; [[ "$(decision)" == deny ]] || fail "refuse : archivage sans relecture accepté"
jq -r '.hookSpecificOutput.permissionDecisionReason' "$log" | grep 'déposer une relecture' >/dev/null || fail "refus sans consigne"
grep 'issue=refuse' .ai/.barriere.journal >/dev/null || fail "refus absent du journal"
proof; quiet_tf_checkin "refuse : changement relu refusé"
[[ "$(tail -1 .ai/.barriere.journal)" == *$'\tattestation=attestee' ]] || fail "TFVC : attestation absente du journal"
echo i >> src/libre.cs; pending src/libre.cs; proof -; hook 'tf checkin'
[[ "$(decision)" == aucune ]] || fail "refuse : preuve inconnue du registre refusée"
has 'le registre des relectures de ce poste ne connaît pas cette preuve' "TFVC : attestation non dite"
[[ "$(tail -1 .ai/.barriere.journal)" == *$'\tissue=signale\t'*$'\tattestation=non-attestee' ]] || fail "TFVC : preuve inconnue mal notée au journal"
quiet 'tf status'
pending src/bloquee.cs; proof; hook 'tf checkin'; [[ "$(decision)" == deny ]] || fail "refuse : blocage antérieur accepté"
pending src/bloquee.cs .docs/features/back/bloquee.md; proof; hook 'tf checkin'
[[ "$(decision)" == aucune ]] || fail "refuse : blocage peut-être inscrit par ces changements refusé"
has 'peut-être inscrit par ces changements' "ancienneté inconnue non dite"
pending src/bloquee.partage; proof; hook 'tf checkin'; [[ "$(decision)" == aucune ]] || fail "refuse : chemin partagé refusé"
pending; hook 'tf checkin'; [[ "$(decision)" == deny ]] || fail "refuse : archivage sans changement vu accepté"
export FAKE_TF_FAIL=1; hook 'tf checkin'; [[ "$(decision)" == deny ]] || fail "refuse : tf status en échec accepté"
has 'blocages=indisponible' "tf status en échec pris pour l'absence de blocage"; unset FAKE_TF_FAIL
ok "refuse : vrai refus, vrai passage, blocage non daté seulement signalé"

# ─── Barrière absente, cassée, bloquée ───
cp "$barrier" "$tmp/barriere.bak"; cp .ai/scripts/_lib.sh "$tmp/lib.bak"
for state in absente cassée lib-absente lib-cassée lente; do
  case "$state" in
    absente) rm "$barrier" ;;
    cassée) printf 'exit 7\n' > "$barrier" ;;
    lib-absente) rm .ai/scripts/_lib.sh ;;
    lib-cassée) printf 'if then\n' > .ai/scripts/_lib.sh ;;
    lente) export FAKE_TF_SLEEP=4 AIC_TFVC_GUARD_SECONDS=1 ;;
  esac
  for mode in signale refuse; do
    set_mode "$mode"; started="$SECONDS"; hook 'tf checkin'
    want=aucune; [[ "$mode" == signale ]] || want=deny
    # _lib.sh hors d'usage : le réglage ne se lit pas, l'archivage est refusé quel que soit le réglage écrit.
    [[ "$state" != lib-* ]] || want=deny
    [[ "$(decision)" == "$want" ]] || { cat "$log" >&2; fail "barrière $state, $mode : décision $(decision)"; }
    has 'BARRIERE: indisponible' "barrière $state, $mode : panne tue"
    [[ $((SECONDS - started)) -lt 4 ]] || fail "barrière $state : délai non tenu"
    [[ "$state" != lib-* ]] || has 'réglage delivery.barrier illisible ; archivage refusé' "barrière $state, $mode : refus non expliqué"
  done
  unset FAKE_TF_SLEEP AIC_TFVC_GUARD_SECONDS
  cp "$tmp/barriere.bak" "$barrier"; cp "$tmp/lib.bak" .ai/scripts/_lib.sh
done
set_mode eteinte; before="$(journal_lines)"; quiet_tf_checkin "barrière éteinte bavarde"; [[ "$(journal_lines)" -eq "$before" ]] || fail "barrière éteinte : journal écrit"
ok "panne ou lenteur : passage en mode signale, refus en mode refuse"

# ─── Analyse de la commande : préfixes suivis d'options à argument ───
pending src/libre.cs; echo p >> src/libre.cs; set_mode signale
for c in 'sudo -u build tf checkin' 'sudo -g equipe tf checkin' 'env -u TF_WORKSPACE tf checkin' 'env -C src tf checkin' \
  'timeout --signal TERM 60 tf checkin' 'timeout -s TERM 60 tf checkin' 'timeout -k 5 60 tf checkin' \
  'timeout --kill-after=5 60 tf checkin' 'nice -n 5 tf checkin' 'xargs -n 1 tf checkin' 'xargs -I{} tf checkin {}' \
  'sudo tf checkin' 'env TF_X=1 tf checkin' 'timeout 60 tf checkin' 'sudo -u build bash -c "tf checkin"' \
  'timeout 60 echo tf checkin' 'time tf checkin' 'command tf checkin' 'exec tf checkin' 'nohup tf checkin' 'winpty tf checkin' 'call tf checkin'; do
  seen "$c"
done
quiet 'sudo -u build echo tf' ; quiet 'env -u X git commit -m "tf checkin"'
ok "préfixes suivis d'options à argument : archivage reconnu"

# ─── Analyse de la commande en panne : jamais un passage muet ───
mkdir -p "$tmp/awk-panne"; real_awk="$(command -v awk)"
printf '#!/bin/bash\ncase " $* " in *" ps="*) exit 2 ;; esac\nexec "%s" "$@"\n' "$real_awk" > "$tmp/awk-panne/awk"
chmod +x "$tmp/awk-panne/awk"
for mode in signale refuse; do
  set_mode "$mode"; PATH="$tmp/awk-panne:$PATH" hook 'tf checkin'
  want=aucune; [[ "$mode" == signale ]] || want=deny
  [[ "$(decision)" == "$want" ]] || fail "analyse en panne, $mode : décision $(decision)"
  has 'analyse de la commande en panne' "analyse en panne, $mode : passage muet"
done
PATH="$tmp/awk-panne:$PATH" hook 'ls -l'; [[ ! -s "$log" ]] || fail "analyse en panne : commande sans tf signalée"
# Dossier temporaire inutilisable : l'analyse n'en dépend pas ; la barrière, si, et sa panne est dite.
mkdir -p "$tmp/tmp-ferme"; chmod 500 "$tmp/tmp-ferme"
for mode in signale refuse; do
  set_mode "$mode"
  jq -cn '{tool_name:"Bash",tool_input:{command:"sudo -u build tf checkin"}}' | TMPDIR="$tmp/tmp-ferme" bash "$guard" > "$log" 2> /dev/null
  want=aucune; [[ "$mode" == signale ]] || want=deny
  [[ -s "$log" && "$(decision)" == "$want" ]] || fail "dossier temporaire fermé, $mode : décision $(decision), sortie $(wc -c < "$log")"
done
chmod 700 "$tmp/tmp-ferme"; rm -rf .ai/project
ok "analyse en panne ou dossier temporaire fermé : signalé, refusé sous « refuse »"

# ─── Réglage illisible : la barrière tombe en panne, l'archivage est refusé quel que soit le projet ───
unreadable_mode() { rm -rf .ai/project; mkdir -p .ai/project/config.yml; }
pending src/libre.cs; echo i >> src/libre.cs; before="$(journal_lines)"
unreadable_mode; rc=0; bash "$barrier" pre-checkin > "$log" 2>&1 < /dev/null || rc=$?
[[ "$rc" -eq 1 ]] || { cat "$log" >&2; fail "pre-checkin, réglage illisible : code $rc au lieu de 1"; }
has 'réglage illisible (delivery.barrier)' "pre-checkin, réglage illisible : panne non dite"
hasnt 'BARRIERE: signale' "pre-checkin, réglage illisible lu comme « signale »"
hook 'tf checkin'; [[ "$(decision)" == deny ]] || { cat "$log" >&2; fail "réglage illisible : archivage accepté"; }
has '.ai/project/config.yml (réglage non lu)' "réglage illisible : fichier non nommé"
has 'réglage delivery.barrier illisible ; archivage refusé' "réglage illisible : refus non expliqué"
has 'Réparer : rendre lisibles' "réglage illisible : réparation non dite"
[[ "$(journal_lines)" -eq "$before" ]] || fail "réglage illisible : ligne au journal"
PATH="$tmp/awk-panne:$PATH" hook 'tf checkin'; [[ "$(decision)" == deny ]] || fail "analyse en panne, réglage illisible : archivage accepté"
has 'analyse de la commande en panne' "analyse en panne, réglage illisible : panne de l'analyse tue"
has 'réglage delivery.barrier illisible ; archivage refusé' "analyse en panne, réglage illisible : refus non expliqué"
rm -rf .ai/project
ok "réglage illisible, y compris avec l'analyse en panne : barrière en panne, archivage refusé"

# ─── Détection automatique sans tf dans le PATH : archivage par chemin absolu ───
cp .ai/config.yml "$tmp/config.bak"; printf 'docs_root: ".docs"\nvcs:\n  provider: "auto"\n' > .ai/config.yml
mkdir -p "$tmp/sanstf"; for f in "$tmp/sansjq"/*; do [[ "${f##*/}" == tf ]] || link_tool "$f" "$tmp/sanstf"; done; link_tool "$(type -P jq)" "$tmp/sanstf" jq
for mode in signale refuse; do
  set_mode "$mode"
  MSYS2_ARG_CONV_EXCL='*' jq -cn '{tool_name:"Bash",tool_input:{command:"/opt/tee/tf checkin"}}' | PATH="$tmp/sanstf" "$tmp/sanstf/bash" "$guard" > "$log"
  want=aucune; [[ "$mode" == signale ]] || want=deny
  [[ "$(decision)" == "$want" ]] || { cat "$log" >&2; fail "auto sans tf, $mode : décision $(decision)"; }
  has 'BARRIERE: indisponible' "auto sans tf, $mode : rien n'est dit"
done
cp "$tmp/config.bak" .ai/config.yml; rm -rf .ai/project
ok "fournisseur introuvable : signalé, refusé sous refuse"

# ─── aic.sh ship ───
pending src/libre.cs; echo s >> src/libre.cs; codes=""; before="$(journal_lines)"
for mode in eteinte refuse; do set_mode "$mode"; rc=0; bash .ai/scripts/aic.sh ship > "$log" 2>&1 || rc=$?; codes="$codes $rc"; done
has '> BARRIERE: refuse relecture=' "aic.sh ship n'affiche pas la barrière"
[[ "$codes" == ' 0 0' || "$codes" == ' 1 1' ]] || fail "aic.sh ship : codes$codes selon le réglage"
pending; bash .ai/scripts/aic.sh ship > "$log" 2>&1 || true; has '> BARRIERE: passe relecture=delta-vide' "ship sans changement en attente"
[[ "$(journal_lines)" -eq "$before" ]] || fail "ship écrit au journal"
ok "aic.sh ship : verdict affiché, code inchangé"

# ─── Relevé ───
line() { printf 'v1\t2026-12-20T10:00:00Z\tetape=archivage\tetat=controle\tempreinte=%s\treglage=refuse\tissue=%s\trelecture=%s\tblocages=%s\n' "$@"; }
{ line sha256:a refuse missing aucun; line sha256:a refuse missing aucun; line sha256:a passe ok aucun
  line sha256:b refuse missing aucun; line sha256:b refuse missing aucun
  line sha256:c signale missing back/x:touches; line sha256:d signale ok back/x:touches+non-date
  line vide passe delta-vide sans-objet; line vide passe delta-vide sans-objet; } > .ai/.barriere.journal
bash "$barrier" report --seuil=5 --detail > "$log" 2>&1 || fail "relevé en échec"
has 'BARRIERE_ARCHIVAGES: demandes=5 objectif=5 atteint=oui refuses=1' "comptes du relevé"
has 'contenu exact : 1 (règle A1)' "règle A1"; has 'exclus : 1 (règle A2)' "règle A2"; has 'Inconnu ici' "limites du relevé tues"
# Anciennes lignes sans attestation : seules les relectures valides (a, d) comptent, ni « missing » (c) ni « delta-vide ».
has '0 attestées, 0 non attestées, 0 indisponibles, 0 déclaratives ; 2 lignes plus anciennes' "relevé : anciennes lignes missing ou delta-vide comptées comme relectures valides"
rm .ai/.barriere.journal; bash "$barrier" report > "$log" 2>&1; has 'demandes=0 objectif=50 atteint=non' "relevé vide"
ok "relevé : chaque demande comptée une fois, selon son dernier état"

# ─── Même hook dans un projet Git : rien, et aucune ligne au journal ───
git init -q "$tmp/git"; cp -R .ai "$tmp/git/.ai"; rm -rf "$tmp/git/.ai/project"
printf 'docs_root: ".docs"\nvcs:\n  provider: "auto"\n' > "$tmp/git/.ai/config.yml"
( cd "$tmp/git"; hook 'tf checkin'; [[ ! -s "$log" && ! -f .git/aic-barriere.journal ]] ) || fail "projet Git : archivage contrôlé"
ok "projet Git : le hook se retire"

# ─── Geste vu avant une commande de l'agent : même journal que la barrière ───
jq -nc --arg d "$(pwd -P)" '{tool_name:"Bash",cwd:$d,tool_input:{command:"echo x > .claude/settings.json"}}' \
  | bash .ai/scripts/check-commit-features.sh > "$log" 2>&1 || fail "geste sous TFVC : code non nul"
[[ ! -s "$log" ]] || fail "geste sous TFVC : sortie inattendue"
grep -F $'etape=geste\tetat=vu\tgeste=ecriture-reglages' .ai/.barriere.journal >/dev/null 2>&1 || fail "geste sous TFVC absent du journal"
rm -f .ai/.barriere.journal
ok "geste sous TFVC : noté dans .ai/.barriere.journal"

# ─── Rendu Copier ───
for rule in $(sed -E '/^#|^$/d; s#/$##' "$repo_root/template/.ai/.gitignore") .barriere.journal; do
  grep -Fx -- "$rule" "$repo_root/template/.ai/.tfignore" >/dev/null || fail ".ai/.tfignore : $rule manque"
done
if command -v copier >/dev/null 2>&1; then
  rsync -a --exclude='.git' "$repo_root/" "$tmp/src/"
  for provider in tfvc git; do
    copier copy --defaults --trust --data project_name=p --data "vcs_provider=$provider" --data scope_profile=backend \
      --data 'modules=["contrats","procedures","relectures"]' "$tmp/src" "$tmp/rendu-$provider" > "$tmp/copier.log" 2>&1 \
      || { tail -5 "$tmp/copier.log" >&2; fail "rendu $provider"; }
    jq -e . "$tmp/rendu-$provider/.claude/settings.json" >/dev/null || fail "rendu $provider : settings.json illisible"
  done
  command_line="$(jq -r '.hooks.PreToolUse[] | select(.matcher == "Bash|PowerShell") | .hooks[] | select(.timeout == 120) | .command' "$tmp/rendu-tfvc/.claude/settings.json")"
  [[ -n "$command_line" && -f "$tmp/rendu-tfvc/.ai/.tfignore" && -x "$tmp/rendu-tfvc/.ai/scripts/tfvc-checkin-guard.sh" ]] || fail "rendu TFVC : hook, script ou .tfignore manquant"
  grep 'Avant un tf checkin' "$tmp/copier.log" >/dev/null && fail "message TFVC montré à un projet Git"
  [[ ! -f "$tmp/rendu-git/.ai/.tfignore" ]] || fail "rendu Git : .tfignore présent"
  if grep 'tfvc-checkin-guard' "$tmp/rendu-git/.claude/settings.json" >/dev/null; then fail "rendu Git : hook TFVC branché"; fi
  # La commande exacte du rendu, lancée depuis un sous-dossier comme après un `cd` de l'agent.
  export FAKE_TF_ROOT="$tmp/rendu-tfvc"; mkdir -p "$FAKE_TF_ROOT/src"; echo x > "$FAKE_TF_ROOT/src/a.cs"; pending src/a.cs
  ( cd "$FAKE_TF_ROOT/src"; echo '{"tool_name":"Bash","tool_input":{"command":"tf checkin"}}' | CLAUDE_PROJECT_DIR="$FAKE_TF_ROOT" bash -c "$command_line" ) > "$log" 2>&1 || true
  has 'BARRIERE: signale relecture=missing' "rendu TFVC : hook branché mais muet"
  [[ -f "$FAKE_TF_ROOT/.ai/.barriere.journal" ]] || fail "rendu TFVC : journal absent"
  ok "rendu Copier : hook branché et actif sous TFVC seulement, journal ignoré"
fi

[[ "$failures" -eq 0 ]] || { echo "$failures vérifications en échec" >&2; exit 1; }
echo 'PASS test-delivery-barrier-tfvc'
